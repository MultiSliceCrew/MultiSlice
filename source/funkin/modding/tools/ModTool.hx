package funkin.modding.tools;

#if (sys && !mobile)
import funkin.modding.files.ModFileSystem;
import funkin.modding.legacy.LegacyLayout;
import funkin.modding.tools.ContentCheck.ContentIssue;
import haxe.Json;
import haxe.io.Path;
import polymod.PolymodConfig;
import polymod.format.JsonTolerant;
import polymod.fs.LayeredFileSystem;
import polymod.fs.SysFileSystem;
import polymod.mods.ModExporter;
import polymod.mods.ModLayerSource;
import polymod.mods.ModManifest;
import polymod.mods.ModProject;
import polymod.mods.ModRegistry;
import sys.FileSystem;
import sys.io.File;

using StringTools;

@:nullSafety(Off)
class ModTool
{
  public static inline final FLAG:String = '--mod';

  static final FOLDERS:Array<String> = ['assets/gameplay', 'assets/ui', 'patches/merge', 'scripts', 'art'];

  static final HELP:Array<String> = [
    'MultiSlice $FLAG new <folder> [name]      Makes a mod with its folders and mod.json',
    'MultiSlice $FLAG check <folder>...        Looks for mistakes in mods',
    'MultiSlice $FLAG upgrade <folder> [new]   Copies a mod into the folders of mod.json',
    'MultiSlice $FLAG pack <folder> [file.zip] Makes the file to share, after checking it',
    'MultiSlice $FLAG schemas <folder>         Writes the JSON schemas for code editors'
  ];

  static var from:String = '';

  public static function isCall(args:Array<String>):Bool
  {
    return args.contains(FLAG);
  }

  public static function run(args:Array<String>, folder:String):Int
  {
    from = folder;
    final rest:Array<String> = args.slice(args.indexOf(FLAG) + 1);
    final command:Null<String> = rest.shift();
    try
    {
      return switch (command)
      {
        case 'new' if (rest.length > 0): make(rest[0], rest.slice(1).join(' '));
        case 'check' if (rest.length > 0): checkAll(rest);
        case 'upgrade' if (rest.length > 0): upgrade(rest[0], rest[1]);
        case 'pack' if (rest.length > 0): pack(rest[0], rest[1]);
        case 'schemas' if (rest.length > 0): schemas(rest[0]);
        default: help(command);
      }
    }
    catch (e:Dynamic)
    {
      say('Error: $e');
      return 2;
    }
  }

  static function say(text:String):Void
  {
    Sys.println(text);
  }

  static function help(command:Null<String>):Int
  {
    say(HELP.join('\n'));
    return command == 'help' ? 0 : 2;
  }

  static function locate(path:String):String
  {
    final full:String = Path.isAbsolute(path) ? path : Path.join([from, path]);
    return Path.removeTrailingSlashes(Path.normalize(full));
  }

  static function locateMod(path:String):String
  {
    final full:String = locate(path);
    if (!FileSystem.exists(full))
    {
      final inMods:String = Path.normalize(Path.join([Sys.getCwd(), 'mods', path]));
      if (FileSystem.exists(inMods)) return inMods;
      throw '$full doesn\'t exist.';
    }
    if (!FileSystem.isDirectory(full)) throw '$full is not a folder. Extract the mod first.';
    return full;
  }

  static function save(path:String, content:String):Void
  {
    final folder:String = Path.directory(path);
    if (!FileSystem.exists(folder)) FileSystem.createDirectory(folder);
    File.saveContent(path, content);
  }

  static function make(path:String, name:String):Int
  {
    final folder:String = locate(path);
    if (FileSystem.exists(folder) && FileSystem.isDirectory(folder) && FileSystem.readDirectory(folder).length > 0) throw '$folder already has files.';
    final id:String = ModManifest.idFrom(Path.withoutDirectory(folder));
    final title:String = name == '' ? Path.withoutDirectory(folder) : name;
    ModManifest.schemaUrl = ModSchemas.URL + 'mod.schema.json';
    for (item in FOLDERS) FileSystem.createDirectory('$folder/$item');
    save('$folder/${ModManifest.file}', ModManifest.fromMetadata({
      id: id,
      title: title,
      description: 'What the mod is about.',
      mod_version: '1.0.0',
      contributors: ['Your name'],
      license: 'CC BY 4.0',
      metadata: {game: '>=${Constants.ENGINE_VERSION == '0.0.0' ? '0.0.1' : Constants.ENGINE_VERSION}'}
    }));
    save('$folder/README.md', '# $title\n\nWhat the mod is about, and who made it.\n');
    save('$folder/CHANGELOG.md', '# Changelog\n\n## 1.0.0\n\n- First version.\n');
    final icon:String = 'assets/ui/mods/fallback-icon.png';
    if (FileSystem.exists(icon)) File.copy(icon, '$folder/icon.png');
    say('Made $folder');
    say('Put your files in assets, with the same folders as the game, and look at docs/MODS.md.');
    return 0;
  }

