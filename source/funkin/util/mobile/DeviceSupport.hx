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
#end
#if (desktop || ios)
import lime.net.Connectivity;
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

  public static var networkAvailable(default, null):Bool = true;

  public static final onNetworkAvailable:FlxTypedSignal<Bool->Void> = new FlxTypedSignal<Bool->Void>();

  public static var connectionType(default, null):String = 'unknown';

  public static var metered(default, null):Bool = false;

  public static var keyboardVisible(default, null):Bool = false;

  public static var keyboardHeight(default, null):Int = 0;

  static var initialized:Bool = false;

  static final screenOnReasons:Array<String> = [];

  static var loadingDepth:Int = 0;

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
      networkAvailable = status.available;
      Network.onChange.add(status ->
      {
        connectionType = status.type;
        metered = status.metered;
        setNetwork(status.connected, status.available);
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
    #elseif ios
    try
    {
      ios.net.Network.start();
      online = ios.net.Network.isConnected;
      connectionType = iosNetworkType();
      metered = ios.net.Network.isExpensive;
      networkAvailable = online || Connectivity.online;
      ios.net.Network.onChange.add(connected ->
      {
        connectionType = iosNetworkType();
        metered = ios.net.Network.isExpensive;
        setNetwork(connected, connected || Connectivity.online);
      });
    }
    catch (e:Dynamic)
    {
      online = true;
    }
    try
    {
      ios.ui.Keyboard.onChange.add(visible ->
      {
        keyboardVisible = visible;
        keyboardHeight = visible ? Std.int(ios.ui.Keyboard.height) : 0;
        onKeyboardChange.dispatch(visible, keyboardHeight);
      });
      ios.ui.Keyboard.startMonitoring();
    }
    catch (e:Dynamic) {}
    #elseif desktop
    if (Connectivity.supported)
    {
      online = networkAvailable = Connectivity.online;
      connectionType = Connectivity.type.toString();
      Connectivity.pollInterval = 3;
      Connectivity.onChange.add((connected, type) ->
      {
        connectionType = type.toString();
        setNetwork(connected, connected);
      });
      Connectivity.startMonitoring();
    }
    #end
    startMonitor();
  }

  static function setNetwork(connected:Bool, available:Bool):Void
  {
    final onlineChanged:Bool = connected != online;
    final availableChanged:Bool = available != networkAvailable;
    online = connected;
    networkAvailable = available;
    if (availableChanged) onNetworkAvailable.dispatch(available);
    if (onlineChanged) onNetworkChange.dispatch(connected);
  }

  public static function haptic(kind:UIHaptic):Void
  {
    if (!funkin.util.system.HapticUtil.allowed(false)) return;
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
    if (!funkin.util.system.HapticUtil.hapticsAvailable) return;
    final strength:Float = funkin.Preferences.hapticsIntensityMultiplier;
    try
    {
      switch (kind)
      {
        case TAP: extension.haptics.Haptic.impact(extension.haptics.Haptic.HapticImpact.LIGHT, 0.6 * strength);
        case CONFIRM: extension.haptics.Haptic.notification(extension.haptics.Haptic.HapticNotification.SUCCESS);
        case REJECT: extension.haptics.Haptic.notification(extension.haptics.Haptic.HapticNotification.ERROR);
        case LONG_PRESS: extension.haptics.Haptic.impact(extension.haptics.Haptic.HapticImpact.HEAVY, strength);
        case TICK: extension.haptics.Haptic.selection();
        case DRAG: extension.haptics.Haptic.impact(extension.haptics.Haptic.HapticImpact.SOFT, 0.5 * strength);
      }
    }
    catch (e:Dynamic) {}
    #end
  }

  #if ios
  static function iosNetworkType():String
  {
    return switch ((ios.net.Network.type : Int))
    {
      case 1: 'wifi';
      case 2: 'cellular';
      case 3: 'ethernet';
      case 4: 'other';
      default: 'none';
    };
  }
  #end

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
    #elseif ios
    try
    {
      ios.ui.Screen.keepAwake = has;
    }
    catch (e:Dynamic) {}
    #end
  }

  static var gestureReasons:Array<String> = [];

  /**
   * Protects gameplay from system edge swipes while any reason holds it: on iOS a swipe from an edge needs a second swipe,
   * and on Android 10 and later the left and right edges stop triggering the back gesture.
   */
  public static function deferSystemGestures(reason:String, enabled:Bool):Void
  {
    final had:Bool = gestureReasons.length > 0;
    if (enabled && !gestureReasons.contains(reason)) gestureReasons.push(reason);
    if (!enabled) gestureReasons.remove(reason);
    final has:Bool = gestureReasons.length > 0;
    if (had == has) return;
    #if ios
    try
    {
      ios.ui.SystemGestures.mode = has ? ios.ui.GestureMode.DEFERRED : ios.ui.GestureMode.SHOWN;
    }
    catch (e:Dynamic) {}
    #elseif android
    try
    {
      if (has) androidmanager.view.SystemGestures.excludeEdges(true, true, 0.75);
      else
        androidmanager.view.SystemGestures.clear();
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

  /**
   * Lets the system follow the time each frame takes, so it raises the processor speed as soon as a song gets heavy.
   */
  public static function startGameplayHint(targetFps:Float):Void
  {
    #if android
    if (!lime.system.PerformanceHint.supported) return;
    lime.system.PerformanceHint.start(targetFps > 0 ? targetFps : lime.system.MobilePerformance.refreshRate);
    #elseif (ios || macos)
    extension.macro.apple.Power.setPerformance(true, 'Playing a song');
    #end
  }

  public static function stopGameplayHint():Void
  {
    #if android
    lime.system.PerformanceHint.stop();
    #elseif (ios || macos)
    extension.macro.apple.Power.setPerformance(false);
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
    #elseif ios
    try
    {
      ios.ui.Toast.show(text, long ? ios.ui.Toast.LONG : ios.ui.Toast.SHORT);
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
    #elseif ios
    try
    {
      return ios.ui.Clipboard.text ?? '';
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
    #elseif ios
    try
    {
      ios.ui.Clipboard.text = value;
    }
    catch (e:Dynamic) {}
    #else
    lime.system.Clipboard.text = value;
    #end
    return value;
  }
}
