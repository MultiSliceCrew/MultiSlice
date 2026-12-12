package funkin.touch.ui;

import flixel.FlxCamera;
import flixel.FlxG;
import flixel.util.FlxColor;
import funkin.graphics.FunkinSprite;
import flixel.input.FlxInput;
import flixel.input.IFlxInput;
import flixel.input.touch.FlxTouch;
import flixel.math.FlxPoint;
import flixel.util.FlxDestroyUtil;
import flixel.util.FlxSignal;
import openfl.display.Graphics;
import haxe.ds.Map;

/**
 * Enum representing the status of the button.
 */
enum abstract FunkinButtonStatus(Int) from Int to Int
{
  public var NORMAL = 0;
  public var PRESSED = 1;
}

/**
 * A simple button class that calls a function when touched.
 */
#if !display
@:generic
#end
@:allow(funkin.touch.ui.FunkinHitbox)
@:allow(funkin.touch.ui.FunkinButton)
class FunkinButton extends FunkinSprite implements IFlxInput
{
  /**
   * A map that's storing every active touch's ID that's pressing a button.
   */
  public static var buttonsTouchID:Map<Int, FunkinButton> = new Map();

  /**
   * The current state of the button, either `FunkinButtonStatus.NORMAL` or `FunkinButtonStatus.PRESSED`.
   */
  public var status:FunkinButtonStatus;

  /**
   * The callback function to call when the button is released.
   */
  public var onUp(default, null):FlxSignal = new FlxSignal();

  /**
   * The callback function to call when the button is pressed down.
   */
  public var onDown(default, null):FlxSignal = new FlxSignal();

  /**
   * The callback function to call when the button is no longer hovered over.
   */
  public var onOut(default, null):FlxSignal = new FlxSignal();

  /**
   * Whether the button was just released.
   */
  public var justReleased(get, never):Bool;

  /**
   * Whether the button is currently released.
   */
  public var released(get, never):Bool;

  /**
   * Whether the button is currently pressed.
   */
  public var pressed(get, never):Bool;

  /**
   * Whether the button was just pressed.
   */
  public var justPressed(get, never):Bool;

  /**
   * The touch instance that pressed this button.
   */
  public var currentTouch(get, never):Null<FlxTouch>;

  /**
   * An array of objects that blocks your input.
   */
  public var deadZones:Array<FunkinSprite> = [];

  /**
   * Whether the button should be released if you swiped over somewhere else.
   */
  public var limitToBounds:Bool = true;

  /**
   * A radius for circular buttons.
   * If this radius is larger than 0 then the overlap check will look if the touch point is inside this radius.
   */
  public var radius:Float = 0;

  /**
   * The vertices of the polygon defining the button's hitbox.
   * The array should contain points in the format: [x1, y1, x2, y2, ...].
   * If the array is empty, the polygon is ignored, and the default hitbox is used.
   */
  public var polygon:Null<Array<Float>> = null;

  /**
   * The input associated with the button, using `Int` as the type.
   */
  var input:FlxInput<Int>;

  /**
   * The input currently pressing this button, if none, it's `null`.
   * Needed to check for its release.
   */
  var currentInput:IFlxInput;

  /**
   * The ID of the touch object that pressed this button.
   */
  var touchID:Int = -1;

  public var lastTouchID(default, null):Int = -1;

  /**
   * Whether the button should skip calling onDownHandler() on touch.pressed.
   */
  public var ignoreDownHandler:Bool = false;

  /**
   * Hide this button and ignore touches while a controller is connected.
   */
  public var hideWithController:Bool = true;

  public var hiddenByController(get, never):Bool;

  /**
   * When true, touches come from `externalPress` and `externalRelease` instead of being polled every frame.
   */
  public var externalInput:Bool = false;

  /**
   * How many fingers hold this button through `externalPress`.
   */
  public var externalTouchCount(get, never):Int;

  var externalTouches:Array<Int> = [];

  var pendingExternalRelease:Bool = false;

  function get_externalTouchCount():Int
  {
    return externalTouches.length;
  }

