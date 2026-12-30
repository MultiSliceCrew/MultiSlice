package funkin.ui.debug.music;

#if FEATURE_HAXEUI
import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.math.FlxPoint;
import flixel.util.FlxColor;
import funkin.data.song.SongData.SongMetadata;
import funkin.data.song.SongData.SongTimeChange;
import funkin.ui.debug.music.MusicEditorAudio.MusicLane;
import funkin.ui.haxeui.HaxeUITouch;

enum abstract TimelineDrag(Int)
{
  var NONE = 0;
  var SEEK = 1;
  var CHANGE = 2;
  var PREVIEW_START = 3;
  var PREVIEW_END = 4;
  var LOOP = 5;
  var VOCALS = 6;
  var PAN = 7;
  var OVERVIEW = 8;
  var WAITING = 9;
}

class MusicTimelineView extends FlxTypedGroup<FlxBasic>
{
  static inline final MIN_VIEW:Float = 400;

  static inline final LOOP_HEIGHT:Float = 16;

  static inline final RULER_HEIGHT:Float = 24;

  static inline final TEMPO_HEIGHT:Float = 26;

  static inline final GRID_HEIGHT:Float = 40;

  static inline final OVERVIEW_HEIGHT:Float = 46;

  static inline final GAP:Float = 4;

  static inline final GRAB:Float = #if FEATURE_TOUCH_CONTROLS 18 #else 7 #end;

  static inline final HOLD_TIME:Float = 0.45;

  static inline final DOUBLE_TIME:Float = 0.32;

  static final LANE_COLOR:FlxColor = 0xFF1B1F29;

  static final EDGE_COLOR:FlxColor = 0xFF2C3342;

  static final TEXT_COLOR:FlxColor = 0xFFB8C0D0;

  static final CHANGE_COLOR:FlxColor = 0xFFFFD040;

  static final PREVIEW_COLOR:FlxColor = 0xFF5CE07A;

  static final LOOP_COLOR:FlxColor = 0xFFFFB347;

  static final PLAYHEAD_COLOR:FlxColor = 0xFFFF4060;

  public var viewStart:Float = 0;

  public var viewLength:Float = 8000;

  public var width(default, null):Float = 100;

  public var height(default, null):Float = 100;

  public var follow:Bool = true;

  public var showHits:Bool = true;

  public var showGrid:Bool = true;

  final editor:MusicEditorState;

  final view:FlxCamera;

  final back:EditorCanvas = new EditorCanvas();

  final front:EditorCanvas = new EditorCanvas();

  final labels:EditorLabels = new EditorLabels();

  final waves:Array<MusicWaveform> = [];

  final overview:MusicWaveform = new MusicWaveform(0xFF8791B0);

  final laneTops:Array<Float> = [0, 0, 0];

  final laneHeights:Array<Float> = [0, 0, 0];

  final point:FlxPoint = FlxPoint.get();

  final second:FlxPoint = FlxPoint.get();

  var gridTop:Float = 0;

  var gridShown:Float = 0;

  var overviewTop:Float = 0;

  var drag:TimelineDrag = NONE;

  var dragIndex:Int = -1;

  var dragX:Float = 0;

  var dragY:Float = 0;

  var dragValue:Float = 0;

  var dragTime:Float = 0;

  var moved:Bool = false;

  var speed:Float = 0;

  var lastTap:Float = -1;

  var lastTapX:Float = 0;

  var pinch:Float = -1;

  var pinchTime:Float = 0;

  var deviationVersion:Int = -1;

  var deviations:Array<Float> = [];

  var firstBeat:Int = 0;

  public var beatScore(default, null):String = '';

  public function new(editor:MusicEditorState, view:FlxCamera)
  {
    super();
    this.editor = editor;
    this.view = view;
    cameras = [view];
    back.cameras = front.cameras = labels.cameras = [view];
    add(back);
    for (lane in editor.audio.lanes)
    {
      final wave:MusicWaveform = new MusicWaveform(lane.color);
      wave.cameras = [view];
      waves.push(wave);
      add(wave);
    }
    overview.cameras = [view];
    add(overview);
    add(front);
    add(labels);
  }

