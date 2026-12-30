package funkin.modding.files;

#if sys
import funkin.modding.PolymodHandler;
import funkin.modding.archive.ArchiveMods;
import funkin.modding.core.RootMod;
import funkin.util.file.JsonUtil;
import haxe.Json;
import polymod.PolymodConfig;

using StringTools;

class ModDiskFileSystem extends polymod.fs.SysFileSystem
{
  static final BLOCKED:String = '\u0000';

  static final ICON_NAMES:Array<String> = ['pack.png', 'icon.png', 'modIcon.png'];

  public function new(params:polymod.fs.ZipFileSystem.ZipFileSystemParams)
  {
    super(params);
    ModTreeCache.setRoot(modRoot);
    ModTreeCache.revalidate();
    ArchiveMods.refresh(modRoot);
  }

  static function cleanPath(path:String):String
  {
    return haxe.io.Path.removeTrailingSlashes(haxe.io.Path.normalize(path.replace('\\', '/')));
  }

  function rootPrefix():String
  {
    return cleanPath(modRoot) + '/' + RootMod.DIR;
  }

  function isRootModRoot(path:String):Bool
  {
    return cleanPath(path) == rootPrefix();
  }

  function mapRoot(path:String):String
  {
    final clean:String = cleanPath(path);
    final prefix:String = rootPrefix();
    if (clean == prefix) return cleanPath(modRoot);
    if (!clean.startsWith(prefix + '/')) return path;
    final rest:String = clean.substr(prefix.length + 1);
    final slash:Int = rest.indexOf('/');
    final first:String = slash < 0 ? rest : rest.substr(0, slash);
    if (!RootMod.isRootEntry(first)) return BLOCKED;
    return cleanPath(modRoot) + '/' + rest;
  }

  public override function exists(path:String):Bool
  {
    return realExists(path) || virtualMetadataDir(path) != null || virtualIconSource(path) != null;
  }

  function realExists(path:String):Bool
  {
    if (isRootModRoot(path)) return RootMod.hasContent(modRoot);
    path = mapRoot(path);
    if (path == BLOCKED) return false;
    final target = ArchiveMods.resolve(path);
    if (target != null) return target.mount.exists(target.relative);
    final cached:Null<Bool> = ModTreeCache.exists(path);
    if (cached != null) return cached;
    return super.exists(path);
  }

  public override function isDirectory(path:String):Bool
  {
    if (isRootModRoot(path)) return RootMod.hasContent(modRoot);
    path = mapRoot(path);
    if (path == BLOCKED) return false;
    final target = ArchiveMods.resolve(path);
    if (target != null) return target.mount.isDirectory(target.relative);
    final cached:Null<Bool> = ModTreeCache.isDirectory(path);
    if (cached != null) return cached;
    return super.isDirectory(path);
  }

  public override function readDirectory(path:String):Array<String>
  {
    if (isRootModRoot(path)) return RootMod.entries(modRoot);
    path = mapRoot(path);
    if (path == BLOCKED) return [];
    final target = ArchiveMods.resolve(path);
    if (target != null) return target.mount.readDirectory(target.relative);
    final result:Array<String> = ModTreeCache.readDirectory(path) ?? super.readDirectory(path);
    if (ArchiveMods.isMountRoot(path))
    {
      final filtered:Array<String> = [
        for (name in result)
          if (!name.startsWith('.') && !ArchiveMods.isArchive(name) && !RootMod.isRootEntry(name)) name
      ];
      if (RootMod.hasContent(modRoot) && !filtered.contains(RootMod.DIR)) filtered.push(RootMod.DIR);
      final lower:Array<String> = [for (name in filtered) name.toLowerCase()];
      for (name in ArchiveMods.mountNames())
      {
        if (!lower.contains(name.toLowerCase())) filtered.push(name);
      }
      return filtered;
    }
    return result;
  }

  public override function getFileBytes(path:String):Null<haxe.io.Bytes>
  {
    path = mapRoot(virtualIconSource(path) ?? path);
    if (path == BLOCKED) return null;
    final target = ArchiveMods.resolve(path);
    if (target != null) return target.mount.getBytes(target.relative);
    final resolved:Null<String> = ModTreeCache.resolve(path);
    return resolved == null ? null : super.getFileBytes(resolved);
  }

