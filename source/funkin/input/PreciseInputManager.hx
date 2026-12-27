package funkin.input;

import funkin.input.gamepad.AnalogStick;
import flixel.FlxG;
import flixel.input.FlxInput;
import flixel.input.FlxInput.FlxInputState;
import flixel.input.FlxKeyManager;
import flixel.input.gamepad.FlxGamepad;
import flixel.input.gamepad.FlxGamepadInputID;
import flixel.input.keyboard.FlxKey;
import flixel.input.keyboard.FlxKeyboard.FlxKeyInput;
import flixel.input.keyboard.FlxKeyList;
import flixel.util.FlxSignal.FlxTypedSignal;
import funkin.play.notes.NoteDirection;
import funkin.util.input.FlxGamepadUtil;
import haxe.Int64;
import lime.ui.GamepadButton as LimeGamepadButton;
import lime.ui.GamepadAxis as LimeGamepadAxis;
import lime.ui.KeyCode;
import lime.ui.KeyModifier;
import openfl.events.KeyboardEvent;
import openfl.ui.Keyboard;

/**
 * A precise input manager that:
 * - Records the exact timestamp of when a key was pressed or released
 * - Only records key presses for keys bound to game inputs (up/down/left/right)
 */
class PreciseInputManager extends FlxKeyManager<FlxKey, PreciseInputList>
{
  public static var instance(get, null):PreciseInputManager;

  static function get_instance():PreciseInputManager
  {
    return instance ?? (instance = new PreciseInputManager());
  }

  static final DIRECTIONS:Array<NoteDirection> = [NoteDirection.LEFT, NoteDirection.DOWN, NoteDirection.UP, NoteDirection.RIGHT];

  public var onInputPressed:FlxTypedSignal<PreciseInputEvent->Void>;
  public var onInputReleased:FlxTypedSignal<PreciseInputEvent->Void>;

  /**
   * The list of keys that are bound to game inputs (up/down/left/right).
   */
  var _keyList:Array<FlxKey>;

  /**
   * The direction that a given key is bound to.
   */
  var _keyListDir:Map<FlxKey, NoteDirection>;

  /**
   * A FlxGamepadID->Array<FlxGamepadInputID>, with FlxGamepadInputID being the counterpart to FlxKey.
   */
  var _buttonList:Map<Int, Array<FlxGamepadInputID>>;

  var _buttonListArray:Array<FlxInput<FlxGamepadInputID>>;
  var _buttonListMap:Map<Int, Map<FlxGamepadInputID, FlxInput<FlxGamepadInputID>>>;

  /**
   * A FlxGamepadID->FlxGamepadInputID->NoteDirection, with FlxGamepadInputID being the counterpart to FlxKey.
   */
  var _buttonListDir:Map<Int, Map<FlxGamepadInputID, NoteDirection>>;

  /**
   * The timestamp at which a given note direction was last pressed.
   */
  var _dirPressTimestamps:Map<NoteDirection, Int64>;

  /**
   * The timestamp at which a given note direction was last released.
   */
  var _dirReleaseTimestamps:Map<NoteDirection, Int64>;

  var _deviceBinds:Map<FlxGamepad,
    {
      onButtonDown:LimeGamepadButton->Int64->Void,
      onButtonUp:LimeGamepadButton->Int64->Void,
      onAxisMove:LimeGamepadAxis->Float->Int64->Void
    }>;

