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

  static var folderLinks:Map<String, {id:Int, ?fileId:Int, time:Float}> = [];

  static function load():FlxSave
  {
    if (save != null) return save;
    final result:FlxSave = new FlxSave();
    result.bind('gamebanana', 'MultiSlice');
    save = result;
    installedMods = parse(Reflect.field(result.data, 'installed'));
    favoriteMods = parse(Reflect.field(result.data, 'favorites'));
    folderLinks = parseLinks(Reflect.field(result.data, 'folders'));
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

  static function parseLinks(raw:Dynamic):Map<String, {id:Int, ?fileId:Int, time:Float}>
  {
    final result:Map<String, {id:Int, ?fileId:Int, time:Float}> = [];
    if (raw == null) return result;
    try
    {
      final data:Dynamic = Json.parse(Std.string(raw));
      for (field in Reflect.fields(data))
      {
        final link:Dynamic = Reflect.field(data, field);
        if (link != null && Reflect.field(link, 'id') != null) result.set(field, link);
      }
    }
    catch (e:Dynamic) {}
    return result;
  }

  static function store():Void
  {
    final target:FlxSave = load();
    final links:Dynamic = {};
    for (folder => link in folderLinks)
      Reflect.setField(links, folder, link);
    Reflect.setField(target.data, 'folders', Json.stringify(links));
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

  public static function linkFolders(id:Int, fileId:Null<Int>, folders:Array<String>):Void
  {
    load();
    final time:Float = now();
    for (folder in folders)
    {
      final name:String = haxe.io.Path.withoutDirectory(haxe.io.Path.removeTrailingSlashes(haxe.io.Path.normalize(folder)));
      if (name.length > 0) folderLinks.set(name, {id: id, fileId: fileId, time: time});
    }
    final entry:Null<GameBananaEntry> = installedMods.get(id);
    if (entry != null)
    {
      entry.time = time;
      if (fileId != null) entry.fileId = fileId;
    }
    store();
  }

  public static function linkedId(folder:String):Null<Int>
  {
    load();
    final link = folderLinks.get(folder);
    return link == null ? null : link.id;
  }

  public static function linkedFolders(id:Int):Array<String>
  {
    load();
    final result:Array<String> = [for (folder => link in folderLinks) if (link.id == id) folder];
    result.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
    return result;
  }

  public static function track(details:funkin.ui.gamebanana.GameBananaAPI.GameBananaDetails, ?folder:String):Void
  {
    load();
    if (!installedMods.exists(details.mod.id))
    {
      final link = folder == null ? null : folderLinks.get(folder);
      installedMods.set(details.mod.id, {
        mod: details.mod,
        time: link != null ? link.time : now(),
        fileId: link != null ? link.fileId : null,
        latestFile: details.latestFile
      });
      store();
    }
    refresh(details);
  }

  public static function trackedIds():Array<Int>
  {
    load();
    final result:Array<Int> = [for (id in installedMods.keys()) id];
    for (link in folderLinks)
      if (!result.contains(link.id)) result.push(link.id);
    return result;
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
