package funkin.modding.psych;

using StringTools;

class PsychFiles
{
  static function clean(path:String):String
  {
    final result:String = path.replace('\\', '/');
    return result.startsWith('./') ? result.substr(2) : result;
  }

  public static function candidates(path:String):Array<String>
  {
    final key:String = clean(path);
    final result:Array<String> = ['assets/$key', key];
    if (key.startsWith('assets/shared/')) result.unshift('assets/' + key.substr('assets/shared/'.length));
    return result;
  }

  public static function asset(path:String):Null<String>
  {
    for (candidate in candidates(path)) if (openfl.utils.Assets.exists(candidate)) return candidate;
    return null;
  }

  @:access(funkin.modding.lua.PsychExtraFunctions)
  public static function real(path:String):Null<String>
  {
    #if (sys && FEATURE_LUA)
    final key:String = clean(path);
    return key.startsWith('mods/') ? funkin.modding.lua.PsychExtraFunctions.sandboxPath(key, false) : null;
    #else
    return null;
    #end
  }

  public static function exists(path:Null<String>):Bool
  {
    if (path == null || path.length == 0) return false;
    if (asset(path) != null) return true;
    if (isFolder(path)) return true;
    #if sys
    final target:Null<String> = real(path);
    return target != null && sys.FileSystem.exists(target);
    #else
    return false;
    #end
  }

  public static function isFolder(path:Null<String>):Bool
  {
    if (path == null) return false;
    #if sys
    final target:Null<String> = real(path);
    if (target != null) return sys.FileSystem.exists(target) && sys.FileSystem.isDirectory(target);
    #end
    final prefix:String = folderPrefix(path);
    for (entry in openfl.utils.Assets.list()) if (isInside(entry, prefix)) return true;
    return false;
  }

  static function isInside(entry:String, prefix:String):Bool
  {
    return entry.length > prefix.length && (entry.startsWith(prefix) || entry.substr(0, prefix.length).toLowerCase() == prefix.toLowerCase());
  }

  static function folderPrefix(path:String):String
  {
    var key:String = clean(path);
    if (key.startsWith('assets/shared/')) key = 'assets/' + key.substr('assets/shared/'.length);
    if (!key.startsWith('assets/')) key = 'assets/$key';
    return key.endsWith('/') ? key : '$key/';
  }

  public static function read(path:Null<String>):Null<String>
  {
    if (path == null) return null;
    final found:Null<String> = asset(path);
    if (found != null) return openfl.utils.Assets.getText(found);
    #if sys
    final target:Null<String> = real(path);
    if (target != null && sys.FileSystem.exists(target) && !sys.FileSystem.isDirectory(target)) return sys.io.File.getContent(target);
    #end
    return null;
  }

  public static function list(path:String):Array<String>
  {
    #if sys
    final target:Null<String> = real(path);
    if (target != null)
    {
      if (!sys.FileSystem.exists(target) || !sys.FileSystem.isDirectory(target)) return [];
      final files:Array<String> = sys.FileSystem.readDirectory(target);
      files.sort(Reflect.compare);
      return files;
    }
    #end
    final prefix:String = folderPrefix(path);
    final names:Array<String> = [];
    for (entry in openfl.utils.Assets.list())
    {
      if (!isInside(entry, prefix)) continue;
      final name:String = entry.substr(prefix.length).split('/')[0];
      if (name.length > 0 && !names.contains(name)) names.push(name);
    }
    names.sort(Reflect.compare);
    return names;
  }

  public static function write(path:String, content:String):Bool
  {
    #if sys
    final target:Null<String> = real(clean(path).startsWith('mods/') ? path : 'mods/$path');
    if (target == null) return false;
    try
    {
      sys.FileSystem.createDirectory(haxe.io.Path.directory(target));
      sys.io.File.saveContent(target, content);
      return true;
    }
    catch (e:Dynamic) {}
    #end
    return false;
  }
}
