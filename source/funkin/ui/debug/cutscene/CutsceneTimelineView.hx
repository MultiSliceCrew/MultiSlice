package funkin.ui.debug.cutscene;

#if FEATURE_HAXEUI
import flixel.FlxCamera;
import flixel.group.FlxGroup;
import flixel.util.FlxColor;
import funkin.play.cutscene.custom.CutsceneData.CutsceneEventData;

private typedef TimelineTrack =
{
  id:String,
  y:Float,
  height:Float,
  events:Array<{event:CutsceneEventData, lane:Int}>
}

private typedef PlacedBlock =
{
  event:CutsceneEventData,
  x:Float,
  y:Float,
  width:Float,
  height:Float,

  reach:Float
}

private enum abstract TimelineDrag(Int)
{
  var NOTHING;
  var PRESSED;
  var SCRUB;
  var PAN;
  var MOVE;
  var STRETCH;
  var LENGTH;
  var BOX;
}

class CutsceneTimelineView extends FlxGroup
{
  public static inline final RULER_HEIGHT:Float = #if FEATURE_TOUCH_CONTROLS 30 #else 24 #end;

  static inline final BLOCK_HEIGHT:Float = #if FEATURE_TOUCH_CONTROLS 28 #else 22 #end;
  static inline final TRACK_GAP:Float = 3;
  static inline final EDGE:Float = #if FEATURE_TOUCH_CONTROLS 18 #else 7 #end;
  static inline final SLOP:Float = #if FEATURE_TOUCH_CONTROLS 10 #else 4 #end;
  static inline final LONG_PRESS:Float = 0.45;
  static inline final MIN_SECONDS:Float = 0.5;
  static inline final MAX_SECONDS:Float = 600;
  static inline final LABEL_WIDTH:Float = #if FEATURE_TOUCH_CONTROLS 120 #else 108 #end;

  static final BACKGROUND:FlxColor = 0xFF14171E;
  static final HEADER_BACKGROUND:FlxColor = 0xFF191D26;
  static final LABEL_BACKGROUND:FlxColor = 0xFF1C2029;
  static final LINE:FlxColor = 0xFF262C38;
  static final STRONG_LINE:FlxColor = 0xFF3A4252;
  static final TEXT:FlxColor = 0xFFE8ECF6;
  static final DIM:FlxColor = 0xFF8D97AD;
  static final PLAYHEAD:FlxColor = 0xFFFFC94D;
  static final END_COLOR:FlxColor = 0xFFFF6B6B;

  public var x:Float = 0;
  public var y:Float = 0;
  public var width:Float = 1280;
  public var height:Float = 200;

  public var secondsVisible(default, set):Float = 6;

  function set_secondsVisible(value:Float):Float
  {
    return secondsVisible = Math.max(MIN_SECONDS, Math.min(MAX_SECONDS, value));
  }

  public var viewStart:Float = 0;

  final editor:CutsceneEditorState;
  final canvas:EditorCanvas = new EditorCanvas();
  final labels:EditorLabels = new EditorLabels();
  final tracks:Array<TimelineTrack> = [];
  final blocks:Array<PlacedBlock> = [];
  var version:Int = -1;
  var tracksHeight:Float = 0;
  var scrollY:Float = 0;

  var drag:TimelineDrag = NOTHING;
  var pressX:Float = 0;
  var pressY:Float = 0;
  var lastX:Float = 0;
  var lastY:Float = 0;
  var pressTime:Float = 0;
  var pressed:Null<CutsceneEventData> = null;
  var additive:Bool = false;
  var changed:Bool = false;
  var startTimes:Array<Float> = [];
  var startEnd:Float = 0;
  var pinching:Bool = false;
  var lastTap:Float = -1;

  public function new(editor:CutsceneEditorState, camera:FlxCamera)
  {
    super();
    this.editor = editor;
    canvas.cameras = [camera];
    labels.cameras = [camera];
    add(canvas);
    add(labels);
  }

  public function setArea(left:Float, top:Float, areaWidth:Float, areaHeight:Float):Void
  {
    x = left;
    y = top;
    width = areaWidth;
    height = areaHeight;
    limitScroll();
  }

  var trackLeft(get, never):Float;

  inline function get_trackLeft():Float return x + LABEL_WIDTH;

  var trackWidth(get, never):Float;

  inline function get_trackWidth():Float return width - LABEL_WIDTH - 8;

  var pixelsPerSecond(get, never):Float;

  inline function get_pixelsPerSecond():Float return trackWidth / secondsVisible;

