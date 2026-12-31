package funkin.save.data;

import funkin.input.Controls.Device;
import funkin.play.scoring.Scoring;
import funkin.play.scoring.Scoring.ScoringRank;
import funkin.touch.ui.FunkinHitbox;
import funkin.ui.debug.charting.ChartEditorState.ChartEditorLiveInputStyle;
import funkin.ui.debug.charting.ChartEditorState.ChartEditorWaveformFilter;
import funkin.ui.debug.charting.ChartEditorState.ChartEditorWaveformPos;
import funkin.ui.debug.charting.ChartEditorState.ChartEditorTheme;
import thx.semver.Version;
import funkin.save.data.RawSaveData;
import funkin.save.data.SaveScoreData;
import funkin.save.data.SaveEditorData;
import funkin.save.data.SaveDataStats;

/**
 * An anonymous structure containing all the user's options and preferences for the main game.
 * Every time you add a new option, it needs to be added here.
 */
typedef SaveDataOptions =
{
  /**
   * FPS
   * @default `60`
   */
  var framerate:Int;

  /**
   * Whether some particularly foul language is displayed.
   * @default `true`
   */
  var naughtyness:Bool;

  /**
   * If enabled, the strumline is at the bottom of the screen rather than the top.
   * @default `false`
   */
  var downscroll:Bool;

  var ?middlescroll:Bool;

  var ?hitsoundVolume:Int;

  var ?opponentNotes:Bool;

  var ?ghostTapping:Bool;

  var ?modcharts:Bool;

  /**
   * If disabled, flashing lights in the main menu and other areas will be less intense.
   * @default `true`
   */
  var flashingLights:Bool;

  /**
   * If disabled, the camera bump synchronized to the beat.
   * @default `false`
   */
  var zoomCamera:Bool;

  /**
   * If enabled, an FPS and memory counter will be displayed even if this is not a debug build.
   * @default `Off`
   */
  var debugDisplay:String;

  /**
   * Opacity of the debug display's background.
   * @default `50`
   */
  var debugDisplayBGOpacity:Int;

  /**
   * If enabled, subtitles will appear.
   * @default `true`
   */
  var subtitles:Bool;

  /**
   * If enabled, haptic feedback will be enabled.
   * @default `All`
   */
  var hapticsMode:String;

  /**
   * Multiplier of intensity for all the haptic feedback effects.
   * @default `1`
   */
  var hapticsIntensityMultiplier:Float;

  var ?hapticsFeel:String;

  var ?hapticsHoldNotes:Bool;

  var ?hapticsOnMiss:Bool;

  var ?hapticsOpponent:Bool;

  /**
   * Controls scheme for the hitbox.
   * @default `Arrows`
   */
  var controlsScheme:String;

  /**
   * If enabled, the game will automatically pause when tabbing out.
   * @default `true`
   */
  var autoPause:Bool;

  var ?antiCrash:Bool;

  /**
   * The language of the menus. Empty means the system language.
   * @default ``
   */
  var ?language:String;
  /**
   * Whether note splashes appear when you hit a note.
   * @default `true`
   */
  var ?noteSplashes:Bool;

  var ?holdCovers:Bool;

  var ?ratingPopups:Bool;

  var ?iconBop:Bool;

  /**
   * Opacity of the note splashes, from 0 to 100.
   * @default `100`
   */
  var ?splashOpacity:Int;

  /**
   * Asks stages and mods to skip heavy decorations.
   * @default `false`
   */
  var ?lowQuality:Bool;

  /**
   * Lowers the resolution while the framerate drops, and raises it back when it recovers.
   * @default `false`
   */
  var ?dynamicResolution:Bool;

  /**
   * Uses mipmaps so big sprites drawn small stay sharp instead of shimmering. Uses more GPU memory.
   * @default `false`
   */
  var ?sharpDownscaling:Bool;

  var ?spriteQuality:String;

  /**
   * How much the finished picture is sharpened, from 0 to 100.
   * @default `0`
   */
  var ?sharpening:Int;

  /**
   * Smooths jagged edges on the finished picture.
   * @default `false`
   */
  var ?smoothEdges:Bool;

  /**
   * Draws texts with as many pixels as they take on the screen.
   * @default `true`
   */
  var ?sharpText:Bool;

  /**
   * Video quality preset: `auto`, `low`, `balanced`, `high` or `ultra`.
   */
  var ?videoQuality:String;

  /**
   * Preferred audio language of videos with several audio tracks. Empty for the video's default.
   */
  var ?videoAudioLanguage:String;

  /**
   * When true, the editors and the debug panel can be opened.
   * @default `false`
   */
  var ?devMode:Bool;

  /**
   * The quality preset picked by the automatic detection on the first launch, or `null` if it never ran.
   */
  var ?detectedQuality:String;

  /**
   * The id of the character skin picked in the Skins menu, or an empty string for none.
   */
  var ?characterSkin:String;

  /**
   * Trades visual extras for a higher and steadier framerate.
   * @default `false`
   */
  var ?fpsBoost:Bool;

  /**
   * Whether mods may use shaders.
   * @default `true`
   */
  var ?shaders:Bool;

  /**
   * Whether sprites made by mods are smoothed.
   * @default `true`
   */
  var ?antialiasing:Bool;

  /**
   * Hides the health bar, the icons and the score during songs.
   * @default `false`
   */
  var ?hideHud:Bool;

  /**
   * Opacity of the health bar and the icons, from 0 to 100.
   * @default `100`
   */
  var ?healthBarOpacity:Int;

  /**
   * Whether the score text bounces when you hit a note.
   * @default `false`
   */
  var ?scoreZoom:Bool;
  var ?legacyHud:Bool;

  /**
   * Disables the reset key during songs.
   * @default `false`
   */
  var ?noReset:Bool;

  /**
   * Shows a popup to connect Bluetooth controllers.
   * @default `true`
   */
  var ?bluetoothControllers:Bool;

  /**
   * Whether the menus show the galaxy.
   * @default `true`
   */
  var ?galaxyMenu:Bool;

  /**
   * Controller stick dead zone, in percent.
   * @default `25`
   */
  var ?stickDeadZone:Int;

  /**
   * Whether stick diagonals press two directions.
   * @default `true`
   */
  var ?stickDiagonals:Bool;


  var ?practiceMode:Bool;

  var ?botplayMode:Bool;

  var ?loadingScreen:String;

  var ?stickerSpeed:String;

  var ?musicVolume:Int;

  var ?audioPeriod:Int;

  var ?volumeButtons:String;

  var ?sfxVolume:Int;

  var ?vocalsVolume:Int;

  var ?noteColors:Array<Int>;

  var ?noteColorsSecond:Array<Int>;

  var ?noteColorStyles:Array<Int>;

  /**
   * If enabled, the game will utilize VSync (or adaptive VSync) on startup.
   * @default `Off`
   */
  var vsyncMode:String;

  /**
   * If enabled, the game will NVIDIA's Reflex Low Latency on supported deviceson startup.
   * @default `Off`
   */
  var nvReflex:String;

  /**
   * The graphics API the game will request on startup.
   * @default `Auto`
   */
  var renderer:String;

  /**
   * If >0, the game will display a semi-opaque background under the notes.
   * `0` for no background, `100` for solid black if you're freaky like that
   * @default `0`
   */
  var strumlineBackgroundOpacity:Int;

  /**
   * If enabled, the game will automatically launch in fullscreen on startup.
   * @default `true`
   */
  var autoFullscreen:Bool;

  /**
   * Offset the user's inputs by this many ms.
   * @default `0`
   */
  var globalOffset:Int;

  /**
   * Unused !!
   * Affects the delay between the audio and the visuals during gameplay.
   * @default `0`
   */
  var audioVisualOffset:Int;

  /**
   * If we want the framerate to be unlocked.
   * @default `false`
   */
  var unlockedFramerate:Bool;

  /**
   * Indicates if the discord RPC is enabled.
   * @default `true`
   */
  var enabledDiscordRPC:Bool;

  /**
   * Screenshot options
   * @param shouldHideMouse Should the mouse be hidden when taking a screenshot? Default: `true`
   * @param fancyPreview Show a fancy preview? Default: `true`
   * @param previewOnSave Only show the fancy preview after a screenshot is saved? Default: `true`
   */
  var screenshot:
    {
      var shouldHideMouse:Bool;
      var fancyPreview:Bool;
      var previewOnSave:Bool;
      @:optional var showButton:Bool;
    };

  var controls:
    {
      var p1:PlayerControlData;
      var p2:PlayerControlData;
    };
}

