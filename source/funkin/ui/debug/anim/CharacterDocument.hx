package funkin.ui.debug.anim;

#if FEATURE_ANIMATION_EDITOR
import funkin.data.animation.AnimationData;
import funkin.data.character.CharacterData;

typedef CharacterSnapshot =
{
  text:String,
  data:CharacterData
}

/**
 * The data of the character that the Animation Editor changes. It is a copy, so the game keeps the original until it is saved.
 */
class CharacterDocument
{
  static final FIELD_ORDER:Array<String> = [
    'version', 'name', 'id', 'renderType', 'assetPath', 'variation', 'prefix', 'animType', 'startingAnimation', 'scale', 'flipX', 'flipY', 'isPixel', 'danceEvery', 'singTime',
    'offsets', 'cameraOffsets', 'healthIcon', 'death', 'atlasSettings', 'frameIndices', 'frameRate', 'looped', 'animations'
  ];

  public static final KNOWN_NAMES:Array<String> = [
    'idle', 'danceLeft', 'danceRight', 'singLEFT', 'singDOWN', 'singUP', 'singRIGHT', 'singLEFTmiss', 'singDOWNmiss', 'singUPmiss', 'singRIGHTmiss',
    'singLEFT-hold', 'singDOWN-hold', 'singUP-hold', 'singRIGHT-hold', 'hey', 'cheer', 'scared', 'sad', 'firstDeath', 'deathLoop', 'deathConfirm'
  ];

  public final id:String;

  public var data(default, null):CharacterData;

  public var animations(get, never):Array<AnimationData>;

  inline function get_animations():Array<AnimationData> return data.animations;

  public function new(id:String, source:CharacterData)
  {
    this.id = id;
    data = copyOf(source);
    normalize();
  }

  /**
   * Gives every list its real type back, because copies and parsed files lose it.
   */
  function normalize():Void
  {
    data.offsets = numbers(data.offsets, [0, 0]);
    data.cameraOffsets = numbers(data.cameraOffsets, [0, 0]);
    final list:Array<Dynamic> = cast data.animations ?? [];
    data.animations = [for (entry in list) if (entry != null) (cast entry : AnimationData)];
    for (animation in data.animations)
    {
      animation.offsets = numbers(animation.offsets, [0, 0]);
      final indices:Null<Array<Dynamic>> = cast animation.frameIndices;
      animation.frameIndices = indices == null ? [] : [for (index in indices) Std.int(index)];
    }
  }

  static function numbers(value:Dynamic, fallback:Array<Float>):Array<Float>
  {
    if (!Std.isOfType(value, Array)) return fallback.copy();
    final list:Array<Dynamic> = value;
    return [for (index in 0...2) index < list.length && list[index] != null ? (list[index] : Float) : fallback[index]];
  }

  public function find(name:String):Null<AnimationData>
  {
    for (animation in animations)
      if (animation.name == name) return animation;
    return null;
  }

  public function freeName(base:String):String
  {
    if (find(base) == null) return base;
    var number:Int = 2;
    while (find('$base$number') != null) number++;
    return '$base$number';
  }

  public function snapshot():CharacterSnapshot
  {
    return {text: haxe.Json.stringify(data), data: copyOf(data)};
  }

  public function sameAs(snapshot:CharacterSnapshot):Bool
  {
    return haxe.Json.stringify(data) == snapshot.text;
  }

  public function restore(snapshot:CharacterSnapshot):Void
  {
    data = copyOf(snapshot.data);
    normalize();
  }

  /**
   * A copy that keeps the type, so that changing it doesn't touch the character that the game uses.
   */
  static function copyOf(source:CharacterData):CharacterData
  {
    final result:CharacterData = Type.createEmptyInstance(CharacterData);
    for (field in Reflect.fields(source))
    {
      final value:Dynamic = Reflect.field(source, field);
      if (value != null && !Reflect.isFunction(value)) Reflect.setField(result, field, deepCopy(value));
    }
    return result;
  }

