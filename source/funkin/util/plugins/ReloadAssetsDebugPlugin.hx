package funkin.util.plugins;

import flixel.util.typeLimit.NextState;
import flixel.FlxBasic;
import flixel.FlxG;
import flixel.FlxState;
import flixel.FlxSubState;
import flixel.addons.transition.FlxTransitionableState;
import funkin.ui.transition.preload.hotreload.HotReloadState;
import funkin.ui.transition.preload.hotreload.HotReloadState.HotReloadStateParams;
import funkin.ui.MusicBeatState;
import funkin.ui.MusicBeatSubState;

/**
 * A plugin which adds functionality to press `F5` to reload all game assets, then reload the current state.
 * This is useful for hot reloading assets during development.
 */
@:nullSafety
class ReloadAssetsDebugPlugin extends FlxBasic
{
  public static var hotReloadInProgress:Bool = false;

  static var instance:Null<ReloadAssetsDebugPlugin> = null;

  static var keptBy:Null<FlxState> = null;

  public static function keepKeys(state:FlxState):Void
  {
    keptBy = state;
  }

  public static function reloadNow():Void
  {
    if (instance != null && !hotReloadInProgress) instance.reload(false, #if html5 false #else true #end);
  }

  public static function initialize():Void
  {
    final plugin:ReloadAssetsDebugPlugin = new ReloadAssetsDebugPlugin();
    instance = plugin;
    FlxG.plugins.addPlugin(plugin);

    funkin.ui.transition.preload.hotreload.HotReloadTracker.captureBaseline();
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (keptBy != null && keptBy != FlxG.state) keptBy = null;

    if (!hotReloadInProgress && keptBy == null)
    {
      #if html5
      if (FlxG.keys.justPressed.FIVE && FlxG.keys.pressed.SHIFT)
      #else
      if (FlxG.keys.justPressed.F5)
      #end
      {
        reload(FlxG.keys.pressed.CONTROL, #if html5 false #else !FlxG.keys.pressed.SHIFT #end);
      }

      #if html5
      if (FlxG.keys.justPressed.SEVEN && FlxG.keys.pressed.SHIFT)
      #else
      if (FlxG.keys.justPressed.F7)
      #end
      {
        funkin.assets.cache.FunkinAssetCache.instance.debug_listCachedAssets();
      }
    }
  }

  @:noCompletion
  function reload(scriptOnly:Bool, incremental:Bool):Void
  {
    hotReloadInProgress = true;
    FlxTransitionableState.skipNextTransIn = true;

    var state:Dynamic = cast FlxG.state;
    var isScripted:Bool = state._asc != null;

    var hotReloadParams:HotReloadStateParams = {};
    if (isScripted)
    {
      @:privateAccess
      var path:String = state._asc?.fullyQualifiedName ?? '';
      var constructorArgs:Array<Dynamic> = state._asc?.getConstructorArgs() ?? [];

      trace('Hot-reloading scripted state: ' + path);

      if (Std.isOfType(state, MusicBeatState) || Std.isOfType(state, MusicBeatSubState))
      {
        state.onPreHotReload();

        hotReloadParams = state.getHotReloadParams();
      }
      else
      {
        var newState:Null<FlxState> = null;

        // Just load the scripted FlxState instead.
        var scriptedNextState:NextState = () ->
        {
          if (Std.isOfType(state, FlxState))
          {
            newState = FlxState.scriptInit(path, ...constructorArgs);
          }
          else if (Std.isOfType(state, FlxSubState))
          {
            newState = FlxSubState.scriptInit(path, ...constructorArgs);
          }
          if (newState == null) return new funkin.ui.mainmenu.MainMenuState();
          return newState;
        }

        hotReloadParams = {
          targetState: scriptedNextState
        }
      }
      hotReloadParams.scriptOnly = scriptOnly;
      hotReloadParams.incremental = incremental;
      // Directly switch to HotReloadState; we don't need Transition since HotReloadState handles asset loading.
      FlxG.switchState(() -> new HotReloadState(hotReloadParams));
    }
    else
    {
      @:nullSafety(Off)
      var clsName:Null<String> = Type.getClassName(Type.getClass(state));
      if (clsName != null && funkin.modding.core.CppiaScripts.exists(clsName))
      {
        trace('Hot-reloading compiled state: ' + clsName);
        if (Std.isOfType(state, MusicBeatState) || Std.isOfType(state, MusicBeatSubState)) state.onPreHotReload();
        hotReloadParams = {
          targetState: () ->
          {
            var newState:Null<FlxState> = funkin.modding.core.CppiaScripts.exists(clsName) ? cast funkin.modding.core.CppiaScripts.create(clsName) : null;
            if (newState == null) return new funkin.ui.mainmenu.MainMenuState();
            return newState;
          }
        };
        hotReloadParams.scriptOnly = scriptOnly;
        hotReloadParams.incremental = incremental;
        // Directly switch to HotReloadState; we don't need Transition since HotReloadState handles asset loading.
        FlxG.switchState(() -> new HotReloadState(hotReloadParams));
        return;
      }
      // Fallback to using default params.
      hotReloadParams = {
        targetState: state._constructor
      };

      if (Std.isOfType(state, MusicBeatState) || Std.isOfType(state, MusicBeatSubState))
      {
        state.onPreHotReload();

        // Fetch the custom hot reload params for this state.
        hotReloadParams = state.getHotReloadParams();
      }
      hotReloadParams.scriptOnly = scriptOnly;
      hotReloadParams.incremental = incremental;
      // Directly switch to HotReloadState; we don't need Transition since HotReloadState handles asset loading.
      FlxG.switchState(() -> new HotReloadState(hotReloadParams));
    }
  }
}
