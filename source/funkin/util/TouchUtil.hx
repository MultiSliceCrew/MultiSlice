// Hey!! Slight note from little me, Zack, I got rid of the for loops because essentially the functions
// just return the first touch they find back then. Now it looks more clean but the descriptions
// for some variables are inaccurate. Well they were already inaccurate but still.
// - Zack xoxo
//
// Another slight note from little me, it turns out it WAS accurate,
// I just my ass during clean up just completely forgot. My fault!!
// I gotta focus on multi-touch next time.
// Easy to fix but I'll tackle it for later.
// - Zack
package funkin.util;

import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxObject;
#if FLX_TOUCH
import flixel.input.touch.FlxTouch;
#end
import flixel.input.mouse.FlxMouse;
import flixel.math.FlxPoint;
import haxe.Int64;

/**
 * Utility class for handling touch input within the FlxG context.
 */
class TouchUtil
{
  /**
   * Indicates if any touch is currently pressed.
   */
  public static var pressed(get, never):Bool;

  /**
   * Indicates if any touch was just pressed this frame.
   */
  public static var justPressed(get, never):Bool;

  /**
   * Indicates if any touch was just released this frame.
   */
  public static var justReleased(get, never):Bool;

  /**
   * Indicates if any touch is released this frame.
   */
  public static var released(get, never):Bool;

  /**
   * Indicates if any touch is moved this frame.
   */
  public static var justMoved(get, never):Bool;

  #if mobile
  /**
   * The first touch in the FlxG.touches list.
   */
  public static var touch(get, never):FlxTouch;
  #else

  /**
   * The first touch in the FlxG.touches list.
   */
  public static var touch(get, never):FlxMouse;
  #end

  /**
   * Checks if the specified object overlaps with any active touch.
   *
   * @param object The FlxBasic object to check for overlap.
   * @param camera Optional camera for the overlap check. Defaults to the object's camera.
   *
   * @return `true` if there is an overlap with any touch; `false` otherwise.
   */
  public static function overlaps(?object:FlxBasic, ?camera:FlxCamera):Bool
  {
    if (object == null || touch == null) return false;
    final target:Null<FlxCamera> = camera ?? object.getDefaultCamera();
    if (target != null && !target.visible) return false;

    return touch.overlaps(object, target);
  }

  /**
   * Checks if the specified object overlaps with any active touch using precise point checks.
   *
   * @param object The FlxObject to check for overlap.
   * @param camera Optional camera for the overlap check. Defaults to all cameras of the object.
   *
   * @return `true` if there is a precise overlap with any touch; `false` otherwise.
   */
  public static function overlapsComplex(?object:FlxObject, ?camera:FlxCamera):Bool
  {
    if (object == null || touch == null) return false;

    if (camera == null) camera = object.getDefaultCamera();
    if (camera != null && !camera.visible) return false;

    final point:FlxPoint = touch.getWorldPosition(camera, FlxPoint.get());
    final result:Bool = object.overlapsPoint(point, true, camera);
    point.put();
    return result;
  }

  /**
   * Checks if the specified object overlaps with a specific point using precise point checks.
   *
   * @param object The FlxObject to check for overlap.
   * @param point The FlxPoint to check against the object.
   * @param inScreenSpace Whether to take scroll factors into account when checking for overlap.
   * @param camera Optional camera for the overlap check. Defaults to all cameras of the object.
   *
   * @return `true` if there is a precise overlap with the specified point; `false` otherwise.
   */
  public static function overlapsComplexPoint(?object:FlxObject, point:FlxPoint, ?inScreenSpace:Bool = false, ?camera:FlxCamera):Bool
  {
    if (object == null || point == null) return false;

    if (camera == null) camera = object.getDefaultCamera();
    final result:Bool = object.overlapsPoint(point, inScreenSpace, camera);
    point.putWeak();
    return result;
  }