  public function setArea(x:Float, y:Float, width:Float, height:Float):Void
  {
    this.width = Math.max(40, Math.floor(width));
    this.height = Math.max(160, Math.floor(height));
    view.setPosition(x, y);
    view.setSize(Std.int(this.width), Std.int(this.height));
    gridShown = showGrid ? GRID_HEIGHT + GAP : 0;
    final top:Float = LOOP_HEIGHT + RULER_HEIGHT + TEMPO_HEIGHT;
    overviewTop = this.height - OVERVIEW_HEIGHT;
    gridTop = overviewTop - GAP - (showGrid ? GRID_HEIGHT : 0);
    final free:Float = (showGrid ? gridTop : overviewTop) - GAP - top - GAP * 2;
    final shares:Array<Float> = [0.4, 0.3, 0.3];
    var at:Float = top;
    for (i in 0...3)
    {
      laneTops[i] = at;
      laneHeights[i] = Math.floor(free * shares[i]);
      at += laneHeights[i] + GAP;
      waves[i].y = laneTops[i] + 2;
      waves[i].height = Std.int(laneHeights[i] - 4);
    }
    overview.y = overviewTop + 2;
    overview.height = Std.int(OVERVIEW_HEIGHT - 4);
  }

  public function reload():Void
  {
    for (i => lane in editor.audio.lanes) waves[i].setData(lane.lows, lane.highs, lane.length);
    final inst:MusicLane = editor.audio.inst;
    overview.setData(inst.lows, inst.highs, inst.length);
    viewStart = 0;
    viewLength = Math.min(8000, Math.max(MIN_VIEW, editor.songLength));
    speed = 0;
    deviationVersion = -1;
  }

  public function setGain(value:Float):Void
  {
    for (wave in waves) wave.gain = value;
  }

  public inline function xOf(time:Float):Float
  {
    return (time - viewStart) / viewLength * width;
  }

  public inline function timeAt(x:Float):Float
  {
    return viewStart + x / width * viewLength;
  }

  function clampView():Void
  {
    viewLength = Math.max(MIN_VIEW, Math.min(Math.max(8000, editor.songLength * 1.02), viewLength));
    viewStart = Math.max(-viewLength * 0.1, Math.min(Math.max(0, editor.songLength - viewLength * 0.5), viewStart));
  }

  public function zoom(factor:Float, ?anchor:Float):Void
  {
    final at:Float = anchor ?? editor.position;
    final ratio:Float = (at - viewStart) / viewLength;
    final kept:Float = ratio < 0 || ratio > 1 ? 0.3 : ratio;
    viewLength *= factor;
    clampView();
    viewStart = at - viewLength * kept;
    clampView();
  }

  public function showAll():Void
  {
    viewStart = 0;
    viewLength = editor.songLength * 1.02;
    clampView();
  }

  public function reveal(time:Float, center:Bool = false):Void
  {
    if (!center && time >= viewStart && time <= viewStart + viewLength * 0.9) return;
    viewStart = time - viewLength * (center ? 0.4 : 0.1);
    clampView();
  }

  function local(x:Float, y:Float):Bool
  {
    return x >= 0 && y >= 0 && x < width && y < height;
  }

  function laneAt(y:Float):Int
  {
    for (i in 0...3) if (y >= laneTops[i] && y < laneTops[i] + laneHeights[i]) return i;
    return -1;
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (editor.playing && follow && drag == NONE)
    {
      if (editor.position < viewStart || editor.position > viewStart + viewLength * 0.85) reveal(editor.position, false);
      if (editor.position > viewStart + viewLength * 0.85) viewStart = editor.position - viewLength * 0.1;
    }
    handlePointer(elapsed);
    draw2();
  }

  function pinchTouches():Bool
  {
    #if FLX_TOUCH
    final touches = FlxG.touches.list.filter(touch -> touch.pressed);
    if (touches.length < 2)
    {
      if (pinch > 0) drag = NONE;
      pinch = -1;
      return false;
    }
    touches[0].getViewPosition(view, point);
    touches[1].getViewPosition(view, second);
    if (pinch < 0 && !(local(point.x, point.y) && local(second.x, second.y))) return false;
    final distance:Float = Math.max(20, Math.abs(point.x - second.x));
    final middle:Float = (point.x + second.x) / 2;
    if (pinch > 0)
    {
      viewLength *= pinch / distance;
      clampView();
      viewStart = pinchTime - middle / width * viewLength;
      clampView();
    }
    pinch = distance;
    pinchTime = timeAt(middle);
    speed = 0;
    drag = NONE;
    return true;
    #else
    return false;
    #end
  }

