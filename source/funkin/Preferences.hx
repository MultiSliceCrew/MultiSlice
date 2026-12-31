package funkin;

#if FEATURE_TOUCH_CONTROLS
import funkin.touch.ui.FunkinHitbox;
#end
#if FEATURE_MOBILE_IAP
import funkin.util.mobile.InAppPurchasesUtil;
#end
import funkin.save.Save;
import funkin.util.system.WindowUtil;
import funkin.util.system.WindowUtil.NVIDIAReflex;
#if lime_bgfx
import lime.graphics.bgfx.BGFXRendererType;
#end
#if android
import androidmanager.os.Build;
import androidmanager.os.Build.VERSION;
import androidmanager.os.Build.VERSION_CODES;
#end
import funkin.util.system.HapticUtil.HapticsMode;
import funkin.ui.debug.FunkinDebugDisplay.DebugDisplayMode;
#if FEATURE_DISCORD_RPC
import funkin.api.discord.DiscordClient;
#end

/**
 * A core class which provides a store of user-configurable, globally relevant values.
 */
@:nullSafety
class Preferences
{
  /**
   * FPS
   * Always the refresh rate of the display on mobile, or 60 on web.
   * @default `60`
   */
  public static var framerate(get, set):Int;

  static function get_framerate():Int
  {
    #if web
    return 60;
    #elseif mobile
    var saved:Null<Int> = Save?.instance?.options?.framerate;
    if (saved != null && saved >= 30) return saved;
    var refreshRate:Int = Math.round(FlxG.stage.window.displayMode.refreshRate);
    return refreshRate < 60 ? 60 : refreshRate;
    #else
    return Save?.instance?.options?.framerate ?? 60;
    #end
  }

  static function set_framerate(value:Int):Int
  {
    #if web
    return 60;
    #else
    var save:Save = Save.instance;
    save.options.framerate = value;
    Save.system.flush();

    if (!unlockedFramerate)
    {
      FlxG.updateFramerate = value;
      FlxG.drawFramerate = value;
    }

    return value;
    #end
  }

  /**
   * Whether some particularly foul language is displayed.
   * @default `true`
   */
  public static var naughtyness(get, set):Bool;

  static function get_naughtyness():Bool
  {
    #if NO_FEATURE_NAUGHTYNESS
    return false;
    #else
    return Save?.instance?.options?.naughtyness ?? true;
    #end
  }

  static function set_naughtyness(value:Bool):Bool
  {
    #if NO_FEATURE_NAUGHTYNESS
    return false;
    #else
    var save:Save = Save.instance;
    save.options.naughtyness = value;
    Save.system.flush();
    return value;
    #end
  }

  /**
   * If enabled, the strumline is at the bottom of the screen rather than the top.
   * @default `false`
   */
  public static var downscroll(get, set):Bool;

  static function get_downscroll():Bool
  {
    final defaultValue:Bool = #if FEATURE_TOUCH_CONTROLS true #else false #end;
    return Save?.instance?.options?.downscroll ?? defaultValue;
  }

  static function set_downscroll(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.downscroll = value;
    Save.system.flush();
    return value;
  }

  public static var hitsoundVolume(get, set):Int;

  static function get_hitsoundVolume():Int
  {
    return Save?.instance?.options?.hitsoundVolume ?? 0;
  }

  static function set_hitsoundVolume(value:Int):Int
  {
    var save:Save = Save.instance;
    save.options.hitsoundVolume = value;
    Save.system.flush();
    return value;
  }

  public static var volumeButtons(get, set):String;

  static function get_volumeButtons():String
  {
    return Save?.instance?.options?.volumeButtons ?? 'Game';
  }

  static function set_volumeButtons(value:String):String
  {
    Save.instance.options.volumeButtons = value;
    Save.system.flush();
    #if android
    funkin.external.android.VolumeKeyUtil.setEnabled(value == 'Game');
    #end
    return value;
  }

  public static var musicVolume(get, set):Int;

  static function get_musicVolume():Int
  {
    return Save?.instance?.options?.musicVolume ?? 100;
  }

  static function set_musicVolume(value:Int):Int
  {
    Save.instance.options.musicVolume = value;
    Save.system.flush();
    funkin.audio.engine.AudioMix.refresh();
    return value;
  }

  public static var sfxVolume(get, set):Int;

  static function get_sfxVolume():Int
  {
    return Save?.instance?.options?.sfxVolume ?? 100;
  }

  static function set_sfxVolume(value:Int):Int
  {
    Save.instance.options.sfxVolume = value;
    Save.system.flush();
    funkin.audio.engine.AudioMix.refresh();
    return value;
  }

  public static var vocalsVolume(get, set):Int;

  static function get_vocalsVolume():Int
  {
    return Save?.instance?.options?.vocalsVolume ?? 100;
  }

  static function set_vocalsVolume(value:Int):Int
  {
    Save.instance.options.vocalsVolume = value;
    Save.system.flush();
    funkin.audio.engine.AudioMix.refresh();
    return value;
  }

  public static var practiceMode(get, set):Bool;

  static function get_practiceMode():Bool
  {
    return Save?.instance?.options?.practiceMode ?? false;
  }

  static function set_practiceMode(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.practiceMode = value;
    Save.system.flush();
    return value;
  }

  public static var botplayMode(get, set):Bool;

  static function get_botplayMode():Bool
  {
    return Save?.instance?.options?.botplayMode ?? false;
  }

  static function set_botplayMode(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.botplayMode = value;
    Save.system.flush();
    return value;
  }

  public static var antiCrash(get, set):Bool;

  static function get_antiCrash():Bool
  {
    return true;
  }

  static function set_antiCrash(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.antiCrash = value;
    Save.system.flush();
    funkin.util.logging.AntiCrash.syncSafety();
    return value;
  }

  public static var modcharts(get, set):Bool;

