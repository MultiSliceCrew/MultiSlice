package funkin.ui.debug.modchart;

import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import haxe.ui.backend.flixel.HiResFlxText;
import flixel.util.FlxColor;
import funkin.play.modchart.ModchartData.ModchartEventData;
import openfl.display.BitmapData;
import openfl.geom.Rectangle;

class ModchartTimelineView extends FlxSpriteGroup
{
  public static final LABEL_WIDTH:Int = 120;

  public static final RULER_HEIGHT:Int = 20;

  public static final ROW_HEIGHT:Int = 26;

  static final COLOR_BACKGROUND:FlxColor = 0xEE101018;

  static final COLOR_LABELS:FlxColor = 0xFF1C1C28;

  static final COLOR_ROW_ALT:FlxColor = 0xFF161620;

  static final COLOR_BEAT:FlxColor = 0xFF3A3A4E;

  static final COLOR_BAR:FlxColor = 0xFF5C5C7A;

  static final COLOR_PLAYHEAD:FlxColor = 0xFFFFD54F;

  static final COLOR_SELECTED:FlxColor = 0xFFFFFFFF;

  static final COLOR_MULTI:FlxColor = 0xFF7FD8FF;

  static final COLOR_BOX_EDGE:FlxColor = 0xFF7FD8FF;

  public static final RESIZE_HANDLE:Int = 8;

  public var viewWidth(default, null):Int;

  public var viewHeight(default, null):Int;

  public var beatsVisible:Float = 16;

  public var rowScroll:Int = 0;

  public var viewStart(default, null):Float = 0;

  public var rows(default, null):Array<String> = [];

  var canvas:FlxSprite;

  var labels:Array<FlxText> = [];

  var rulerLabels:Array<FlxText> = [];

  var rect:Rectangle = new Rectangle();

  var iconMatrix:openfl.geom.Matrix = new openfl.geom.Matrix();

  var laneIcons:Map<String, Null<BitmapData>> = new Map();

  static final ICON_SIZE:Int = 16;

  public function new(x:Float, y:Float, width:Int, height:Int)
  {
    super(x, y);
    viewWidth = width;
    viewHeight = height;
    canvas = new FlxSprite().makeGraphic(width, height, FlxColor.TRANSPARENT, true);
    add(canvas);
  }

  public var trackWidth(get, never):Float;

  function get_trackWidth():Float
  {
    return viewWidth - LABEL_WIDTH;
  }

  public var pixelsPerBeat(get, never):Float;

  function get_pixelsPerBeat():Float
  {
    return trackWidth / beatsVisible;
  }

  public var visibleRows(get, never):Int;

  function get_visibleRows():Int
  {
    return Std.int(Math.max(1, Math.floor((viewHeight - RULER_HEIGHT) / ROW_HEIGHT)));
  }

  public function containsPoint(px:Float, py:Float):Bool
  {
    return px >= x && px < x + viewWidth && py >= y && py < y + viewHeight;
  }

  public function isInTrack(px:Float, py:Float):Bool
  {
    return containsPoint(px, py) && px >= x + LABEL_WIDTH;
  }

  public function beatAt(px:Float):Float
  {
    return viewStart + (px - x - LABEL_WIDTH) / pixelsPerBeat;
  }

  public function xForBeat(beat:Float):Float
  {
    return LABEL_WIDTH + (beat - viewStart) * pixelsPerBeat;
  }

  public function rowAt(py:Float):Int
  {
    final local:Float = py - y - RULER_HEIGHT;
    if (local < 0) return -1;
    final index:Int = Std.int(local / ROW_HEIGHT) + rowScroll;
    return index < rows.length ? index : -1;
  }

  public function updateRows(events:Array<ModchartEventData>, ?selected:ModchartEventData):Void
  {
    rows = [];
    for (event in events)
    {
      if (!rows.contains(event.modifier)) rows.push(event.modifier);
    }
    if (selected != null && !rows.contains(selected.modifier)) rows.push(selected.modifier);
    final maxScroll:Int = Std.int(Math.max(0, rows.length - visibleRows));
    if (rowScroll > maxScroll) rowScroll = maxScroll;
    if (rowScroll < 0) rowScroll = 0;
  }

  public function ensureRowVisible(modifier:String):Void
  {
    final index:Int = rows.indexOf(modifier);
    if (index < 0) return;
    if (index < rowScroll) rowScroll = index;
    if (index >= rowScroll + visibleRows) rowScroll = index - visibleRows + 1;
  }

