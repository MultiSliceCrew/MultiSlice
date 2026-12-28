package funkin.modding.lua.luaj;

#if FEATURE_LUAJ
import flixel.FlxState;
import funkin.modding.lua.LuaScriptManager;
import funkin.modding.menu.MenuLuaFunctions;
import funkin.modding.menu.MenuScripts;

/**
 * The .luajg and .luajgx scripts: they start with the mods and keep running through every menu and song.
 */
@:access(funkin.modding.menu.MenuScripts)
@:access(funkin.modding.lua.LuaScript)
class LuaJGlobals
{
  static final EXTENSIONS:Array<String> = ['.luajg', '.luajgx'];

  static final FOLDERS:Array<String> = ['scripts', 'data/scripts', 'scripts/global'];

  static final OWN_EVENTS:Array<String> = ['onUpdate', 'onBeatHit', 'onStepHit'];

  public static final scripts:Array<LuaScript> = [];

  static var ready:Bool = false;

  static var scope:Null<MenuScripts> = null;

  static var song:Null<LuaScriptManager> = null;

  static var entered:Null<FlxState> = null;

  static var switching:Bool = false;

  public static function reload():Void
  {
    start();
    for (script in scripts.copy())
    {
      script.call('onDestroy');
      script.luaj?.removeAdded();
      script.close();
    }
    scripts.resize(0);
    for (path in LuaScriptManager.listScriptPaths(FOLDERS, EXTENSIONS)) load(path);
  }

  static function start():Void
  {
    if (ready) return;
    ready = true;
    FlxG.signals.preStateSwitch.add(leaveState);
    FlxG.signals.postStateSwitch.add(enterState);
    FlxG.signals.postUpdate.add(update);
    Conductor.beatHit.add(() -> tick('onBeatHit', Conductor.instance.currentBeat));
    Conductor.stepHit.add(() -> tick('onStepHit', Conductor.instance.currentStep));
  }

  static function load(path:String):Void
  {
    final source:Null<String> = MenuScripts.readText(path);
    if (source == null) return;
    final script:LuaScript = new LuaScript(path, source, created ->
    {
      created.isGlobal = true;
      register(created);
    });
    if (script.closed) return;
    scripts.push(script);
    if (song != null) song.shared.push(script);
    else if (scope != null && MenuScripts.active.get(scope.name) == scope) scope.shared.push(script);
    script.call('onCreate');
    if (!script.closed && FlxG.state != null && FlxG.state == entered) script.call('onStateCreatePost', [nameOf(FlxG.state)]);
  }

  static function register(script:LuaScript):Void
  {
    final manager:Null<LuaScriptManager> = song;
    if (manager != null)
    {
      manager.bind(script);
      return;
    }
    if (!switching && (scope == null || scope.state != FlxG.state)) openScope(FlxG.state);
    if (scope != null) MenuLuaFunctions.register(script, scope);
  }

  static function openScope(state:Null<FlxState>):Void
  {
    closeScope();
    if (state == null) return;
    final created:MenuScripts = new MenuScripts(nameOf(state), state);
    created.loaded = true;
    scope = created;
  }

  static function closeScope():Void
  {
    final old:Null<MenuScripts> = scope;
    scope = null;
    if (old == null || old.destroyed || MenuScripts.active.get(old.name) == old) return;
    old.destroy();
  }

  public static function nameOf(state:FlxState):String
  {
    final name:String = Type.getClassName(Type.getClass(state)) ?? '';
    return name.substr(name.lastIndexOf('.') + 1);
  }

  static function rebind():Void
  {
    for (script in scripts.copy())
      if (!script.closed) script.rebind(register);
  }

  /**
   * A song started: the scripts can use its functions and objects until it ends.
   */
  public static function enterSong(manager:LuaScriptManager):Void
  {
    if (scripts.length == 0) return;
    closeScope();
    switching = false;
    song = manager;
    rebind();
    for (script in scripts) manager.shared.push(script);
  }

  public static function leaveSong(manager:LuaScriptManager):Void
  {
    manager.shared.resize(0);
    if (song != manager) return;
    song = null;
    if (!switching) openScope(FlxG.state);
    rebind();
  }

  /**
   * A menu with its own scripts opened: they share the objects and the events.
   */
  public static function enterMenu(menu:MenuScripts):Void
  {
    if (song != null || scripts.length == 0) return;
    closeScope();
    switching = false;
    scope = menu;
    rebind();
    for (script in scripts) menu.shared.push(script);
  }

  public static function leaveMenu(menu:MenuScripts):Void
  {
    menu.shared.resize(0);
    if (scope == menu) scope = null;
  }

  public static inline function handles(event:String):Bool
  {
    return OWN_EVENTS.contains(event);
  }

  static function leaveState():Void
  {
    callAll('onStateSwitch', [FlxG.state == null ? '' : nameOf(FlxG.state)]);
    switching = true;
    if (song != null || scope == null) return;
    closeScope();
    rebind();
  }

  static function enterState():Void
  {
    entered = FlxG.state;
    switching = false;
    if (scripts.length == 0 || FlxG.state == null) return;
    if (song == null && (scope == null || scope.state != FlxG.state))
    {
      openScope(FlxG.state);
      rebind();
    }
    callAll('onStateCreatePost', [nameOf(FlxG.state)]);
  }

  static function update():Void
  {
    if (song == null && !switching) callAll('onUpdate', [FlxG.elapsed]);
  }

  static function tick(event:String, value:Int):Void
  {
    if (song == null && !switching) callAll(event, [value]);
  }

  static function callAll(event:String, args:Array<Dynamic>):Void
  {
    if (scripts.length == 0) return;
    for (script in scripts.copy())
    {
      if (script.closed) scripts.remove(script);
      else
        script.call(event, args);
    }
  }
}
#end
