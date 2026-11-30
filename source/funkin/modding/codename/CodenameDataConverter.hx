package funkin.modding.codename;

import funkin.modding.psych.PsychDataConverter;
import haxe.Json;
import haxe.xml.Access;

using StringTools;

class CodenameDataConverter
{
  public static function parseXml(content:Null<String>):Null<Access>
  {
    if (content == null) return null;
    try
    {
      final document:Xml = Xml.parse(content);
      final root:Null<Xml> = document.firstElement();
      return root == null ? null : new Access(root);
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  public static function attr(node:Access, name:String, fallback:String = ''):String
  {
    final value:Null<String> = node.x.get(name);
    return value == null ? fallback : value.trim();
  }

  public static function attrFloat(node:Access, name:String, fallback:Float):Float
  {
    final value:Null<String> = node.x.get(name);
    if (value == null) return fallback;
    final parsed:Float = Std.parseFloat(value.trim());
    return Math.isNaN(parsed) ? fallback : parsed;
  }

  public static function attrBool(node:Access, name:String, fallback:Bool):Bool
  {
    final value:Null<String> = node.x.get(name);
    if (value == null) return fallback;
    return value.trim().toLowerCase() == 'true';
  }

  public static function parseRange(text:String):Array<Int>
  {
    final result:Array<Int> = [];
    for (part in text.split(','))
    {
      final piece:String = part.trim();
      if (piece.length == 0) continue;
      final range:Int = piece.indexOf('..');
      if (range > 0)
      {
        final start:Null<Int> = Std.parseInt(piece.substr(0, range).trim());
        final end:Null<Int> = Std.parseInt(piece.substr(range + 2).trim());
        if (start == null || end == null) continue;
        if (start <= end) for (i in start...end + 1) result.push(i);
        else
        {
          var i:Int = start;
          while (i >= end) result.push(i--);
        }
      }
      else
      {
        final value:Null<Int> = Std.parseInt(piece);
        if (value != null) result.push(value);
      }
    }
    return result;
  }

  static function sheetPaths(node:Access, prefix:String, fallback:String):Array<String>
  {
    final result:Array<String> = ['$prefix${attr(node, 'sprite', fallback)}'];
    for (child in node.elements)
    {
      if (child.name != 'spritesheet' && child.name != 'sheet') continue;
      var path:Null<String> = child.x.get('path');
      if (path == null && child.x.firstChild() != null) path = child.x.firstChild().nodeValue;
      if (path == null || path.trim().length == 0) continue;
      final full:String = '$prefix${path.trim()}';
      if (!result.contains(full)) result.push(full);
    }
    return result;
  }

  public static function character(id:String, content:Null<String>, hasAsset:String->Bool):Null<String>
  {
    final xml:Null<Access> = parseXml(content);
    if (xml == null) return null;
    final images:Array<String> = sheetPaths(xml, 'characters/', id);
    final animations:Array<Dynamic> = [];
    final defaultFps:Float = attrFloat(xml, 'defFps', 24);
    for (anim in xml.elements)
    {
      if (anim.name != 'anim') continue;
      final name:String = attr(anim, 'name');
      if (name.length == 0) continue;
      final entry:Dynamic = {
        anim: name,
        name: attr(anim, 'anim', name),
        fps: attrFloat(anim, 'fps', defaultFps),
        loop: attrBool(anim, 'loop', false),
        offsets: [attrFloat(anim, 'x', 0), attrFloat(anim, 'y', 0)]
      };
      if (anim.x.exists('indices')) Reflect.setField(entry, 'indices', parseRange(attr(anim, 'indices')));
      animations.push(entry);
    }
    final psych:Dynamic = {
      image: images.join(','),
      scale: attrFloat(xml, 'scale', 1),
      sing_duration: attrFloat(xml, 'holdTime', 4),
      healthicon: attr(xml, 'icon', id),
      position: [attrFloat(xml, 'x', 0), attrFloat(xml, 'y', 0)],
      camera_position: [attrFloat(xml, 'camx', 0), attrFloat(xml, 'camy', 0)],
      flip_x: attrBool(xml, 'flipX', false),
      no_antialiasing: xml.x.exists('antialiasing') && !attrBool(xml, 'antialiasing', true),
      animations: animations
    };
    final converted:Null<String> = PsychDataConverter.character(id, psych, hasAsset);
    if (converted == null) return null;
    final result:Dynamic = Json.parse(converted);
    if (xml.x.exists('interval')) result.danceEvery = Std.int(Math.max(1, attrFloat(xml, 'interval', 1)));
    return Json.stringify(result, null, '  ');
  }

  static final CHARACTER_DEFAULTS:Map<String, {x:Float, y:Float, slot:String}> = [
    'boyfriend' => {x: 770, y: 100, slot: 'bf'},
    'bf' => {x: 770, y: 100, slot: 'bf'},
    'player' => {x: 770, y: 100, slot: 'bf'},
    'girlfriend' => {x: 400, y: 130, slot: 'gf'},
    'gf' => {x: 400, y: 130, slot: 'gf'},
    'dad' => {x: 100, y: 100, slot: 'dad'},
    'opponent' => {x: 100, y: 100, slot: 'dad'}
  ];

  public static function stage(id:String, content:Null<String>, hasAsset:String->Bool):Null<{json:String, pixel:Bool, scripts:Array<String>}>
  {
    final xml:Null<Access> = parseXml(content);
    if (xml == null) return null;
    var folder:String = attr(xml, 'folder', '');
    if (folder.length > 0 && !folder.endsWith('/')) folder += '/';

    final nodes:Array<Access> = [];
    for (node in xml.elements)
    {
      if (node.name == 'high-memory' || node.name == 'low-memory')
      {
        if (node.name == 'high-memory') for (child in node.elements) nodes.push(child);
      }
      else nodes.push(node);
    }

    final props:Array<Dynamic> = [];
    final characters:Dynamic = {};
    final scripts:Array<String> = [];
    var pixel:Bool = false;
    var order:Int = 0;
    for (node in nodes)
    {
      order += 10;
      final name:String = node.name;
      switch (name)
      {
        case 'use-extension' | 'extension' | 'ext':
          final script:String = attr(node, 'script');
          if (script.length > 0)
          {
            scripts.push(script);
            if (script == 'pixel') pixel = true;
          }
        case 'sprite' | 'spr' | 'sparrow':
          final prop:Null<Dynamic> = spriteProp(node, folder, order, hasAsset);
          if (prop != null) props.push(prop);
        case 'box' | 'solid':
          final color:String = normalizeColor(attr(node, 'color', '#FFFFFF'));
          props.push({
            name: attr(node, 'name', 'box$order'),
            assetPath: color,
            position: [attrFloat(node, 'x', 0), attrFloat(node, 'y', 0)],
            zIndex: order,
            scale: [Math.max(1, attrFloat(node, 'width', 1)), Math.max(1, attrFloat(node, 'height', 1))],
            scroll: scroll(node),
            alpha: attrFloat(node, 'alpha', 1),
            danceEvery: 0,
            animations: []
          });
        default:
          final defaults = CHARACTER_DEFAULTS.get(name);
          if (defaults == null) continue;
          final scrollFactor:Array<Float> = scroll(node);
          final scale:Float = attrFloat(node, 'scale', 1);
          Reflect.setField(characters, defaults.slot, {
            zIndex: order,
            position: [attrFloat(node, 'x', defaults.x), attrFloat(node, 'y', defaults.y)],
            cameraOffsets: [attrFloat(node, 'camxoffset', 0), attrFloat(node, 'camyoffset', 0)],
            scale: scale,
            scroll: scrollFactor,
            alpha: attrFloat(node, 'alpha', 1),
            angle: attrFloat(node, 'angle', 0)
          });
      }
    }

    for (slot in ['bf', 'gf', 'dad'])
    {
      if (Reflect.field(characters, slot) != null) continue;
      final defaults = CHARACTER_DEFAULTS.get(slot);
      Reflect.setField(characters, slot, {
        zIndex: slot == 'gf' ? 5 : (slot == 'dad' ? 6 : 7),
        position: [defaults.x, defaults.y],
        cameraOffsets: [0, 0],
        scale: 1,
        scroll: [1, 1],
        alpha: slot == 'gf' ? 0 : 1,
        angle: 0
      });
    }

    final result:Dynamic = {
      version: '1.0.2',
      name: attr(xml, 'name', id),
      cameraZoom: attrFloat(xml, 'zoom', 1.05),
      psychPositions: true,
      props: props,
      characters: characters
    };
    return {json: Json.stringify(result, null, '  '), pixel: pixel, scripts: scripts};
  }

  static function scroll(node:Access):Array<Float>
  {
    final both:Float = attrFloat(node, 'scroll', 1);
    return [attrFloat(node, 'scrollx', both), attrFloat(node, 'scrolly', both)];
  }

  static function spriteProp(node:Access, folder:String, zIndex:Int, hasAsset:String->Bool):Null<Dynamic>
  {
    final sprite:String = attr(node, 'sprite');
    final name:String = attr(node, 'name', sprite);
    if (sprite.length == 0) return null;
    final assetPath:String = '$folder$sprite';
    final both:Float = attrFloat(node, 'scale', 1);
    final prop:Dynamic = {
      name: name,
      assetPath: assetPath,
      position: [attrFloat(node, 'x', 0), attrFloat(node, 'y', 0)],
      zIndex: zIndex,
      scale: [attrFloat(node, 'scalex', both), attrFloat(node, 'scaley', both)],
      scroll: scroll(node),
      alpha: attrFloat(node, 'alpha', 1),
      angle: attrFloat(node, 'angle', 0),
      flipX: attrBool(node, 'flipX', false),
      flipY: attrBool(node, 'flipY', false),
      isPixel: node.x.exists('antialiasing') && !attrBool(node, 'antialiasing', true),
      danceEvery: 0,
      animations: []
    };
    if (node.x.exists('color')) Reflect.setField(prop, 'color', normalizeColor(attr(node, 'color')));
    if (node.x.exists('blend')) Reflect.setField(prop, 'blend', attr(node, 'blend').toLowerCase());

    final type:String = attr(node, 'type', 'loop').toLowerCase();
    final interval:Int = Std.int(Math.max(1, attrFloat(node, 'beatInterval', attrFloat(node, 'interval', 2))));
    final animations:Array<Dynamic> = [];
    for (anim in node.elements)
    {
      if (anim.name != 'anim') continue;
      final animName:String = attr(anim, 'name');
      if (animName.length == 0) continue;
      final entry:Dynamic = {
        name: animName,
        prefix: attr(anim, 'anim', animName),
        frameRate: Std.int(attrFloat(anim, 'fps', 24)),
        looped: anim.x.exists('loop') ? attrBool(anim, 'loop', false) : type == 'loop',
        offsets: [attrFloat(anim, 'x', 0), attrFloat(anim, 'y', 0)]
      };
      if (anim.x.exists('indices')) Reflect.setField(entry, 'frameIndices', parseRange(attr(anim, 'indices')));
      animations.push(entry);
    }
    final hasAtlas:Bool = hasAsset('images/$assetPath.xml');
    if (animations.length == 0 && hasAtlas)
    {
      animations.push({
        name: 'idle',
        prefix: '',
        frameRate: 24,
        looped: type == 'loop',
        offsets: [0, 0]
      });
    }
    if (animations.length > 0)
    {
      Reflect.setField(prop, 'animType', 'sparrow');
      prop.animations = animations;
      final first:String = Reflect.field(animations[0], 'name');
      Reflect.setField(prop, 'startingAnimation', first);
      if (type == 'beat' || type == 'onbeat') prop.danceEvery = interval;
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

  public static function level(id:String, content:Null<String>, songIdOf:String->String):Null<{json:String, songs:Array<String>, difficulties:Array<String>}>
  {
    final xml:Null<Access> = parseXml(content);
    if (xml == null) return null;
    final songs:Array<String> = [];
    final difficulties:Array<String> = [];
    if (xml.x.exists('difficulties'))
    {
      for (part in attr(xml, 'difficulties').split(','))
        if (part.trim().length > 0) difficulties.push(part.trim().toLowerCase());
    }
    for (node in xml.elements)
    {
      switch (node.name)
      {
        case 'song':
          var name:String = attr(node, 'name');
          if (name.length == 0 && node.x.firstChild() != null) name = (node.x.firstChild().nodeValue ?? '').trim();
          if (name.length > 0) songs.push(songIdOf(name));
        case 'difficulty':
          final name:String = attr(node, 'name').toLowerCase();
          if (name.length > 0 && !difficulties.contains(name)) difficulties.push(name);
        default:
      }
    }
    if (songs.length == 0) return null;
    final sprite:String = attr(xml, 'sprite', id);
    final result:Dynamic = {
      version: '1.0.3',
      name: attr(xml, 'name', id),
      titleAsset: 'menus/storymenu/weeks/$sprite',
      props: [],
      visible: !attrBool(xml, 'hidden', false),
      songs: songs,
      background: '#F9CF51'
    };
    return {json: Json.stringify(result, null, '  '), songs: songs, difficulties: difficulties};
  }
}
