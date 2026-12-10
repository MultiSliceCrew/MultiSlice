package funkin.modding.archive;

#if sys
import funkin.modding.archive.ArchiveMount.ArchiveKind;
import haxe.io.Path;
import sys.FileSystem;

using StringTools;

class ArchiveMods
{
  public static final WORKSPACE_FOLDER:String = '.multislice';

  public static final EXTENSIONS:Array<String> = ['.zip', '.rar', '.7z'];

  public static var mounts(default, null):Array<ArchiveMount> = [];

  public static var errors(default, null):Map<String, String> = [];

  static var modRoot:String = '';

  static final byId:Map<String, ArchiveMount> = [];

  static var lastSignature:Null<String> = null;

  public static function kindOf(fileName:String):Null<ArchiveKind>
  {
    final lower:String = fileName.toLowerCase();
    if (lower.endsWith('.zip')) return ZIP;
    if (lower.endsWith('.rar')) return RAR;
    if (lower.endsWith('.7z')) return SEVEN_ZIP;
    return null;
  }

  public static function isArchive(fileName:String):Bool
  {
    return kindOf(fileName) != null;
  }

  static function workspaceRoot(root:String):String
  {
    return Path.join([root, WORKSPACE_FOLDER, 'archives']);
  }

  static function signatureOf(root:String, files:Array<String>):String
  {
    final parts:Array<String> = [];
    for (file in files)
    {
      try
      {
        final stat = FileSystem.stat(Path.join([root, file]));
        parts.push('$file:${stat.size}:${stat.mtime.getTime()}');
      }
      catch (e:Dynamic) {}
    }
    return parts.join('|');
  }

  public static function refresh(root:String, force:Bool = false):Void
  {
    if (!FileSystem.exists(root) || !FileSystem.isDirectory(root))
    {
      modRoot = root;
      clear();
      return;
    }
    final entries:Array<String> = FileSystem.readDirectory(root);
    entries.sort(Reflect.compare);
    final archives:Array<String> = [];
    final folders:Array<String> = [];
    for (entry in entries)
    {
      if (entry.startsWith('.')) continue;
      final full:String = Path.join([root, entry]);
      if (FileSystem.isDirectory(full)) folders.push(entry.toLowerCase());
      else if (isArchive(entry)) archives.push(entry);
    }
    final signature:String = signatureOf(root, archives) + '#' + folders.join(',');
    if (!force && root == modRoot && signature == lastSignature) return;
    modRoot = root;
    lastSignature = signature;
    clear();

    final workspaces:String = workspaceRoot(root);
    final used:Array<String> = [];
    for (archive in archives)
    {
      final id:String = Path.withoutExtension(archive);
      if (id.length == 0 || folders.contains(id.toLowerCase()) || byId.exists(id.toLowerCase())) continue;
      final kind:Null<ArchiveKind> = kindOf(archive);
      if (kind == null) continue;
      #if !cpp
      if (kind == RAR || kind == SEVEN_ZIP) continue;
      #end
      final workspace:String = Path.join([workspaces, safeName(id)]);
      used.push(safeName(id));
      try
      {
        FileSystem.createDirectory(workspace);
        final mount:ArchiveMount = new ArchiveMount(id, Path.join([root, archive]), kind, workspace);
        if (!mount.open())
        {
          errors.set(id, mount.error ?? 'Unknown error');
          lime.utils.Log.warn('Could not open the mod archive $archive: ${mount.error}');
          continue;
        }
        mounts.push(mount);
        byId.set(id.toLowerCase(), mount);
      }
      catch (e:Dynamic)
      {
        errors.set(id, Std.string(e));
        lime.utils.Log.warn('Could not open the mod archive $archive: $e');
      }
    }

    if (FileSystem.exists(workspaces))
    {
      for (name in FileSystem.readDirectory(workspaces))
      {
        if (!used.contains(name)) deleteTree(Path.join([workspaces, name]));
      }
    }
  }

  static function clear():Void
  {
    mounts = [];
    errors = [];
    byId.clear();
  }

  public static function invalidate():Void
  {
    lastSignature = null;
  }

  static function safeName(id:String):String
  {
    final result:StringBuf = new StringBuf();
    for (i in 0...id.length)
    {
      final code:Int = StringTools.fastCodeAt(id, i);
      final ok:Bool = (code >= 'a'.code && code <= 'z'.code) || (code >= 'A'.code && code <= 'Z'.code) || (code >= '0'.code && code <= '9'.code)
        || code == '-'.code || code == '_'.code || code == '.'.code;
      result.addChar(ok ? code : '_'.code);
    }
    return result.toString() + '-' + haxe.crypto.Md5.encode(id).substr(0, 6);
  }

  public static function get(id:String):Null<ArchiveMount>
  {
    return byId.get(id.toLowerCase());
  }

  public static function resolve(path:String):Null<{mount:ArchiveMount, relative:String}>
  {
    if (mounts.length == 0) return null;
    final normalized:String = path.replace('\\', '/');
    final root:String = modRoot.replace('\\', '/');
    var rest:Null<String> = null;
    if (normalized.startsWith(root + '/')) rest = normalized.substr(root.length + 1);
    else if (normalized.toLowerCase().startsWith(root.toLowerCase() + '/')) rest = normalized.substr(root.length + 1);
    else if (normalized.startsWith('./' + root + '/')) rest = normalized.substr(root.length + 3);
    if (rest == null) return null;
    while (rest.startsWith('/')) rest = rest.substr(1);
    final slash:Int = rest.indexOf('/');
    final first:String = slash < 0 ? rest : rest.substr(0, slash);
    final mount:Null<ArchiveMount> = byId.get(first.toLowerCase());
    if (mount == null) return null;
    return {mount: mount, relative: slash < 0 ? '' : rest.substr(slash + 1)};
  }

  public static function isMountRoot(path:String):Bool
  {
    var normalized:String = path.replace('\\', '/');
    while (normalized.length > 1 && normalized.endsWith('/')) normalized = normalized.substr(0, normalized.length - 1);
    final root:String = modRoot.replace('\\', '/');
    return normalized == root || normalized == './' + root;
  }

  public static function mountNames():Array<String>
  {
    return [for (mount in mounts) mount.id];
  }

  public static function deleteTree(path:String):Void
  {
    if (!FileSystem.exists(path)) return;
    if (!FileSystem.isDirectory(path))
    {
      FileSystem.deleteFile(path);
      return;
    }
    for (name in FileSystem.readDirectory(path)) deleteTree(Path.join([path, name]));
    FileSystem.deleteDirectory(path);
  }
}
#end