  public function new()
  {
    super(PreciseInputList.new);

    _deviceBinds = [];

    _keyList = [];
    // _keyListMap
    // _keyListArray
    _keyListDir = new Map<FlxKey, NoteDirection>();

    _buttonList = [];
    _buttonListMap = [];
    _buttonListArray = [];
    _buttonListDir = new Map<Int, Map<FlxGamepadInputID, NoteDirection>>();

    _dirPressTimestamps = new Map<NoteDirection, Int64>();
    _dirReleaseTimestamps = new Map<NoteDirection, Int64>();

    // Keyboard
    FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
    FlxG.stage.removeEventListener(KeyboardEvent.KEY_UP, onKeyUp);
    FlxG.stage.application.window.onKeyDownPrecise.add(handleKeyDown);
    FlxG.stage.application.window.onKeyUpPrecise.add(handleKeyUp);

    preventDefaultKeys = getPreventDefaultKeys();

    onInputPressed = new FlxTypedSignal<PreciseInputEvent->Void>();
    onInputReleased = new FlxTypedSignal<PreciseInputEvent->Void>();

    FlxG.signals.focusLost.add(releaseAll);
  }

  var _keyPressCodes:Map<Int, Int> = [];

  static inline final AXIS_PRESS_THRESHOLD:Float = 0.5;

  static inline final AXIS_RELEASE_THRESHOLD:Float = 0.35;

  public function releaseAll():Void
  {
    final timestamp:Int64 = getCurrentTimestamp();

    for (key in _keyList)
    {
      final input:Null<FlxKeyInput> = _keyListMap.get(key);
      if (input == null || !input.pressed) continue;
      input.release();
      onInputReleased.dispatch({
        noteDirection: getDirectionForKey(key),
        timestamp: timestamp,
        keyCode: _keyPressCodes.get(cast key) ?? -1
      });
      _dirReleaseTimestamps.set(getDirectionForKey(key), timestamp);
    }

    for (gamepadId => map in _buttonListMap)
    {
      releaseGamepadInputs(gamepadId, map, timestamp);
    }
  }

  function releaseGamepadInputs(gamepadId:Int, map:Map<FlxGamepadInputID, FlxInput<FlxGamepadInputID>>, timestamp:Int64):Void
  {
    final sticks:Null<Array<AnalogStick>> = _sticks.get(gamepadId);
    if (sticks != null) for (stick in sticks) stick.reset();
    final dirs:Null<Map<FlxGamepadInputID, NoteDirection>> = _buttonListDir.get(gamepadId);
    for (button => input in map)
    {
      if (input == null || !input.pressed) continue;
      input.release();
      final direction:Null<NoteDirection> = dirs?.get(button);
      if (direction == null) continue;
      onInputReleased.dispatch({
        noteDirection: direction,
        timestamp: timestamp,
        keyCode: getButtonKeyCode(gamepadId, button)
      });
      _dirReleaseTimestamps.set(direction, timestamp);
    }
  }

  static function getButtonKeyCode(gamepadId:Int, button:FlxGamepadInputID):Int
  {
    return 100000 + gamepadId * 1000 + (cast button : Int);
  }

  public function removeGamepad(gamepad:FlxGamepad):Void
  {
    final map:Null<Map<FlxGamepadInputID, FlxInput<FlxGamepadInputID>>> = _buttonListMap.get(gamepad.id);
    if (map != null) releaseGamepadInputs(gamepad.id, map, getCurrentTimestamp());
    unbindGamepad(gamepad);
  }

  function unbindGamepad(gamepad:FlxGamepad):Void
  {
    for (bound in [for (key in _deviceBinds.keys()) key])
    {
      if (bound != gamepad && bound.id != gamepad.id) continue;
      final callbacks = _deviceBinds.get(bound);
      final limeGamepad = FlxGamepadUtil.getLimeGamepad(bound);
      if (callbacks != null && limeGamepad != null)
      {
        limeGamepad.onButtonDownPrecise.remove(callbacks.onButtonDown);
        limeGamepad.onButtonUpPrecise.remove(callbacks.onButtonUp);
        limeGamepad.onAxisMovePrecise.remove(callbacks.onAxisMove);
      }
      _deviceBinds.remove(bound);
    }

    final map:Null<Map<FlxGamepadInputID, FlxInput<FlxGamepadInputID>>> = _buttonListMap.get(gamepad.id);
    if (map != null)
    {
      for (input in map) _buttonListArray.remove(input);
    }
    #if FEATURE_BLUETOOTH
    _links.remove(gamepad.id);
    extension.bluetooth.InputLink.remove(Std.string(gamepad.id));
    #end
    _buttonList.remove(gamepad.id);
    _buttonListMap.remove(gamepad.id);
    _sticks.remove(gamepad.id);
    _buttonListDir.remove(gamepad.id);
  }

