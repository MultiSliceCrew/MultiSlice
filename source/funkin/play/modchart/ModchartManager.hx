package funkin.play.modchart;

import funkin.play.modchart.ModchartData.ModchartFileData;
import funkin.play.notes.NoteSprite;
import funkin.play.notes.Strumline;
import funkin.play.notes.StrumlineNote;
import funkin.play.notes.SustainTrail;

class ModchartManager
{
  public var timeline(default, null):ModchartTimeline;

  public var data(default, null):ModchartFileData;

  public var enabled:Bool = true;

  var strumlines:Array<Null<Strumline>>;

  var values:Map<String, Float> = [];

  public function new(data:ModchartFileData, opponent:Null<Strumline>, player:Null<Strumline>)
  {
    this.data = data;
    this.timeline = new ModchartTimeline(data);
    this.strumlines = [opponent, player];
  }

  public function setData(data:ModchartFileData):Void
  {
    this.data = data;
    timeline.rebuild(data);
  }

  public function refresh():Void
  {
    timeline.rebuild(data);
  }

  public function setStrumlines(opponent:Null<Strumline>, player:Null<Strumline>):Void
  {
    strumlines = [opponent, player];
  }

  public function update(beat:Float):Void
  {
    if (!enabled) return;
    for (index in 0...strumlines.length)
    {
      final strumline:Null<Strumline> = strumlines[index];
      if (strumline == null) continue;
      applyToStrumline(index, strumline, beat);
    }
  }

  public function reset():Void
  {
    for (strumline in strumlines)
    {
      if (strumline == null) continue;
      for (lane in 0...ModchartTimeline.LANE_COUNT)
      {
        final strum:Null<StrumlineNote> = strumline.strumlineNotes.members[lane];
        if (strum == null) continue;
        strum.x -= strum.modchartX;
        strum.y -= strum.modchartY;
        strum.modchartX = 0;
        strum.modchartY = 0;
        strum.angle = 0;
        if (!Math.isNaN(strum.modchartBaseScaleX)) strum.scale.set(strum.modchartBaseScaleX, strum.modchartBaseScaleY);
      }
      for (note in strumline.notes.members)
      {
        if (note == null) continue;
        note.x -= note.modchartX;
        note.modchartX = 0;
        note.angle = 0;
        if (!Math.isNaN(note.modchartBaseScaleX)) note.scale.set(note.modchartBaseScaleX, note.modchartBaseScaleY);
      }
      for (holdNote in strumline.holdNotes.members)
      {
        if (holdNote == null) continue;
        holdNote.x -= holdNote.modchartX;
        holdNote.modchartX = 0;
      }
    }
  }

  inline function value(strumIndex:Int, lane:Int, modifier:String, beat:Float):Float
  {
    return timeline.getValue(strumIndex, lane, modifier, beat);
  }

  inline function has(strumIndex:Int, lane:Int, modifier:String):Bool
  {
    return timeline.hasTrack(strumIndex, lane, modifier);
  }

