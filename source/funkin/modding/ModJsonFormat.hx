package funkin.modding;

import funkin.util.JsonUtil;
import haxe.Json;
import polymod.format.BaseParseFormat;
import polymod.format.ParseRules.TextFileFormat;

using StringTools;

class ModJsonFormat implements BaseParseFormat
{
  static final MATCH_KEYS:Array<String> = ['id', 'name', 'key', 'anim', 'songId', 'kind'];

  public var format(default, null):TextFileFormat;

  public var pretty:Bool;

  public var lastError(default, null):Null<String> = null;

  public function new(pretty:Bool = false)
  {
    this.pretty = pretty;
    format = JSON;
  }

  public function append(baseText:String, appendText:String, id:String):String
  {
    return combine(baseText, appendText, id, true);
  }

  public function merge(baseText:String, mergeText:String, id:String):String
  {
    return combine(baseText, mergeText, id, false);
  }

  function combine(baseText:String, patchText:String, id:String, appendMode:Bool):String
  {
    final base:Dynamic = parse(baseText);
    final patch:Dynamic = parse(patchText);
    if (base == null || patch == null)
    {
      lastError = 'Could not ${appendMode ? 'append' : 'merge'} $id: invalid JSON';
      lime.utils.Log.warn(lastError);
      return baseText;
    }
    try
    {
      final result:Dynamic = apply(base, patch, appendMode);
      return Json.stringify(result, null, pretty ? '\t' : null);
    }
    catch (e:Dynamic)
    {
      lastError = 'Could not ${appendMode ? 'append' : 'merge'} $id: $e';
      lime.utils.Log.warn(lastError);
      return baseText;
    }
  }