  public static function getKeysForDirection(controls:Controls, noteDirection:NoteDirection)
  {
    return switch (noteDirection)
    {
      case NoteDirection.LEFT:
        controls.getKeysForAction(NOTE_LEFT);
      case NoteDirection.DOWN:
        controls.getKeysForAction(NOTE_DOWN);
      case NoteDirection.UP:
        controls.getKeysForAction(NOTE_UP);
      case NoteDirection.RIGHT:
        controls.getKeysForAction(NOTE_RIGHT);
    };
  }

  public static function getButtonsForDirection(controls:Controls, noteDirection:NoteDirection)
  {
    return switch (noteDirection)
    {
      case NoteDirection.LEFT:
        controls.getButtonsForAction(NOTE_LEFT);
      case NoteDirection.DOWN:
        controls.getButtonsForAction(NOTE_DOWN);
      case NoteDirection.UP:
        controls.getButtonsForAction(NOTE_UP);
      case NoteDirection.RIGHT:
        controls.getButtonsForAction(NOTE_RIGHT);
    };
  }

  /**
   * Returns a precise timestamp, measured in nanoseconds.
   * Timestamp is only useful for comparing against other timestamps.
   *
   * @return Int64
   */
  @:access(lime._internal.backend.native.NativeCFFI)
  public static function getCurrentTimestamp():Int64
  {
    #if html5
    // NOTE: This timestamp isn't that precise on standard HTML5 builds.
    // This is because of browser safeguards against timing attacks.
    // See https://web.dev/coop-coep to enable headers which allow for more precise timestamps.
    return haxe.Int64.fromFloat(js.Browser.window.performance.now()) * Constants.NS_PER_MS;
    #elseif lime_cffi
    // NOTE: If the game hard crashes on this line, rebuild Lime!
    // `lime rebuild windows -clean`
    return Int64.fromFloat(lime._internal.backend.native.NativeCFFI.lime_system_get_timer());
    #else
    throw "Eric didn't implement precise timestamps on this platform!";
    #end
  }

  /**
   * Whether the next input to process is a press, when presses and releases wait in separate queues.
   * Both can happen several times in a slow frame, and they have to be processed in the order they were made.
   * @param strumline Tells which of two inputs made at the same time goes first.
   */
  public static function nextIsPress(presses:Array<PreciseInputEvent>, releases:Array<PreciseInputEvent>, ?strumline:funkin.play.notes.Strumline):Bool
  {
    if (presses.length == 0) return false;
    if (releases.length == 0) return true;
    final press:PreciseInputEvent = presses[0];
    final release:PreciseInputEvent = releases[0];
    if (press.timestamp == release.timestamp) return strumline == null || !strumline.isKeyHeld(release.noteDirection);
    return press.timestamp < release.timestamp;
  }

  static function getPreventDefaultKeys():Array<FlxKey>
  {
    return FlxG.keys.preventDefaultKeys;
  }

  /**
   * Call this whenever the user's inputs change.
   */
  public function initializeKeys(controls:Controls):Void
  {
    clearKeys();

    for (noteDirection in DIRECTIONS)
    {
      var keys = getKeysForDirection(controls, noteDirection);
      for (key in keys)
      {
        var input = new FlxKeyInput(key);
        input.holdsQuickPresses = false;
        _keyList.push(key);
        _keyListArray.push(input);
        _keyListMap.set(key, input);
        _keyListDir.set(key, noteDirection);
      }
    }
  }

