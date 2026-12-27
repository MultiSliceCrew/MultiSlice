package funkin.touch.input;

import flixel.input.actions.FlxAction.FlxActionDigital;
import flixel.input.actions.FlxActionInput;
import flixel.input.FlxInput.FlxInputState;
import flixel.input.actions.FlxActionInputDigital.FlxActionInputDigitalIFlxInput;
import funkin.input.Controls;
import funkin.touch.ui.FunkinButton;
import funkin.touch.ui.FunkinHitbox;
import funkin.play.notes.NoteDirection;
#if android
import funkin.external.android.KeyboardUtil;
#end
import flixel.input.FlxInputDevices;
import lime.ui.Gamepad as LimeGamepad;
import openfl.events.KeyboardEvent;
import openfl.events.TouchEvent;
import openfl.events.MouseEvent;

/**
 * Handles setting up and managing input controls for the game.
 */
class ControlsHandler
{
  /**
   * Returns whether the last input was sent through touch (or mouse on desktop).
   */
  public static var lastInputTouch(default, null):Bool = true;

  /**
   * Returns whether there's a gamepad or keyboard devices connected and active.
   */
  public static var hasExternalInputDevice(get, never):Bool;

  /**
   * Returns whether an external input device is currently used as the main input.
   */
  public static var usingExternalInputDevice(get, never):Bool;

  /**
   * Whether a real controller is connected. Touch controls hide while this is true.
   */
  public static var controllerConnected(default, null):Bool = false;

  /**
   * Dispatched when a controller connects (`true`) or the last one leaves (`false`).
   */
  public static final onControllerChange:flixel.util.FlxSignal.FlxTypedSignal<Bool->Void> = new flixel.util.FlxSignal.FlxTypedSignal<Bool->Void>();

  /**
   * Whether touch buttons, the hitbox and the pause button are hidden because a controller is connected.
   */
  public static var touchControlsHidden(get, never):Bool;

  static function get_touchControlsHidden():Bool
  {
    return controllerConnected;
  }

  static function setControllerConnected(value:Bool):Void
  {
    if (controllerConnected == value) return;
    controllerConnected = value;
    if (value) FlxInputDevices.use(GAMEPAD);
    onControllerChange.dispatch(value);
  }

  static function trackControllers():Void
  {
    #if FEATURE_BLUETOOTH
    extension.bluetooth.ControllerPresence.includeBluetooth = false;
    extension.bluetooth.ControllerPresence.onChange.add(setControllerConnected);
    extension.bluetooth.ControllerPresence.setSystem([
      for (gamepad in FlxG.gamepads.getConnectedGamepads())
        {id: Std.string(gamepad.id), name: gamepad.name ?? ''}
    ]);
    FlxG.gamepads.deviceConnected.add(gamepad -> extension.bluetooth.ControllerPresence.addSystem(Std.string(gamepad.id), gamepad.name ?? ''));
    FlxG.gamepads.deviceDisconnected.add(gamepad -> extension.bluetooth.ControllerPresence.removeSystem(Std.string(gamepad.id)));
    FlxG.signals.preUpdate.add(extension.bluetooth.ControllerPresence.update);
    #else
    FlxG.signals.preUpdate.add(() -> setControllerConnected(FlxG.gamepads.numActiveGamepads > 0));
    #end
  }

  /**
   * Initialize input trackers used to get the current status of the `lastInputTouch` field.
   */
  public static function initInputTrackers():Void
  {
    trackControllers();

    FlxInputDevices.mouseMoveThreshold = 2;
    FlxInputDevices.init();
    FlxInputDevices.onChange.add(onDeviceChange);
    onDeviceChange(FlxInputDevices.last);

    function doGamepad(gamepad:LimeGamepad)
    {
      gamepad.onButtonDown.add((_) -> FlxInputDevices.use(GAMEPAD));
    }

    for (gamepad in LimeGamepad.devices.values()) doGamepad(gamepad);

    LimeGamepad.onConnect.add((gamepad) -> doGamepad(gamepad));
  }

  /**
   * The kind of device the player used last.
   */
  public static var lastDevice(get, never):FlxInputDeviceType;

