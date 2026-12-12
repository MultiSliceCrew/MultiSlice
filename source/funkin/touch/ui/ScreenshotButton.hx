package funkin.touch.ui;

#if android
import funkin.util.plugins.ScreenshotPlugin;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.MouseEvent;
import openfl.events.TouchEvent;

class ScreenshotButton extends Sprite
{
  public static final ICON:String = 'assets/multi/images/mobile/screenshotButton.png';

  public static var buttonSize:Float = 0.12;
  public static var margin:Float = 0.025;
  public static var idleAlpha:Float = 0.6;
  public static var holdTime:Float = 0.6;

  public static var instance(default, null):Null<ScreenshotButton> = null;

  final button:Sprite;
  var icon:Null<Bitmap> = null;
  var pressId:Int = -2;
  var pressTime:Float = 0;
  var held:Bool = false;
  var lastWidth:Int = 0;
  var lastHeight:Int = 0;
  var iconFailed:Bool = false;

  public static function init():Void
  {
    if (instance != null) return;
    instance = new ScreenshotButton();
    FlxG.stage.addChild(instance);
  }

  public function new()
  {
    super();

    button = new Sprite();
    button.mouseChildren = false;
    button.alpha = idleAlpha;
    addChild(button);

    mouseEnabled = false;
    visible = false;

    button.addEventListener(TouchEvent.TOUCH_BEGIN, onPress);
    button.addEventListener(MouseEvent.MOUSE_DOWN, block);
    button.addEventListener(MouseEvent.MOUSE_UP, block);
    button.addEventListener(MouseEvent.CLICK, block);
    addEventListener(Event.ADDED_TO_STAGE, onAdded);
    addEventListener(Event.ENTER_FRAME, onFrame);
  }

  var listening:Bool = false;

  function onAdded(_:Event):Void
  {
    if (listening) return;
    listening = true;
    stage.addEventListener(TouchEvent.TOUCH_END, onRelease, false, 20001);
    stage.addEventListener(TouchEvent.TOUCH_MOVE, onMove, false, 20001);
    stage.addEventListener(Event.DEACTIVATE, onDeactivate);
  }

  function onDeactivate(_:Event):Void
  {
    resetPress();
  }

  function resetPress():Void
  {
    pressId = -2;
    held = false;
    button.alpha = idleAlpha;
    button.scaleX = button.scaleY = 1;
    layout(true);
  }

  function block(event:MouseEvent):Void
  {
    event.stopImmediatePropagation();
  }

  function onPress(event:TouchEvent):Void
  {
    event.stopImmediatePropagation();
    if (pressId != -2 || ScreenshotPlugin.instance.capturing) return;

    pressId = event.touchPointID;
    pressTime = haxe.Timer.stamp();
    held = false;
    button.alpha = 1;
    button.scaleX = button.scaleY = 0.9;
    layout(true);
  }

  function onMove(event:TouchEvent):Void
  {
    if (event.touchPointID == pressId) event.stopImmediatePropagation();
  }

  function onRelease(event:TouchEvent):Void
  {
    if (event.touchPointID != pressId) return;
    event.stopImmediatePropagation();

    final wasHeld:Bool = held;
    resetPress();

    if (!wasHeld && button.hitTestPoint(event.stageX, event.stageY)) ScreenshotPlugin.instance.requestCapture(false);
  }

  function onFrame(_:Event):Void
  {
    final enabled:Bool = Preferences.screenshotButton;
    visible = enabled && !ScreenshotPlugin.instance.capturing && !funkin.touch.input.ControlsHandler.touchControlsHidden;
    if (!enabled) return;

    if (parent == null && FlxG.stage != null) FlxG.stage.addChild(this);
    if (icon != null && !iconUsable(icon))
    {
      button.removeChild(icon);
      icon = null;
    }
    if (icon == null) loadIcon();
    if (parent != null && parent.getChildIndex(this) != parent.numChildren - 1) parent.setChildIndex(this, parent.numChildren - 1);
    layout(false);

    if (pressId != -2 && !held && haxe.Timer.stamp() - pressTime >= holdTime)
    {
      held = true;
      funkin.util.HapticUtil.vibrate(0, 0.05, 0.6);
      ScreenshotPlugin.instance.requestCapture(true);
    }
  }