  function handlePointer(elapsed:Float):Void
  {
    if (pinchTouches()) return;
    #if FLX_MOUSE
    FlxG.mouse.getViewPosition(view, point);
    final x:Float = point.x;
    final y:Float = point.y;
    final screenX:Float = x + view.x;
    final screenY:Float = y + view.y;
    final free:Bool = local(x, y) && editor.canUseTimeline(screenX, screenY);

    if (free && FlxG.mouse.wheel != 0)
    {
      if (FlxG.keys.pressed.CONTROL) zoom(FlxG.mouse.wheel > 0 ? 0.8 : 1.25, timeAt(x));
      else
      {
        viewStart -= FlxG.mouse.wheel * viewLength * 0.1;
        clampView();
      }
    }
    if (free && FlxG.mouse.justPressed) press(x, y);
    #if FLX_MOUSE_ADVANCED
    if (free && (FlxG.mouse.justPressedMiddle || FlxG.mouse.justPressedRight))
    {
      if (FlxG.mouse.justPressedRight && y < laneTops[0]) editor.openTempoMenu(timeAt(x), screenX, screenY);
      else
        startPan(x);
    }
    final held:Bool = FlxG.mouse.pressed || (drag == PAN && (FlxG.mouse.pressedMiddle || FlxG.mouse.pressedRight));
    #else
    final held:Bool = FlxG.mouse.pressed;
    #end

    if (drag != NONE)
    {
      if (held) move(x, y, elapsed);
      else
        release(x, y);
    }
    else if (speed != 0)
    {
      viewStart += speed * elapsed;
      speed *= Math.pow(0.02, elapsed);
      if (Math.abs(speed) < viewLength * 0.02) speed = 0;
      clampView();
    }
    #end
  }

  function startPan(x:Float):Void
  {
    drag = PAN;
    dragX = x;
    dragValue = viewStart;
    speed = 0;
    moved = false;
  }

  function changeAt(x:Float):Int
  {
    final meta:Null<SongMetadata> = editor.metadata;
    if (meta == null) return -1;
    var best:Int = -1;
    var distance:Float = GRAB + 1;
    for (i => change in meta.timeChanges)
    {
      final left:Float = xOf(editor.audioTimeOf(change.timeStamp));
      final inside:Float = x >= left && x <= left + 66 ? 0 : Math.abs(x - left);
      if (inside > distance || (inside == distance && inside != 0)) continue;
      distance = inside;
      best = i;
    }
    return best;
  }

  function press(x:Float, y:Float):Void
  {
    speed = 0;
    dragX = x;
    dragY = y;
    dragTime = 0;
    moved = false;
    dragIndex = -1;
    final meta:Null<SongMetadata> = editor.metadata;
    if (meta == null || editor.songLength <= 0) return;

    if (y >= overviewTop)
    {
      drag = OVERVIEW;
      return;
    }
    if (y < LOOP_HEIGHT)
    {
      drag = LOOP;
      dragValue = timeAt(x);
      final audio:MusicEditorAudio = editor.audio;
      if (audio.loopEnd > audio.loopStart && audio.loopStart >= 0)
      {
        if (Math.abs(x - xOf(audio.loopStart)) <= GRAB) dragValue = audio.loopEnd;
        else if (Math.abs(x - xOf(audio.loopEnd)) <= GRAB) dragValue = audio.loopStart;
      }
      return;
    }
    if (y < LOOP_HEIGHT + RULER_HEIGHT)
    {
      final start:Float = Math.abs(x - xOf(meta.playData.previewStart * editor.songLength));
      final end:Float = Math.abs(x - xOf(meta.playData.previewEnd * editor.songLength));
      if (Math.min(start, end) <= GRAB) drag = start < end ? PREVIEW_START : PREVIEW_END;
      else
        drag = SEEK;
      if (drag == SEEK) editor.scrub(timeAt(x));
      return;
    }
    if (y < laneTops[0])
    {
      final index:Int = changeAt(x);
      if (index >= 0)
      {
        editor.selectChange(index);
        drag = CHANGE;
        dragIndex = index;
        dragValue = meta.timeChanges[index].timeStamp;
        return;
      }
      final now:Float = haxe.Timer.stamp();
      if (now - lastTap < DOUBLE_TIME && Math.abs(x - lastTapX) < 20)
      {
        editor.addChangeAt(timeAt(x));
        lastTap = -1;
        return;
      }
      lastTap = now;
      lastTapX = x;
      drag = HaxeUITouch.touchSized ? WAITING : SEEK;
      if (drag == SEEK) editor.scrub(timeAt(x));
      return;
    }
    final lane:Int = laneAt(y);
    if (editor.moveVocals && lane > 0 && editor.audio.lanes[lane].loaded)
    {
      drag = VOCALS;
      dragIndex = lane;
      dragValue = editor.audio.lanes[lane].offset;
      return;
    }
    if (HaxeUITouch.touchSized) drag = WAITING;
    else
    {
      drag = SEEK;
      editor.scrub(timeAt(x));
    }
  }

