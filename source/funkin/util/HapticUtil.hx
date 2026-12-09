package funkin.util;

import flixel.tweens.FlxTween;
#if FEATURE_HAPTICS
import extension.haptics.Haptic;
#end

/**
 * Utility class for extra vibration functions.
 */
class HapticUtil
{
  /**
   * Tween that is used in increasingVibrate function for tweening vibration amplitude.
   */
  public static var amplitudeTween:FlxTween;

  /**
   * A default vibration preset.
   */
  public static var defaultVibrationPreset(get, never):VibrationPreset;

  /**
   * Indicates if haptics are available.
   */
  public static var hapticsAvailable(get, never):Bool;

  /**
   * Triggers vibration.
   *
   * @param period The time for one complete vibration in seconds.
   * @param duration The time taken for a complete cycle in seconds.
   * @param amplitude The intensity of the vibration (0.0 to 1.0).
   * @param sharpness Controls the feel of vibration.
   */
  public static function vibrate(period:Float = Constants.DEFAULT_VIBRATION_PERIOD, duration:Float = Constants.DEFAULT_VIBRATION_DURATION, amplitude:Float = Constants.DEFAULT_VIBRATION_AMPLITUDE, sharpness:Float = Constants.DEFAULT_VIBRATION_SHARPNESS, ?targetHapticsModes:Array<HapticsMode>):Void
  {
    if (rumbleGamepad(duration, amplitude, sharpness, targetHapticsModes)) return;
    #if FEATURE_HAPTICS
    if (!HapticUtil.hapticsAvailable) return;

    final hapticsModes:Array<HapticsMode> = targetHapticsModes ?? [HapticsMode.ALL];
    if (!allowed(hapticsModes.contains(HapticsMode.NOTES_ONLY))) return;

    final now:Float = haxe.Timer.stamp();
    if (period <= 0 && duration <= 0.02 && now - lastVibration < MIN_INTERVAL) return;
    lastVibration = now;

    final amplitudeValue = (amplitude * Preferences.hapticsIntensityMultiplier).clamp(0, Constants.MAX_VIBRATION_AMPLITUDE);
    sharpness = (sharpness * feelMultiplier()).clamp(0, 1);

    if (period > 0)
    {
      final durations:Array<Float> = [];
      final amplitudes:Array<Float> = [];
      final sharpnesses:Array<Float> = [];

      final durationPeriod:Float = period / 2;

      for (i in 0...Math.ceil(duration / durationPeriod))
      {
        durations[i] = durationPeriod;
        amplitudes[i] = amplitudeValue;
        sharpnesses[i] = sharpness;
      }

      Haptic.vibratePattern(durations, amplitudes, sharpnesses);
    }
    else
    {
      Haptic.vibrateOneShot(duration, amplitudeValue, sharpness);
    }
    #end
  }

  /**
   * Rumbles the controller the player is using instead of the phone.
   *
   * @return Whether a controller was rumbled.
   */
  public static function rumbleGamepad(duration:Float, amplitude:Float, sharpness:Float = 1, ?targetHapticsModes:Array<HapticsMode>):Bool
  {
    #if FLX_GAMEPAD
    if (!flixel.input.FlxInputDevices.usingGamepad) return false;
    final gamepad:Null<flixel.input.gamepad.FlxGamepad> = flixel.input.FlxInputDevices.lastGamepad ?? FlxG.gamepads.lastActive;
    if (gamepad == null || !gamepad.connected || !gamepad.hasRumble()) return false;
    final hapticsModes:Array<HapticsMode> = targetHapticsModes ?? [HapticsMode.ALL];
    final gameplay:Bool = hapticsModes.contains(HapticsMode.NOTES_ONLY);
    if (!allowed(gameplay)) return true;
    final strength:Float = (amplitude * Preferences.hapticsIntensityMultiplier).clamp(0, 1);
    final sharp:Float = (sharpness * feelMultiplier()).clamp(0, 1);
    final ms:Int = Std.int(Math.max(30, duration * 1000));
    gamepad.rumble(strength * (1 - sharp * 0.5), strength * (0.5 + sharp * 0.5), ms);
    if (gameplay && gamepad.hasTriggerRumble) gamepad.rumbleTriggers(strength * sharp * 0.5, strength * sharp * 0.5, ms);
    return true;
    #else
    return false;
    #end
  }

