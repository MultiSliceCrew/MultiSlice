package funkin.ui.debug.menu;

#if FEATURE_HAXEUI
import flixel.FlxCamera;
import flixel.group.FlxGroup;
import flixel.util.FlxColor;
import funkin.data.menu.MenuData;

class MenuIntroStrip extends FlxGroup
{
  public static inline final HEIGHT:Float = 84;

  static inline final HEADER:Float = 20;

  static inline final MIN_BEATS:Int = 16;

  static final COLORS:Map<String, FlxColor> = [
    'create' => 0xFF5C9DFF, 'add' => 0xFF3FD0B4, 'clear' => 0xFF8D97AD, 'newgrounds' => 0xFFFFA94D, 'hideNewgrounds' => 0xFFB07840, 'skip' => 0xFFFF6B8A
  ];

  final editor:MenuEditorState;
  final canvas:EditorCanvas = new EditorCanvas();
  final labels:EditorLabels = new EditorLabels();
  var x:Float = 0;
  var y:Float = 0;
  var width:Float = 100;
  var dragged:Null<Dynamic> = null;
  var pressing:Bool = false;
  var moved:Bool = false;
  var lastTap:Float = -1;

  public function new(editor:MenuEditorState, camera:FlxCamera)
  {
    super();
    this.editor = editor;
    canvas.cameras = [camera];
    labels.cameras = [camera];
    add(canvas);
    add(labels);
  }

  public function setArea(left:Float, top:Float, areaWidth:Float):Void
  {
    x = left;
    y = top;
    width = areaWidth;
  }

  public static function beats(steps:Array<Dynamic>):Int
  {
    var last:Float = MIN_BEATS;
    for (step in steps) last = Math.max(last, MenuData.float(step, 'beat', 0) + 1);
    return Std.int(last);
  }

  var beatCount(get, never):Int;

  inline function get_beatCount():Int return beats(editor.steps());

  function beatAt(px:Float):Int
  {
    return Std.int(Math.max(1, Math.min(beatCount, Math.floor((px - x) / (width / beatCount)) + 1)));
  }

  function stepAt(px:Float, py:Float):Null<Dynamic>
  {
    final row:Int = Math.floor((py - y - HEADER) / rowHeight(beatAt(px)));
    return row < 0 ? null : editor.stepsAt(beatAt(px))[row];
  }

  function rowHeight(beat:Int):Float
  {
    return Math.min(26, (HEIGHT - HEADER - 4) / Math.max(1, editor.stepsAt(beat).length));
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (!visible) return;
    handleMouse();
    paint();
  }

  function handleMouse():Void
  {
    final px:Float = FlxG.mouse.gameX;
    final py:Float = FlxG.mouse.gameY;
    if (!pressing)
    {
      if (!FlxG.mouse.justPressed || px < x || px >= x + width || py < y || py >= y + HEIGHT || !editor.canUsePreview(px, py)) return;
      pressing = true;
      moved = false;
      dragged = stepAt(px, py);
      editor.showBeat(beatAt(px));
      return;
    }
    if (FlxG.mouse.pressed)
    {
      final beat:Int = beatAt(px);
      if (beat == editor.introBeat) return;
      final step:Null<Dynamic> = dragged;
      if (step != null)
      {
        moved = true;
        editor.change('beat', () -> step.beat = beat, true);
      }
      editor.showBeat(beat);
      return;
    }
    pressing = false;
    if (moved)
    {
      editor.finishDrag();
      return;
    }
    final now:Float = haxe.Timer.stamp();
    if (now - lastTap < 0.35 && dragged == null) editor.addStep('add');
    lastTap = now;
  }

  function paint():Void
  {
    canvas.begin();
    labels.begin();
    final total:Int = beatCount;
    final cell:Float = width / total;
    canvas.rect(x, y, width, HEIGHT, 0xFF14171E);
    canvas.rect(x, y, width, HEADER, 0xFF191D26);
    var ended:Bool = false;
    for (index in 0...total)
    {
      final beat:Int = index + 1;
      final left:Float = x + index * cell;
      if (beat == editor.introBeat) canvas.rect(left, y, cell, HEIGHT, 0x40FFC94D);
      if (ended) canvas.rect(left, y + HEADER, cell, HEIGHT - HEADER, 0x66000000);
      canvas.rect(left, y, 1, HEIGHT, (index % 4 == 0) ? 0xFF3A4252 : 0xFF262C38);
      labels.put('$beat', left + cell / 2, y + 4, beat == editor.introBeat ? 0xFFFFC94D : 0xFF8D97AD, 12, 0.5);
      final steps:Array<Dynamic> = editor.stepsAt(beat);
      final row:Float = rowHeight(beat);
      for (line => step in steps)
      {
        final action:String = MenuData.string(step, 'action', 'add');
        final color:FlxColor = COLORS.get(action) ?? 0xFFA7B0C2;
        final top:Float = y + HEADER + 2 + line * row;
        canvas.rect(left + 2, top, cell - 4, row - 2, color.withAlpha(step == dragged && pressing ? 190 : 110));
        canvas.rect(left + 2, top, 3, row - 2, color);
        final words:String = MenuData.strings(step, 'text').join(' ');
        labels.putFitted(words.length > 0 ? words : MenuParts.introName(action), left + 8, top + (row - 2) / 2 - 8, cell - 12, FlxColor.WHITE, 12);
        if (action == 'skip') ended = true;
      }
    }
  }
}
#end