  static function open(folder:String):LayeredFileSystem
  {
    return new LayeredFileSystem(new SysFileSystem({modRoot: Path.directory(folder)}), ModFileSystem.layerMakers());
  }

  static function check(folder:String):Array<ContentIssue>
  {
    final files:LayeredFileSystem = open(folder);
    final dir:String = Path.withoutDirectory(folder);
    final manifest:Null<ModManifest> = ModProject.manifestOf(new ModLayerSource(files.inner, dir, folder));
    final issues:Array<ContentIssue> = [];
    if (manifest != null) for (entry in manifest.issues) issues.push({file: ModManifest.file, message: entry.message, serious: entry.serious});
    else if (!FileSystem.exists('$folder/${PolymodConfig.modMetadataFile}')) issues.push({file: ModManifest.file, message: 'Is missing.', serious: true});
    final content:ContentCheck = new ContentCheck(files.readDirectoryRecursive(folder), file -> files.getFileBytes('$folder/$file'), path -> FileSystem.exists('assets/$path'));
    return issues.concat(content.run());
  }

  static function tell(folder:String, issues:Array<ContentIssue>):Int
  {
    var serious:Int = 0;
    for (issue in issues)
    {
      if (issue.serious) serious++;
      say('${issue.serious ? 'error  ' : 'warning'} ${issue.file == '' ? '' : issue.file + ': '}${issue.message}');
    }
    say('${Path.withoutDirectory(folder)}: $serious errors, ${issues.length - serious} warnings');
    return serious;
  }

  static function checkAll(paths:Array<String>):Int
  {
    var serious:Int = 0;
    for (path in paths)
    {
      final folder:String = locateMod(path);
      serious += tell(folder, check(folder));
    }
    return serious > 0 ? 1 : 0;
  }

  static function pack(path:String, out:Null<String>):Int
  {
    final folder:String = locateMod(path);
    if (tell(folder, check(folder)) > 0)
    {
      say('Fix the errors before sharing it.');
      return 1;
    }
    final files:LayeredFileSystem = open(folder);
    final metadata = files.getMetadataByModDir(Path.withoutDirectory(folder));
    final name:String = metadata == null ? Path.withoutDirectory(folder) : '${ModManifest.idFrom(metadata.id)}-${metadata.modVersion}';
    final target:String = locate(out ?? '$name.zip');
    final result = ModExporter.zip(folder, target, null, Path.withoutDirectory(folder));
    say('Made $target with ${result.files} files.');
    return 0;
  }

  static function upgrade(path:String, out:Null<String>):Int
  {
    final folder:String = locateMod(path);
    if (FileSystem.exists('$folder/${ModManifest.file}')) throw 'It already has a ${ModManifest.file}.';
    final source:String = '$folder/${PolymodConfig.modMetadataFile}';
    if (!FileSystem.exists(source)) throw 'It has no ${PolymodConfig.modMetadataFile}. Mods of other engines don\'t need this.';
    final target:String = out == null ? '$folder-new' : locate(out);
    if (FileSystem.exists(target)) throw '$target already exists.';

    final metadata:Dynamic = JsonTolerant.tryParse(File.getContent(source));
    if (metadata == null) throw '${PolymodConfig.modMetadataFile} is not valid, ${JsonTolerant.problem(File.getContent(source))}.';
    final special:Array<String> = [PolymodConfig.settingsFile, PolymodConfig.conditionsFile, ModRegistry.file, PolymodConfig.redirectFile];
    final sections:Map<String, Dynamic> = [];
    for (file in special)
      if (FileSystem.exists('$folder/$file')) sections.set(file, JsonTolerant.tryParse(File.getContent('$folder/$file')));

    final list:Array<String> = new ModLayerSource(new SysFileSystem({modRoot: Path.directory(folder)}), Path.withoutDirectory(folder), folder).files();
    final legacy:Bool = LegacyLayout.detect(list);
    var count:Int = 0;
    for (file in list)
    {
      if (file == PolymodConfig.modMetadataFile || special.contains(file)) continue;
      final place:String = PolymodConfig.modIconFile.contains(file) ? 'icon.${Path.extension(file)}' : ModProject.sourceOf(legacy ? LegacyLayout.mapFile(file) ?? file : file);
      final full:String = '$target/$place';
      if (!FileSystem.exists(Path.directory(full))) FileSystem.createDirectory(Path.directory(full));
      File.copy('$folder/$file', full);
      count++;
    }
    ModManifest.schemaUrl = ModSchemas.URL + 'mod.schema.json';
    save('$target/${ModManifest.file}', ModManifest.fromMetadata(metadata, sections, Path.withoutDirectory(folder)));
    say('Copied $count files to $target');
    tell(target, check(target));
    return 0;
  }

  static function schemas(path:String):Int
  {
    final folder:String = locate(path);
    say('Wrote ${ModSchemas.write(folder).join(', ')} to $folder');
    return 0;
  }
}
#end
