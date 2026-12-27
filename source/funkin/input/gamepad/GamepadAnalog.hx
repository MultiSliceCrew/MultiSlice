package funkin.input.gamepad;

import flixel.FlxG;
import flixel.input.gamepad.FlxGamepad;
import flixel.input.gamepad.FlxGamepadInputID;

/**
 * Analog sticks and triggers for menus, editors and scripts.
 * Gives every gamepad a round dead zone from the preferences, so menus and gameplay agree on when a stick counts.
 */
class GamepadAnalog
{
  static var started:Bool = false;

  public static function init():Void
  {
    if (started) return;
    started = true;
    FlxG.gamepads.deviceConnected.add(apply);
    applySettings();
  }

  public static function applySettings():Void
  {
    if (FlxG.gamepads == null) return;
    for (gamepad in FlxG.gamepads.getConnectedGamepads()) apply(gamepad);
  }

  static function apply(gamepad:FlxGamepad):Void
  {
    if (gamepad == null) return;
    gamepad.deadZoneMode = CIRCULAR;
    gamepad.deadZone = Preferences.stickDeadZone / 100;
  }

  static function target(?gamepad:FlxGamepad):Null<FlxGamepad>
  {
    return gamepad ?? FlxInputDevicesBridge.lastGamepad() ?? FlxG.gamepads.lastActive;
  }

  /**
   * The left or right stick, from -1 to 1 on each axis, with the dead zone removed and `curve` applied to the distance.
   * Down and right are positive.
   */
  public static function stick(left:Bool = true, ?gamepad:FlxGamepad, curve:Float = 1):{x:Float, y:Float}
  {
    final pad:Null<FlxGamepad> = target(gamepad);
    if (pad == null) return {x: 0, y: 0};
    final id:FlxGamepadInputID = left ? LEFT_ANALOG_STICK : RIGHT_ANALOG_STICK;
    final raw:AnalogStick = new AnalogStick(Preferences.stickDeadZone / 100, Preferences.stickDiagonals);
    raw.set(rawAxis(pad, id, true), rawAxis(pad, id, false));
    return raw.scaled(curve);
  }

  /**
   * How far the stick is pushed, 0 to 1, after the dead zone.
   */
  public static function strength(left:Bool = true, ?gamepad:FlxGamepad):Float
  {
    final value = stick(left, gamepad);
    return Math.min(1, Math.sqrt(value.x * value.x + value.y * value.y));
  }

  /**
   * The angle of the stick in degrees, 0 is right and 90 is up, or `NaN` when it is centered.
   */
  public static function angle(left:Bool = true, ?gamepad:FlxGamepad):Float
  {
    final value = stick(left, gamepad);
    if (value.x == 0 && value.y == 0) return Math.NaN;
    var degrees:Float = Math.atan2(-value.y, value.x) * 180 / Math.PI;
    if (degrees < 0) degrees += 360;
    return degrees;
  }

  /**
   * How far a trigger is pulled, 0 to 1.
   */
  public static function trigger(left:Bool = true, ?gamepad:FlxGamepad):Float
  {
    final pad:Null<FlxGamepad> = target(gamepad);
    if (pad == null) return 0;
    return Math.max(0, Math.min(1, pad.getAxis(left ? LEFT_TRIGGER : RIGHT_TRIGGER)));
  }

  /**
   * A speed for scrolling lists with the stick: 0 inside the dead zone, up to `max` steps a second when fully pushed.
   */
  public static function scrollRate(left:Bool = true, ?gamepad:FlxGamepad, min:Float = 4, max:Float = 20):Float
  {
    final amount:Float = strength(left, gamepad);
    return amount <= 0 ? 0 : min + (max - min) * amount * amount;
  }

  @:access(flixel.input.gamepad.FlxGamepad)
  static function rawAxis(pad:FlxGamepad, id:FlxGamepadInputID, horizontal:Bool):Float
  {
    final mapped = pad.mapping?.getAnalogStick(id);
    if (mapped == null) return 0;
    return pad.getAxisValue(horizontal ? mapped.x : mapped.y);
  }
}

private class FlxInputDevicesBridge
{
  public static inline function lastGamepad():Null<FlxGamepad>
  {
    return flixel.input.FlxInputDevices.usingGamepad ? flixel.input.FlxInputDevices.lastGamepad : null;
  }
}
