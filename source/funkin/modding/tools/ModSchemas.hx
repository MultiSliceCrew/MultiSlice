package funkin.modding.tools;

#if (sys && !mobile)
import haxe.Json;
import funkin.util.macro.JsonSchemaMacro;
import polymod.mods.ModManifest;

class ModSchemas
{
  public static inline final URL:String = 'https://raw.githubusercontent.com/MultiSliceCrew/MultiSlice/dev/docs/schemas/';

  public static function all():Map<String, String>
  {
    return [
      'mod' => Json.stringify(ModManifest.schema('MultiSlice mod')),
      'character' => JsonSchemaMacro.of(funkin.data.character.CharacterData),
      'stage' => JsonSchemaMacro.of(funkin.data.stage.StageData),
      'song-metadata' => JsonSchemaMacro.of(funkin.data.song.SongData.SongMetadata),
      'song-chart' => JsonSchemaMacro.of(funkin.data.song.SongData.SongChartData),
      'note-style' => JsonSchemaMacro.of(funkin.data.notestyle.NoteStyleData),
      'level' => JsonSchemaMacro.of(funkin.data.story.level.LevelData)
    ];
  }

  public static function write(folder:String):Array<String>
  {
    if (!sys.FileSystem.exists(folder)) sys.FileSystem.createDirectory(folder);
    final names:Array<String> = [];
    for (name => text in all())
    {
      final file:String = '$name.schema.json';
      sys.io.File.saveContent('$folder/$file', Json.stringify(open(Json.parse(text)), null, '  ') + '\n');
      names.push(file);
    }
    names.sort(Reflect.compare);
    return names;
  }

  static function open(schema:Dynamic):Dynamic
  {
    if (!Reflect.isObject(schema) || Std.isOfType(schema, String)) return schema;
    if (Std.isOfType(schema, Array)) return [for (item in (schema : Array<Dynamic>)) open(item)];
    for (name in Reflect.fields(schema)) Reflect.setField(schema, name, open(Reflect.field(schema, name)));
    final properties:Dynamic = Reflect.field(schema, 'properties');
    if (properties != null && !Reflect.hasField(properties, "$schema")) Reflect.setField(properties, "$schema", {type: 'string'});
    return schema;
  }
}
#end
