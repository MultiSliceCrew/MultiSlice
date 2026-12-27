package funkin.input.gamepad;

#if FEATURE_BLUETOOTH
import extension.bluetooth.ActionResult;
import extension.bluetooth.BluetoothAction;
import extension.bluetooth.Bluetooth;
import extension.bluetooth.BluetoothDevice;
import extension.bluetooth.ControllerPresence;
import extension.bluetooth.InputLink;
import extension.bluetooth.Reconnector;
import funkin.ui.bluetooth.ControllerPopup;
import funkin.ui.bluetooth.ControllerPopup.PopupMode;
import haxe.Timer;

class BluetoothControllers
{
  public static var scanEvery:Int = 45;
  public static var scanSeconds:Int = 10;

  public static var started(default, null):Bool = false;

  static var dismissed:Map<String, Bool> = new Map();
  static var scanTimer:Null<Timer> = null;
  static var firstScan:Null<Timer> = null;

  public static function init():Void
  {
    if (Preferences.bluetoothControllers) start();
  }

  public static function setEnabled(value:Bool):Void
  {
    if (value) start();
    else
      stop();
  }

  public static function start():Void
  {
    if (started) return;
    started = true;

    #if android
    if (!Bluetooth.hasPermission) Bluetooth.requestPermission();
    #end

    ControllerPopup.init();
    ControllerPopup.onPrimary = onPrimary;
    ControllerPopup.onSecondary = onSecondary;

    Bluetooth.onControllerFound.add(onFound);
    Bluetooth.onControllerConnected.add(onConnected);
    Bluetooth.onControllerDisconnected.add(onDisconnected);
    Bluetooth.onActionResult.add(onResult);
    Bluetooth.onBatteryLow.add(onBatteryLow);
    Bluetooth.onUnstable.add(onUnstable);
    Bluetooth.onRememberedChanged.add(saveRemembered);
    Bluetooth.setRemembered(loadRemembered());
    Bluetooth.autoReconnect = true;
    Reconnector.enabled = true;
    Bluetooth.start();

    firstScan = Timer.delay(scan, 3000);
    scanTimer = new Timer(scanEvery * 1000);
    scanTimer.run = scan;
  }

  public static function stop():Void
  {
    if (!started) return;
    started = false;

    if (firstScan != null) firstScan.stop();
    if (scanTimer != null) scanTimer.stop();
    firstScan = null;
    scanTimer = null;

    Bluetooth.onControllerFound.remove(onFound);
    Bluetooth.onControllerConnected.remove(onConnected);
    Bluetooth.onControllerDisconnected.remove(onDisconnected);
    Bluetooth.onActionResult.remove(onResult);
    Bluetooth.onBatteryLow.remove(onBatteryLow);
    Bluetooth.onUnstable.remove(onUnstable);
    Bluetooth.onRememberedChanged.remove(saveRemembered);
    Reconnector.enabled = false;
    Reconnector.cancelAll();
    Bluetooth.stop();
    ControllerPopup.hide();
  }

  public static function scan():Void
  {
    if (!started || playing() || !Bluetooth.enabled || Bluetooth.scanning) return;
    #if android
    if (!Bluetooth.hasPermission) return;
    #end
    Bluetooth.startScan(scanSeconds);
  }

  static function playing():Bool
  {
    return funkin.play.PlayState.instance != null;
  }

  static function onFound(device:BluetoothDevice):Void
  {
    if (dismissed.exists(device.address) || playing() || device.busy) return;
    if (ControllerPopup.instance?.showing == true && ControllerPopup.instance?.device != device) return;
    ControllerPopup.show(device, FOUND, null, 10);
  }

  static function onConnected(device:BluetoothDevice):Void
  {
    dismissed.remove(device.address);
    ControllerPopup.show(device, CONNECTED, null, 4);
  }

  static function onDisconnected(device:BluetoothDevice):Void
  {
    ControllerPopup.show(device, DISCONNECTED, null, playing() ? 4 : 7);
  }