  static function get_modcharts():Bool
  {
    return Save?.instance?.options?.modcharts ?? true;
  }

  static function set_modcharts(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.modcharts = value;
    Save.system.flush();
    return value;
  }

  public static var opponentNotes(get, set):Bool;

  static function get_opponentNotes():Bool
  {
    return Save?.instance?.options?.opponentNotes ?? true;
  }

  static function set_opponentNotes(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.opponentNotes = value;
    Save.system.flush();
    return value;
  }

  public static var ghostTapping(get, set):Bool;

  static function get_ghostTapping():Bool
  {
    return Save?.instance?.options?.ghostTapping ?? false;
  }

  static function set_ghostTapping(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.ghostTapping = value;
    Save.system.flush();
    return value;
  }

  public static var middlescroll(get, set):Bool;

  static function get_middlescroll():Bool
  {
    return Save?.instance?.options?.middlescroll ?? false;
  }

  static function set_middlescroll(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.middlescroll = value;
    Save.system.flush();
    return value;
  }

  /**
   * If disabled, flashing lights in the main menu and other areas will be less intense.
   * @default `true`
   */
  public static var flashingLights(get, set):Bool;

  static function get_flashingLights():Bool
  {
    return Save?.instance?.options?.flashingLights ?? true;
  }

  static function set_flashingLights(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.flashingLights = value;
    Save.system.flush();
    return value;
  }

  /**
   * If disabled, the camera bump synchronized to the beat.
   * @default `false`
   */
  public static var zoomCamera(get, set):Bool;

  static function get_zoomCamera():Bool
  {
    return Save?.instance?.options?.zoomCamera ?? true;
  }

  static function set_zoomCamera(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.zoomCamera = value;
    Save.system.flush();
    return value;
  }

  /**
   * If enabled, an FPS and memory counter will be displayed even if this is not a debug build.
   * Always disabled on release mobile builds.
   * @default `Off`
   */
  public static var debugDisplay(get, set):DebugDisplayMode;

  static function get_debugDisplay():DebugDisplayMode
  {
    #if NO_FEATURE_DEBUG_DISPLAY
    return DebugDisplayMode.Off;
    #else
    return Save?.instance?.options?.debugDisplay ?? 'Off';
    #end
  }

  static function set_debugDisplay(value:DebugDisplayMode):DebugDisplayMode
  {
    #if NO_FEATURE_DEBUG_DISPLAY
    return DebugDisplayMode.Off;
    #else
    if (value != Save.instance.options.debugDisplay) setDebugDisplayMode(value);

    var save = Save.instance;
    save.options.debugDisplay = value;
    Save.system.flush();
    return value;
    #end
  }

  /**
   * Opacity of the debug display's background.
   * @default `50`
   */
  public static var debugDisplayBGOpacity(get, set):Int;

  static function get_debugDisplayBGOpacity():Int
  {
    return Save?.instance?.options?.debugDisplayBGOpacity ?? 50;
  }

  static function set_debugDisplayBGOpacity(value:Int):Int
  {
    setDebugDisplayBGOpacity(value / 100);

    var save:Save = Save.instance;
    save.options.debugDisplayBGOpacity = value;
    Save.system.flush();
    return value;
  }

  /**
   * If enabled, haptic feedback will be enabled.
   * @default `All`
   */
  public static var hapticsMode(get, set):HapticsMode;

  static function get_hapticsMode():HapticsMode
  {
    var value = Save?.instance?.options?.hapticsMode ?? 'All';

    return switch (value)
    {
      case 'None':
        HapticsMode.NONE;
      case 'Notes Only':
        HapticsMode.NOTES_ONLY;
      case 'Menus Only':
        HapticsMode.MENUS_ONLY;
      default:
        HapticsMode.ALL;
    };
  }

  static function set_hapticsMode(value:HapticsMode):HapticsMode
  {
    var string;

    switch (value)
    {
      case HapticsMode.NONE:
        string = 'None';
      case HapticsMode.NOTES_ONLY:
        string = 'Notes Only';
      case HapticsMode.MENUS_ONLY:
        string = 'Menus Only';
      default:
        string = 'All';
    };

    var save:Save = Save.instance;
    save.options.hapticsMode = string;
    Save.system.flush();
    return value;
  }

  /**
   * Multiplier of intensity for all the haptic feedback effects.
   * @default `2.5`
   */
  public static var hapticsIntensityMultiplier(get, set):Float;

  static function get_hapticsIntensityMultiplier():Float
  {
    return Save?.instance?.options?.hapticsIntensityMultiplier ?? 1;
  }

  static function set_hapticsIntensityMultiplier(value:Float):Float
  {
    var save:Save = Save.instance;
    save.options.hapticsIntensityMultiplier = value;
    Save.system.flush();
    return value;
  }

  public static var stickerSpeed(get, set):String;

  static function get_stickerSpeed():String
  {
    return Save?.instance?.options?.stickerSpeed ?? 'Normal';
  }

  static function set_stickerSpeed(value:String):String
  {
    Save.instance.options.stickerSpeed = value;
    Save.system.flush();
    return value;
  }

  public static var loadingScreen(get, set):String;

  static function get_loadingScreen():String
  {
    return Save?.instance?.options?.loadingScreen ?? 'Funkay';
  }

  static function set_loadingScreen(value:String):String
  {
    Save.instance.options.loadingScreen = value;
    Save.system.flush();
    return value;
  }

  public static var hapticsFeel(get, set):String;

  static function get_hapticsFeel():String
  {
    return Save?.instance?.options?.hapticsFeel ?? 'Normal';
  }

  static function set_hapticsFeel(value:String):String
  {
    Save.instance.options.hapticsFeel = value;
    Save.system.flush();
    return value;
  }

  public static var hapticsHoldNotes(get, set):Bool;

  static function get_hapticsHoldNotes():Bool
  {
    return Save?.instance?.options?.hapticsHoldNotes ?? true;
  }