  public static function cancel():Void
  {
    #if FEATURE_HAPTICS
    Haptic.cancel();
    #end
    #if FLX_GAMEPAD
    final gamepad:Null<flixel.input.gamepad.FlxGamepad> = flixel.input.FlxInputDevices.lastGamepad ?? FlxG.gamepads.lastActive;
    if (gamepad != null && gamepad.connected) gamepad.stopRumble();
    #end
  }

  public static function playPattern(pattern:Dynamic, gameplay:Bool = true):Bool
  {
    #if FEATURE_HAPTICS
    if (!allowed(gameplay) || !hapticsAvailable || pattern == null) return false;
    final haptic:extension.haptics.HapticPattern = cast pattern;
    if (haptic.durations.length == 0) return false;
    haptic.copy().scale(Preferences.hapticsIntensityMultiplier).play();
    return true;
    #else
    return false;
    #end
  }

  public static function presetPattern(name:String):Dynamic
  {
    #if FEATURE_HAPTICS
    return switch (name.toLowerCase())
    {
      case 'heartbeat': extension.haptics.HapticPattern.heartbeat();
      case 'explosion': extension.haptics.HapticPattern.explosion();
      case 'countdown': extension.haptics.HapticPattern.countdown();
      case 'success': extension.haptics.HapticPattern.success();
      case 'failure' | 'fail': extension.haptics.HapticPattern.failure();
      default: null;
    }
    #else
    return null;
    #end
  }

  public static function beats(count:Int, bpm:Float, gameplay:Bool = true):Bool
  {
    #if FEATURE_HAPTICS
    return playPattern(new extension.haptics.HapticPattern().beats(bpm, count), gameplay);
    #else
    return false;
    #end
  }

  public static function primitive(name:String, scale:Float = 1, gameplay:Bool = true):Bool
  {
    #if FEATURE_HAPTICS
    if (!allowed(gameplay) || !hapticsAvailable) return false;
    final type:Null<extension.haptics.Haptic.HapticPrimitive> = switch (name.toLowerCase().replace(' ', '_'))
    {
      case 'click': CLICK;
      case 'thud': THUD;
      case 'spin': SPIN;
      case 'quick_rise' | 'rise': QUICK_RISE;
      case 'slow_rise': SLOW_RISE;
      case 'quick_fall' | 'fall': QUICK_FALL;
      case 'tick': TICK;
      case 'low_tick': LOW_TICK;
      default: null;
    }
    if (type == null) return false;
    Haptic.primitive(type, (scale * Preferences.hapticsIntensityMultiplier).clamp(0, 1));
    return true;
    #else
    return false;
    #end
  }

  public static function playAhap(json:String, gameplay:Bool = true):Bool
  {
    #if FEATURE_HAPTICS
    if (!allowed(gameplay) || !hapticsAvailable || json == null || json.length == 0) return false;
    Haptic.playAhap(json);
    return true;
    #else
    return false;
    #end
  }

  static var rumbleHooked:Bool = false;

  public static function startRumble(amplitude:Float = 0.5, sharpness:Float = 0.3, pulse:Float = 0, gameplay:Bool = true):Bool
  {
    #if FEATURE_HAPTICS
    if (!allowed(gameplay) || !hapticsAvailable) return false;
    if (!rumbleHooked)
    {
      rumbleHooked = true;
      FlxG.signals.preStateSwitch.add(stopRumble);
      lime.system.Lifecycle.onBackground.add(stopRumble);
    }
    Haptic.startRumble((amplitude * Preferences.hapticsIntensityMultiplier).clamp(0, Constants.MAX_VIBRATION_AMPLITUDE), sharpness * feelMultiplier(), pulse);
    return true;
    #else
    return false;
    #end
  }

  public static function stopRumble():Void
  {
    #if FEATURE_HAPTICS
    Haptic.stopRumble();
    #end
  }

  static final MIN_INTERVAL:Float = 0.012;

  static var lastVibration:Float = 0;

  public static function allowed(gameplay:Bool):Bool
  {
    return switch (Preferences.hapticsMode)
    {
      case HapticsMode.NONE: false;
      case HapticsMode.NOTES_ONLY: gameplay;
      case HapticsMode.MENUS_ONLY: !gameplay;
      default: true;
    };
  }

