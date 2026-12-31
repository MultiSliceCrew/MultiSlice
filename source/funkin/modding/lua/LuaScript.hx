package funkin.modding.lua;

#if FEATURE_LUA
import hxluajit.Lua;
import hxluajit.LuaL;
import hxluajit.Types;

using StringTools;

class LuaScript
{
  public static inline final FUNCTION_CONTINUE:String = '__ms_continue';

  public static inline final FUNCTION_STOP:String = '__ms_stop';

  public static inline final FUNCTION_STOP_LUA:String = '__ms_stop_lua';

  public static inline final FUNCTION_STOP_HSCRIPT:String = '__ms_stop_hscript';

  public static inline final FUNCTION_STOP_ALL:String = '__ms_stop_all';

  static final instances:Map<Int, LuaScript> = [];

  static var nextId:Int = 1;

  public static var onError:Null<(LuaScript, String) -> Void> = null;

  public static inline final REGISTRY_KEY:String = '__ms_script_id';

  public static var tracebackLines:Int = 4;

  public static var loadTimeLimit:Float = 15;

  static final GUARDED_CALLBACKS:Array<String> = ['onCreate', 'onCreatePost'];

  public static var moduleReader:Null<(LuaScript, String) -> Null<String>> = null;

  final listeners:Map<String, Array<LuaCallback>> = [];

  final ownedTimers:Array<flixel.util.FlxTimer> = [];

  public static function byId(id:Int):Null<LuaScript>
  {
    return instances.get(id);
  }

  public final id:Int;

  public final path:String;

  public final isLuau:Bool;

  public final isPython:Bool;

  public final isJavaScript:Bool;

  public final isLuaJ:Bool;

  /**
   * Whether the script keeps running when the menu or the song changes.
   */
  public var isGlobal:Bool = false;

  /**
   * The song scripts this one belongs to, if it runs in a song.
   */
  public var manager:Null<LuaScriptManager> = null;

  /**
   * The menu this script belongs to, if it runs in a menu.
   */
  public var menu:Null<funkin.modding.menu.MenuScripts> = null;

  public var ownerMod(get, never):Null<String>;

  var ownerResolved:Bool = false;

  var ownerCache:Null<String> = null;

  function get_ownerMod():Null<String>
  {
    if (!ownerResolved)
    {
      ownerResolved = true;
      ownerCache = funkin.modding.core.ModScope.ownerOf(path);
    }
    return ownerCache;
  }

  public var isPsych(get, never):Bool;

  var psychResolved:Bool = false;

  var psychCache:Bool = false;

  function get_isPsych():Bool
  {
    if (!psychResolved)
    {
      psychResolved = true;
      psychCache = funkin.modding.psych.PsychDataConverter.isPsychOwner(ownerMod);
    }
    return psychCache;
  }

  var source:Null<String> = null;

  #if FEATURE_PYTHON
  var python:Null<extension.python.PythonScript> = null;
  #end

  #if FEATURE_JAVASCRIPT
  var javascript:Null<extension.javascript.JavaScriptScript> = null;
  #end

  #if FEATURE_LUAU
  var luau:Null<hxluau.LuauState> = null;
  #end

  #if FEATURE_LUAJ
  var luaj:Null<funkin.modding.lua.luaj.LuaJRuntime> = null;
  #end

  public var closed(default, null):Bool = false;

  var state:Null<cpp.RawPointer<Lua_State>> = null;

  public static var sandboxed:Bool = true;

  static final SANDBOX:String = 'os.execute = nil; os.remove = nil; os.rename = nil; os.exit = nil; os.tmpname = nil; io.popen = nil; '
    + 'package.loadlib = nil; package.cpath = ""; if package.searchers then package.searchers[3] = nil; package.searchers[4] = nil end; '
    + 'if package.loaders then package.loaders[3] = nil; package.loaders[4] = nil end; '
    + 'debug = nil; dofile = nil; loadfile = nil; ffi = nil; package.preload.ffi = nil; package.loaded.ffi = nil; '
    + 'local open = io.open; io.open = function(path, mode) mode = mode or "r"; if string.find(mode, "[wa+]") then return nil, "Writing files is blocked by Mod Security" end; return open(path, mode) end; '
    + 'io.output = nil; string.dump = nil; '
    + 'local rawLoadString = loadstring; '
    + 'local function checkText(text) if type(text) == "string" and string.byte(text, 1) == 27 then return nil, "Binary chunks are blocked by Mod Security" end return text end; '
    + 'load = function(chunk, name) if type(chunk) == "function" then local parts = {}; while true do local piece = chunk(); '
    + 'if piece == nil or piece == "" then break end; parts[#parts + 1] = piece end; chunk = table.concat(parts) end; '
    + 'local text, problem = checkText(chunk); if not text then return nil, problem end; return rawLoadString(text, name) end; '
    + 'loadstring = function(text, name) local checked, problem = checkText(text); if not checked then return nil, problem end; return rawLoadString(text, name) end';

  /**
   * Compiled scripts are kept here so they load faster on the next launch. Set to null to turn the cache off.
   */
  public static var bytecodeCache:Null<String> = #if sys haxe.io.Path.join([lime.system.System.applicationStorageDirectory ?? '.', 'lua-cache']) #else null #end;

  static var cacheTrimmed:Bool = false;

  final callbacks:Array<Array<Dynamic>->Dynamic> = [];

  final callbackNames:Map<String, Int> = [];

