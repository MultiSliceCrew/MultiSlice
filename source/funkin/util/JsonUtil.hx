package funkin.util;

import haxe.Json;

using StringTools;

class JsonUtil
{
  public static function clean(data:Null<String>):String
  {
    if (data == null) return '';
    if (data.length > 0 && data.fastCodeAt(0) == 0xFEFF) data = data.substr(1);
    if (!needsCleaning(data)) return data;
    return flixel.util.FlxJson.clean(data);
  }

  static function needsCleaning(data:String):Bool
  {
    var inString:Bool = false;
    var i:Int = 0;
    final length:Int = data.length;
    while (i < length)
    {
      final c:Int = data.fastCodeAt(i);
      if (inString)
      {
        if (c == '\\'.code) i++;
        else if (c == '"'.code) inString = false;
      }
      else if (c == '"'.code) inString = true;
      else if (c == '/'.code) return true;
      else if (c == ','.code)
      {
        var j:Int = i + 1;
        while (j < length && isWhitespace(data.fastCodeAt(j))) j++;
        if (j < length)
        {
          final next:Int = data.fastCodeAt(j);
          if (next == '}'.code || next == ']'.code || next == '/'.code) return true;
        }
      }
      i++;
    }
    return false;
  }

  static inline function isWhitespace(c:Int):Bool
  {
    return c == ' '.code || c == '\t'.code || c == '\n'.code || c == '\r'.code;
  }

  public static function parse(data:String):Dynamic
  {
    try
    {
      return Json.parse(SerializerUtil.sanitizeJSON(data));
    }
    catch (e:Dynamic)
    {
      return parseLenient(data);
    }
  }

  public static function parseLenient(data:Null<String>):Dynamic
  {
    if (data == null) return null;
    final cleaned:String = clean(data);
    try
    {
      return Json.parse(cleaned);
    }
    catch (_:Dynamic) {}
    try
    {
      return Json.parse(clean(addMissingCommas(cleaned)));
    }
    catch (_:Dynamic)
    {
      return null;
    }
  }

  public static function addMissingCommas(data:String):String
  {
    final out:StringBuf = new StringBuf();
    final stack:Array<Int> = [];
    var afterValue:Bool = false;
    var i:Int = 0;
    final length:Int = data.length;
    while (i < length)
    {
      final c:Int = data.fastCodeAt(i);
      if (isWhitespace(c))
      {
        out.addChar(c);
        i++;
        continue;
      }
      final startsValue:Bool = c == '"'.code || c == '{'.code || c == '['.code || c == '-'.code || (c >= '0'.code && c <= '9'.code)
        || c == 't'.code || c == 'f'.code || c == 'n'.code;
      if (afterValue && startsValue && stack.length > 0) out.addChar(','.code);
      if (c == '"'.code)
      {
        final start:Int = i;
        i++;
        while (i < length)
        {
          final d:Int = data.fastCodeAt(i);
          if (d == '\\'.code) i += 2;
          else if (d == '"'.code) break;
          else
            i++;
        }
        i = Std.int(Math.min(i + 1, length));
        out.add(data.substring(start, i));
        var j:Int = i;
        while (j < length && isWhitespace(data.fastCodeAt(j))) j++;
        afterValue = !(j < length && data.fastCodeAt(j) == ':'.code && stack.length > 0 && stack[stack.length - 1] == '{'.code);
        continue;
      }
      if (c == '{'.code || c == '['.code)
      {
        stack.push(c);
        out.addChar(c);
        afterValue = false;
        i++;
        continue;
      }
      if (c == '}'.code || c == ']'.code)
      {
        stack.pop();
        out.addChar(c);
        afterValue = true;
        i++;
        continue;
      }
      if (c == ','.code || c == ':'.code)
      {
        out.addChar(c);
        afterValue = false;
        i++;
        continue;
      }
      final start:Int = i;
      while (i < length)
      {
        final d:Int = data.fastCodeAt(i);
        if (isWhitespace(d) || d == ','.code || d == '}'.code || d == ']'.code || d == ':'.code || d == '"'.code || d == '{'.code || d == '['.code) break;
        i++;
      }
      if (i == start) i++;
      out.add(data.substring(start, i));
      afterValue = true;
    }
    return out.toString();
  }

  public static function stringify(value:Dynamic, pretty:Bool = true):String
  {
    return flixel.util.FlxJson.stringify(value, pretty ? '\t' : null);
  }

  public static function load(key:String, ?fallback:Dynamic):Dynamic
  {
    final path:String = resolve(key);
    if (path == null) return fallback;
    final result:Dynamic = parse(openfl.utils.Assets.getText(path));
    return result ?? fallback;
  }

  public static function exists(key:String):Bool
  {
    return resolve(key) != null;
  }