  /**
   * A helper function to check if the selection is pressed using touch.
   *
   * @param object The optional FlxBasic to check for overlap.
   * @param camera Optional camera for the overlap check. Defaults to all cameras of the object.
   * @param useOverlapsComplex If true and atleast the object is not null, the function will use complex overlaps method.
   * @return `true` if the selection was pressed.
   */
  public static function pressAction(?object:FlxBasic, ?camera:FlxCamera, useOverlapsComplex:Bool = true):Bool
  {
    final current = TouchUtil.touch;
    if (current == null || !justReleased || current.ticksDeltaSincePress > tapMaxTicks) return false;

    if (multiTouchSincePress() || movedSincePress(current)) return false;

    if (object == null) return camera == null || insideCamera(camera);

    final flxObject:Null<FlxObject> = useOverlapsComplex ? Std.downcast(object, FlxObject) : null;
    return flxObject != null ? overlapsComplex(flxObject, camera) : overlaps(object, camera);
  }

  public static function insideCamera(camera:FlxCamera):Bool
  {
    final current = touch;
    if (current == null || camera == null) return false;
    final point:FlxPoint = current.getViewPosition(camera, FlxPoint.get());
    final inside:Bool = point.x >= 0 && point.y >= 0 && point.x < camera.width && point.y < camera.height;
    point.put();
    return inside;
  }

  public static var touchCount(get, never):Int;

  public static var isMultiTouch(get, never):Bool;

  public static var frame(default, null):Int = 0;

  static var initialized:Bool = false;

  static var blockedTouches:Array<Int> = [];

  static var mouseBlocked:Bool = false;

  static var lastMultiTouchTicks:Float = -1;

  public static function init():Void
  {
    if (initialized) return;
    initialized = true;
    FlxG.signals.preStateSwitch.add(blockActiveTouches);
    FlxG.signals.preUpdate.add(onPreUpdate);
    FlxG.signals.postUpdate.add(onPostUpdate);
    FlxG.signals.gameResized.add((_, _) -> cachedSlop = -1);
    #if mobile
    FlxG.stage.addEventListener(openfl.events.TouchEvent.TOUCH_BEGIN, onTouchBegin, false, 1000);
    FlxG.stage.addEventListener(openfl.events.TouchEvent.TOUCH_END, onTouchEnd, false, 1000);
    #end
  }

  public static function blockActiveTouches():Void
  {
    trackedID = -1;
    trackPressed = false;
    gestureAxis = NONE;
    lastTapTicks = -1;
    owner = null;
    maxDistanceSq = 0;
    resetPinch();
    #if mobile
    for (current in FlxG.touches.list)
    {
      if (current == null || !current.pressed) continue;
      if (!blockedTouches.contains(current.touchPointID)) blockedTouches.push(current.touchPointID);
    }
    #else
    if (FlxG.mouse.pressed) mouseBlocked = true;
    #end
  }

  #if FLX_TOUCH
  public static function isBlocked(current:Null<FlxTouch>):Bool
  {
    return current != null && blockedTouches.contains(current.touchPointID);
  }
  #end

  static function onPreUpdate():Void
  {
    frame++;
    if (touchCount > 1) lastMultiTouchTicks = FlxG.game.ticks;
    #if mobile
    previousFrameStamp = frameStamp;
    frameStamp = funkin.input.PreciseInputManager.getCurrentTimestamp();
    #end
    track();
  }

  static function onPostUpdate():Void
  {
    #if mobile
    var i:Int = blockedTouches.length;
    while (i-- > 0)
    {
      final current:Null<FlxTouch> = FlxG.touches.getByID(blockedTouches[i]);
      if (current == null || !current.pressed) blockedTouches.splice(i, 1);
    }
    pruneStamps();
    #else
    if (mouseBlocked && !FlxG.mouse.pressed) mouseBlocked = false;
    #end
    if (owner != null && !pressed) owner = null;
  }

  public static function multiTouchSincePress():Bool
  {
    final current = touch;
    if (current == null) return false;
    #if mobile
    return lastMultiTouchTicks >= current.justPressedTimeInTicks;
    #else
    return false;
    #end
  }