  public function new(path:String, source:String, ?setup:LuaScript->Void)
  {
    this.id = nextId++;
    this.path = path;
    this.isLuau = path.toLowerCase().endsWith('.luau');
    this.isPython = path.toLowerCase().endsWith('.py');
    this.isJavaScript = path.toLowerCase().endsWith('.js');
    this.isLuaJ = isLuaJFile(path);
    instances.set(id, this);

    if (isLuaJ)
    {
      startLuaJ(source, setup);
      return;
    }

    if (isPython)
    {
      startPython(source, setup);
      return;
    }

    if (isJavaScript)
    {
      startJavaScript(source, setup);
      return;
    }

    #if FEATURE_LUAU
    if (isLuau)
    {
      startLuau(source, setup);
      return;
    }
    #end

    setupObjects();
    state = LuaL.newstate();
    Lua.pushnumber(state, id);
    Lua.setfield(state, Lua.REGISTRYINDEX, REGISTRY_KEY);
    LuaL.openlibs(state);
    if (sandboxed && LuaL.dostring(state, SANDBOX) != Lua.OK) popString();
    installModuleLoader();

    set('FUNCTION_CONTINUE', FUNCTION_CONTINUE);
    set('FUNCTION_STOP', FUNCTION_STOP);
    set('scriptName', path);
    addCallback('print', args -> reportPrint(args));
    addCallback('debugPrint', args -> reportPrint(args));
    addCallback('close', function(_):Dynamic
    {
      close();
      return null;
    });

    if (setup != null) setup(this);

    hxluajit.wrapper.LuaCompat.apply(state);
    if (LuaL.dostring(state, 'if jsonEncode and not json then json = {encode = jsonEncode, decode = jsonDecode} end') != Lua.OK) popString();
    if (isLuau && LuaL.dostring(state, LuauTranspiler.PRELUDE) != Lua.OK) popString();
    final chunk:String = isLuau ? LuauTranspiler.convert(source) : source;
    this.source = chunk;
    if (loadChunk(chunk, '@' + path) != Lua.OK)
    {
      reportError('Could not load: ' + hxluajit.wrapper.LuaError.format(popString(), source, path), true);
      close();
      return;
    }
    if (guardedCall(0, 0) != Lua.OK)
    {
      reportError('Error while running: ' + popError(), true);
      close();
    }
  }

  function guardedCall(argCount:Int, resultCount:Int):Int
  {
    if (loadTimeLimit <= 0) return LuaNative.protectedCall(pointer(), argCount, resultCount);
    final target:cpp.Pointer<Lua_State> = pointer();
    LuaNative.callDepth++;
    hxluajit.wrapper.LuaWatchdog.start(target, loadTimeLimit);
    final status:Int = LuaNative.protectedCall(target, argCount, resultCount);
    hxluajit.wrapper.LuaWatchdog.stop(target);
    LuaNative.leaveCall();
    return status;
  }

  function loadChunk(chunk:String, name:String):Int
  {
    final folder:Null<String> = bytecodeCache;
    if (folder == null || folder.length == 0) return LuaL.loadbuffer(state, chunk, haxe.io.Bytes.ofString(chunk).length, name);
    if (!cacheTrimmed)
    {
      cacheTrimmed = true;
      try
        hxluajit.wrapper.LuaBytecode.trimCache(folder, 30)
      catch (_:Dynamic) {}
    }
    return hxluajit.wrapper.LuaBytecode.loadCached(state, chunk, name, folder);
  }

  static var objectsReady:Bool = false;

  static function setupObjects():Void
  {
    if (objectsReady) return;
    objectsReady = true;
    hxluajit.wrapper.LuaObject.pushHandler = (ptr, value) -> LuaNative.pushValue(ptr, value, 0);
    hxluajit.wrapper.LuaObject.readHandler = (ptr, index) -> LuaNative.toHaxe(ptr, index, 0);
    hxluajit.wrapper.LuaObject.onError = message -> lime.utils.Log.warn('[Lua object] $message');
  }

  function installModuleLoader():Void
  {
    addCallback('__ms_read_module', function(args:Array<Dynamic>):Dynamic
    {
      final name:String = args[0] == null ? '' : Std.string(args[0]);
      return name.length == 0 ? null : readModule(name);
    });
    LuaL.dostring(state, 'local read = __ms_read_module; __ms_read_module = nil; '
      + 'local list = package.loaders or package.searchers; '
      + 'if list then table.insert(list, 2, function(name) '
      + 'local code, chunk = read(name); if not code then return "\\n\\tno mod file for \'" .. name .. "\'" end; '
      + 'local fn, err = loadstring(code, "@" .. chunk); if not fn then error(err, 2) end; return fn end) end');
  }

  function readModule(name:String):Dynamic
  {
    final found:Null<Array<String>> = findModule(name, ['.lua', '/init.lua']);
    return found == null ? null : new LuaMulti([found[0], found[1]]);
  }

  function findModule(name:String, extensions:Array<String>):Null<Array<String>>
  {
    if (moduleReader != null)
    {
      final custom:Null<String> = moduleReader(this, name);
      if (custom != null) return [custom, name];
    }
    final relative:String = name.replace('.', '/');
    final folder:String = haxe.io.Path.directory(path);
    final bases:Array<String> = [folder.length > 0 ? '$folder/$relative' : relative, 'assets/scripts/$relative', 'assets/$relative', 'assets/data/scripts/$relative'];
    for (base in bases)
    {
      for (extension in extensions)
      {
        final candidate:String = base + extension;
        if (!openfl.utils.Assets.exists(candidate)) continue;
        try
        {
          return [openfl.utils.Assets.getText(candidate), candidate];
        }
        catch (e:Dynamic) {}
      }
    }
    return null;
  }

  public function on(name:String, callback:LuaCallback):Void
  {
    if (callback == null || closed) return;
    callback.retain();
    var list:Null<Array<LuaCallback>> = listeners.get(name);
    if (list == null)
    {
      list = [];
      listeners.set(name, list);
    }
    list.push(callback);
  }

  public function off(name:String, ?callback:LuaCallback):Int
  {
    final list:Null<Array<LuaCallback>> = listeners.get(name);
    if (list == null) return 0;
    var removed:Int = 0;
    var i:Int = list.length;
    while (i-- > 0)
    {
      if (callback != null && !list[i].sameAs(callback)) continue;
      list[i].release();
      list.splice(i, 1);
      removed++;
    }
    if (list.length == 0) listeners.remove(name);
    if (callback != null) callback.release();
    return removed;
  }

