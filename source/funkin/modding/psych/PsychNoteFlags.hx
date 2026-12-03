package funkin.modding.psych;

import funkin.data.song.SongData.SongNoteData;

class PsychNoteFlags
{
  public static final FIELDS:Array<String> = [
    'noAnimation',
    'noMissAnimation',
    'ignoreNote',
    'hitCausesMiss',
    'gfNote',
    'animSuffix',
    'multAlpha',
    'hitHealth',
    'missHealth',
    'lowPriority',
    'multSpeed',
    'blockHit',
    'noteSplashTexture',
    'noteSplashDisabled',
    'noteSplashHue',
    'noteSplashSat',
    'noteSplashBrt',
    'noteSplashData.texture',
    'noteSplashData.disabled',
    'noteSplashData.a'
  ];

  static var flags:haxe.ds.ObjectMap<Dynamic, Map<String, Dynamic>> = new haxe.ds.ObjectMap();

  public static var count(default, null):Int = 0;

  public static var slowestSpeed(default, null):Float = 1;

  public static function clear():Void
  {
    PsychSplash.reset();
    flags = new haxe.ds.ObjectMap();
    count = 0;
    slowestSpeed = 1;
  }

  public static function handles(field:String):Bool
  {
    return FIELDS.contains(field);
  }

  public static function set(note:Null<SongNoteData>, field:String, value:Dynamic):Void
  {
    if (note == null) return;
    final key:Dynamic = note;
    var entry:Null<Map<String, Dynamic>> = flags.get(key);
    if (entry == null)
    {
      entry = [];
      flags.set(key, entry);
      count++;
    }
    entry.set(field, value);
    if (field == 'multSpeed')
    {
      final speed:Float = Std.parseFloat(Std.string(value));
      if (!Math.isNaN(speed) && speed > 0 && speed < slowestSpeed) slowestSpeed = Math.max(0.1, speed);
    }
  }

  public static function get(note:Null<SongNoteData>, field:String):Dynamic
  {
    if (note == null) return null;
    final entry:Null<Map<String, Dynamic>> = flags.get((note : Dynamic));
    return entry == null ? null : entry.get(field);
  }

  public static function has(note:Null<SongNoteData>, field:String):Bool
  {
    if (note == null) return false;
    final entry:Null<Map<String, Dynamic>> = flags.get((note : Dynamic));
    return entry != null && entry.exists(field);
  }

  public static function bool(note:Null<SongNoteData>, field:String):Bool
  {
    final value:Dynamic = get(note, field);
    return value == true || value == 'true';
  }

  public static function float(note:Null<SongNoteData>, field:String, fallback:Float):Float
  {
    if (!has(note, field)) return fallback;
    final value:Dynamic = get(note, field);
    if (value == null) return fallback;
    final parsed:Float = Std.isOfType(value, Float) || Std.isOfType(value, Int) ? value : Std.parseFloat(Std.string(value));
    return Math.isNaN(parsed) ? fallback : parsed;
  }

  public static function isGfNote(note:Null<SongNoteData>):Bool
  {
    if (note == null) return false;
    if (has(note, 'gfNote')) return bool(note, 'gfNote');
    return note.kind == 'GF Sing';
  }

  public static function noAnimation(note:Null<SongNoteData>):Bool
  {
    if (note == null) return false;
    return bool(note, 'noAnimation') || note.kind == 'No Animation';
  }

  public static function suffix(note:Null<SongNoteData>):String
  {
    if (note == null) return '';
    final custom:Dynamic = get(note, 'animSuffix');
    if (custom != null && Std.string(custom).length > 0)
    {
      final text:String = Std.string(custom);
      return StringTools.startsWith(text, '-') ? text.substr(1) : text;
    }
    return note.kind == 'Alt Animation' ? 'alt' : '';
  }

  public static function isRgbField(field:String):Bool
  {
    return StringTools.startsWith(field, 'rgbShader.');
  }

  public static function rgbShader(note:Null<SongNoteData>):Null<funkin.play.notes.NoteColors.NoteColorShader>
  {
    final value:Dynamic = get(note, 'rgbShader');
    return Std.isOfType(value, funkin.play.notes.NoteColors.NoteColorShader) ? value : null;
  }

  public static function rgbDisabled(note:Null<SongNoteData>):Bool
  {
    return get(note, 'rgbShader') == false;
  }

  public static function setRgb(note:Null<SongNoteData>, field:String, value:Dynamic):Null<funkin.play.notes.NoteColors.NoteColorShader>
  {
    if (note == null) return null;
    final key:String = field.substr('rgbShader.'.length);
    if (key == 'enabled')
    {
      if (value == false) set(note, 'rgbShader', false);
      else if (rgbDisabled(note)) flags.get((note : Dynamic))?.remove('rgbShader');
      return rgbShader(note);
    }
    var shader:Null<funkin.play.notes.NoteColors.NoteColorShader> = rgbShader(note);
    if (shader == null)
    {
      shader = funkin.play.notes.NoteColors.customPsychShader(note.getDirection());
      set(note, 'rgbShader', shader);
    }
    switch (key)
    {
      case 'r': shader.r = toColor(value);
      case 'g': shader.g = toColor(value);
      case 'b': shader.b = toColor(value);
      case 'mult': shader.mult = value == null ? 1 : Std.parseFloat(Std.string(value));
      default:
    }
    return shader;
  }

  public static function getRgb(note:Null<SongNoteData>, field:String):Dynamic
  {
    final key:String = field.substr('rgbShader.'.length);
    if (key == 'enabled') return !rgbDisabled(note) && funkin.play.notes.NoteColors.enabled;
    final shader:Null<funkin.play.notes.NoteColors.NoteColorShader> = rgbShader(note);
    final palette:Array<flixel.util.FlxColor> = funkin.play.notes.NoteColors.psychPalette(note?.getDirection() ?? 0);
    return switch (key)
    {
      case 'r': shader != null ? (shader.r : Int) : (palette[0] : Int);
      case 'g': shader != null ? (shader.g : Int) : (palette[1] : Int);
      case 'b': shader != null ? (shader.b : Int) : (palette[2] : Int);
      case 'mult': shader != null ? shader.mult : 1.0;
      default: null;
    };
  }

  static function toColor(value:Dynamic):flixel.util.FlxColor
  {
    if (Std.isOfType(value, String)) return flixel.util.FlxColor.parse(value, flixel.util.FlxColor.WHITE);
    return flixel.util.FlxColor.fromInt(Std.int(value) | 0xFF000000);
  }
}
