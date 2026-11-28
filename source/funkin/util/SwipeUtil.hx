package funkin.util;

import flixel.FlxG;
#if FLX_POINTER_INPUT
import flixel.input.FlxSwipe;
#end
import flixel.util.FlxAxes;

/**
 * Utility class for handling swipe gestures in HaxeFlixel and dispatching signals for different swipe directions.
 *
 * Example usage:
 *
 * ```haxe
 * if (SwipeUtil.justSwipedLeft) trace("Swiped left!");
 *
 * if (SwipeUtil.swipeRight) trace("User is swiping/dragging right!");
 *
 * if (SwipeUtil.justFlickedUp) trace("Flicked up!");
 *
 * if (SwipeUtil.flickUp) trace("User has flicked up!");
 *
 * if (SwipeUtil.justSwipedAny) trace("Swiped in any direction!");
 * ```
 */
class SwipeUtil
{
  /**
   * Tracks if an upward swipe has been detected.
   */
  public static var swipeUp(get, never):Bool;

  /**
   * Tracks if a rightward swipe has been detected.
   */
  public static var swipeRight(get, never):Bool;

  /**
   * Tracks if a leftward swipe has been detected.
   */
  public static var swipeLeft(get, never):Bool;

  /**
   * Tracks if a downward swipe has been detected.
   */
  public static var swipeDown(get, never):Bool;

  /**
   * Tracks if any swipe direction is detected (down, left, up, or right).
   */
  public static var swipeAny(get, never):Bool;

  /**
   * Indicates if there is an up swipe gesture detected.
   */
  public static var justSwipedUp(get, never):Bool;

  /**
   * Indicates if there is a right swipe gesture detected.
   */
  public static var justSwipedRight(get, never):Bool;

  /**
   * Indicates if there is a left swipe gesture detected.
   */
  public static var justSwipedLeft(get, never):Bool;

  /**
   * Indicates if there is a down swipe gesture detected.
   */
  public static var justSwipedDown(get, never):Bool;

  /**
   * Indicates if there is any swipe gesture detected.
   */
  public static var justSwipedAny(get, never):Bool;

  /**
   * Checks if an upward flick direction is detected.
   */
  public static var flickUp(get, never):Bool;

  /**
   * Checks if a rightward flick direction is detected.
   */
  public static var flickRight(get, never):Bool;

  /**
   * Checks if a leftward flick direction is detected.
   */
  public static var flickLeft(get, never):Bool;

  /**
   * Checks if a downward flick direction is detected.
   */
  public static var flickDown(get, never):Bool;

  /**
   *  Boolean variable that returns true if any flick direction is detected (down, left, up, or right).
   */
  public static var flickAny(get, never):Bool;

  static final DEFAULT_SWIPE_THRESHOLD:Float = 100;
  static final MIN_SWIPE_DISTANCE:Float = 40;

  static final MAX_SWIPE_DURATION:Float = 1.0;

  static final AXIS_DOMINANCE:Float = 1.25;

  static var swipeFrame:Int = -1;

  static var trackedID:Int = -1;

  static var anchorX:Float = 0;

  static var anchorY:Float = 0;

  static var movedUp:Bool = false;

  static var movedDown:Bool = false;

  static var movedLeft:Bool = false;

  static var movedRight:Bool = false;

  static function refreshSwipes():Void
  {
    if (swipeFrame == TouchUtil.frame) return;
    swipeFrame = TouchUtil.frame;
    movedUp = movedDown = movedLeft = movedRight = false;

    #if FEATURE_TOUCH_CONTROLS
    if (!TouchUtil.pressed || TouchUtil.isMultiTouch)
    {
      trackedID = -1;
      return;
    }

    final current = TouchUtil.touch;
    if (current == null)
    {
      trackedID = -1;
      return;
    }

    #if mobile
    final id:Int = current.touchPointID;
    #else
    final id:Int = 0;
    #end

    if (id != trackedID || current.justPressed)
    {
      trackedID = id;
      anchorX = current.viewX;
      anchorY = current.viewY;
      return;
    }

    final deltaX:Float = current.viewX - anchorX;
    final deltaY:Float = current.viewY - anchorY;
    final absX:Float = Math.abs(deltaX);
    final absY:Float = Math.abs(deltaY);
    #if FLX_TOUCH
    final thresholdX:Float = Math.max(FlxG.touches.swipeThreshold.x, MIN_SWIPE_DISTANCE);
    final thresholdY:Float = Math.max(FlxG.touches.swipeThreshold.y, MIN_SWIPE_DISTANCE);
    #else
    final thresholdX:Float = DEFAULT_SWIPE_THRESHOLD;
    final thresholdY:Float = DEFAULT_SWIPE_THRESHOLD;
    #end

    if (absY > thresholdY && absY > absX * AXIS_DOMINANCE)
    {
      if (deltaY > 0) movedUp = true;
      else
        movedDown = true;
      anchorX = current.viewX;
      anchorY = current.viewY;
    }
    else if (absX > thresholdX && absX > absY * AXIS_DOMINANCE)
    {
      if (deltaX > 0) movedLeft = true;
      else
        movedRight = true;
      anchorX = current.viewX;
      anchorY = current.viewY;
    }
    #end
  }