  public function trackTimer(timer:flixel.util.FlxTimer):Void
  {
    ownedTimers.push(timer);
  }

  public function untrackTimer(timer:flixel.util.FlxTimer):Void
  {
    ownedTimers.remove(timer);
  }

  function callListeners(functionName:String, args:Array<Dynamic>, result:Dynamic):Dynamic
  {
    final list:Null<Array<LuaCallback>> = listeners.get(functionName);
    if (list == null) return result;
    for (listener in list.copy())
    {
      if (closed) break;
      final value:Dynamic = listener.call(args);
      if (value == FUNCTION_STOP || value == false) result = FUNCTION_STOP;
      else if (value != null && result == FUNCTION_CONTINUE) result = value;
    }
    return result;
  }

  public function callRef(ref:Int, args:Array<Dynamic>, label:String):Dynamic
  {
    if (state == null || closed) return null;
    hxluajit.wrapper.LuaHandle.collect(handleOwner, state);
    final base:Int = Lua.gettop(state);
    Lua.rawgeti(state, Lua.REGISTRYINDEX, ref);
    if (Lua.type(state, -1) != Lua.TFUNCTION)
    {
      Lua.settop(state, base);
      return null;
    }
    for (arg in args) LuaNative.pushValue(pointer(), arg, 0);
    if (LuaNative.protectedCall(pointer(), args.length, 1) != Lua.OK)
    {
      reportError('$label: ' + popError());
      return null;
    }
    if (state == null) return null;
    final result:Dynamic = LuaNative.toHaxe(pointer(), -1, 0);
    Lua.settop(state, base);
    if (Std.isOfType(result, LuaCallback)) (cast result : LuaCallback).release();
    return Std.isOfType(result, LuaCallback) ? null : result;
  }

  final handleOwner:Int = hxluajit.wrapper.LuaHandle.newOwner();

  function keepRef(ref:Int):hxluajit.wrapper.LuaHandle
  {
    return new hxluajit.wrapper.LuaHandle(handleOwner, ref);
  }

  function dropRef(handle:hxluajit.wrapper.LuaHandle):Void
  {
    handle.release(state != null && !closed ? state : null);
  }

  function popError():String
  {
    final text:String = popString();
    final lines:Array<String> = text.split('\n');
    var locals:Null<String> = null;
    if (lines.length > 1 && lines[lines.length - 1].startsWith('locals: ')) locals = lines.pop();
    final kept:Array<String> = tracebackLines < 0 || lines.length <= tracebackLines + 2 ? lines : lines.slice(0, tracebackLines + 2);
    if (locals != null) kept.push(locals);
    final explained:String = hxluajit.wrapper.LuaSuggest.explain(kept.join('\n'), {iterator: () -> callbackNames.keys()});
    return hxluajit.wrapper.LuaError.format(explained, source, path);
  }

  function startPython(source:String, ?setup:LuaScript->Void):Void
  {
    #if FEATURE_PYTHON
    PythonSupport.init();
    python = new extension.python.PythonScript(path);
    if (python.closed || python.lastError != null)
    {
      reportError('Could not start Python: ' + python.lastError, true);
      close();
      return;
    }
    python.onError = message -> reportError(message);

    set('FUNCTION_CONTINUE', FUNCTION_CONTINUE);
    set('FUNCTION_STOP', FUNCTION_STOP);
    set('scriptName', path);
    addCallback('print', args -> reportPrint(args));
    addCallback('debugPrint', args -> reportPrint(args));
    addCallback('close', function(_):Dynamic
    {
      close();
      return null;
    });

    if (setup != null) setup(this);

    python.onError = null;
    final ok:Bool = python.execute(source);
    python.onError = message -> reportError(message);
    if (!ok)
    {
      reportError('Error while running: ' + python.lastError, true);
      close();
    }
    #else
    reportError('Python scripts are not supported on this platform', true);
    close();
    #end
  }

  function startJavaScript(source:String, ?setup:LuaScript->Void):Void
  {
    #if FEATURE_JAVASCRIPT
    JavaScriptSupport.init();
    javascript = new extension.javascript.JavaScriptScript(path);
    if (javascript.closed || javascript.lastError != null)
    {
      reportError('Could not start JavaScript: ' + javascript.lastError, true);
      close();
      return;
    }
    javascript.onError = message -> reportError(message);

    set('FUNCTION_CONTINUE', FUNCTION_CONTINUE);
    set('FUNCTION_STOP', FUNCTION_STOP);
    set('scriptName', path);
    addCallback('print', args -> reportPrint(args));
    addCallback('debugPrint', args -> reportPrint(args));
    addCallback('close', function(_):Dynamic
    {
      close();
      return null;
    });

    if (setup != null) setup(this);

    javascript.onError = null;
    final ok:Bool = javascript.execute(source);
    javascript.onError = message -> reportError(message);
    if (!ok)
    {
      reportError('Error while running: ' + javascript.lastError, true);
      close();
    }
    #else
    reportError('JavaScript scripts are not supported on this platform', true);
    close();
    #end
  }

  public static function isLuaJFile(path:String):Bool
  {
    final extension:String = haxe.io.Path.extension(path).toLowerCase();
    return extension.startsWith('luaj');
  }

  function startLuaJ(source:String, ?setup:LuaScript->Void):Void
  {
    #if FEATURE_LUAJ
    final vm = new funkin.modding.lua.luaj.LuaJRuntime(this, path, source);
    luaj = vm;
    set('FUNCTION_CONTINUE', FUNCTION_CONTINUE);
    set('FUNCTION_STOP', FUNCTION_STOP);
    set('scriptName', path);
    addBasics();
    if (setup != null) setup(this);
    if (closed) return;
    if (!vm.execute()) close();
    #else
    reportError('LuaJ scripts are not supported on this platform', true);
    close();
    #end
  }

  function addBasics():Void
  {
    addCallback('debugPrint', args -> reportPrint(args));
    addCallback('close', function(_):Dynamic
    {
      close();
      return null;
    });
  }

