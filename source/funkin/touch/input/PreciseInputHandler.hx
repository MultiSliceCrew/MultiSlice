package funkin.touch.input;

import flixel.input.FlxInput;
import funkin.input.PreciseInputManager;
import funkin.touch.ui.FunkinHitbox;
import funkin.play.notes.NoteDirection;
import haxe.Int64;

/**
 * Handles setting up and managing precise input controls for the game.
 */
@:access(funkin.input.PreciseInputManager)
class PreciseInputHandler
{
  /**
   * Initializes the hitbox with the relevant hints and event handlers.
   *
   * @param hitbox The hitbox to initialize.
   */
  public static function initializeHitbox(hitbox:FunkinHitbox):Void
  {
    hitbox.onHintDown.add(handleHintDown);
    hitbox.onHintUp.add(handleHintUp);
    #if FEATURE_TOUCH_CONTROLS
    hitbox.touchInput?.dispose();
    hitbox.touchInput = new HitboxTouchInput(hitbox);
    #end
  }

  /**
   * Handles the event when a hint is pressed.
   *
   * @param hint The hint that was pressed.
   */
  static function handleHintDown(hint:FunkinHint):Void
  {
    if (hint.externalInput) return;
    final timestamp:Int64 = funkin.util.TouchUtil.pressTimestamp(hint.lastTouchID) ?? PreciseInputManager.getCurrentTimestamp();
    @:privateAccess
    if (hint.input?.justPressed ?? false)
    {
      PreciseInputManager.instance.onInputPressed.dispatch({
        noteDirection: hint.noteDirection,
        timestamp: timestamp,
        keyCode: hint.player == 2 ? funkin.play.versus.VersusMatch.TOUCH_P2_KEYCODE : 0
      });
      if (hint.player != 2) PreciseInputManager.instance._dirPressTimestamps.set(hint.noteDirection, timestamp);
    }
  }

  /**
   * Handles the event when a hint is released.
   *
   * @param hint The hint that was released.
   */
  static function handleHintUp(hint:FunkinHint):Void
  {
    if (hint.externalInput) return;
    final timestamp:Int64 = funkin.util.TouchUtil.releaseTimestamp(hint.lastTouchID) ?? PreciseInputManager.getCurrentTimestamp();
    @:privateAccess
    if (hint.input?.justReleased ?? false)
    {
      PreciseInputManager.instance.onInputReleased.dispatch({
        noteDirection: hint.noteDirection,
        timestamp: timestamp,
        keyCode: hint.player == 2 ? funkin.play.versus.VersusMatch.TOUCH_P2_KEYCODE : 0
      });
      if (hint.player != 2) PreciseInputManager.instance._dirPressTimestamps.set(hint.noteDirection, timestamp);
    }
  }
}
