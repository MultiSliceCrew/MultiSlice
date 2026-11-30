package funkin.util.plugins;

import flixel.FlxBasic;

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
  }

  /**
   * Whether to ignore volume changes when the Ctrl key is pressed.
   */
  public static var ignoreWithControl:Bool = false;

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    #if android
    if (funkin.external.android.VolumeKeyUtil.consumeMute()) FlxG.sound.toggleMuted();
    final steps:Int = funkin.external.android.VolumeKeyUtil.consumeSteps();
    if (steps != 0)
    {
      if (FlxG.sound.muted && steps > 0) FlxG.sound.muted = false;
      FlxG.sound.changeVolume(0.1 * steps);
    }
    #end

    if (ignoreWithControl && (FlxG.keys.pressed.CONTROL || FlxG.keys.pressed.WINDOWS)) return;

    var isHaxeUIFocused:Bool = funkin.util.HaxeUIFocusUtil.isFocused();

    if (!isHaxeUIFocused)
    {
      // Rebindable volume keys.
      if (PlayerSettings.player1.controls.VOLUME_MUTE) FlxG.sound.toggleMuted();
      else if (PlayerSettings.player1.controls.VOLUME_UP) FlxG.sound.changeVolume(0.1);
      else if (PlayerSettings.player1.controls.VOLUME_DOWN) FlxG.sound.changeVolume(-0.1);
    }
  }

  override public function destroy():Void
  {
    if (FlxG.plugins.list.contains(this)) FlxG.plugins.remove(this);

    super.destroy();
  }
}