  static function resolve(key:String):Null<String>
  {
    if (key == null || key.length == 0) return null;
    if (funkin.assets.Assets.exists(key)) return key;
    final jsonPath:String = funkin.assets.Paths.json(key.endsWith('.json') ? key.substr(0, key.length - 5) : key, false).toString();
    if (funkin.assets.Assets.exists(jsonPath)) return jsonPath;
    final dataPath:String = 'assets/data/' + (key.endsWith('.json') ? key : key + '.json');
    if (funkin.assets.Assets.exists(dataPath)) return dataPath;
    return null;
  }

  public static function save(path:String, value:Dynamic, pretty:Bool = true):Bool
  {
    #if sys
    try
    {
      final directory:String = haxe.io.Path.directory(path);
      if (directory.length > 0 && !sys.FileSystem.exists(directory)) sys.FileSystem.createDirectory(directory);
      sys.io.File.saveContent(path, stringify(value, pretty));
      return true;
    }
    catch (e:Dynamic)
    {
      return false;
    }
    #else
    return false;
    #end
  }

  static function splitPath(path:String):Array<String>
  {
    final parts:Array<String> = [];
    for (part in path.replace('[', '.').replace(']', '').split('.'))
    {
      if (part.length > 0) parts.push(part);
    }
    return parts;
  }

  static function getChild(target:Dynamic, key:String):Dynamic
  {
    if (target == null) return null;
    if (Std.isOfType(target, Array))
    {
      final index:Null<Int> = Std.parseInt(key);
      final array:Array<Dynamic> = cast target;
      return (index == null || index < 0 || index >= array.length) ? null : array[index];
    }
    return Reflect.field(target, key);
  }

  public static function getPath(target:Dynamic, path:String, ?fallback:Dynamic):Dynamic
  {
    return flixel.util.FlxJson.get(target, path, fallback);
  }

  public static function hasPath(target:Dynamic, path:String):Bool
  {
    return getPath(target, path) != null;
  }

  public static function setPath(target:Dynamic, path:String, value:Dynamic):Bool
  {
    if (target == null) return false;
    final parts:Array<String> = splitPath(path);
    if (parts.length == 0) return false;
    var current:Dynamic = target;
    for (i in 0...parts.length - 1)
    {
      var child:Dynamic = getChild(current, parts[i]);
      if (child == null)
      {
        child = (Std.parseInt(parts[i + 1]) != null) ? [] : {};
        if (!assign(current, parts[i], child)) return false;
      }
      current = child;
    }
    return assign(current, parts[parts.length - 1], value);
  }

  static function assign(target:Dynamic, key:String, value:Dynamic):Bool
  {
    if (Std.isOfType(target, Array))
    {
      final index:Null<Int> = Std.parseInt(key);
      if (index == null || index < 0) return false;
      final array:Array<Dynamic> = cast target;
      array[index] = value;
      return true;
    }
    if (!Reflect.isObject(target) || Std.isOfType(target, String)) return false;
    Reflect.setField(target, key, value);
    return true;
  }

  public static function removePath(target:Dynamic, path:String):Bool
  {
    final parts:Array<String> = splitPath(path);
    if (parts.length == 0) return false;
    final key:String = parts.pop();
    final parent:Dynamic = parts.length == 0 ? target : getPath(target, parts.join('.'));
    if (parent == null) return false;
    if (Std.isOfType(parent, Array))
    {
      final index:Null<Int> = Std.parseInt(key);
      final array:Array<Dynamic> = cast parent;
      if (index == null || index < 0 || index >= array.length) return false;
      array.splice(index, 1);
      return true;
    }
    return Reflect.deleteField(parent, key);
  }

  public static function clone(value:Dynamic):Dynamic
  {
    if (value == null) return null;
    return Json.parse(Json.stringify(value));
  }

  public static function merge(base:Dynamic, patch:Dynamic, deep:Bool = true):Dynamic
  {
    if (deep && isPlainObject(patch)) return flixel.util.FlxJson.merge(base ?? {}, patch);
    final result:Dynamic = clone(base) ?? {};
    mergeInto(result, patch, deep);
    return result;
  }

  static function mergeInto(target:Dynamic, patch:Dynamic, deep:Bool):Void
  {
    if (patch == null || !isPlainObject(patch) || !isPlainObject(target)) return;
    for (field in Reflect.fields(patch))
    {
      final value:Dynamic = Reflect.field(patch, field);
      final existing:Dynamic = Reflect.field(target, field);
      if (deep && isPlainObject(value) && isPlainObject(existing)) mergeInto(existing, value, true);
      else
        Reflect.setField(target, field, clone(value));
    }
  }

  static function isPlainObject(value:Dynamic):Bool
  {
    return value != null && Reflect.isObject(value) && !Std.isOfType(value, String) && !Std.isOfType(value, Array) && Type.getClass(value) == null;
  }

  public static function keys(target:Dynamic):Array<String>
  {
    return isPlainObject(target) ? Reflect.fields(target) : [];
  }

  public static function validate(data:String):Null<String>
  {
    try
    {
      Json.parse(SerializerUtil.sanitizeJSON(data));
      return null;
    }
    catch (e:Dynamic)
    {
      return Std.string(e);
    }
  }
}