  public function initializeButtons(controls:Controls, gamepad:FlxGamepad):Void
  {
    unbindGamepad(gamepad);

    var limeGamepad = FlxGamepadUtil.getLimeGamepad(gamepad);
    var callbacks = {
      onButtonDown: handleButtonDown.bind(gamepad),
      onButtonUp: handleButtonUp.bind(gamepad),
      onAxisMove: handleAxisMove.bind(gamepad)
    };
    if (limeGamepad == null) return;
    limeGamepad.onButtonDownPrecise.add(callbacks.onButtonDown);
    limeGamepad.onButtonUpPrecise.add(callbacks.onButtonUp);
    limeGamepad.onAxisMovePrecise.add(callbacks.onAxisMove);
    _deviceBinds.set(gamepad, callbacks);
    #if FEATURE_BLUETOOTH
    _links.set(gamepad.id, extension.bluetooth.InputLink.of(Std.string(gamepad.id)));
    #end

    for (noteDirection in DIRECTIONS)
    {
      var buttons = getButtonsForDirection(controls, noteDirection);
      for (button in buttons)
      {
        var input = new FlxInput<FlxGamepadInputID>(button);
        input.holdsQuickPresses = false;

        var buttonListEntry = _buttonList.get(gamepad.id);
        if (buttonListEntry == null) _buttonList.set(gamepad.id, buttonListEntry = []);
        buttonListEntry.push(button);

        _buttonListArray.push(input);

        var buttonListMapEntry = _buttonListMap.get(gamepad.id);
        if (buttonListMapEntry == null) _buttonListMap.set(gamepad.id, buttonListMapEntry = new Map<FlxGamepadInputID, FlxInput<FlxGamepadInputID>>());
        buttonListMapEntry.set(button, input);

        var buttonListDirEntry = _buttonListDir.get(gamepad.id);
        if (buttonListDirEntry == null) _buttonListDir.set(gamepad.id, buttonListDirEntry = new Map<FlxGamepadInputID, NoteDirection>());
        buttonListDirEntry.set(button, noteDirection);
      }
    }
  }

  /**
   * Get the time, in nanoseconds, since the given note direction was last pressed.
   * @param noteDirection The note direction to check.
   * @return An Int64 representing the time since the given note direction was last pressed.
   */
  public function getTimeSincePressed(noteDirection:NoteDirection):Int64
  {
    return getCurrentTimestamp() - _dirPressTimestamps.get(noteDirection);
  }

  /**
   * Get the time, in nanoseconds, since the given note direction was last released.
   * @param noteDirection The note direction to check.
   * @return An Int64 representing the time since the given note direction was last released.
   */
  public function getTimeSinceReleased(noteDirection:NoteDirection):Int64
  {
    return getCurrentTimestamp() - _dirReleaseTimestamps.get(noteDirection);
  }

  // TODO: Why doesn't this work?
  // @:allow(funkin.input.PreciseInputManager.PreciseInputList)

  public function getInputByKey(key:FlxKey):FlxKeyInput
  {
    return _keyListMap.get(key);
  }

  public function getInputByButton(gamepad:FlxGamepad, button:FlxGamepadInputID):FlxInput<FlxGamepadInputID>
  {
    return _buttonListMap.get(gamepad.id)?.get(button);
  }

  public function getDirectionForKey(key:FlxKey):NoteDirection
  {
    return _keyListDir.get(key);
  }

  public function getDirectionForButton(gamepad:FlxGamepad, button:FlxGamepadInputID):NoteDirection
  {
    return _buttonListDir.get(gamepad.id)?.get(button);
  }

  function getButton(gamepad:FlxGamepad, button:FlxGamepadInputID):Null<FlxInput<FlxGamepadInputID>>
  {
    return _buttonListMap.get(gamepad.id)?.get(button);
  }

  function updateButtonStates(gamepad:FlxGamepad, button:FlxGamepadInputID, down:Bool):Void
  {
    var input = getButton(gamepad, button);
    if (input == null) return;

    if (down)
    {
      input.press();
    }
    else
    {
      input.release();
    }
  }

