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
    ArchiveMods.refresh(modRoot);
  }

  public function refreshArchives(force:Bool = false):Void
  {
    ArchiveMods.refresh(modRoot, force);
  }

  public override function exists(path:String):Bool
  {
    final target = ArchiveMods.resolve(path);
    if (target != null) return target.mount.exists(target.relative);
    return super.exists(path);
  }

  public override function isDirectory(path:String):Bool
  {
    final target = ArchiveMods.resolve(path);
    if (target != null) return target.mount.isDirectory(target.relative);
    return super.isDirectory(path);
  }

  public override function readDirectory(path:String):Array<String>
  {
    final target = ArchiveMods.resolve(path);
    if (target != null) return target.mount.readDirectory(target.relative);
    final result:Array<String> = super.readDirectory(path);
    if (ArchiveMods.isMountRoot(path))
    {
      final filtered:Array<String> = [for (name in result) if (!name.startsWith('.') && !ArchiveMods.isArchive(name)) name];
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
    final target = ArchiveMods.resolve(path);
    if (target != null) return target.mount.getBytes(target.relative);
    return super.getFileBytes(path);
  }

  public override function onLoadMod(modId:String):Void
  {
    if (isArchiveMod(modId)) return;
    super.onLoadMod(modId);
  }

  public override function onUnloadMod(modId:String):Void
  {
    if (isArchiveMod(modId)) return;
    super.onUnloadMod(modId);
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
    final target = ArchiveMods.resolve(path);
    final content:Null<String> = target != null ? target.mount.getContent(target.relative) : super.getFileContent(path);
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
