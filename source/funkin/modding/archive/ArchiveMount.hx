package funkin.modding.archive;

#if sys
import haxe.io.Bytes;
import haxe.io.Path;
import polymod.util.zip.ZipParser;
import sys.FileSystem;
import sys.io.File;

using StringTools;

enum ArchiveKind
{
  ZIP;
  RAR;
  SEVEN_ZIP;
}

typedef ArchiveEntry =
{
  name:String,
  source:String,
  size:Float,
  stamp:String,
  ?offset:Int,
  ?packed:Int
}

class ArchiveMount implements ModStorage
{
  public final id:String;

  public final archivePath:String;

  public final kind:ArchiveKind;

  public final workspace:String;

  public final generatedDir:String;

  public final contentDir:String;

  public var signature(default, null):String;

  public var prefix(default, null):String = '';

  public var error(default, null):Null<String> = null;

  final entries:Map<String, ArchiveEntry> = [];

  final children:Map<String, Array<String>> = [];

  public function new(id:String, archivePath:String, kind:ArchiveKind, workspace:String)
  {
    this.id = id;
    this.archivePath = archivePath;
    this.kind = kind;
    this.workspace = workspace;
    generatedDir = Path.join([workspace, 'generated']);
    contentDir = Path.join([workspace, 'content']);
    final stat = FileSystem.stat(archivePath);
    signature = '${kind}:${stat.size}:${stat.mtime.getTime()}';
  }

  public static function normalize(path:String):String
  {
    var result:String = path.replace('\\', '/');
    while (result.startsWith('./')) result = result.substr(2);
    while (result.startsWith('/')) result = result.substr(1);
    while (result.endsWith('/')) result = result.substr(0, result.length - 1);
    final parts:Array<String> = [];
    for (part in result.split('/'))
    {
      if (part.length == 0 || part == '.') continue;
      if (part == '..')
      {
        parts.pop();
        continue;
      }
      parts.push(part);
    }
    return parts.join('/');
  }

  static inline function key(path:String):String
  {
    return path.toLowerCase();
  }

  public function open():Bool
  {
    try
    {
      final raw:Array<ArchiveEntry> = switch (kind)
      {
        case ZIP: readZipIndex();
        case RAR | SEVEN_ZIP: readExtractedContent();
      };
      prefix = findRoot(raw);
      buildIndex(raw);
      return true;
    }
    catch (e:Dynamic)
    {
      error = Std.string(e);
      return false;
    }
  }

  function readZipIndex():Array<ArchiveEntry>
  {
    final zip:ZipParser = new ZipParser(archivePath);
    final result:Array<ArchiveEntry> = [];
    for (header in zip.centralDirectoryRecords)
    {
      final name:String = header.fileName;
      if (name.endsWith('/')) continue;
      final crc:String = header.crc32code.length >= 4 ? Std.string(header.crc32code.getInt32(0)) : '0';
      result.push({
        name: normalize(name),
        source: name,
        size: header.uncompressedSize,
        stamp: '$crc:${header.uncompressedSize}',
        offset: header.localFileHeaderOffset,
        packed: header.compressedSize
      });
    }
    return result;
  }

  function readExtractedContent():Array<ArchiveEntry>
  {
    #if cpp
    final markerPath:String = Path.join([workspace, 'archive.json']);
    var ready:Bool = false;
    if (FileSystem.exists(markerPath) && FileSystem.exists(contentDir))
    {
      final marker:Dynamic = try haxe.Json.parse(File.getContent(markerPath)) catch (e:Dynamic) null;
      ready = marker != null && marker.signature == signature;
    }
    if (!ready)
    {
      ArchiveMods.deleteTree(contentDir);
      FileSystem.createDirectory(contentDir);
      final onEntry = (name:String, size:Float, data:Null<haxe.io.BytesData>) ->
      {
        final relative:String = normalize(name);
        if (relative.length == 0) return false;
        if (data == null) return true;
        final target:String = Path.join([contentDir, relative]);
        FileSystem.createDirectory(Path.directory(target));
        File.saveBytes(target, Bytes.ofData(data));
        return true;
      };
      final status:Int = kind == SEVEN_ZIP ? SevenZipNative.walk(archivePath, onEntry) : RarNative.walk(archivePath, onEntry);
      if (status != 0)
      {
        ArchiveMods.deleteTree(contentDir);
        final reason:String = kind == SEVEN_ZIP ? SevenZipNative.describe(status) : RarNative.describe(status);
        throw 'Could not read ${Path.withoutDirectory(archivePath)}: $reason';
      }
      File.saveContent(markerPath, haxe.Json.stringify({signature: signature}));
    }
    final result:Array<ArchiveEntry> = [];
    collectDisk(contentDir, '', result);
    return result;
    #else
    throw 'RAR and 7z archives are not supported on this platform.';
    #end
  }

