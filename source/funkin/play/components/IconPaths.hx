package funkin.play.components;

using StringTools;

class IconPaths
{
  static var cache:Map<String, String> = [];
  static var missing:Map<String, Float> = [];

  static final MISS_RETRY_SECONDS:Float = 1.0;

  public static function clearCache():Void
  {
    cache = [];
    missing = [];
  }

  public static function resolve(id:Null<String>):Null<String>
  {
    if (id == null) return null;
    var clean:String = id.trim();
    if (clean.length == 0) return null;
    if (cache.exists(clean))
    {
      final cached:String = cache.get(clean);
      if (funkin.assets.Paths.image(cached, false).exists()) return cached;
      cache.remove(clean);
    }
    final now:Float = haxe.Timer.stamp();
    if (missing.exists(clean) && now - missing.get(clean) < MISS_RETRY_SECONDS) return null;

    for (candidate in candidates(clean))
    {
      if (funkin.assets.Paths.image(candidate, false).exists())
      {
        cache.set(clean, candidate);
        missing.remove(clean);
        return candidate;
      }
    }

    missing.set(clean, now);
    return null;
  }

  public static inline function exists(id:Null<String>):Bool
  {
    return resolve(id) != null;
  }

  public static function hasAtlas(id:Null<String>):Bool
  {
    final path:Null<String> = resolve(id);
    return path != null && funkin.assets.Paths.xml(path, false).exists();
  }

  public static function pathOr(id:String):String
  {
    return resolve(id) ?? 'gameplay/characters/$id/icon-$id';
  }

  static function candidates(id:String):Array<String>
  {
    var base:String = id;
    if (base.startsWith('icons/')) base = base.substr('icons/'.length);
    if (base.startsWith('icon-') && base.length > 'icon-'.length) base = base.substr('icon-'.length);

    final names:Array<String> = [base];
    if (base.toLowerCase() != base) names.push(base.toLowerCase());
    final trimmed:Array<String> = [for (name in names) name];
    for (name in trimmed)
    {
      var shorter:String = name;
      while (shorter.lastIndexOf('-') > 0)
      {
        shorter = shorter.substr(0, shorter.lastIndexOf('-'));
        if (!names.contains(shorter)) names.push(shorter);
      }
    }

    final result:Array<String> = [];
    for (name in names)
    {
      for (path in ['gameplay/characters/$name/icon-$name', 'images/icons/icon-$name', 'images/icons/$name', 'icons/icon-$name', 'icons/$name'])
        if (!result.contains(path)) result.push(path);
    }
    return result;
  }
}
