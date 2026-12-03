package funkin.modding.archive;

#if sys
import haxe.io.Bytes;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;

class DirectoryStorage implements ModStorage
{
  public final root:String;

  public function new(root:String)
  {
    this.root = root;
  }

  inline function full(path:String):String
  {
    final relative:String = ArchiveMount.normalize(path);
    return relative.length == 0 ? root : Path.join([root, relative]);
  }

  public function exists(path:String):Bool
  {
    final target:String = full(path);
    return funkin.modding.ModTreeCache.exists(target, true) ?? FileSystem.exists(target);
  }

  public function isFile(path:String):Bool
  {
    final target:String = full(path);
    final cached:Null<Bool> = funkin.modding.ModTreeCache.exists(target, true);
    if (cached != null) return cached && funkin.modding.ModTreeCache.isDirectory(target, true) != true;
    return FileSystem.exists(target) && !FileSystem.isDirectory(target);
  }

  public function isDirectory(path:String):Bool
  {
    final target:String = full(path);
    final cached:Null<Bool> = funkin.modding.ModTreeCache.isDirectory(target, true);
    if (cached != null) return cached;
    return FileSystem.exists(target) && FileSystem.isDirectory(target);
  }

  public function readDirectory(path:String):Array<String>
  {
    if (!isDirectory(path)) return [];
    return funkin.modding.ModTreeCache.readDirectory(full(path), true) ?? FileSystem.readDirectory(full(path));
  }

  public function getContent(path:String):Null<String>
  {
    return isFile(path) ? File.getContent(full(path)) : null;
  }

  public function getBytes(path:String):Null<Bytes>
  {
    return isFile(path) ? File.getBytes(full(path)) : null;
  }

  public function stamp(path:String):String
  {
    final target:String = full(path);
    if (!FileSystem.exists(target)) return '';
    final stat = FileSystem.stat(target);
    return '${stat.size}:${stat.mtime.getTime()}';
  }

  public function write(path:String, content:String):Void
  {
    final target:String = full(path);
    FileSystem.createDirectory(Path.directory(target));
    if (!FileSystem.exists(target) || File.getContent(target) != content)
    {
      File.saveContent(target, content);
      funkin.modding.ModTreeCache.notifyChanged(target);
    }
  }

  public function delete(path:String):Void
  {
    if (isFile(path))
    {
      FileSystem.deleteFile(full(path));
      funkin.modding.ModTreeCache.notifyChanged(full(path));
    }
  }

  public function listFiles():Array<String>
  {
    final result:Array<String> = [];
    collect('', result);
    return result;
  }

  function collect(relative:String, output:Array<String>):Void
  {
    for (name in readDirectory(relative))
    {
      final child:String = relative.length > 0 ? '$relative/$name' : name;
      if (isDirectory(child)) collect(child, output);
      else
        output.push(child);
    }
  }
}
#end