  static function set_hapticsHoldNotes(value:Bool):Bool
  {
    Save.instance.options.hapticsHoldNotes = value;
    Save.system.flush();
    return value;
  }

  public static var hapticsOnMiss(get, set):Bool;

  static function get_hapticsOnMiss():Bool
  {
    return Save?.instance?.options?.hapticsOnMiss ?? false;
  }

  static function set_hapticsOnMiss(value:Bool):Bool
  {
    Save.instance.options.hapticsOnMiss = value;
    Save.system.flush();
    return value;
  }

  public static var hapticsOpponent(get, set):Bool;

  static function get_hapticsOpponent():Bool
  {
    return Save?.instance?.options?.hapticsOpponent ?? false;
  }

  static function set_hapticsOpponent(value:Bool):Bool
  {
    Save.instance.options.hapticsOpponent = value;
    Save.system.flush();
    return value;
  }

  /**
   * If enabled, the game will automatically pause when tabbing out.
   * Always enabled on mobile.
   * @default `true`
   */
  public static var autoPause(get, set):Bool;

  static function get_autoPause():Bool
  {
    #if mobile
    return false;
    #else
    return Save?.instance?.options?.autoPause ?? true;
    #end
  }

  static function set_autoPause(value:Bool):Bool
  {
    #if mobile
    return false;
    #else
    if (value != Save.instance.options.autoPause) FlxG.autoPause = value;

    var save:Save = Save.instance;
    save.options.autoPause = value;
    Save.system.flush();
    return value;
    #end
  }

  /**
   * If enabled, the game will automatically launch in fullscreen on startup.
   * @default `true`
   */
  public static var autoFullscreen(get, set):Bool;

  static function get_autoFullscreen():Bool
  {
    return Save?.instance?.options?.autoFullscreen ?? true;
  }

  static function set_autoFullscreen(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.autoFullscreen = value;
    Save.system.flush();
    return value;
  }

  /**
   * A global audio offset in milliseconds.
   * This is used to sync the audio.
   * @default `0`
   */
  public static var globalOffset(get, set):Int;

  static function get_globalOffset():Int
  {
    return Save?.instance?.options?.globalOffset ?? 0;
  }

  static function set_globalOffset(value:Int):Int
  {
    var save:Save = Save.instance;
    save.options.globalOffset = value;
    Save.system.flush();
    return value;
  }

  /**
   * If enabled, the game will utilize VSync (or adaptive VSync) on startup.
   * @default `OFF`
   */
  public static var vsyncMode(get, set):lime.ui.WindowVSyncMode;

  static function get_vsyncMode():lime.ui.WindowVSyncMode
  {
    #if (mobile || web)
    return lime.ui.WindowVSyncMode.OFF;
    #else
    var value = Save?.instance?.options?.vsyncMode ?? 'Off';

    return switch (value)
    {
      case 'Off':
        lime.ui.WindowVSyncMode.OFF;
      case 'On':
        lime.ui.WindowVSyncMode.ON;
      case 'Adaptive':
        #if lime_bgfx
        lime.ui.WindowVSyncMode.OFF;
        #else
        lime.ui.WindowVSyncMode.ADAPTIVE;
        #end
      default:
        lime.ui.WindowVSyncMode.OFF;
    };
    #end
  }

  static function set_vsyncMode(value:lime.ui.WindowVSyncMode):lime.ui.WindowVSyncMode
  {
    #if (mobile || web)
    return lime.ui.WindowVSyncMode.OFF;
    #else
    var string;

    switch (value)
    {
      case lime.ui.WindowVSyncMode.OFF:
        string = 'Off';
      case lime.ui.WindowVSyncMode.ON:
        string = 'On';
      case lime.ui.WindowVSyncMode.ADAPTIVE:
        #if lime_bgfx
        value = lime.ui.WindowVSyncMode.OFF;
        string = 'Off';
        #else
        string = 'Adaptive';
        #end
      default:
        string = 'Off';
    };

    WindowUtil.setVSyncMode(value);

    var save:Save = Save.instance;
    save.options.vsyncMode = string;
    Save.system.flush();
    return value;
    #end
  }

  /**
   * The NVIDIA Reflex Low Latency mode used on supported hardware.
   * @default `OFF`
   */
  public static var nvReflex(get, set):NVIDIAReflex;

  static function get_nvReflex():NVIDIAReflex
  {
    #if (mobile || web)
    return NVIDIAReflex.OFF;
    #else
    return switch (Save?.instance?.options?.nvReflex ?? 'Off')
    {
      case 'On':
        NVIDIAReflex.ON;
      case 'Boost':
        NVIDIAReflex.BOOST;
      default:
        NVIDIAReflex.OFF;
    };
    #end
  }

  static function set_nvReflex(value:NVIDIAReflex):NVIDIAReflex
  {
    #if (mobile || web)
    return NVIDIAReflex.OFF;
    #else
    var string = switch (value)
    {
      case NVIDIAReflex.ON:
        'On';
      case NVIDIAReflex.BOOST:
        'Boost';
      default:
        'Off';
    };

    WindowUtil.setReflexMode(value);

    var save:Save = Save.instance;
    save.options.nvReflex = string;
    Save.system.flush();
    return value;
    #end
  }

  #if lime_bgfx
  /**
   * The renderers to exclude from the list.
  **/
  static final BLACKLISTED_RENDERERS:Array<BGFXRendererType> = [
    #if mac BGFXRendererType.VULKAN, #end // does not work without libMoltenVk.dylib which we don't ship
    BGFXRendererType.DIRECT3D12, // actually slower, unstable, and we actually don't need it
    BGFXRendererType.WEBGPU // no questions needed
  ];

  public static var renderer(get, set):String;

  static function get_renderer():String
  {
    var value:String = Save?.instance?.options?.renderer ?? getRendererName(COUNT);

    return getAvailableRendererNames().contains(value) ? value : getRendererName(COUNT);
  }