  function move(x:Float, y:Float, elapsed:Float):Void
  {
    dragTime += elapsed;
    if (Math.abs(x - dragX) > (HaxeUITouch.touchSized ? 8 : 3)) moved = true;
    final free:Bool = FlxG.keys.pressed.ALT;
    switch (drag)
    {
      case WAITING:
        if (moved)
        {
          startPan(x);
          moved = true;
        }
      case PAN:
        final before:Float = viewStart;
        viewStart = dragValue - (x - dragX) / width * viewLength;
        clampView();
        if (elapsed > 0) speed = speed * 0.6 + (viewStart - before) / elapsed * 0.4;
      case SEEK:
        edgeScroll(x, elapsed);
        editor.scrub(timeAt(x));
      case OVERVIEW:
        final time:Float = Math.max(0, Math.min(1, x / width)) * editor.songLength;
        viewStart = time - viewLength / 2;
        clampView();
        if (!editor.playing) editor.scrub(time);
      case CHANGE:
        if (!moved || dragIndex <= 0) return;
        edgeScroll(x, elapsed);
        var time:Float = timeAt(x);
        if (!free)
        {
          final near:Null<Float> = editor.beats.nearest(time, viewLength / width * 10);
          if (near != null) time = near;
        }
        dragIndex = editor.moveChange(dragIndex, editor.songPositionOf(time));
      case PREVIEW_START | PREVIEW_END:
        if (!moved) return;
        edgeScroll(x, elapsed);
        editor.setPreview(drag == PREVIEW_START, editor.snapTime(timeAt(x), free));
      case LOOP:
        if (!moved) return;
        edgeScroll(x, elapsed);
        final here:Float = editor.snapTime(timeAt(x), free);
        final other:Float = editor.snapTime(dragValue, free);
        editor.setLoop(Math.min(here, other), Math.max(here, other));
      case VOCALS:
        if (!moved) return;
        final value:Float = dragValue + (x - dragX) / width * viewLength;
        editor.setVocalOffset(dragIndex, Math.round(value));
      default:
    }
  }

  function edgeScroll(x:Float, elapsed:Float):Void
  {
    final edge:Float = 30;
    var push:Float = 0;
    if (x < edge) push = x - edge;
    else if (x > width - edge) push = x - (width - edge);
    if (push == 0) return;
    viewStart += Math.max(-1, Math.min(1, push / edge)) * viewLength * 0.8 * elapsed;
    clampView();
  }

  function release(x:Float, y:Float):Void
  {
    final ended:TimelineDrag = drag;
    drag = NONE;
    if (ended != PAN) speed = 0;
    switch (ended)
    {
      case WAITING:
        editor.scrub(timeAt(x));
      case CHANGE:
        if (!moved) editor.scrub(editor.audioTimeOf(dragValue));
        else
          editor.finishEdit();
      case LOOP:
        if (!moved) editor.clearLoop();
      case PREVIEW_START | PREVIEW_END | VOCALS:
        if (moved) editor.finishEdit();
      default:
    }
  }