  static function onResult(result:ActionResult):Void
  {
    final device:Null<BluetoothDevice> = result.device ?? Bluetooth.get(result.address);
    if (device == null) return;

    if (result.ok)
    {
      if (result.action == BluetoothAction.DISCONNECT && !device.connected) ControllerPopup.show(device, DISCONNECTED, null, 4);
      else if (result.action == BluetoothAction.CONNECT && device.connected) ControllerPopup.show(device, CONNECTED, null, 4);
      return;
    }

    if (result.automatic) return;

    if (result.error == 'use_system_settings') ControllerPopup.hide();
    else
      ControllerPopup.show(device, FAILED, result.error, 6);
  }

  static function onBatteryLow(device:BluetoothDevice):Void
  {
    if (playing()) return;
    ControllerPopup.show(device, BATTERY_LOW, null, 6);
  }

  static function onUnstable(device:BluetoothDevice):Void
  {
    if (playing()) return;
    ControllerPopup.show(device, UNSTABLE, null, 7);
  }

  public static function report():String
  {
    final lines:Array<String> = [];
    for (device in Bluetooth.controllers())
    {
      final stats = Bluetooth.statsOf(device.address);
      final minutes:Float = Bluetooth.batteryMinutesLeft(device.address);
      lines.push('${device.displayName} [${device.address}] ${device.connected ? 'connected' : 'off'}'
        + (device.battery >= 0 ? ' ${device.battery}%' : '')
        + (minutes > 0 ? ' ~${Math.round(minutes)} min left' : '')
        + ' | connects ${stats.connects}, drops ${stats.disconnects}, ${Math.round(stats.connectedSeconds)}s'
        + (stats.unstable ? ' | UNSTABLE' : ''));
    }
    for (device in ControllerPresence.unrecognized())
      lines.push('${device.displayName} is connected, but the game can not read its buttons');
    for (controller in Bluetooth.systemControllers())
      lines.push('${controller.name} is ${controller.model.name} on ${controller.bluetooth ? 'Bluetooth' : 'a cable'}'
        + (controller.battery >= 0 ? ', ${controller.battery}%' : ''));
    for (gamepad in FlxG.gamepads.getConnectedGamepads())
    {
      final link:InputLink = InputLink.of(Std.string(gamepad.id));
      if (link.quality < 0) continue;
      lines.push('${gamepad.name}: ${Math.round(link.rate)} reports/s, ${Math.round(link.delay * 10) / 10} ms late, '
        + '${link.stalls} stalls, quality ${Math.round(link.quality * 100)}%');
    }
    return lines.length > 0 ? lines.join('\n') : 'No controllers known';
  }

  static function saveFile():flixel.util.FlxSave
  {
    final save:flixel.util.FlxSave = new flixel.util.FlxSave();
    save.bind('bluetooth', 'MultiSlice');
    return save;
  }

  static function loadRemembered():Array<String>
  {
    try
    {
      final save:flixel.util.FlxSave = saveFile();
      final value:Dynamic = save.data.remembered;
      save.destroy();
      if (Std.isOfType(value, Array)) return [for (entry in (value : Array<Dynamic>)) Std.string(entry)];
    }
    catch (_:Dynamic) {}
    return [];
  }

  static function saveRemembered(addresses:Array<String>):Void
  {
    try
    {
      final save:flixel.util.FlxSave = saveFile();
      save.data.remembered = addresses;
      save.flush();
      save.destroy();
    }
    catch (_:Dynamic) {}
  }

  static function onPrimary(device:BluetoothDevice):Void
  {
    if (ControllerPopup.instance?.mode == BATTERY_LOW || ControllerPopup.instance?.mode == UNSTABLE) return;
    if (device.connected)
    {
      ControllerPopup.show(device, BUSY, Translations.get('bluetooth.disconnecting', null, 'Disconnecting...'), 15);
      if (!device.disconnect()) ControllerPopup.show(device, FAILED, null, 5);
    }
    else
    {
      Bluetooth.stopScan();
      ControllerPopup.show(device, BUSY, Translations.get('bluetooth.connecting', null, 'Connecting...'), 40);
      if (!device.connect()) ControllerPopup.show(device, FAILED, null, 5);
    }
  }

  static function onSecondary(device:BluetoothDevice):Void
  {
    if (!device.connected) dismissed.set(device.address, true);
  }
}
#end