  /**
   * Gives a script that keeps running the functions of the menu or of the song where it is now.
   */
  public function rebind(setup:LuaScript->Void):Void
  {
    if (closed) return;
    manager = null;
    menu = null;
    callbackNames.clear();
    callbacks.resize(0);
    #if FEATURE_LUAJ
    if (luaj != null) luaj.rebind();
    #end
    addBasics();
    setup(this);
  }

  #if FEATURE_LUAU
  function startLuau(source:String, ?setup:LuaScript->Void):Void
  {
    final vm:hxluau.LuauState = new hxluau.LuauState(sandboxed, true);
    luau = vm;
    vm.haxeFunctions = true;
    vm.chunkName = path;
    vm.moduleLoader = function(name:String):Null<String> {
      final found:Null<Array<String>> = findModule(name, ['.luau', '.lua', '/init.luau', '/init.lua']);
      return found == null ? null : found[0];
    };
    vm.onError = message -> reportError(message);
    vm.onPrint = text -> reportPrint([text]);
    vm.unwrapObject = value -> Std.isOfType(value, hxluajit.wrapper.LuaObject.LuaObjectRef) ? (cast value : hxluajit.wrapper.LuaObject.LuaObjectRef).object : null;
    vm.objectFilter = (object, field) -> !hxluajit.wrapper.LuaObject.blockedFields.contains(field)
      && (hxluajit.wrapper.LuaObject.canRead == null || hxluajit.wrapper.LuaObject.canRead(object, field));
    LuauInput.add(vm);

    set('FUNCTION_CONTINUE', FUNCTION_CONTINUE);
    set('FUNCTION_STOP', FUNCTION_STOP);
    set('scriptName', path);
    addCallback('print', args -> reportPrint(args));
    addCallback('debugPrint', args -> reportPrint(args));
    addCallback('close', function(_):Dynamic
    {
      close();
      return null;
    });

    if (setup != null) setup(this);
    if (closed) return;

    vm.onError = null;
    final ok:Bool = vm.execute(source, path);
    vm.onError = message -> reportError(message);
    if (!ok)
    {
      reportError('Error while running: ' + vm.lastError, true);
      close();
    }
  }
  #end

  public function getCallback(name:String):Null<Array<Dynamic>->Dynamic>
  {
    final index:Null<Int> = callbackNames.get(name);
    return index == null ? null : callbacks[index];
  }

  public function aliasCallback(alias:String, target:String):Void
  {
    final callback:Null<Array<Dynamic>->Dynamic> = getCallback(target);
    if (callback != null && !callbackNames.exists(alias)) addCallback(alias, callback);
  }

  public function addCallback(name:String, callback:Array<Dynamic>->Dynamic):Void
  {
    #if FEATURE_PYTHON
    if (python != null)
    {
      if (closed) return;
      final known:Null<Int> = callbackNames.get(name);
      if (known == null)
      {
        callbackNames.set(name, callbacks.length);
        callbacks.push(callback);
      }
      else
        callbacks[known] = callback;
      python.register(name, callback);
      return;
    }
    #end
    #if FEATURE_JAVASCRIPT
    if (javascript != null)
    {
      if (closed) return;
      final known:Null<Int> = callbackNames.get(name);
      if (known == null)
      {
        callbackNames.set(name, callbacks.length);
        callbacks.push(callback);
      }
      else
        callbacks[known] = callback;
      javascript.register(name, callback);
      return;
    }
    #end
    #if FEATURE_LUAU
    if (luau != null)
    {
      if (closed) return;
      final known:Null<Int> = callbackNames.get(name);
      if (known == null)
      {
        callbackNames.set(name, callbacks.length);
        callbacks.push(callback);
      }
      else
        callbacks[known] = callback;
      luau.addCallback(name, callback);
      return;
    }
    #end
    #if FEATURE_LUAJ
    if (luaj != null)
    {
      if (closed) return;
      final known:Null<Int> = callbackNames.get(name);
      if (known != null)
      {
        callbacks[known] = callback;
        return;
      }
      callbackNames.set(name, callbacks.length);
      callbacks.push(callback);
      return;
    }
    #end
    if (state == null) return;
    var index:Null<Int> = callbackNames.get(name);
    if (index == null)
    {
      index = callbacks.length;
      callbacks.push(callback);
      callbackNames.set(name, index);
    }
    else
    {
      callbacks[index] = callback;
    }
    Lua.pushnumber(state, index);
    Lua.pushnumber(state, id);
    LuaNative.pushDispatcher(pointer());
    Lua.setglobal(state, name);
  }

  public function set(name:String, value:Dynamic):Void
  {
    #if FEATURE_PYTHON
    if (python != null)
    {
      if (!closed) python.set(name, value);
      return;
    }
    #end
    #if FEATURE_JAVASCRIPT
    if (javascript != null)
    {
      if (!closed) javascript.set(name, value);
      return;
    }
    #end
    #if FEATURE_LUAU
    if (luau != null)
    {
      if (!closed) luau.set(name, value);
      return;
    }
    #end
    #if FEATURE_LUAJ
    if (luaj != null)
    {
      if (!closed) luaj.set(name, value);
      return;
    }
    #end
    if (state == null) return;
    LuaNative.pushValue(pointer(), value, 0);
    Lua.setglobal(state, name);
  }

  public function get(name:String):Dynamic
  {
    #if FEATURE_PYTHON
    if (python != null) return closed ? null : python.get(name);
    #end
    #if FEATURE_JAVASCRIPT
    if (javascript != null) return closed ? null : javascript.get(name);
    #end
    #if FEATURE_LUAU
    if (luau != null) return closed ? null : luau.get(name);
    #end
    #if FEATURE_LUAJ
    if (luaj != null) return closed ? null : luaj.get(name);
    #end
    if (state == null) return null;
    Lua.getglobal(state, name);
    final result:Dynamic = LuaNative.toHaxe(pointer(), -1, 0);
    Lua.pop(state, 1);
    return result;
  }

