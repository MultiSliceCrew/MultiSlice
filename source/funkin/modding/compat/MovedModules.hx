package funkin.modding.compat;

import polymod.Polymod;

/**
 * Source files that moved to another folder. Mods keep importing the old path and get the file from where it is now.
 * Add a line here whenever a file that scripts may use changes its package.
 */
@:nullSafety
class MovedModules
{
  public static function register():Void
  {
    move('funkin.util', 'funkin.util.debug', [
      'ConsoleCommands', 'DebugTools', 'DebugUtil', 'DevConsole', 'DevMode', 'SceneReport', 'TrackerToolButtonUtil', 'TrackerUtil'
    ]);
    move('funkin.util', 'funkin.util.system', [
      'CLIUtil', 'ClipboardUtil', 'DeviceUtil', 'HapticUtil', 'MemoryUtil', 'PlatformUtil', 'SystemStats', 'WindowProgress', 'WindowUtil'
    ]);
    move('funkin.util', 'funkin.util.logging', ['AnsiUtil']);
    move('funkin.util', 'funkin.util.file', ['FileUtil', 'FramesJSFLParser', 'JsonUtil', 'Md5Stream', 'SRTUtil', 'SerializerUtil']);
    move('funkin.util', 'funkin.util.input', ['FlxGamepadUtil', 'InputUtil', 'MouseUtil', 'SwipeUtil', 'TouchGestureUtil', 'TouchUtil']);
    move('funkin.util', 'funkin.util.math', ['BezierUtil', 'DSPUtil', 'DiffCalcUtil', 'GRhythmUtil', 'MathUtil']);
    move('funkin.util', 'funkin.util.animation', ['EaseUtil', 'FlxTweenUtil', 'PropertyAnimator']);
    move('funkin.tweens', 'funkin.util.animation', ['FunkinTween']);
    move('funkin.util', 'funkin.util.state', ['FlxStateUtil', 'StateUtil']);
    move('funkin.util', 'funkin.util.haxeui', ['HaxeUIFocusUtil', 'HaxeUITextHistory', 'HaxeUIUtil']);
    move('funkin.util', 'funkin.util.image', ['BitmapUtil', 'ColorUtil', 'SpritesheetSlicer']);
    move('funkin.util', 'funkin.input.gamepad', ['BluetoothControllers']);
    move('funkin.graphics', 'funkin.graphics.animation', ['AtlasAttachments', 'AtlasLoader', 'FunkinAnimationController', 'FunkinAnimationDecoder']);
    move('funkin.graphics', 'funkin.graphics.texture', ['AstcDecoder', 'FunkinRenderTexture', 'GpuTexture', 'TextureBudget']);
    move('funkin.graphics', 'funkin.graphics.quality', ['DynamicResolution', 'GpuInfo', 'GraphicsQuality', 'ShaderPrecompiler']);
    move('funkin.effects', 'funkin.graphics.effects', ['FunkTrail', 'IntervalShake', 'RetroCameraFade']);
    move('funkin.group', 'funkin.graphics', ['FunkinGroup']);
    move('funkin.ui', 'funkin.ui.menu', ['AtlasMenuList', 'Codex', 'MenuItem', 'MenuList', 'Page', 'Prompt', 'TextMenuList']);
    move('funkin.ui', 'funkin.ui.text', ['AtlasText', 'ScrollingTextBox']);
    move('funkin.ui', 'funkin.ui.scaling', ['FullScreenScaleMode', 'TallScreenFit']);
    move('funkin.input', 'funkin.input.gamepad', ['AnalogStick', 'GamepadAnalog']);
    move('funkin.gamepad', 'funkin.input.gamepad', ['GamepadLEDHandler', 'GamepadSupport']);
    move('funkin.input', 'funkin.input.turbo', ['TurboActionHandler', 'TurboButtonHandler', 'TurboKeyHandler']);

    // Other types declared in those files, which scripts can also name without the file.
    move('funkin.util', 'funkin.util.system', ['HapticsMode', 'HostPlatform', 'NVIDIAReflex']);
    move('funkin.util', 'funkin.util.logging', ['AnsiCode']);
    move('funkin.util', 'funkin.util.file', [
      'FileUtilSandboxed', 'FileWriteMode', 'SRTParser', 'SelectedFileData', 'SubtitleEntry', 'SubtitleUtils'
    ]);
    move('funkin.util', 'funkin.util.input', ['ControllerName', 'TouchAxis', 'TouchSwipe']);
    move('funkin.util', 'funkin.util.math', ['DiffCalcCause']);
    move('funkin.util', 'funkin.util.animation', ['PropertyAnimation', 'PropertyBinding', 'PropertyTrack', 'PropertyTween']);
    move('funkin.tweens', 'funkin.util.animation', ['ConductorSyncHelper', 'FunkinVarTween']);
    move('funkin.graphics', 'funkin.graphics.animation', ['AtlasFormat', 'AtlasQuality']);
    move('funkin.graphics', 'funkin.graphics.quality', ['QualityPreset']);
    move('funkin.group', 'funkin.graphics', ['FunkinGroupIterator']);
    move('funkin.ui', 'funkin.ui.menu', [
      'AtlasMenuItem', 'ButtonStyle', 'MenuListItem', 'MenuTypedItem', 'MenuTypedList', 'NavControls', 'PageName', 'TextMenuItem', 'TextTypedMenuItem', 'WeekType', 'WrapMode'
    ]);
    move('funkin.ui', 'funkin.ui.text', ['AtlasChar', 'AtlasFont', 'Case']);

    for (name in ['DebugBoundingState', 'AnimationEditorState'])
      Polymod.addModuleRedirect('funkin.ui.debug.anim.$name', 'funkin.ui.debug.asseteditor.AssetEditorState');
  }

  static function move(oldPackage:String, newPackage:String, names:Array<String>):Void
  {
    for (name in names)
      Polymod.addModuleRedirect('$oldPackage.$name', '$newPackage.$name');
  }
}