  static function collectDisk(root:String, relative:String, output:Array<ArchiveEntry>):Void
  {
    final folder:String = relative.length > 0 ? Path.join([root, relative]) : root;
    if (!FileSystem.exists(folder)) return;
    for (name in FileSystem.readDirectory(folder))
    {
      final child:String = relative.length > 0 ? '$relative/$name' : name;
      final full:String = Path.join([root, child]);
      if (FileSystem.isDirectory(full))
      {
        collectDisk(root, child, output);
        continue;
      }
      final stat = FileSystem.stat(full);
      output.push({name: child, source: child, size: stat.size, stamp: '${stat.size}:${stat.mtime.getTime()}'});
    }
  }

  static final ROOT_MARKERS:Array<String> = [
    'mod.json', '_polymod_meta.json', 'pack.json', 'weeks', 'characters', 'stages', 'custom_events', 'custom_notetypes', 'data', 'songs', 'images', 'music',
    'sounds', 'scripts', 'shared', 'gameplay', 'ui'
  ];

  static function findRoot(raw:Array<ArchiveEntry>):String
  {
    final dirChildren:Map<String, Array<String>> = [];
    for (entry in raw)
    {
      final parts:Array<String> = entry.name.toLowerCase().split('/');
      var parent:String = '';
      for (part in parts)
      {
        final list:Array<String> = dirChildren.get(parent) ?? [];
        if (!list.contains(part)) list.push(part);
        dirChildren.set(parent, list);
        parent = parent.length > 0 ? '$parent/$part' : part;
      }
    }
    var level:Array<String> = [''];
    for (_ in 0...4)
    {
      final next:Array<String> = [];
      for (dir in level)
      {
        final list:Array<String> = dirChildren.get(dir) ?? [];
        if (list.contains('mod.json') || list.contains('_polymod_meta.json') || list.contains('pack.json')) return dir;
      }
      for (dir in level)
      {
        final list:Array<String> = dirChildren.get(dir) ?? [];
        var markers:Int = 0;
        for (marker in ROOT_MARKERS) if (list.contains(marker)) markers++;
        if (markers >= 2 || (markers == 1 && list.length > 1)) return dir;
      }
      for (dir in level)
      {
        for (child in dirChildren.get(dir) ?? [])
        {
          final path:String = dir.length > 0 ? '$dir/$child' : child;
          if (dirChildren.exists(path)) next.push(path);
        }
      }
      if (next.length == 0) break;
      level = next;
    }
    return '';
  }

  function buildIndex(raw:Array<ArchiveEntry>):Void
  {
    final lowerPrefix:String = prefix.toLowerCase();
    for (entry in raw)
    {
      var relative:String = entry.name;
      if (lowerPrefix.length > 0)
      {
        if (!relative.toLowerCase().startsWith(lowerPrefix + '/')) continue;
        relative = relative.substr(prefix.length + 1);
      }
      if (relative.length == 0) continue;
      entries.set(key(relative), entry);
      var path:String = relative;
      while (true)
      {
        final slash:Int = path.lastIndexOf('/');
        final parent:String = slash < 0 ? '' : path.substr(0, slash);
        final name:String = slash < 0 ? path : path.substr(slash + 1);
        final list:Null<Array<String>> = children.get(key(parent));
        if (list == null) children.set(key(parent), [name]);
        else if (!list.contains(name)) list.push(name);
        else
          break;
        if (slash < 0) break;
        path = parent;
      }
    }
    if (!children.exists('')) children.set('', []);
  }

  function generatedPath(relative:String):String
  {
    return relative.length == 0 ? generatedDir : Path.join([generatedDir, relative]);
  }

  function findGenerated(relative:String):Null<String>
  {
    if (!FileSystem.exists(generatedDir)) return null;
    final direct:String = generatedPath(relative);
    if (FileSystem.exists(direct)) return direct;
    var current:String = generatedDir;
    for (part in relative.split('/'))
    {
      if (part.length == 0) continue;
      if (!FileSystem.exists(current) || !FileSystem.isDirectory(current)) return null;
      var found:Null<String> = null;
      for (name in FileSystem.readDirectory(current))
      {
        if (name.toLowerCase() == part.toLowerCase())
        {
          found = name;
          break;
        }
      }
      if (found == null) return null;
      current = Path.join([current, found]);
    }
    return current;
  }

  public function isFile(path:String):Bool
  {
    final relative:String = normalize(path);
    final generated:Null<String> = findGenerated(relative);
    if (generated != null) return !FileSystem.isDirectory(generated);
    return entries.exists(key(relative));
  }

  public function isDirectory(path:String):Bool
  {
    final relative:String = normalize(path);
    if (relative.length == 0) return true;
    if (children.exists(key(relative))) return true;
    final generated:Null<String> = findGenerated(relative);
    return generated != null && FileSystem.isDirectory(generated);
  }

  public function exists(path:String):Bool
  {
    return isFile(path) || isDirectory(path);
  }

  public function readDirectory(path:String):Array<String>
  {
    final relative:String = normalize(path);
    final result:Array<String> = (children.get(key(relative)) ?? []).copy();
    final generated:Null<String> = findGenerated(relative);
    if (generated != null && FileSystem.isDirectory(generated))
    {
      final lower:Array<String> = [for (name in result) name.toLowerCase()];
      for (name in FileSystem.readDirectory(generated))
      {
        if (!lower.contains(name.toLowerCase())) result.push(name);
      }
    }
    return result;
  }

