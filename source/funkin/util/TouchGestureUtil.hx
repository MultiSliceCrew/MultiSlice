package funkin.util;

import flixel.FlxG;

class TouchGestureUtil
{
  public static inline final DRAG_SLOP:Float = 12;
  public static inline final MAX_RATIO_STEP:Float = 1.25;

  public static inline final PINCH_DEAD_ZONE:Float = 0.04;

  public static inline final PAN_DEAD_ZONE:Float = 6;

  public static var startedOverUI(default, null):Bool = false;

  public static var zooming(default, null):Bool = false;

  public static var panning(default, null):Bool = false;

  public static var active(default, null):Bool = false;

  public static var panX(default, null):Float = 0;

  public static var panY(default, null):Float = 0;

  public static var zoomRatio(default, null):Float = 1;

  public static var centerX(default, null):Float = 0;

  public static var centerY(default, null):Float = 0;

  public static var dragging(default, null):Bool = false;

  public static var dragX(default, null):Float = 0;

  public static var dragY(default, null):Float = 0;

  public static var dragStartX(default, null):Float = 0;

  public static var dragStartY(default, null):Float = 0;

  public static var dragEnded(default, null):Bool = false;

  public static var velocityX(default, null):Float = 0;

  public static var velocityY(default, null):Float = 0;

  public static var usedTwoFingers(default, null):Bool = false;

  static var lastDistance:Float = -1;
  static var startDistance:Float = -1;
  static var startCenterX:Float = 0;
  static var startCenterY:Float = 0;
  static var firstId:Int = -1;
  static var secondId:Int = -1;
  static var lastCenterX:Float = 0;
  static var lastCenterY:Float = 0;
  static var dragId:Int = -1;
  static var lastX:Float = 0;
  static var lastY:Float = 0;
  static var pendingDrag:Bool = false;
  static var lastFrame:Float = -1;
  static var lastResult:Bool = false;

  public static function update():Bool
  {
    #if FLX_TOUCH
    if (lastFrame == FlxG.game.ticks) return lastResult;
    lastFrame = FlxG.game.ticks;
    lastResult = compute();
    return lastResult;
    #else
    return false;
    #end
  }

  #if FLX_TOUCH
  static function compute():Bool
  {
    final touches = [for (touch in FlxG.touches.list) if (touch.pressed && !TouchUtil.isBlocked(touch)) touch];
    touches.sort((a, b) -> a.touchPointID - b.touchPointID);
    dragEnded = false;
    dragX = 0;
    dragY = 0;

    if (touches.length >= 2)
    {
      endDrag(false);
      usedTwoFingers = true;
      var first = null;
      var second = null;
      for (touch in touches)
      {
        if (touch.touchPointID == firstId) first = touch;
        else if (touch.touchPointID == secondId) second = touch;
      }
      var fresh:Bool = lastDistance <= 0;
      if (first == null || second == null)
      {
        first = touches[0];
        second = touches[1];
        fresh = true;
      }
      if (first.justPressed || second.justPressed) fresh = true;
      firstId = first.touchPointID;
      secondId = second.touchPointID;

      final distanceX:Float = first.gameX - second.gameX;
      final distanceY:Float = first.gameY - second.gameY;
      final distance:Float = Math.sqrt(distanceX * distanceX + distanceY * distanceY);
      centerX = (first.gameX + second.gameX) / 2;
      centerY = (first.gameY + second.gameY) / 2;

      if (fresh)
      {
        startDistance = distance;
        startCenterX = centerX;
        startCenterY = centerY;
        zooming = false;
        panning = false;
        if (!startedOverUI) startedOverUI = TouchUtil.isOverUI(centerX, centerY);
      }

      if (!zooming && startDistance > 0 && Math.abs(distance / startDistance - 1) > PINCH_DEAD_ZONE) zooming = true;
      if (!panning)
      {
        final moveX:Float = centerX - startCenterX;
        final moveY:Float = centerY - startCenterY;
        if (Math.sqrt(moveX * moveX + moveY * moveY) > PAN_DEAD_ZONE) panning = true;
      }

      panX = fresh || !panning ? 0 : centerX - lastCenterX;
      panY = fresh || !panning ? 0 : centerY - lastCenterY;
      zoomRatio = (fresh || !zooming || distance <= 0 || lastDistance <= 0) ? 1 : Math.min(MAX_RATIO_STEP, Math.max(1 / MAX_RATIO_STEP, distance / lastDistance));

      lastDistance = distance;
      lastCenterX = centerX;
      lastCenterY = centerY;
      active = true;
      return true;
    }

    resetPinch();

    if (touches.length == 1)
    {
      final touch = touches[0];
      if (touch.touchPointID != dragId || touch.justPressed)
      {
        if (touch.justPressed) startedOverUI = TouchUtil.isOverUI(touch.gameX, touch.gameY);
        dragId = touch.touchPointID;
        dragStartX = lastX = touch.gameX;
        dragStartY = lastY = touch.gameY;
        pendingDrag = !usedTwoFingers || touch.justPressed;
        if (touch.justPressed) usedTwoFingers = false;
        dragging = false;
        velocityX = velocityY = 0;
        return false;
      }

      final dx:Float = touch.gameX - lastX;
      final dy:Float = touch.gameY - lastY;
      lastX = touch.gameX;
      lastY = touch.gameY;

      if (!dragging && pendingDrag && !usedTwoFingers && !startedOverUI)
      {
        final ox:Float = touch.gameX - dragStartX;
        final oy:Float = touch.gameY - dragStartY;
        if (Math.sqrt(ox * ox + oy * oy) > DRAG_SLOP)
        {
          dragging = true;
          dragX = ox;
          dragY = oy;
          return false;
        }
      }

      if (dragging)
      {
        dragX = dx;
        dragY = dy;
        final elapsed:Float = Math.max(0.0001, FlxG.elapsed);
        velocityX = velocityX * 0.5 + dx / elapsed * 0.5;
        velocityY = velocityY * 0.5 + dy / elapsed * 0.5;
      }
      return false;
    }

    endDrag(true);
    if (touches.length == 0)
    {
      usedTwoFingers = false;
      startedOverUI = false;
    }
    return false;
  }
  #end

  static function endDrag(fling:Bool):Void
  {
    if (dragging)
    {
      dragEnded = true;
      if (!fling) velocityX = velocityY = 0;
    }
    dragging = false;
    pendingDrag = false;
    dragId = -1;
  }

  static function resetPinch():Void
  {
    active = false;
    zooming = false;
    panning = false;
    firstId = secondId = -1;
    startDistance = -1;
    panX = 0;
    panY = 0;
    zoomRatio = 1;
    lastDistance = -1;
  }

  public static function reset():Void
  {
    resetPinch();
    endDrag(false);
    dragEnded = false;
    usedTwoFingers = false;
    startedOverUI = false;
    velocityX = velocityY = 0;
  }
}