  static function set_renderer(value:String):String
  {
    if (!getAvailableRendererNames().contains(value)) value = getRendererName(COUNT);

    var save:Save = Save.instance;
    save.options.renderer = value;
    save.flush();
    return value;
  }

  public static function getAvailableRenderers():Array<BGFXRendererType>
  {
    #if (lime_cffi && !macro)
    @:privateAccess
    var supported:Array<BGFXRendererType> = lime._internal.backend.native.NativeCFFI.lime_bgfx_get_supported_renderers();
    for (renderer in BLACKLISTED_RENDERERS) supported.remove(renderer);
    return [BGFXRendererType.COUNT].concat(supported.filter((type) -> getRendererName(type) != 'N/A'));
    #else
    return [];
    #end
  }

  public static function getAvailableRendererNames():Array<String>
  {
    return[for (type in getAvailableRenderers()) getRendererName(type)];
  }

  /**
   * Set the renderer that the game would use.
   * Must be called before the window is created.
   */
  public static function applyRenderer(value:String):Void
  {
    final rendererHint = lime.system.System.getHint('LIME_BGFX_RENDERER');
    if (rendererHint != null && rendererHint.length >= 0)
    {
      trace('$rendererHint was chosen as the renderer externally. ignoring the game\'s option.');
      return;
    }

    if (getRendererType(value) != COUNT) lime.system.System.setHint('LIME_BGFX_RENDERER', value.toLowerCase());
    #if android
    else
    {
      var isMT:Bool = false;
      if (VERSION.SDK_INT >= VERSION_CODES.S) isMT = Build.SOC_MANUFACTURER.toLowerCase().startsWith('mediatek');
      else
        isMT = Build.HARDWARE.toLowerCase().startsWith('mt');

      if (isMT) lime.system.System.setHint('LIME_BGFX_RENDERER', 'opengles');
    }
    #end
  }

  public static function getRendererName(value:BGFXRendererType):String
  {
    return switch (value)
    {
      case DIRECT3D11:
        'Direct3D11';
      case METAL:
        'Metal';
      case OPENGLES:
        'OpenGLES';
      case OPENGL:
        'OpenGL';
      case VULKAN:
        'Vulkan';
      case COUNT:
        'Auto';
      default:
        'N/A';
    };
  }

  public static function getRendererType(value:String):BGFXRendererType
  {
    return switch (value)
    {
      case 'Direct3D11':
        DIRECT3D11;
      case 'Metal':
        METAL;
      case 'OpenGLES':
        OPENGLES;
      case 'OpenGL':
        OPENGL;
      case 'Vulkan':
        VULKAN;
      default:
        COUNT;
    };
  }
  #end

  public static var unlockedFramerate(get, set):Bool;

  static function get_unlockedFramerate():Bool
  {
    #if web
    return false;
    #else
    return Save?.instance?.options?.unlockedFramerate ?? false;
    #end
  }

  static function set_unlockedFramerate(value:Bool):Bool
  {
    #if web
    return false;
    #else
    if (value != Save.instance.options.unlockedFramerate)
    {
      toggleFramerateCap(value);
    }

    var save:Save = Save.instance;
    save.options.unlockedFramerate = value;
    Save.system.flush();
    return value;
    #end
  }

  public static var enabledDiscordRPC(get, set):Bool;

  static function get_enabledDiscordRPC():Bool
  {
    return Save?.instance?.options?.enabledDiscordRPC ?? true;
  }

  static function set_enabledDiscordRPC(value:Bool):Bool
  {
    #if FEATURE_DISCORD_RPC
    toggleDiscordRPC(value);
    #end

    var save:Save = Save.instance;
    save.options.enabledDiscordRPC = value;
    Save.system.flush();
    return value;
  }

  #if FEATURE_DISCORD_RPC
  public static function toggleDiscordRPC(enable:Bool)
  {
    if (DiscordClient.instance == null) return;

    if (enable)
    {
      DiscordClient.instance.init();

      if (DiscordClient.presenceParamsCache != null)
      {
        DiscordClient.instance.setPresence(DiscordClient.presenceParamsCache);
      }
    }
    else
    {
      DiscordClient.instance.shutdown();
    }
  }
  #end

  /**
   * If >0, the game will display a semi-opaque background under the notes.
   * `0` for no background, `100` for solid black if you're freaky like that
   * @default `0`
   */
  public static var strumlineBackgroundOpacity(get, set):Int;

  static function get_strumlineBackgroundOpacity():Int
  {
    return (Save?.instance?.options?.strumlineBackgroundOpacity ?? 0);
  }

  static function set_strumlineBackgroundOpacity(value:Int):Int
  {
    var save:Save = Save.instance;
    save.options.strumlineBackgroundOpacity = value;
    Save.system.flush();
    return value;
  }

  /**
   * If enabled, the game will hide the mouse when taking a screenshot.
   * @default `true`
   */
  public static var shouldHideMouse(get, set):Bool;

  static function get_shouldHideMouse():Bool
  {
    return true;
  }

  static function set_shouldHideMouse(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.screenshot.shouldHideMouse = value;
    Save.system.flush();
    return value;
  }

  /**
   * If enabled, the game will show a preview after taking a screenshot.
   * @default `true`
   */
  public static var fancyPreview(get, set):Bool;

  static function get_fancyPreview():Bool
  {
    return true;
  }

  static function set_fancyPreview(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.screenshot.fancyPreview = value;
    Save.system.flush();
    return value;
  }

  /**
   * If enabled, the game will show the preview only after a screenshot is saved.
   * @default `true`
   */
  public static var previewOnSave(get, set):Bool;

  static function get_previewOnSave():Bool
  {
    return true;
  }

  static function set_previewOnSave(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.screenshot.previewOnSave = value;
    Save.system.flush();
    return value;
  }

  public static var screenshotButton(get, set):Bool;