  function readDeviations():Void
  {
    if (deviationVersion == editor.version) return;
    deviationVersion = editor.version;
    deviations = [];
    beatScore = '';
    final meta:Null<SongMetadata> = editor.metadata;
    if (meta == null || editor.songLength <= 0 || editor.beats.hits.length == 0) return;
    firstBeat = Math.ceil(editor.beatAt(editor.songPositionOf(0)));
    final last:Int = Math.floor(editor.beatAt(editor.songPositionOf(editor.songLength)));
    if (last - firstBeat > 20000) return;
    var near:Int = 0;
    var found:Int = 0;
    var sum:Float = 0;
    for (beat in firstBeat...last + 1)
    {
      final songTime:Float = editor.timeOfBeat(beat);
      final time:Float = editor.audioTimeOf(songTime);
      final hit:Null<Float> = editor.beats.nearest(time, 90);
      deviations.push(hit == null ? Math.NaN : hit - time);
      if (hit == null) continue;
      found++;
      sum += hit - time;
      if (Math.abs(hit - time) <= 15) near++;
    }
    if (found < 4) return;
    final average:Float = sum / found;
    beatScore = '${Math.round(near / found * 100)}% of the beats are on a hit, ${Math.abs(average) < 1 ? 'right on time' : '${Math.round(Math.abs(average))} ms ${average > 0 ? 'late' : 'early'} on average'}';
  }

  function draw2():Void
  {
    readDeviations();
    back.begin();
    front.begin();
    labels.begin();
    final lanesTop:Float = laneTops[0];
    final lanesBottom:Float = laneTops[2] + laneHeights[2];
    back.rect(0, 0, width, LOOP_HEIGHT, 0xFF171A22);
    back.rect(0, LOOP_HEIGHT, width, RULER_HEIGHT, 0xFF232936);
    back.rect(0, LOOP_HEIGHT + RULER_HEIGHT, width, TEMPO_HEIGHT, 0xFF1D222D);
    final audio:MusicEditorAudio = editor.audio;
    for (i => lane in audio.lanes)
    {
      back.rect(0, laneTops[i], width, laneHeights[i], LANE_COLOR);
      back.line(0, laneTops[i] + laneHeights[i] / 2, width, laneTops[i] + laneHeights[i] / 2, 1, EDGE_COLOR);
      waves[i].timeOffset = i == 0 ? 0 : lane.offset;
      waves[i].alpha = lane.loaded && editor.isSilent(lane) ? 0.3 : 1;
      waves[i].render(viewStart, viewLength / width, width);
    }
    back.rect(0, overviewTop, width, OVERVIEW_HEIGHT, LANE_COLOR);
    overview.render(0, Math.max(1, editor.songLength) / width, width);

    final meta:Null<SongMetadata> = editor.metadata;
    if (meta == null || editor.songLength <= 0)
    {
      labels.put('Choose a song at the left.', width / 2, lanesTop + 20, TEXT_COLOR, 15, 0.5);
      return;
    }
    drawRegions(meta, lanesTop, lanesBottom);
    drawBeats(meta, lanesTop, lanesBottom);
    if (showGrid) drawGrid();
    drawChanges(meta, lanesBottom);
    drawLanes();
    drawOverview(meta);

    final playhead:Float = xOf(editor.position);
    if (playhead >= -1 && playhead <= width + 1)
    {
      front.line(playhead, LOOP_HEIGHT, playhead, overviewTop - 2, 2, PLAYHEAD_COLOR);
      front.arrow(playhead, LOOP_HEIGHT + RULER_HEIGHT, Math.PI / 2, 12, PLAYHEAD_COLOR);
    }
  }

  function drawRegions(meta:SongMetadata, top:Float, bottom:Float):Void
  {
    final audio:MusicEditorAudio = editor.audio;
    if (audio.loopStart >= 0 && audio.loopEnd > audio.loopStart)
    {
      final left:Float = Math.max(0, xOf(audio.loopStart));
      final right:Float = Math.min(width, xOf(audio.loopEnd));
      if (right > left)
      {
        var color:FlxColor = LOOP_COLOR;
        color.alphaFloat = audio.loopEnabled ? 0.9 : 0.35;
        front.rect(left, 3, right - left, LOOP_HEIGHT - 6, color);
        color.alphaFloat = audio.loopEnabled ? 0.12 : 0.04;
        front.rect(left, top, right - left, bottom - top, color);
      }
    }
    else
      labels.put('Drag here to repeat a part', 8, 1, 0xFF697184, 11);
    final start:Float = xOf(meta.playData.previewStart * editor.songLength);
    final end:Float = xOf(meta.playData.previewEnd * editor.songLength);
    final left:Float = Math.max(0, start);
    final right:Float = Math.min(width, end);
    if (right > left)
    {
      var color:FlxColor = PREVIEW_COLOR;
      color.alphaFloat = 0.35;
      front.rect(left, LOOP_HEIGHT + RULER_HEIGHT - 5, right - left, 5, color);
    }
    for (edge in [start, end])
      if (edge >= -4 && edge <= width + 4) front.rect(edge - 3, LOOP_HEIGHT + 4, 6, RULER_HEIGHT - 4, PREVIEW_COLOR);
  }

