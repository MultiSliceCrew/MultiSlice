package funkin.modding.files;

import funkin.modding.PolymodHandler;
import funkin.util.file.JsonUtil;
import haxe.Json;
import polymod.PolymodConfig;
#if sys
import funkin.assets.paths.MovedAssets;
import funkin.modding.archive.ArchiveMods;
import funkin.modding.archive.ArchiveMount;
import funkin.modding.easy.EasyLayout;
import funkin.modding.legacy.LegacyLayout;
import polymod.mods.ModLayer;
import polymod.mods.ModLayerSource;
import polymod.mods.ModProject;
#end

using StringTools;

class ModFileSystem extends #if sys polymod.fs.LayeredFileSystem #else polymod.fs.MemoryZipFileSystem #end
{
  static final SEMVER:EReg = ~/^\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?(\+[0-9A-Za-z.-]+)?$/;

  static final NUMBERS:EReg = ~/(\d+)(?:\.(\d+))?(?:\.(\d+))?/;

  #if sys
  static inline final MOVED_LAYER:String = 'moved';

  public function new(params:polymod.fs.ZipFileSystem.ZipFileSystemParams)
  {
    super(new ModDiskFileSystem(params), layerMakers());
  }

  public static function layerMakers():Array<ModLayerSource->Null<ModLayer>>
  {
    return [ModProject.layerOf, LegacyLayout.layerOf, movedLayerOf, EasyLayout.layerOf];
  }

  public function refreshArchives(force:Bool = false):Void
  {
    ArchiveMods.refresh(modRoot, force);
    forgetLayers();
  }

  static function movedLayerOf(source:ModLayerSource):Null<ModLayer>
  {
    var layer:Null<ModLayer> = null;
    for (root in MovedAssets.ROOTS)
    {
      if (!source.isFolder(root)) continue;
      layer ??= new ModLayer(MOVED_LAYER);
      for (file in source.files())
      {
        final target:Null<String> = MovedAssets.find(file);
        if (target != null) layer.link(target, file);
      }
    }
    return layer;
  }

  public function isLegacyMod(dir:String):Bool
  {
    return layerOf(dir, LegacyLayout.LAYER) != null;
  }

  public function isProject(dir:String):Bool
  {
    return layerOf(dir, ModProject.LAYER) != null;
  }

  public static function mountOf(path:String):Null<ArchiveMount>
  {
    final target = ArchiveMods.resolve(path);
    return target == null || target.relative.length > 0 ? null : target.mount;
  }
  #end

  override public function getFileContent(path:String):Null<String>
  {
    final content:Null<String> = super.getFileContent(path);
    return content == null || !path.endsWith(PolymodConfig.modMetadataFile) ? content : normalizeMetadata(content);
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
