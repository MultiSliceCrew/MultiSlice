package funkin.ui.debug.modchart;

#if FEATURE_HAXEUI
import flixel.FlxCamera;
import flixel.group.FlxGroup;
import flixel.util.FlxColor;
import funkin.data.song.SongData.SongNoteData;
import funkin.play.modchart.ModchartData;
import funkin.play.modchart.ModchartData.ModchartEventData;
import funkin.play.modchart.ModchartEase;
import funkin.play.modchart.ModchartTimeline;

private typedef TimelineRow =
{
  modifier:String,
  y:Float,
  height:Float,
  split:Bool,
  open:Bool,
  events:Array<ModchartEventData>,
  curves:Array<Null<Array<CurvePart>>>
}

private typedef CurvePart =
{
  event:ModchartEventData,
  from:Float,
  to:Float
}

private typedef PlacedBlock =
{
  event:ModchartEventData,
  x:Float,
  y:Float,
  width:Float,
  height:Float
}

private typedef PlacedPoint =
{
  event:ModchartEventData,
  x:Float,
  y:Float
}

private typedef NoteMark =
{
  beat:Float,
  end:Float,
  lane:Int
}

private enum abstract TimelineDrag(Int)
{
  var NOTHING;
  var PRESSED;
  var SCRUB;
  var OVERVIEW;
  var PAN;
  var MOVE;
  var STRETCH;
  var VALUE;
  var BOX;
}

/**
 * The timeline of the Modchart Editor: the whole song at the top, its notes, and one row per effect. The row of the selected
 * event opens to show how the value changes, with points that can be dragged.
 */
class ModchartTimelineView extends FlxGroup
{
  static inline final OVERVIEW_HEIGHT:Float = 16;
  static inline final RULER_HEIGHT:Float = 20;
  static inline final NOTES_HEIGHT:Float = 22;
  static inline final BLOCK_HEIGHT:Float = #if FEATURE_TOUCH_CONTROLS 26 #else 22 #end;
  static inline final GRAPH_HEIGHT:Float = #if FEATURE_TOUCH_CONTROLS 84 #else 76 #end;
  static inline final ROW_GAP:Float = 4;
  static inline final HEADER_HEIGHT:Float = OVERVIEW_HEIGHT + RULER_HEIGHT + NOTES_HEIGHT;
  static inline final EDGE:Float = #if FEATURE_TOUCH_CONTROLS 20 #else 8 #end;
  static inline final POINT_REACH:Float = #if FEATURE_TOUCH_CONTROLS 26 #else 10 #end;
  static inline final SLOP:Float = #if FEATURE_TOUCH_CONTROLS 10 #else 4 #end;
  static inline final LONG_PRESS:Float = 0.45;
  static inline final MIN_BEATS:Float = 2;
  static inline final MAX_BEATS:Float = 256;

  public static final PLAYER_COLOR:FlxColor = 0xFF4FC3F7;
  public static final OPPONENT_COLOR:FlxColor = 0xFFFF6B6B;
  public static final BOTH_COLOR:FlxColor = 0xFFB98CFF;

  static final BACKGROUND:FlxColor = 0xFF14171E;
  static final LABEL_BACKGROUND:FlxColor = 0xFF1C2029;
  static final HEADER_BACKGROUND:FlxColor = 0xFF191D26;
  static final ROW_COLOR:FlxColor = 0xFF1A1E27;
  static final OPEN_COLOR:FlxColor = 0xFF20252F;
  static final BAR_LINE:FlxColor = 0xFF3A4252;
  static final BEAT_LINE:FlxColor = 0xFF262C38;
  static final TEXT:FlxColor = 0xFFE8ECF6;
  static final DIM:FlxColor = 0xFF8D97AD;
  static final PLAYHEAD:FlxColor = 0xFFFFC94D;
  static final SELECTED:FlxColor = 0xFFFFFFFF;

  static final LANE_COLORS:Array<FlxColor> = [0xFFC24B99, 0xFF00FFFF, 0xFF12FA05, 0xFFF9393F];

  static final CATEGORY_COLORS:Map<String, FlxColor> = [
    'Move' => 0xFF5C9DFF, 'Scroll' => 0xFF3FD0B4, 'Look' => 0xFFC58BFF, 'Waves' => 0xFFFFA94D, 'Notes' => 0xFFFF7EB6, 'Custom' => 0xFFA7B0C2
  ];

  public static final LABEL_WIDTH:Float = #if FEATURE_TOUCH_CONTROLS 176 #else 164 #end;

  public var x:Float = 0;
  public var y:Float = 0;
  public var width:Float = 1280;
  public var height:Float = 220;

  /**
   * How many beats fit in the view.
   */
  public var beatsVisible(default, set):Float = 16;

  function set_beatsVisible(value:Float):Float
  {
    return beatsVisible = Math.max(MIN_BEATS, Math.min(MAX_BEATS, value));
  }

  public var viewStart:Float = 0;

  /**
   * Whether the view moves with the song.
   */
  public var follow:Bool = true;

  /**
   * Whether the row of the selected event shows the value over time.
   */
  public var showGraph(default, set):Bool = true;

  function set_showGraph(value:Bool):Bool
  {
    showGraph = value;
    version = -1;
    return value;
  }

  final editor:ModchartEditorState;
  final canvas:EditorCanvas = new EditorCanvas();
  final labels:EditorLabels = new EditorLabels();
  final rows:Array<TimelineRow> = [];
  final blocks:Array<PlacedBlock> = [];
  final points:Array<PlacedPoint> = [];
  final marks:Array<Array<NoteMark>> = [[], []];