  public function exists(functionName:String):Bool
  {
    #if FEATURE_PYTHON
    if (python != null) return !closed && (listeners.exists(functionName) || python.exists(functionName));
    #end
    #if FEATURE_JAVASCRIPT
    if (javascript != null) return !closed && (listeners.exists(functionName) || javascript.exists(functionName));
    #end
    #if FEATURE_LUAU
    if (luau != null) return !closed && (listeners.exists(functionName) || luau.exists(functionName));
    #end
    #if FEATURE_LUAJ
    if (luaj != null) return !closed && luaj.exists(functionName);
    #end
    if (state == null) return false;
    if (listeners.exists(functionName)) return true;
    Lua.getglobal(state, functionName);
    final result:Bool = Lua.type(state, -1) == Lua.TFUNCTION;
    Lua.pop(state, 1);
    return result;
  }

  public function call(functionName:String, ?args:Array<Dynamic>):Dynamic
  {
    #if FEATURE_PYTHON
    if (python != null)
    {
      if (closed) return FUNCTION_CONTINUE;
      if (functionName == 'onUpdate' && args != null && args.length > 0)
      {
        final elapsed:Float = Std.parseFloat(Std.string(args[0]));
        if (!Math.isNaN(elapsed)) python.update(elapsed);
        if (closed) return FUNCTION_CONTINUE;
      }
      final value:Dynamic = python.exists(functionName) ? python.call(functionName, args ?? []) : null;
      return callListeners(functionName, args ?? [], value ?? FUNCTION_CONTINUE);
    }
    #end
    #if FEATURE_JAVASCRIPT
    if (javascript != null)
    {
      if (closed) return FUNCTION_CONTINUE;
      if (functionName == 'onUpdate' && args != null && args.length > 0)
      {
        final elapsed:Float = Std.parseFloat(Std.string(args[0]));
        if (!Math.isNaN(elapsed)) javascript.update(elapsed);
        if (closed) return FUNCTION_CONTINUE;
      }
      final value:Dynamic = javascript.exists(functionName) ? javascript.call(functionName, args ?? []) : null;
      return callListeners(functionName, args ?? [], value ?? FUNCTION_CONTINUE);
    }
    #end
    #if FEATURE_LUAU
    if (luau != null)
    {
      if (closed) return FUNCTION_CONTINUE;
      if (functionName == 'onUpdate' && args != null && args.length > 0)
      {
        final elapsed:Float = Std.parseFloat(Std.string(args[0]));
        if (!Math.isNaN(elapsed)) luau.update(elapsed);
        if (closed) return FUNCTION_CONTINUE;
      }
      final value:Dynamic = luau.exists(functionName) ? luau.call(functionName, args ?? []) : null;
      return callListeners(functionName, args ?? [], value ?? FUNCTION_CONTINUE);
    }
    #end
    #if FEATURE_LUAJ
    if (luaj != null) return closed ? FUNCTION_CONTINUE : luaj.event(functionName, args ?? []);
    #end
    if (state == null || closed) return FUNCTION_CONTINUE;
    final list:Array<Dynamic> = args ?? [];
    Lua.getglobal(state, functionName);
    if (Lua.type(state, -1) != Lua.TFUNCTION)
    {
      Lua.pop(state, 1);
      return callListeners(functionName, list, FUNCTION_CONTINUE);
    }
    hxluajit.wrapper.LuaHandle.collect(handleOwner, state);
    for (arg in list) LuaNative.pushValue(pointer(), arg, 0);
    final status:Int = GUARDED_CALLBACKS.contains(functionName) ? guardedCall(list.length, 1) : LuaNative.protectedCall(pointer(), list.length, 1);
    if (state == null) return FUNCTION_CONTINUE;
    if (status != Lua.OK)
    {
      reportError('$functionName: ' + popError());
      return callListeners(functionName, list, FUNCTION_CONTINUE);
    }
    if (state == null) return FUNCTION_CONTINUE;
    var result:Dynamic = LuaNative.toHaxe(pointer(), -1, 0);
    Lua.pop(state, 1);
    if (Std.isOfType(result, LuaCallback))
    {
      (cast result : LuaCallback).release();
      result = null;
    }
    if (result == null) result = FUNCTION_CONTINUE;
    return callListeners(functionName, list, result);
  }

  var cachedPointer:Null<cpp.Pointer<Lua_State>> = null;

  inline function pointer():cpp.Pointer<Lua_State>
  {
    var result:Null<cpp.Pointer<Lua_State>> = cachedPointer;
    if (result == null)
    {
      result = cpp.Pointer.fromRaw(state);
      cachedPointer = result;
    }
    return result;
  }

  function popString():String
  {
    if (state == null) return '';
    final value:cpp.ConstCharStar = Lua.tostring(state, -1);
    final result:String = value == null ? 'unknown error' : value.toString();
    Lua.pop(state, 1);
    return result;
  }

  function reportPrint(args:Array<Dynamic>):Dynamic
  {
    final text:String = [for (arg in args) Std.string(arg)].join('\t');
    lime.utils.Log.info('[${haxe.io.Path.withoutDirectory(path)}] $text');
    if (menu != null) menu.showMessage(text);
    else
      LuaScriptManager.showMessage(text, 0xFFFFFFFF, false);
    return null;
  }

  public var profiler(default, null):Null<hxluajit.wrapper.LuaProfiler> = null;

  public function startProfiling():Bool
  {
    if (state == null || closed) return false;
    if (profiler == null || !profiler.running) profiler = hxluajit.wrapper.LuaProfiler.attach(pointer(), haxe.io.Path.withoutDirectory(path));
    return true;
  }

  public function stopProfiling():Null<hxluajit.wrapper.LuaProfiler>
  {
    final current = profiler;
    if (current != null) current.stop();
    return current;
  }

