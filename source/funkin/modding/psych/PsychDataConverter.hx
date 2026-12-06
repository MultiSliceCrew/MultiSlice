package funkin.modding.psych;

import funkin.modding.psych.PsychChartConverter.toFloat;
import haxe.Json;

using StringTools;

class PsychDataConverter
{
  public static function character(id:String, raw:Dynamic, hasAtlas:String->Bool, ?readText:String->Null<String>, ?scope:String->String):Null<String>
  {
    if (raw == null) return null;
    final scale:Float = Math.max(0.0001, toFloat(Reflect.field(raw, 'scale'), 1));
    final imageField:String = PsychChartConverter.stringField(raw, 'image', 'characters/$id');
    final images:Array<String> = [for (part in imageField.split(',')) if (part.trim().length > 0) part.trim()];
    final image:String = images.length > 0 ? images[0] : 'characters/$id';
    final position:Array<Float> = floats(Reflect.field(raw, 'position'), [0, 0]);
    final camera:Array<Float> = floats(Reflect.field(raw, 'camera_position'), [0, 0]);

    var renderType:String = 'sparrow';
    if (hasAtlas('images/$image/Animation.json')) renderType = 'animateatlas';
    else if (hasAtlas('images/$image.txt') && !hasAtlas('images/$image.xml')) renderType = 'packer';
    else if (images.length > 1) renderType = 'multisparrow';

    final animations:Array<Dynamic> = [];
    final rawAnimations:Dynamic = Reflect.field(raw, 'animations');
    if (Std.isOfType(rawAnimations, Array))
    {
      for (anim in (rawAnimations : Array<Dynamic>))
      {
        if (anim == null) continue;
        final name:String = PsychChartConverter.stringField(anim, 'anim', '');
        if (name.length == 0) continue;
        final offsets:Array<Float> = floats(Reflect.field(anim, 'offsets'), [0, 0]);
        final entry:Dynamic = {
          name: name,
          prefix: PsychChartConverter.stringField(anim, 'name', name),
          frameRate: Std.int(toFloat(Reflect.field(anim, 'fps'), 24)),
          looped: Reflect.field(anim, 'loop') == true,
          offsets: [offsets[0] / scale, offsets[1] / scale]
        };
        final indices:Dynamic = Reflect.field(anim, 'indices');
        if (Std.isOfType(indices, Array) && (indices : Array<Dynamic>).length > 0)
        {
          Reflect.setField(entry, 'frameIndices', [for (index in (indices : Array<Dynamic>)) Std.int(toFloat(index, 0))]);
        }
        if (renderType == 'multisparrow' && images.length > 1)
        {
          final atlas:Null<String> = findAtlasFor(images, PsychChartConverter.stringField(anim, 'name', name), readText);
          if (atlas != null && atlas != image) Reflect.setField(entry, 'assetPath', scope != null ? scope(atlas) : atlas);
        }
        if (renderType == 'animateatlas') Reflect.setField(entry, 'animType', 'framelabel');
        animations.push(entry);
      }
    }

    var healthIcon:String = PsychChartConverter.stringField(raw, 'healthicon', id);
    if (healthIcon.startsWith('icons/')) healthIcon = healthIcon.substr('icons/'.length);
    if (healthIcon.startsWith('icon-') && healthIcon.length > 'icon-'.length) healthIcon = healthIcon.substr('icon-'.length);
    final pixel:Bool = Reflect.field(raw, 'no_antialiasing') == true;
    final result:Dynamic = {
      version: '1.0.2',
      name: id,
      renderType: renderType,
      assetPath: scope != null ? scope(image) : image,
      scale: scale,
      isPixel: pixel,
      flipX: Reflect.field(raw, 'flip_x') == true,
      singTime: toFloat(Reflect.field(raw, 'sing_duration'), 4) * 1.1,
      danceEvery: hasAnimation(animations, 'danceLeft') && hasAnimation(animations, 'danceRight') ? 1 : 2,
      offsets: [position[0] / scale, position[1] / scale],
      cameraOffsets: camera,
      healthIcon: {
        id: healthIcon,
        isPixel: healthIcon.endsWith('-pixel'),
        flipX: false,
        scale: 1,
        offsets: [0, 25],
        shouldBop: true
      },
      animations: animations,
      startingAnimation: hasAnimation(animations, 'danceLeft') ? 'danceLeft' : 'idle'
    };
    final healthColor:Null<String> = healthBarColor(Reflect.field(raw, 'healthbar_colors'));
    if (healthColor != null) Reflect.setField(result, 'healthBarColor', healthColor);
    return Json.stringify(result, null, '  ');
  }

