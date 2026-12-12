package;

import flixel.FlxG;
import flixel.FlxGame;
import flixel.FlxState;
import funkin.PlayerSettings;
import funkin.ui.FullScreenScaleMode;
import funkin.Preferences;
import funkin.ui.debug.FunkinDebugDisplay;
import openfl.Lib;
import openfl.display.Sprite;
import openfl.events.Event;

using funkin.util.AnsiUtil;

/**
 * The main class which initializes HaxeFlixel and starts the game in its initial state.
 */
class Main extends Sprite
{
  public static function main():Void
  {
    Lib.current.addChild(new Main());
  }

  public function new()
  {
    super();

    #if android
    funkin.util.CLIUtil.resetWorkingDir();
    #end

    #if ios
    ios.app.CrashReporter.install();
    ios.app.CrashReporter.setContext('starting');
    #end

    #if (linux && extension_linuxtools)
    final crashFolder:String = extension.linuxtools.XdgPaths.state('multislice');
    try
    {
      if (!sys.FileSystem.exists(crashFolder)) sys.FileSystem.createDirectory(crashFolder);
    }
    catch (_:Dynamic) {}
    extension.linuxtools.CrashHandler.install(crashFolder + '/native-crash.log');
    #end

    #if (cpp && mobile)
    lime.addons.GcTuner.balancedFreePercent = 50;
    #end
    lime.addons.GcTuner.apply(BALANCED, true);

    if (stage != null)
    {
      init();
    }
    else
    {
      addEventListener(Event.ADDED_TO_STAGE, init);
    }
  }

  function init(?event:Event):Void
  {
    if (hasEventListener(Event.ADDED_TO_STAGE))
    {
      removeEventListener(Event.ADDED_TO_STAGE, init);
    }

    setupGame();
  }

  /**
   * The debug display at the top left.
   */
  public static var debugDisplay:FunkinDebugDisplay;

  public static var debugDisplayMinY:Float = 0;

  public static function reserveTopArea(gameBottom:Float):Void
  {
    if (FlxG.game == null || FlxG.scaleMode == null) return;
    debugDisplayMinY = gameBottom * FlxG.scaleMode.scale.y + FlxG.game.y;
  }

  function setupGame():Void
  {
    #if linux
    try
    {
      if (lime.app.Application.current?.window != null) lime.app.Application.current.window.setIcon(new ApplicationIcon());
    }
    catch (e:Dynamic) {}
    #end

    // addChild gets called by the user settings code.
    debugDisplay = new FunkinDebugDisplay(10, 10, 0xFFFFFF);

    // Add this signal so the player can toggle the debug display using a hotkey.
    FlxG.signals.postUpdate.add(handleDebugDisplayKeys);

    #if mobile
    FlxG.signals.postUpdate.add(() -> if (FlxG.mouse.visible) FlxG.mouse.visible = false);
    #end

    // Add this signal so we can reposition and resize the memory and fps counter.
    FlxG.signals.preUpdate.add(repositionCounters.bind(true));
    FlxG.signals.preStateSwitch.add(() -> debugDisplayMinY = 0);

    // Force a `FunkinCamera` to be the default camera.
    // This allows the blend mode shader to work everywhere.
    untyped FlxG.cameras = new funkin.graphics.FunkinCameraFrontEnd();

    // Use the existent instance of the game,
    // if it doesnt exist just create it as before,
    // should NEVER be the case to create it again though.
    final game:FlxGame = FlxG.game != null ? FlxG.game : funkin.FunkinGame.init();

    #if desktop
    @:privateAccess
    game._startFullscreen = FlxG.stage.window.fullscreen;
    #end

    // FlxG.game._customSoundTray wants just the class, it calls new from
    // create() in there, which gets called when it's added to the stage
    // which is why it needs to be added before addChild(game) here
    @:privateAccess
    game._customSoundTray = funkin.ui.options.FunkinSoundTray;

    addChild(game);

    #if mobile
    if (game.soundTray == null)
    {
      final tray = new funkin.ui.options.FunkinSoundTray();
      @:privateAccess game.soundTray = tray;
      game.addChild(tray);
    }
    #end

    #if FEATURE_DEBUG_FUNCTIONS
    #if !FLX_NO_DEBUG game.debugger.interaction.addTool(new funkin.util.TrackerToolButtonUtil()); #end
    funkin.util.macro.ConsoleMacro.init();
    #end

    #if !html5
    FlxG.scaleMode = new FullScreenScaleMode(#if mobile funkin.Preferences.screenStyle == 'Full' #else false #end);
    #end

    // Reposition and resize the memory and fps counter without lerping.
    repositionCounters(false);

    #if hxcpp_debug_server
    trace('hxcpp_debug_server is enabled! You can now connect to the game with a debugger.');
    #else
    trace('hxcpp_debug_server is disabled! This build does not support debugging.');
    #end
  }

  var bgfxStatsShown:Bool = false;

  function handleDebugDisplayKeys():Void
  {
    if (PlayerSettings.player1.controls == null || !PlayerSettings.player1.controls.check(DEBUG_DISPLAY)) return;

    var nextMode:DebugDisplayMode;

    switch (Preferences.debugDisplay)
    {
      case DebugDisplayMode.Off if (bgfxStatsShown):
        bgfxStatsShown = false;
        #if lime_bgfx
        lime.graphics.bgfx.BGFX.setDebug(0);
        #end
        return;
      case DebugDisplayMode.Off:
        nextMode = DebugDisplayMode.Simple;
        #if lime_bgfx
        lime.graphics.bgfx.BGFX.setDebug(0);
        #end
      case DebugDisplayMode.Simple:
        #if lime_bgfx
        lime.graphics.bgfx.BGFX.setDebug(0);
        #end
        nextMode = DebugDisplayMode.Audio;
      case DebugDisplayMode.Audio:
        nextMode = DebugDisplayMode.System;
      case DebugDisplayMode.System:
        nextMode = DebugDisplayMode.Advanced;
      case DebugDisplayMode.Advanced:
        #if lime_bgfx
        lime.graphics.bgfx.BGFX.setDebug(lime.graphics.bgfx.BGFX.DEBUG_STATS);
        bgfxStatsShown = true;
        #end
        nextMode = DebugDisplayMode.Off;
    }

    Preferences.debugDisplay = nextMode;
  }

  function repositionCounters(lerp:Bool):Void
  {
    // Calling this so it gets scaled based on the resolution of the game and device's resolution.
    var scale:Float = Math.max(Math.min(FlxG.stage.stageWidth / FlxG.width, FlxG.stage.stageHeight / FlxG.height), 1);

    if (debugDisplay != null)
    {
      debugDisplay.scaleX = debugDisplay.scaleY = scale;

      if (FlxG.game != null)
      {
        final thypos:Float = Math.max(
          Math.max(FullScreenScaleMode.notchSize.x, FullScreenScaleMode.hasFakeCutouts ? FullScreenScaleMode.cutoutSize.x / 2 : 0),
          10 * scale
        );

        if (lerp)
        {
          debugDisplay.x = flixel.math.FlxMath.lerp(debugDisplay.x, thypos, FlxG.elapsed * 3);
        }
        else
        {
          debugDisplay.x = thypos;
        }

        final targetY:Float = debugDisplayMinY > 0 ? debugDisplayMinY + 6 * scale : 10 * scale;
        debugDisplay.y = lerp ? flixel.math.FlxMath.lerp(debugDisplay.y, targetY, Math.min(FlxG.elapsed * 12, 1)) : targetY;
      }
    }
  }
}
