package funkin.modding;

import funkin.util.JsonUtil;
import haxe.Json;
import polymod.PolymodConfig;
#if sys
import funkin.modding.archive.ArchiveMods;
import funkin.modding.archive.ArchiveMount;
#end

using StringTools;

class ModFileSystem extends #if sys polymod.fs.SysFileSystem #else polymod.fs.MemoryZipFileSystem #end
{
  static final SEMVER:EReg = ~/^\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?(\+[0-9A-Za-z.-]+)?$/;

  static final NUMBERS:EReg = ~/(\d+)(?:\.(\d+))?(?:\.(\d+))?/;

  #if sys
  public function new(params:polymod.fs.ZipFileSystem.ZipFileSystemParams)
  {
    super(params);
    ModTreeCache.setRoot(modRoot);
    ModTreeCache.revalidate();
    ArchiveMods.refresh(modRoot);
  }

  public function refreshArchives(force:Bool = false):Void
  {
    legacyLayouts.clear();
    ArchiveMods.refresh(modRoot, force);
  }

  static final BLOCKED:String = '\u0000';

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
    if (realExists(path)) return true;
    if (legacyTarget(path) != null || legacyFolder(path)) return true;
    return virtualMetadataDir(path) != null || virtualIconSource(path) != null;
  }

  final legacyLayouts:Map<String, funkin.modding.legacy.LegacyLayout> = [];

  function splitModPath(path:String):Null<{dir:String, relative:String}>
  {
    final clean:String = cleanPath(path);
    final root:String = cleanPath(modRoot) + '/';
    if (!clean.startsWith(root)) return null;
    final rest:String = clean.substr(root.length);
    final slash:Int = rest.indexOf('/');
    if (slash <= 0) return null;
    final dir:String = rest.substr(0, slash);
    if (dir == RootMod.DIR || dir.startsWith('.') || dir.startsWith('_')) return null;
    return {dir: dir, relative: rest.substr(slash + 1)};
  }

  function legacyLayoutOf(dir:String):Null<funkin.modding.legacy.LegacyLayout>
  {
    var layout:Null<funkin.modding.legacy.LegacyLayout> = legacyLayouts.get(dir);
    if (layout == null)
    {
      final base:String = cleanPath(modRoot) + '/' + dir;
      final files:Array<String> = [];
      if (realIsDirectory(base) && realExists(base + '/' + PolymodConfig.modMetadataFile)) listRealFiles(base, '', files);
      layout = new funkin.modding.legacy.LegacyLayout(files);
      legacyLayouts.set(dir, layout);
    }
    return layout.isLegacy ? layout : null;
  }

  function listRealFiles(base:String, relative:String, out:Array<String>):Void
  {
    final path:String = relative.length == 0 ? base : base + '/' + relative;
    for (name in realReadDirectory(path))
    {
      final child:String = relative.length == 0 ? name : relative + '/' + name;
      if (realIsDirectory(base + '/' + child)) listRealFiles(base, child, out);
      else
        out.push(child);
    }
  }

  function legacyTarget(path:String):Null<String>
  {
    final parts = splitModPath(path);
    if (parts == null) return null;
    final layout = legacyLayoutOf(parts.dir);
    if (layout == null) return null;
    final source:Null<String> = layout.resolve(parts.relative);
    return source == null ? null : cleanPath(modRoot) + '/' + parts.dir + '/' + source;
  }

  function legacyFolder(path:String):Bool
  {
    final parts = splitModPath(path);
    if (parts == null) return false;
    final layout = legacyLayoutOf(parts.dir);
    return layout != null && layout.isFolder(parts.relative);
  }

  function legacyChildren(path:String):Array<String>
  {
    final clean:String = cleanPath(path);
    final root:String = cleanPath(modRoot) + '/';
    if (!clean.startsWith(root)) return [];
    final rest:String = clean.substr(root.length);
    final slash:Int = rest.indexOf('/');
    final dir:String = slash < 0 ? rest : rest.substr(0, slash);
    if (dir.length == 0 || dir == RootMod.DIR) return [];
    final layout = legacyLayoutOf(dir);
    if (layout == null) return [];
    return layout.children(slash < 0 ? '' : rest.substr(slash + 1));
  }

  public function isLegacyMod(dir:String):Bool
  {
    return legacyLayoutOf(dir) != null;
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

  static function cleanPath(path:String):String
  {
    return haxe.io.Path.removeTrailingSlashes(haxe.io.Path.normalize(path.replace('\\', '/')));
  }

  function modDirOf(path:String, fileName:String):Null<String>
  {
    final clean:String = cleanPath(path);
    if (haxe.io.Path.withoutDirectory(clean) != fileName) return null;
    final dir:String = haxe.io.Path.directory(clean);
    if (cleanPath(haxe.io.Path.directory(dir)) != cleanPath(modRoot)) return null;
    final name:String = haxe.io.Path.withoutDirectory(dir);
    if (name.length == 0 || name.startsWith('.') || name.startsWith('_')) return null;
    if (!isDirectory(dir)) return null;
    return dir;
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
      for (candidate in ['pack.png', 'icon.png', 'modIcon.png'])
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
    final packText:Null<String> = readRealContent(haxe.io.Path.join([dir, 'pack.json']));
    final pack:Dynamic = packText == null ? null : try Json.parse(JsonUtil.clean(packText)) catch (e:Dynamic) null;
    if (pack != null)
    {
      final packName:Dynamic = Reflect.field(pack, 'name');
      final packDescription:Dynamic = Reflect.field(pack, 'description');
      if (packName != null && Std.string(packName).trim().length > 0) title = Std.string(packName).trim();
      if (packDescription != null) description = Std.string(packDescription);
    }
    final global:Bool = pack != null && Reflect.field(pack, 'isGlobal') == true;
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

  function readRealContent(path:String):Null<String>
  {
    if (!realExists(path)) return null;
    path = mapRoot(path);
    final target = ArchiveMods.resolve(path);
    return target != null ? target.mount.getContent(target.relative) : super.getFileContent(path);
  }

  public override function isDirectory(path:String):Bool
  {
    if (realIsDirectory(path)) return true;
    return legacyFolder(path);
  }

  function realIsDirectory(path:String):Bool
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
    final result:Array<String> = realIsDirectory(path) ? realReadDirectory(path) : [];
    final lower:Array<String> = [for (name in result) name.toLowerCase()];
    for (name in legacyChildren(path))
    {
      if (lower.contains(name.toLowerCase())) continue;
      result.push(name);
      lower.push(name.toLowerCase());
    }
    return result;
  }

  function realReadDirectory(path:String):Array<String>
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
    final iconSource:Null<String> = virtualIconSource(path);
    if (iconSource != null) path = iconSource;
    if (!realExists(path)) path = legacyTarget(path) ?? path;
    path = mapRoot(path);
    if (path == BLOCKED) return null;
    final target = ArchiveMods.resolve(path);
    if (target != null) return target.mount.getBytes(target.relative);
    final resolved:Null<String> = ModTreeCache.resolve(path);
    if (resolved == null) return null;
    return super.getFileBytes(resolved);
  }

  public override function onLoadMod(modId:String):Void
  {
    legacyLayouts.remove(modMetadataLocations.get(modId) ?? modId);
    if (isArchiveMod(modId)) return;
    if (!hasRealMetadata(modId)) return;
    super.onLoadMod(modId);
  }

  public override function onUnloadMod(modId:String):Void
  {
    if (isArchiveMod(modId)) return;
    if (!hasRealMetadata(modId)) return;
    super.onUnloadMod(modId);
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

  public static function mountOf(path:String):Null<ArchiveMount>
  {
    final target = ArchiveMods.resolve(path);
    return target == null || target.relative.length > 0 ? null : target.mount;
  }
  #end

  override public function getFileContent(path:String):Null<String>
  {
    #if sys
    final virtualDir:Null<String> = virtualMetadataDir(path);
    if (virtualDir != null) return normalizeMetadata(buildVirtualMetadata(virtualDir));
    if (!realExists(path)) path = legacyTarget(path) ?? path;
    path = mapRoot(path);
    if (path == BLOCKED) return null;
    final target = ArchiveMods.resolve(path);
    final resolved:Null<String> = target != null ? path : ModTreeCache.resolve(path);
    final content:Null<String> = target != null ? target.mount.getContent(target.relative) : (resolved == null ? null : super.getFileContent(resolved));
    #else
    final content:Null<String> = super.getFileContent(path);
    #end
    if (content == null || !path.endsWith(PolymodConfig.modMetadataFile)) return content;
    return normalizeMetadata(content);
  }

  public static function normalizeMetadata(text:String):String
  {
    final data:Dynamic = try Json.parse(JsonUtil.clean(text)) catch (e:Dynamic) null;
    if (data == null || !Reflect.isObject(data)) return text;
    Reflect.setField(data, 'api_version', normalizeVersion(Reflect.field(data, 'api_version'), PolymodHandler.API_VERSION));
    Reflect.setField(data, 'mod_version', normalizeVersion(Reflect.field(data, 'mod_version'), '1.0.0'));
    return Json.stringify(data);
  }

  public static function normalizeVersion(raw:Dynamic, fallback:String):String
  {
    if (raw == null) return fallback;
    var value:String = Std.string(raw).trim();
    if (value.startsWith('v') || value.startsWith('V')) value = value.substr(1);
    if (SEMVER.match(value)) return value;
    if (!NUMBERS.match(value)) return fallback;
    final major:String = NUMBERS.matched(1);
    final minor:String = NUMBERS.matched(2) ?? '0';
    final patch:String = NUMBERS.matched(3) ?? '0';
    return '$major.$minor.$patch';
  }
}
