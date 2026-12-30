package funkin.ui.debug.script;

#if FEATURE_HAXEUI
import flixel.FlxCamera;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.FlxBasic;
import flixel.math.FlxPoint;
import flixel.util.FlxColor;
import funkin.ui.debug.script.ScriptCompletion.ScriptSuggestion;
import funkin.ui.debug.script.ScriptCompletion.SuggestionList;
import funkin.ui.haxeui.HaxeUITouch;

class ScriptSuggestionBox extends FlxTypedGroup<FlxBasic>
{
  static final COLORS:Array<FlxColor> = [0xFF9AA3B2, 0xFF7FA7F2, 0xFFE9D98A, 0xFFF0A36B, 0xFF55D1B2, 0xFF8FD3F4, 0xFFA8D58B];

  static final LETTERS:Array<String> = ['w', 'k', 'f', 'c', 't', 'm', '"'];

  static inline final MAX_ROWS:Int = 8;

  static inline final MIN_WIDTH:Float = 230;

  static inline final MAX_WIDTH:Float = 560;

  static inline final TEXT_SIZE:Int = 14;

  public var list(default, null):Null<SuggestionList> = null;

  public var index(default, null):Int = 0;

  public var opened(get, never):Bool;

  public var onPick:Null<ScriptSuggestion->Void> = null;

  var x:Float = 0;

  var y:Float = 0;

  var width:Float = MIN_WIDTH;

  var top:Int = 0;

  var dragging:Bool = false;

  var dragY:Float = 0;

  var dragTop:Int = 0;

  var moved:Bool = false;

  var hint:Null<{name:String, args:Array<String>, argument:Int}> = null;

  var hintX:Float = 0;

  var hintY:Float = 0;

  final camera2:FlxCamera;

  final canvas:EditorCanvas = new EditorCanvas();

  final labels:EditorLabels = new EditorLabels();

  final point:FlxPoint = FlxPoint.get();

  public function new(camera:FlxCamera)
  {
    super();
    camera2 = camera;
    canvas.cameras = labels.cameras = [camera];
    add(canvas);
    add(labels);
  }

  inline function get_opened():Bool
  {
    return list != null;
  }

  static function rowHeight():Float
  {
    return HaxeUITouch.touchSized ? 34 : 22;
  }

  function rows():Int
  {
    return list == null ? 0 : Std.int(Math.min(MAX_ROWS, list.items.length));
  }

  public function open(suggestions:SuggestionList, left:Float, below:Float, above:Float, limit:Float):Void
  {
    list = suggestions;
    index = 0;
    top = 0;
    dragging = false;
    var widest:Float = MIN_WIDTH;
    for (item in suggestions.items)
      widest = Math.max(widest, (item.text.length + item.detail.length) * 7.2 + 56);
    width = Math.min(MAX_WIDTH, widest);
    final height:Float = rows() * rowHeight() + 6;
    x = Math.max(4, Math.min(left, FlxG.width - width - 4));
    y = below + height <= limit ? below + 2 : Math.max(4, above - height - 2);
  }

  public function close():Void
  {
    list = null;
    dragging = false;
  }

  public function showHint(value:Null<{name:String, args:Array<String>, argument:Int}>, left:Float, above:Float):Void
  {
    hint = value;
    hintX = left;
    hintY = above;
  }

  public function current():Null<ScriptSuggestion>
  {
    return list == null ? null : list.items[index];
  }

  public function move(direction:Int):Void
  {
    if (list == null) return;
    final count:Int = list.items.length;
    index = (index + direction + count) % count;
    if (index < top) top = index;
    if (index >= top + rows()) top = index - rows() + 1;
  }

  public function covers(px:Float, py:Float):Bool
  {
    return list != null && px >= x && py >= y && px < x + width && py < y + rows() * rowHeight() + 6;
  }

  function updatePointer():Void
  {
    if (list == null) return;
    #if FLX_MOUSE
    final pointer = FlxG.mouse;
    pointer.getViewPosition(camera2, point);
    final inside:Bool = covers(point.x, point.y);
    if (inside && pointer.wheel != 0) scrollTo(top - pointer.wheel);
    if (inside && pointer.justPressed)
    {
      dragging = true;
      moved = false;
      dragY = point.y;
      dragTop = top;
    }
    if (dragging)
    {
      if (Math.abs(point.y - dragY) > 10) moved = true;
      if (moved) scrollTo(dragTop - Math.round((point.y - dragY) / rowHeight()));
      if (pointer.justReleased)
      {
        dragging = false;
        if (!moved && inside)
        {
          index = Std.int(Math.max(0, Math.min(list.items.length - 1, top + Std.int((point.y - y - 3) / rowHeight()))));
          if (onPick != null) onPick(list.items[index]);
        }
      }
    }
    #end
  }

  function scrollTo(value:Int):Void
  {
    if (list == null) return;
    top = Std.int(Math.max(0, Math.min(list.items.length - rows(), value)));
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    updatePointer();
    canvas.begin();
    labels.begin();
    if (hint != null && !(opened && y < hintY)) drawHint();
    if (list != null) drawList();
  }

  function drawHint():Void
  {
    if (hint == null) return;
    final parts:Array<{text:String, active:Bool}> = [{text: hint.name + '(', active: false}];
    for (i => argument in hint.args)
      parts.push({text: argument + (i < hint.args.length - 1 ? ', ' : ''), active: i == hint.argument});
    parts.push({text: ')', active: false});
    var total:Float = 16;
    for (part in parts) total += labels.measure(part.text, TEXT_SIZE);
    final left:Float = Math.max(4, Math.min(hintX, FlxG.width - total - 4));
    final above:Float = hintY - 26;
    canvas.rect(left, above, total, 24, 0xF02A303D);
    canvas.frame(left, above, total, 24, 1, 0xFF4A5468);
    var at:Float = left + 8;
    for (part in parts)
    {
      labels.put(part.text, at, above + 4, part.active ? 0xFFF0A36B : 0xFFB8C0D0, TEXT_SIZE);
      at += labels.measure(part.text, TEXT_SIZE);
    }
  }

  function drawList():Void
  {
    if (list == null) return;
    final tall:Float = rowHeight();
    final height:Float = rows() * tall + 6;
    canvas.rect(x, y, width, height, 0xFF1D212A);
    canvas.frame(x, y, width, height, 1, 0xFF4A5468);
    for (row in 0...rows())
    {
      final at:Int = top + row;
      final item:ScriptSuggestion = list.items[at];
      final rowY:Float = y + 3 + row * tall;
      final textY:Float = rowY + (tall - 17) / 2;
      if (at == index) canvas.rect(x + 2, rowY, width - 4, tall, 0xFF35507F);
      labels.put(LETTERS[item.kind], x + 13, textY, COLORS[item.kind], TEXT_SIZE, 0.5);
      final nameWidth:Float = Math.min(labels.measure(item.text, TEXT_SIZE), width - 40);
      labels.putFitted(item.text, x + 26, textY, width - 36, FlxColor.WHITE, TEXT_SIZE);
      final free:Float = width - 36 - nameWidth - 12;
      if (item.detail.length > 0 && free > 40) labels.putFitted(item.detail, x + 26 + nameWidth + 8, textY + 1, free, 0xFF8892A6, 13);
    }
    if (list.items.length > rows())
    {
      final bar:Float = Math.max(14, height * rows() / list.items.length);
      canvas.rect(x + width - 5, y + (height - bar) * top / (list.items.length - rows()), 3, bar, 0xFF5B6780);
    }
  }

  override public function destroy():Void
  {
    point.put();
    super.destroy();
  }
}
#end
