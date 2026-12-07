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

  public static final EXTRA_FILES:Array<String> = ['_polymod_settings.json', 'data/settings.json'];

  static var cache:Null<Array<ModOptionDefinition>> = null;

  static var cacheKey:String = '';

  public static function clearCache():Void
  {
    cache = null;
    cacheKey = '';
  }

  public static function listDefinitions():Array<ModOptionDefinition>
  {
    final mods = PolymodHandler.getEnabledMods();
    final key:String = [for (mod in mods) if (mod != null) mod.id].join('|');
    final cached:Null<Array<ModOptionDefinition>> = cache;
    if (cached != null && key == cacheKey) return cached;
    final result:Array<ModOptionDefinition> = [];
    for (mod in mods)
    {
      if (mod == null || mod.id == null) continue;
      final seen:Map<String, Bool> = [];
      final text:Null<String> = readDefinitionFile(mod.id, mod.dirName, mod.modPath);
      if (text != null)
      {
        final raw:Dynamic = JsonUtil.parse(text);
        final options:Dynamic = raw == null ? null : (Std.isOfType(raw, Array) ? raw : JsonUtil.getPath(raw, 'options'));
        if (Std.isOfType(options, Array))
        {
          for (item in (cast options : Array<Dynamic>))
          {
            final definition:Null<ModOptionDefinition> = parseDefinition(mod.id, mod.title ?? mod.id, item);
            if (definition == null || seen.exists(definition.id)) continue;
            seen.set(definition.id, true);
            result.push(definition);
          }
        }
      }
      for (file in EXTRA_FILES)
      {
        final extra:Null<String> = readExtraFile(mod.dirName, mod.modPath, file);
        if (extra == null) continue;
        for (setting in polymod.mods.ModSettings.parse(JsonUtil.clean(extra)))
        {
          if (seen.exists(setting.id)) continue;
          seen.set(setting.id, true);
          result.push(fromSetting(mod.id, mod.title ?? mod.id, setting));
        }
      }
    }
    cache = result;
    cacheKey = key;
    return result;
  }

  static function fromSetting(modId:String, modTitle:String, setting:polymod.mods.ModSettings.ModSetting):ModOptionDefinition
  {
    final step:Float = setting.step ?? (setting.type == INT ? 1 : 0.1);
    var precision:Int = 0;
    if (setting.type != INT)
    {
      final text:String = Std.string(step);
      final dot:Int = text.indexOf('.');
      precision = dot < 0 ? 0 : text.length - dot - 1;
    }
    return {
      modId: modId,
      modTitle: modTitle,
      id: setting.id,
      name: setting.label,
      description: setting.description,
      type: switch (setting.type)
      {
        case BOOL: 'bool';
        case CHOICE: 'list';
        case NUMBER | INT: 'number';
        case COLOR: 'color';
        case KEY: 'key';
        default: 'text';
      },
      defaultValue: setting.defaultValue,
      min: setting.min ?? 0,
      max: setting.max ?? 100,
      step: step,
      precision: precision,
      choices: setting.options ?? []
    };
  }

  static function readExtraFile(dirName:Null<String>, modPath:Null<String>, file:String):Null<String>
  {
    #if sys
    final candidates:Array<String> = [];
    if (modPath != null && modPath != '') candidates.push(haxe.io.Path.join([modPath, file]));
    if (dirName != null && dirName != '') candidates.push(haxe.io.Path.join([PolymodHandler.MOD_FOLDER, dirName, file]));
    for (path in candidates)
    {
      final content:Null<String> = PolymodHandler.readModFile(path);
      if (content != null) return content;
    }
    #end
    return null;
  }

  static function readDefinitionFile(modId:String, dirName:Null<String>, modPath:Null<String>):Null<String>
  {
    #if sys
    final candidates:Array<String> = [];
    if (modPath != null && modPath != '') candidates.push(haxe.io.Path.join([modPath, FILE_NAME]));
    if (dirName != null && dirName != '') candidates.push(haxe.io.Path.join([PolymodHandler.MOD_FOLDER, dirName, FILE_NAME]));
    for (path in candidates)
    {
      final content:Null<String> = PolymodHandler.readModFile(path);
      if (content != null) return content;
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
