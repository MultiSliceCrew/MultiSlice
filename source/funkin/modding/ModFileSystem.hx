package funkin.modding;

import funkin.util.JsonUtil;
import haxe.Json;
import polymod.PolymodConfig;

using StringTools;

class ModFileSystem extends #if sys polymod.fs.SysZipFileSystem #else polymod.fs.MemoryZipFileSystem #end
{
  static final SEMVER:EReg = ~/^\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?(\+[0-9A-Za-z.-]+)?$/;

  static final NUMBERS:EReg = ~/(\d+)(?:\.(\d+))?(?:\.(\d+))?/;

  override public function getFileContent(path:String):Null<String>
  {
    final content:Null<String> = super.getFileContent(path);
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