  public static function isTap():Bool
  {
    return justTapped;
  }

  public static function pinchDistance():Float
  {
    #if mobile
    var first:Null<FlxTouch> = null;
    var second:Null<FlxTouch> = null;
    for (current in FlxG.touches.list)
    {
      if (current == null || !current.pressed || isBlocked(current)) continue;
      if (first == null) first = current;
      else
      {
        second = current;
        break;
      }
    }
    if (first == null || second == null) return -1;
    final dx:Float = first.viewX - second.viewX;
    final dy:Float = first.viewY - second.viewY;
    return Math.sqrt(dx * dx + dy * dy);
    #else
    return -1;
    #end
  }

  public static function dragDistance():Float
  {
    if (trackedID == -1) return 0;
    final dx:Float = trackX - startX;
    final dy:Float = trackY - startY;
    return Math.sqrt(dx * dx + dy * dy);
  }

  public static function isHorizontalGesture():Bool
  {
    #if mobile
    return trackedID != -1 && trackPressed && !isMultiTouch && gestureAxis == HORIZONTAL;
    #else
    return false;
    #end
  }

  public static function isVerticalGesture():Bool
  {
    #if mobile
    return trackedID != -1 && trackPressed && !isMultiTouch && gestureAxis == VERTICAL;
    #else
    return false;
    #end
  }

  public static var tapSlop(get, never):Float;

  public static var tapMaxTicks:Float = 400;

  public static var longPressTicks:Float = 500;

  public static var doubleTapTicks:Float = 300;

  public static var swipeMaxTicks:Float = 650;

  public static var flingVelocity:Float = 1300;

  public static var justTapped(default, null):Bool = false;

  public static var justDoubleTapped(default, null):Bool = false;

  public static var justLongPressed(default, null):Bool = false;

  public static var isLongPressing(get, never):Bool;

  public static var justSwiped(default, null):TouchSwipe = NONE;

  public static var justFlung(default, null):Bool = false;

  public static var gestureAxis(default, null):TouchAxis = NONE;

  public static var velocityX(default, null):Float = 0;

  public static var velocityY(default, null):Float = 0;

  public static var speed(get, never):Float;

  public static var pressDuration(get, never):Float;

  public static var dragX(get, never):Float;

  public static var dragY(get, never):Float;

  public static var pinching(default, null):Bool = false;

  public static var pinchScale(default, null):Float = 1;

  public static var pinchDelta(default, null):Float = 0;

  public static var pinchCenter(default, null):FlxPoint = FlxPoint.get();

  static var trackedID:Int = -1;

  static var trackPressed:Bool = false;

  static var startX:Float = 0;

  static var startY:Float = 0;

  static var trackX:Float = 0;

  static var trackY:Float = 0;

  static var startTicks:Float = 0;

  static var maxDistanceSq:Float = 0;

  static var hadMultiTouch:Bool = false;

  static var longPressFired:Bool = false;

  static var lastTapTicks:Float = -1;

  static var lastTapX:Float = 0;

  static var lastTapY:Float = 0;

  static var pinchStartDistance:Float = 0;

  static var pinchLastDistance:Float = 0;

  static var pinchFirstID:Int = -1;

  static var pinchSecondID:Int = -1;

  static var pinchLastAngle:Float = 0;

  public static var pinchAngle(default, null):Float = 0;

  public static var pinchRotation(default, null):Float = 0;

  public static var pinchTotalRotation(default, null):Float = 0;

  public static var startedOverUI(default, null):Bool = false;

  public static var owner(default, null):Null<String> = null;

  public static var startGameX(default, null):Float = 0;

  public static var startGameY(default, null):Float = 0;

  public static function claim(name:String):Bool
  {
    if (owner != null && owner != name) return false;
    if (!pressed) return false;
    owner = name;
    return true;
  }

  public static function ownedBy(name:String):Bool
  {
    return owner == name;
  }

  public static function freeFor(name:String):Bool
  {
    return owner == null || owner == name;
  }