  var version:Int = -1;
  var openRow:String = '';
  var rowsHeight:Float = 0;
  var scrollY:Float = 0;

  var graphLow:Float = 0;
  var graphHigh:Float = 1;
  var graphTop:Float = 0;
  var graphBottom:Float = 0;

  var drag:TimelineDrag = NOTHING;
  var pressX:Float = 0;
  var pressY:Float = 0;
  var lastX:Float = 0;
  var lastY:Float = 0;
  var pressTime:Float = 0;
  var pressBeat:Float = 0;
  var pressed:Null<ModchartEventData> = null;
  var wasSelected:Bool = false;
  var additive:Bool = false;
  var changed:Bool = false;
  var startBeats:Array<Float> = [];
  var startEnd:Float = 0;
  var startValues:Array<Float> = [];
  var frozenLow:Float = 0;
  var frozenHigh:Float = 1;
  var hoverX:Float = -1;
  var hoverY:Float = -1;
  var pinching:Bool = false;
  var lastTap:Float = -1;

  public function new(editor:ModchartEditorState, camera:FlxCamera)
  {
    super();
    this.editor = editor;
    canvas.cameras = [camera];
    labels.cameras = [camera];
    add(canvas);
    add(labels);
  }

  public static function colorOf(modifier:String):FlxColor
  {
    for (category in ModchartData.CATEGORIES)
      if (category.modifiers.contains(modifier)) return CATEGORY_COLORS.get(category.name) ?? TEXT;
    return CATEGORY_COLORS.get('Custom') ?? TEXT;
  }

  public static function categoryColor(name:String):FlxColor
  {
    return CATEGORY_COLORS.get(name) ?? TEXT;
  }

  public static function targetColor(target:String):FlxColor
  {
    return switch (target)
    {
      case 'opponent': OPPONENT_COLOR;
      case 'both': BOTH_COLOR;
      default: PLAYER_COLOR;
    }
  }

  public function setNotes(opponent:Array<SongNoteData>, player:Array<SongNoteData>):Void
  {
    for (side => notes in [opponent, player])
    {
      marks[side] = [
        for (note in notes)
          {
            beat: editor.beatOf(note.time),
            end: editor.beatOf(note.time + note.length),
            lane: note.getDirection() % 4
          }
      ];
      marks[side].sort((a, b) -> a.beat < b.beat ? -1 : (a.beat > b.beat ? 1 : 0));
    }
  }

  var trackLeft(get, never):Float;

  inline function get_trackLeft():Float return x + LABEL_WIDTH;

  var trackWidth(get, never):Float;

  inline function get_trackWidth():Float return width - LABEL_WIDTH;

  public var pixelsPerBeat(get, never):Float;

  inline function get_pixelsPerBeat():Float return trackWidth / beatsVisible;

  var rowsTop(get, never):Float;

  inline function get_rowsTop():Float return y + HEADER_HEIGHT;

  public inline function xOf(beat:Float):Float return trackLeft + (beat - viewStart) * pixelsPerBeat;

  public inline function beatAt(px:Float):Float return viewStart + (px - trackLeft) / pixelsPerBeat;

  public function covers(px:Float, py:Float):Bool
  {
    return px >= x && px < x + width && py >= y && py < y + height;
  }

  /**
   * Changes the zoom, keeping a beat where it is.
   */
  public function zoomTo(beats:Float, ?around:Float):Void
  {
    final beat:Float = around ?? editor.currentBeat();
    final share:Float = (beat - viewStart) / beatsVisible;
    beatsVisible = beats;
    viewStart = beat - share * beatsVisible;
    limitView();
  }

  public function show(event:ModchartEventData):Void
  {
    if (event.beat < viewStart || event.beat > viewStart + beatsVisible * 0.95) viewStart = event.beat - beatsVisible * 0.3;
    limitView();
    refreshRows();
    for (row in rows)
    {
      if (row.modifier != event.modifier) continue;
      final room:Float = height - HEADER_HEIGHT;
      if (row.y < scrollY) scrollY = row.y;
      else if (row.y + row.height > scrollY + room) scrollY = Math.min(row.y, row.y + row.height - room);
    }
    limitScroll();
  }

  function limitView():Void
  {
    final last:Float = editor.lengthInBeats();
    viewStart = Math.max(-beatsVisible * 0.05, Math.min(viewStart, Math.max(0, last - beatsVisible * 0.4)));
  }

  function limitScroll():Void
  {
    scrollY = Math.max(0, Math.min(scrollY, rowsHeight - (height - HEADER_HEIGHT)));
  }

  function refreshRows():Void
  {
    final opened:String = showGraph && editor.current != null ? editor.current.modifier : '';
    if (version == editor.version && openRow == opened) return;
    version = editor.version;
    openRow = opened;
    rows.resize(0);
    final byName:Map<String, TimelineRow> = [];
    for (event in editor.data.events)
    {
      var row:Null<TimelineRow> = byName.get(event.modifier);
      if (row == null)
      {
        row = {
          modifier: event.modifier,
          y: 0,
          height: 0,
          split: false,
          open: event.modifier == opened,
          events: [],
          curves: [null, null]
        };
        byName.set(event.modifier, row);
        rows.push(row);
      }
      row.events.push(event);
    }
    final order:Array<String> = [];
    for (category in ModchartData.CATEGORIES)
      for (modifier in category.modifiers)
        order.push(modifier);
    function place(name:String):Int
    {
      final index:Int = order.indexOf(name);
      return index < 0 ? order.length : index;
    }
    rows.sort((a, b) -> place(a.modifier) - place(b.modifier));
    var top:Float = ROW_GAP;
    for (row in rows)
    {
      var player:Bool = false;
      var opponent:Bool = false;
      for (event in row.events)
      {
        if (event.target == 'opponent') opponent = true;
        else if (event.target != 'both') player = true;
      }
      row.split = player && opponent;
      row.y = top;
      row.height = BLOCK_HEIGHT * (row.split ? 2 : 1) + 4 + (row.open ? GRAPH_HEIGHT : 0);
      if (row.open)
      {
        for (side in 0...2) row.curves[side] = curveOf(row, side);
      }
      top += row.height + ROW_GAP;
    }
    rowsHeight = top;
    limitScroll();
  }

