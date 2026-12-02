package funkin.modding.psych;

import funkin.play.PlayState;
import funkin.play.notes.NoteSprite;
import funkin.play.notes.StrumlineNote;

class PsychNoteSkin
{
  public static function styleFor(skin:Null<String>):Null<String>
  {
    if (skin == null) return null;
    #if sys
    return PsychModConverter.styleForSkin(skin);
    #else
    final lower:String = StringTools.trim(skin).toLowerCase();
    if (lower == '' || lower == 'note_assets' || lower == 'noteskins/note_assets') return funkin.util.Constants.DEFAULT_NOTE_STYLE;
    if (lower.indexOf('pixel') >= 0) return 'pixel';
    return null;
    #end
  }

  public static function skinOfStyle(style:Null<String>):String
  {
    if (style == null) return '';
    #if sys
    for (mod in PsychModConverter.mods)
    {
      if (mod.noteSkins == null) continue;
      for (skin => id in mod.noteSkins)
        if (id == style) return skin;
    }
    #end
    if (style == funkin.util.Constants.DEFAULT_NOTE_STYLE) return 'NOTE_assets';
    if (style == 'pixel') return 'pixelUI/NOTE_assets';
    return style;
  }

  public static function apply(target:Dynamic, skin:Null<String>):Bool
  {
    final game:Null<PlayState> = PlayState.instance;
    if (game == null) return false;
    final style:Null<String> = styleFor(skin);
    if (style == null) return false;
    final note:Null<funkin.data.song.SongData.SongNoteData> = noteOf(target);
    if (note != null)
    {
      PsychNoteFlags.set(note, 'noteStyle', style);
      if (Std.isOfType(target, NoteSprite)) refreshNote(cast target, style);
      return true;
    }
    final side:String = sideOf(target);
    if (side != 'both' && game.getNoteStyle(side) == style) return true;
    return game.setNoteStyle(style, side);
  }

  public static function noteOf(target:Dynamic):Null<funkin.data.song.SongData.SongNoteData>
  {
    if (target == null) return null;
    if (Std.isOfType(target, NoteSprite)) return (cast target : NoteSprite).noteData;
    if (Std.isOfType(target, StrumlineNote)) return null;
    if (!Reflect.hasField(target, '_note')) return null;
    return Reflect.field(target, '_note');
  }

  public static function styleOf(note:Null<funkin.data.song.SongData.SongNoteData>):Null<funkin.play.notes.notestyle.NoteStyle>
  {
    final id:Dynamic = PsychNoteFlags.get(note, 'noteStyle');
    if (id == null) return null;
    return funkin.data.notestyle.NoteStyleRegistry.instance.fetchEntry(Std.string(id));
  }

  static function refreshNote(note:NoteSprite, id:String):Void
  {
    final style:Null<funkin.play.notes.notestyle.NoteStyle> = funkin.data.notestyle.NoteStyleRegistry.instance.fetchEntry(id);
    if (style == null || note.frames == null) return;
    final scaleX:Float = note.scale.x;
    final scaleY:Float = note.scale.y;
    final oldWidth:Float = note.width;
    note.setupNoteGraphic(style);
    note.scale.set(scaleX, scaleY);
    note.updateHitbox();
    note.x -= (note.width - oldWidth) / 2;
    note.direction = note.direction;
  }

  public static function disableColors(game:PlayState):Void
  {
    if (!funkin.play.notes.NoteColors.enabled) return;
    funkin.play.notes.NoteColors.enabled = false;
    for (line in [game.playerStrumline, game.opponentStrumline])
    {
      if (line == null) continue;
      for (strum in line.strumlineNotes.members)
        if (strum != null && funkin.play.notes.NoteColors.isNoteColorShader(strum.shader)) strum.shader = null;
      for (note in line.notes.members)
        if (note != null && funkin.play.notes.NoteColors.isNoteColorShader(note.shader)) note.shader = null;
    }
  }

  public static function sideOf(target:Dynamic):String
  {
    if (Std.isOfType(target, StrumlineNote)) return (cast target : StrumlineNote).isPlayer ? 'player' : 'opponent';
    if (Std.isOfType(target, NoteSprite))
    {
      final note:NoteSprite = cast target;
      return note.noteData != null && note.noteData.getMustHitNote() ? 'player' : 'opponent';
    }
    if (target != null && Reflect.hasField(target, 'mustPress')) return Reflect.field(target, 'mustPress') == true ? 'player' : 'opponent';
    return 'both';
  }
}
