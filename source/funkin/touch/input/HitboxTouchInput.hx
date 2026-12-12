package funkin.touch.input;

#if FEATURE_TOUCH_CONTROLS
import flixel.FlxCamera;
import flixel.input.FlxPointer;
import flixel.math.FlxPoint;
import funkin.input.PreciseInputManager;
import funkin.touch.ui.FunkinHitbox;
import haxe.Int64;
import openfl.events.TouchEvent;
import openfl.geom.Point;

/**
 * Feeds the gameplay hitbox straight from touch events instead of checking once a frame.
 * Every finger is its own key, so taps that start and end inside one frame, two fingers on the same lane
 * and fast alternating taps are all counted, each with the time the screen reported it.
 */
@:access(funkin.input.PreciseInputManager)
@:access(funkin.touch.ui.FunkinHint)
class HitboxTouchInput
{
  /**
   * Key codes for player one fingers start here, one per finger slot.
   */
  public static inline final KEYCODE_BASE:Int = 98000;

  static inline final MAX_SLOTS:Int = 32;

  final hitbox:FunkinHitbox;

  final owners:Map<Int, FunkinHint> = [];

  final slots:Map<Int, Int> = [];

  final pointer:FlxPointer = new FlxPointer();

  final point:Point = new Point();

  final world:FlxPoint = FlxPoint.get();

  var listening:Bool = false;

  public function new(hitbox:FunkinHitbox)
  {
    this.hitbox = hitbox;
    hitbox.forEach(hint -> hint.externalInput = true);
    final stage = FlxG.stage;
    if (stage == null) return;
    stage.addEventListener(TouchEvent.TOUCH_BEGIN, onBegin, false, 100);
    stage.addEventListener(TouchEvent.TOUCH_MOVE, onMove, false, 100);
    stage.addEventListener(TouchEvent.TOUCH_END, onEnd, false, 100);
    stage.addEventListener(openfl.events.Event.DEACTIVATE, onDeactivate);
    listening = true;
  }

  public function dispose():Void
  {
    if (!listening) return;
    listening = false;
    final stage = FlxG.stage;
    if (stage != null)
    {
      stage.removeEventListener(TouchEvent.TOUCH_BEGIN, onBegin);
      stage.removeEventListener(TouchEvent.TOUCH_MOVE, onMove);
      stage.removeEventListener(TouchEvent.TOUCH_END, onEnd);
      stage.removeEventListener(openfl.events.Event.DEACTIVATE, onDeactivate);
    }
    releaseAll(PreciseInputManager.getCurrentTimestamp());
    world.put();
  }

  /**
   * Lifts every finger, for pauses and focus loss.
   */
  public function releaseAll(timestamp:Int64):Void
  {
    for (id in [for (key in owners.keys()) key]) release(id, timestamp);
  }

  function onDeactivate(_):Void
  {
    releaseAll(PreciseInputManager.getCurrentTimestamp());
  }

  function accepting():Bool
  {
    return hitbox.exists && hitbox.alive && hitbox.visible && !ControlsHandler.touchControlsHidden;
  }

  function onBegin(event:TouchEvent):Void
  {
    if (!accepting()) return;
    final hint:Null<FunkinHint> = hintAt(event);
    if (hint != null) press(event.touchPointID, hint, stampOf(event));
  }

  function onMove(event:TouchEvent):Void
  {
    final current:Null<FunkinHint> = owners.get(event.touchPointID);
    if (current == null && !accepting()) return;
    if (!accepting())
    {
      release(event.touchPointID, stampOf(event));
      return;
    }
    final target:Null<FunkinHint> = hintAt(event);
    if (target == current) return;
    final stamp:Int64 = stampOf(event);
    if (current != null) release(event.touchPointID, stamp);
    if (target != null) press(event.touchPointID, target, stamp);
  }

  function onEnd(event:TouchEvent):Void
  {
    if (owners.exists(event.touchPointID)) release(event.touchPointID, stampOf(event));
  }

  function press(id:Int, hint:FunkinHint, timestamp:Int64):Void
  {
    final slot:Int = slotFor(id);
    owners.set(id, hint);
    hint.externalPress(id);
    final keyCode:Int = keyCodeFor(hint, slot);
    PreciseInputManager.instance.onInputPressed.dispatch({
      noteDirection: hint.noteDirection,
      timestamp: timestamp,
      keyCode: keyCode
    });
    if (hint.player != 2) PreciseInputManager.instance._dirPressTimestamps.set(hint.noteDirection, timestamp);
  }

  function release(id:Int, timestamp:Int64):Void
  {
    final hint:Null<FunkinHint> = owners.get(id);
    if (hint == null) return;
    owners.remove(id);
    final slot:Int = slots.get(id) ?? 0;
    slots.remove(id);
    hint.externalRelease(id);
    PreciseInputManager.instance.onInputReleased.dispatch({
      noteDirection: hint.noteDirection,
      timestamp: timestamp,
      keyCode: keyCodeFor(hint, slot)
    });
    if (hint.player != 2) PreciseInputManager.instance._dirReleaseTimestamps.set(hint.noteDirection, timestamp);
  }

  function slotFor(id:Int):Int
  {
    final existing:Null<Int> = slots.get(id);
    if (existing != null) return existing;
    final used:Array<Int> = [for (slot in slots) slot];
    var slot:Int = 0;
    while (used.contains(slot) && slot < MAX_SLOTS) slot++;
    slots.set(id, slot);
    return slot;
  }

  static function keyCodeFor(hint:FunkinHint, slot:Int):Int
  {
    return hint.player == 2 ? funkin.play.versus.VersusMatch.TOUCH_P2_KEYCODE : KEYCODE_BASE + slot;
  }

  static function stampOf(event:TouchEvent):Int64
  {
    final stamp:Int64 = event.timestamp;
    final now:Int64 = PreciseInputManager.getCurrentTimestamp();
    if (stamp <= 0 || stamp > now) return now;
    return stamp;
  }

  function hintAt(event:TouchEvent):Null<FunkinHint>
  {
    final touch = FlxG.touches.getByID(event.touchPointID);
    if (touch != null && funkin.util.TouchUtil.isBlocked(touch)) return null;
    point.setTo(event.stageX, event.stageY);
    final local:Point = FlxG.game.globalToLocal(point);
    pointer.setRawPositionUnsafe(local.x, local.y);
    var found:Null<FunkinHint> = null;
    var i:Int = hitbox.members.length - 1;
    while (i >= 0)
    {
      final hint:Null<FunkinHint> = hitbox.members[i];
      i--;
      if (hint == null || !hint.exists || !hint.alive || !hint.visible || hint.hiddenByController) continue;
      for (camera in hint.cameras)
      {
        if (camera == null || !camera.visible) continue;
        pointer.getWorldPosition(camera, world);
        if (hint.containsWorldPoint(world, camera))
        {
          found = hint;
          break;
        }
      }
      if (found != null) break;
    }
    return found;
  }
}
#end
