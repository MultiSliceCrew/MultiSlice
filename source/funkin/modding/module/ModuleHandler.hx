package funkin.modding.module;

import flixel.FlxG;
import funkin.data.BaseRegistry.LoadEntriesResult;
import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import funkin.modding.module.Module;
import funkin.util.SortUtil;
import funkin.util.state.StateUtil;
import funkin.util.tasks.TaskHandler;
import lime.app.Future;
import lime.app.Promise;
#if FEATURE_MULTITHREADING
import hx.concurrent.collection.SynchronizedArray;
import hx.concurrent.collection.SynchronizedMap;
#end

/**
 * Utility functions for loading and manipulating active modules.
 */
@:nullSafety
class ModuleHandler
{
  #if FEATURE_MULTITHREADING
  static final moduleCache:SynchronizedMap<String, Module> = SynchronizedMap.newStringMap();
  static var modulePriorityOrder:SynchronizedArray<String> = new SynchronizedArray<String>();
  #else
  static final moduleCache:Map<String, Module> = new Map<String, Module>();
  static var modulePriorityOrder:Array<String> = [];
  #end

  /**
   * Parses and preloads the game's stage data and scripts when the game starts.
   *
   * If you want to force stages to be reloaded, you can just call this function again.
   */
  public static function loadModuleCache():Void
  {
    // Clear any stages that are cached if there were any.
    clearModuleCache();
    trace('[MODULEHANDLER] Loading module cache...');

    var scriptedModuleClassNames:Array<String> = Module.listScriptClasses();
    trace(' Instantiating ${scriptedModuleClassNames.length} modules...');
    for (moduleCls in scriptedModuleClassNames)
    {
      var module:Null<Module> = Module.scriptInit(moduleCls, moduleCls);
      if (module != null)
      {
        // Then store it.
        onModuleLoaded(module, moduleCls);
      }
      else
      {
        trace('   Failed to instantiate module: ${moduleCls}');
      }
    }
    reorderModuleCache();

    trace('[MODULEHANDLER] Module cache loaded.');
  }

  public static function loadModuleCacheAsync():lime.app.Future<LoadEntriesResult>
  {
    // Clear module cache first.
    clearModuleCache();

    #if FEATURE_MULTITHREADING
    var scriptedModuleClassNames:SynchronizedArray<String> = new SynchronizedArray(Module.listScriptClasses());
    var entryErrors:SynchronizedArray<
      {moduleId:String, error:Any, ?moduleCls:String}> = new SynchronizedArray();
    #else
    var scriptedModuleClassNames:Array<String> = Module.listScriptClasses();
    var entryErrors:Array<
      {moduleId:String, error:Any, ?moduleCls:String}> = [];
    #end
    var promise:lime.app.Promise<LoadEntriesResult> = new lime.app.Promise<LoadEntriesResult>();

    // We don't have any modules to load so we can just immediately complete the promise.
    if (scriptedModuleClassNames.length == 0)
    {
      promise.complete({
        entriesLoaded: 0,
        entriesFailed: 0,
      });
      return promise.future;
    }

    var moduleCount:Int = scriptedModuleClassNames.length;
    var completedCount:Int = 0;
    var perf:funkin.util.logging.Perf = new funkin.util.logging.Perf('loadModuleCacheAsync()');

    var checkAsyncProgress:Void->Void = () ->
    {
      if (completedCount == moduleCount)
      {
        // Finish the promise.
        promise.complete({
          entriesLoaded: getModuleCount(),
          entriesFailed: entryErrors.length
        });
        trace('Finished loading modules ($completedCount / $moduleCount)');
        perf.print();
      }
    };

    // Called when an error occurs while a module was being loaded.
    var onError:(String,
      {error:Any, moduleCls:Null<String>}) -> Void = (moduleId, state) ->
      {
        entryErrors.push({
          moduleId: moduleId,
          error: state.error
        });
        trace('  Failed to load module (${moduleId}): ${state.error}');
        completedCount++;
        checkAsyncProgress();
      };

    // Called once a module's task has been completed.
    var onModuleLoadedAsync:(String,
      {module:Module, moduleCls:String}) -> Void = (_, state) ->
      {
        if (moduleCache.exists(state.module.moduleId))
        {
          trace(' WARNING '.warning()
            + ' Module "${state.moduleCls}" uses an ID that is already in use! ("${state.module.moduleId}") The existing module will be replaced.');
        }
        onModuleLoaded(state.module, state.moduleCls);
        completedCount++;
        checkAsyncProgress();
      };

    // Task for loading a single module.
    var loadModuleAsync:Task = (currentState:State, workOutput:WorkOutput) ->
    {
      var moduleCls:String = currentState.moduleCls;
      try
      {
        var module:Null<Module> = funkin.util.tasks.ScriptLock.run(() -> Module.scriptInit(moduleCls, moduleCls));
        if (module != null)
        {
          workOutput.sendComplete({
            moduleCls: moduleCls,
            module: module
          }, []);
        }
        else
        {
          workOutput.sendError({
            moduleCls: moduleCls,
            error: 'Failed to create module (${moduleCls})'
          });
        }
      }
      catch (e)
      {
        workOutput.sendError({
          moduleCls: moduleCls,
          error: e,
        });
      }
    }

    // Perform a task to load each module.
    trace(' Instantiating ${scriptedModuleClassNames.length} modules...');
    // Load each module asynchronously.
    for (moduleCls in scriptedModuleClassNames)
    {
      var loadModuleFuture = TaskHandler.performTask({
        task: loadModuleAsync,
        initialState: {
          moduleCls: moduleCls
        }
      }, new Promise<
        {module:Module, moduleCls:String}>());

      loadModuleFuture.onError(onError.bind(moduleCls));
      loadModuleFuture.onComplete(onModuleLoadedAsync.bind(moduleCls));
    }

    return promise.future;
  }