  public function getBytes(path:String):Null<Bytes>
  {
    final relative:String = normalize(path);
    final generated:Null<String> = findGenerated(relative);
    if (generated != null && !FileSystem.isDirectory(generated)) return File.getBytes(generated);
    final entry:Null<ArchiveEntry> = entries.get(key(relative));
    if (entry == null) return null;
    switch (kind)
    {
      case ZIP:
        return readZipEntry(entry);
      case RAR | SEVEN_ZIP:
        final full:String = Path.join([contentDir, entry.source]);
        return FileSystem.exists(full) ? File.getBytes(full) : null;
    }
  }

  function readZipEntry(entry:ArchiveEntry):Null<Bytes>
  {
    if (entry.size == 0) return Bytes.alloc(0);
    if (entry.offset == null || entry.packed == null) return null;
    final input = File.read(archivePath, true);
    try
    {
      input.seek(entry.offset, SeekBegin);
      final fixed:Bytes = Bytes.alloc(30);
      input.readFullBytes(fixed, 0, 30);
      if (fixed.getInt32(0) != 0x04034b50) throw 'Invalid local header';
      final method:Int = fixed.getUInt16(8);
      final skip:Int = fixed.getUInt16(26) + fixed.getUInt16(28);
      input.seek(entry.offset + 30 + skip, SeekBegin);
      final data:Bytes = Bytes.alloc(entry.packed);
      input.readFullBytes(data, 0, data.length);
      input.close();
      return switch (method)
      {
        case 0: data;
        case 8: inflate(data, Std.int(entry.size));
        default: null;
      };
    }
    catch (e:Dynamic)
    {
      input.close();
      return null;
    }
  }

  static function inflate(data:Bytes, size:Int):Bytes
  {
    #if (cpp || hl || neko || eval)
    final output:Bytes = Bytes.alloc(size);
    final stream:haxe.zip.Uncompress = new haxe.zip.Uncompress(-15);
    stream.setFlushMode(haxe.zip.FlushMode.FINISH);
    final result = stream.execute(data, 0, output, 0);
    stream.close();
    if (result.write != size) throw 'Corrupted ZIP entry';
    return output;
    #else
    final inflater:haxe.zip.InflateImpl = new haxe.zip.InflateImpl(new haxe.io.BytesInput(data), false, false);
    final output:Bytes = Bytes.alloc(size);
    var position:Int = 0;
    while (position < size)
    {
      final read:Int = inflater.readBytes(output, position, size - position);
      if (read <= 0) break;
      position += read;
    }
    return output;
    #end
  }

  public function getContent(path:String):Null<String>
  {
    final bytes:Null<Bytes> = getBytes(path);
    return bytes == null ? null : bytes.toString();
  }

  public function stamp(path:String):String
  {
    final relative:String = normalize(path);
    final entry:Null<ArchiveEntry> = entries.get(key(relative));
    if (entry != null) return entry.stamp;
    final generated:Null<String> = findGenerated(relative);
    if (generated != null && !FileSystem.isDirectory(generated))
    {
      final stat = FileSystem.stat(generated);
      return '${stat.size}:${stat.mtime.getTime()}';
    }
    return '';
  }

  public function write(path:String, content:String):Void
  {
    final target:String = generatedPath(normalize(path));
    FileSystem.createDirectory(Path.directory(target));
    if (!FileSystem.exists(target) || File.getContent(target) != content) File.saveContent(target, content);
  }

  public function delete(path:String):Void
  {
    final target:Null<String> = findGenerated(normalize(path));
    if (target != null && !FileSystem.isDirectory(target)) FileSystem.deleteFile(target);
  }

  public function listFiles():Array<String>
  {
    final result:Array<String> = [];
    collectFiles('', result);
    return result;
  }

  function collectFiles(relative:String, output:Array<String>):Void
  {
    for (name in readDirectory(relative))
    {
      final child:String = relative.length > 0 ? '$relative/$name' : name;
      if (isDirectory(child)) collectFiles(child, output);
      else
        output.push(child);
    }
  }

  public function realPath(path:String):Null<String>
  {
    final relative:String = normalize(path);
    final generated:Null<String> = findGenerated(relative);
    if (generated != null) return generated;
    final entry:Null<ArchiveEntry> = entries.get(key(relative));
    if (entry == null) return null;
    if (kind == RAR || kind == SEVEN_ZIP) return Path.join([contentDir, entry.source]);
    final target:String = Path.join([workspace, 'cache', relative]);
    if (FileSystem.exists(target) && FileSystem.stat(target).size == entry.size) return target;
    final bytes:Null<Bytes> = getBytes(relative);
    if (bytes == null) return null;
    FileSystem.createDirectory(Path.directory(target));
    File.saveBytes(target, bytes);
    return target;
  }
}
#end
