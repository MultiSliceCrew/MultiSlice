package funkin.modding;

import funkin.save.Save;
import funkin.util.JsonUtil;

typedef ModOptionDefinition =
{
  var modId:String;
  var modTitle:String;
  var id:String;
  var name:String;
  var description:String;
  var type:String;
  var defaultValue:Dynamic;
  var min:Float;
  var max:Float;
  var step:Float;
  var precision:Int;
  var choices:Array<String>;
}

class ModOptions
{
  public static final FILE_NAME:String = 'mod-options.json';

  public static function listDefinitions():Array<ModOptionDefinition>
  {
    final result:Array<ModOptionDefinition> = [];
    for (mod in PolymodHandler.getEnabledMods())
    {
      if (mod == null || mod.id == null) continue;
      final text:Null<String> = readDefinitionFile(mod.id, mod.dirName, mod.modPath);
      if (text == null) continue;
      final raw:Dynamic = JsonUtil.parse(text);
      if (raw == null) continue;
      final options:Dynamic = Std.isOfType(raw, Array) ? raw : JsonUtil.getPath(raw, 'options');
      if (!Std.isOfType(options, Array)) continue;
      for (item in (cast options : Array<Dynamic>))
      {
        final definition:Null<ModOptionDefinition> = parseDefinition(mod.id, mod.title ?? mod.id, item);
        if (definition != null) result.push(definition);
      }
    }
    return result;
  }

  static function readDefinitionFile(modId:String, dirName:Null<String>, modPath:Null<String>):Null<String>
  {
    #if sys
    final candidates:Array<String> = [];
    if (modPath != null && modPath != '') candidates.push(haxe.io.Path.join([modPath, FILE_NAME]));
    if (dirName != null && dirName != '') candidates.push(haxe.io.Path.join([PolymodHandler.MOD_FOLDER, dirName, FILE_NAME]));
    for (path in candidates)
    {
      try
      {
        if (sys.FileSystem.exists(path) && !sys.FileSystem.isDirectory(path)) return sys.io.File.getContent(path);
      }
      catch (e:Dynamic) {}
    }
    #end
    final assetPath:String = 'assets/data/mod-options/$modId.json';
    if (openfl.utils.Assets.exists(assetPath)) return openfl.utils.Assets.getText(assetPath);
    return null;
  }

  static function parseDefinition(modId:String, modTitle:String, item:Dynamic):Null<ModOptionDefinition>
  {
    if (item == null) return null;
    final id:Null<Dynamic> = JsonUtil.getPath(item, 'id');
    if (id == null) return null;
    final type:String = Std.string(JsonUtil.getPath(item, 'type', 'bool')).toLowerCase();
    final choicesRaw:Dynamic = JsonUtil.getPath(item, 'choices');
    final choices:Array<String> = Std.isOfType(choicesRaw, Array) ? [for (choice in (cast choicesRaw : Array<Dynamic>)) Std.string(choice)] : [];
    var defaultValue:Dynamic = JsonUtil.getPath(item, 'default');
    if (defaultValue == null)
    {
      defaultValue = switch (type)
      {
        case 'bool' | 'checkbox': false;
        case 'list' | 'enum': choices.length > 0 ? choices[0] : '';
        default: 0;
      };
    }
    return {
      modId: modId,
      modTitle: modTitle,
      id: Std.string(id),
      name: Std.string(JsonUtil.getPath(item, 'name', id)),
      description: Std.string(JsonUtil.getPath(item, 'description', '')),
      type: type,
      defaultValue: defaultValue,
      min: toFloat(JsonUtil.getPath(item, 'min'), 0),
      max: toFloat(JsonUtil.getPath(item, 'max'), 100),
      step: toFloat(JsonUtil.getPath(item, 'step'), 1),
      precision: Std.int(toFloat(JsonUtil.getPath(item, 'precision'), 0)),
      choices: choices
    };
  }

  static function toFloat(value:Dynamic, fallback:Float):Float
  {
    if (value == null) return fallback;
    final parsed:Float = Std.parseFloat(Std.string(value));
    return Math.isNaN(parsed) ? fallback : parsed;
  }

  public static function get(modId:String, optionId:String, ?fallback:Dynamic):Dynamic
  {
    final options:Dynamic = Save.instance.getModOptions(modId);
    if (options != null && Reflect.hasField(options, optionId)) return Reflect.field(options, optionId);
    if (fallback != null) return fallback;
    for (definition in listDefinitions())
    {
      if (definition.modId == modId && definition.id == optionId) return definition.defaultValue;
    }
    return null;
  }

  public static function set(modId:String, optionId:String, value:Dynamic):Void
  {
    var options:Dynamic = Save.instance.getModOptions(modId);
    if (options == null) options = {};
    Reflect.setField(options, optionId, value);
    Save.instance.setModOptions(modId, options);
  }

  public static function getCurrent(definition:ModOptionDefinition):Dynamic
  {
    final options:Dynamic = Save.instance.getModOptions(definition.modId);
    if (options != null && Reflect.hasField(options, definition.id)) return Reflect.field(options, definition.id);
    return definition.defaultValue;
  }
}