  static function get_screenshotButton():Bool
  {
    return Save?.instance?.options?.screenshot?.showButton ?? false;
  }

  static function set_screenshotButton(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.screenshot.showButton = value;
    Save.system.flush();
    return value;
  }

  /**
   * Loads the user's preferences from the save data and apply them.
   */
  public static function init():Void
  {
    // Apply the autoPause setting (enables automatic pausing on focus lost).
    FlxG.autoPause = Preferences.autoPause;

    // Apply the debugDisplay setting (enables the FPS and RAM display).
    setDebugDisplayMode(Preferences.debugDisplay);
    setDebugDisplayBGOpacity(Preferences.debugDisplayBGOpacity / 100);

    toggleFramerateCap(Preferences.unlockedFramerate);
    applyFpsBoost(Preferences.fpsBoost);

    Translations.init();

    #if !(mobile || web)
    WindowUtil.setReflexMode(Preferences.nvReflex);
    #end

    #if mobile
    // Apply the allowScreenTimeout setting.
    lime.system.System.allowScreenTimeout = Preferences.screenTimeout;
    applyRenderScale(Preferences.renderScale);
    #end
  }

  static function toggleFramerateCap(unlocked:Bool):Void
  {
    #if !web
    FlxG.drawFramerate = unlocked ? 0 : framerate;
    FlxG.updateFramerate = unlocked ? 0 : framerate;
    #end
  }

  public static function setDebugDisplayMode(mode:DebugDisplayMode):Void
  {
    if (FlxG.game.contains(Main.debugDisplay)) FlxG.game.removeChild(Main.debugDisplay);

    if (mode == DebugDisplayMode.Off)
    {
      Main.debugDisplay.showSystem = false;
      Main.debugDisplay.showInput = false;
      return;
    }

    Main.debugDisplay.showAudio = (mode == DebugDisplayMode.Audio);
    Main.debugDisplay.showSystem = (mode == DebugDisplayMode.System);
    Main.debugDisplay.showInput = (mode == DebugDisplayMode.Input);
    Main.debugDisplay.isAdvanced = (mode == DebugDisplayMode.Advanced);

    FlxG.game.addChild(Main.debugDisplay);
  }

  static function setDebugDisplayBGOpacity(value:Float):Void
  {
    if (Main.debugDisplay == null) return;

    Main.debugDisplay.backgroundOpacity = value;
  }

  /**
   * Whether note splashes appear when you hit a note.
   * @default `true`
   */
  public static var noteSplashes(get, set):Bool;

  public static var holdCovers(get, set):Bool;

  static function get_holdCovers():Bool
  {
    return Save?.instance?.options?.holdCovers ?? true;
  }

  static function set_holdCovers(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.holdCovers = value;
    Save.system.flush();
    return value;
  }

  public static var ratingPopups(get, set):Bool;

  static function get_ratingPopups():Bool
  {
    return Save?.instance?.options?.ratingPopups ?? true;
  }

  static function set_ratingPopups(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.ratingPopups = value;
    Save.system.flush();
    return value;
  }

  public static var iconBop(get, set):Bool;

  static function get_iconBop():Bool
  {
    return Save?.instance?.options?.iconBop ?? true;
  }

  static function set_iconBop(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.iconBop = value;
    Save.system.flush();
    return value;
  }

  static function get_noteSplashes():Bool
  {
    return Save?.instance?.options?.noteSplashes ?? true;
  }

  static function set_noteSplashes(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.noteSplashes = value;
    Save.system.flush();
    return value;
  }

  /**
   * Opacity of the note splashes, from 0 to 100.
   * @default `100`
   */
  public static var splashOpacity(get, set):Int;

  static function get_splashOpacity():Int
  {
    return Save?.instance?.options?.splashOpacity ?? 100;
  }

  static function set_splashOpacity(value:Int):Int
  {
    var save:Save = Save.instance;
    save.options.splashOpacity = value;
    Save.system.flush();
    return value;
  }

  /**
   * Trades visual extras for a higher and steadier framerate.
   * @default `false`
   */
  public static var fpsBoost(get, set):Bool;

  static function get_fpsBoost():Bool
  {
    return Save?.instance?.options?.fpsBoost ?? false;
  }

  static function set_fpsBoost(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.fpsBoost = value;
    Save.system.flush();
    applyFpsBoost(value);
    return value;
  }

  public static var useLowQuality(get, never):Bool;

  static function get_useLowQuality():Bool
  {
    return lowQuality || fpsBoost || funkin.graphics.quality.GraphicsQuality.emergency;
  }

  public static var useShaders(get, never):Bool;

  static function get_useShaders():Bool
  {
    return shaders && !fpsBoost && !funkin.graphics.quality.GraphicsQuality.emergency;
  }

  public static var useAntialiasing(get, never):Bool;

  static function get_useAntialiasing():Bool
  {
    return antialiasing && !fpsBoost;
  }

  /**
   * Lowers the resolution while the framerate drops, and raises it back when it recovers.
   * @default `false`
   */
  /**
   * Video quality preset: `auto`, `low`, `balanced`, `high` or `ultra`.
   * @default `auto`
   */
  public static var videoQuality(get, set):String;

  static function get_videoQuality():String
  {
    return Save?.instance?.options?.videoQuality ?? 'auto';
  }

  static function set_videoQuality(value:String):String
  {
    var save:Save = Save.instance;
    save.options.videoQuality = value;
    Save.system.flush();
    return value;
  }

  /**
   * Preferred audio language of videos with several audio tracks. Empty for the video's default.
   * @default empty
   */
  public static var videoAudioLanguage(get, set):String;

  static function get_videoAudioLanguage():String
  {
    return Save?.instance?.options?.videoAudioLanguage ?? '';
  }

  static function set_videoAudioLanguage(value:String):String
  {
    var save:Save = Save.instance;
    save.options.videoAudioLanguage = value;
    Save.system.flush();
    return value;
  }

