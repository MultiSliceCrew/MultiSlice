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

  public static final EXTRA_FIELDS:Array<String> = [
    'noteSplashData.a', 'noteSplashData.r', 'noteSplashData.g', 'noteSplashData.b', 'noteSplashData.useRGBShader', 'noteSplashHue', 'noteSplashSat',
    'noteSplashBrt'
  ];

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

  static var configs:Map<String, Null<SplashConfig>> = [];

  public static function config(texture:String):Null<SplashConfig>
  {
    if (configs.exists(texture)) return configs.get(texture);
    var result:Null<SplashConfig> = null;
    try
    {
      final path:String = funkin.assets.Paths.image(funkin.modding.psych.PsychImages.key(texture), false).toString();
      final jsonPath:String = haxe.io.Path.withExtension(path, 'json');
      final txtPath:String = haxe.io.Path.withExtension(path, 'txt');
      if (openfl.utils.Assets.exists(jsonPath)) result = readJson(funkin.util.file.JsonUtil.parseLenient(openfl.utils.Assets.getText(jsonPath)));
      if (result == null && openfl.utils.Assets.exists(txtPath))
      {
        final lines:Array<String> = [
          for (line in openfl.utils.Assets.getText(txtPath).split('\n')) if (StringTools.trim(line).length > 0) StringTools.trim(line)
        ];
        if (lines.length > 0)
        {
          final fps:Array<String> = lines.length > 1 ? lines[1].split(' ') : [];
          final minFps:Null<Int> = fps.length > 0 ? Std.parseInt(fps[0]) : null;
          final maxFps:Null<Int> = fps.length > 1 ? Std.parseInt(fps[1]) : null;
          final offsets:Array<Array<Float>> = [];
          for (i in 2...lines.length)
          {
            final parts:Array<String> = lines[i].split(' ');
            final x:Float = Std.parseFloat(parts[0]);
            final y:Float = parts.length > 1 ? Std.parseFloat(parts[1]) : 0;
            offsets.push([Math.isNaN(x) ? 0 : x, Math.isNaN(y) ? 0 : y]);
          }
          result = {
            anim: lines[0],
            minFps: minFps ?? 22,
            maxFps: maxFps ?? (minFps ?? 26),
            offsets: offsets
          };
        }
      }
    }
    catch (e:Dynamic)
    {
      result = null;
    }
    configs.set(texture, result);
    return result;
  }

  public static function readJson(raw:Dynamic):Null<SplashConfig>
  {
    final list:Dynamic = raw == null ? null : Reflect.field(raw, 'animations');
    if (list == null) return null;
    final variants:Array<Array<SplashVariant>> = [for (i in 0...4) []];
    for (key in Reflect.fields(list))
    {
      final entry:Dynamic = Reflect.field(list, key);
      if (entry == null) continue;
      final prefix:String = PsychChartConverter.stringField(entry, 'prefix', '');
      if (prefix.length == 0) continue;
      final fps:Array<Float> = PsychDataConverter.floats(Reflect.field(entry, 'fps'), [22, 26]);
      final indices:Dynamic = Reflect.field(entry, 'indices');
      final data:Int = Std.int(PsychChartConverter.floatField(entry, 'noteData', 0));
      variants[((data % 4) + 4) % 4].push({
        prefix: prefix,
        minFps: Std.int(Math.max(0, Math.min(fps[0], fps[1]))),
        maxFps: Std.int(Math.max(0, Math.max(fps[0], fps[1]))),
        offsets: PsychDataConverter.floats(Reflect.field(entry, 'offsets'), [0, 0]),
        indices: Std.isOfType(indices, Array) ? [for (index in (indices : Array<Dynamic>)) Std.int(PsychChartConverter.toFloat(index, 0))] : []
      });
    }
    if (!Lambda.exists(variants, group -> group.length > 0)) return null;
    final scale:Float = PsychChartConverter.floatField(raw, 'scale', 1);
    final colors:Dynamic = Reflect.field(raw, 'rgb');
    return {
      anim: '',
      minFps: 22,
      maxFps: 26,
      offsets: [],
      variants: variants,
      scale: scale <= 0 ? 1 : scale,
      rgb: Reflect.field(raw, 'allowRGB') != false,
      colors: Std.isOfType(colors, Array) ? colors : null
    };
  }

  static function colorShader(config:SplashConfig, direction:Int, note:Null<SongNoteData>):Null<funkin.play.notes.NoteColors.NoteColorShader>
  {
    if (config.rgb != true || !funkin.play.notes.NoteColors.enabled || PsychNoteFlags.get(note, 'noteSplashData.useRGBShader') == false) return null;
    final shader = funkin.play.notes.NoteColors.customPsychShader(direction);
    final palette:Array<flixel.util.FlxColor> = [shader.r, shader.g, shader.b];
    if (config.colors != null)
    {
      for (i in 0...Std.int(Math.min(3, config.colors.length)))
      {
        final entry:Dynamic = config.colors[i];
        if (entry == null) continue;
        final channel = (name:String, fallback:Int) ->
        {
          final value:Float = PsychChartConverter.floatField(entry, name, -1);
          return value < 0 ? fallback : Std.int(Math.min(255, value));
        };
        palette[i] = flixel.util.FlxColor.fromRGB(channel('r', palette[i].red), channel('g', palette[i].green), channel('b', palette[i].blue));
      }
    }
    for (i => name in ['r', 'g', 'b'])
    {
      final value:Dynamic = PsychNoteFlags.get(note, 'noteSplashData.$name');
      if (value == null || value == -1) continue;
      palette[i] = Std.isOfType(value, String) ? flixel.util.FlxColor.parse(value, palette[i]) : flixel.util.FlxColor.fromInt(Std.int(value) | 0xFF000000);
    }
    shader.setPalette(palette[0], palette[1], palette[2]);
    return shader;
  }

  public static function isField(field:String):Bool
  {
    return TEXTURE_FIELDS.contains(field) || DISABLED_FIELDS.contains(field) || EXTRA_FIELDS.contains(field);
  }

  public static function reset():Void
  {
    atlases = [];
    configs = [];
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
    return play(game, strumline, note.getDirection(), texture, alphaOf(note), note);
  }

  public static function atlas(texture:String):Null<FlxAtlasFrames>
  {
    if (atlases.exists(texture)) return atlases.get(texture);
    var frames:Null<FlxAtlasFrames> = null;
    try
    {
      final loader:FunkinSprite = new FunkinSprite();
      loader.loadSparrow(funkin.modding.psych.PsychImages.key(texture));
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

  public static function play(game:PlayState, strumline:Strumline, direction:Int, texture:String, alpha:Float = 0.6, ?note:SongNoteData):Bool
  {
    final frames:Null<FlxAtlasFrames> = atlas(texture);
    if (frames == null) return false;
    final splashConfig:Null<SplashConfig> = config(texture);
    final options:Null<Array<SplashVariant>> = splashConfig?.variants == null ? null : splashConfig.variants[direction % 4];
    final chosen:Null<SplashVariant> = options == null || options.length == 0 ? null : options[FlxG.random.int(0, options.length - 1)];
    final prefixes:Array<String> = chosen != null ? [chosen.prefix] : prefixesFor(frames, direction);
    if (prefixes.length == 0) return false;

    if (group == null || !game.members.contains(group))
    {
      group = new FlxTypedGroup<FunkinSprite>();
      game.add(group);
    }

    final splash:FunkinSprite = group.recycle(FunkinSprite, () -> new FunkinSprite());
    splash.frames = frames;
    splash.animation.destroyAnimations();
    final variant:Int = FlxG.random.int(0, prefixes.length - 1);
    final prefix:String = prefixes[variant];
    final minFps:Int = chosen?.minFps ?? splashConfig?.minFps ?? 22;
    final maxFps:Int = Std.int(Math.max(minFps, chosen?.maxFps ?? splashConfig?.maxFps ?? 26));
    final frameRate:Int = FlxG.random.int(minFps, maxFps);
    if (chosen != null && chosen.indices.length > 0) splash.animation.addByIndices('splash', prefix, chosen.indices, '', frameRate, false);
    else
      splash.animation.addByPrefix('splash', prefix, frameRate, false);
    splash.shader = splashConfig == null ? null : colorShader(splashConfig, direction, note);
    final size:Float = splashConfig?.scale ?? 1;
    splash.scale.set(size, size);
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
    if (chosen != null)
    {
      splash.offset.x += chosen.offsets[0];
      splash.offset.y += chosen.offsets[1];
    }
    else if (splashConfig != null && splashConfig.offsets.length > 0)
    {
      final animId:Int = (direction % 4) + variant * 4;
      final offsets:Array<Float> = splashConfig.offsets[Std.int(Math.min(animId, splashConfig.offsets.length - 1))];
      splash.offset.x += offsets[0];
      splash.offset.y += offsets[1];
    }
    splash.alpha = alpha * strumline.noteSplashAlpha * funkin.Preferences.splashOpacity / 100;
    return true;
  }
}

typedef SplashConfig =
{
  var anim:String;
  var minFps:Int;
  var maxFps:Int;
  var offsets:Array<Array<Float>>;
  var ?variants:Array<Array<SplashVariant>>;
  var ?scale:Float;
  var ?rgb:Bool;
  var ?colors:Array<Dynamic>;
}

typedef SplashVariant =
{
  var prefix:String;
  var minFps:Int;
  var maxFps:Int;
  var offsets:Array<Float>;
  var indices:Array<Int>;
}