  /**
   * Presses the button for a finger. Returns true when it went down, false when another finger already held it.
   */
  public function externalPress(id:Int):Bool
  {
    if (!externalTouches.contains(id)) externalTouches.push(id);
    lastTouchID = id;
    pendingExternalRelease = false;
    if (status == FunkinButtonStatus.NORMAL)
    {
      onDownHandler();
      return true;
    }
    onDown.dispatch();
    return false;
  }

  /**
   * Lifts a finger. Returns true when it was the last one. A press and a release in the same frame still show as a press for one frame.
   */
  public function externalRelease(id:Int):Bool
  {
    if (!externalTouches.remove(id)) return false;
    lastTouchID = id;
    if (externalTouches.length > 0 || status == FunkinButtonStatus.NORMAL) return externalTouches.length == 0;
    if (input.justPressed) pendingExternalRelease = true;
    else
      onUpHandler();
    return true;
  }

  public function clearExternalTouches():Void
  {
    externalTouches = [];
    pendingExternalRelease = false;
    if (status != FunkinButtonStatus.NORMAL) onOutHandler();
  }

  function get_hiddenByController():Bool
  {
    #if FEATURE_TOUCH_CONTROLS
    return hideWithController && funkin.touch.input.ControlsHandler.touchControlsHidden;
    #else
    return false;
    #end
  }

  override public function draw():Void
  {
    if (hiddenByController) return;
    super.draw();
  }

  /**
   * Creates a new `FunkinButton` object.
   *
   * @param x The x position of the button.
   * @param y The y position of the button.
   */
  public function new(x:Float = 0, y:Float = 0):Void
  {
    super(x, y);

    status = FunkinButtonStatus.NORMAL;
    solid = false;
    immovable = true;
    #if FLX_DEBUG
    ignoreDrawDebug = true;
    #end
    scrollFactor.set();
    input = new FlxInput(0);
  }

  /**
   * Called by the game state when the state is changed (if this object belongs to the state).
   */
  override public function destroy():Void
  {
    deadZones = [];
    currentInput = null;
    input = null;

    buttonsTouchID.remove(touchID);

    touchID = -1;

    super.destroy();
  }

  /**
   * Called by the game loop automatically, handles touch over and click detection.
   */
  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    #if FEATURE_TOUCH_CONTROLS
    if (externalInput)
    {
      if (hiddenByController && status != FunkinButtonStatus.NORMAL) clearExternalTouches();
      input.update();
      if (pendingExternalRelease)
      {
        pendingExternalRelease = false;
        if (externalTouches.length == 0 && status != FunkinButtonStatus.NORMAL) onUpHandler();
      }
      return;
    }
    if (hiddenByController && status != FunkinButtonStatus.NORMAL) onOutHandler();
    // Update the button, but only if touches are enabled
    if (visible && !hiddenByController)
    {
      if (limitToBounds && status != FunkinButtonStatus.NORMAL && currentInput != null && currentInput.justReleased)
      {
        final other:Null<FlxTouch> = findHoldingTouch(currentInput);
        if (other != null)
        {
          buttonsTouchID.remove(touchID);
          currentInput = other;
          touchID = other.touchPointID;
          lastTouchID = touchID;
          buttonsTouchID.set(touchID, this);
        }
      }

      final overlapFound:Bool = checkTouchOverlap();
      final touchReleased:Bool = (currentTouch != null && currentTouch.justReleased);

      if ((currentInput != null && currentInput.justReleased || (!limitToBounds && touchReleased)) && overlapFound)
      {
        onUpHandler();
      }

      if (status != FunkinButtonStatus.NORMAL && (!overlapFound || (currentInput != null && currentInput.justReleased)))
      {
        if (limitToBounds || (!limitToBounds && touchReleased)) onOutHandler();
      }
    }
    #end

