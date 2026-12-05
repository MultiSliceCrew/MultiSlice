package funkin.data.scene3d;

import flixel.util.FlxColor;
import haxe.Json;

using StringTools;

class Scene3DData
{
  public static final VERSION:String = '1.0.0';

  public static final PATH_PREFIX:String = 'scenes3d/';

  public static final KINDS:Array<String> = ['stage', 'character', 'game'];

  public static final OBJECT_TYPES:Array<String> = [
    'empty',
    'cube',
    'plane',
    'sphere',
    'cylinder',
    'cone',
    'torus',
    'floor',
    'model',
    'sprite',
    'pointLight',
    'directionalLight',
    'spotLight'
  ];

  public static final CAMERA_MODES:Array<String> = ['fixed', 'orbit', 'fps'];

  public static final CHARACTER_ANIMATIONS:Array<String> = [
    'idle',
    'singLEFT',
    'singDOWN',
    'singUP',
    'singRIGHT',
    'singLEFTmiss',
    'singDOWNmiss',
    'singUPmiss',
    'singRIGHTmiss',
    'hey'
  ];

  static final previews:Map<String, Dynamic> = [];

  public static function defaults(kind:String = 'game'):Dynamic
  {
    final data:Dynamic = {
      version: VERSION,
      name: 'Untitled',
      kind: KINDS.contains(kind) ? kind : 'game',
      environment: {
        background: '#202028',
        ambient: '#5A5A66',
        fog: false,
        fogColor: '#202028',
        fogStart: 10.0,
        fogEnd: 60.0,
        sky: ''
      },
      camera: {
        position: [0.0, 2.0, 8.0],
        rotation: [-10.0, 0.0, 0.0],
        fov: 70.0,
        mode: 'orbit',
        target: ''
      },
      objects: ([
        {
          name: 'Sun',
          type: 'directionalLight',
          position: [3.0, 6.0, 4.0],
          rotation: [-50.0, 35.0, 0.0],
          color: '#FFFFFF',
          energy: 1.0,
          shadow: true
        },
        {
          name: 'Ground',
          type: 'plane',
          position: [0.0, 0.0, 0.0],
          rotation: [-90.0, 0.0, 0.0],
          size: [20.0, 20.0, 1.0],
          color: '#6E7480'
        }
      ] : Array<Dynamic>),
      script: '',
      game: {
        playerSpeed: 5.0,
        music: ''
      },
      character: {
        model: '',
        scale: 1.0,
        offset: [0.0, 0.0],
        depth: 0.0,
        hideSprite: true,
        animations: {}
      }
    };
    return data;
  }

  public static function objectDefaults(type:String, name:String):Dynamic
  {
    final result:Dynamic = {
      name: name,
      type: OBJECT_TYPES.contains(type) ? type : 'empty',
      position: [0.0, 0.0, 0.0],
      rotation: [0.0, 0.0, 0.0],
      scale: [1.0, 1.0, 1.0],
      visible: true
    };
    switch (type)
    {
      case 'cube':
        result.size = [1.0, 1.0, 1.0];
        result.color = '#FFFFFF';
        result.position = [0.0, 0.5, 0.0];
      case 'plane':
        result.size = [2.0, 2.0, 1.0];
        result.color = '#FFFFFF';
      case 'sphere':
        result.size = [1.0, 1.0, 1.0];
        result.segments = 24;
        result.color = '#FFFFFF';
        result.position = [0.0, 0.5, 0.0];
      case 'cylinder' | 'cone':
        result.size = [1.0, 1.0, 1.0];
        result.segments = 24;
        result.color = '#FFFFFF';
        result.position = [0.0, 0.5, 0.0];
      case 'torus':
        result.size = [1.0, 0.3, 1.0];
        result.segments = 32;
        result.color = '#FFFFFF';
        result.position = [0.0, 0.5, 0.0];
      case 'floor':
        result.size = [10.0, 1.0, 10.0];
        result.segments = 8;
        result.tiling = 1.0;
        result.color = '#FFFFFF';
      case 'sprite':
        result.asset = '';
        result.size = [1.0, 1.0, 1.0];
        result.color = '#FFFFFF';
        result.billboard = false;
        result.position = [0.0, 0.5, 0.0];
      case 'model':
        result.asset = '';
        result.animation = '';
      case 'pointLight':
        result.color = '#FFFFFF';
        result.energy = 1.0;
        result.range = 8.0;
        result.position = [0.0, 3.0, 0.0];
      case 'spotLight':
        result.color = '#FFFFFF';
        result.energy = 1.0;
        result.range = 12.0;
        result.position = [0.0, 4.0, 0.0];
        result.rotation = [-90.0, 0.0, 0.0];
      case 'directionalLight':
        result.color = '#FFFFFF';
        result.energy = 1.0;
        result.position = [0.0, 6.0, 0.0];
        result.rotation = [-60.0, 30.0, 0.0];
      default:
    }
    return result;
  }

  public static function isLight(type:String):Bool
  {
    return type == 'pointLight' || type == 'directionalLight' || type == 'spotLight';
  }