  /**
   * The text of the character file, without what is the same as the defaults.
   */
  public function toJson():String
  {
    final result:Dynamic = deepCopy(haxe.Json.parse(haxe.Json.stringify(data)));
    for (field in Reflect.fields(result)) if (StringTools.startsWith(field, '_')) Reflect.deleteField(result, field);
    removeIfSame(result, 'renderType', CharacterData.DEFAULT_RENDERTYPE);
    removeIfSame(result, 'offsets', CharacterData.DEFAULT_OFFSETS);
    removeIfSame(result, 'cameraOffsets', CharacterData.DEFAULT_OFFSETS);

    final healthIcon:Dynamic = Reflect.field(result, 'healthIcon');
    if (healthIcon != null)
    {
      removeIfSame(healthIcon, 'id', id);
      removeIfSame(healthIcon, 'scale', CharacterData.DEFAULT_SCALE);
      removeIfSame(healthIcon, 'flipX', CharacterData.DEFAULT_FLIPX);
      removeIfSame(healthIcon, 'isPixel', CharacterData.DEFAULT_ISPIXEL);
      removeIfSame(healthIcon, 'offsets', CharacterData.DEFAULT_OFFSETS);
      removeIfSame(healthIcon, 'shouldBop', true);
      if (Reflect.fields(healthIcon).length == 0) Reflect.deleteField(result, 'healthIcon');
    }

    removeIfSame(result, 'startingAnimation', CharacterData.DEFAULT_STARTINGANIM);
    removeIfSame(result, 'scale', CharacterData.DEFAULT_SCALE);
    removeIfSame(result, 'isPixel', CharacterData.DEFAULT_ISPIXEL);
    removeIfSame(result, 'danceEvery', CharacterData.DEFAULT_DANCEEVERY);
    removeIfSame(result, 'singTime', CharacterData.DEFAULT_SINGTIME);
    removeIfSame(result, 'flipX', CharacterData.DEFAULT_FLIPX);
    removeIfSame(result, 'atlasSettings', CharacterData.DEFAULT_ATLASSETTINGS);

    for (animation in (Reflect.field(result, 'animations') : Array<Dynamic>))
    {
      removeIfSame(animation, 'animType', CharacterData.DEFAULT_ANIMTYPE);
      removeIfSame(animation, 'frameRate', CharacterData.DEFAULT_FRAMERATE);
      removeIfSame(animation, 'offsets', [0, 0]);
      removeIfSame(animation, 'looped', CharacterData.DEFAULT_LOOP);
      removeIfSame(animation, 'flipX', CharacterData.DEFAULT_FLIPX);
      removeIfSame(animation, 'flipY', CharacterData.DEFAULT_FLIPY);
      removeIfSame(animation, 'frameIndices', []);
      removeIfSame(animation, 'renderType', '');
    }
    return write(result, '') + '\n';
  }

  /**
   * Writes the file with the fields in the order that the ones of the game have.
   */
  static function write(value:Dynamic, indent:String):String
  {
    final inner:String = '$indent  ';
    if (Std.isOfType(value, Array))
    {
      final list:Array<Dynamic> = value;
      final short:Bool = !Lambda.exists(list, item -> item != null && !Std.isOfType(item, Float));
      final texts:Array<String> = [for (item in list) write(item, inner)];
      return short ? '[${texts.join(', ')}]' : '[\n$inner${texts.join(',\n$inner')}\n$indent]';
    }
    if (value == null || Type.typeof(value) != TObject) return haxe.Json.stringify(value);
    final fields:Array<String> = Reflect.fields(value);
    haxe.ds.ArraySort.sort(fields, (a, b) ->
    {
      final first:Int = FIELD_ORDER.indexOf(a);
      final second:Int = FIELD_ORDER.indexOf(b);
      if (first < 0 && second < 0) return Reflect.compare(a, b);
      return (first < 0 ? FIELD_ORDER.length : first) - (second < 0 ? FIELD_ORDER.length : second);
    });
    if (fields.length == 0) return '{}';
    final lines:Array<String> = [for (field in fields) '${haxe.Json.stringify(field)}: ${write(Reflect.field(value, field), inner)}'];
    return '{\n$inner${lines.join(',\n$inner')}\n$indent}';
  }

  public function toOffsetsText():String
  {
    return [for (animation in animations) '${animation.name} ${animation.offsets[0]} ${animation.offsets[1]}'].join('\n');
  }