  static function feelMultiplier():Float
  {
    return switch (Preferences.hapticsFeel)
    {
      case 'Soft': 0.5;
      case 'Sharp': 1.6;
      default: 1;
    };
  }

  public static function gameplay(duration:Float, amplitude:Float, sharpness:Float = 1):Void
  {
    vibrate(0, duration, amplitude, sharpness, [HapticsMode.ALL, HapticsMode.NOTES_ONLY]);
  }

  public static function preview():Void
  {
    #if FEATURE_HAPTICS
    if (Preferences.hapticsMode == HapticsMode.NONE) return;
    lastVibration = 0;
    Haptic.vibrateOneShot(0.08, (0.5 * Preferences.hapticsIntensityMultiplier).clamp(0, Constants.MAX_VIBRATION_AMPLITUDE), (0.6 * feelMultiplier()).clamp(0, 1));
    #end
  }

  /**
   * Triggers vibration using a preset.
   *
   * @param vibrationPreset Vibration's data.
   */
  public static function vibrateByPreset(?vibrationPreset:VibrationPreset):Void
  {
    if (!HapticUtil.hapticsAvailable) return;

    var preset:VibrationPreset = (vibrationPreset != null) ? vibrationPreset : defaultVibrationPreset;

    vibrate(preset.period, preset.duration, preset.amplitude, preset.sharpness);
  }

  /**
   * Triggers a queue of small vibrations with increasing amplitude.
   * When the amplitudeTween is finished, triggers a single strong vibration.
   * @param startAmplitude Start amplitude value.
   * @param targetAmplitude Target amplitude value.
   * @param tweenDuration Duration of the tween.
   */
  public static function increasingVibrate(startAmplitude:Float, targetAmplitude:Float, tweenDuration:Float = 1):Void
  {
    if (!HapticUtil.hapticsAvailable) return;

    if (amplitudeTween != null) amplitudeTween.cancel();

    amplitudeTween = FlxTween.num(startAmplitude, targetAmplitude, tweenDuration, {
      onComplete: (_) ->
      {
        var finalAmplitude:Float = targetAmplitude * 2;

        vibrate(Constants.DEFAULT_VIBRATION_PERIOD, Constants.DEFAULT_VIBRATION_DURATION, finalAmplitude);
      }
    }, (currentAmplitude:Float) ->
      {
        vibrate(0, Constants.DEFAULT_VIBRATION_DURATION / 10, currentAmplitude);
      });
  }

  static function get_defaultVibrationPreset():VibrationPreset
  {
    return {
      period: Constants.DEFAULT_VIBRATION_PERIOD,
      duration: Constants.DEFAULT_VIBRATION_DURATION,
      amplitude: Constants.DEFAULT_VIBRATION_AMPLITUDE,
      sharpness: Constants.DEFAULT_VIBRATION_SHARPNESS
    };
  }

  static var supportChecked:Bool = false;

  static var supportResult:Bool = true;

  static function deviceSupported():Bool
  {
    #if FEATURE_HAPTICS
    if (!supportChecked)
    {
      supportChecked = true;
      try
      {
        supportResult = Haptic.isSupported();
      }
      catch (e:Dynamic)
      {
        supportResult = true;
      }
    }
    #end
    return supportResult;
  }

  static function get_hapticsAvailable():Bool
  {
    #if FEATURE_HAPTICS
    if (Preferences.hapticsMode != HapticsMode.NONE) return deviceSupported();
    #end

    return false;
  }
}

/**
 * A typedef containing data needed for vibrate function call.
 */
typedef VibrationPreset =
{
  /**
   * The time for one complete vibration.
   */
  var period:Float;

  /**
   * The time taken for a complete cycle.
   */
  var duration:Float;

  /**
   * The distance of movement of the wave from its original position.
   */
  var amplitude:Float;

  /**
   * Controls the feel of vibration.
   */
  var sharpness:Float;
}

/**
 * An abstract for vibrations preference.
 */
enum abstract HapticsMode(Int) from Int to Int
{
  /**
   * Haptics are completely disabled.
   */
  public var NONE:Int = 0;

  /**
   * Only note haptics are enabled.
   */
  public var NOTES_ONLY:Int = 1;

  /**
   * All the haptics are enabled.
   */
  public var ALL:Int = 2;

  public var MENUS_ONLY:Int = 3;
}