  function handleKeyDown(keyCode:KeyCode, _:KeyModifier, timestamp:Int64):Void
  {
    var key:FlxKey = convertKeyCode(keyCode);
    if (_keyList.indexOf(key) == -1) return;

    updateKeyStates(key, true);

    if (getInputByKey(key)?.justPressed ?? false)
    {
      _keyPressCodes.set(cast key, keyCode);
      onInputPressed.dispatch({
        noteDirection: getDirectionForKey(key),
        timestamp: timestamp,
        keyCode: keyCode
      });
      _dirPressTimestamps.set(getDirectionForKey(key), timestamp);
    }
  }

  function handleKeyUp(keyCode:KeyCode, _:KeyModifier, timestamp:Int64):Void
  {
    var key:FlxKey = convertKeyCode(keyCode);
    if (_keyList.indexOf(key) == -1) return;

    updateKeyStates(key, false);

    if (getInputByKey(key)?.justReleased ?? false)
    {
      onInputReleased.dispatch({
        noteDirection: getDirectionForKey(key),
        timestamp: timestamp,
        keyCode: keyCode
      });
      _dirReleaseTimestamps.set(getDirectionForKey(key), timestamp);
    }
  }

  function handleButtonDown(gamepad:FlxGamepad, button:LimeGamepadButton, timestamp:Int64):Void
  {
    var buttonId:FlxGamepadInputID = FlxGamepadUtil.getInputID(gamepad, button);

    var buttonListEntry = _buttonList.get(gamepad.id);
    if (buttonListEntry == null || buttonListEntry.indexOf(buttonId) == -1) return;

    updateButtonStates(gamepad, buttonId, true);

    if (getInputByButton(gamepad, buttonId)?.justPressed ?? false)
    {
      onInputPressed.dispatch({
        noteDirection: getDirectionForButton(gamepad, buttonId),
        timestamp: timestamp,
        keyCode: getButtonKeyCode(gamepad.id, buttonId)
      });
      _dirPressTimestamps.set(getDirectionForButton(gamepad, buttonId), timestamp);
    }
  }

  function handleButtonUp(gamepad:FlxGamepad, button:LimeGamepadButton, timestamp:Int64):Void
  {
    var buttonId:FlxGamepadInputID = FlxGamepadUtil.getInputID(gamepad, button);

    var buttonListEntry = _buttonList.get(gamepad.id);
    if (buttonListEntry == null || buttonListEntry.indexOf(buttonId) == -1) return;

    updateButtonStates(gamepad, buttonId, false);

    if (getInputByButton(gamepad, buttonId)?.justReleased ?? false)
    {
      onInputReleased.dispatch({
        noteDirection: getDirectionForButton(gamepad, buttonId),
        timestamp: timestamp,
        keyCode: getButtonKeyCode(gamepad.id, buttonId)
      });
      _dirReleaseTimestamps.set(getDirectionForButton(gamepad, buttonId), timestamp);
    }
  }

  static final LEFT_STICK_BUTTONS:Array<FlxGamepadInputID> = [
    LEFT_STICK_DIGITAL_LEFT,
    LEFT_STICK_DIGITAL_DOWN,
    LEFT_STICK_DIGITAL_UP,
    LEFT_STICK_DIGITAL_RIGHT
  ];

  static final RIGHT_STICK_BUTTONS:Array<FlxGamepadInputID> = [
    RIGHT_STICK_DIGITAL_LEFT,
    RIGHT_STICK_DIGITAL_DOWN,
    RIGHT_STICK_DIGITAL_UP,
    RIGHT_STICK_DIGITAL_RIGHT
  ];

  var _sticks:Map<Int, Array<AnalogStick>> = [];

  #if FEATURE_BLUETOOTH
  final _links:Map<Int, extension.bluetooth.InputLink> = [];
  #end