  static function healthBarColor(value:Dynamic):Null<String>
  {
    if (!Std.isOfType(value, Array)) return null;
    final list:Array<Dynamic> = value;
    if (list.length < 3) return null;
    final hex = (index:Int) -> StringTools.hex(Std.int(Math.max(0, Math.min(255, toFloat(list[index], 161)))), 2);
    return '#' + hex(0) + hex(1) + hex(2);
  }

  static final atlasCache:Map<String, Array<String>> = [];

  static function findAtlasFor(images:Array<String>, prefix:String, ?readText:String->Null<String>):Null<String>
  {
    if (images.length == 0) return null;
    if (readText == null) return images[0];
    for (image in images)
    {
      final path:String = 'images/$image.xml';
      var names:Null<Array<String>> = atlasCache.get(path);
      if (names == null)
      {
        names = [];
        final content:Null<String> = readText(path);
        if (content != null)
        {
          final pattern:EReg = ~/name="([^"]*)"/g;
          var position:Int = 0;
          while (pattern.matchSub(content, position))
          {
            names.push(pattern.matched(1));
            final matched = pattern.matchedPos();
            position = matched.pos + matched.len;
          }
        }
        atlasCache.set(path, names);
      }
      for (name in names)
      {
        if (name.startsWith(prefix)) return image;
      }
    }
    return images[0];
  }

  public static function clearCache():Void
  {
    atlasCache.clear();
  }

  static function hasAnimation(animations:Array<Dynamic>, name:String):Bool
  {
    for (anim in animations)
    {
      if (Reflect.field(anim, 'name') == name) return true;
    }
    return false;
  }

  public static function stage(id:String, raw:Dynamic):Null<String>
  {
    if (raw == null) return null;
    final bf:Array<Float> = floats(Reflect.field(raw, 'boyfriend'), [770, 100]);
    final gf:Array<Float> = floats(Reflect.field(raw, 'girlfriend'), [400, 130]);
    final dad:Array<Float> = floats(Reflect.field(raw, 'opponent'), [100, 100]);
    final camBf:Array<Float> = floats(Reflect.field(raw, 'camera_boyfriend'), [0, 0]);
    final camGf:Array<Float> = floats(Reflect.field(raw, 'camera_girlfriend'), [0, 0]);
    final camDad:Array<Float> = floats(Reflect.field(raw, 'camera_opponent'), [0, 0]);
    final hideGf:Bool = Reflect.field(raw, 'hide_girlfriend') == true;

    final props:Array<Dynamic> = [];
    final objects:Dynamic = Reflect.field(raw, 'objects');
    final objectCount:Int = Std.isOfType(objects, Array) ? (objects : Array<Dynamic>).length : 0;
    var gfIndex:Int = (objectCount + 1) * 10;
    var dadIndex:Int = (objectCount + 2) * 10;
    var bfIndex:Int = (objectCount + 3) * 10;
    if (Std.isOfType(objects, Array))
    {
      var order:Int = 0;
      for (object in (objects : Array<Dynamic>))
      {
        order += 10;
        if (object == null) continue;
        final type:String = PsychChartConverter.stringField(object, 'type', 'sprite');
        switch (type)
        {
          case 'gf' | 'girlfriend':
            gfIndex = order;
            continue;
          case 'dad' | 'opponent':
            dadIndex = order;
            continue;
          case 'boyfriend' | 'bf':
            bfIndex = order;
            continue;
          default:
        }
        final prop:Null<Dynamic> = stageProp(object, type, order, props.length);
        if (prop != null) props.push(prop);
      }
    }

    final result:Dynamic = {
      version: '1.0.2',
      name: id,
      cameraZoom: toFloat(Reflect.field(raw, 'defaultZoom'), 0.9),
      psychPositions: true,
      props: props,
      characters: {
        bf: stageCharacter(bf, camBf, bfIndex, 1, 1),
        gf: stageCharacter(gf, camGf, gfIndex, hideGf ? 0 : 1, 0.95),
        dad: stageCharacter(dad, camDad, dadIndex, 1, 1)
      }
    };
    final cameraSpeed:Null<Float> = Reflect.field(raw, 'camera_speed') != null ? toFloat(Reflect.field(raw, 'camera_speed'), 1) : null;
    if (cameraSpeed != null && cameraSpeed > 0 && cameraSpeed != 1) Reflect.setField(result, 'cameraSpeed', cameraSpeed);
    final directory:String = PsychChartConverter.stringField(raw, 'directory', '');
    if (directory.length > 0) Reflect.setField(result, 'directory', directory);
    return Json.stringify(result, null, '  ');
  }

  public static function isPixelStage(raw:Dynamic):Bool
  {
    if (raw == null) return false;
    final ui:String = PsychChartConverter.stringField(raw, 'stageUI', '').trim();
    if (ui.length > 0) return ui == 'pixel' || ui.endsWith('-pixel');
    return Reflect.field(raw, 'isPixelStage') == true;
  }

  static function stageCharacter(position:Array<Float>, camera:Array<Float>, zIndex:Int, alpha:Float, scroll:Float):Dynamic
  {
    return {
      zIndex: zIndex,
      position: position,
      cameraOffsets: camera,
      scale: 1,
      scroll: [scroll, scroll],
      alpha: alpha,
      angle: 0
    };
  }

  static function stageProp(object:Dynamic, type:String, zIndex:Int, index:Int):Null<Dynamic>
  {
    final name:String = PsychChartConverter.stringField(object, 'name', 'prop$index');
    final scale:Array<Float> = floats(Reflect.field(object, 'scale'), [1, 1]);
    final scroll:Array<Float> = floats(Reflect.field(object, 'scroll'), [1, 1]);
    final color:String = normalizeColor(PsychChartConverter.stringField(object, 'color', '#FFFFFF'));
    final prop:Dynamic = {
      name: name,
      position: [toFloat(Reflect.field(object, 'x'), 0), toFloat(Reflect.field(object, 'y'), 0)],
      zIndex: zIndex,
      scale: scale,
      scroll: scroll,
      alpha: toFloat(Reflect.field(object, 'alpha'), 1),
      angle: toFloat(Reflect.field(object, 'angle'), 0),
      flipX: Reflect.field(object, 'flipX') == true,
      flipY: Reflect.field(object, 'flipY') == true,
      isPixel: Reflect.field(object, 'antialiasing') == false,
      danceEvery: 0,
      animations: [],
      color: color
    };
    final blend:String = PsychChartConverter.stringField(object, 'blend', '');
    if (blend.length > 0) Reflect.setField(prop, 'blend', blend.toLowerCase());
    final filters:Dynamic = Reflect.field(object, 'filters');
    if (filters != null)
    {
      final value:Int = Std.int(toFloat(filters, 0));
      if (value != 0) Reflect.setField(prop, 'filters', value);
    }

    switch (type)
    {
      case 'square':
        Reflect.setField(prop, 'assetPath', color);
        Reflect.setField(prop, 'scale', [Math.max(1, scale[0]), Math.max(1, scale[1])]);
        Reflect.setField(prop, 'color', '#FFFFFF');
      case 'animatedSprite':
        Reflect.setField(prop, 'assetPath', PsychChartConverter.stringField(object, 'image', name));
        Reflect.setField(prop, 'animType', 'sparrow');
        final animations:Array<Dynamic> = [];
        final scaleX:Float = scale[0] == 0 ? 1 : scale[0];
        final scaleY:Float = scale[1] == 0 ? 1 : scale[1];
        final rawAnimations:Dynamic = Reflect.field(object, 'animations');
        if (Std.isOfType(rawAnimations, Array))
        {
          for (anim in (rawAnimations : Array<Dynamic>))
          {
            if (anim == null) continue;
            final animOffsets:Array<Float> = floats(Reflect.field(anim, 'offsets'), [0, 0]);
            final entry:Dynamic = {
              name: PsychChartConverter.stringField(anim, 'anim', 'idle'),
              prefix: PsychChartConverter.stringField(anim, 'name', 'idle'),
              frameRate: Std.int(toFloat(Reflect.field(anim, 'fps'), 24)),
              looped: Reflect.field(anim, 'loop') == true,
              offsets: [animOffsets[0] / scaleX, animOffsets[1] / scaleY]
            };
            final indices:Dynamic = Reflect.field(anim, 'indices');
            if (Std.isOfType(indices, Array) && (indices : Array<Dynamic>).length > 0)
            {
              Reflect.setField(entry, 'frameIndices', [for (i in (indices : Array<Dynamic>)) Std.int(toFloat(i, 0))]);
            }
            animations.push(entry);
          }
        }
        Reflect.setField(prop, 'animations', animations);
        final first:String = PsychChartConverter.stringField(object, 'firstAnimation', '');
        if (first.length > 0) Reflect.setField(prop, 'startingAnimation', first);
        else if (animations.length > 0) Reflect.setField(prop, 'startingAnimation', Reflect.field(animations[0], 'name'));
      default:
        Reflect.setField(prop, 'assetPath', PsychChartConverter.stringField(object, 'image', name));
    }
    return prop;
  }

  static function normalizeColor(value:String):String
  {
    var text:String = value.trim();
    if (text.startsWith('0x') || text.startsWith('0X')) text = '#' + text.substr(2);
    if (!text.startsWith('#')) text = '#' + text;
    if (text.length == 9) text = '#' + text.substr(3);
    return text.toUpperCase();
  }

  public static function level(id:String, raw:Dynamic):Null<String>
  {
    if (raw == null) return null;
    final songs:Array<String> = [];
    final rawSongs:Dynamic = Reflect.field(raw, 'songs');
    if (Std.isOfType(rawSongs, Array))
    {
      for (entry in (rawSongs : Array<Dynamic>))
      {
        final name:String = Std.isOfType(entry, Array) ? Std.string((entry : Array<Dynamic>)[0]) : Std.string(entry);
        if (name.length > 0 && name != 'null') songs.push(formatSongPath(name));
      }
    }
    if (songs.length == 0) return null;

    final background:String = PsychChartConverter.stringField(raw, 'weekBackground', '');
    final result:Dynamic = {
      version: '1.0.3',
      name: PsychChartConverter.stringField(raw, 'storyName', PsychChartConverter.stringField(raw, 'weekName', id)),
      titleAsset: 'storymenu/$id',
      props: [],
      visible: Reflect.field(raw, 'hideStoryMode') != true,
      freeplay: Reflect.field(raw, 'hideFreeplay') != true,
      songs: songs,
      background: background.length > 0 ? 'menubackgrounds/menu_$background' : '#F9CF51'
    };
    return Json.stringify(result, null, '  ');
  }

  public static function formatSongPath(name:String):String
  {
    final invalid:EReg = ~/[~&\\;:<>#]/g;
    final spaces:EReg = ~/[ ]+/g;
    return invalid.replace(spaces.replace(name, '-'), '').toLowerCase();
  }

  public static function floats(value:Dynamic, fallback:Array<Float>):Array<Float>
  {
    if (!Std.isOfType(value, Array)) return fallback.copy();
    final list:Array<Dynamic> = value;
    final result:Array<Float> = [];
    for (i in 0...fallback.length) result.push(i < list.length ? toFloat(list[i], fallback[i]) : fallback[i]);
    return result;
  }
}
