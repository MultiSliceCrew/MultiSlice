package funkin.input.gamepad;

import flixel.input.gamepad.FlxGamepad;
import flixel.input.gamepad.FlxGamepadInputID;
import flixel.input.gamepad.FlxGamepadRumble;
import funkin.input.Controls.Control;

/**
 * Everything about controllers in one place: connect and disconnect notices with player slots,
 * pausing the song when the controller in use is unplugged, rumble patterns that follow the haptics options,
 * and the button names to show in prompts for the controller being used.
 */
class GamepadSupport
{
  /**
   * Pause the song when the controller being played with disconnects.
   */
  public static var pauseOnDisconnect:Bool = true;

  /**
   * Show a notice when a controller connects or disconnects.
   */
  public static var showNotices:Bool = true;

  static var initialized:Bool = false;

  public static function init():Void
  {
    if (initialized) return;
    initialized = true;
    FlxG.gamepads.deviceConnected.add(onConnected);
    FlxG.gamepads.deviceDisconnected.add(onDisconnected);
    applySettings();
  }

  /**
   * Copies the haptics options to every controller's rumble.
   */
  public static function applySettings():Void
  {
    FlxGamepadRumble.scale = Math.max(0, Math.min(1, Preferences.hapticsIntensityMultiplier));
  }

  /**
   * The controller the player used last, or the first connected one.
   */
  public static var current(get, never):Null<FlxGamepad>;

  static function get_current():Null<FlxGamepad>
  {
    final last:Null<FlxGamepad> = flixel.input.FlxInputDevices.lastGamepad;
    if (last != null && last.connected) return last;
    return FlxG.gamepads.lastActive ?? FlxG.gamepads.firstActive;
  }

  /**
   * True when the last input came from a controller, so prompts should show controller buttons.
   */
  public static var usingGamepad(get, never):Bool;

  static function get_usingGamepad():Bool
  {
    return flixel.input.FlxInputDevices.usingGamepad && current != null;
  }

  /**
   * Plays a rumble preset (tick, tap, hit, heavy, double, heartbeat or rise) on the controller in use.
   * Follows the haptics options: `gameplay` rumbles are skipped when the player turned note haptics off.
   */
  public static function rumble(name:String, strength:Float = 1, gameplay:Bool = false, priority:Int = 0):Bool
  {
    final pattern:Null<FlxRumblePattern> = FlxRumblePattern.preset(name);
    return pattern != null && playPattern(pattern, strength, gameplay, priority);
  }

  /**
   * Plays a rumble pattern on the controller in use.
   */
  public static function playPattern(pattern:FlxRumblePattern, strength:Float = 1, gameplay:Bool = false, priority:Int = 0):Bool
  {
    final pad:Null<FlxGamepad> = current;
    if (pad == null || !usingGamepad) return false;
    if (!funkin.util.system.HapticUtil.allowed(gameplay)) return false;
    applySettings();
    return pad.playRumble(pattern, strength, priority);
  }

  /**
   * Rumbles on the beat, `count` times at `bpm`.
   */
  public static function beats(bpm:Float, count:Int = 4, strength:Float = 0.6, gameplay:Bool = true):Bool
  {
    return playPattern(FlxRumblePattern.beats(bpm, count, strength), 1, gameplay);
  }

  public static function stopRumble():Void
  {
    for (pad in FlxG.gamepads.getConnectedGamepads()) pad.rumbler.stop();
  }

  /**
   * The button names bound to `control` on the controller in use, such as "Cross" or "ZR",
   * or an empty array when no controller is connected.
   */
  public static function buttonNames(control:Control, ?pad:FlxGamepad):Array<String>
  {
    final gamepad:Null<FlxGamepad> = pad ?? current;
    final player = PlayerSettings.player1;
    if (gamepad == null || player == null) return [];
    final ids:Array<Int> = player.controls.getInputsFor(control, Gamepad(gamepad.id));
    final names:Array<String> = [];
    for (id in ids)
    {
      final name:String = gamepad.buttonName((id : FlxGamepadInputID));
      if (!names.contains(name)) names.push(name);
    }
    return names;
  }

  /**
   * The first button name bound to `control`, for short prompts, or `fallback`.
   */
  public static function buttonName(control:Control, fallback:String = ''):String
  {
    final names = buttonNames(control);
    return names.length > 0 ? names[0] : fallback;
  }

  /**
   * "xbox", "playstation", "nintendo" or "generic" for the controller in use, to pick prompt icons.
   */
  public static function promptStyle():String
  {
    final pad:Null<FlxGamepad> = current;
    return pad == null ? 'generic' : pad.promptStyle;
  }

  static function describe(pad:FlxGamepad):String
  {
    final name:String = pad.name != null && pad.name.length > 0 ? pad.name : 'Controller';
    return pad.slot >= 0 ? '$name (player ${pad.slot + 1})' : name;
  }

  static function isReal(pad:FlxGamepad):Bool
  {
    #if FEATURE_BLUETOOTH
    return extension.bluetooth.ControllerPresence.isRealController(pad.name);
    #else
    return true;
    #end
  }

  static function onConnected(pad:FlxGamepad):Void
  {
    if (!isReal(pad)) return;
    if (showNotices) notify('Controller connected: ${describe(pad)}');
    applySettings();
    pad.playRumble(FlxRumblePattern.double(), 0.6);
  }

  static function onDisconnected(pad:FlxGamepad):Void
  {
    if (!isReal(pad)) return;
    if (showNotices) notify('Controller disconnected: ${describe(pad)}');
    final wasInUse:Bool = flixel.input.FlxInputDevices.lastGamepad == pad || FlxG.gamepads.numActiveGamepads == 0;
    if (!pauseOnDisconnect || !wasInUse) return;
    final game:Null<funkin.play.PlayState> = funkin.play.PlayState.instance;
    if (game == null || FlxG.state != game || game.subState != null) return;
    if (game.gameplayState?.isGamePaused ?? false) return;
    game.pause();
  }

  static function notify(text:String):Void
  {
    funkin.util.mobile.DeviceSupport.toast(text);
    funkin.util.logging.AntiCrash.notify(text);
  }
}