  /**
   * The left (0) and right (1) sticks of a gamepad, made with the dead zone and diagonals from the preferences.
   */
  public function getSticks(gamepadId:Int):Array<AnalogStick>
  {
    var sticks:Null<Array<AnalogStick>> = _sticks.get(gamepadId);
    if (sticks == null)
    {
      sticks = [new AnalogStick(), new AnalogStick()];
      _sticks.set(gamepadId, sticks);
    }
    final deadZone:Float = Preferences.stickDeadZone / 100;
    final diagonals:Bool = Preferences.stickDiagonals;
    for (stick in sticks)
    {
      stick.deadZone = deadZone;
      stick.diagonals = diagonals;
    }
    return sticks;
  }

  function handleAxisMove(gamepad:FlxGamepad, axis:LimeGamepadAxis, value:Float, timestamp:Int64):Void
  {
    #if FEATURE_BLUETOOTH
    _links.get(gamepad.id)?.reportPrecise(timestamp);
    #end
    switch (axis)
    {
      case TRIGGER_LEFT:
        updateAxisInput(gamepad, LEFT_TRIGGER, value, timestamp);
      case TRIGGER_RIGHT:
        updateAxisInput(gamepad, RIGHT_TRIGGER, value, timestamp);
      case LEFT_X:
        updateStick(gamepad, 0, getSticks(gamepad.id)[0].setX(value), timestamp);
      case LEFT_Y:
        updateStick(gamepad, 0, getSticks(gamepad.id)[0].setY(value), timestamp);
      case RIGHT_X:
        updateStick(gamepad, 1, getSticks(gamepad.id)[1].setX(value), timestamp);
      case RIGHT_Y:
        updateStick(gamepad, 1, getSticks(gamepad.id)[1].setY(value), timestamp);
      default:
    }
  }

  function updateStick(gamepad:FlxGamepad, index:Int, changed:Array<Int>, timestamp:Int64):Void
  {
    if (changed.length == 0) return;
    final stick:AnalogStick = getSticks(gamepad.id)[index];
    final buttons:Array<FlxGamepadInputID> = index == 0 ? LEFT_STICK_BUTTONS : RIGHT_STICK_BUTTONS;
    for (direction in changed)
    {
      if (!stick.pressed[direction]) setAxisButton(gamepad, buttons[direction], false, timestamp);
    }
    for (direction in changed)
    {
      if (stick.pressed[direction]) setAxisButton(gamepad, buttons[direction], true, timestamp);
    }
  }

  function updateAxisInput(gamepad:FlxGamepad, buttonId:FlxGamepadInputID, value:Float, timestamp:Int64):Void
  {
    final input:Null<FlxInput<FlxGamepadInputID>> = getButton(gamepad, buttonId);
    if (input == null) return;

    final pressThreshold:Float = Math.max(AXIS_PRESS_THRESHOLD, gamepad.deadZone);
    final releaseThreshold:Float = Math.min(AXIS_RELEASE_THRESHOLD, pressThreshold * 0.8);

    if (!input.pressed && value >= pressThreshold) setAxisButton(gamepad, buttonId, true, timestamp);
    else if (input.pressed && value < releaseThreshold) setAxisButton(gamepad, buttonId, false, timestamp);
  }

  function setAxisButton(gamepad:FlxGamepad, buttonId:FlxGamepadInputID, down:Bool, timestamp:Int64):Void
  {
    final buttonListEntry = _buttonList.get(gamepad.id);
    if (buttonListEntry == null || buttonListEntry.indexOf(buttonId) == -1) return;

    final input:Null<FlxInput<FlxGamepadInputID>> = getButton(gamepad, buttonId);
    if (input == null || input.pressed == down) return;

    if (down) input.press();
    else
      input.release();
    final event:PreciseInputEvent = {
      noteDirection: getDirectionForButton(gamepad, buttonId),
      timestamp: timestamp,
      keyCode: getButtonKeyCode(gamepad.id, buttonId)
    };
    if (down)
    {
      onInputPressed.dispatch(event);
      _dirPressTimestamps.set(event.noteDirection, timestamp);
    }
    else
    {
      onInputReleased.dispatch(event);
      _dirReleaseTimestamps.set(event.noteDirection, timestamp);
    }
  }