  public function eval(code:String):String
  {
    #if FEATURE_LUAJ
    if (luaj != null && !closed)
    {
      final result = luaj.evaluate(code);
      return result.error != null ? 'error: ${result.error}' : hxluajit.wrapper.LuaInspect.formatAll([result.value]);
    }
    #end
    if (state == null || closed) return 'error: this script is not a running Lua script';
    final base:Int = Lua.gettop(state);
    final chunkName:String = '=console';
    final expression:String = 'return ' + code;
    if (LuaL.loadbuffer(state, expression, haxe.io.Bytes.ofString(expression).length, chunkName) != Lua.OK)
    {
      Lua.settop(state, base);
      if (LuaL.loadbuffer(state, code, haxe.io.Bytes.ofString(code).length, chunkName) != Lua.OK)
      {
        final message:String = popString();
        Lua.settop(state, base);
        return 'error: ' + message;
      }
    }
    if (LuaNative.protectedCall(pointer(), 0, Lua.MULTRET) != Lua.OK)
    {
      if (state == null) return 'error: the script closed';
      final message:String = popError();
      Lua.settop(state, base);
      return 'error: ' + message;
    }
    if (state == null) return 'nil';
    final values:Array<Dynamic> = [];
    for (i in base + 1...Lua.gettop(state) + 1)
    {
      final value:Dynamic = LuaNative.toHaxe(pointer(), i, 0);
      if (Std.isOfType(value, LuaCallback))
      {
        (cast value : LuaCallback).release();
        values.push(new LuaInspectFunction());
      }
      else
        values.push(value);
    }
    Lua.settop(state, base);
    return hxluajit.wrapper.LuaInspect.formatAll(values);
  }

  public function reportError(message:String, force:Bool = false):Void
  {
    final text:String = '[${haxe.io.Path.withoutDirectory(path)}] $message';
    lime.utils.Log.warn(text);
    if (!force && !debugMode()) return;
    if (menu != null) menu.showMessage(text, 0xFFFF0000);
    else if (onError != null) onError(this, text);
  }

  function debugMode():Bool
  {
    #if FEATURE_PYTHON
    if (python != null) return !closed && python.get('luaDebugMode') == true;
    #end
    #if FEATURE_JAVASCRIPT
    if (javascript != null) return !closed && javascript.get('luaDebugMode') == true;
    #end
    #if FEATURE_LUAU
    if (luau != null) return !closed && luau.get('luaDebugMode') == true;
    #end
    #if FEATURE_LUAJ
    if (luaj != null) return !closed && luaj.get('luaDebugMode') == true;
    #end
    if (state == null || closed) return false;
    try
    {
      return get('luaDebugMode') == true;
    }
    catch (e:Dynamic)
    {
      return false;
    }
  }

  public function close():Void
  {
    if (closed) return;
    closed = true;
    for (timer in ownedTimers) timer.cancel();
    ownedTimers.resize(0);
    listeners.clear();
    instances.remove(id);
    #if FEATURE_PYTHON
    if (python != null)
    {
      python.close();
      python = null;
    }
    #end
    #if FEATURE_JAVASCRIPT
    if (javascript != null)
    {
      javascript.close();
      javascript = null;
    }
    #end
    #if FEATURE_LUAU
    if (luau != null)
    {
      final vm = luau;
      luau = null;
      LuauInput.remove(vm);
      vm.close();
    }
    #end
    #if FEATURE_LUAJ
    if (luaj != null)
    {
      final vm = luaj;
      luaj = null;
      vm.destroy();
    }
    #end
    if (profiler != null)
    {
      profiler.stop();
      profiler = null;
    }
    final current = state;
    state = null;
    cachedPointer = null;
    if (current == null) return;
    hxluajit.wrapper.LuaHandle.collect(handleOwner, null);
    if (LuaNative.callDepth > 0)
    {
      deferredState = current;
      LuaNative.pendingClose.push(this);
    }
    else
      Lua.close(current);
  }

  var deferredState:Null<cpp.RawPointer<Lua_State>> = null;

  function closeDeferred():Void
  {
    final current = deferredState;
    deferredState = null;
    if (current != null) Lua.close(current);
  }

  public static function checkSyntax(path:String, source:String):Null<String>
  {
    if (path.toLowerCase().endsWith('.py'))
    {
      #if FEATURE_PYTHON
      PythonSupport.init();
      return extension.python.Python.checkSyntax(source, path);
      #else
      return 'Python scripts are not supported on this platform';
      #end
    }
    if (path.toLowerCase().endsWith('.js'))
    {
      #if FEATURE_JAVASCRIPT
      JavaScriptSupport.init();
      return extension.javascript.JavaScript.checkSyntax(source, path);
      #else
      return 'JavaScript scripts are not supported on this platform';
      #end
    }
    if (isLuaJFile(path))
    {
      #if FEATURE_LUAJ
      funkin.modding.lua.luaj.LuaJRuntime.init();
      final problem = luaj.LuaJ.check(source, path);
      return problem == null ? null : '${problem.file}:${problem.line}: ${problem.message}';
      #else
      return 'LuaJ scripts are not supported on this platform';
      #end
    }
    #if FEATURE_LUAU
    if (path.toLowerCase().endsWith('.luau')) return hxluau.LuauState.checkSyntax(source, path);
    #end
    var chunk:String = source;
    if (path.toLowerCase().endsWith('.luau'))
    {
      try
      {
        chunk = LuauTranspiler.convert(source);
      }
      catch (e:Dynamic)
      {
        return 'Luau conversion failed: $e';
      }
    }
    final checkState = LuaL.newstate();
    var result:Null<String> = null;
    if (LuaL.loadbuffer(checkState, chunk, haxe.io.Bytes.ofString(chunk).length, '@' + path) != Lua.OK)
    {
      final value:cpp.ConstCharStar = Lua.tostring(checkState, -1);
      result = value == null ? 'unknown error' : value.toString();
    }
    Lua.close(checkState);
    return result;
  }
}

private class LuaInspectFunction
{
  public function new() {}

  public function toString():String
  {
    return 'function';
  }
}

