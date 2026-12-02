package funkin.util.mobile;

import flixel.util.FlxSignal.FlxTypedSignal;
#if android
import androidmanager.content.Clipboard as AndroidClipboard;
import androidmanager.net.Network;
import androidmanager.os.Performance;
import androidmanager.os.Vibrator;
import androidmanager.view.Window;
import androidmanager.widget.Toast;
#end
#if mobile
import lime.system.DeviceMonitor;
import lime.system.MobilePerformance;
#end

enum abstract UIHaptic(Int)
{
  var TAP = 0;
  var CONFIRM = 1;
  var REJECT = 2;
  var LONG_PRESS = 3;
  var TICK = 4;
  var DRAG = 5;
}

class DeviceSupport
{
  public static final onNetworkChange:FlxTypedSignal<Bool->Void> = new FlxTypedSignal<Bool->Void>();

  public static final onKeyboardChange:FlxTypedSignal<(Bool, Int) -> Void> = new FlxTypedSignal<(Bool, Int) -> Void>();

  public static var online(default, null):Bool = true;

  public static var connectionType(default, null):String = 'unknown';

  public static var metered(default, null):Bool = false;

  public static var keyboardVisible(default, null):Bool = false;

  public static var keyboardHeight(default, null):Int = 0;

  static var initialized:Bool = false;

  static final screenOnReasons:Array<String> = [];

  static var loadingDepth:Int = 0;

  static var hintSession:Bool = false;

  static var sustainedSession:Bool = false;

  public static final onThermalChange:FlxTypedSignal<Int->Void> = new FlxTypedSignal<Int->Void>();

  public static var thermalStatus(get, never):Int;

  public static var powerSaveMode(get, never):Bool;

  public static var overheating(get, never):Bool;

  static function get_thermalStatus():Int
  {
    #if mobile
    return DeviceMonitor.thermalStatus;
    #else
    return -1;
    #end
  }

  static function get_powerSaveMode():Bool
  {
    #if mobile
    return DeviceMonitor.powerSaveMode;
    #else
    return false;
    #end
  }

  static function get_overheating():Bool
  {
    #if mobile
    return DeviceMonitor.overheating;
    #else
    return false;
    #end
  }

  public static function thermalLabel():Null<String>
  {
    return switch (thermalStatus)
    {
      case 1: 'LIGHT';
      case 2: 'MODERATE';
      case 3: 'SEVERE';
      case 4: 'CRITICAL';
      case 5: 'EMERGENCY';
      case 6: 'SHUTDOWN';
      default: null;
    }
  }

  static function startMonitor():Void
  {
    #if mobile
    try
    {
      DeviceMonitor.onThermalChange.add(status ->
      {
        onThermalChange.dispatch(status);
        if ((status : Int) >= 3) toast('Your device is getting hot, the game may slow down', true);
      });
      DeviceMonitor.onPowerSaveChange.add(enabled ->
      {
        if (enabled) toast('Battery saver is on, the game may run slower', true);
      });
      DeviceMonitor.start();
    }
    catch (e:Dynamic) {}
    #end
  }

  public static function matchRefreshRate(framerate:Float):Void
  {
    #if mobile
    try
    {
      if (MobilePerformance.supported) MobilePerformance.matchRefreshRate(framerate);
    }
    catch (e:Dynamic) {}
    #end
  }

  static function setSustained(enabled:Bool):Void
  {
    #if mobile
    try
    {
      if (!MobilePerformance.sustainedPerformanceSupported) return;
      if (sustainedSession == enabled) return;
      sustainedSession = enabled;
      MobilePerformance.sustainedPerformance = enabled;
    }
    catch (e:Dynamic) {}
    #end
  }