  public static function buildModuleCallbacks():Void
  {
    FlxG.signals.postStateSwitch.add(onStateSwitchComplete);
  }

  static function onModuleLoaded(module:Module, moduleCls:String):Void
  {
    addToModuleCache(module);
    trace('   Loaded module: ${moduleCls}');
  }

  static function getModuleCount():Int
  {
    return moduleCache.size();
  }

  static function onStateSwitchComplete():Void
  {
    var event:StateChangeScriptEvent = StateChangeScriptEvent.get(STATE_CHANGE_END, FlxG.state, true);
    callEvent(event);
    event.finish();
  }

  static function addToModuleCache(module:Module):Void
  {
    var existing:Null<Module> = moduleCache.get(module.moduleId);
    if (existing != null && existing != module) existing.cancelAll();
    moduleCache.set(module.moduleId, module);
    @:privateAccess module.registered = true;
  }

  public static function listModules():Array<String>
  {
    return [for (moduleId in modulePriorityOrder) moduleId];
  }

  public static function hasModule(moduleId:String):Bool
  {
    return moduleCache.exists(moduleId);
  }

  public static function isModuleActive(moduleId:String):Bool
  {
    var module:Null<Module> = getModule(moduleId);
    return module != null && module.active;
  }

  public static function toggleModule(moduleId:String):Bool
  {
    var module:Null<Module> = getModule(moduleId);
    if (module == null) return false;
    module.active = !module.active;
    return module.active;
  }

  public static function getModulesWithTag(tag:String):Array<Module>
  {
    var result:Array<Module> = [];
    for (moduleId in modulePriorityOrder)
    {
      var module:Null<Module> = moduleCache.get(moduleId);
      if (module != null && module.hasTag(tag)) result.push(module);
    }
    return result;
  }

  public static function setTagActive(tag:String, active:Bool):Int
  {
    var modules:Array<Module> = getModulesWithTag(tag);
    for (module in modules)
      module.active = active;
    return modules.length;
  }

  public static function createModule(className:String, ?moduleId:String):Null<Module>
  {
    var module:Null<Module> = Module.scriptInit(className, moduleId ?? className);
    if (module == null) return null;
    if (moduleCache.exists(module.moduleId)) removeModule(module.moduleId);
    addToModuleCache(module);
    reorderModuleCache();
    var event:ScriptEvent = ScriptEvent.get(CREATE);
    ScriptEventDispatcher.callEvent(module, event);
    event.finish();
    module.onReady();
    return module;
  }

  public static function removeModule(moduleId:String):Bool
  {
    var module:Null<Module> = getModule(moduleId);
    if (module == null) return false;
    var event:ScriptEvent = ScriptEvent.get(DESTROY);
    ScriptEventDispatcher.callEvent(module, event);
    event.finish();
    module.cancelAll();
    @:privateAccess module.registered = false;
    moduleCache.remove(moduleId);
    reorderModuleCache();
    return true;
  }

  public static function sendMessage(sender:String, name:String, ?data:Dynamic, ?target:String):Int
  {
    var delivered:Int = 0;
    for (moduleId in listModules())
    {
      if (target != null && moduleId != target) continue;
      if (moduleId == sender && target == null) continue;
      var module:Null<Module> = moduleCache.get(moduleId);
      if (module == null || !module.active || !canReceive(module)) continue;
      module.onModuleMessage(sender, name, data);
      delivered++;
    }
    return delivered;
  }

  public static function callModule(moduleId:String, method:String, ?args:Array<Dynamic>):Dynamic
  {
    var module:Null<Module> = getModule(moduleId);
    if (module == null) return null;
    var callArgs:Array<Dynamic> = args ?? [];
    if (module.scriptHas(method)) return module.scriptCall(method, callArgs);
    var field:Dynamic = Reflect.getProperty(module, method);
    if (field != null && Reflect.isFunction(field)) return Reflect.callMethod(module, field, callArgs);
    return null;
  }