  static function iconUsable(bitmap:Bitmap):Bool
  {
    final data:Null<BitmapData> = bitmap.bitmapData;
    return data != null && data.width > 0 && data.height > 0 && @:privateAccess data.__isValid;
  }

  function loadIcon():Void
  {
    try
    {
      if (iconFailed || !openfl.utils.Assets.exists(ICON)) return;
      var data:Null<BitmapData> = null;
      try
      {
        data = BitmapData.fromBytes(openfl.utils.Assets.getBytes(ICON));
      }
      catch (e:Dynamic) {}
      if (data == null) data = openfl.utils.Assets.getBitmapData(ICON, false);
      if (data == null || data.width <= 0)
      {
        iconFailed = true;
        return;
      }
      final bitmap:Bitmap = new Bitmap(data, AUTO, true);
      icon = bitmap;
      button.addChild(bitmap);
      layout(true);
    }
    catch (e:Dynamic) {}
  }

  var fallbackSize:Float = -1;

  function drawFallback(size:Float):Void
  {
    if (fallbackSize == size) return;
    fallbackSize = size;
    final g = button.graphics;
    g.clear();
    final half:Float = size / 2;
    g.beginFill(0x000000, 0.55);
    g.drawCircle(0, 0, half);
    g.endFill();
    g.lineStyle(Math.max(2, size * 0.05), 0xFFFFFF, 1);
    final bodyWidth:Float = size * 0.56;
    final bodyHeight:Float = size * 0.38;
    g.drawRoundRect(-bodyWidth / 2, -bodyHeight / 2 + size * 0.04, bodyWidth, bodyHeight, size * 0.1, size * 0.1);
    g.drawRect(-size * 0.1, -bodyHeight / 2 - size * 0.04, size * 0.2, size * 0.06);
    g.drawCircle(0, size * 0.04, size * 0.11);
    g.lineStyle();
  }

  function layout(force:Bool):Void
  {
    if (stage == null) return;
    final picture:Null<Bitmap> = icon;
    if (picture == null)
    {
      final width:Int = stage.stageWidth;
      final height:Int = stage.stageHeight;
      final size:Float = Math.min(width, height) * buttonSize;
      drawFallback(size);
      final gap:Float = Math.min(width, height) * margin;
      button.x = width - gap - size / 2;
      button.y = gap + size / 2;
      lastWidth = 0;
      return;
    }
    if (fallbackSize >= 0)
    {
      button.graphics.clear();
      fallbackSize = -1;
    }

    final width:Int = stage.stageWidth;
    final height:Int = stage.stageHeight;
    if (!force && width == lastWidth && height == lastHeight) return;
    lastWidth = width;
    lastHeight = height;

    final source:BitmapData = picture.bitmapData;
    final size:Float = Math.min(width, height) * buttonSize;
    final ratio:Float = size / Math.max(source.width, source.height);
    final pressed:Float = button.scaleX;

    picture.scaleX = picture.scaleY = ratio;
    picture.x = -source.width * ratio / 2;
    picture.y = -source.height * ratio / 2;

    final gap:Float = Math.min(width, height) * margin;
    var top:Float = gap;
    try
    {
      final notch:openfl.geom.Rectangle = funkin.util.mobile.ScreenUtil.getNotchRect();
      if (notch.height > 0 && notch.right > width - gap - size) top = Math.max(top, notch.bottom + gap);
    }
    catch (e:Dynamic) {}
    final right:Float = width - gap;
    button.x = right - size / 2;
    button.y = top + size / 2;
    button.scaleX = button.scaleY = pressed;
  }
}
#end