  function applyToStrumline(strumIndex:Int, strumline:Strumline, beat:Float):Void
  {
    final time:Float = beat * Math.PI / 2;
    final size:Float = Strumline.STRUMLINE_SIZE;
    final laneCount:Int = ModchartTimeline.LANE_COUNT;

    final baseX:Array<Float> = [];
    final baseY:Array<Float> = [];
    for (lane in 0...laneCount)
    {
      final strum:Null<StrumlineNote> = strumline.strumlineNotes.members[lane];
      baseX.push(strum == null ? 0 : strum.x - strum.modchartX);
      baseY.push(strum == null ? 0 : strum.y - strum.modchartY);
    }
    final spacing:Float = laneCount > 1 ? baseX[1] - baseX[0] : size;
    final centerX:Float = (baseX[0] + baseX[laneCount - 1]) / 2;

    for (lane in 0...laneCount)
    {
      final strum:Null<StrumlineNote> = strumline.strumlineNotes.members[lane];
      if (strum == null) continue;

      final offsetX:Float = value(strumIndex, lane, 'x', beat);
      final offsetY:Float = value(strumIndex, lane, 'y', beat);
      final drunk:Float = value(strumIndex, lane, 'drunk', beat);
      final tipsy:Float = value(strumIndex, lane, 'tipsy', beat);
      final tornado:Float = value(strumIndex, lane, 'tornado', beat);
      final bumpy:Float = value(strumIndex, lane, 'bumpy', beat);
      final wave:Float = value(strumIndex, lane, 'wave', beat);
      final zigzag:Float = value(strumIndex, lane, 'zigzag', beat);
      final square:Float = value(strumIndex, lane, 'square', beat);
      final bounce:Float = value(strumIndex, lane, 'beat', beat);
      final invert:Float = value(strumIndex, lane, 'invert', beat);
      final flip:Float = value(strumIndex, lane, 'flip', beat);
      final rotate:Float = value(strumIndex, lane, 'rotate', beat);
      final reverse:Float = value(strumIndex, lane, 'reverse', beat);
      final speed:Float = value(strumIndex, lane, 'speed', beat);

      final tipsyY:Float = tipsy == 0 ? 0 : tipsy * Math.cos(time * 1.2 + lane * 1.8) * size * 0.4;
      final beatX:Float = bounce == 0 ? 0 : bounce * getBeatBounce(beat) * size * 0.3;
      final invertX:Float = invert == 0 ? 0 : invert * spacing * (lane % 2 == 0 ? 1 : -1);
      final flipX:Float = flip == 0 ? 0 : flip * spacing * (laneCount - 1 - 2 * lane);

      var rotateX:Float = 0;
      var rotateY:Float = 0;
      if (rotate != 0)
      {
        final radians:Float = rotate * Math.PI / 180;
        final relative:Float = baseX[lane] + invertX + flipX - centerX;
        rotateX = relative * Math.cos(radians) - relative;
        rotateY = relative * Math.sin(radians);
      }

      final reverseY:Float = reverse == 0 ? 0 : reverse * (FlxG.height - 2 * baseY[lane] - size);

      final laneX:Float = offsetX + beatX + invertX + flipX + rotateX;
      final laneY:Float = offsetY + tipsyY + rotateY + reverseY;

      final strumX:Float = laneX + pathX(drunk, tornado, zigzag, square, time, lane, 0, size);
      final strumY:Float = laneY;
      strum.x += strumX - strum.modchartX;
      strum.y += strumY - strum.modchartY;
      strum.modchartX = strumX;
      strum.modchartY = strumY;

      final hasAngle:Bool = has(strumIndex, lane, 'angle');
      final angle:Float = hasAngle ? value(strumIndex, lane, 'angle', beat) : 0;
      if (hasAngle) strum.angle = angle;

      final hasAlpha:Bool = has(strumIndex, lane, 'alpha');
      final alpha:Float = hasAlpha ? clamp01(value(strumIndex, lane, 'alpha', beat)) : 1;
      if (hasAlpha) strum.alpha = alpha;

      if (has(strumIndex, lane, 'scale'))
      {
        if (Math.isNaN(strum.modchartBaseScaleX))
        {
          strum.modchartBaseScaleX = strum.scale.x;
          strum.modchartBaseScaleY = strum.scale.y;
        }
        final scale:Float = value(strumIndex, lane, 'scale', beat);
        strum.scale.set(strum.modchartBaseScaleX * scale, strum.modchartBaseScaleY * scale);
      }

      final hasConfusion:Bool = has(strumIndex, lane, 'confusion');
      final hasDizzy:Bool = has(strumIndex, lane, 'dizzy');
      final noteAngleBase:Float = angle + (hasConfusion ? value(strumIndex, lane, 'confusion', beat) : 0);
      final dizzy:Float = hasDizzy ? value(strumIndex, lane, 'dizzy', beat) : 0;

      final hasNoteScale:Bool = has(strumIndex, lane, 'noteScale');
      final noteScale:Float = hasNoteScale ? value(strumIndex, lane, 'noteScale', beat) : 1;

      final stealth:Float = value(strumIndex, lane, 'stealth', beat);
      final hidden:Float = value(strumIndex, lane, 'hidden', beat);
      final sudden:Float = value(strumIndex, lane, 'sudden', beat);
      final changesNoteAlpha:Bool = hasAlpha || stealth != 0 || hidden != 0 || sudden != 0;

      @:privateAccess
      final noteOriginY:Float = strumline.y - Strumline.INITIAL_OFFSET;
      final direction:Float = (1 - 2 * reverse) * speed;
      final movesNotesY:Bool = !strumline.customPositionData;

      for (note in strumline.notes.members)
      {
        if (note == null || !note.alive) continue;
        if ((note.direction : Int) % laneCount != lane) continue;

        final distance:Float = note.y - noteOriginY;
        final scaled:Float = distance * direction;

        if (movesNotesY)
        {
          var noteY:Float = noteOriginY + scaled + laneY;
          if (bumpy != 0) noteY += bumpy * Math.sin(distance * 0.03) * size * 0.4;
          if (wave != 0) noteY += wave * Math.sin(time + distance * 0.01) * size * 0.3;
          note.y = noteY;
        }

        final noteX:Float = laneX + pathX(drunk, tornado, zigzag, square, time, lane, distance, size);
        note.x += noteX - note.modchartX;
        note.modchartX = noteX;

        if (hasAngle || hasConfusion || hasDizzy) note.angle = noteAngleBase + dizzy * beat * 360;

        if (hasNoteScale)
        {
          if (Math.isNaN(note.modchartBaseScaleX))
          {
            note.modchartBaseScaleX = note.scale.x;
            note.modchartBaseScaleY = note.scale.y;
          }
          note.scale.set(note.modchartBaseScaleX * noteScale, note.modchartBaseScaleY * noteScale);
        }

        if (changesNoteAlpha && !note.handledMiss)
        {
          note.alpha = alpha * getVisibility(Math.abs(distance), stealth, hidden, sudden);
        }
      }

      for (holdNote in strumline.holdNotes.members)
      {
        if (holdNote == null || !holdNote.alive) continue;
        if ((holdNote.noteDirection : Int) % laneCount != lane) continue;
        holdNote.x += strumX - holdNote.modchartX;
        holdNote.modchartX = strumX;
        if (changesNoteAlpha && !holdNote.missedNote) holdNote.alpha = alpha * clamp01(1 - stealth);
      }
    }
  }