  public function eventAt(px:Float, py:Float, events:Array<ModchartEventData>):Null<ModchartEventData>
  {
    if (!isInTrack(px, py)) return null;
    final row:Int = rowAt(py);
    if (row < 0) return null;
    final modifier:String = rows[row];
    final localX:Float = px - x;
    var best:Null<ModchartEventData> = null;
    var i:Int = events.length - 1;
    while (i >= 0)
    {
      final event:ModchartEventData = events[i];
      i--;
      if (event.modifier != modifier) continue;
      final start:Float = xForBeat(event.beat);
      final end:Float = Math.max(start + 12, xForBeat(event.beat + event.duration));
      if (localX >= start - 6 && localX <= end + 2)
      {
        best = event;
        break;
      }
    }
    return best;
  }

  /**
   * True when `px` is on the right edge of the event, where dragging changes its duration.
   */
  public function isOnEventEnd(px:Float, event:ModchartEventData, grab:Float = 10):Bool
  {
    final localX:Float = px - x;
    final end:Float = Math.max(xForBeat(event.beat) + 12, xForBeat(event.beat + event.duration));
    return event.duration > 0 && localX >= end - grab && localX <= end + grab * 0.5;
  }

  /**
   * The events whose row and time are inside the rectangle, in view coordinates.
   */
  public function eventsInBox(x1:Float, y1:Float, x2:Float, y2:Float, events:Array<ModchartEventData>):Array<ModchartEventData>
  {
    final left:Float = Math.min(x1, x2) - x;
    final right:Float = Math.max(x1, x2) - x;
    final top:Float = Math.min(y1, y2) - y;
    final bottom:Float = Math.max(y1, y2) - y;
    final result:Array<ModchartEventData> = [];
    for (event in events)
    {
      final row:Int = rows.indexOf(event.modifier) - rowScroll;
      if (row < 0 || row >= visibleRows) continue;
      final rowTop:Float = RULER_HEIGHT + row * ROW_HEIGHT;
      if (rowTop + ROW_HEIGHT < top || rowTop > bottom) continue;
      final start:Float = xForBeat(event.beat);
      final end:Float = Math.max(start + 8, xForBeat(event.beat + event.duration));
      if (end < left || start > right) continue;
      result.push(event);
    }
    return result;
  }

  public function redraw(events:Array<ModchartEventData>, currentBeat:Float, selected:Null<ModchartEventData>, ?selection:Array<ModchartEventData>,
      ?box:Array<Float>):Void
  {
    viewStart = currentBeat - beatsVisible * 0.25;
    final bitmap = canvas.pixels;

    fill(0, 0, viewWidth, viewHeight, COLOR_BACKGROUND);
    fill(0, 0, LABEL_WIDTH, viewHeight, COLOR_LABELS);

    final rowCount:Int = visibleRows;
    for (i in 0...rowCount)
    {
      if (i % 2 == 1) fill(LABEL_WIDTH, RULER_HEIGHT + i * ROW_HEIGHT, trackWidth, ROW_HEIGHT, COLOR_ROW_ALT);
    }

    final firstBeat:Int = Math.floor(viewStart);
    final lastBeat:Int = Math.ceil(viewStart + beatsVisible);
    final labelEvery:Int = beatsVisible > 48 ? 8 : (beatsVisible > 24 ? 4 : (beatsVisible > 12 ? 2 : 1));
    var rulerIndex:Int = 0;
    for (beat in firstBeat...lastBeat + 1)
    {
      final bx:Float = xForBeat(beat);
      if (bx < LABEL_WIDTH || bx >= viewWidth) continue;
      final strong:Bool = beat % 4 == 0;
      fill(bx, strong ? 0 : RULER_HEIGHT / 2, strong ? 2 : 1, viewHeight, strong ? COLOR_BAR : COLOR_BEAT);
      if (beat >= 0 && beat % labelEvery == 0)
      {
        final label:FlxText = getRulerLabel(rulerIndex++);
        label.text = Std.string(beat);
        label.x = x + bx + 3;
        label.y = y + 2;
        label.visible = true;
      }
    }
    for (i in rulerIndex...rulerLabels.length) rulerLabels[i].visible = false;

    for (event in events)
    {
      final row:Int = rows.indexOf(event.modifier) - rowScroll;
      if (row < 0 || row >= rowCount) continue;
      final start:Float = xForBeat(event.beat);
      final width:Float = Math.max(8, event.duration * pixelsPerBeat);
      if (start + width < LABEL_WIDTH || start > viewWidth) continue;
      final top:Float = RULER_HEIGHT + row * ROW_HEIGHT + 3;
      final height:Float = ROW_HEIGHT - 6;
      final color:FlxColor = getTargetColor(event.target);
      final inSelection:Bool = selection != null && selection.contains(event);
      if (event == selected) fill(start - 2, top - 2, width + 4, height + 4, COLOR_SELECTED);
      else if (inSelection) fill(start - 2, top - 2, width + 4, height + 4, COLOR_MULTI);
      fill(start, top, width, height, color);
      fill(start, top, 3, height, color.getLightened(0.5));
      drawEaseCurve(event.ease, start, top, width, height, color.getDarkened(0.45));
      drawLaneIcon(event.lane, start + 5, top + (height - ICON_SIZE) / 2, width - 6);
      if ((event == selected || inSelection) && event.duration > 0 && width > RESIZE_HANDLE * 2)
        fill(start + width - RESIZE_HANDLE / 2, top + 3, RESIZE_HANDLE / 2, height - 6, color.getLightened(0.7));
    }

    final playheadX:Float = xForBeat(currentBeat);
    fill(playheadX - 1, 0, 3, viewHeight, COLOR_PLAYHEAD);

    if (box != null && box.length == 4)
    {
      final bx:Float = Math.max(LABEL_WIDTH, Math.min(box[0], box[2]) - x);
      final by:Float = Math.max(RULER_HEIGHT, Math.min(box[1], box[3]) - y);
      final bw:Float = Math.min(viewWidth, Math.max(box[0], box[2]) - x) - bx;
      final bh:Float = Math.min(viewHeight, Math.max(box[1], box[3]) - y) - by;
      if (bw > 0 && bh > 0)
      {
        fill(bx, by, bw, 1, COLOR_BOX_EDGE);
        fill(bx, by + bh - 1, bw, 1, COLOR_BOX_EDGE);
        fill(bx, by, 1, bh, COLOR_BOX_EDGE);
        fill(bx + bw - 1, by, 1, bh, COLOR_BOX_EDGE);
      }
    }

    for (i in 0...labels.length) labels[i].visible = false;
    for (i in 0...rowCount)
    {
      final index:Int = i + rowScroll;
      if (index >= rows.length) break;
      final label:FlxText = getRowLabel(i);
      label.text = rows[index];
      label.x = x + 6;
      label.y = y + RULER_HEIGHT + i * ROW_HEIGHT + 5;
      label.visible = true;
    }

    canvas.dirty = true;
    bitmap.lock();
    bitmap.unlock();
  }

