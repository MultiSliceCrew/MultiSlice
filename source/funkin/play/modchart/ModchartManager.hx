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
      }
      for (holdNote in strumline.holdNotes.members)
      {
        if (holdNote == null) continue;
        holdNote.x -= holdNote.modchartX;
        holdNote.modchartX = 0;
      }
    }
  }

  function applyToStrumline(strumIndex:Int, strumline:Strumline, beat:Float):Void
  {
    final time:Float = beat * Math.PI / 2;
    final size:Float = Strumline.STRUMLINE_SIZE;

    for (lane in 0...ModchartTimeline.LANE_COUNT)
    {
      final strum:Null<StrumlineNote> = strumline.strumlineNotes.members[lane];
      if (strum == null) continue;

      final offsetX:Float = timeline.getValue(strumIndex, lane, 'x', beat);
      final offsetY:Float = timeline.getValue(strumIndex, lane, 'y', beat);
      final drunk:Float = timeline.getValue(strumIndex, lane, 'drunk', beat);
      final tipsy:Float = timeline.getValue(strumIndex, lane, 'tipsy', beat);
      final bounce:Float = timeline.getValue(strumIndex, lane, 'beat', beat);

      final tipsyY:Float = tipsy == 0 ? 0 : tipsy * Math.cos(time * 1.2 + lane * 1.8) * size * 0.4;
      final beatX:Float = bounce == 0 ? 0 : bounce * getBeatBounce(beat) * size * 0.3;
      final strumDrunkX:Float = drunk == 0 ? 0 : drunk * Math.cos(time + lane * 0.2) * size * 0.5;

      final strumX:Float = offsetX + strumDrunkX + beatX;
      final strumY:Float = offsetY + tipsyY;
      strum.x += strumX - strum.modchartX;
      strum.y += strumY - strum.modchartY;
      strum.modchartX = strumX;
      strum.modchartY = strumY;

      final hasAngle:Bool = timeline.hasTrack(strumIndex, lane, 'angle');
      final angle:Float = hasAngle ? timeline.getValue(strumIndex, lane, 'angle', beat) : 0;
      if (hasAngle) strum.angle = angle;

      final hasAlpha:Bool = timeline.hasTrack(strumIndex, lane, 'alpha');
      final alpha:Float = hasAlpha ? clamp01(timeline.getValue(strumIndex, lane, 'alpha', beat)) : 1;
      if (hasAlpha) strum.alpha = alpha;

      if (timeline.hasTrack(strumIndex, lane, 'scale'))
      {
        if (Math.isNaN(strum.modchartBaseScaleX))
        {
          strum.modchartBaseScaleX = strum.scale.x;
          strum.modchartBaseScaleY = strum.scale.y;
        }
        final scale:Float = timeline.getValue(strumIndex, lane, 'scale', beat);
        strum.scale.set(strum.modchartBaseScaleX * scale, strum.modchartBaseScaleY * scale);
      }

      final hasConfusion:Bool = timeline.hasTrack(strumIndex, lane, 'confusion');
      final noteAngle:Float = angle + (hasConfusion ? timeline.getValue(strumIndex, lane, 'confusion', beat) : 0);
      final receptorY:Float = strum.y;

      for (note in strumline.notes.members)
      {
        if (note == null || !note.alive) continue;
        if ((note.direction : Int) % ModchartTimeline.LANE_COUNT != lane) continue;
        applyToNote(note, strumline, offsetX, beatX, offsetY + tipsyY, drunk, time, lane, receptorY, size);
        if (hasAngle || hasConfusion) note.angle = noteAngle;
        if (hasAlpha && !note.handledMiss) note.alpha = alpha;
      }

      for (holdNote in strumline.holdNotes.members)
      {
        if (holdNote == null || !holdNote.alive) continue;
        if ((holdNote.noteDirection : Int) % ModchartTimeline.LANE_COUNT != lane) continue;
        applyToHoldNote(holdNote, strumX);
        if (hasAlpha && !holdNote.missedNote) holdNote.alpha = alpha;
      }
    }
  }

  function applyToNote(note:NoteSprite, strumline:Strumline, offsetX:Float, beatX:Float, offsetY:Float, drunk:Float, time:Float, lane:Int,
      receptorY:Float, size:Float):Void
  {
    if (!strumline.customPositionData) note.y += offsetY;
    final distance:Float = note.y - receptorY;
    final drunkX:Float = drunk == 0 ? 0 : drunk * Math.cos(time + lane * 0.2 + distance * 0.0075) * size * 0.5;
    final noteX:Float = offsetX + beatX + drunkX;
    note.x += noteX - note.modchartX;
    note.modchartX = noteX;
  }

  function applyToHoldNote(holdNote:SustainTrail, offsetX:Float):Void
  {
    holdNote.x += offsetX - holdNote.modchartX;
    holdNote.modchartX = offsetX;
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