  public static function getModuleVar(moduleId:String, name:String, ?fallback:Dynamic):Dynamic
  {
    var module:Null<Module> = getModule(moduleId);
    if (module == null) return fallback;
    if (module.scriptHas(name)) return module.scriptGet(name);
    var value:Dynamic = Reflect.getProperty(module, name);
    return value ?? fallback;
  }

  public static function setModuleVar(moduleId:String, name:String, value:Dynamic):Bool
  {
    var module:Null<Module> = getModule(moduleId);
    if (module == null) return false;
    if (module.scriptHas(name))
    {
      module.scriptSet(name, value);
      return true;
    }
    Reflect.setProperty(module, name, value);
    return true;
  }

  static function reorderModuleCache():Void
  {
    #if FEATURE_MULTITHREADING
    var sortedArray:Array<String> = moduleCache.keys().array();
    sortedArray.sort(sortByPriority);
    modulePriorityOrder = new SynchronizedArray(sortedArray);
    #else
    modulePriorityOrder = moduleCache.keys().array();
    modulePriorityOrder.sort(sortByPriority);
    #end
  }

  /**
   * Given two module IDs, sort them by priority.
   * @return 1 or -1 depending on which module has a higher priority.
   */
  static function sortByPriority(a:String, b:String):Int
  {
    var aModule:Null<Module> = getModule(a);
    var bModule:Null<Module> = getModule(b);

    if (aModule == null || bModule == null)
    {
      return 0;
    }
    if (aModule.priority != bModule.priority)
    {
      return aModule.priority - bModule.priority;
    }
    else
    {
      return SortUtil.alphabetically(a, b);
    }
  }

  public static function getModule(moduleId:String):Null<Module>
  {
    return moduleCache.get(moduleId);
  }

  public static function activateModule(moduleId:String):Void
  {
    var module:Null<Module> = getModule(moduleId);
    if (module != null)
    {
      module.active = true;
    }
  }

  public static function deactivateModule(moduleId:String):Void
  {
    var module:Null<Module> = getModule(moduleId);
    if (module != null)
    {
      module.active = false;
    }
  }

  /**
   * Clear the module cache, forcing all modules to call shutdown events.
   */
  public static function clearModuleCache():Void
  {
    if (moduleCache != null)
    {
      var event = ScriptEvent.get(DESTROY);

      // Note: Ignore stopPropagation()
      for (key => value in moduleCache)
      {
        ScriptEventDispatcher.callEvent(value, event);
        value.cancelAll();
        @:privateAccess value.registered = false;
      }
      moduleCache.clear();
      #if FEATURE_MULTITHREADING
      modulePriorityOrder.clear();
      #else
      modulePriorityOrder = [];
      #end
      event.finish();
    }
  }

  /**
   * Invoke an event on every registered module.
   *
   * @param event The script event to invoke.
   */
  public static function callEvent(event:ScriptEvent):Void
  {
    for (moduleId in modulePriorityOrder)
    {
      var module:Null<Module> = moduleCache.get(moduleId);
      // The module needs to be active to receive events.
      if (module != null && module.active)
      {
        // Only call the event if the module's state is active.
        if (!canReceive(module)) continue;

        ScriptEventDispatcher.callEvent(module, event);
      }
    }
    funkin.modding.rules.GameRules.onEvent(event);
  }

  static function canReceive(module:Module):Bool
  {
    if (!isStateActive(module.state)) return false;
    if (module.states.length > 0)
    {
      var found:Bool = false;
      for (state in module.states)
        if (isStateActive(state))
        {
          found = true;
          break;
        }
      if (!found) return false;
    }
    for (state in module.excludedStates)
      if (state != null && isStateActive(state)) return false;
    return true;
  }

  static function isStateActive(stateToFind:Null<Class<Dynamic>>):Bool
  {
    if (stateToFind == null) return true;

    for (state in StateUtil.getAllStates(FlxG.state))
    {
      if (Std.isOfType(state, stateToFind)) return true;
    }
    return false;
  }

  /**
   * Invokes `onCreate()` on every module.
   */
  public static function callOnCreate():Void
  {
    // Ensure the module cache is in order before calling events.
    reorderModuleCache();

    var event:ScriptEvent = ScriptEvent.get(CREATE);
    callEvent(event);
    event.finish();

    for (moduleId in listModules())
    {
      var module:Null<Module> = moduleCache.get(moduleId);
      if (module != null && module.active) module.onReady();
    }
    #if FEATURE_LUAJ
    funkin.modding.lua.luaj.LuaJGlobals.reload();
    #end
  }
}