/**
 * An anonymous structure containing all the user's options and preferences, specific to the user's controls for different devices.
 */
typedef PlayerControlData =
{
  var keyboard:SaveControlsData;
  var gamepad:SaveControlsData;

  /**
   * Bindings saved for one kind of controller, keyed by its SDL GUID, so a second controller keeps its own layout.
   */
  var ?gamepadProfiles:Map<String, SaveControlsData>;
}

#if mobile

/**
 * An anonymous structure containing all the user's options and preferences, specific to Mobile builds.
 */
typedef SaveDataMobileOptions =
{
  /**
   * If enabled, device will be able to sleep on its own.
   * @default `false`
   */
  var screenTimeout:Bool;

  /**
   * If bought, the game will not show any ads.
   * @default `false`
   */
  var noAds:Bool;

  /**
   * The render multiplier on mobile, see `funkin.Preferences.renderScale`.
   * Null means the user has not picked one, so it is detected from the device specs.
   * @default `null`
   */
  var renderScale:Null<Int>;

  var invisibleHitbox:Bool;

  @:optional
  var hitboxOpacity:Null<Int>;

  @:optional
  var hitboxEffects:Null<Bool>;

  @:optional
  var hitboxLayout:Null<String>;

  var invisiblePauseButton:Bool;

  var chartEditorInPause:Bool;

  var touchCursor:Bool;

  var screenStyle:String;
}
#end