  public static function release(name:String):Void
  {
    if (owner == name) owner = null;
  }

  public static function uiScaleX():Float
  {
    #if FEATURE_HAXEUI
    final scale:Float = haxe.ui.Toolkit.scaleX;
    return scale > 0 ? scale : 1;
    #else
    return 1;
    #end
  }

  public static function uiScaleY():Float
  {
    #if FEATURE_HAXEUI
    final scale:Float = haxe.ui.Toolkit.scaleY;
    return scale > 0 ? scale : 1;
    #else
    return 1;
    #end
  }

  public static inline function toUIX(gameX:Float):Float
  {
    return gameX / uiScaleX();
  }

  public static inline function toUIY(gameY:Float):Float
  {
    return gameY / uiScaleY();
  }

  public static function isOverUI(gameX:Float, gameY:Float):Bool
  {
    #if FEATURE_HAXEUI
    try
    {
      final screen = haxe.ui.core.Screen.instance;
      return screen != null && screen.hasSolidComponentUnderPoint(toUIX(gameX), toUIY(gameY));
    }
    catch (e:Dynamic)
    {
      return false;
    }
    #else
    return false;
    #end
  }

  public static var gameX(get, never):Float;

  public static var gameY(get, never):Float;

  static function get_gameX():Float
  {
    #if mobile
    final current:Null<FlxTouch> = touch;
    return current == null ? 0 : current.gameX;
    #else
    return FlxG.mouse.gameX;
    #end
  }

  static function get_gameY():Float
  {
    #if mobile
    final current:Null<FlxTouch> = touch;
    return current == null ? 0 : current.gameY;
    #else
    return FlxG.mouse.gameY;
    #end
  }

  static var cachedSlop:Float = -1;

  static final TAP_SLOP_DP:Float = 16;

  static final MIN_SLOP:Float = 14;

  static final MAX_SLOP:Float = 48;

  static final AXIS_BIAS:Float = 1.2;

  static final VELOCITY_SMOOTHING:Float = 18;

  static var pressStamps:Map<Int, Int64> = new Map();

  static var releaseStamps:Map<Int, Int64> = new Map();

  static var frameStamp:Int64 = 0;

  static var previousFrameStamp:Int64 = 0;

  public static function pressTimestamp(id:Int):Null<Int64>
  {
    return freshStamp(pressStamps, id);
  }

  public static function releaseTimestamp(id:Int):Null<Int64>
  {
    return freshStamp(releaseStamps, id);
  }

  static function freshStamp(map:Map<Int, Int64>, id:Int):Null<Int64>
  {
    if (id < 0 || !map.exists(id)) return null;
    final stamp:Int64 = map.get(id);
    return stamp > previousFrameStamp ? stamp : null;
  }

  public static function swipedTo(direction:TouchSwipe):Bool
  {
    return justSwiped == direction;
  }

  static function track():Void
  {
    justTapped = false;
    justDoubleTapped = false;
    justLongPressed = false;
    justSwiped = NONE;
    justFlung = false;

    #if mobile
    final current:Null<FlxTouch> = touch;
    final id:Int = current == null ? -1 : current.touchPointID;
    final isDown:Bool = current != null && current.pressed;
    final down:Bool = current != null && current.justPressed;
    final up:Bool = current != null && current.justReleased;
    final x:Float = current == null ? 0 : current.viewX;
    final y:Float = current == null ? 0 : current.viewY;
    #else
    final mouse:FlxMouse = FlxG.mouse;
    final id:Int = 0;
    final isDown:Bool = !mouseBlocked && mouse.pressed;
    final down:Bool = !mouseBlocked && mouse.justPressed;
    final up:Bool = !mouseBlocked && mouse.justReleased;
    final x:Float = mouse.viewX;
    final y:Float = mouse.viewY;
    #end

    if (down || (isDown && id != trackedID)) beginTrack(id, x, y, !down);

    if (trackedID != -1 && id == trackedID)
    {
      if (isDown) updateTrack(x, y);
      if (up) endTrack(x, y);
    }
    else if (trackedID != -1 && !isDown)
    {
      trackedID = -1;
      trackPressed = false;
      gestureAxis = NONE;
    }

    updatePinch();
  }

