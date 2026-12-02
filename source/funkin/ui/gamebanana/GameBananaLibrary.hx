package funkin.ui.gamebanana;

import flixel.util.FlxSave;
import funkin.ui.gamebanana.GameBananaAPI.GameBananaMod;
import haxe.Json;

typedef GameBananaEntry =
{
  mod:GameBananaMod,
  time:Float,
  ?fileId:Int,
  ?latestFile:Float
}

class GameBananaLibrary
{
  static var save:Null<FlxSave> = null;

  static var installedMods:Map<Int, GameBananaEntry> = [];

  static var favoriteMods:Map<Int, GameBananaEntry> = [];

  static function load():FlxSave
  {
    if (save != null) return save;
    final result:FlxSave = new FlxSave();
    result.bind('gamebanana', 'MultiSlice');
    save = result;
    installedMods = parse(Reflect.field(result.data, 'installed'));
    favoriteMods = parse(Reflect.field(result.data, 'favorites'));
    return result;
  }

  static function parse(raw:Dynamic):Map<Int, GameBananaEntry>
  {
    final result:Map<Int, GameBananaEntry> = [];
    if (raw == null) return result;
    try
    {
      final list:Array<GameBananaEntry> = Json.parse(Std.string(raw));
      for (entry in list)
      {
        if (entry != null && entry.mod != null) result.set(entry.mod.id, entry);
      }
    }
    catch (e:Dynamic) {}
    return result;
  }

  static function store():Void
  {
    final target:FlxSave = load();
    Reflect.setField(target.data, 'installed', Json.stringify([for (entry in installedMods) entry]));
    Reflect.setField(target.data, 'favorites', Json.stringify([for (entry in favoriteMods) entry]));
    target.flush();
  }

  static function now():Float
  {
    return Date.now().getTime() / 1000;
  }

  public static function markInstalled(mod:GameBananaMod, fileId:Int, latestFile:Float = 0):Void
  {
    load();
    installedMods.set(mod.id, {mod: mod, time: now(), fileId: fileId, latestFile: latestFile});
    store();
  }

  public static function refresh(details:funkin.ui.gamebanana.GameBananaAPI.GameBananaDetails):Void
  {
    load();
    final entry:Null<GameBananaEntry> = installedMods.get(details.mod.id);
    if (entry == null) return;
    entry.mod = details.mod;
    entry.latestFile = details.latestFile;
    var installedFileGone:Bool = entry.fileId != null && entry.fileId > 0 && !details.files.exists(file -> file.id == entry.fileId);
    if (installedFileGone && details.latestFile <= 0) entry.latestFile = now();
    store();
  }

  public static function forget(id:Int):Void
  {
    load();
    if (installedMods.remove(id)) store();
  }

  public static function isInstalled(id:Int):Bool
  {
    load();
    return installedMods.exists(id);
  }

  public static function hasUpdate(mod:GameBananaMod):Bool
  {
    load();
    final entry:Null<GameBananaEntry> = installedMods.get(mod.id);
    if (entry == null) return false;
    final latest:Float = entry.latestFile ?? 0;
    if (latest > 0) return latest > entry.time;
    return mod.dateModified > 0 && mod.dateModified > entry.time;
  }

  public static function isFavorite(id:Int):Bool
  {
    load();
    return favoriteMods.exists(id);
  }

  public static function toggleFavorite(mod:GameBananaMod):Bool
  {
    load();
    final added:Bool = !favoriteMods.exists(mod.id);
    if (added) favoriteMods.set(mod.id, {mod: mod, time: now()});
    else
      favoriteMods.remove(mod.id);
    store();
    return added;
  }

  static function sortedMods(source:Map<Int, GameBananaEntry>):Array<GameBananaMod>
  {
    final entries:Array<GameBananaEntry> = [for (entry in source) entry];
    entries.sort((a, b) -> b.time > a.time ? 1 : (b.time < a.time ? -1 : 0));
    return [for (entry in entries) entry.mod];
  }

  public static function favorites():Array<GameBananaMod>
  {
    load();
    return sortedMods(favoriteMods);
  }

  public static function updatesAvailable():Array<GameBananaMod>
  {
    load();
    return [for (mod in sortedMods(installedMods)) if (hasUpdate(mod)) mod];
  }

  public static function installed():Array<GameBananaMod>
  {
    load();
    return sortedMods(installedMods);
  }
}