/**
 * An anonymous structure containing a specific player's bound keys.
 * Each key is an action name and each value is an array of keycodes.
 *
 * If a keybind is `null`, it needs to be reinitialized to the default.
 * If a keybind is `[]`, it is UNBOUND by the user and should not be rebound.
 */
typedef SaveControlsData =
{
  /**
   * Keybind for navigating in the menu.
   * @default `Up Arrow`
   */
  var ?UI_UP:Array<Int>;

  /**
   * Keybind for navigating in the menu.
   * @default `Left Arrow`
   */
  var ?UI_LEFT:Array<Int>;

  /**
   * Keybind for navigating in the menu.
   * @default `Right Arrow`
   */
  var ?UI_RIGHT:Array<Int>;

  /**
   * Keybind for navigating in the menu.
   * @default `Down Arrow`
   */
  var ?UI_DOWN:Array<Int>;

  /**
   * Keybind for hitting notes.
   * @default `A` and `Left Arrow`
   */
  var ?NOTE_LEFT:Array<Int>;

  /**
   * Keybind for hitting notes.
   * @default `W` and `Up Arrow`
   */
  var ?NOTE_UP:Array<Int>;

  /**
   * Keybind for hitting notes.
   * @default `S` and `Down Arrow`
   */
  var ?NOTE_DOWN:Array<Int>;

  /**
   * Keybind for hitting notes.
   * @default `D` and `Right Arrow`
   */
  var ?NOTE_RIGHT:Array<Int>;

  /**
   * Keybind for continue/OK in menus.
   * @default `Enter` and `Space`
   */
  var ?ACCEPT:Array<Int>;

  /**
   * Keybind for back/cancel in menus.
   * @default `Escape`
   */
  var ?BACK:Array<Int>;

  /**
   * Keybind for pausing the game.
   * @default `Escape`
   */
  var ?PAUSE:Array<Int>;

  /**
   * Keybind for advancing cutscenes.
   * @default `Z` and `Space` and `Enter`
   */
  var ?CUTSCENE_NEXT:Array<Int>;

  /**
   * Keybind for increasing volume.
   * @default `Plus`
   */
  var ?VOLUME_UP:Array<Int>;

  /**
   * Keybind for decreasing volume.
   * @default `Minus`
   */
  var ?VOLUME_DOWN:Array<Int>;

  /**
   * Keybind for muting/unmuting volume.
   * @default `Zero`
   */
  var ?VOLUME_MUTE:Array<Int>;

  /**
   * Keybind for restarting a song.
   * @default `R`
   */
  var ?RESET:Array<Int>;
}
