package funkin.ui.options;

import funkin.modding.ModOptions;
import funkin.modding.ModOptions.ModOptionDefinition;

class ModOptionsMenu extends PreferencesMenu
{
  public static function hasOptions():Bool
  {
    try
    {
      return ModOptions.listDefinitions().length > 0;
    }
    catch (e:Dynamic)
    {
      return false;
    }
  }

  override function createPrefItems():Void
  {
    for (definition in ModOptions.listDefinitions())
    {
      createModOption(definition);
    }
  }

  function createModOption(definition:ModOptionDefinition):Void
  {
    final description:String = '[${definition.modTitle}] ${definition.description}';
    final current:Dynamic = ModOptions.getCurrent(definition);
    switch (definition.type)
    {
      case 'text' | 'color' | 'key':
        return;

      case 'bool' | 'checkbox':
        createPrefItemCheckbox(definition.name, description, value -> ModOptions.set(definition.modId, definition.id, value), current == true);

      case 'percent' | 'percentage':
        createPrefItemPercentage(definition.name, description, value -> ModOptions.set(definition.modId, definition.id, value), Std.int(toFloat(current)),
          Std.int(definition.min), Std.int(definition.max));

      case 'list' | 'enum':
        if (definition.choices.length == 0) return;
        final values:Map<String, String> = [for (choice in definition.choices) choice => choice];
        final selected:String = definition.choices.contains(Std.string(current)) ? Std.string(current) : definition.choices[0];
        createPrefItemEnum(definition.name, description, values, (key, value) -> ModOptions.set(definition.modId, definition.id, value), selected);

      default:
        createPrefItemNumber(definition.name, description, value -> ModOptions.set(definition.modId, definition.id, value), null, toFloat(current),
          definition.min, definition.max, definition.step <= 0 ? 1 : definition.step, definition.precision);
    }
  }

  static function toFloat(value:Dynamic):Float
  {
    if (value == null) return 0;
    final parsed:Float = Std.parseFloat(Std.string(value));
    return Math.isNaN(parsed) ? 0 : parsed;
  }
}
