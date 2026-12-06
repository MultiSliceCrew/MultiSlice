package funkin.ui.bluetooth;

#if FEATURE_BLUETOOTH
import extension.bluetooth.BluetoothDevice;
import extension.bluetooth.ControllerType;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.MouseEvent;
import openfl.events.TouchEvent;
import openfl.text.TextField;
import openfl.text.TextFieldAutoSize;
import openfl.text.TextFormat;
import openfl.text.TextFormatAlign;

enum PopupMode
{
  FOUND;
  CONNECTED;
  DISCONNECTED;
  BUSY;
  FAILED;
  BATTERY_LOW;
  UNSTABLE;
}

class ControllerPopup extends Sprite
{
  static inline final BASE_WIDTH:Float = 560;
  static inline final BASE_HEIGHT:Float = 128;
  static inline final IMAGE_PATH:String = 'assets/multi/images/bluetooth/controller-';

  public static var instance(default, null):Null<ControllerPopup> = null;

  public static var onPrimary:Null<BluetoothDevice->Void> = null;
  public static var onSecondary:Null<BluetoothDevice->Void> = null;

  public var device(default, null):Null<BluetoothDevice> = null;
  public var mode(default, null):PopupMode = FOUND;
  public var showing(default, null):Bool = false;

  final panel:Sprite;
  final image:Bitmap;
  final title:TextField;
  final label:TextField;
  final primary:Sprite;
  final primaryText:TextField;
  final secondary:Sprite;
  final secondaryText:TextField;

  var progress:Float = 0;
  var hideAt:Float = -1;
  var lastTap:Float = 0;
  var scale:Float = 1;
  var lastWidth:Int = 0;
  var lastHeight:Int = 0;
  var images:Map<String, Null<BitmapData>> = new Map();

  public static function init():Void
  {
    if (instance != null) return;
    instance = new ControllerPopup();
    FlxG.stage.addChild(instance);
  }

  public static function show(device:BluetoothDevice, mode:PopupMode, ?message:String, autoHide:Float = 8):Void
  {
    if (instance == null) init();
    instance.open(device, mode, message, autoHide);
  }

  public static function hide():Void
  {
    if (instance != null) instance.close();
  }

  public function new()
  {
    super();

    mouseEnabled = false;
    visible = false;

    panel = new Sprite();
    addChild(panel);

    image = new Bitmap(null, AUTO, true);
    panel.addChild(image);

    title = makeText(0xFFFFFF, true);
    label = makeText(0xB8BCC8, false);
    panel.addChild(title);
    panel.addChild(label);

    primaryText = makeText(0xFFFFFF, true);
    primary = makeButton(primaryText, pressPrimary);
    secondaryText = makeText(0xFFFFFF, true);
    secondary = makeButton(secondaryText, pressSecondary);
    panel.addChild(primary);
    panel.addChild(secondary);

    addEventListener(Event.ENTER_FRAME, onFrame);
  }