    input.update();
  }

  function touchOverlaps(touch:FlxTouch, camera:FlxCamera):Bool
  {
    return containsWorldPoint(touch.getWorldPosition(camera, _point), camera);
  }

  /**
   * Whether a point in world space hits this button on `camera`, minus its dead zones.
   */
  public function containsWorldPoint(worldPos:FlxPoint, camera:FlxCamera):Bool
  {
    for (zone in deadZones)
    {
      if (zone != null && zone.overlapsPoint(worldPos, true, camera)) return false;
    }
    if (polygon != null && polygon.length >= 6 && polygon.length % 2 == 0) return polygonOverlapsPoint(worldPos, false, camera);
    if (radius > 0) return circleOverlapsPoint(worldPos, camera);
    return overlapsPoint(worldPos, true, camera);
  }

  function findHoldingTouch(exclude:Null<IFlxInput>):Null<FlxTouch>
  {
    for (touch in FlxG.touches.list)
    {
      if (touch == exclude || !touch.pressed || touch.justReleased) continue;
      #if mobile
      if (funkin.util.TouchUtil.isBlocked(touch)) continue;
      #end
      final owner:Null<FunkinButton> = buttonsTouchID.get(touch.touchPointID);
      if (owner != null && owner != this && owner.status != FunkinButtonStatus.NORMAL) continue;
      for (camera in cameras)
      {
        if (touchOverlaps(touch, camera)) return touch;
      }
    }
    return null;
  }

  function checkTouchOverlap(?touch:FlxTouch):Bool
  {
    final touches:Array<FlxTouch> = touch == null ? FlxG.touches.list : [touch];

    for (camera in cameras)
    {
      for (touch in touches)
      {
        #if mobile
        if (funkin.util.TouchUtil.isBlocked(touch)) continue;
        #end
        if (touch.justReleased && currentInput != null && currentInput != touch && status != FunkinButtonStatus.NORMAL) continue;
        final worldPos:FlxPoint = touch.getWorldPosition(camera, _point);

        for (zone in deadZones)
        {
          if (zone != null && zone.overlapsPoint(worldPos, true, camera)) return false;
        }

        function updateTouchID():Void
        {
          touchID = touch.touchPointID;
          lastTouchID = touchID;
          if (buttonsTouchID.exists(touchID) && buttonsTouchID.get(touchID) != this)
          {
            final prevButton:Null<FunkinButton> = buttonsTouchID.get(touchID);

            if (input != null && prevButton != null && prevButton.input != null && !prevButton.limitToBounds) prevButton.onOutHandler();
          }
          buttonsTouchID.set(touchID, this);

          updateStatus(touch);
        }

        if (polygon != null && polygon.length >= 6 && polygon.length % 2 == 0)
        {
          if (polygonOverlapsPoint(worldPos, false, camera))
          {
            updateTouchID();
            return true;
          }
        }
        else if (radius > 0)
        {
          if (circleOverlapsPoint(worldPos, camera))
          {
            updateTouchID();
            return true;
          }
        }
        else
        {
          if (overlapsPoint(worldPos, true, camera))
          {
            updateTouchID();
            return true;
          }
        }
      }
    }

    return false;
  }

  function circleOverlapsPoint(point:FlxPoint, ?camera:FlxCamera):Bool
  {
    if (camera == null) camera = FlxG.camera;

    final xPos = point.x - camera.scroll.x;
    final yPos = point.y - camera.scroll.y;
    getScreenPosition(_point, camera);
    point.putWeak();

    final distanceX = xPos - (_point.x + (width / 2));
    final distanceY = yPos - (_point.y + (height / 2));
    final distance = Math.sqrt((distanceX * distanceX) + (distanceY * distanceY));

    return distance <= radius;
  }

  function polygonOverlapsPoint(point:FlxPoint, inScreenSpace:Bool = false, ?camera:FlxCamera):Bool
  {
    if (polygon == null || polygon.length < 6 || polygon.length % 2 != 0) return false;

    if (!inScreenSpace) return isPointInPolygon(polygon, point, FlxPoint.weak(x, y));

    if (camera == null) camera = FlxG.camera;

    final pos:FlxPoint = FlxPoint.weak(point.x - camera.scroll.x, point.y - camera.scroll.y);

    point.putWeak();

    return isPointInPolygon(polygon, pos, getScreenPosition(_point, camera));
  }

  static function isPointInPolygon(vertices:Array<Float>, point:FlxPoint, ?offset:FlxPoint):Bool
  {
    if (offset == null) offset = FlxPoint.weak();

    var inside:Bool = false;

    final numsPoints:Int = Math.floor(vertices.length / 2);

    for (i in 0...numsPoints)
    {
      final vertex1:FlxPoint = FlxPoint.weak(vertices[i * 2] + offset.x, vertices[i * 2 + 1] + offset.y);
      final vertex2:FlxPoint = FlxPoint.weak(vertices[(i + 1) % numsPoints * 2] + offset.x, vertices[(i + 1) % numsPoints * 2 + 1] + offset.y);

      if (checkRayIntersection(vertex1, vertex2, point))
      {
        inside = !inside;
      }
    }

    point.putWeak();
    offset.putWeak();

    return inside;
  }

  static inline function checkRayIntersection(vertex1:FlxPoint, vertex2:FlxPoint, point:FlxPoint):Bool
  {
    final result:Bool = (vertex1.y > point.y
    ) != (vertex2.y > point.y)
      && point.x < (vertex1.x + ((point.y - vertex1.y) / (vertex2.y - vertex1.y)) * (vertex2.x - vertex1.x));

    vertex1.putWeak();
    vertex2.putWeak();

    return result;
  }

  function isPressed(check:Bool):Bool
  {
    return !(status != FunkinButtonStatus.NORMAL && (!check || (currentInput != null && currentInput.justReleased)));
  }

  function updateStatus(newInput:IFlxInput):Void
  {
    if (newInput.justPressed)
    {
      currentInput = newInput;

      onDownHandler();
    }
    else if (status == FunkinButtonStatus.NORMAL && !ignoreDownHandler)
    {
      if (newInput.pressed)
      {
        onDownHandler();
      }
    }
  }

  function onUpHandler():Void
  {
    status = FunkinButtonStatus.NORMAL;

    input.release();

    buttonsTouchID.remove(touchID);

    touchID = -1;

    currentInput = null;

    onUp.dispatch();
  }

  function onDownHandler():Void
  {
    status = FunkinButtonStatus.PRESSED;

    input.press();

    onDown.dispatch();
  }

  function onOutHandler():Void
  {
    status = FunkinButtonStatus.NORMAL;

    input.release();

    buttonsTouchID.remove(touchID);

    touchID = -1;

    onOut.dispatch();
  }

  #if FLX_DEBUG
  override public function drawDebugOnCamera(camera:FlxCamera):Void
  {
    if (polygon != null && polygon.length >= 6 && polygon.length % 2 == 0)
    {
      if (!camera.visible || !camera.exists || !isOnScreen(camera)) return;

      getScreenPosition(_point, camera);

      final gfx:Graphics = beginDrawDebug(camera);

      final boundingBoxColor:Null<FlxColor> = getDebugBoundingBoxColor(allowCollisions);

      if (boundingBoxColor != null) drawDebugPolygonColor(gfx, polygon, boundingBoxColor);

      endDrawDebug(camera);
    }
    else if (radius > 0)
    {
      if (!camera.visible || !camera.exists || !isOnScreen(camera)) return;

      getScreenPosition(_point, camera);

      final gfx:Graphics = beginDrawDebug(camera);

      final boundingBoxColor:Null<FlxColor> = getDebugBoundingBoxColor(allowCollisions);

      if (boundingBoxColor != null) drawDebugCircleColor(gfx, boundingBoxColor);

      endDrawDebug(camera);
    }
    else
    {
      super.drawDebugOnCamera(camera);
    }
  }

  function drawDebugCircleColor(gfx:Graphics, color:FlxColor):Void
  {
    gfx.lineStyle(2, color, 0.75);
    gfx.drawCircle(radius, radius, radius);
  }

  function drawDebugPolygonColor(gfx:Graphics, vertices:Array<Float>, color:FlxColor):Void
  {
    gfx.lineStyle(2, color, 0.75);

    for (i in 0...Math.floor(vertices.length / 2))
    {
      if (i == 0)
      {
        gfx.moveTo(vertices[i * 2] + _point.x, vertices[i * 2 + 1] + _point.y);
      }
      else
      {
        gfx.lineTo(vertices[i * 2] + _point.x, vertices[i * 2 + 1] + _point.y);
      }
    }
  }
  #end

  inline function get_justReleased():Bool
  {
    return input.justReleased;
  }

  inline function get_released():Bool
  {
    return input.released;
  }

  inline function get_pressed():Bool
  {
    return input.pressed;
  }

  inline function get_justPressed():Bool
  {
    return input.justPressed;
  }

  inline function get_currentTouch():Null<FlxTouch>
  {
    return FlxG.touches.getByID(touchID);
  }
}