  static function removeIfSame(target:Dynamic, field:String, defaultValue:Dynamic):Void
  {
    if (target == null || !Reflect.hasField(target, field)) return;
    final value:Dynamic = Reflect.field(target, field);
    if (value == null || sameValue(value, defaultValue)) Reflect.deleteField(target, field);
  }

  static function sameValue(a:Dynamic, b:Dynamic):Bool
  {
    if (a == b) return true;
    if (Std.isOfType(a, Array) && Std.isOfType(b, Array))
    {
      final left:Array<Dynamic> = a;
      final right:Array<Dynamic> = b;
      if (left.length != right.length) return false;
      for (index in 0...left.length)
        if (!sameValue(left[index], right[index])) return false;
      return true;
    }
    if (a == null || b == null || Type.typeof(a) != TObject || Type.typeof(b) != TObject) return false;
    final fields:Array<String> = Reflect.fields(a);
    if (fields.length != Reflect.fields(b).length) return false;
    for (field in fields)
      if (!sameValue(Reflect.field(a, field), Reflect.field(b, field))) return false;
    return true;
  }

  static function deepCopy(value:Dynamic):Dynamic
  {
    if (value == null || Reflect.isFunction(value)) return null;
    if (Std.isOfType(value, String) || Std.isOfType(value, Bool) || Std.isOfType(value, Int) || Std.isOfType(value, Float)) return value;
    if (Std.isOfType(value, Array)) return [for (item in (value : Array<Dynamic>)) deepCopy(item)];
    if (Type.typeof(value) != TObject) return value;
    final result:Dynamic = {};
    for (field in Reflect.fields(value))
    {
      final item:Dynamic = Reflect.field(value, field);
      if (item != null && !Reflect.isFunction(item)) Reflect.setField(result, field, deepCopy(item));
    }
    return result;
  }

  /**
   * Reads a list of frames like `0-5, 8, 10-7`.
   * @return `null` when it isn't one.
   */
  public static function parseIndices(text:String):Null<Array<Int>>
  {
    final result:Array<Int> = [];
    for (piece in ~/[,; ]+/g.split(StringTools.trim(text)))
    {
      if (piece.length == 0) continue;
      final range:EReg = ~/^(\d+)(?:-(\d+))?$/;
      if (!range.match(piece)) return null;
      final from:Int = Std.parseInt(range.matched(1)) ?? 0;
      final to:Int = range.matched(2) == null ? from : (Std.parseInt(range.matched(2)) ?? from);
      if (Math.abs(to - from) > 2000) return null;
      if (to >= from) for (index in from...to + 1) result.push(index);
      else
        for (index in 0...from - to + 1) result.push(from - index);
    }
    return result;
  }

  public static function formatIndices(indices:Array<Int>):String
  {
    final pieces:Array<String> = [];
    var at:Int = 0;
    while (at < indices.length)
    {
      var end:Int = at;
      while (end + 1 < indices.length && indices[end + 1] == indices[end] + 1) end++;
      pieces.push(end - at >= 2 ? '${indices[at]}-${indices[end]}' : [for (index in at...end + 1) '${indices[index]}'].join(', '));
      at = end + 1;
    }
    return pieces.join(', ');
  }

  /**
   * Finds the frames of a sheet that an animation with this name most likely uses.
   */
  public static function guessPrefix(name:String, prefixes:Array<String>):Null<String>
  {
    final miss:Bool = name.indexOf('miss') >= 0;
    final wanted:Array<String> = switch (name)
    {
      case 'idle' | 'danceLeft' | 'danceRight': ['idle', 'dance', 'dancing'];
      case 'firstDeath': ['dies', 'dead', 'death'];
      case 'deathLoop': ['dead loop', 'death loop', 'loop'];
      case 'deathConfirm': ['dead confirm', 'death confirm', 'confirm'];
      default:
        final direction:EReg = ~/^sing(LEFT|DOWN|UP|RIGHT)/;
        direction.match(name) ? [direction.matched(1).toLowerCase()] : [name.toLowerCase()];
    };
    for (word in wanted)
      for (prefix in prefixes)
      {
        final lower:String = prefix.toLowerCase();
        if (lower.indexOf(word) >= 0 && (lower.indexOf('miss') >= 0) == miss) return prefix;
      }
    return null;
  }
}
#end