@:cppFileCode('static int __ms_lua_dispatch(lua_State *L) { return ::funkin::modding::lua::_LuaScript::LuaNative_obj::dispatch(::cpp::Pointer< lua_State >(L)); }')
@:access(funkin.modding.lua.LuaScript)
private class LuaNative
{
  public static function dispatch(ptr:cpp.Pointer<Lua_State>):Int
  {
    final L:cpp.RawPointer<Lua_State> = ptr.raw;
    final index:Int = Std.int(Lua.tonumber(L, Lua.upvalueindex(1)));
    final scriptId:Int = Std.int(Lua.tonumber(L, Lua.upvalueindex(2)));
    final script:Null<LuaScript> = LuaScript.instances.get(scriptId);
    if (script == null || script.closed) return 0;

    final count:Int = Lua.gettop(L);
    final args:Array<Dynamic> = [for (i in 0...count) LuaNative.toHaxe(ptr, i + 1, 0)];
    var result:Dynamic = null;
    try
    {
      result = script.callbacks[index](args);
    }
    catch (e:Dynamic)
    {
      final name:String = [for (key => value in script.callbackNames) if (value == index) key].join('');
      script.reportError('$name: $e');
      return 0;
    }
    for (arg in args)
      if (Std.isOfType(arg, LuaCallback)) (cast arg : LuaCallback).releaseIfUnused();
    if (script.closed) return 0;
    if (Std.isOfType(result, LuaMulti))
    {
      final values:Array<Dynamic> = (cast result : LuaMulti).values;
      for (value in values) LuaNative.pushValue(ptr, value, 0);
      return values.length;
    }
    LuaNative.pushValue(ptr, result, 0);
    return 1;
  }

  public static var callDepth:Int = 0;

  public static final pendingClose:Array<LuaScript> = [];

  public static function protectedCall(ptr:cpp.Pointer<Lua_State>, argCount:Int, resultCount:Int):Int
  {
    callDepth++;
    final status:Int = hxluajit.wrapper.LuaTrace.call(ptr, argCount, resultCount);
    leaveCall();
    return status;
  }

  public static function leaveCall():Void
  {
    callDepth--;
    if (callDepth > 0 || pendingClose.length == 0) return;
    final closing = pendingClose.copy();
    pendingClose.resize(0);
    for (script in closing) script.closeDeferred();
  }

  static function stateScriptId(L:cpp.RawPointer<Lua_State>):Int
  {
    Lua.getfield(L, Lua.REGISTRYINDEX, LuaScript.REGISTRY_KEY);
    final id:Int = Lua.type(L, -1) == Lua.TNUMBER ? Std.int(Lua.tonumber(L, -1)) : 0;
    Lua.pop(L, 1);
    return id;
  }

  public static function pushDispatcher(ptr:cpp.Pointer<Lua_State>):Void
  {
    final L:cpp.RawPointer<Lua_State> = ptr.raw;
    untyped __cpp__('lua_pushcclosure({0}, __ms_lua_dispatch, 2)', L);
  }

  static final MAX_DEPTH:Int = 8;

  public static function toHaxe(ptr:cpp.Pointer<Lua_State>, index:Int, depth:Int):Dynamic
  {
    final L:cpp.RawPointer<Lua_State> = ptr.raw;
    final type:Int = Lua.type(L, index);
    if (type == Lua.TNIL || type == Lua.TNONE) return null;
    if (type == Lua.TBOOLEAN) return Lua.toboolean(L, index) != 0;
    if (type == Lua.TNUMBER)
    {
      final value:Float = Lua.tonumber(L, index);
      if (Lua.isinteger(L, index) != 0 && Math.abs(value) < 2147483647) return Std.int(value);
      return value;
    }
    if (type == Lua.TSTRING)
    {
      return hxluajit.wrapper.LuaStrings.read(L, index) ?? '';
    }
    if (type == Lua.TTABLE)
    {
      if (depth >= MAX_DEPTH) return null;
      final absolute:Int = Lua.absindex(L, index);
      final length:Int = LuaL.len(L, absolute);
      var isArray:Bool = true;
      var count:Int = 0;
      Lua.pushnil(L);
      while (Lua.next(L, absolute) != 0)
      {
        count++;
        if (Lua.type(L, -2) != Lua.TNUMBER) isArray = false;
        Lua.pop(L, 1);
      }
      if (isArray && count == length)
      {
        final array:Array<Dynamic> = [];
        for (i in 1...length + 1)
        {
          Lua.rawgeti(L, absolute, i);
          array.push(LuaNative.toHaxe(ptr, -1, depth + 1));
          Lua.pop(L, 1);
        }
        return array;
      }
      final object:Dynamic = {};
      Lua.pushnil(L);
      while (Lua.next(L, absolute) != 0)
      {
        final keyType:Int = Lua.type(L, -2);
        var key:String = '';
        if (keyType == Lua.TSTRING) key = hxluajit.wrapper.LuaStrings.read(L, -2) ?? '';
        else if (keyType == Lua.TNUMBER) key = Std.string(Lua.tonumber(L, -2));
        if (key != '') Reflect.setField(object, key, LuaNative.toHaxe(ptr, -1, depth + 1));
        Lua.pop(L, 1);
      }
      return object;
    }
    if (type == Lua.TUSERDATA) return hxluajit.wrapper.LuaObject.toHaxe(L, index);
    if (type == Lua.TFUNCTION)
    {
      final scriptId:Int = stateScriptId(L);
      if (scriptId == 0) return null;
      Lua.pushvalue(L, index);
      return new LuaCallback(scriptId, LuaL.ref(L, Lua.REGISTRYINDEX));
    }
    return null;
  }