  static function beginTrack(id:Int, x:Float, y:Float, handoff:Bool = false):Void
  {
    trackedID = id;
    trackPressed = true;
    startX = trackX = x;
    startY = trackY = y;
    startTicks = FlxG.game.ticks;
    maxDistanceSq = 0;
    velocityX = velocityY = 0;
    gestureAxis = NONE;
    hadMultiTouch = handoff || touchCount > 1;
    longPressFired = handoff;
    if (touchCount <= 1)
    {
      startGameX = gameX;
      startGameY = gameY;
      startedOverUI = isOverUI(startGameX, startGameY);
    }
  }

  static function updateTrack(x:Float, y:Float):Void
  {
    final elapsed:Float = FlxG.elapsed;
    if (elapsed > 0)
    {
      final blend:Float = 1 - Math.exp(-elapsed * VELOCITY_SMOOTHING);
      velocityX += ((x - trackX) / elapsed - velocityX) * blend;
      velocityY += ((y - trackY) / elapsed - velocityY) * blend;
    }

    trackX = x;
    trackY = y;
    if (touchCount > 1) hadMultiTouch = true;

    final dx:Float = x - startX;
    final dy:Float = y - startY;
    final distanceSq:Float = dx * dx + dy * dy;
    if (distanceSq > maxDistanceSq) maxDistanceSq = distanceSq;

    final slop:Float = tapSlop;
    if (gestureAxis == NONE && distanceSq > slop * slop)
    {
      final ax:Float = Math.abs(dx);
      final ay:Float = Math.abs(dy);
      if (ax > ay * AXIS_BIAS) gestureAxis = HORIZONTAL;
      else if (ay > ax * AXIS_BIAS) gestureAxis = VERTICAL;
    }

    if (!longPressFired && !hadMultiTouch && maxDistanceSq <= slop * slop && FlxG.game.ticks - startTicks >= longPressTicks)
    {
      longPressFired = true;
      justLongPressed = true;
    }
  }

  static function endTrack(x:Float, y:Float):Void
  {
    trackX = x;
    trackY = y;
    trackPressed = false;

    final now:Float = FlxG.game.ticks;
    final duration:Float = now - startTicks;
    final slop:Float = tapSlop;
    final moved:Bool = maxDistanceSq > slop * slop;

    if (!moved && !hadMultiTouch && !longPressFired && duration <= tapMaxTicks)
    {
      justTapped = true;
      final tdx:Float = x - lastTapX;
      final tdy:Float = y - lastTapY;
      final near:Bool = tdx * tdx + tdy * tdy <= slop * slop * 4;
      if (lastTapTicks >= 0 && now - lastTapTicks <= doubleTapTicks && near)
      {
        justDoubleTapped = true;
        lastTapTicks = -1;
      }
      else
      {
        lastTapTicks = now;
        lastTapX = x;
        lastTapY = y;
      }
    }
    else
    {
      lastTapTicks = -1;
    }

    if (moved && !hadMultiTouch)
    {
      final dx:Float = x - startX;
      final dy:Float = y - startY;
      final distance:Float = Math.sqrt(dx * dx + dy * dy);
      final flung:Bool = speed >= flingVelocity;
      if (flung || (distance >= Math.max(slop * 4, 90) && duration <= swipeMaxTicks))
      {
        justFlung = flung;
        final useVelocity:Bool = flung && gestureAxis == NONE;
        final sx:Float = useVelocity ? velocityX : dx;
        final sy:Float = useVelocity ? velocityY : dy;
        final horizontal:Bool = gestureAxis == HORIZONTAL || (gestureAxis == NONE && Math.abs(sx) >= Math.abs(sy));
        justSwiped = horizontal ? (sx < 0 ? LEFT : RIGHT) : (sy < 0 ? UP : DOWN);
      }
    }

    trackedID = -1;
  }