  function drawBeats(meta:SongMetadata, top:Float, bottom:Float):Void
  {
    final from:Float = editor.songPositionOf(viewStart);
    final to:Float = editor.songPositionOf(viewStart + viewLength);
    final changes:Array<SongTimeChange> = meta.timeChanges;
    for (i => change in changes)
    {
      final segmentEnd:Float = i + 1 < changes.length ? changes[i + 1].timeStamp : Math.max(to, editor.songPositionOf(editor.songLength));
      if (segmentEnd < from || change.timeStamp > to) continue;
      final beatLength:Float = 60000 / change.bpm;
      final perBeat:Float = beatLength / viewLength * width;
      final numerator:Int = Std.int(Math.max(1, change.timeSignatureNum));
      var divisions:Int = 1;
      if (perBeat > 60) divisions = 4;
      var skip:Int = 1;
      while (perBeat * numerator * skip < 34) skip *= 2;
      final beatsShown:Bool = perBeat > 7;
      final unit:Float = beatLength / divisions;
      var index:Int = Std.int(Math.max(0, Math.floor((from - change.timeStamp) / unit)));
      if (!beatsShown) index -= index % numerator;
      final step:Int = beatsShown ? 1 : numerator;
      while (true)
      {
        final songTime:Float = change.timeStamp + index * unit;
        if (songTime >= segmentEnd - 0.5 || songTime > to) break;
        final x:Float = xOf(editor.audioTimeOf(songTime));
        final isBeat:Bool = index % divisions == 0;
        final beat:Int = Std.int(index / divisions);
        final isBar:Bool = isBeat && beat % numerator == 0;
        if (x >= -1 && x <= width + 1)
        {
          final color:FlxColor = isBar ? 0x90FFFFFF : (isBeat ? 0x40FFFFFF : 0x18FFFFFF);
          front.line(x, isBar ? LOOP_HEIGHT + RULER_HEIGHT - 10 : top, x, bottom, 1, color);
        }
        if (isBar)
        {
          final bar:Int = Std.int(Math.round(change.beatTime + beat) / numerator);
          if (bar % skip == 0 && x > -40) labels.put(Std.string(bar + 1), x + 4, LOOP_HEIGHT + 5, TEXT_COLOR, 13);
        }
        index += step;
      }
    }
  }

  function drawGrid():Void
  {
    back.rect(0, gridTop, width, GRID_HEIGHT, LANE_COLOR);
    final middle:Float = gridTop + GRID_HEIGHT / 2;
    back.line(0, middle, width, middle, 1, 0xFF4A5468);
    final beats:MusicBeats = editor.beats;
    if (showHits)
    {
      final end:Float = viewStart + viewLength;
      final dense:Bool = viewLength / width > 14;
      if (!dense)
      {
        for (i in beats.indexAfter(viewStart)...beats.hits.length)
        {
          final time:Float = beats.hits[i];
          if (time > end) break;
          final x:Float = xOf(time);
          front.line(x, gridTop + 2, x, gridTop + 2 + Math.min(12, 3 + beats.strengths[i] * 5), 1.5, 0x909AB8FF);
        }
      }
    }
    if (deviations.length == 0) return;
    final from:Int = Std.int(Math.max(firstBeat, Math.floor(editor.beatAt(editor.songPositionOf(viewStart)))));
    final to:Int = Std.int(Math.min(firstBeat + deviations.length - 1, Math.ceil(editor.beatAt(editor.songPositionOf(viewStart + viewLength)))));
    final step:Int = Std.int(Math.max(1, Math.ceil((to - from) / width * 3)));
    var beat:Int = from - (from - firstBeat) % step;
    while (beat <= to)
    {
      final value:Float = deviations[beat - firstBeat];
      if (!Math.isNaN(value))
      {
        final x:Float = xOf(editor.audioTimeOf(editor.timeOfBeat(beat)));
        final away:Float = Math.abs(value);
        final color:FlxColor = away <= 12 ? 0xFF5CE07A : (away <= 30 ? 0xFFF2C94C : 0xFFEB5757);
        front.line(x, middle, x, middle + Math.max(-1, Math.min(1, value / 60)) * (GRID_HEIGHT / 2 - 3), 3, color);
        front.disc(x, middle, 2.5, color);
      }
      beat += step;
    }
  }

