package funkin.ui.debug.script;

import funkin.ui.debug.script.ScriptTemplates.ScriptLanguage;
import haxe.io.Path;

typedef ScriptFile =
{
  var id:String;
  var name:String;
  var folder:String;
  var owner:String;
}

typedef ScriptModTarget =
{
  var id:String;
  var title:String;
  var path:String;
}

class ScriptFiles
{
  public static final GAME:String = 'Game';

  public static function mods():Array<ScriptModTarget>
  {
    final result:Array<ScriptModTarget> = [];
    #if sys
    for (mod in polymod.Polymod.getLoadedMods())
    {
      if (mod == null || mod.modPath == null) continue;
      if (!sys.FileSystem.exists(mod.modPath) || !sys.FileSystem.isDirectory(mod.modPath)) continue;
      result.push({id: mod.id, title: mod.title ?? mod.id, path: mod.modPath});
    }
    #end
    return result;
  }

  public static function relative(id:String):String
  {
    final colon:Int = id.indexOf(':');
    final clean:String = colon >= 0 ? id.substr(colon + 1) : id;
    return clean.startsWith('assets/') ? clean.substr(7) : clean;
  }

  public static function pathOf(id:String):Null<String>
  {
    #if sys
    try
    {
      final path:Null<String> = openfl.utils.Assets.getPath(id);
      if (path != null && sys.FileSystem.exists(path) && !sys.FileSystem.isDirectory(path)) return path;
    }
    catch (e:Dynamic) {}
    #end
    return null;
  }

  public static function pathIn(mod:ScriptModTarget, relative:String):String
  {
    #if sys
    if (sys.FileSystem.exists(Path.join([mod.path, polymod.mods.ModManifest.file]))) return Path.join([mod.path, polymod.mods.ModProject.sourceOf(relative)]);
    #end
    return Path.join([mod.path, relative]);
  }

  public static function isInMod(path:String):Bool
  {
    final real:String = normalize(path);
    for (mod in mods()) if (real.startsWith(normalize(mod.path) + '/')) return true;
    return false;
  }

  static function normalize(path:String):String
  {
    final text:String = Path.normalize(path);
    return text.startsWith('./') ? text.substr(2) : text;
  }

  public static function list():Array<ScriptFile>
  {
    final folders:Array<{owner:String, path:String}> = [for (mod in mods()) {owner: mod.id, path: normalize(mod.path) + '/'}];
    final seen:Map<String, Bool> = [];
    final result:Array<ScriptFile> = [];
    for (id in openfl.utils.Assets.list())
    {
      final extension:String = '.' + Path.extension(id).toLowerCase();
      if (ScriptTemplates.EXTENSIONS.indexOf(extension) < 0) continue;
      final clean:String = relative(id);
      if (seen.exists(clean)) continue;
      seen.set(clean, true);
      var owner:String = GAME;
      if (folders.length > 0)
      {
        final path:Null<String> = pathOf(id);
        if (path != null)
        {
          final real:String = normalize(path);
          for (folder in folders) if (real.startsWith(folder.path)) owner = folder.owner;
        }
      }
      result.push({id: id, name: Path.withoutDirectory(clean), folder: Path.directory(clean), owner: owner});
    }
    result.sort((a, b) ->
    {
      final first:String = '${a.folder}/${a.name}'.toLowerCase();
      final second:String = '${b.folder}/${b.name}'.toLowerCase();
      return first < second ? -1 : (first > second ? 1 : 0);
    });
    return result;
  }

  public static function folderFor(template:String, language:ScriptLanguage, id:String):String
  {
    if (template.endsWith('Module')) return 'scripts/modules';
    if (template.endsWith('Character')) return 'scripts/characters';
    if (template.contains('Global')) return 'scripts';
    if (template.contains('Stage')) return language == HSCRIPT ? 'scripts/stages' : 'scripts/stages/$id';
    return language == HSCRIPT ? 'scripts/songs' : 'scripts/songs/$id';
  }

  public static function write(path:String, text:String):Void
  {
    #if sys
    final folder:String = Path.directory(path);
    if (folder.length > 0 && !sys.FileSystem.exists(folder)) sys.FileSystem.createDirectory(folder);
    #end
    funkin.util.file.FileUtil.writeStringToPath(path, text, Force);
  }
}
