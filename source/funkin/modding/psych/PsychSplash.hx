package funkin.modding.psych;

import flixel.FlxG;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.group.FlxGroup.FlxTypedGroup;
import funkin.data.song.SongData.SongNoteData;
import funkin.graphics.FunkinSprite;
import funkin.play.PlayState;
import funkin.play.notes.Strumline;

class PsychSplash
{
  public static final TEXTURE_FIELDS:Array<String> = ['noteSplashTexture', 'noteSplashData.texture'];

  public static final DISABLED_FIELDS:Array<String> = ['noteSplashDisabled', 'noteSplashData.disabled'];

  public static final EXTRA_FIELDS:Array<String> = ['noteSplashData.a', 'noteSplashHue', 'noteSplashSat', 'noteSplashBrt'];

  static final COLORS:Array<String> = ['purple', 'blue', 'green', 'red'];

  static final ALIASES:Array<Array<String>> = [
    ['purple', 'purp', 'left', 'pink'],
    ['blue', 'down', 'cyan'],
    ['green', 'up', 'lime'],
    ['red', 'right']
  ];

  static final DEFAULT_TEXTURES:Array<String> = ['', 'noteSplashes', 'noteSplashes/noteSplashes', 'Psych'];

  static var atlases:Map<String, Null<FlxAtlasFrames>> = [];

  static var group:Null<FlxTypedGroup<FunkinSprite>> = null;

  public static function isField(field:String):Bool
  {
    return TEXTURE_FIELDS.contains(field) || DISABLED_FIELDS.contains(field) || EXTRA_FIELDS.contains(field);
  }

  public static function reset():Void
  {
    atlases = [];
    group = null;
  }

  public static function disabled(note:Null<SongNoteData>):Bool
  {
    for (field in DISABLED_FIELDS)
    {
      if (PsychNoteFlags.has(note, field) && PsychNoteFlags.get(note, field) == true) return true;
    }
    return false;
  }

  public static function textureOf(note:Null<SongNoteData>):Null<String>
  {
    for (field in TEXTURE_FIELDS)
    {
      if (!PsychNoteFlags.has(note, field)) continue;
      final value:Dynamic = PsychNoteFlags.get(note, field);
      if (value == null) continue;
      final texture:String = Std.string(value);
      if (!DEFAULT_TEXTURES.contains(texture)) return texture;
    }
    return null;
  }

  public static function alphaOf(note:Null<SongNoteData>):Float
  {
    if (!PsychNoteFlags.has(note, 'noteSplashData.a')) return 0.6;
    final value:Float = Std.parseFloat(Std.string(PsychNoteFlags.get(note, 'noteSplashData.a')));
    return Math.isNaN(value) ? 0.6 : value;
  }

  public static function handleHit(game:PlayState, strumline:Strumline, note:SongNoteData):Bool
  {
    if (disabled(note)) return true;
    final texture:Null<String> = textureOf(note);
    if (texture == null) return false;
    return play(game, strumline, note.getDirection(), texture, alphaOf(note));
  }

  public static function atlas(texture:String):Null<FlxAtlasFrames>
  {
    if (atlases.exists(texture)) return atlases.get(texture);
    var frames:Null<FlxAtlasFrames> = null;
    try
    {
      final loader:FunkinSprite = new FunkinSprite();
      loader.loadSparrow(funkin.modding.lua.LuaFunctions.imageKey(texture));
      frames = Std.downcast(loader.frames, FlxAtlasFrames);
      if (frames != null && frames.parent != null) frames.parent.destroyOnNoUse = false;
    }
    catch (e:Dynamic)
    {
      frames = null;
    }
    atlases.set(texture, frames);
    return frames;
  }

  public static function prefixesFor(frames:FlxAtlasFrames, direction:Int):Array<String>
  {
    final names:Array<String> = [];
    for (frame in frames.frames)
    {
      if (frame.name == null) continue;
      final name:String = ~/[0-9]+$/.replace(frame.name, '');
      if (!names.contains(name)) names.push(name);
    }
    final result:Array<String> = [];
    final aliases:Array<String> = ALIASES[direction % 4];
    for (name in names)
    {
      final lower:String = name.toLowerCase();
      for (alias in aliases)
      {
        if (lower.indexOf(alias) != -1 && !result.contains(name))
        {
          result.push(name);
          break;
        }
      }
    }
    return result;
  }

  public static function translatePrefix(frames:FlxAtlasFrames, prefix:String):Null<String>
  {
    final lower:String = prefix.toLowerCase();
    for (direction in 0...4)
    {
      for (alias in ALIASES[direction])
      {
        if (lower.indexOf(alias) == -1) continue;
        final options:Array<String> = prefixesFor(frames, direction);
        if (options.length > 0) return options[0];
      }
    }
    return null;
  }

  public static function play(game:PlayState, strumline:Strumline, direction:Int, texture:String, alpha:Float = 0.6):Bool
  {
    final frames:Null<FlxAtlasFrames> = atlas(texture);
    if (frames == null) return false;
    final prefixes:Array<String> = prefixesFor(frames, direction);
    if (prefixes.length == 0) return false;

    if (group == null || !game.members.contains(group))
    {
      group = new FlxTypedGroup<FunkinSprite>();
      game.add(group);
    }

    final splash:FunkinSprite = group.recycle(FunkinSprite, () -> new FunkinSprite());
    splash.frames = frames;
    splash.animation.destroyAnimations();
    final prefix:String = prefixes[FlxG.random.int(0, prefixes.length - 1)];
    splash.animation.addByPrefix('splash', prefix, 24 + FlxG.random.int(-2, 2), false);
    splash.animation.onFinish.removeAll();
    splash.animation.onFinish.add(_ -> splash.kill());
    splash.animation.play('splash', true);
    splash.updateHitbox();
    splash.antialiasing = funkin.Preferences.antialiasing;
    splash.cameras = strumline.cameras;

    final strum = strumline.getByDirection(direction);
    final swagWidth:Float = 160 * 0.7;
    splash.x = (strum != null ? strum.x : strumline.x) - swagWidth * 0.95;
    splash.y = (strum != null ? strum.y : strumline.y) - swagWidth;
    splash.offset.set(10, 10);
    splash.alpha = alpha * strumline.noteSplashAlpha * funkin.Preferences.splashOpacity / 100;
    return true;
  }
}