  /**
   * Whether the player is using a controller right now.
   */
  public static var usingGamepad(get, never):Bool;

  static function onDeviceChange(device:FlxInputDeviceType):Void
  {
    lastInputTouch = switch (device)
    {
      case KEYBOARD, GAMEPAD: false;
      case MOUSE, TOUCH: true;
      case NONE: lastInputTouch;
    };
  }

  static function get_lastDevice():FlxInputDeviceType
  {
    return FlxInputDevices.last;
  }

  static function get_usingGamepad():Bool
  {
    return FlxInputDevices.usingGamepad;
  }

  /**
   * Adds a button input to a given FlxActionDigital and caches it.
   *
   * @param action The FlxActionDigital to add the button input to.
   * @param button The FunkinButton associated with the action.
   * @param state The input state to associate with the action.
   * @param cachedInput The array of FlxActionInput objects to cache the input.
   */
  public static function addButton(action:FlxActionDigital,
    button:FunkinButton,
    state:FlxInputState,
    cachedInput:Array<FlxActionInput>):Void
  {
    if (action == null || button == null || cachedInput == null) return;

    final input:FlxActionInputDigitalIFlxInput = new FlxActionInputDigitalIFlxInput(button, state);
    cachedInput.push(input);
    action.add(input);
  }

  /**
   * Sets up hitbox controls based on game controls and hitbox hints.
   *
   * @param controls The controls instance defining game controls.
   * @param hitbox The hitbox to associate with the controls.
   * @param cachedInput The array of action input objects to cache the input.
   */
  @:access(funkin.input.Controls)
  public static function setupHitbox(controls:Controls,
    hitbox:FunkinHitbox,
    cachedInput:Array<FlxActionInput>):Void
  {
    if (controls == null || hitbox == null) return;

    for (hint in hitbox.members)
    {
      if (hint.player != 1) continue;
      @:privateAccess
      switch (hint.noteDirection)
      {
        case NoteDirection.LEFT:
          controls.forEachBound(Control.NOTE_LEFT, function(action:FlxActionDigital, state:FlxInputState):Void
          {
            addButton(action, hint, state, cachedInput);
          });
        case NoteDirection.DOWN:
          controls.forEachBound(Control.NOTE_DOWN, function(action:FlxActionDigital, state:FlxInputState):Void
          {
            addButton(action, hint, state, cachedInput);
          });
        case NoteDirection.UP:
          controls.forEachBound(Control.NOTE_UP, function(action:FlxActionDigital, state:FlxInputState):Void
          {
            addButton(action, hint, state, cachedInput);
          });
        case NoteDirection.RIGHT:
          controls.forEachBound(Control.NOTE_RIGHT, function(action:FlxActionDigital, state:FlxInputState):Void
          {
            addButton(action, hint, state, cachedInput);
          });
      }
    }
  }

  /**
   * Removes cached input associated with game controls.
   *
   * @param controls The Controls instance defining game controls.
   * @param cachedInput The array of action input objects to clear cached input from.
   */
  public static function removeCachedInput(controls:Controls,
    cachedInput:Array<FlxActionInput>):Void
  {
    for (action in controls.digitalActions)
    {
      var i:Int = action.inputs.length;

      while (i-- > 0)
      {
        var j:Int = cachedInput.length;

        while (j-- > 0)
        {
          if (cachedInput[j] == action.inputs[i])
          {
            action.remove(action.inputs[i]);
            cachedInput.remove(cachedInput[j]);
          }
        }
      }
    }
  }

  @:noCompletion
  static function get_hasExternalInputDevice():Bool
  {
    var keyboards:Bool = #if android KeyboardUtil.keyboardConnected #elseif ios extension.macro.apple.Device.hardwareKeyboard() #else false #end;
    var chromebook:Bool = #if android androidmanager.Tools.isChromebook() #else false #end;

    return controllerConnected || keyboards || chromebook;
  }

  @:noCompletion
  static function get_usingExternalInputDevice():Bool
  {
    return ControlsHandler.hasExternalInputDevice && !ControlsHandler.lastInputTouch;
  }
}