  static function pinchTouch(id:Int):Null<FlxTouch>
  {
    #if mobile
    if (id < 0) return null;
    final current:Null<FlxTouch> = FlxG.touches.getByID(id);
    return current != null && current.pressed && !isBlocked(current) ? current : null;
    #else
    return null;
    #end
  }

  static function updatePinch():Void
  {
    #if mobile
    var first:Null<FlxTouch> = pinchTouch(pinchFirstID);
    var second:Null<FlxTouch> = pinchTouch(pinchSecondID);
    if (first == null || second == null)
    {
      final active:Array<FlxTouch> = [
        for (current in FlxG.touches.list)
          if (current != null && current.pressed && !isBlocked(current)) current
      ];
      active.sort((a, b) -> a.touchPointID - b.touchPointID);
      first = active.length > 0 ? active[0] : null;
      second = active.length > 1 ? active[1] : null;
      if (first != null && second != null && (first.touchPointID != pinchFirstID || second.touchPointID != pinchSecondID)) pinching = false;
    }

    if (first == null || second == null)
    {
      resetPinch();
      return;
    }

    final dx:Float = first.viewX - second.viewX;
    final dy:Float = first.viewY - second.viewY;
    final distance:Float = Math.max(Math.sqrt(dx * dx + dy * dy), 1);
    final angle:Float = Math.atan2(second.viewY - first.viewY, second.viewX - first.viewX) * 180 / Math.PI;
    pinchCenter.set((first.viewX + second.viewX) * 0.5, (first.viewY + second.viewY) * 0.5);

    if (!pinching)
    {
      pinching = true;
      pinchFirstID = first.touchPointID;
      pinchSecondID = second.touchPointID;
      pinchStartDistance = pinchLastDistance = distance;
      pinchLastAngle = angle;
      pinchTotalRotation = 0;
    }

    pinchDelta = distance - pinchLastDistance;
    pinchLastDistance = distance;
    pinchScale = distance / pinchStartDistance;
    var turn:Float = angle - pinchLastAngle;
    if (turn > 180) turn -= 360;
    if (turn < -180) turn += 360;
    pinchRotation = turn;
    pinchTotalRotation += turn;
    pinchLastAngle = angle;
    pinchAngle = angle;
    #end
  }

  static function resetPinch():Void
  {
    pinching = false;
    pinchScale = 1;
    pinchDelta = 0;
    pinchRotation = 0;
    pinchFirstID = pinchSecondID = -1;
  }

  #if mobile
  static function pruneStamps():Void
  {
    for (id in [for (key in pressStamps.keys()) key])
    {
      final current:Null<FlxTouch> = FlxG.touches.getByID(id);
      if (current != null && (current.pressed || current.justReleased)) continue;
      final released:Null<Int64> = releaseStamps.get(id);
      if (released != null && released > frameStamp) continue;
      pressStamps.remove(id);
      releaseStamps.remove(id);
    }
  }

  static function onTouchBegin(event:openfl.events.TouchEvent):Void
  {
    final stamp:Int64 = funkin.input.PreciseInputManager.getCurrentTimestamp();
    pressStamps.set(event.touchPointID, stamp);
    releaseStamps.remove(event.touchPointID);
  }

  static function onTouchEnd(event:openfl.events.TouchEvent):Void
  {
    releaseStamps.set(event.touchPointID, funkin.input.PreciseInputManager.getCurrentTimestamp());
  }
  #end

  static function computeSlop():Float
  {
    #if mobile
    final window = FlxG.stage.window;
    var dpi:Float = 160;
    if (window != null && window.display != null && window.display.dpi > 0) dpi = window.display.dpi;
    final screenWidth:Float = Math.max(FlxG.stage.stageWidth, 1);
    final slop:Float = TAP_SLOP_DP * (dpi / 160) * (FlxG.width / screenWidth);
    return Math.min(Math.max(slop, MIN_SLOP), MAX_SLOP);
    #else
    return TAP_SLOP;
    #end
  }