  function drawChanges(meta:SongMetadata, bottom:Float):Void
  {
    final top:Float = LOOP_HEIGHT + RULER_HEIGHT;
    final last:Int = meta.timeChanges.length - 1;
    var shownUntil:Float = -1000;
    for (i => change in meta.timeChanges)
    {
      final x:Float = xOf(editor.audioTimeOf(change.timeStamp));
      if (x < -140 || x > width + 4) continue;
      final chosen:Bool = i == editor.selectedChange;
      final color:FlxColor = chosen ? CHANGE_COLOR : 0xFFB8993A;
      front.line(x, top, x, bottom, chosen ? 2 : 1, color);
      final signature:String = change.timeSignatureNum == 4 && change.timeSignatureDen == 4 ? '' : ' ${change.timeSignatureNum}/${change.timeSignatureDen}';
      final text:String = EditorUI.formatNumber(change.bpm, 2) + signature;
      final wide:Float = labels.measure(text, 13) + 12;
      final next:Float = i < last ? xOf(editor.audioTimeOf(meta.timeChanges[i + 1].timeStamp)) : width + 999;
      if (x < shownUntil && !chosen) continue;
      if (next - x < 16 && !chosen) continue;
      var flag:FlxColor = color;
      flag.alphaFloat = chosen ? 1 : 0.35;
      front.rect(x, top + 3, wide, TEMPO_HEIGHT - 6, flag);
      labels.put(text, x + 6, top + 6, chosen ? 0xFF14171F : 0xFFF1E3B4, 13);
      shownUntil = x + wide;
    }
  }

  function drawLanes():Void
  {
    for (i => lane in editor.audio.lanes)
    {
      final offset:String = i > 0 && lane.offset != 0 ? '   ${lane.offset > 0 ? '+' : ''}${EditorUI.formatNumber(lane.offset, 1)} ms' : '';
      final name:String = lane.loaded ? lane.name + (lane.files > 1 ? ' (${lane.files})' : '') + offset : '${lane.name}: none';
      final wide:Float = labels.measure(name, 13) + 10;
      front.rect(0, laneTops[i], wide, 18, 0xC014171F);
      labels.put(name, 5, laneTops[i] + 1, lane.loaded ? lane.color : 0xFF697184, 13);
      if (!lane.loaded) continue;
      final left:Float = width - 9;
      final full:Float = laneHeights[i] - 6;
      final level:Float = full * lane.level;
      front.rect(left, laneTops[i] + 3, 6, full, 0xC014171F);
      front.rect(left, laneTops[i] + 3 + full - level, 6, level, lane.clipped ? 0xFFEB5757 : (lane.level > 0.9 ? 0xFFF2C94C : 0xFF5CE07A));
      front.rect(left, laneTops[i] + 3 + full - full * lane.peakLevel, 6, 2, FlxColor.WHITE);
    }
    if (editor.moveVocals) labels.put('Drag a voice to move it', width - 16, laneTops[1] + 1, 0xFFF0A36B, 13, 1);
  }

  function drawOverview(meta:SongMetadata):Void
  {
    final scale:Float = width / Math.max(1, editor.songLength);
    for (change in meta.timeChanges)
    {
      final x:Float = editor.audioTimeOf(change.timeStamp) * scale;
      if (x > 1) front.line(x, overviewTop, x, height, 1, 0xA0FFD040);
    }
    final start:Float = meta.playData.previewStart * width;
    final end:Float = meta.playData.previewEnd * width;
    if (end > start) front.rect(start, height - 4, end - start, 4, 0xB05CE07A);
    final left:Float = Math.max(0, viewStart * scale);
    final right:Float = Math.min(width, (viewStart + viewLength) * scale);
    front.rect(left, overviewTop, right - left, OVERVIEW_HEIGHT, 0x24FFFFFF);
    front.frame(left, overviewTop + 1, Math.max(2, right - left), OVERVIEW_HEIGHT - 2, 1, 0xB0FFFFFF);
    final playhead:Float = editor.position * scale;
    front.line(playhead, overviewTop, playhead, height, 2, PLAYHEAD_COLOR);
  }

  override public function destroy():Void
  {
    point.put();
    second.put();
    super.destroy();
  }
}
#end