  public static function getTargetColor(target:String):FlxColor
  {
    return switch (target)
    {
      case 'opponent': 0xFFEF5350;
      case 'both': 0xFFAB47BC;
      default: 0xFF4FC3F7;
    }
  }

  function drawEaseCurve(ease:String, left:Float, top:Float, width:Float, height:Float, color:FlxColor):Void
  {
    if (width < 24 || ease == 'instant') return;
    final func = funkin.play.modchart.ModchartEase.get(ease);
    final inner:Float = height - 4;
    final step:Float = 2;
    var px:Float = 0;
    while (px <= width)
    {
      final eased:Float = Math.max(-0.2, Math.min(1.2, func(px / width)));
      fill(left + px, top + 2 + inner * (1 - eased), step, 2, color);
      px += step;
    }
  }

  function drawLaneIcon(lane:Int, ix:Float, iy:Float, room:Float):Void
  {
    if (room < ICON_SIZE) return;
    final icon:Null<BitmapData> = getLaneIcon(lane);
    if (icon == null) return;
    final scale:Float = ICON_SIZE / icon.width;
    iconMatrix.identity();
    iconMatrix.scale(scale, scale);
    iconMatrix.translate(Math.round(ix), Math.round(iy));
    rect.setTo(0, 0, viewWidth, viewHeight);
    canvas.pixels.draw(icon, iconMatrix, null, null, rect, true);
  }

  function getLaneIcon(lane:Int):Null<BitmapData>
  {
    final path:String = ModchartEditorState.laneIconPath(lane, false);
    if (laneIcons.exists(path)) return laneIcons.get(path);
    final bitmap:Null<BitmapData> = openfl.utils.Assets.exists(path, IMAGE) ? openfl.utils.Assets.getBitmapData(path) : null;
    laneIcons.set(path, bitmap);
    return bitmap;
  }

  function fill(fx:Float, fy:Float, fw:Float, fh:Float, color:FlxColor):Void
  {
    final left:Float = Math.max(0, fx);
    final top:Float = Math.max(0, fy);
    final right:Float = Math.min(viewWidth, fx + fw);
    final bottom:Float = Math.min(viewHeight, fy + fh);
    if (right <= left || bottom <= top) return;
    rect.setTo(left, top, right - left, bottom - top);
    canvas.pixels.fillRect(rect, color);
  }

  function getRowLabel(index:Int):FlxText
  {
    while (labels.length <= index)
    {
      final label:FlxText = new HiResFlxText(0, 0, LABEL_WIDTH - 8, '', 13);
      label.color = FlxColor.WHITE;
      label.cameras = cameras;
      labels.push(label);
      add(label);
    }
    return labels[index];
  }

  function getRulerLabel(index:Int):FlxText
  {
    while (rulerLabels.length <= index)
    {
      final label:FlxText = new HiResFlxText(0, 0, 0, '', 11);
      label.color = 0xFFB0B0C8;
      label.cameras = cameras;
      rulerLabels.push(label);
      add(label);
    }
    return rulerLabels[index];
  }
}