  var rowsTop(get, never):Float;

  inline function get_rowsTop():Float return y + RULER_HEIGHT;

  public inline function xOf(time:Float):Float return trackLeft + (time - viewStart) * pixelsPerSecond;

  public inline function timeAt(px:Float):Float return viewStart + (px - trackLeft) / pixelsPerSecond;

  public function covers(px:Float, py:Float):Bool
  {
    return px >= x && px < x + width && py >= y && py < y + height;
  }

  public function zoom(factor:Float, ?around:Float):Void
  {
    final time:Float = around ?? editor.currentTime();
    final share:Float = (time - viewStart) / secondsVisible;
    secondsVisible *= factor;
    viewStart = time - share * secondsVisible;
    limitView();
  }

  public function showAll():Void
  {
    secondsVisible = Math.max(1, editor.endTime()) * 1.06;
    viewStart = 0;
    limitView();
  }

  public function reveal(time:Float):Void
  {
    if (drag != NOTHING) return;
    if (time < viewStart || time > viewStart + secondsVisible) viewStart = time - secondsVisible * 0.3;
    limitView();
  }

  public function show(event:CutsceneEventData):Void
  {
    reveal(event.time);
    refreshTracks();
    for (track in tracks)
    {
      for (entry in track.events)
      {
        if (entry.event != event) continue;
        final top:Float = track.y + entry.lane * BLOCK_HEIGHT;
        final room:Float = height - RULER_HEIGHT;
        if (top < scrollY) scrollY = top - TRACK_GAP;
        else if (top + BLOCK_HEIGHT > scrollY + room) scrollY = top + BLOCK_HEIGHT - room + TRACK_GAP;
      }
    }
    limitScroll();
  }

  function limitView():Void
  {
    viewStart = Math.max(-secondsVisible * 0.02, Math.min(viewStart, Math.max(0, editor.endTime() - secondsVisible * 0.5)));
  }

  function limitScroll():Void
  {
    scrollY = Math.max(0, Math.min(scrollY, tracksHeight - (height - RULER_HEIGHT)));
  }

  function refreshTracks():Void
  {
    if (version == editor.version) return;
    version = editor.version;
    tracks.resize(0);
    final byId:Map<String, TimelineTrack> = [];
    final ends:Map<String, Array<Float>> = [];
    for (id in editor.trackOrder())
    {
      final track:TimelineTrack = {id: id, y: 0, height: 0, events: []};
      byId.set(id, track);
      ends.set(id, []);
      tracks.push(track);
    }
    for (event in editor.data.events)
    {
      final id:String = CutsceneEvents.trackOf(event);
      final track:Null<TimelineTrack> = byId.get(id);
      final lanes:Null<Array<Float>> = ends.get(id);
      if (track == null || lanes == null) continue;
      var lane:Int = 0;
      while (lane < lanes.length && lanes[lane] > event.time + 0.0001) lane++;
      lanes[lane] = event.time + Math.max(0.04, CutsceneEvents.durationOf(event));
      track.events.push({event: event, lane: lane});
    }
    var top:Float = TRACK_GAP;
    for (track in tracks)
    {
      track.y = top;
      track.height = BLOCK_HEIGHT * Math.max(1, ends.get(track.id)?.length ?? 1) + 2;
      top += track.height + TRACK_GAP;
    }
    tracksHeight = top;
    limitScroll();
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (!visible) return;
    refreshTracks();
    if (editor.playing)
    {
      final time:Float = editor.currentTime();
      if (time > viewStart + secondsVisible * 0.9 || time < viewStart) viewStart = time - secondsVisible * 0.1;
      limitView();
    }
    if (editor.canUseTimeline(FlxG.mouse.gameX, FlxG.mouse.gameY) || drag != NOTHING) handleInput(elapsed);
    paint();
  }

  function trackAt(py:Float):Null<TimelineTrack>
  {
    final local:Float = py - rowsTop + scrollY;
    for (track in tracks)
      if (local >= track.y - TRACK_GAP && local < track.y + track.height) return track;
    return null;
  }

  function blockAt(px:Float, py:Float):Null<PlacedBlock>
  {
    if (py < rowsTop) return null;
    var best:Null<PlacedBlock> = null;
    var bestScore:Int = -1;
    for (block in blocks)
    {
      if (py < block.y - 1 || py > block.y + block.height + 3 || px < block.x - 4 || px > Math.max(block.x + block.width + 3, block.reach)) continue;
      final inside:Bool = px >= block.x - 2 && px <= block.x + block.width + 2;
      final score:Int = (inside ? 2 : 0) + (editor.selection.contains(block.event) ? 1 : 0);
      if (score < bestScore) continue;
      best = block;
      bestScore = score;
    }
    return best;
  }

