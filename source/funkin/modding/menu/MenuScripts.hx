package funkin.modding.menu;

import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxState;
import flixel.text.FlxText;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import polymod.hscript.ScriptEvents;
import polymod.hscript.ScriptInstances;

class MenuScripts
{
  public static inline final FUNCTION_STOP:String = '__ms_stop';

  public static inline final FUNCTION_CONTINUE:String = '__ms_continue';

  public static var enabled:Bool = true;

  public static final active:Map<String, MenuScripts> = [];

  public static function folders(name:String):Array<String>
  {
    return ['scripts/states/$name', 'data/states/$name', 'states/$name', 'scripts/menus/$name'];
  }

  public static function of(name:String):Null<MenuScripts>
  {
    return active.get(name);
  }

  public final name:String;

  public final state:FlxState;

  public final objects:Map<String, FlxBasic> = [];

  public final tweens:Map<String, FlxTween> = [];

  public final timers:Map<String, FlxTimer> = [];

  public final classes:Array<MenuScript> = [];

  #if FEATURE_LUA
  public final lua:Array<funkin.modding.lua.LuaScript> = [];

  public final hscripts:Array<MenuHScript> = [];

  /**
   * Scripts that were running before the menu and go on after it.
   */
  public final shared:Array<funkin.modding.lua.LuaScript> = [];
  #end

  public var cameras:Null<Array<FlxCamera>> = null;

  public var loaded(default, null):Bool = false;

  public var destroyed(default, null):Bool = false;

  final functions:Map<String, Array<Dynamic>->Dynamic> = [];

  final values:Map<String, Dynamic> = [];

  final messages:Array<FlxText> = [];

  public function new(name:String, state:FlxState)
  {
    this.name = name;
    this.state = state;
  }

  public var count(get, never):Int;

  function get_count():Int
  {
    var total:Int = classes.length;
    #if FEATURE_LUA
    total += lua.length + hscripts.length;
    #end
    return total;
  }

  public function addFunction(name:String, callback:Array<Dynamic>->Dynamic):Void
  {
    functions.set(name, callback);
  }

  public function functionNames():Array<String>
  {
    return [for (key in functions.keys()) key];
  }

  public function callFunction(name:String, args:Array<Dynamic>):Dynamic
  {
    final callback:Null<Array<Dynamic>->Dynamic> = functions.get(name);
    return callback == null ? null : callback(args);
  }

  public function load():MenuScripts
  {
    if (loaded || destroyed || !enabled) return this;
    loaded = true;
    active.set(name, this);
    #if FEATURE_LUAJ
    funkin.modding.lua.luaj.LuaJGlobals.enterMenu(this);
    #end
    #if FEATURE_LUA
    final paths:Array<String> = folders(name);
    for (path in funkin.modding.lua.LuaScriptManager.listScriptPaths(paths))
      loadLua(path);
    for (path in funkin.modding.lua.LuaScriptManager.listScriptPaths(paths, funkin.modding.lua.LuaScriptManager.HSCRIPT_EXTENSIONS))
      loadHScript(path);
    #end
    final stateClass:String = Type.getClassName(Type.getClass(state));
    for (script in ScriptInstances.createAll('funkin.modding.menu.MenuScript', className -> MenuScript.scriptInit(className),
      script -> script.target == '*' || script.target == name || script.target == stateClass))
    {
      script.state = state;
      script.scripts = this;
      classes.push(script);
    }
    return this;
  }

  #if FEATURE_LUA
  public function loadLua(path:String):Null<funkin.modding.lua.LuaScript>
  {
    final source:Null<String> = readText(path);
    if (source == null) return null;
    final script:funkin.modding.lua.LuaScript = new funkin.modding.lua.LuaScript(path, source, s -> MenuLuaFunctions.register(s, this));
    if (script.closed) return null;
    lua.push(script);
    return script;
  }

  public function loadHScript(path:String):Null<MenuHScript>
  {
    final source:Null<String> = readText(path);
    if (source == null) return null;
    final script:MenuHScript = new MenuHScript(this, path);
    if (!script.execute(source)) return null;
    hscripts.push(script);
    return script;
  }
  #end

  #if FEATURE_LUA
  function runners(event:String):Array<funkin.modding.lua.LuaScript>
  {
    #if FEATURE_LUAJ
    if (!funkin.modding.lua.luaj.LuaJGlobals.handles(event)) return lua.concat(shared);
    #end
    return lua.copy();
  }
  #end

  static function readText(path:String):Null<String>
  {
    try
    {
      return openfl.utils.Assets.getText(path);
    }
    catch (_:Dynamic)
    {
      return null;
    }
  }

  public function hook(event:String, ?args:Array<Dynamic>):Bool
  {
    if (!loaded || destroyed) return false;
    final list:Array<Dynamic> = args ?? [];
    var cancelled:Bool = false;
    #if FEATURE_LUA
    for (script in runners(event))
    {
      if (script.closed || !script.exists(event)) continue;
      if (script.call(event, list) == FUNCTION_STOP) cancelled = true;
    }
    for (script in hscripts.copy())
    {
      if (script.closed || !script.exists(event)) continue;
      if (script.call(event, list) == FUNCTION_STOP) cancelled = true;
    }
    #end
    for (script in classes.copy())
    {
      if (!ScriptInstances.has(script, event)) continue;
      final result:Dynamic = ScriptInstances.call(script, event, list);
      if (result == true || result == FUNCTION_STOP) cancelled = true;
    }
    final eventName:String = '$name.$event';
    if (ScriptEvents.has(eventName) && !ScriptEvents.emit(eventName, ([state] : Array<Dynamic>).concat(list))) cancelled = true;
    return cancelled;
  }

