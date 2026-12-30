package;

import flixel.FlxG;
import flixel.FlxGame;
import flixel.FlxState;
import funkin.PlayerSettings;
import funkin.ui.scaling.FullScreenScaleMode;
import funkin.Preferences;
import funkin.ui.debug.FunkinDebugDisplay;
import openfl.Lib;
import openfl.display.Sprite;
import openfl.events.Event;

using funkin.util.logging.AnsiUtil;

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
    funkin.util.system.CLIUtil.resetWorkingDir();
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
    extension.linuxtools.Usage.raiseOpenFilesLimit();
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

  /**
   * The corner of the screen where the debug display goes. It goes back to the top left on every screen change.
   */
  public static var debugDisplayAnchor:DebugDisplayAnchor = TOP_LEFT;

  /**
   * Space to leave between the debug display and the borders of the screen, in game pixels.
   */
  public static var debugDisplayMargin:flixel.math.FlxPoint = new flixel.math.FlxPoint();

  static var debugDisplayBar:Float = 0;

  /**
   * Puts the debug display in one line inside a bar of this height at the top of the screen, so it doesn't cover an editor.
   * It only changes the simple display, and lasts until the next screen.
   */
  public static function debugDisplayInBar(height:Float):Void
  {
    debugDisplayBar = height;
  }

  /**
   * How much space a bar at the top of the screen has to leave at its left for the debug display, in game pixels.
   * `null` when nothing is in the way.
   * @param onlyInBar Counts it only when it is inside the bar, see `debugDisplayInBar`.
   */
  public static function debugDisplayPadding(onlyInBar:Bool = false):Null<Float>
  {
    if (onlyInBar && (debugDisplay == null || !debugDisplay.compact)) return null;
    if (Preferences.debugDisplay == DebugDisplayMode.Off || debugDisplay == null || debugDisplayAnchor != TOP_LEFT) return null;
    return (debugDisplay.x + debugDisplay.panelWidth * debugDisplay.scaleX) / Math.max(0.01, FlxG.scaleMode.scale.x) + 12;
  }

  public static function debugDisplayBottom(leftSide:Bool):Null<Float>
  {
    if (Preferences.debugDisplay == DebugDisplayMode.Off || debugDisplay == null) return null;
    if (debugDisplayAnchor != (leftSide ? TOP_LEFT : TOP_RIGHT)) return null;
    final top:Float = FlxG.game == null ? 0 : FlxG.game.y;
    return (debugDisplay.y + debugDisplay.panelHeight * debugDisplay.scaleY - top) / Math.max(0.01, FlxG.scaleMode.scale.y);
  }

  public static function reserveTopArea(gameBottom:Float):Void
  {
    if (FlxG.game == null || FlxG.scaleMode == null) return;
    debugDisplayMinY = gameBottom * FlxG.scaleMode.scale.y + FlxG.game.y;
  }

  function setupGame():Void
  {
    #if (linux && !switch)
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
    FlxG.signals.preStateSwitch.add(() -> {
      debugDisplayMinY = 0;
      debugDisplayAnchor = TOP_LEFT;
      debugDisplayBar = 0;
      debugDisplayMargin.set();
    });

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
    #if !FLX_NO_DEBUG game.debugger.interaction.addTool(new funkin.util.debug.TrackerToolButtonUtil()); #end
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
        nextMode = DebugDisplayMode.Input;
      case DebugDisplayMode.Input:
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

  /**
   * How big the debug display is drawn. On desktop it follows the window size compared to the game.
   * On phones and tablets it follows the screen density, so the text has about the same physical size
   * on every device, and it shrinks when the panel would take too much of a small screen.
   */
  public static function debugDisplayScale():Float
  {
    final stageWidth:Float = FlxG.stage.stageWidth;
    final stageHeight:Float = FlxG.stage.stageHeight;
    #if mobile
    final density:Float = FlxG.screen.dpi / flixel.system.FlxScreen.DEFAULT_DPI;
    var scale:Float = density * (FlxG.screen.isTablet ? 0.85 : 1);
    scale = Math.min(scale, stageWidth * 0.42 / DEBUG_PANEL_WIDTH);
    scale = Math.min(scale, stageHeight * 0.5 / DEBUG_PANEL_HEIGHT);
    return Math.max(scale, 1);
    #else
    return Math.max(Math.min(stageWidth / FlxG.width, stageHeight / FlxG.height), 1);
    #end
  }

  static inline var DEBUG_PANEL_WIDTH:Float = 420;
  static inline var DEBUG_PANEL_HEIGHT:Float = 330;

  function repositionCounters(lerp:Bool):Void
  {
    final scale:Float = debugDisplayScale();

    if (debugDisplay != null)
    {
      debugDisplay.compact = debugDisplayBar > 0 && Preferences.debugDisplay == DebugDisplayMode.Simple;
      if (debugDisplay.compact && FlxG.game != null)
      {
        final gameScale:Float = FlxG.scaleMode.scale.y;
        debugDisplay.scaleX = debugDisplay.scaleY = gameScale;
        debugDisplay.x = FlxG.game.x + Math.max(FullScreenScaleMode.notchSize.x, 8 * gameScale);
        debugDisplay.y = FlxG.game.y + (debugDisplayBar - debugDisplay.panelHeight) / 2 * gameScale;
        return;
      }
      debugDisplay.scaleX = debugDisplay.scaleY = scale;

      if (FlxG.game != null)
      {
        final notch:Float = Math.max(FullScreenScaleMode.notchSize.x, FullScreenScaleMode.hasFakeCutouts ? FullScreenScaleMode.cutoutSize.x / 2 : 0);
        final marginX:Float = debugDisplayMargin.x * FlxG.scaleMode.scale.x;
        final marginY:Float = debugDisplayMargin.y * FlxG.scaleMode.scale.y;
        final right:Bool = debugDisplayAnchor == TOP_RIGHT || debugDisplayAnchor == BOTTOM_RIGHT;
        final bottom:Bool = debugDisplayAnchor == BOTTOM_LEFT || debugDisplayAnchor == BOTTOM_RIGHT;

        var targetX:Float = Math.max(notch, 10 * scale) + marginX;
        if (right) targetX = FlxG.stage.stageWidth - targetX - debugDisplay.panelWidth * scale;
        var targetY:Float = (debugDisplayMinY > 0 ? debugDisplayMinY + 6 * scale : 10 * scale) + marginY;
        if (bottom) targetY = FlxG.stage.stageHeight - 10 * scale - marginY - debugDisplay.panelHeight * scale;

        final far:Bool = Math.abs(targetX - debugDisplay.x) > 200 || Math.abs(targetY - debugDisplay.y) > 200;
        if (lerp && !far)
        {
          debugDisplay.x = flixel.math.FlxMath.lerp(debugDisplay.x, targetX, Math.min(FlxG.elapsed * 12, 1));
          debugDisplay.y = flixel.math.FlxMath.lerp(debugDisplay.y, targetY, Math.min(FlxG.elapsed * 12, 1));
        }
        else
        {
          debugDisplay.x = targetX;
          debugDisplay.y = targetY;
        }
      }
    }
  }
}

enum abstract DebugDisplayAnchor(Int)
{
  var TOP_LEFT;
  var TOP_RIGHT;
  var BOTTOM_LEFT;
  var BOTTOM_RIGHT;
}
