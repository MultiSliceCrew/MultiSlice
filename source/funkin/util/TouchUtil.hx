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

    return touch.overlaps(object, camera ?? object.camera);

    return false;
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

    if (camera == null) camera = object.cameras[0];

    @:privateAccess
    return object.overlapsPoint(touch.getWorldPosition(camera, object._point), true, camera);

    return false;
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

    if (camera == null) camera = object.cameras[0];
    @:privateAccess
    if (object.overlapsPoint(point, inScreenSpace, camera))
    {
      point.putWeak();
      return true;
    }

    point.putWeak();

    return false;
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
    if (TouchUtil.touch == null || TouchUtil.touch.ticksDeltaSincePress > TAP_MAX_TICKS) return false;

    if (multiTouchSincePress()) return false;

    #if mobile
    if (movedSincePress(TouchUtil.touch)) return false;
    #end

    if (object == null && camera == null)
    {
      return justReleased;
    }
    else if (object != null)
    {
      final overlapsObject:Bool = useOverlapsComplex ? overlapsComplex(cast(object, FlxObject), camera) : overlaps(object, camera);
      return justReleased && overlapsObject;
    }

    return false;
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
  }

  public static function blockActiveTouches():Void
  {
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

  #if mobile
  public static function isBlocked(current:Null<FlxTouch>):Bool
  {
    return current != null && blockedTouches.contains(current.touchPointID);
  }
  #end

  static function onPreUpdate():Void
  {
    frame++;
    if (touchCount > 1) lastMultiTouchTicks = FlxG.game.ticks;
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
    #else
    if (mouseBlocked && !FlxG.mouse.pressed) mouseBlocked = false;
    #end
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
    final current = touch;
    if (current == null || !current.justReleased) return false;
    if (current.ticksDeltaSincePress > TAP_MAX_TICKS) return false;
    if (multiTouchSincePress()) return false;
    #if mobile
    if (movedSincePress(current)) return false;
    #end
    return true;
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
    #if mobile
    final current:Null<FlxTouch> = touch;
    if (current == null) return 0;
    final dx:Float = current.viewX - current.justPressedPosition.x;
    final dy:Float = current.viewY - current.justPressedPosition.y;
    return Math.sqrt(dx * dx + dy * dy);
    #else
    return 0;
    #end
  }

  public static function isHorizontalGesture():Bool
  {
    #if mobile
    final current:Null<FlxTouch> = touch;
    if (current == null || !current.pressed || isMultiTouch) return false;
    final distanceX:Float = Math.abs(current.viewX - current.justPressedPosition.x);
    final distanceY:Float = Math.abs(current.viewY - current.justPressedPosition.y);
    return distanceX > TAP_SLOP && distanceX > distanceY * 1.5;
    #else
    return false;
    #end
  }

  public static function isVerticalGesture():Bool
  {
    #if mobile
    final current:Null<FlxTouch> = touch;
    if (current == null || !current.pressed || isMultiTouch) return false;
    final distanceX:Float = Math.abs(current.viewX - current.justPressedPosition.x);
    final distanceY:Float = Math.abs(current.viewY - current.justPressedPosition.y);
    return distanceY > TAP_SLOP && distanceY > distanceX * 1.5;
    #else
    return false;
    #end
  }

  static final TAP_MAX_TICKS:Float = 400;

  static final TAP_SLOP:Float = 32;

  #if mobile
  static function movedSincePress(touch:FlxTouch):Bool
  {
    final distanceX:Float = touch.viewX - touch.justPressedPosition.x;
    final distanceY:Float = touch.viewY - touch.justPressedPosition.y;
    return distanceX * distanceX + distanceY * distanceY > TAP_SLOP * TAP_SLOP;
  }
  #end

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
    FlxG.mouse.visible = true;
    return FlxG.mouse;
  }
  #end
}