  /**
   * When enabled, the editors and the debug panel can be opened.
   */
  public static var devMode(get, set):Bool;

  static function get_devMode():Bool
  {
    return Save?.instance?.options?.devMode ?? false;
  }

  static function set_devMode(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.devMode = value;
    Save.system.flush();
    return value;
  }

  public static var dynamicResolution(get, set):Bool;

  static function get_dynamicResolution():Bool
  {
    return Save?.instance?.options?.dynamicResolution ?? false;
  }

  static function set_dynamicResolution(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.dynamicResolution = value;
    Save.system.flush();
    funkin.graphics.quality.DynamicResolution.enabled = value;
    funkin.graphics.quality.ScreenQuality.applyUpscaling();
    return value;
  }

  /**
   * Uses mipmaps so big sprites drawn small stay sharp instead of shimmering. Uses more GPU memory.
   */
  public static var sharpDownscaling(get, set):Bool;

  static function get_sharpDownscaling():Bool
  {
    return Save?.instance?.options?.sharpDownscaling ?? false;
  }

  static function set_sharpDownscaling(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.sharpDownscaling = value;
    Save.system.flush();
    openfl.display.RenderQuality.mipmaps = value;
    return value;
  }

  public static var spriteQuality(get, set):String;

  static function get_spriteQuality():String
  {
    final saved:Null<String> = Save?.instance?.options?.spriteQuality;
    if (saved != null) return saved;
    return switch (detectedQuality)
    {
      case 'low': 'low';
      case 'medium': 'balanced';
      default: 'high';
    }
  }

  static function set_spriteQuality(value:String):String
  {
    final mode:String = value == 'low' || value == 'balanced' ? value : 'high';
    var save:Save = Save.instance;
    save.options.spriteQuality = mode;
    Save.system.flush();
    funkin.graphics.texture.AdaptiveSprites.setMode(mode);
    return mode;
  }

  /**
   * How much the finished picture is sharpened, from 0 to 100.
   */
  public static var sharpening(get, set):Int;

  static function get_sharpening():Int
  {
    return Save?.instance?.options?.sharpening ?? 0;
  }

  static function set_sharpening(value:Int):Int
  {
    var save:Save = Save.instance;
    save.options.sharpening = value;
    Save.system.flush();
    funkin.graphics.quality.ScreenQuality.apply();
    return value;
  }

  /**
   * Smooths jagged edges on the finished picture.
   */
  public static var smoothEdges(get, set):Bool;

  static function get_smoothEdges():Bool
  {
    return Save?.instance?.options?.smoothEdges ?? false;
  }

  static function set_smoothEdges(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.smoothEdges = value;
    Save.system.flush();
    funkin.graphics.quality.ScreenQuality.apply();
    return value;
  }

  /**
   * Draws texts with as many pixels as they take on the screen, so they stay sharp on screens bigger than the game.
   */
  public static var sharpText(get, set):Bool;

  static function get_sharpText():Bool
  {
    return Save?.instance?.options?.sharpText ?? true;
  }

  static function set_sharpText(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.sharpText = value;
    Save.system.flush();
    funkin.graphics.quality.ScreenQuality.apply();
    return value;
  }

  /**
   * The quality preset picked by the automatic detection, or `null` if it never ran.
   */
  public static var detectedQuality(get, set):Null<String>;

  static function get_detectedQuality():Null<String>
  {
    return Save?.instance?.options?.detectedQuality;
  }

  static function set_detectedQuality(value:Null<String>):Null<String>
  {
    var save:Save = Save.instance;
    save.options.detectedQuality = value;
    Save.system.flush();
    return value;
  }

  public static function applyFpsBoost(enabled:Bool):Void
  {
    #if cpp
    final desktop:Bool = #if desktop true #else false #end;
    cpp.vm.Gc.setMinimumWorkingMemory(enabled ? (desktop ? 96 : 48) * 1024 * 1024 : (desktop ? 20 : 8) * 1024 * 1024);
    cpp.vm.Gc.setMinimumFreeSpace(enabled ? (desktop ? 48 : 24) * 1024 * 1024 : (desktop ? 10 : 4) * 1024 * 1024);
    #end
  }

  /**
   * Asks stages and mods to skip heavy decorations.
   * @default `false`
   */
  /**
   * The character skin used in place of the song's player, or an empty string for none.
   * @default `''`
   */
  public static var characterSkin(get, set):String;

  static function get_characterSkin():String
  {
    return Save?.instance?.options?.characterSkin ?? '';
  }

  static function set_characterSkin(value:String):String
  {
    var save:Save = Save.instance;
    save.options.characterSkin = value ?? '';
    Save.system.flush();
    return value;
  }

  public static var lowQuality(get, set):Bool;

  static function get_lowQuality():Bool
  {
    return Save?.instance?.options?.lowQuality ?? false;
  }

  static function set_lowQuality(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.lowQuality = value;
    Save.system.flush();
    funkin.assets.paths.AssetVariants.refresh();
    funkin.graphics.quality.ScreenQuality.applyUpscaling();
    funkin.graphics.quality.ScreenQuality.applyText();
    return value;
  }

  /**
   * Whether mods may use shaders.
   * @default `true`
   */
  public static var shaders(get, set):Bool;

  static function get_shaders():Bool
  {
    return Save?.instance?.options?.shaders ?? true;
  }

  static function set_shaders(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.shaders = value;
    Save.system.flush();
    return value;
  }

  /**
   * Whether sprites made by mods are smoothed.
   * @default `true`
   */
  public static var antialiasing(get, set):Bool;

  static function get_antialiasing():Bool
  {
    return Save?.instance?.options?.antialiasing ?? true;
  }

  static function set_antialiasing(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.antialiasing = value;
    Save.system.flush();
    funkin.graphics.quality.ScreenQuality.applyUpscaling();
    return value;
  }