  public static function init():Void
  {
    if (initialized) return;
    initialized = true;
    #if android
    try
    {
      final status = Network.status;
      online = status.connected;
      connectionType = status.type;
      metered = status.metered;
      Network.onChange.add(status ->
      {
        final changed:Bool = status.connected != online;
        online = status.connected;
        connectionType = status.type;
        metered = status.metered;
        if (changed) onNetworkChange.dispatch(online);
      });
      Network.startListening();
    }
    catch (e:Dynamic)
    {
      online = true;
    }
    try
    {
      Window.onKeyboardChange.add((visible:Bool, height:Int) ->
      {
        keyboardVisible = visible;
        keyboardHeight = visible ? height : 0;
        onKeyboardChange.dispatch(visible, keyboardHeight);
      });
      Window.startListening();
    }
    catch (e:Dynamic) {}
    #end
    startMonitor();
  }

  public static function haptic(kind:UIHaptic):Void
  {
    if (!funkin.util.HapticUtil.allowed(false)) return;
    #if android
    try
    {
      Vibrator.haptic(switch (kind)
      {
        case TAP: VIRTUAL_KEY;
        case CONFIRM: CONFIRM;
        case REJECT: REJECT;
        case LONG_PRESS: LONG_PRESS;
        case TICK: CLOCK_TICK;
        case DRAG: DRAG_START;
      });
    }
    catch (e:Dynamic) {}
    #elseif FEATURE_HAPTICS
    final duration:Float = switch (kind)
    {
      case LONG_PRESS | REJECT: 0.03;
      case CONFIRM: 0.02;
      default: 0.01;
    };
    funkin.util.HapticUtil.vibrate(0, duration, 0.4, 0.5, [funkin.util.HapticUtil.HapticsMode.ALL, funkin.util.HapticUtil.HapticsMode.MENUS_ONLY]);
    #end
  }

  public static function keepScreenOn(reason:String, enabled:Bool):Void
  {
    final had:Bool = screenOnReasons.length > 0;
    if (enabled && !screenOnReasons.contains(reason)) screenOnReasons.push(reason);
    if (!enabled) screenOnReasons.remove(reason);
    final has:Bool = screenOnReasons.length > 0;
    if (had == has) return;
    #if android
    try
    {
      Window.keepScreenOn = has;
    }
    catch (e:Dynamic) {}
    #end
  }

  public static function setLoading(loading:Bool):Void
  {
    loadingDepth = Std.int(Math.max(0, loadingDepth + (loading ? 1 : -1)));
    #if android
    try
    {
      Performance.setGameState(loadingDepth > 0);
    }
    catch (e:Dynamic) {}
    #end
  }

  public static function startGameplayHint(targetFps:Float):Void
  {
    setSustained(true);
    #if android
    try
    {
      if (!Performance.hintSupported) return;
      if (!hintSession) hintSession = Performance.startHintSession(targetFps);
      else
        Performance.setHintTarget(targetFps);
    }
    catch (e:Dynamic) {}
    #end
  }

  public static function reportFrame(seconds:Float):Void
  {
    #if android
    if (!hintSession) return;
    try
    {
      Performance.reportWork(seconds);
    }
    catch (e:Dynamic) {}
    #end
  }

  public static function stopGameplayHint():Void
  {
    setSustained(false);
    #if android
    if (!hintSession) return;
    hintSession = false;
    try
    {
      Performance.closeHintSession();
    }
    catch (e:Dynamic) {}
    #end
  }

  public static function toast(text:String, long:Bool = false):Void
  {
    #if android
    try
    {
      Toast.makeText(text, long ? 1 : 0);
    }
    catch (e:Dynamic) {}
    #end
  }

  public static var clipboard(get, set):String;

  static function get_clipboard():String
  {
    #if android
    try
    {
      return AndroidClipboard.text ?? '';
    }
    catch (e:Dynamic)
    {
      return '';
    }
    #else
    return lime.system.Clipboard.text ?? '';
    #end
  }

  static function set_clipboard(value:String):String
  {
    #if android
    try
    {
      AndroidClipboard.setText(value, 'MultiSlice');
    }
    catch (e:Dynamic) {}
    #else
    lime.system.Clipboard.text = value;
    #end
    return value;
  }
}
