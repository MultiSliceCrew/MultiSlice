package funkin.modding.psych;

import funkin.data.song.SongData.SongNoteData;

class PsychNoteRules
{
  public static final HURT_NOTE:String = 'Hurt Note';

  public static function prepare(notes:Null<Array<SongNoteData>>):Void
  {
    if (notes == null) return;
    for (note in notes)
    {
      if (note == null || note.kind != HURT_NOTE) continue;
      if (note.getMustHitNote()) PsychNoteFlags.set(note, 'ignoreNote', true);
      PsychNoteFlags.set(note, 'hitCausesMiss', true);
      PsychNoteFlags.set(note, 'lowPriority', true);
      PsychNoteFlags.set(note, 'missHealth', 0.3);
      if (funkin.play.notes.NoteColors.enabled && funkin.play.notes.NoteColors.psychRGB)
      {
        PsychNoteFlags.setRgb(note, 'rgbShader.r', 0xFF101010);
        PsychNoteFlags.setRgb(note, 'rgbShader.g', 0xFFFF0000);
        PsychNoteFlags.setRgb(note, 'rgbShader.b', 0xFF990022);
      }
    }
  }

  public static inline function active():Bool
  {
    return PsychNoteFlags.count > 0;
  }

  public static function ignored(note:Null<SongNoteData>):Bool
  {
    return active() && PsychNoteFlags.bool(note, 'ignoreNote');
  }

  public static function causesMiss(note:Null<SongNoteData>):Bool
  {
    return active() && PsychNoteFlags.bool(note, 'hitCausesMiss');
  }

  public static function blocksHit(note:Null<SongNoteData>):Bool
  {
    return active() && PsychNoteFlags.bool(note, 'blockHit');
  }

  public static function lowPriority(note:Null<SongNoteData>):Bool
  {
    return active() && PsychNoteFlags.bool(note, 'lowPriority');
  }

  public static function botSkips(note:Null<SongNoteData>):Bool
  {
    return active() && (PsychNoteFlags.bool(note, 'ignoreNote') || PsychNoteFlags.bool(note, 'blockHit') || PsychNoteFlags.bool(note, 'hitCausesMiss'));
  }

  public static function speed(note:Null<SongNoteData>):Float
  {
    if (!active()) return 1;
    final value:Float = PsychNoteFlags.float(note, 'multSpeed', 1);
    return Math.isNaN(value) ? 1 : value;
  }

  public static function hitHealth(note:Null<SongNoteData>, fallback:Float):Float
  {
    return active() ? PsychNoteFlags.float(note, 'hitHealth', fallback) : fallback;
  }

  public static function missHealth(note:Null<SongNoteData>, fallback:Float):Float
  {
    if (!active() || !PsychNoteFlags.has(note, 'missHealth')) return fallback;
    return -PsychNoteFlags.float(note, 'missHealth', -fallback);
  }
}