  public function open(device:BluetoothDevice, mode:PopupMode, ?message:String, autoHide:Float = 8):Void
  {
    this.device = device;
    this.mode = mode;

    final name:String = device.displayName.length > 34 ? device.displayName.substr(0, 33) + '…' : device.displayName;

    title.text = switch (mode)
    {
      case FOUND: Translations.get('bluetooth.found', null, 'Controller found');
      case CONNECTED: Translations.get('bluetooth.connected', null, 'Controller connected');
      case DISCONNECTED: Translations.get('bluetooth.disconnected', null, 'Controller disconnected');
      case BUSY: message ?? Translations.get('bluetooth.connecting', null, 'Connecting...');
      case FAILED: Translations.get('bluetooth.failed', null, 'Could not connect');
      case BATTERY_LOW: Translations.get('bluetooth.battery-low', null, 'Controller battery low');
      case UNSTABLE: Translations.get('bluetooth.unstable', null, 'Controller keeps disconnecting');
    }

    label.text = mode == BATTERY_LOW && device.battery >= 0 ? '$name (${device.battery}%)' : name;

    switch (mode)
    {
      case FOUND, DISCONNECTED, FAILED:
        setButton(primary, primaryText, Translations.get('bluetooth.connect', null, 'Connect'), 0x2F7DF6);
        setButton(secondary, secondaryText, mode == FOUND ? Translations.get('bluetooth.not-now', null, 'Not now') : Translations.get('bluetooth.close', null, 'Close'),
          0x3A3D4A);
      case CONNECTED:
        setButton(primary, primaryText, Translations.get('bluetooth.disconnect', null, 'Disconnect'), 0xD9484F);
        setButton(secondary, secondaryText, Translations.get('bluetooth.close', null, 'Close'), 0x3A3D4A);
      case BUSY:
        primary.visible = false;
        secondary.visible = false;
      case BATTERY_LOW, UNSTABLE:
        setButton(secondary, secondaryText, Translations.get('bluetooth.close', null, 'Close'), 0x3A3D4A);
    }

    if (mode == BATTERY_LOW || mode == UNSTABLE)
    {
      primary.visible = false;
      secondary.visible = true;
    }
    else if (mode != BUSY)
    {
      primary.visible = true;
      secondary.visible = true;
    }

    image.bitmapData = controllerImage(device.controller);

    hideAt = autoHide > 0 ? haxe.Timer.stamp() + autoHide : -1;
    showing = true;
    visible = true;
    parent?.setChildIndex(this, parent.numChildren - 1);
    layout(true);
  }

  public function close():Void
  {
    showing = false;
    hideAt = -1;
  }

  function controllerImage(type:ControllerType):Null<BitmapData>
  {
    final key:String = type == NONE ? 'generic' : type;
    if (images.exists(key)) return images.get(key);

    var data:Null<BitmapData> = null;
    try
    {
      data = openfl.utils.Assets.getBitmapData(IMAGE_PATH + key + '.png');
    }
    catch (e:Dynamic) {}

    if (data == null && key != 'generic') data = controllerImage(GENERIC);
    images.set(key, data);
    return data;
  }

  function makeText(color:Int, bold:Bool):TextField
  {
    final field:TextField = new TextField();
    field.selectable = false;
    field.mouseEnabled = false;
    field.multiline = true;
    field.wordWrap = false;
    field.autoSize = TextFieldAutoSize.LEFT;
    field.defaultTextFormat = new TextFormat('_sans', 20, color, bold);
    return field;
  }

  function makeButton(text:TextField, action:Void->Void):Sprite
  {
    final button:Sprite = new Sprite();
    button.buttonMode = true;
    button.mouseChildren = false;
    button.addChild(text);

    final press = function():Void
    {
      final now:Float = haxe.Timer.stamp();
      if (now - lastTap < 0.3 || !showing || !button.visible) return;
      lastTap = now;
      action();
    };

    button.addEventListener(MouseEvent.MOUSE_DOWN, block);
    button.addEventListener(MouseEvent.MOUSE_UP, function(event:MouseEvent):Void
    {
      event.stopImmediatePropagation();
      press();
    });
    button.addEventListener(TouchEvent.TOUCH_BEGIN, blockTouch);
    button.addEventListener(TouchEvent.TOUCH_END, function(event:TouchEvent):Void
    {
      event.stopImmediatePropagation();
      press();
    });
    button.addEventListener(MouseEvent.MOUSE_OVER, function(_):Void button.alpha = 0.85);
    button.addEventListener(MouseEvent.MOUSE_OUT, function(_):Void button.alpha = 1);
    return button;
  }

  function setButton(button:Sprite, text:TextField, value:String, color:Int):Void
  {
    text.text = value;
    button.name = Std.string(color);
  }

  function block(event:MouseEvent):Void
  {
    event.stopImmediatePropagation();
  }