  static final TAP_SLOP:Float = 32;

  #if mobile
  static function movedSincePress(touch:FlxTouch):Bool
  {
    final slop:Float = tapSlop;
    if (touch.touchPointID == trackedID || (touch.justReleased && maxDistanceSq > 0)) return maxDistanceSq > slop * slop;
    final distanceX:Float = touch.viewX - touch.justPressedPosition.x;
    final distanceY:Float = touch.viewY - touch.justPressedPosition.y;
    return distanceX * distanceX + distanceY * distanceY > slop * slop;
  }
  #else
  static function movedSincePress(mouse:FlxMouse):Bool
  {
    final slop:Float = tapSlop;
    return maxDistanceSq > slop * slop;
  }
  #end

  @:noCompletion
  static function get_tapSlop():Float
  {
    if (cachedSlop < 0) cachedSlop = computeSlop();
    return cachedSlop;
  }

  @:noCompletion
  static function get_isLongPressing():Bool
  {
    return trackPressed && longPressFired;
  }

  @:noCompletion
  static function get_speed():Float
  {
    return Math.sqrt(velocityX * velocityX + velocityY * velocityY);
  }

  @:noCompletion
  static function get_pressDuration():Float
  {
    return trackPressed ? (FlxG.game.ticks - startTicks) / 1000 : 0;
  }

  @:noCompletion
  static function get_dragX():Float
  {
    if (!trackPressed) return 0;
    final dx:Float = trackX - startX;
    final slop:Float = tapSlop;
    return dx > slop ? dx - slop : (dx < -slop ? dx + slop : 0);
  }

  @:noCompletion
  static function get_dragY():Float
  {
    if (!trackPressed) return 0;
    final dy:Float = trackY - startY;
    final slop:Float = tapSlop;
    return dy > slop ? dy - slop : (dy < -slop ? dy + slop : 0);
  }

  // weird mix between "looks weird" and "looks neat" but i'll keep it for now -Zack

  @:noCompletion
  static function get_justMoved():Bool
  {
    final current = touch;
    return current != null && !mouseBlocked && current.justMoved;
  }

  @:noCompletion
  static function get_pressed():Bool
  {
    final current = touch;
    return current != null && !mouseBlocked && current.pressed;
  }

  @:noCompletion
  static function get_justPressed():Bool
  {
    final current = touch;
    return current != null && !mouseBlocked && current.justPressed;
  }

  @:noCompletion
  static function get_justReleased():Bool
  {
    final current = touch;
    return current != null && !mouseBlocked && current.justReleased;
  }

  @:noCompletion
  static function get_released():Bool
  {
    final current = touch;
    return current != null && current.released;
  }

  @:noCompletion
  static function get_touchCount():Int
  {
    #if mobile
    var count:Int = 0;
    for (current in FlxG.touches.list)
    {
      if (current != null && current.pressed && !isBlocked(current)) count++;
    }
    return count;
    #else
    return (FlxG.mouse.pressed && !mouseBlocked) ? 1 : 0;
    #end
  }

  @:noCompletion
  static function get_isMultiTouch():Bool
  {
    return touchCount > 1;
  }

  #if mobile
  @:noCompletion
  static function get_touch():FlxTouch
  {
    var latest:Null<FlxTouch> = null;
    for (current in FlxG.touches.list)
    {
      if (current == null || isBlocked(current)) continue;
      if (current.justPressed || current.justReleased) return current;
      if (latest == null || current.justPressedTimeInTicks > latest.justPressedTimeInTicks) latest = current;
    }

    return latest;
  }
  #else
  @:noCompletion
  static function get_touch():FlxMouse
  {
    return FlxG.mouse;
  }
  #end
}

enum abstract TouchSwipe(Int)
{
  var NONE = 0;
  var LEFT = 1;
  var RIGHT = 2;
  var UP = 3;
  var DOWN = 4;
}

enum abstract TouchAxis(Int)
{
  var NONE = 0;
  var HORIZONTAL = 1;
  var VERTICAL = 2;
}