  static function pathX(drunk:Float, tornado:Float, zigzag:Float, square:Float, time:Float, lane:Int, distance:Float, size:Float):Float
  {
    var result:Float = 0;
    if (drunk != 0) result += drunk * Math.cos(time + lane * 0.2 + distance * 0.0075) * size * 0.5;
    if (tornado != 0) result += tornado * Math.sin(distance * 0.012 + lane * Math.PI / 2) * size * 0.75;
    if (zigzag != 0) result += zigzag * triangle(distance / (size * 2)) * size * 0.5;
    if (square != 0) result += square * (Math.floor(distance / (size * 1.5)) % 2 == 0 ? 1 : -1) * size * 0.4;
    return result;
  }

  static function triangle(position:Float):Float
  {
    final fraction:Float = position - Math.floor(position);
    return fraction < 0.5 ? fraction * 4 - 1 : 3 - fraction * 4;
  }

  static function getVisibility(distance:Float, stealth:Float, hidden:Float, sudden:Float):Float
  {
    var visibility:Float = 1 - stealth;
    if (hidden != 0)
    {
      final fade:Float = clamp01((distance - 120) / 160);
      visibility *= 1 - hidden * (1 - fade);
    }
    if (sudden != 0)
    {
      final fade:Float = clamp01((420 - distance) / 160);
      visibility *= 1 - sudden * (1 - fade);
    }
    return clamp01(visibility);
  }

  static function getBeatBounce(beat:Float):Float
  {
    final whole:Int = Math.floor(beat);
    final fraction:Float = beat - whole;
    final strength:Float = (1 - fraction) * (1 - fraction);
    return whole % 2 == 0 ? strength : -strength;
  }

  static function clamp01(value:Float):Float
  {
    return value < 0 ? 0 : (value > 1 ? 1 : value);
  }
}