  /**
   * Updates the swipe threshold based on the provided group.
   *
   * @param items The array whose items' positions are used to calculate the swipe threshold.
   * @param axes The axis to calculate the swipe threshold for.
   * @param multiplier Optional value that multiplies the final swipe threshold with it.
   */
  public static function calculateSwipeThreshold(items:Array<Dynamic>, axes:FlxAxes, ?multiplier:Float = 1):Void
  {
    #if FEATURE_TOUCH_CONTROLS
    var itemCount:Int = items.length - 1;

    if (itemCount <= 0)
    {
      FlxG.touches.swipeThreshold.set(DEFAULT_SWIPE_THRESHOLD, DEFAULT_SWIPE_THRESHOLD);
      return;
    }

    var totalDistanceX:Float = 0;
    var totalDistanceY:Float = 0;

    for (i in 0...itemCount)
    {
      if (axes.x) totalDistanceX += Math.abs(items[i + 1].x - items[i].x);
      if (axes.y) totalDistanceY += Math.abs(items[i + 1].y - items[i].y);
    }

    totalDistanceX = Math.abs((totalDistanceX / itemCount) * 0.9);
    totalDistanceY = Math.abs((totalDistanceY / itemCount) * 0.9);

    FlxG.touches.swipeThreshold.x = (axes.x) ? totalDistanceX * multiplier : DEFAULT_SWIPE_THRESHOLD;
    FlxG.touches.swipeThreshold.y = (axes.y) ? totalDistanceY * multiplier : DEFAULT_SWIPE_THRESHOLD;
    #end
    return;
  }

  @:noCompletion
  static function get_swipeUp():Bool
  {
    refreshSwipes();
    return movedUp;
  }

  @:noCompletion
  static function get_swipeRight():Bool
  {
    refreshSwipes();
    return movedRight;
  }

  @:noCompletion
  static function get_swipeLeft():Bool
  {
    refreshSwipes();
    return movedLeft;
  }

  @:noCompletion
  static function get_swipeDown():Bool
  {
    refreshSwipes();
    return movedDown;
  }

  @:noCompletion
  static inline function get_swipeAny():Bool return swipeDown || swipeLeft || swipeRight || swipeUp;

  @:noCompletion
  static inline function get_justSwipedUp():Bool
  {
    #if FEATURE_TOUCH_CONTROLS
    final swipe:FlxSwipe = latestSwipe();
    return (swipe?.degrees > 45 && swipe?.degrees < 135 && swipe?.distance > MIN_SWIPE_DISTANCE);
    #else
    return false;
    #end
  }

  @:noCompletion
  static inline function get_justSwipedRight():Bool
  {
    #if FEATURE_TOUCH_CONTROLS
    final swipe:FlxSwipe = latestSwipe();
    return (swipe?.degrees > -45 && swipe?.degrees < 45 && swipe?.distance > MIN_SWIPE_DISTANCE);
    #else
    return false;
    #end
  }

  @:noCompletion
  static inline function get_justSwipedLeft():Bool
  {
    #if FEATURE_TOUCH_CONTROLS
    final swipe:FlxSwipe = latestSwipe();
    return ((swipe?.degrees > 135 || swipe?.degrees < -135) && swipe?.distance > MIN_SWIPE_DISTANCE);
    #else
    return false;
    #end
  }

  @:noCompletion
  static inline function get_justSwipedDown():Bool
  {
    #if FEATURE_TOUCH_CONTROLS
    final swipe:FlxSwipe = latestSwipe();
    return (swipe?.degrees > -135 && swipe?.degrees < -45 && swipe?.distance > MIN_SWIPE_DISTANCE);
    #else
    return false;
    #end
  }

  @:noCompletion
  static inline function get_justSwipedAny():Bool
  {
    return justSwipedDown || justSwipedLeft || justSwipedRight || justSwipedUp;
  }

  @:noCompletion
  static inline function get_flickUp():Bool
  {
    #if FEATURE_TOUCH_CONTROLS
    #if mobile
    return FlxG.touches.flickManager.flickUp;
    #else
    return FlxG.mouse.flickManager.flickUp;
    #end
    #else
    return false;
    #end
  }

  @:noCompletion
  static inline function get_flickRight():Bool
  {
    #if FEATURE_TOUCH_CONTROLS
    #if mobile
    return FlxG.touches.flickManager.flickRight;
    #else
    return FlxG.mouse.flickManager.flickRight;
    #end
    #else
    return false;
    #end
  }

  @:noCompletion
  static inline function get_flickLeft():Bool
  {
    #if FEATURE_TOUCH_CONTROLS
    #if mobile
    return FlxG.touches.flickManager.flickLeft;
    #else
    return FlxG.mouse.flickManager.flickLeft;
    #end
    #else
    return false;
    #end
  }

  @:noCompletion
  static inline function get_flickDown():Bool
  {
    #if FEATURE_TOUCH_CONTROLS
    #if mobile
    return FlxG.touches.flickManager.flickDown;
    #else
    return FlxG.mouse.flickManager.flickDown;
    #end
    #else
    return false;
    #end
  }

  @:noCompletion
  static inline function get_flickAny():Bool
  {
    return flickUp || flickRight || flickLeft || flickDown;
  }

  #if FEATURE_TOUCH_CONTROLS
  static function latestSwipe():Null<FlxSwipe>
  {
    var i:Int = FlxG.swipes.length;
    while (i-- > 0)
    {
      final swipe:FlxSwipe = FlxG.swipes[i];
      if (swipe == null || swipe.duration > MAX_SWIPE_DURATION) continue;
      if (TouchUtil.multiTouchSincePress()) return null;
      #if mobile
      final owner = FlxG.touches.getByID(swipe.ID);
      if (owner != null && TouchUtil.isBlocked(owner)) continue;
      #end
      return swipe;
    }
    return null;
  }
  #end

  /**
   * Calls the destroy function from both the global mouse and the touch manager.
   */
  public static inline function resetSwipeVelocity():Void
  {
    FlxG.mouse.flickManager.destroy();
    FlxG.touches.flickManager.destroy();
  }
}
