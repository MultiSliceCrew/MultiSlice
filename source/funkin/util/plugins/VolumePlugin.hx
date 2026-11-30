package funkin.util.plugins;

import flixel.FlxBasic;
import flixel.math.FlxMath;

/**
 * Handles volume control in a way that is compatible with alternate control schemes.
 */
@:nullSafety
class VolumePlugin extends FlxBasic
{
  public function new()
  {
    super();
  }

  /**
   * Initialize the plugin.
   */
  public static function initialize():Void
  {
    FlxG.plugins.addPlugin(new VolumePlugin());
    #if mobile
    restoreSaved();
    #end
  }

  public static function setGlobalVolume(value:Float):Void
  {
    value = FlxMath.bound(value, 0, 1);
    #if mobile
    Reflect.setField(FlxG.sound, 'volume', value);
    FlxG.sound.onVolumeChange.dispatch(FlxG.sound.muted ? 0 : value);
    #else
    FlxG.sound.volume = value;
    #end
  }

  public static function setGlobalMuted(value:Bool):Void
  {
    #if mobile
    Reflect.setField(FlxG.sound, 'muted', value);
    FlxG.sound.onVolumeChange.dispatch(value ? 0 : FlxG.sound.volume);
    #else
    FlxG.sound.muted = value;
    #end
  }

  public static function changeVolume(amount:Float):Void
  {
    #if mobile
    setGlobalMuted(false);
    var logVolume:Float = FlxG.sound.linearToLog(FlxG.sound.logToLinear(FlxG.sound.volume) + amount);
    if (logVolume < 0.0011) logVolume = 0;
    else if (logVolume > 0.99) logVolume = 1;
    setGlobalVolume(logVolume);
    FlxG.sound.showSoundTray(amount > 0);
    #else
    FlxG.sound.changeVolume(amount);
    #end
  }

  public static function toggleMuted():Void
  {
    #if mobile
    setGlobalMuted(!FlxG.sound.muted);
    FlxG.sound.showSoundTray(true);
    #else
    FlxG.sound.toggleMuted();
    #end
  }

  #if mobile
  static function restoreSaved():Void
  {
    if (!FlxG.save.isBound) return;
    final saved:Null<Float> = FlxG.save.data.volume;
    if (saved != null) setGlobalVolume(saved);
    final mute:Null<Bool> = FlxG.save.data.mute;
    if (mute != null) setGlobalMuted(mute);
  }
  #end

  /**
   * Whether to ignore volume changes when the Ctrl key is pressed.
   */
  public static var ignoreWithControl:Bool = false;

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    #if android
    if (funkin.external.android.VolumeKeyUtil.consumeMute()) toggleMuted();
    final steps:Int = funkin.external.android.VolumeKeyUtil.consumeSteps();
    if (steps != 0) changeVolume(0.1 * steps);
    #end

    if (ignoreWithControl && (FlxG.keys.pressed.CONTROL || FlxG.keys.pressed.WINDOWS)) return;

    var isHaxeUIFocused:Bool = funkin.util.HaxeUIFocusUtil.isFocused();

    if (!isHaxeUIFocused)
    {
      // Rebindable volume keys.
      if (PlayerSettings.player1.controls.VOLUME_MUTE) toggleMuted();
      else if (PlayerSettings.player1.controls.VOLUME_UP) changeVolume(0.1);
      else if (PlayerSettings.player1.controls.VOLUME_DOWN) changeVolume(-0.1);
    }
  }

  override public function destroy():Void
  {
    if (FlxG.plugins.list.contains(this)) FlxG.plugins.remove(this);

    super.destroy();
  }
}
