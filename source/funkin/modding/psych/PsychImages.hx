package funkin.modding.psych;

using StringTools;

@:nullSafety
class PsychImages
{
  static var index:Null<Map<String, String>> = null;

  public static function key(name:String, ?owner:String):String
  {
    final translated:String = PsychBackend.PsychLanguage.getFileTranslation('images/$name');
    final resolved:String = matchCase(translated.startsWith('images/') ? haxe.io.Path.withoutExtension(translated.substr(7)) : name);
    return owner == null ? resolved : funkin.modding.core.ModScope.scopeImage(resolved, owner);
  }

  public static function forget():Void
  {
    index = null;
  }

  static function matchCase(name:String):String
  {
    if (name.length == 0) return name;
    final full:String = funkin.assets.Paths.image(name, false).toString();
    if (funkin.assets.Assets.exists(full)) return name;
    var known:Null<Map<String, String>> = index;
    if (known == null)
    {
      known = [];
      for (path in funkin.assets.Assets.list(openfl.utils.AssetType.IMAGE))
      {
        final value:String = path.toString();
        known.set(value.toLowerCase(), value);
      }
      index = known;
    }
    final actual:Null<String> = known.get(full.toLowerCase());
    if (actual == null || actual.length != full.length) return name;
    final start:Int = full.length - name.length - 4;
    return start < 0 ? name : actual.substr(start, name.length);
  }
}