  /**
   * Finds what value each event of a side starts and ends with, in its first lane.
   */
  function curveOf(row:TimelineRow, side:Int):Null<Array<CurvePart>>
  {
    final wanted:Int = editor.current != null && editor.current.lane >= 0 ? editor.current.lane : 0;
    final result:Array<CurvePart> = [];
    var value:Float = ModchartData.getDefaultValue(row.modifier);
    for (event in row.events)
    {
      if (!ModchartTimeline.getStrumIndices(event.target).contains(side)) continue;
      if (event.lane >= 0 && event.lane != wanted) continue;
      final before:Null<CurvePart> = result.length > 0 ? result[result.length - 1] : null;
      if (before != null) value = valueIn(before, event.beat);
      final to:Float = event.relative == true ? value + event.value : event.value;
      result.push({event: event, from: value, to: to});
      value = to;
    }
    return result.length > 0 ? result : null;
  }

  static function valueIn(part:CurvePart, beat:Float):Float
  {
    final event:ModchartEventData = part.event;
    if (event.duration <= 0 || beat >= event.beat + event.duration) return part.to;
    final progress:Float = Math.max(0, (beat - event.beat) / event.duration);
    return part.from + (part.to - part.from) * ModchartEase.get(event.ease)(progress);
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (!visible) return;
    refreshRows();
    final beat:Float = editor.currentBeat();
    if (follow && editor.playing)
    {
      if (beat > viewStart + beatsVisible * 0.55) viewStart = beat - beatsVisible * 0.55;
      else if (beat < viewStart) viewStart = beat - beatsVisible * 0.1;
      limitView();
    }
    if (editor.canUseTimeline()) handleInput(elapsed);
    paint();
  }

  /**
   * Keeps the playhead in the view after going to another moment.
   */
  public function reveal(beat:Float):Void
  {
    follow = true;
    if (drag != NOTHING) return;
    if (beat < viewStart || beat > viewStart + beatsVisible) viewStart = beat - beatsVisible * 0.3;
    limitView();
  }

  function rowAt(py:Float):Null<TimelineRow>
  {
    final local:Float = py - rowsTop + scrollY;
    for (row in rows)
      if (local >= row.y && local < row.y + row.height) return row;
    return null;
  }