  public override function getFileContent(path:String):Null<String>
  {
    final virtualDir:Null<String> = virtualMetadataDir(path);
    if (virtualDir != null) return buildVirtualMetadata(virtualDir);
    path = mapRoot(path);
    if (path == BLOCKED) return null;
    final target = ArchiveMods.resolve(path);
    if (target != null) return target.mount.getContent(target.relative);
    final resolved:Null<String> = ModTreeCache.resolve(path);
    return resolved == null ? null : super.getFileContent(resolved);
  }

  public override function diskPath(path:String):Null<String>
  {
    path = mapRoot(virtualIconSource(path) ?? path);
    if (path == BLOCKED || ArchiveMods.resolve(path) != null) return null;
    final resolved:Null<String> = ModTreeCache.resolve(path);
    return resolved == null ? null : super.diskPath(resolved);
  }

  function modDirOf(path:String, fileName:String):Null<String>
  {
    final clean:String = cleanPath(path);
    if (haxe.io.Path.withoutDirectory(clean) != fileName) return null;
    final dir:String = haxe.io.Path.directory(clean);
    if (cleanPath(haxe.io.Path.directory(dir)) != cleanPath(modRoot)) return null;
    final name:String = haxe.io.Path.withoutDirectory(dir);
    if (name.length == 0 || name.startsWith('.') || name.startsWith('_')) return null;
    return isDirectory(dir) ? dir : null;
  }

  function virtualMetadataDir(path:String):Null<String>
  {
    final dir:Null<String> = modDirOf(path, PolymodConfig.modMetadataFile);
    if (dir == null || realExists(path)) return null;
    return dir;
  }

  function virtualIconSource(path:String):Null<String>
  {
    for (iconFile in PolymodConfig.modIconFile)
    {
      final dir:Null<String> = modDirOf(path, iconFile);
      if (dir == null) continue;
      if (realExists(path)) return null;
      for (candidate in ICON_NAMES)
      {
        final source:String = haxe.io.Path.join([dir, candidate]);
        if (realExists(source)) return source;
      }
    }
    return null;
  }

  function buildVirtualMetadata(dir:String):String
  {
    final name:String = haxe.io.Path.withoutDirectory(dir);
    var title:String = name == RootMod.DIR ? RootMod.TITLE : name;
    var description:String = name == RootMod.DIR ? 'Files placed straight in the mods folder.' : '';
    final packText:Null<String> = readPack(dir);
    final pack:Dynamic = packText == null ? null : try Json.parse(JsonUtil.clean(packText)) catch (e:Dynamic) null;
    if (pack != null)
    {
      final packName:Dynamic = Reflect.field(pack, 'name');
      final packDescription:Dynamic = Reflect.field(pack, 'description');
      if (packName != null && Std.string(packName).trim().length > 0) title = Std.string(packName).trim();
      if (packDescription != null) description = Std.string(packDescription);
    }
    final global:Bool = funkin.modding.psych.PsychDataConverter.runsGlobally(pack);
    return Json.stringify({
      title: title,
      description: description,
      api_version: PolymodHandler.API_VERSION,
      mod_version: '1.0.0',
      license: '',
      homepage: '',
      contributors: [],
      isGlobal: global
    });
  }

  function readPack(dir:String):Null<String>
  {
    final path:String = haxe.io.Path.join([dir, 'pack.json']);
    return realExists(path) ? getFileContent(path) : null;
  }

  public override function onLoadMod(modId:String):Void
  {
    if (!isArchiveMod(modId) && hasRealMetadata(modId)) super.onLoadMod(modId);
  }

  public override function onUnloadMod(modId:String):Void
  {
    if (!isArchiveMod(modId) && hasRealMetadata(modId)) super.onUnloadMod(modId);
  }

  function hasRealMetadata(modId:String):Bool
  {
    final dir:String = modMetadataLocations.get(modId) ?? modId;
    if (dir == RootMod.DIR) return false;
    return realExists(haxe.io.Path.join([modRoot, dir, PolymodConfig.modMetadataFile]));
  }

  function isArchiveMod(modId:String):Bool
  {
    final dir:Null<String> = modMetadataLocations.get(modId);
    return ArchiveMods.get(dir ?? modId) != null;
  }
}
#end