  public static function parse(text:String):Dynamic
  {
    try
    {
      return Json.parse(JsonUtil.clean(text));
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  public static function apply(base:Dynamic, patch:Dynamic, appendMode:Bool):Dynamic
  {
    if (Std.isOfType(patch, Array))
    {
      if (!appendMode || isPatchList(patch)) return applyOperations(base, patch);
      if (Std.isOfType(base, Array)) return mergeArrays(base, patch, true);
      return patch;
    }
    if (!isObject(patch)) return patch;

    var result:Dynamic = base;
    final legacy:Dynamic = Reflect.field(patch, 'merge');
    if (Std.isOfType(legacy, Array) && Reflect.fields(patch).length == 1 && isLegacyMerge(legacy))
    {
      for (entry in (legacy : Array<Dynamic>))
      {
        final target:String = Std.string(Reflect.field(entry, 'target'));
        final payload:Dynamic = Reflect.field(entry, 'payload');
        final existing:Dynamic = getAt(result, target);
        result = setAt(result, target, isObject(existing) && isObject(payload) ? deepMerge(existing, payload, appendMode) : payload);
      }
      return result;
    }

    final remove:Dynamic = Reflect.field(patch, "$remove");
    final set:Dynamic = Reflect.field(patch, "$set");
    final operations:Dynamic = Reflect.field(patch, "$patch");
    final replace:Dynamic = Reflect.field(patch, "$replace");

    final body:Dynamic = {};
    for (field in Reflect.fields(patch))
    {
      if (field.startsWith("$")) continue;
      Reflect.setField(body, field, Reflect.field(patch, field));
    }

    if (Std.isOfType(remove, Array))
    {
      for (path in (remove : Array<Dynamic>)) result = removeAt(result, Std.string(path));
    }
    if (isObject(replace))
    {
      for (field in Reflect.fields(replace)) result = setAt(result, field, JsonUtil.clone(Reflect.field(replace, field)));
    }
    if (Reflect.fields(body).length > 0) result = isObject(result) ? deepMerge(result, body, appendMode) : body;
    if (isObject(set))
    {
      for (field in Reflect.fields(set)) result = setAt(result, field, JsonUtil.clone(Reflect.field(set, field)));
    }
    if (Std.isOfType(operations, Array)) result = applyOperations(result, operations);
    return result;
  }

  static function isPatchList(value:Array<Dynamic>):Bool
  {
    if (value.length == 0) return false;
    for (item in value)
    {
      if (!isObject(item) || !Reflect.hasField(item, 'op')) return false;
    }
    return true;
  }

  static function isLegacyMerge(value:Array<Dynamic>):Bool
  {
    for (item in value)
    {
      if (!isObject(item) || !Reflect.hasField(item, 'target')) return false;
    }
    return true;
  }

  public static function deepMerge(base:Dynamic, patch:Dynamic, appendArrays:Bool):Dynamic
  {
    if (!isObject(base) || !isObject(patch)) return JsonUtil.clone(patch);
    for (field in Reflect.fields(patch))
    {
      final value:Dynamic = Reflect.field(patch, field);
      final existing:Dynamic = Reflect.field(base, field);
      if (value == null)
      {
        Reflect.deleteField(base, field);
      }
      else if (isObject(value) && isObject(existing))
      {
        Reflect.setField(base, field, deepMerge(existing, value, appendArrays));
      }
      else if (appendArrays && Std.isOfType(value, Array) && Std.isOfType(existing, Array))
      {
        Reflect.setField(base, field, mergeArrays(existing, value, true));
      }
      else
      {
        Reflect.setField(base, field, JsonUtil.clone(value));
      }
    }
    return base;
  }

  static function mergeArrays(base:Array<Dynamic>, extra:Array<Dynamic>, appendArrays:Bool):Array<Dynamic>
  {
    for (item in extra)
    {
      if (isObject(item))
      {
        final match:Null<Dynamic> = findMatch(base, item);
        if (match != null)
        {
          deepMerge(match, item, appendArrays);
          continue;
        }
        base.push(JsonUtil.clone(item));
      }
      else if (Std.isOfType(item, Array))
      {
        base.push(JsonUtil.clone(item));
      }
      else if (!base.contains(item))
      {
        base.push(item);
      }
    }
    return base;
  }

  static function findMatch(list:Array<Dynamic>, item:Dynamic):Null<Dynamic>
  {
    for (key in MATCH_KEYS)
    {
      if (!Reflect.hasField(item, key)) continue;
      final value:Dynamic = Reflect.field(item, key);
      if (value == null || isObject(value) || Std.isOfType(value, Array)) continue;
      for (existing in list)
      {
        if (isObject(existing) && Reflect.field(existing, key) == value) return existing;
      }
      return null;
    }
    return null;
  }

  public static function applyOperations(target:Dynamic, operations:Array<Dynamic>):Dynamic
  {
    var result:Dynamic = target;
    for (operation in operations)
    {
      if (!isObject(operation)) continue;
      final op:String = Std.string(Reflect.field(operation, 'op') ?? '').toLowerCase();
      final path:String = Std.string(Reflect.field(operation, 'path') ?? '');
      final value:Dynamic = Reflect.field(operation, 'value');
      switch (op)
      {
        case 'add' | 'insert':
          result = insertAt(result, path, JsonUtil.clone(value));
        case 'replace' | 'set':
          result = setAt(result, path, JsonUtil.clone(value));
        case 'remove' | 'delete':
          result = removeAt(result, path);
        case 'merge':
          final existing:Dynamic = getAt(result, path);
          result = setAt(result, path, isObject(existing) ? deepMerge(existing, value, false) : JsonUtil.clone(value));
        case 'append' | 'push':
          final existing:Dynamic = getAt(result, path);
          final list:Array<Dynamic> = Std.isOfType(existing, Array) ? existing : [];
          if (Std.isOfType(value, Array)) for (item in (value : Array<Dynamic>)) list.push(JsonUtil.clone(item));
          else
            list.push(JsonUtil.clone(value));
          result = setAt(result, path, list);
        case 'move':
          final from:String = Std.string(Reflect.field(operation, 'from') ?? '');
          final moved:Dynamic = getAt(result, from);
          result = insertAt(removeAt(result, from), path, moved);
        case 'copy':
          final from:String = Std.string(Reflect.field(operation, 'from') ?? '');
          result = insertAt(result, path, JsonUtil.clone(getAt(result, from)));
        case 'test':
          if (Json.stringify(getAt(result, path)) != Json.stringify(value)) return target;
        case 'removewhere' | 'mergewhere' | 'replacewhere':
          final list:Dynamic = getAt(result, path);
          final where:Dynamic = Reflect.field(operation, 'where');
          if (!Std.isOfType(list, Array) || !isObject(where)) continue;
          final items:Array<Dynamic> = list;
          var i:Int = items.length - 1;
          while (i >= 0)
          {
            final item:Dynamic = items[i];
            if (matches(item, where))
            {
              switch (op)
              {
                case 'removewhere': items.splice(i, 1);
                case 'mergewhere': if (isObject(item)) deepMerge(item, value, false);
                default: items[i] = JsonUtil.clone(value);
              }
            }
            i--;
          }
        default:
          lime.utils.Log.warn('Unknown JSON patch operation "$op"');
      }
    }
    return result;
  }

  static function matches(item:Dynamic, where:Dynamic):Bool
  {
    if (!isObject(item)) return false;
    for (field in Reflect.fields(where))
    {
      if (Json.stringify(Reflect.field(item, field)) != Json.stringify(Reflect.field(where, field))) return false;
    }
    return true;
  }

  static function splitPath(path:String):Array<String>
  {
    if (path.length == 0 || path == '/') return [];
    if (path.startsWith('/'))
    {
      return [for (part in path.substr(1).split('/')) part.replace('~1', '/').replace('~0', '~')];
    }
    final parts:Array<String> = [];
    for (part in path.replace('[', '.').replace(']', '').split('.'))
    {
      if (part.length > 0) parts.push(part);
    }
    return parts;
  }

  static function child(target:Dynamic, key:String):Dynamic
  {
    if (target == null) return null;
    if (Std.isOfType(target, Array))
    {
      final list:Array<Dynamic> = target;
      final index:Null<Int> = key == '-' ? list.length - 1 : Std.parseInt(key);
      if (index == null) return null;
      final resolved:Int = index < 0 ? list.length + index : index;
      return resolved >= 0 && resolved < list.length ? list[resolved] : null;
    }
    return isObject(target) ? Reflect.field(target, key) : null;
  }

  public static function getAt(target:Dynamic, path:String):Dynamic
  {
    var current:Dynamic = target;
    for (part in splitPath(path))
    {
      current = child(current, part);
      if (current == null) return null;
    }
    return current;
  }

  static function parentOf(target:Dynamic, parts:Array<String>, create:Bool):Dynamic
  {
    var current:Dynamic = target;
    for (i in 0...parts.length - 1)
    {
      var next:Dynamic = child(current, parts[i]);
      if (next == null)
      {
        if (!create || !isObject(current)) return null;
        next = Std.parseInt(parts[i + 1]) != null || parts[i + 1] == '-' ? [] : {};
        Reflect.setField(current, parts[i], next);
      }
      current = next;
    }
    return current;
  }

  public static function setAt(target:Dynamic, path:String, value:Dynamic):Dynamic
  {
    final parts:Array<String> = splitPath(path);
    if (parts.length == 0) return value;
    final parent:Dynamic = parentOf(target, parts, true);
    if (parent == null) return target;
    final key:String = parts[parts.length - 1];
    if (Std.isOfType(parent, Array))
    {
      final list:Array<Dynamic> = parent;
      final index:Null<Int> = key == '-' ? list.length : Std.parseInt(key);
      if (index == null) return target;
      final resolved:Int = index < 0 ? list.length + index : index;
      if (resolved >= list.length) list.push(value);
      else if (resolved >= 0) list[resolved] = value;
    }
    else
    {
      Reflect.setField(parent, key, value);
    }
    return target;
  }

  static function insertAt(target:Dynamic, path:String, value:Dynamic):Dynamic
  {
    final parts:Array<String> = splitPath(path);
    if (parts.length == 0) return value;
    final parent:Dynamic = parentOf(target, parts, true);
    if (Std.isOfType(parent, Array))
    {
      final list:Array<Dynamic> = parent;
      final key:String = parts[parts.length - 1];
      final index:Null<Int> = key == '-' ? list.length : Std.parseInt(key);
      if (index == null) return target;
      final resolved:Int = Std.int(Math.max(0, Math.min(list.length, index < 0 ? list.length + index + 1 : index)));
      list.insert(resolved, value);
      return target;
    }
    return setAt(target, path, value);
  }

  public static function removeAt(target:Dynamic, path:String):Dynamic
  {
    final parts:Array<String> = splitPath(path);
    if (parts.length == 0) return target;
    final parent:Dynamic = parentOf(target, parts, false);
    if (parent == null) return target;
    final key:String = parts[parts.length - 1];
    if (Std.isOfType(parent, Array))
    {
      final list:Array<Dynamic> = parent;
      final index:Null<Int> = key == '-' ? list.length - 1 : Std.parseInt(key);
      if (index == null) return target;
      final resolved:Int = index < 0 ? list.length + index : index;
      if (resolved >= 0 && resolved < list.length) list.splice(resolved, 1);
    }
    else if (isObject(parent))
    {
      Reflect.deleteField(parent, key);
    }
    return target;
  }

  static function isObject(value:Dynamic):Bool
  {
    return value != null && Reflect.isObject(value) && !Std.isOfType(value, String) && !Std.isOfType(value, Array) && Type.getClass(value) == null;
  }
}