  public static function pushValue(ptr:cpp.Pointer<Lua_State>, value:Dynamic, depth:Int):Void
  {
    final L:cpp.RawPointer<Lua_State> = ptr.raw;
    if (value == null || depth > MAX_DEPTH)
    {
      Lua.pushnil(L);
      return;
    }
    if (Std.isOfType(value, Bool))
    {
      Lua.pushboolean(L, value ? 1 : 0);
      return;
    }
    if (Std.isOfType(value, Int))
    {
      final number:Int = value;
      Lua.pushinteger(L, number);
      return;
    }
    if (Std.isOfType(value, Float))
    {
      Lua.pushnumber(L, value);
      return;
    }
    if (Std.isOfType(value, String))
    {
      hxluajit.wrapper.LuaStrings.push(L, value);
      return;
    }
    if (Std.isOfType(value, LuaCallback))
    {
      final callback:LuaCallback = value;
      if (callback.scriptId == stateScriptId(L) && !callback.released) Lua.rawgeti(L, Lua.REGISTRYINDEX, callback.ref);
      else
        Lua.pushnil(L);
      return;
    }
    if (Std.isOfType(value, Array))
    {
      final array:Array<Dynamic> = value;
      Lua.createtable(L, array.length, 0);
      for (i in 0...array.length)
      {
        LuaNative.pushValue(ptr, array[i], depth + 1);
        Lua.rawseti(L, -2, i + 1);
      }
      return;
    }
    if (Std.isOfType(value, haxe.ds.StringMap))
    {
      final map:haxe.ds.StringMap<Dynamic> = value;
      Lua.newtable(L);
      for (key => item in map)
      {
        LuaNative.pushValue(ptr, item, depth + 1);
        Lua.setfield(L, -2, key);
      }
      return;
    }
    if (Std.isOfType(value, hxluajit.wrapper.LuaObject.LuaObjectRef))
    {
      hxluajit.wrapper.LuaObject.push(L, (cast value : hxluajit.wrapper.LuaObject.LuaObjectRef).object);
      return;
    }
    if (Reflect.isObject(value) && Type.getClass(value) == null)
    {
      Lua.newtable(L);
      for (field in Reflect.fields(value))
      {
        LuaNative.pushValue(ptr, Reflect.field(value, field), depth + 1);
        Lua.setfield(L, -2, field);
      }
      return;
    }
    Lua.pushstring(L, Std.string(value));
  }
}
class LuaMulti
{
  public final values:Array<Dynamic>;

  public function new(values:Array<Dynamic>)
  {
    this.values = values;
  }
}

@:access(funkin.modding.lua.LuaScript)
class LuaCallback
{
  public final scriptId:Int;

  final handle:Null<hxluajit.wrapper.LuaHandle>;

  public var ref(get, never):Int;

  public var retained(default, null):Bool = false;

  public var released(get, never):Bool;

  public var alive(get, never):Bool;

  public function new(scriptId:Int, ref:Int)
  {
    this.scriptId = scriptId;
    handle = ref == LuaL.NOREF ? null : LuaScript.byId(scriptId)?.keepRef(ref);
  }

  function get_ref():Int
  {
    return handle?.ref ?? LuaL.NOREF;
  }

  function get_released():Bool
  {
    return ref == LuaL.NOREF;
  }

  /**
   * The function a script passed as a value, in any of the languages.
   */
  public static function from(script:LuaScript, value:Dynamic):Null<LuaCallback>
  {
    if (Std.isOfType(value, LuaCallback)) return cast value;
    return value != null && Reflect.isFunction(value) ? new LuaFunctionCallback(script.id, value) : null;
  }

  function get_alive():Bool
  {
    final script:Null<LuaScript> = LuaScript.byId(scriptId);
    return !released && script != null && !script.closed;
  }

  public function retain():LuaCallback
  {
    retained = true;
    return this;
  }

  public function call(?args:Array<Dynamic>, ?label:String):Dynamic
  {
    final script:Null<LuaScript> = LuaScript.byId(scriptId);
    if (released || script == null || script.closed) return null;
    return script.callRef(ref, args ?? [], label ?? 'callback');
  }

  public function sameAs(other:LuaCallback):Bool
  {
    if (other == null || other.scriptId != scriptId || released || other.released) return false;
    final script:Null<LuaScript> = LuaScript.byId(scriptId);
    if (script == null || script.state == null) return false;
    final L = script.state;
    Lua.rawgeti(L, Lua.REGISTRYINDEX, ref);
    Lua.rawgeti(L, Lua.REGISTRYINDEX, other.ref);
    final same:Bool = Lua.rawequal(L, -1, -2) != 0;
    Lua.pop(L, 2);
    return same;
  }

  public function releaseIfUnused():Void
  {
    if (!retained) release();
  }

  public function release():Void
  {
    if (released) return;
    final script:Null<LuaScript> = LuaScript.byId(scriptId);
    if (script != null && handle != null) script.dropRef(handle);
    retained = false;
  }
}

/**
 * A function of a script that reaches the game as a function, like the ones of LuaJ, Luau and JavaScript.
 */
class LuaFunctionCallback extends LuaCallback
{
  public var fn(default, null):Dynamic;

  public function new(scriptId:Int, fn:Dynamic)
  {
    super(scriptId, LuaL.NOREF);
    this.fn = fn;
  }

  override function get_released():Bool
  {
    return fn == null;
  }

  override public function call(?args:Array<Dynamic>, ?label:String):Dynamic
  {
    final script:Null<LuaScript> = LuaScript.byId(scriptId);
    if (fn == null || script == null || script.closed) return null;
    try
    {
      return Reflect.callMethod(null, fn, args ?? []);
    }
    catch (e:Dynamic)
    {
      script.reportError('${label ?? 'callback'}: $e');
      return null;
    }
  }

  override public function sameAs(other:LuaCallback):Bool
  {
    if (!Std.isOfType(other, LuaFunctionCallback)) return false;
    final otherFn:Dynamic = (cast other : LuaFunctionCallback).fn;
    if (otherFn == fn) return true;
    #if FEATURE_LUAU
    if (hxluau.LuauState.sameFunction(fn, otherFn)) return true;
    #end
    #if FEATURE_PYTHON
    if (extension.python.Python.sameFunction(fn, otherFn)) return true;
    #end
    return false;
  }

  override public function release():Void
  {
    fn = null;
    retained = false;
  }
}
#end
