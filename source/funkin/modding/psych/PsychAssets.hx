package funkin.modding.psych;

using StringTools;

@:nullSafety
class PsychAssets
{
  public static inline final FOLDER:String = 'assets/compat/psych/';

  public static function find(path:String):Null<String>
  {
    final relative:String = path.startsWith('assets/') ? path.substr(7) : path;
    for (candidate in ['assets/$relative', FOLDER + relative])
      if (openfl.utils.Assets.exists(candidate)) return candidate;
    return null;
  }

  public static function findAtlas(keys:Array<String>):Null<String>
  {
    for (folder in ['assets/', FOLDER])
      for (key in keys)
        if (openfl.utils.Assets.exists('${folder}images/$key.png') && openfl.utils.Assets.exists('${folder}images/$key.xml')) return '${folder}images/$key';
    return null;
  }
}
