package funkin.ui.debug.stats;

import flixel.FlxG;
import flixel.input.FlxInput.FlxInputState;
import flixel.input.actions.FlxActionInput;
import flixel.input.gamepad.FlxGamepad;

/**
 * Watches the keyboard, gamepads and the menu actions, for the Input mode of the debug display.
 * It keeps a short log of what was pressed and which input made ACCEPT, BACK and the menu directions fire.
 */
@:access(flixel.input.gamepad.FlxGamepad)
class InputMonitor
{
  static final LOG_SIZE:Int = 7;

  static final WATCHED:Array<String> = ['accept', 'back', 'ui_up', 'ui_down', 'ui_left', 'ui_right', 'pause'];

  static final log:Array<String> = [];

  static var running:Bool = false;

  static var frame:Int = 0;

  public static function start():Void
  {
    if (running) return;
    running = true;
    FlxG.signals.postUpdate.add(sample);
  }

  public static function stop():Void
  {
    if (!running) return;
    running = false;
    FlxG.signals.postUpdate.remove(sample);
  }

  static function push(line:String):Void
  {
    log.push('$frame $line');
    while (log.length > LOG_SIZE) log.shift();
  }

  static function sample():Void
  {
    frame++;
    #if !FLX_NO_KEYBOARD
    for (key in FlxG.keys.getIsDown())
    {
      if (key.justPressed) push('KEY ${key.ID.toString()} (${(cast key.ID : Int)})');
    }
    #end
    for (gamepad in FlxG.gamepads.getConnectedGamepads())
    {
      for (raw in 0...gamepad.buttons.length)
      {
        final button = gamepad.buttons[raw];
        if (button != null && button.justPressed) push('PAD raw $raw ${gamepad.mapping.getID(raw).toString()}');
      }
    }
    final controls = PlayerSettings.player1?.controls;
    if (controls == null) return;
    for (name in WATCHED)
    {
      final action = @:privateAccess controls.byName.get(name);
      if (action == null || !action.check()) continue;
      push('${name.toUpperCase()} < ${sources(action.inputs)}');
    }
  }

  static function sources(inputs:Array<FlxActionInput>):String
  {
    final found:Array<String> = [];
    for (input in inputs)
    {
      if (input == null || input.destroyed || input.trigger != JUST_PRESSED) continue;
      if (!input.check(null)) continue;
      found.push('${input.device} ${describe(input)}');
    }
    return found.length > 0 ? found.join(', ') : '?';
  }

  static function describe(input:FlxActionInput):String
  {
    return switch (input.device)
    {
      case KEYBOARD: (cast input.inputID : flixel.input.keyboard.FlxKey).toString();
      case GAMEPAD: (cast input.inputID : flixel.input.gamepad.FlxGamepadInputID).toString();
      default: Std.string(input.inputID);
    }
  }

  public static function lines():Array<String>
  {
    final result:Array<String> = [];
    result.push('DEVICE: ${flixel.input.FlxInputDevices.last}');
    final gamepads:Array<FlxGamepad> = FlxG.gamepads.getConnectedGamepads();
    if (gamepads.length == 0) result.push('PAD: none');
    for (pad in gamepads)
    {
      result.push('PAD ${pad.id}: ${pad.name ?? '?'} [${pad.model}]');
      final held:Array<String> = [];
      for (raw in 0...pad.buttons.length)
      {
        final button = pad.buttons[raw];
        if (button != null && button.pressed) held.push('$raw');
      }
      result.push('HELD: ' + (held.length > 0 ? held.join(' ') : '-'));
      result.push('AXES: ' + [for (axis in 0...6) Std.string(Math.round(pad.getAxisValue(axis) * 100) / 100)].join(' '));
    }
    #if !FLX_NO_KEYBOARD
    final keys:Array<String> = [for (key in FlxG.keys.getIsDown()) key.ID.toString()];
    result.push('KEYS: ' + (keys.length > 0 ? keys.join(' ') : '-'));
    #end
    for (line in log) result.push(line);
    return result;
  }
}