  static function convertKeyCode(input:KeyCode):FlxKey
  {
    @:privateAccess
    {
      return Keyboard.__convertKeyCode(input);
    }
  }

  function clearKeys():Void
  {
    _keyList.resize(0);
    _keyPressCodes.clear();
    _keyListArray = [];
    _keyListMap.clear();
    _keyListDir.clear();
  }

  function clearButtons():Void
  {
    _buttonListArray = [];
    _buttonListDir.clear();
    _buttonList.clear();
    _buttonListMap.clear();

    for (gamepad in _deviceBinds.keys())
    {
      var callbacks = _deviceBinds.get(gamepad);
      var limeGamepad = FlxGamepadUtil.getLimeGamepad(gamepad);
      limeGamepad.onButtonDownPrecise.remove(callbacks.onButtonDown);
      limeGamepad.onButtonUpPrecise.remove(callbacks.onButtonUp);
      limeGamepad.onAxisMovePrecise.remove(callbacks.onAxisMove);
    }
    _deviceBinds.clear();
  }

  override public function destroy():Void
  {
    // Keyboard
    FlxG.stage.application.window.onKeyDownPrecise.remove(handleKeyDown);
    FlxG.stage.application.window.onKeyUpPrecise.remove(handleKeyUp);
    FlxG.signals.focusLost.remove(releaseAll);

    clearKeys();
    clearButtons();
  }
}

class PreciseInputList extends FlxKeyList
{
  var _preciseInputManager:PreciseInputManager;

  public function new(state:FlxInputState,
    preciseInputManager:FlxKeyManager<Dynamic, Dynamic>)
  {
    super(state, preciseInputManager);

    _preciseInputManager = cast preciseInputManager;
  }

  static function getKeysForDir(noteDir:NoteDirection):Array<FlxKey>
  {
    return PreciseInputManager.getKeysForDirection(PlayerSettings.player1.controls, noteDir);
  }

  function isKeyValid(key:FlxKey):Bool
  {
    @:privateAccess
    {
      return _preciseInputManager._keyListMap.exists(key);
    }
  }

  public function checkFlxKey(key:FlxKey):Bool
  {
    if (isKeyValid(key)) return check(cast key);
    return false;
  }

  public function checkDir(noteDir:NoteDirection):Bool
  {
    for (key in getKeysForDir(noteDir))
    {
      if (check(_preciseInputManager.getInputByKey(key)?.ID)) return true;
    }
    return false;
  }

  public var NOTE_LEFT(get, never):Bool;

  function get_NOTE_LEFT():Bool return checkDir(NoteDirection.LEFT);

  public var NOTE_DOWN(get, never):Bool;

  function get_NOTE_DOWN():Bool return checkDir(NoteDirection.DOWN);

  public var NOTE_UP(get, never):Bool;

  function get_NOTE_UP():Bool return checkDir(NoteDirection.UP);

  public var NOTE_RIGHT(get, never):Bool;

  function get_NOTE_RIGHT():Bool return checkDir(NoteDirection.RIGHT);
}

typedef PreciseInputEvent =
{
  /**
   * The direction of the input.
   */
  noteDirection:NoteDirection,

  /**
   * The timestamp of the input. Measured in nanoseconds.
   */
  timestamp:Int64,

  /**
   * The key that was used for the input.
   * Used to distinguish between multiple inputs for the same direction.
   */
  keyCode:Int,

  /**
   * The current position of the Conductor for this event.
   * Used to help calculate the note timing for the exact time.
   */
  ?position:Float,
};