  public function call(event:String, ?args:Array<Dynamic>):Dynamic
  {
    if (!loaded || destroyed) return null;
    final list:Array<Dynamic> = args ?? [];
    var result:Dynamic = null;
    #if FEATURE_LUA
    for (script in runners(event))
    {
      if (script.closed || !script.exists(event)) continue;
      final value:Dynamic = script.call(event, list);
      if (value != null) result = value;
    }
    for (script in hscripts.copy())
    {
      if (script.closed || !script.exists(event)) continue;
      final value:Dynamic = script.call(event, list);
      if (value != null) result = value;
    }
    #end
    for (script in classes.copy())
    {
      if (!ScriptInstances.has(script, event)) continue;
      final value:Dynamic = ScriptInstances.call(script, event, list);
      if (value != null) result = value;
    }
    return result;
  }

  public function set(name:String, value:Dynamic):Void
  {
    values.set(name, value);
    #if FEATURE_LUA
    for (script in lua.concat(shared))
      if (!script.closed) script.set(name, value);
    for (script in hscripts)
      if (!script.closed) script.set(name, value);
    #end
  }

  public function getValue(name:String):Dynamic
  {
    return values.get(name);
  }

  public function setObject(tag:String, object:FlxBasic):FlxBasic
  {
    final old:Null<FlxBasic> = objects.get(tag);
    if (old != null && old != object)
    {
      removeObject(tag, true);
    }
    if (cameras != null) object.cameras = cameras;
    objects.set(tag, object);
    return object;
  }

  public function getObject(tag:String):Null<FlxBasic>
  {
    return objects.get(tag);
  }

  public function addObject(tag:String, front:Bool = true, ?index:Int):Bool
  {
    final object:Null<FlxBasic> = objects.get(tag);
    if (object == null) return false;
    state.remove(object, true);
    if (index != null) state.insert(index, object);
    else if (front) state.add(object);
    else
      state.insert(0, object);
    return true;
  }

  public function removeObject(tag:String, destroy:Bool = true):Bool
  {
    final object:Null<FlxBasic> = objects.get(tag);
    if (object == null) return false;
    state.remove(object, true);
    if (destroy)
    {
      FlxTween.cancelTweensOf(object);
      objects.remove(tag);
      object.destroy();
    }
    return true;
  }

  public function startTween(tag:String, target:Dynamic, values:Dynamic, duration:Float, ease:Float->Float):Bool
  {
    if (target == null) return false;
    cancelTween(tag);
    tweens.set(tag, FlxTween.tween(target, values, duration, {
      ease: ease,
      onComplete: _ ->
      {
        tweens.remove(tag);
        hook('onTweenCompleted', [tag]);
      }
    }));
    return true;
  }

  public function startColorTween(tag:String, target:flixel.FlxSprite, duration:Float, from:FlxColor, to:FlxColor, ease:Float->Float):Bool
  {
    if (target == null) return false;
    cancelTween(tag);
    tweens.set(tag, FlxTween.color(target, duration, from, to, {
      ease: ease,
      onComplete: _ ->
      {
        tweens.remove(tag);
        hook('onTweenCompleted', [tag]);
      }
    }));
    return true;
  }

  public function cancelTween(tag:String):Void
  {
    final tween:Null<FlxTween> = tweens.get(tag);
    if (tween == null) return;
    tween.cancel();
    tweens.remove(tag);
  }

  public function startTimer(tag:String, seconds:Float, loops:Int = 1):Void
  {
    cancelTimer(tag);
    timers.set(tag, new FlxTimer().start(seconds, timer ->
    {
      if (timer.finished) timers.remove(tag);
      hook('onTimerCompleted', [tag, timer.elapsedLoops, timer.loopsLeft]);
    }, loops));
  }

  public function cancelTimer(tag:String):Void
  {
    final timer:Null<FlxTimer> = timers.get(tag);
    if (timer == null) return;
    timer.cancel();
    timers.remove(tag);
  }

  public function showMessage(text:String, color:FlxColor = FlxColor.WHITE):Void
  {
    if (destroyed || state.members == null) return;
    for (message in messages)
      message.y += 22;
    final message:FlxText = new FlxText(10, 10, flixel.FlxG.width - 20, text, 16);
    message.setFormat(funkin.assets.Paths.font('ui/fonts/VCR OSD Mono'), 16, color, LEFT, OUTLINE, FlxColor.BLACK);
    message.scrollFactor.set();
    if (cameras != null) message.cameras = cameras;
    state.add(message);
    messages.push(message);
    FlxTween.tween(message, {alpha: 0}, 1.5, {
      startDelay: 5,
      onComplete: _ ->
      {
        messages.remove(message);
        state.remove(message, true);
        message.destroy();
      }
    });
    while (messages.length > 12)
    {
      final old:FlxText = messages.shift();
      state.remove(old, true);
      old.destroy();
    }
  }

  public function destroy():Void
  {
    if (destroyed) return;
    if (loaded) hook('onDestroy');
    destroyed = true;
    if (active.get(name) == this) active.remove(name);
    for (tween in tweens)
      tween.cancel();
    tweens.clear();
    for (timer in timers)
      timer.cancel();
    timers.clear();
    #if FEATURE_LUAJ
    funkin.modding.lua.luaj.LuaJGlobals.leaveMenu(this);
    #end
    #if FEATURE_LUA
    for (script in lua)
      script.close();
    lua.resize(0);
    for (script in hscripts)
      script.close();
    hscripts.resize(0);
    #end
    for (script in classes)
    {
      script.state = null;
      script.scripts = null;
    }
    classes.resize(0);
    for (message in messages)
      FlxTween.cancelTweensOf(message);
    messages.resize(0);
    objects.clear();
    functions.clear();
    values.clear();
  }
}