  function blockTouch(event:TouchEvent):Void
  {
    event.stopImmediatePropagation();
  }

  function pressPrimary():Void
  {
    if (device != null && onPrimary != null) onPrimary(device);
  }

  function pressSecondary():Void
  {
    if (device != null && onSecondary != null) onSecondary(device);
    close();
  }

  function onFrame(_:Event):Void
  {
    if (!visible) return;

    final elapsed:Float = Math.min(0.05, FlxG.elapsed);
    if (hideAt > 0 && haxe.Timer.stamp() >= hideAt) close();

    progress += (showing ? 1 : -1) * elapsed * 5;
    progress = Math.max(0, Math.min(1, progress));

    if (!showing && progress <= 0)
    {
      visible = false;
      device = null;
      return;
    }

    layout(false);
  }

  function layout(force:Bool):Void
  {
    if (stage == null) return;

    final width:Int = stage.stageWidth;
    final height:Int = stage.stageHeight;

    if (force || width != lastWidth || height != lastHeight)
    {
      lastWidth = width;
      lastHeight = height;
      scale = Math.min(width / 1280, height / 720);
      if (scale <= 0) scale = 1;
      redraw();
    }

    final eased:Float = 1 - Math.pow(1 - progress, 3);
    panel.x = (width - BASE_WIDTH * scale) / 2;
    panel.y = -BASE_HEIGHT * scale + (BASE_HEIGHT * scale + 16 * scale) * eased;
    panel.alpha = eased;
  }

  function redraw():Void
  {
    final w:Float = BASE_WIDTH * scale;
    final h:Float = BASE_HEIGHT * scale;
    final pad:Float = 14 * scale;

    panel.graphics.clear();
    panel.graphics.beginFill(0x000000, 0.35);
    panel.graphics.drawRoundRect(0, 4 * scale, w, h, 28 * scale, 28 * scale);
    panel.graphics.endFill();
    panel.graphics.beginFill(0x1C1E26, 0.95);
    panel.graphics.lineStyle(2 * scale, 0x3A3F52, 1);
    panel.graphics.drawRoundRect(0, 0, w, h, 28 * scale, 28 * scale);
    panel.graphics.endFill();

    final imageHeight:Float = h - pad * 2;
    if (image.bitmapData != null)
    {
      final ratio:Float = imageHeight / image.bitmapData.height;
      image.scaleX = image.scaleY = ratio;
      image.x = pad;
      image.y = pad;
    }
    final textX:Float = pad * 2 + imageHeight * (256 / 176);

    format(title, 22);
    format(label, 17);
    title.x = textX;
    title.y = pad;
    label.x = textX;
    label.y = title.y + title.height;

    final buttonHeight:Float = 40 * scale;
    final buttonY:Float = h - pad - buttonHeight;
    var right:Float = w - pad;

    for (entry in [{button: secondary, text: secondaryText}, {button: primary, text: primaryText}])
    {
      format(entry.text, 18);
      final buttonWidth:Float = Math.max(110 * scale, entry.text.width + 28 * scale);
      final color:Int = Std.parseInt(entry.button.name) ?? 0x3A3D4A;
      entry.button.graphics.clear();
      entry.button.graphics.beginFill(color, 1);
      entry.button.graphics.drawRoundRect(0, 0, buttonWidth, buttonHeight, 18 * scale, 18 * scale);
      entry.button.graphics.endFill();
      entry.text.x = (buttonWidth - entry.text.width) / 2;
      entry.text.y = (buttonHeight - entry.text.height) / 2;
      right -= buttonWidth;
      entry.button.x = right;
      entry.button.y = buttonY;
      right -= 10 * scale;
    }
  }

  function format(field:TextField, size:Int):Void
  {
    final current:TextFormat = field.defaultTextFormat;
    current.size = Math.round(size * scale);
    current.align = TextFormatAlign.LEFT;
    field.defaultTextFormat = current;
    field.setTextFormat(current);
  }
}
#end