  function blockAt(px:Float, py:Float):Null<PlacedBlock>
  {
    if (py < rowsTop) return null;
    var best:Null<PlacedBlock> = null;
    var bestScore:Int = -1;
    for (block in blocks)
    {
      if (py < block.y || py > block.y + block.height) continue;
      final reach:Float = Math.max(0, (#if FEATURE_TOUCH_CONTROLS 30 #else 14 #end - block.width) / 2);
      final after:Float = block.event.duration > 0 ? Math.max(reach, EDGE * 0.5) : reach;
      if (px < block.x - reach || px > block.x + block.width + after) continue;
      final inside:Bool = px >= block.x && px <= block.x + block.width;
      final score:Int = (inside ? 2 : 0) + (editor.selection.contains(block.event) ? 1 : 0);
      if (score < bestScore) continue;
      best = block;
      bestScore = score;
    }
    return best;
  }

  function pointAt(px:Float, py:Float):Null<PlacedPoint>
  {
    var best:Null<PlacedPoint> = null;
    var bestDistance:Float = POINT_REACH * POINT_REACH;
    for (point in points)
    {
      final distance:Float = (point.x - px) * (point.x - px) + (point.y - py) * (point.y - py);
      if (distance > bestDistance) continue;
      best = point;
      bestDistance = distance;
    }
    return best;
  }

  function handleInput(elapsed:Float):Void
  {
    final px:Float = FlxG.mouse.gameX;
    final py:Float = FlxG.mouse.gameY;
    hoverX = px;
    hoverY = py;
    if (handlePinch()) return;

    final free:Bool = drag == NOTHING && covers(px, py) && !editor.overUI(px, py);
    if (free) handleWheel(px);

    if (free && FlxG.mouse.justPressedRight)
    {
      final block:Null<PlacedBlock> = blockAt(px, py);
      openMenu(block?.event, px, py);
      return;
    }

    if (free && FlxG.mouse.justPressed) press(px, py);
    else if (drag != NOTHING && FlxG.mouse.pressed) move(px, py, elapsed);
    if (drag != NOTHING && !FlxG.mouse.pressed) release(px, py);
    lastX = px;
    lastY = py;
  }

  function handleWheel(px:Float):Void
  {
    #if FLX_MOUSE
    final wheel:Float = FlxG.mouse.wheel;
    if (wheel == 0) return;
    if (FlxG.keys.pressed.CONTROL) zoomTo(beatsVisible * (wheel > 0 ? 0.8 : 1.25), beatAt(px));
    else if (FlxG.keys.pressed.SHIFT || rowsHeight <= height - HEADER_HEIGHT)
    {
      viewStart -= (wheel > 0 ? 1 : -1) * beatsVisible * 0.12;
      follow = false;
      limitView();
    }
    else
    {
      scrollY -= (wheel > 0 ? 1 : -1) * 36;
      limitScroll();
    }
    #end
  }

  function press(px:Float, py:Float):Void
  {
    pressX = lastX = px;
    pressY = lastY = py;
    pressTime = 0;
    pressBeat = beatAt(px);
    changed = false;
    pressed = null;
    additive = editor.multiSelect || FlxG.keys.pressed.SHIFT || FlxG.keys.pressed.CONTROL;

    if (py < y + OVERVIEW_HEIGHT)
    {
      drag = OVERVIEW;
      dragOverview(px);
      return;
    }
    if (py < rowsTop)
    {
      if (px < trackLeft) return;
      drag = SCRUB;
      editor.startScrub();
      editor.scrubTo(editor.snapBeat(pressBeat));
      return;
    }
    if (px < trackLeft)
    {
      final row:Null<TimelineRow> = rowAt(py);
      drag = PRESSED;
      if (row != null) editor.chooseRow(row.modifier);
      return;
    }

    final block:Null<PlacedBlock> = blockAt(px, py);
    final point:Null<PlacedPoint> = block == null ? pointAt(px, py) : null;
    if (point != null)
    {
      if (!editor.selection.contains(point.event)) editor.select(point.event);
      pressed = point.event;
      frozenLow = graphLow;
      frozenHigh = graphHigh;
      startValues = [for (event in editor.selection) event.value];
      drag = VALUE;
      return;
    }

    drag = PRESSED;
    if (block == null) return;
    pressed = block.event;
    wasSelected = editor.selection.contains(block.event);
    if (additive)
    {
      editor.toggleSelected(block.event);
      if (!editor.selection.contains(block.event)) pressed = null;
      return;
    }
    final edge:Bool = block.event.duration > 0 && px > block.x + block.width - EDGE && px > block.x + block.width * 0.5;
    if (!wasSelected) editor.select(block.event);
    else
      editor.setCurrent(block.event);
    startBeats = [for (event in editor.selection) event.beat];
    startEnd = block.event.beat + block.event.duration;
    if (edge) drag = STRETCH;
  }

  function move(px:Float, py:Float, elapsed:Float):Void
  {
    final far:Bool = Math.abs(px - pressX) + Math.abs(py - pressY) > SLOP;
    switch (drag)
    {
      case PRESSED:
        pressTime += elapsed;
        if (far)
        {
          if (pressed != null) drag = MOVE;
          else if (pressX < trackLeft) drag = PAN;
          else
            drag = additive || !FlxG.onMobile ? BOX : PAN;
        }
        else if (FlxG.onMobile && pressTime > LONG_PRESS)
        {
          drag = NOTHING;
          funkin.util.system.HapticUtil.vibrate(0, 0.02, 0.5);
          openMenu(pressed, px, py);
        }
      case SCRUB:
        editor.scrubTo(editor.snapBeat(beatAt(Math.max(trackLeft, Math.min(px, x + width)))));
      case OVERVIEW:
        dragOverview(px);
      case PAN:
        viewStart -= (px - lastX) / pixelsPerBeat;
        scrollY -= py - lastY;
        follow = false;
        limitView();
        limitScroll();
      case MOVE:
        dragEvents(px);
      case STRETCH:
        if (far || changed) dragEnd(px);
      case VALUE:
        if (far || changed) dragValue(py);
      default:
    }
  }

  function release(px:Float, py:Float):Void
  {
    final was:TimelineDrag = drag;
    drag = NOTHING;
    switch (was)
    {
      case PRESSED:
        final now:Float = haxe.Timer.stamp();
        final again:Bool = now - lastTap < 0.35;
        lastTap = again ? -1 : now;
        if (pressed == null && pressX >= trackLeft)
        {
          final row:Null<TimelineRow> = rowAt(py);
          if (again && row != null) editor.addAt(row.modifier, editor.snapBeat(pressBeat));
          else
          {
            if (!additive) editor.clearSelection();
            editor.scrubTo(editor.snapBeat(pressBeat));
          }
        }
        else if (pressed != null && !additive && editor.selection.length > 1) editor.select(pressed);
      case MOVE:
        if (changed) editor.commit(editor.selection.length > 1 ? 'Moved ${editor.selection.length} events' : 'Moved to beat ${EditorUI.formatNumber(pressed.beat, 3)}');
      case STRETCH:
        if (changed) editor.commit('The length is ${EditorUI.formatNumber(pressed.duration, 3)} beats');
      case VALUE:
        if (changed) editor.commit('The value is ${EditorUI.formatNumber(pressed.value, 3)}');
      case BOX:
        final found:Array<ModchartEventData> = [];
        final left:Float = Math.min(pressX, px);
        final right:Float = Math.max(pressX, px);
        final top:Float = Math.min(pressY, py);
        final bottom:Float = Math.max(pressY, py);
        for (block in blocks)
          if (block.x + block.width >= left && block.x <= right && block.y + block.height >= top && block.y <= bottom) found.push(block.event);
        editor.selectMany(additive ? editor.selection.concat([for (event in found) if (!editor.selection.contains(event)) event]) : found);
      default:
    }
    pressed = null;
  }

  function dragOverview(px:Float):Void
  {
    final share:Float = Math.max(0, Math.min(1, (px - trackLeft) / trackWidth));
    final beat:Float = share * editor.lengthInBeats();
    editor.scrubTo(editor.snapBeat(beat));
    viewStart = beat - beatsVisible * 0.3;
    limitView();
  }

  function dragEvents(px:Float):Void
  {
    if (pressed == null) return;
    final index:Int = editor.selection.indexOf(pressed);
    if (index < 0 || index >= startBeats.length) return;
    final origin:Float = startBeats[index];
    var delta:Float = editor.snapBeat(origin + (px - pressX) / pixelsPerBeat) - origin;
    var lowest:Float = origin;
    for (beat in startBeats) lowest = Math.min(lowest, beat);
    delta = Math.max(delta, -lowest);
    if (Math.abs(pressed.beat - origin - delta) < 0.0001) return;
    beginChange();
    for (i => event in editor.selection) if (i < startBeats.length) event.beat = startBeats[i] + delta;
    editor.refreshLive();
  }

  function dragEnd(px:Float):Void
  {
    if (pressed == null) return;
    final end:Float = editor.snapBeat(startEnd + (px - pressX) / pixelsPerBeat);
    final length:Float = Math.max(0, end - pressed.beat);
    if (Math.abs(length - pressed.duration) < 0.0001) return;
    beginChange();
    for (event in editor.selection) event.duration = length;
    editor.refreshLive();
  }

  function dragValue(py:Float):Void
  {
    if (pressed == null) return;
    final index:Int = editor.selection.indexOf(pressed);
    if (index < 0 || index >= startValues.length) return;
    final range:Float = frozenHigh - frozenLow;
    final step:Float = niceStep(range / 60);
    final raw:Float = startValues[index] - (py - pressY) / (graphBottom - graphTop) * range;
    final value:Float = Math.round(Math.round(raw / step) * step * 10000) / 10000;
    if (value == pressed.value) return;
    beginChange();
    final delta:Float = value - startValues[index];
    for (i => event in editor.selection)
      if (i < startValues.length && event.modifier == pressed.modifier) event.value = Math.round((startValues[i] + delta) * 10000) / 10000;
    editor.refreshLive();
  }

  static function niceStep(value:Float):Float
  {
    final power:Float = Math.pow(10, Math.floor(Math.log(Math.max(1e-6, value)) / Math.log(10)));
    final share:Float = value / power;
    return power * (share < 1.5 ? 1 : (share < 3.5 ? 2 : (share < 7.5 ? 5 : 10)));
  }

  function beginChange():Void
  {
    if (!changed) editor.pushUndo(true);
    changed = true;
  }

  function openMenu(event:Null<ModchartEventData>, px:Float, py:Float):Void
  {
    if (event != null)
    {
      if (!editor.selection.contains(event)) editor.select(event);
      editor.openEventMenu(px, py);
    }
    else if (px >= trackLeft) editor.openEmptyMenu(editor.snapBeat(beatAt(px)), rowAt(py)?.modifier, px, py);
  }

  function handlePinch():Bool
  {
    #if FLX_TOUCH
    final active:Bool = funkin.util.input.TouchGestureUtil.update();
    if (FlxG.touches.list.length < 2)
    {
      final before:Bool = pinching;
      pinching = false;
      return before;
    }
    if (!active) return pinching;
    final centerX:Float = funkin.util.input.TouchGestureUtil.centerX;
    final centerY:Float = funkin.util.input.TouchGestureUtil.centerY;
    if (!pinching && !covers(centerX, centerY)) return false;
    if (!pinching && changed && drag != NOTHING) editor.commit(null);
    pinching = true;
    drag = NOTHING;
    zoomTo(beatsVisible / Math.max(0.2, funkin.util.input.TouchGestureUtil.zoomRatio), beatAt(centerX));
    viewStart -= funkin.util.input.TouchGestureUtil.panX / pixelsPerBeat;
    scrollY -= funkin.util.input.TouchGestureUtil.panY;
    follow = false;
    limitView();
    limitScroll();
    return true;
    #else
    return false;
    #end
  }

  function clippedRect(left:Float, top:Float, w:Float, h:Float, color:FlxColor):Void
  {
    final right:Float = Math.min(x + width, left + w);
    final bottom:Float = Math.min(y + height, top + h);
    final l:Float = Math.max(trackLeft, left);
    final t:Float = Math.max(rowsTop, top);
    if (right > l && bottom > t) canvas.rect(l, t, right - l, bottom - t, color);
  }

  function paint():Void
  {
    canvas.begin();
    labels.begin();
    blocks.resize(0);
    points.resize(0);
    canvas.rect(x, y, width, height, BACKGROUND);
    paintGrid();
    for (row in rows) paintRow(row);
    if (rows.length == 0)
      labels.put(#if FEATURE_TOUCH_CONTROLS 'Choose an effect at the left and press Add to start' #else 'Choose an effect at the left and press Add, or press A' #end,
        trackLeft + trackWidth / 2, rowsTop + (height - HEADER_HEIGHT) / 2 - 8, DIM, 15, 0.5);
    if (drag == BOX) paintBox();
    paintHeader();
    paintPlayhead();
  }

  function paintGrid():Void
  {
    final per:Float = pixelsPerBeat;
    var step:Float = 1;
    while (step * per < 14) step *= 2;
    var beat:Float = Math.max(0, Math.ceil(viewStart / step) * step);
    final last:Float = viewStart + beatsVisible;
    while (beat <= last)
    {
      final bar:Bool = Math.round(beat) % editor.beatsPerBar() == 0;
      canvas.rect(xOf(beat), rowsTop, 1, height - HEADER_HEIGHT, bar ? BAR_LINE : BEAT_LINE);
      beat += step;
    }
    final end:Float = xOf(editor.lengthInBeats());
    if (end < x + width) canvas.rect(Math.max(trackLeft, end), rowsTop, x + width - Math.max(trackLeft, end), height - HEADER_HEIGHT, 0x66000000);
  }

  function paintRow(row:TimelineRow):Void
  {
    final top:Float = rowsTop + row.y - scrollY;
    if (top > y + height || top + row.height < rowsTop) return;
    clippedRect(trackLeft, top, trackWidth, row.height, row.open ? 0xB3242A36 : 0x801D222C);
    if (row.open) paintGraph(row, top + row.height - GRAPH_HEIGHT);
    for (event in row.events) paintEvent(row, event, top + 2);

    final color:FlxColor = colorOf(row.modifier);
    final labelTop:Float = Math.max(rowsTop, top);
    final labelBottom:Float = Math.min(y + height, top + row.height);
    if (labelBottom <= labelTop) return;
    canvas.rect(x, labelTop, LABEL_WIDTH - 1, labelBottom - labelTop, row.open ? OPEN_COLOR : LABEL_BACKGROUND);
    canvas.rect(x, labelTop, 4, labelBottom - labelTop, color);
    final textY:Float = top + (row.split ? BLOCK_HEIGHT : BLOCK_HEIGHT / 2) - 5;
    if (textY < rowsTop - 2 || textY > y + height - 12) return;
    labels.putFitted(row.modifier, x + 12, textY, LABEL_WIDTH - 70, row.open ? FlxColor.WHITE : TEXT, 13);
    final beat:Float = editor.currentBeat();
    final lane:Int = editor.current != null && editor.current.lane >= 0 ? editor.current.lane : 0;
    var right:Float = x + LABEL_WIDTH - 8;
    for (side in [ModchartTimeline.PLAYER, ModchartTimeline.OPPONENT])
    {
      if (side == ModchartTimeline.OPPONENT && !row.split && row.events[0].target != 'opponent') continue;
      if (side == ModchartTimeline.PLAYER && !row.split && row.events[0].target == 'opponent') continue;
      final value:String = EditorUI.formatNumber(editor.manager.timeline.getValue(side, lane, row.modifier, beat), 2);
      final offset:Float = row.split ? (side == ModchartTimeline.PLAYER ? 9 : -9) : 0;
      if (textY + offset >= rowsTop - 2) labels.put(value, right, textY + offset, side == ModchartTimeline.PLAYER ? PLAYER_COLOR : OPPONENT_COLOR, 12, 1);
    }
  }

  function paintEvent(row:TimelineRow, event:ModchartEventData, top:Float):Void
  {
    final left:Float = xOf(event.beat);
    final instant:Bool = event.duration <= 0;
    final blockWidth:Float = instant ? 0 : Math.max(4, event.duration * pixelsPerBeat - 1);
    if (left > x + width || left + blockWidth + 60 < trackLeft) return;
    final color:FlxColor = targetColor(event.target);
    final selected:Bool = editor.selection.contains(event);
    var blockTop:Float = top;
    var blockHeight:Float = BLOCK_HEIGHT;
    if (row.split)
    {
      if (event.target == 'both') blockHeight = BLOCK_HEIGHT * 2;
      else if (event.target != 'opponent') blockTop += BLOCK_HEIGHT;
    }
    if (blockTop + blockHeight < rowsTop || blockTop > y + height) return;

    if (instant)
    {
      final size:Float = 7;
      final middle:Float = blockTop + blockHeight / 2;
      blocks.push({event: event, x: left - size, y: blockTop, width: size * 2, height: blockHeight});
      if (left + size >= trackLeft && middle > rowsTop + size && middle < y + height - size)
      {
        if (selected) canvas.icon(KEY, left, middle, 26, SELECTED);
        canvas.icon(KEY, left, middle, 19, color);
      }
    }
    else
    {
      blocks.push({event: event, x: left, y: blockTop, width: blockWidth, height: blockHeight});
      clippedRect(left, blockTop + 1, blockWidth, blockHeight - 2, color.withAlpha(selected ? 130 : 70));
      paintEase(event, left, blockTop + 4, blockWidth, blockHeight - 8, color);
      clippedRect(left, blockTop + 1, 3, blockHeight - 2, color);
      if (selected)
      {
        final frame:FlxColor = event == editor.current ? SELECTED : 0xFFB9D8FF;
        clippedRect(left, blockTop + 1, blockWidth, 1.5, frame);
        clippedRect(left, blockTop + blockHeight - 2.5, blockWidth, 1.5, frame);
        clippedRect(left, blockTop + 1, 1.5, blockHeight - 2, frame);
        clippedRect(left + blockWidth - 4, blockTop + 1, 4, blockHeight - 2, frame);
      }
    }

    final textY:Float = blockTop + blockHeight / 2 - 7;
    if (textY < rowsTop || textY > y + height - 14) return;
    final text:String = (event.relative == true ? (event.value < 0 ? '' : '+') : '') + EditorUI.formatNumber(event.value, 2) + (event.lane < 0 ? '' : ' ${['L', 'D', 'U', 'R'][event.lane]}');
    final textX:Float = left + (instant ? 12 : 8);
    final fits:Bool = instant || labels.measure(text, 12) + 12 < blockWidth;
    if (fits && textX > trackLeft) labels.put(text, textX, textY, FlxColor.WHITE, 12);
  }

  function paintEase(event:ModchartEventData, left:Float, top:Float, w:Float, h:Float, color:FlxColor):Void
  {
    if (w < 22 || top < rowsTop || top + h > y + height) return;
    final ease = ModchartEase.get(event.ease);
    final parts:Int = event.ease == 'linear' ? 1 : Std.int(Math.max(6, Math.min(24, w / 6)));
    var beforeX:Float = left;
    var beforeY:Float = top + h;
    for (part in 1...parts + 1)
    {
      final nextX:Float = left + w * part / parts;
      final nextY:Float = top + h * (1 - Math.max(-0.1, Math.min(1.1, ease(part / parts))));
      if (beforeX >= trackLeft && nextX <= x + width) canvas.line(beforeX, beforeY, nextX, nextY, 1.2, color.withAlpha(200));
      beforeX = nextX;
      beforeY = nextY;
    }
  }

  function paintGraph(row:TimelineRow, top:Float):Void
  {
    graphTop = top + 10;
    graphBottom = top + GRAPH_HEIGHT - 12;
    final base:Float = ModchartData.getDefaultValue(row.modifier);
    var low:Float = base;
    var high:Float = base;
    for (curve in row.curves)
    {
      if (curve == null) continue;
      for (part in curve)
      {
        low = Math.min(low, Math.min(part.from, part.to));
        high = Math.max(high, Math.max(part.from, part.to));
      }
    }
    if (high - low < 0.0001) high = low + Math.max(1, Math.abs(ModchartData.getSuggestedValue(row.modifier) - base));
    if (drag == VALUE)
    {
      low = Math.min(low, frozenLow);
      high = Math.max(high, frozenHigh);
    }
    graphLow = low;
    graphHigh = high;
    final visibleTop:Bool = graphTop >= rowsTop;
    for (value in [high, (low + high) / 2, low])
    {
      final line:Float = yOfValue(value);
      if (line < rowsTop || line > y + height - 2) continue;
      canvas.rect(trackLeft, line, trackWidth, 1, value == (low + high) / 2 ? 0x1FFFFFFF : 0x33FFFFFF);
      if (line - 7 > rowsTop) labels.put(EditorUI.formatNumber(value, 2), trackLeft + 4, line - 13, DIM, 10);
    }
    if (!visibleTop && graphBottom < rowsTop) return;
    for (side in 0...2)
    {
      final curve:Null<Array<CurvePart>> = row.curves[side];
      if (curve == null) continue;
      final shared:Bool = row.curves[1 - side] != null && !row.split && row.events[0].target == 'both';
      if (shared && side == ModchartTimeline.OPPONENT) continue;
      paintCurve(curve, shared ? BOTH_COLOR : (side == ModchartTimeline.PLAYER ? PLAYER_COLOR : OPPONENT_COLOR));
    }
  }

  inline function yOfValue(value:Float):Float
  {
    return graphBottom - (value - graphLow) / (graphHigh - graphLow) * (graphBottom - graphTop);
  }

  function graphLine(x1:Float, y1:Float, x2:Float, y2:Float, color:FlxColor):Void
  {
    if (x2 < trackLeft || x1 > x + width) return;
    if (x1 < trackLeft)
    {
      y1 += (y2 - y1) * (trackLeft - x1) / Math.max(0.001, x2 - x1);
      x1 = trackLeft;
    }
    final top:Float = rowsTop;
    final bottom:Float = y + height;
    if ((y1 < top && y2 < top) || (y1 > bottom && y2 > bottom)) return;
    canvas.line(x1, Math.max(top, Math.min(bottom, y1)), x2, Math.max(top, Math.min(bottom, y2)), 2, color);
  }

  function paintCurve(curve:Array<CurvePart>, color:FlxColor):Void
  {
    final right:Float = x + width;
    var beforeX:Float = trackLeft;
    var beforeY:Float = yOfValue(curve[0].from);
    for (index => part in curve)
    {
      final next:Null<CurvePart> = index + 1 < curve.length ? curve[index + 1] : null;
      final event:ModchartEventData = part.event;
      final start:Float = xOf(event.beat);
      graphLine(beforeX, beforeY, start, beforeY, color);
      beforeX = start;
      beforeY = yOfValue(part.from);
      final endBeat:Float = next == null ? event.beat + event.duration : Math.min(event.beat + event.duration, next.event.beat);
      final end:Float = xOf(endBeat);
      if (event.duration <= 0)
      {
        final target:Float = yOfValue(part.to);
        if (start >= trackLeft && start <= right) canvas.line(start, Math.max(rowsTop, beforeY), start, Math.max(rowsTop, target), 2, color);
        beforeY = target;
      }
      else if (end >= trackLeft && start <= right)
      {
        final steps:Int = event.ease == 'linear' ? 1 : Std.int(Math.max(8, Math.min(40, (end - start) / 6)));
        for (step in 1...steps + 1)
        {
          final beat:Float = event.beat + (endBeat - event.beat) * step / steps;
          final nextX:Float = xOf(beat);
          final nextY:Float = yOfValue(valueIn(part, beat));
          graphLine(beforeX, beforeY, nextX, nextY, color);
          beforeX = nextX;
          beforeY = nextY;
        }
      }
      else
        beforeY = yOfValue(valueIn(part, endBeat));
      beforeX = end;

      final pointX:Float = xOf(event.beat + event.duration);
      final pointY:Float = yOfValue(part.to);
      if (pointX >= trackLeft && pointX <= right && pointY >= rowsTop && pointY <= y + height)
      {
        points.push({event: event, x: pointX, y: pointY});
        final selected:Bool = editor.selection.contains(event);
        final near:Bool = Math.abs(hoverX - pointX) < POINT_REACH && Math.abs(hoverY - pointY) < POINT_REACH;
        canvas.disc(pointX, pointY, selected || near ? 7 : 5, selected ? SELECTED : color);
        canvas.disc(pointX, pointY, selected || near ? 4.5 : 2.8, selected ? color : BACKGROUND);
      }
      if (beforeX > right) return;
    }
    graphLine(beforeX, beforeY, right, beforeY, color);
  }

  function paintBox():Void
  {
    final left:Float = Math.max(trackLeft, Math.min(pressX, hoverX));
    final top:Float = Math.max(rowsTop, Math.min(pressY, hoverY));
    final right:Float = Math.min(x + width, Math.max(pressX, hoverX));
    final bottom:Float = Math.min(y + height, Math.max(pressY, hoverY));
    if (right <= left || bottom <= top) return;
    canvas.rect(left, top, right - left, bottom - top, 0x335CC8FF);
    canvas.frame(left, top, right - left, bottom - top, 1, 0xFF5CC8FF);
  }

  function paintHeader():Void
  {
    canvas.rect(x, y, width, HEADER_HEIGHT, HEADER_BACKGROUND);
    canvas.rect(x, y + HEADER_HEIGHT - 1, width, 1, BAR_LINE);
    paintOverview();

    final rulerTop:Float = y + OVERVIEW_HEIGHT;
    final per:Float = pixelsPerBeat;
    final bar:Int = editor.beatsPerBar();
    var step:Float = 1;
    while (step * per < 34) step *= step < bar ? bar : 2;
    var beat:Float = Math.max(0, Math.ceil(viewStart / step) * step);
    final last:Float = Math.min(viewStart + beatsVisible, editor.lengthInBeats());
    while (beat <= last)
    {
      final at:Float = xOf(beat);
      final strong:Bool = Math.round(beat) % bar == 0;
      canvas.rect(at, rulerTop + (strong ? 4 : 12), 1, RULER_HEIGHT - (strong ? 4 : 12), strong ? DIM : BAR_LINE);
      labels.put('${Math.round(beat)}', at + 4, rulerTop + 4, strong ? TEXT : DIM, 11);
      beat += step;
    }
    labels.put('Beat ${EditorUI.formatNumber(editor.currentBeat(), 2)}', x + 12, rulerTop + 3, PLAYHEAD, 12);

    final notesTop:Float = rulerTop + RULER_HEIGHT;
    canvas.rect(trackLeft, notesTop, trackWidth, NOTES_HEIGHT, 0xFF11141A);
    labels.put('Notes', x + 12, notesTop + 4, DIM, 12);
    for (side in 0...2) paintNotes(marks[side], notesTop + 1 + side * (NOTES_HEIGHT / 2), NOTES_HEIGHT / 2 - 2);
  }

  function paintNotes(notes:Array<NoteMark>, top:Float, tall:Float):Void
  {
    if (notes.length == 0) return;
    var low:Int = 0;
    var high:Int = notes.length;
    while (low < high)
    {
      final middle:Int = (low + high) >> 1;
      if (notes[middle].beat < viewStart - 8) low = middle + 1;
      else
        high = middle;
    }
    final right:Float = x + width;
    final part:Float = tall / 4;
    var lastDrawn:Float = -100;
    for (index in low...notes.length)
    {
      final note:NoteMark = notes[index];
      final left:Float = xOf(note.beat);
      if (left > right) break;
      final end:Float = Math.max(left + 3, xOf(note.end));
      if (end < trackLeft) continue;
      if (beatsVisible > 64 && left - lastDrawn < 2) continue;
      lastDrawn = left;
      final start:Float = Math.max(trackLeft, left);
      canvas.rect(start, top + note.lane * part, Math.min(right, end) - start, part, LANE_COLORS[note.lane]);
    }
  }

  function paintOverview():Void
  {
    final last:Float = Math.max(1, editor.lengthInBeats());
    canvas.rect(trackLeft, y + 2, trackWidth, OVERVIEW_HEIGHT - 4, 0xFF11141A);
    for (row in rows)
      for (event in row.events)
      {
        final left:Float = trackLeft + event.beat / last * trackWidth;
        if (left < x + width) canvas.rect(left, y + 4, Math.max(2, event.duration / last * trackWidth), OVERVIEW_HEIGHT - 8, targetColor(event.target).withAlpha(170));
      }
    final from:Float = trackLeft + Math.max(0, viewStart) / last * trackWidth;
    final wide:Float = Math.min(x + width - from, beatsVisible / last * trackWidth);
    canvas.rect(from, y + 2, wide, OVERVIEW_HEIGHT - 4, 0x33FFFFFF);
    canvas.frame(from, y + 2, wide, OVERVIEW_HEIGHT - 4, 1, 0x99FFFFFF);
    canvas.rect(trackLeft + editor.currentBeat() / last * trackWidth - 1, y + 1, 2, OVERVIEW_HEIGHT - 2, PLAYHEAD);
    labels.put('Song', x + 12, y + 1, DIM, 12);
  }

  function paintPlayhead():Void
  {
    final at:Float = xOf(editor.currentBeat());
    if (at < trackLeft || at > x + width) return;
    final top:Float = y + OVERVIEW_HEIGHT;
    canvas.rect(at - 1, top, 2, height - OVERVIEW_HEIGHT, PLAYHEAD);
    canvas.arrow(at, top + 11, Math.PI / 2, 11, PLAYHEAD);
  }
}
#end
