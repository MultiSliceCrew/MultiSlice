package funkin.util.logging;

import flixel.FlxState;
import flixel.text.FlxText;
import flixel.util.FlxColor;

class SafeModeState extends FlxState
{
  public static var isOpen(default, null):Bool = false;

  final reason:String;
  final stateName:String;
  var title:Null<FlxText> = null;
  var options:Array<FlxText> = [];
  var selected:Int = 0;
  var actions:Array<Void->Void> = [];
  var labels:Array<String> = [];

  public function new(reason:String, stateName:String)
  {
    super();
    this.reason = reason;
    this.stateName = stateName;
  }

  override public function create():Void
  {
    super.create();
    isOpen = true;
    bgColor = 0xFF16161C;

    try
    {
      FlxG.sound.music?.stop();
      FlxG.cameras.reset();
      FlxG.mouse.visible = true;
    }
    catch (e:Dynamic) {}

    final width:Int = FlxG.width - 160;
    final heading:FlxText = new FlxText(80, 60, width, 'Safe Mode', 48);
    heading.color = 0xFFFF6B6B;
    add(heading);
    title = heading;

    final info:FlxText = new FlxText(80, 130, width,
      'The game hit several errors in a row in ${short(stateName)} and stopped them before it could close.\n'
      + 'A log was saved in the logs folder. Pick what to do next:', 20);
    add(info);

    final details:FlxText = new FlxText(80, 210, width, shorten(reason), 14);
    details.color = 0xFFAAAAAA;
    add(details);

    addOption('Go back to the title screen', () -> restart(false));
    addOption('Disable every mod and restart', () -> restart(true));
    addOption('Close the game', () -> lime.system.System.exit(0));
    refreshOptions();
  }

  function addOption(text:String, action:Void->Void):Void
  {
    final item:FlxText = new FlxText(80, FlxG.height - 220 + options.length * 50, FlxG.width - 160, text, 28);
    options.push(item);
    actions.push(action);
    labels.push(text);
    add(item);
  }

  function refreshOptions():Void
  {
    for (index => item in options)
    {
      item.color = index == selected ? FlxColor.YELLOW : FlxColor.WHITE;
      item.text = (index == selected ? '> ' : '  ') + labels[index];
    }
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (FlxG.keys.justPressed.UP || FlxG.keys.justPressed.W) move(-1);
    if (FlxG.keys.justPressed.DOWN || FlxG.keys.justPressed.S) move(1);
    if (FlxG.keys.justPressed.ENTER || FlxG.keys.justPressed.SPACE) choose(selected);

    if (FlxG.mouse.justPressed) pick(FlxG.mouse.screenX, FlxG.mouse.screenY);
    #if FLX_TOUCH
    for (touch in FlxG.touches.justStarted())
      pick(touch.screenX, touch.screenY);
    #end
  }

  function pick(x:Float, y:Float):Void
  {
    for (index => item in options)
    {
      if (x >= item.x && x <= item.x + item.width && y >= item.y && y <= item.y + item.height)
      {
        selected = index;
        refreshOptions();
        choose(index);
        return;
      }
    }
  }

  function move(direction:Int):Void
  {
    selected = (selected + direction + options.length) % options.length;
    refreshOptions();
  }

  function choose(index:Int):Void
  {
    final action:Null<Void->Void> = actions[index];
    if (action != null) action();
  }

  function restart(disableMods:Bool):Void
  {
    if (disableMods)
    {
      try
      {
        funkin.modding.PolymodHandler.enabledModIds = [];
      }
      catch (e:Dynamic) {}
    }
    isOpen = false;
    AntiCrash.resetErrors();
    FlxG.switchState(() -> new funkin.InitState());
  }

  static function short(name:String):String
  {
    final index:Int = name.lastIndexOf('.');
    return index >= 0 ? name.substr(index + 1) : name;
  }

  static function shorten(text:String):String
  {
    final lines:Array<String> = text.split('\n');
    return lines.slice(0, 8).join('\n');
  }
}