  /**
   * Hides the health bar, the icons and the score during songs.
   * @default `false`
   */
  public static var hideHud(get, set):Bool;

  static function get_hideHud():Bool
  {
    return Save?.instance?.options?.hideHud ?? false;
  }

  static function set_hideHud(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.hideHud = value;
    Save.system.flush();
    return value;
  }

  /**
   * Opacity of the health bar and the icons, from 0 to 100.
   * @default `100`
   */
  public static var healthBarOpacity(get, set):Int;

  static function get_healthBarOpacity():Int
  {
    return Save?.instance?.options?.healthBarOpacity ?? 100;
  }

  static function set_healthBarOpacity(value:Int):Int
  {
    var save:Save = Save.instance;
    save.options.healthBarOpacity = value;
    Save.system.flush();
    return value;
  }

  /**
   * Whether the score text bounces when you hit a note.
   * @default `false`
   */
  public static var legacyHud(get, set):Bool;

  static function get_legacyHud():Bool
  {
    return Save?.instance?.options?.legacyHud ?? false;
  }

  static function set_legacyHud(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.legacyHud = value;
    Save.system.flush();
    return value;
  }

  public static var scoreZoom(get, set):Bool;

  static function get_scoreZoom():Bool
  {
    return Save?.instance?.options?.scoreZoom ?? false;
  }

  static function set_scoreZoom(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.scoreZoom = value;
    Save.system.flush();
    return value;
  }

  /**
   * Disables the reset key during songs.
   * @default `false`
   */
  public static var noReset(get, set):Bool;

  static function get_noReset():Bool
  {
    return Save?.instance?.options?.noReset ?? false;
  }

  static function set_noReset(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.noReset = value;
    Save.system.flush();
    return value;
  }

  /**
   * Shows a popup to connect Bluetooth controllers when one is found nearby.
   * @default `true`
   */
  public static var bluetoothControllers(get, set):Bool;

  static function get_bluetoothControllers():Bool
  {
    return Save?.instance?.options?.bluetoothControllers ?? true;
  }

  static function set_bluetoothControllers(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.bluetoothControllers = value;
    Save.system.flush();
    return value;
  }

  /**
   * Whether the menus show the animated galaxy behind them.
   * @default `true`
   */
  public static var galaxyMenu(get, set):Bool;

  static function get_galaxyMenu():Bool
  {
    return Save?.instance?.options?.galaxyMenu ?? true;
  }

  static function set_galaxyMenu(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.galaxyMenu = value;
    Save.system.flush();
    return value;
  }

  /**
   * How far a controller stick has to move before it counts, in percent.
   * @default `25`
   */
  public static var stickDeadZone(get, set):Int;

  static function get_stickDeadZone():Int
  {
    final value:Null<Int> = Save?.instance?.options?.stickDeadZone;
    return value == null ? 25 : Std.int(Math.max(5, Math.min(60, value)));
  }

  static function set_stickDeadZone(value:Int):Int
  {
    var save:Save = Save.instance;
    save.options.stickDeadZone = Std.int(Math.max(5, Math.min(60, value)));
    Save.system.flush();
    funkin.input.gamepad.GamepadAnalog.applySettings();
    return value;
  }

  /**
   * Whether pushing a stick diagonally presses two directions.
   * @default `true`
   */
  public static var stickDiagonals(get, set):Bool;

  static function get_stickDiagonals():Bool
  {
    return Save?.instance?.options?.stickDiagonals ?? true;
  }

  static function set_stickDiagonals(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.stickDiagonals = value;
    Save.system.flush();
    return value;
  }

  /**
   * The language of the menus. Empty means the system language.
   * @default ``
   */
  public static var language(get, set):String;

  static function get_language():String
  {
    return Save?.instance?.options?.language ?? Translations.SYSTEM;
  }

  static function set_language(value:String):String
  {
    var save:Save = Save.instance;
    save.options.language = value;
    Save.system.flush();
    Translations.apply(value);
    return value;
  }

  /**
   * If enabled, subtitles will appear during some songs and cutscenes.
   * @default `true`
   */
  public static var subtitles(get, set):Bool;

  static function get_subtitles():Bool
  {
    return Save?.instance?.options?.subtitles ?? true;
  }

  static function set_subtitles(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.options.subtitles = value;
    Save.system.flush();
    return value;
  }

  /**
   * Controls Scheme for the hitbox.
   * @default `4 Lanes`
   */
  public static var controlsScheme(get, set):String;

  static function get_controlsScheme():String
  {
    return Save?.instance?.options?.controlsScheme ?? "Arrows";
  }

  static function set_controlsScheme(value:String):String
  {
    var save:Save = Save.instance;
    save.options.controlsScheme = value;
    Save.system.flush();
    return value;
  }

  public static var hitboxOpacity(get, set):Int;

  static function get_hitboxOpacity():Int
  {
    #if mobile
    return Save?.instance?.mobileOptions?.hitboxOpacity ?? 100;
    #else
    return 100;
    #end
  }

  static function set_hitboxOpacity(value:Int):Int
  {
    #if mobile
    var save:Save = Save.instance;
    save.mobileOptions.hitboxOpacity = Std.int(Math.max(0, Math.min(200, value)));
    Save.system.flush();
    #end
    return value;
  }

  public static var hitboxEffects(get, set):Bool;

  static function get_hitboxEffects():Bool
  {
    #if mobile
    return Save?.instance?.mobileOptions?.hitboxEffects ?? true;
    #else
    return true;
    #end
  }

  static function set_hitboxEffects(value:Bool):Bool
  {
    #if mobile
    Save.instance.mobileOptions.hitboxEffects = value;
    Save.system.flush();
    #end
    return value;
  }

  public static var hitboxLayout(get, set):Null<String>;

  static function get_hitboxLayout():Null<String>
  {
    #if mobile
    return Save?.instance?.mobileOptions?.hitboxLayout;
    #else
    return null;
    #end
  }