  public static function load(id:String):Dynamic
  {
    final preview:Null<Dynamic> = previews.get(id);
    if (preview != null) return copy(preview);
    final key:String = id.endsWith('.json') ? id : PATH_PREFIX + id;
    final loaded:Null<Dynamic> = funkin.util.JsonUtil.load(key, null);
    return normalize(loaded);
  }

  public static function exists(id:String):Bool
  {
    return previews.exists(id) || funkin.util.JsonUtil.exists(id.endsWith('.json') ? id : PATH_PREFIX + id);
  }

  public static function setPreview(id:String, data:Null<Dynamic>):Void
  {
    if (data == null) previews.remove(id);
    else
      previews.set(id, copy(data));
  }

  public static function parse(text:String):Null<Dynamic>
  {
    var parsed:Null<Dynamic> = null;
    try
    {
      parsed = Json.parse(text);
    }
    catch (_:Dynamic)
    {
      parsed = null;
    }
    if (parsed == null || !isObject(parsed) || !Std.isOfType(Reflect.field(parsed, 'objects'), Array)) return null;
    return normalize(parsed);
  }

  public static function normalize(data:Null<Dynamic>):Dynamic
  {
    final kind:String = string(data, 'kind', 'game');
    final base:Dynamic = defaults(kind);
    if (data == null) return base;
    final result:Dynamic = merge(base, data);
    result.objects = [for (object in array(data, 'objects')) if (isObject(object)) merge(objectDefaults(string(object, 'type', 'empty'), string(object, 'name', 'Object')), object)];
    result.version = VERSION;
    return result;
  }

  public static function serialize(data:Dynamic):String
  {
    return Json.stringify(data, null, '  ');
  }

  public static function copy(value:Dynamic):Dynamic
  {
    return value == null ? null : Json.parse(Json.stringify(value));
  }

  public static function merge(base:Dynamic, overlay:Dynamic):Dynamic
  {
    if (overlay == null) return base;
    if (base == null || !isObject(base) || !isObject(overlay)) return overlay;
    final result:Dynamic = copy(base);
    for (field in Reflect.fields(overlay))
    {
      final value:Dynamic = Reflect.field(overlay, field);
      final current:Dynamic = Reflect.field(result, field);
      Reflect.setField(result, field, isObject(current) && isObject(value) ? merge(current, value) : value);
    }
    return result;
  }

  public static function isObject(value:Dynamic):Bool
  {
    return value != null && Reflect.isObject(value) && !Std.isOfType(value, String) && !Std.isOfType(value, Array);
  }

  public static function child(source:Dynamic, field:String):Dynamic
  {
    var value:Dynamic = Reflect.field(source, field);
    if (!isObject(value))
    {
      value = {};
      Reflect.setField(source, field, value);
    }
    return value;
  }

  public static function float(source:Dynamic, field:String, fallback:Float):Float
  {
    final value:Dynamic = source == null ? null : Reflect.field(source, field);
    if (value == null) return fallback;
    if (Std.isOfType(value, Float) || Std.isOfType(value, Int)) return (value : Float);
    final parsed:Float = Std.parseFloat(Std.string(value));
    return Math.isNaN(parsed) ? fallback : parsed;
  }

  public static function string(source:Dynamic, field:String, fallback:String):String
  {
    final value:Dynamic = source == null ? null : Reflect.field(source, field);
    return value == null ? fallback : Std.string(value);
  }

  public static function bool(source:Dynamic, field:String, fallback:Bool):Bool
  {
    final value:Dynamic = source == null ? null : Reflect.field(source, field);
    return value == null ? fallback : value == true;
  }

  public static function color(source:Dynamic, field:String, fallback:FlxColor):FlxColor
  {
    final value:Dynamic = source == null ? null : Reflect.field(source, field);
    if (value == null) return fallback;
    return FlxColor.fromString(Std.string(value)) ?? fallback;
  }

  public static function array(source:Dynamic, field:String):Array<Dynamic>
  {
    final value:Dynamic = source == null ? null : Reflect.field(source, field);
    return Std.isOfType(value, Array) ? value : [];
  }

  public static function vector(source:Dynamic, field:String, fallback:Float = 0):Array<Float>
  {
    final list:Array<Dynamic> = array(source, field);
    return [
      for (index in 0...3)
      {
        final entry:Dynamic = list[index];
        final parsed:Float = entry == null ? fallback : Std.parseFloat(Std.string(entry));
        Math.isNaN(parsed) ? fallback : parsed;
      }
    ];
  }

  public static function objects(data:Dynamic):Array<Dynamic>
  {
    var list:Null<Array<Dynamic>> = Reflect.field(data, 'objects');
    if (list == null)
    {
      list = [];
      Reflect.setField(data, 'objects', list);
    }
    return list;
  }

  public static function findObject(data:Dynamic, name:String):Null<Dynamic>
  {
    for (object in objects(data))
    {
      if (string(object, 'name', '') == name) return object;
    }
    return null;
  }

  public static function uniqueName(data:Dynamic, base:String):String
  {
    if (findObject(data, base) == null) return base;
    var index:Int = 2;
    while (findObject(data, '$base $index') != null) index++;
    return '$base $index';
  }
}