  function handleInput(elapsed:Float):Void
  {
    final px:Float = FlxG.mouse.gameX;
    final py:Float = FlxG.mouse.gameY;
    if (handlePinch()) return;
    final free:Bool = drag == NOTHING && covers(px, py);
    if (free) handleWheel(px);

    if (free && FlxG.mouse.justPressedRight)
    {
      openMenu(blockAt(px, py)?.event, px, py);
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
    if (FlxG.keys.pressed.CONTROL) zoom(wheel > 0 ? 0.8 : 1.25, timeAt(px));
    else if (FlxG.keys.pressed.SHIFT || tracksHeight <= height - RULER_HEIGHT)
    {
      viewStart -= (wheel > 0 ? 1 : -1) * secondsVisible * 0.12;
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
    changed = false;
    pressed = null;
    additive = FlxG.keys.pressed.SHIFT || FlxG.keys.pressed.CONTROL;

    if (py < rowsTop)
    {
      if (px < trackLeft) return;
      if (Math.abs(px - xOf(editor.data.length)) < EDGE + 2)
      {
        drag = LENGTH;
        return;
      }
      drag = SCRUB;
      editor.scrub(editor.snap(timeAt(px)));
      return;
    }
    drag = PRESSED;
    if (px < trackLeft)
    {
      final track:Null<TimelineTrack> = trackAt(py);
      if (track != null) editor.chooseTrack(track.id);
      return;
    }

    final block:Null<PlacedBlock> = blockAt(px, py);
    if (block == null) return;
    pressed = block.event;
    if (additive)
    {
      editor.toggleSelected(block.event);
      if (!editor.selection.contains(block.event)) pressed = null;
      return;
    }
    if (!editor.selection.contains(block.event)) editor.select(block.event);
    else
      editor.setCurrent(block.event);
    startTimes = [for (event in editor.selection) event.time];
    startEnd = block.event.time + CutsceneEvents.durationOf(block.event);
    final canStretch:Bool = editor.uses(block.event, 'duration');
    if (canStretch && px > block.x + block.width - EDGE && px < block.x + block.width + EDGE && px > block.x + Math.min(6, block.width * 0.5)) drag = STRETCH;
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
        editor.scrub(editor.snap(timeAt(Math.max(trackLeft, Math.min(px, x + width)))));
      case PAN:
        viewStart -= (px - lastX) / pixelsPerSecond;
        scrollY -= py - lastY;
        limitView();
        limitScroll();
      case MOVE:
        dragEvents(px);
      case STRETCH:
        if (far || changed) dragEnd(px);
      case LENGTH:
        if (far || changed)
        {
          changed = true;
          editor.setLength(editor.snap(timeAt(px)), true);
        }
      default:
    }
  }

  function release(px:Float, py:Float):Void
  {
    final was:TimelineDrag = drag;
    drag = NOTHING;
    if (changed) editor.finishDrag();
    switch (was)
    {
      case PRESSED:
        final now:Float = haxe.Timer.stamp();
        final again:Bool = now - lastTap < 0.35;
        lastTap = again ? -1 : now;
        if (pressed == null && pressX >= trackLeft)
        {
          final track:Null<TimelineTrack> = trackAt(py);
          if (again && track != null) editor.openAddMenu(track.id, editor.snap(timeAt(pressX)), px, py);
          else
          {
            if (!additive) editor.select(null);
            editor.scrub(editor.snap(timeAt(pressX)));
          }
        }
        else if (pressed != null && !additive)
        {
          if (editor.selection.length > 1) editor.select(pressed);
          if (again) editor.goToCurrent();
        }
      case BOX:
        final left:Float = Math.min(pressX, px);
        final right:Float = Math.max(pressX, px);
        final top:Float = Math.min(pressY, py);
        final bottom:Float = Math.max(pressY, py);
        final found:Array<CutsceneEventData> = [
          for (block in blocks)
            if (block.x + block.width >= left && block.x <= right && block.y + block.height >= top && block.y <= bottom) block.event
        ];
        editor.selectMany(additive ? editor.selection.concat([for (event in found) if (!editor.selection.contains(event)) event]) : found);
      default:
    }
    pressed = null;
  }

  function dragEvents(px:Float):Void
  {
    final target:Null<CutsceneEventData> = pressed;
    if (target == null) return;
    final index:Int = editor.selection.indexOf(target);
    if (index < 0 || index >= startTimes.length) return;
    final origin:Float = startTimes[index];
    var delta:Float = editor.snap(origin + (px - pressX) / pixelsPerSecond) - origin;
    for (time in startTimes) delta = Math.max(delta, -time);
    if (Math.abs(target.time - origin - delta) < 0.0001) return;
    changed = true;
    editor.change('drag', () ->
    {
      for (i => event in editor.selection) if (i < startTimes.length) event.time = round(startTimes[i] + delta);
    }, true);
  }

  function dragEnd(px:Float):Void
  {
    final target:Null<CutsceneEventData> = pressed;
    if (target == null) return;
    final length:Float = round(Math.max(0, editor.snap(startEnd + (px - pressX) / pixelsPerSecond) - target.time));
    if (Math.abs(length - (target.duration ?? 0)) < 0.0001) return;
    changed = true;
    editor.change('stretch', () ->
    {
      for (event in editor.selection) if (editor.uses(event, 'duration')) event.duration = length;
    }, true);
  }

  static inline function round(value:Float):Float
  {
    return Math.round(value * 1000) / 1000;
  }

  function openMenu(event:Null<CutsceneEventData>, px:Float, py:Float):Void
  {
    if (event != null)
    {
      if (!editor.selection.contains(event)) editor.select(event);
      editor.openEventMenu(px, py);
    }
    else if (px >= trackLeft && py >= rowsTop) editor.openAddMenu(trackAt(py)?.id ?? '', editor.snap(timeAt(px)), px, py);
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
    if (!pinching && changed && drag != NOTHING) editor.finishDrag();
    pinching = true;
    drag = NOTHING;
    zoom(1 / Math.max(0.2, funkin.util.input.TouchGestureUtil.zoomRatio), timeAt(centerX));
    viewStart -= funkin.util.input.TouchGestureUtil.panX / pixelsPerSecond;
    scrollY -= funkin.util.input.TouchGestureUtil.panY;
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
    canvas.rect(x, y, width, height, BACKGROUND);
    paintGrid();
    for (track in tracks) paintTrack(track);
    if (editor.data.events.length == 0)
      labels.put('Choose an event at the left to add it at the yellow line', trackLeft + trackWidth / 2, y + height - 30, DIM, 14, 0.5);
    if (drag == BOX)
    {
      final left:Float = Math.min(pressX, lastX);
      final top:Float = Math.min(pressY, lastY);
      clippedRect(left, top, Math.abs(lastX - pressX), Math.abs(lastY - pressY), 0x335CC8FF);
      canvas.frame(left, top, Math.abs(lastX - pressX), Math.abs(lastY - pressY), 1, 0xFF5CC8FF);
    }
    paintRuler();
  }

  function gridStep():Float
  {
    for (step in [0.05, 0.1, 0.25, 0.5, 1, 2, 5, 10, 30, 60]) if (step * pixelsPerSecond >= 56) return step;
    return 120;
  }

  function paintGrid():Void
  {
    final step:Float = gridStep();
    final first:Int = Std.int(Math.max(0, Math.floor(viewStart / step)));
    for (index in first...first + Math.ceil(secondsVisible / step) + 2)
    {
      final px:Float = xOf(index * step);
      if (px < trackLeft || px > x + width) continue;
      final whole:Bool = Math.abs(index * step - Math.round(index * step)) < 0.001;
      canvas.rect(px, rowsTop, 1, height - RULER_HEIGHT, whole ? STRONG_LINE : LINE);
    }
    final end:Float = Math.max(trackLeft, xOf(editor.data.length));
    if (end < x + width) canvas.rect(end, rowsTop, x + width - end, height - RULER_HEIGHT, 0x66000000);
  }

  function paintTrack(track:TimelineTrack):Void
  {
    final top:Float = rowsTop + track.y - scrollY;
    if (top > y + height || top + track.height < rowsTop) return;
    final color:FlxColor = CutsceneEvents.trackColor(track.id);
    final chosen:Bool = editor.chosenTrack == track.id;
    clippedRect(trackLeft, top, width - LABEL_WIDTH, track.height, chosen ? 0x40303A4C : 0x301D222C);
    for (entry in track.events) paintBlock(entry.event, top + 1 + entry.lane * BLOCK_HEIGHT, color);

    final labelTop:Float = Math.max(rowsTop, top);
    final labelBottom:Float = Math.min(y + height, top + track.height);
    if (labelBottom <= labelTop) return;
    canvas.rect(x, labelTop, LABEL_WIDTH - 2, labelBottom - labelTop, chosen ? 0xFF2A3140 : LABEL_BACKGROUND);
    canvas.rect(x, labelTop, 4, labelBottom - labelTop, color);
    final textY:Float = top + BLOCK_HEIGHT / 2 - 6;
    if (textY >= rowsTop - 2 && textY <= y + height - 13) labels.putFitted(CutsceneEvents.trackName(track.id), x + 12, textY, LABEL_WIDTH - 22, chosen ? FlxColor.WHITE : TEXT, 13);
  }

  function paintBlock(event:CutsceneEventData, top:Float, color:FlxColor):Void
  {
    final left:Float = xOf(event.time);
    final length:Float = CutsceneEvents.durationOf(event);
    final blockWidth:Float = Math.max(6, length * pixelsPerSecond);
    final name:String = CutsceneEvents.title(event);
    final textWidth:Float = labels.measure(name, 12);
    final outside:Bool = textWidth + 14 > blockWidth;
    final reach:Float = outside ? left + blockWidth + 6 + textWidth : left + blockWidth;
    blocks.push({event: event, x: left, y: top, width: blockWidth, height: BLOCK_HEIGHT - 2, reach: reach});
    if (left > x + width || reach < trackLeft || top + BLOCK_HEIGHT < rowsTop || top > y + height) return;

    final selected:Bool = editor.selection.contains(event);
    clippedRect(left, top, blockWidth, BLOCK_HEIGHT - 2, color.withAlpha(selected ? 170 : 95));
    clippedRect(left, top, 3, BLOCK_HEIGHT - 2, color);
    if (selected)
    {
      final frame:FlxColor = event == editor.current ? FlxColor.WHITE : 0xFFB9D8FF;
      clippedRect(left, top, blockWidth, 1.5, frame);
      clippedRect(left, top + BLOCK_HEIGHT - 3.5, blockWidth, 1.5, frame);
      clippedRect(left, top, 1.5, BLOCK_HEIGHT - 2, frame);
      clippedRect(left + blockWidth - (length > 0 ? 4 : 1.5), top, length > 0 ? 4 : 1.5, BLOCK_HEIGHT - 2, frame);
    }

    final textY:Float = top + BLOCK_HEIGHT / 2 - 8;
    if (textY < rowsTop - 1 || textY > y + height - 13) return;
    final textX:Float = outside ? left + blockWidth + 5 : left + 8;
    if (textX >= trackLeft) labels.putFitted(name, textX, textY, x + width - textX - 4, outside ? color.getLightened(0.45) : FlxColor.WHITE, 12);
    else if (!outside && left + blockWidth > trackLeft + 40) labels.putFitted(name, trackLeft + 6, textY, left + blockWidth - trackLeft - 10, FlxColor.WHITE, 12);
  }

  function paintRuler():Void
  {
    canvas.rect(x, y, width, RULER_HEIGHT, HEADER_BACKGROUND);
    final step:Float = gridStep();
    final first:Int = Std.int(Math.max(0, Math.floor(viewStart / step)));
    for (index in first...first + Math.ceil(secondsVisible / step) + 2)
    {
      final time:Float = index * step;
      final px:Float = xOf(time);
      if (px < trackLeft || px > x + width) continue;
      canvas.rect(px, y + RULER_HEIGHT - 7, 1, 7, DIM);
      if (px < x + width - 24) labels.put('${EditorUI.formatNumber(time, 2)}s', px + 4, y + RULER_HEIGHT / 2 - 7, DIM, 11);
    }

    final end:Float = xOf(editor.data.length);
    if (end >= trackLeft && end <= x + width)
    {
      canvas.rect(end - 1, y, 2, height, END_COLOR);
      canvas.rect(end - 5, y, 10, RULER_HEIGHT - 8, END_COLOR);
    }
    final now:Float = xOf(editor.currentTime());
    if (now >= trackLeft - 1 && now <= x + width)
    {
      canvas.rect(now - 1, y, 2, height, PLAYHEAD);
      canvas.arrow(now, y + RULER_HEIGHT - 2, Math.PI / 2, 12, PLAYHEAD);
    }
    labels.put('${tracks.length} rows', x + 12, y + RULER_HEIGHT / 2 - 7, DIM, 11);
  }
}
#end