  static function set_hitboxLayout(value:Null<String>):Null<String>
  {
    #if mobile
    Save.instance.mobileOptions.hitboxLayout = value;
    Save.system.flush();
    #end
    return value;
  }

  #if mobile
  /**
   * If enabled, device will be able to sleep on its own.
   * @default `false`
   */
  public static var screenTimeout(get, set):Bool;

  static function get_screenTimeout():Bool
  {
    return Save?.instance?.mobileOptions?.screenTimeout ?? false;
  }

  static function set_screenTimeout(value:Bool):Bool
  {
    if (value != Save.instance.mobileOptions.screenTimeout) lime.system.System.allowScreenTimeout = value;

    var save:Save = Save.instance;
    save.mobileOptions.screenTimeout = value;
    Save.system.flush();
    return value;
  }

  public static var invisibleHitbox(get, set):Bool;

  static function get_invisibleHitbox():Bool
  {
    return Save?.instance?.mobileOptions?.invisibleHitbox ?? false;
  }

  static function set_invisibleHitbox(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.mobileOptions.invisibleHitbox = value;
    Save.system.flush();
    return value;
  }

  public static var invisiblePauseButton(get, set):Bool;

  static function get_invisiblePauseButton():Bool
  {
    return Save?.instance?.mobileOptions?.invisiblePauseButton ?? false;
  }

  static function set_invisiblePauseButton(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.mobileOptions.invisiblePauseButton = value;
    Save.system.flush();
    return value;
  }

  public static var chartEditorInPause(get, set):Bool;

  static function get_chartEditorInPause():Bool
  {
    return Save?.instance?.mobileOptions?.chartEditorInPause ?? false;
  }

  static function set_chartEditorInPause(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.mobileOptions.chartEditorInPause = value;
    Save.system.flush();
    return value;
  }

  public static var screenStyle(get, set):String;

  static function get_screenStyle():String
  {
    return Save?.instance?.mobileOptions?.screenStyle ?? 'Original';
  }

  static function set_screenStyle(value:String):String
  {
    var save:Save = Save.instance;
    save.mobileOptions.screenStyle = value;
    Save.system.flush();
    funkin.ui.scaling.FullScreenScaleMode.enabled = value == 'Full';
    return value;
  }

  public static var touchCursor(get, set):Bool;

  static function get_touchCursor():Bool
  {
    return Save?.instance?.mobileOptions?.touchCursor ?? true;
  }

  static function set_touchCursor(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.mobileOptions.touchCursor = value;
    Save.system.flush();
    #if FEATURE_TOUCH_CONTROLS
    funkin.util.plugins.TouchPointerPlugin.enabled = value;
    #end
    return value;
  }

  public static inline final RENDER_SCALE_NATIVE:Int = 0;
  public static inline final RENDER_SCALE_QUALITY:Int = 1;
  public static inline final RENDER_SCALE_BALANCED:Int = 2;
  public static inline final RENDER_SCALE_PERFORMANCE:Int = 3;

  /**
   * How much each quality steps down resolution.
   */
  public static inline final RENDER_SCALE_STEP:Float = 1.2;

  /**
   * The resolution multiplier quality level the game renders at.
   * Falls back to `detectedRenderScale` if the user has not picked one.
   */
  public static var renderScale(get, set):Int;

  static function get_renderScale():Int
  {
    final value:Null<Int> = Save?.instance?.mobileOptions?.renderScale;
    if (value == null || value < RENDER_SCALE_NATIVE || value > RENDER_SCALE_PERFORMANCE) return detectedRenderScale;
    return value;
  }

  /**
   * The fraction of the native resolution the game currently renders at.
   */
  public static var renderScaleFactor(get, never):Float;

  static function get_renderScaleFactor():Float
  {
    return getRenderScaleFactor(renderScale);
  }

  /**
   * The default render scale based on the device's performance tier.
   */
  public static var detectedRenderScale(get, never):Int;

  static function get_detectedRenderScale():Int
  {
    return switch (funkin.util.mobile.DeviceTierUtil.tier)
    {
      case LOW:
        RENDER_SCALE_BALANCED;
      case MID:
        RENDER_SCALE_QUALITY;
      case HIGH:
        RENDER_SCALE_NATIVE;
    }
  }

  static function set_renderScale(value:Int):Int
  {
    var save:Save = Save.instance;
    save.mobileOptions.renderScale = value;
    Save.system.flush();
    applyRenderScale(value);
    return value;
  }

  /**
   * Returns the fraction of the native resolution for a quality level.
   */
  public static function getRenderScaleFactor(id:Int):Float
  {
    final nativeHeight:Float = lime.system.System.getDisplay(0).currentMode.height;
    return (nativeHeight / Math.pow(RENDER_SCALE_STEP, id)) / nativeHeight;
  }

  public static function applyRenderScale(id:Int):Void
  {
    final hint:String = Std.string(getRenderScaleFactor(id));

    #if ios
    lime.system.System.setHint('IOS_RENDER_SCALE', hint);
    #elseif android
    lime.system.System.setHint('ANDROID_RENDER_SCALE', hint);
    #end
  }
  #end

  #if FEATURE_MOBILE_IAP
  /**
   * If bought, the game will not show any ads.
   * @default `false`
   */
  @:unreflective
  public static var noAds(get, set):Bool;

  @:unreflective
  static function get_noAds():Bool
  {
    if (InAppPurchasesUtil.hasInitialized) noAds = InAppPurchasesUtil.isPurchased(InAppPurchasesUtil.UPGRADE_PRODUCT_ID);
    var returnedValue = Save?.instance?.mobileOptions?.noAds ?? false;
    return returnedValue;
  }

  @:unreflective
  static function set_noAds(value:Bool):Bool
  {
    var save:Save = Save.instance;
    save.mobileOptions.noAds = value;
    Save.system.flush();
    return value;
  }
  #end
}
