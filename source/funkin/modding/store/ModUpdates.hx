package funkin.modding.store;

import funkin.modding.PolymodHandler;
import flixel.util.FlxSave;
import funkin.ui.gamebanana.GameBananaAPI;
import funkin.ui.gamebanana.GameBananaLibrary;
import funkin.util.logging.AntiCrash;
import polymod.Polymod.ModMetadata;

typedef ModUpdateInfo =
{
  id:Int,
  name:String,
  folders:Array<String>,
  url:String
}

class ModUpdates
{
  public static var autoCheck:Bool = true;
  public static var interval:Float = 86400;

  public static var checking(default, null):Bool = false;
  public static var lastResult(default, null):Array<ModUpdateInfo> = [];
  public static var lastErrors(default, null):Array<String> = [];

  static final GAMEBANANA_PATTERN:EReg = ~/gamebanana\.com\/(?:mods|dl)\/(\d+)/i;

  static var save:Null<FlxSave> = null;

  static function store():FlxSave
  {
    if (save != null) return save;
    final result:FlxSave = new FlxSave();
    result.bind('modupdates', 'MultiSlice');
    save = result;
    return result;
  }

  public static function lastCheck():Float
  {
    final value:Dynamic = Reflect.field(store().data, 'lastCheck');
    return value == null ? 0 : value;
  }

  public static function idFromUrl(url:Null<String>):Null<Int>
  {
    if (url == null || url.length == 0) return null;
    return GAMEBANANA_PATTERN.match(url) ? Std.parseInt(GAMEBANANA_PATTERN.matched(1)) : null;
  }

  public static function idForMod(meta:ModMetadata):Null<Int>
  {
    final linked:Null<Int> = GameBananaLibrary.linkedId(meta.id);
    if (linked != null) return linked;
    final fromUpdate:Null<Int> = idFromUrl(meta.updateUrl);
    if (fromUpdate != null) return fromUpdate;
    return idFromUrl(meta.homepage);
  }

  public static function sources():Map<Int, Array<String>>
  {
    final result:Map<Int, Array<String>> = [];
    for (meta in PolymodHandler.getAllMods())
    {
      final id:Null<Int> = idForMod(meta);
      if (id == null) continue;
      final folders:Null<Array<String>> = result.get(id);
      if (folders == null) result.set(id, [meta.id]);
      else
        folders.push(meta.id);
    }
    for (id in GameBananaLibrary.trackedIds())
    {
      if (result.exists(id)) continue;
      final folders:Array<String> = GameBananaLibrary.linkedFolders(id);
      final present:Array<String> = [for (folder in folders) if (PolymodHandler.getMetadataByModId(folder) != null) folder];
      if (present.length > 0) result.set(id, present);
    }
    return result;
  }

  public static function checkIfDue():Void
  {
    if (!autoCheck || checking) return;
    if (Date.now().getTime() / 1000 - lastCheck() < interval) return;
    check(null, true);
  }

  public static function directSources():Array<ModMetadata>
  {
    return [
      for (meta in PolymodHandler.getAllMods())
        if (idForMod(meta) == null && polymod.mods.ModUpdates.hasUpdateUrl(meta)) meta
    ];
  }

  static function pollDirect():Void
  {
    polymod.mods.ModUpdates.poll();
  }

  public static function check(?onDone:Array<ModUpdateInfo>->Void, quiet:Bool = false):Void
  {
    if (checking) return;
    final targets:Map<Int, Array<String>> = sources();
    final ids:Array<Int> = [for (id in targets.keys()) id];
    final direct:Array<ModMetadata> = directSources();
    final found:Array<ModUpdateInfo> = [];
    final errors:Array<String> = [];
    if (ids.length == 0 && direct.length == 0)
    {
      finish(found, errors, onDone, quiet);
      return;
    }
    checking = true;
    var pending:Int = ids.length + (direct.length > 0 ? 1 : 0);
    if (direct.length > 0)
    {
      FlxG.signals.postUpdate.add(pollDirect);
      polymod.mods.ModUpdates.cacheFile = haxe.io.Path.join([PolymodHandler.modDataDirectory(), 'mod-updates.json']);
      polymod.mods.ModUpdates.checkAsync(direct, function(info:polymod.mods.ModUpdates.ModUpdateInfo):Void
      {
        if (info.error != null) errors.push('${info.modId}: ${info.error}');
        else if (info.available)
        {
          final meta:Null<ModMetadata> = PolymodHandler.getMetadataByModId(info.modId);
          found.push({
            id: -1,
            name: '${meta?.title ?? info.modId} ${info.current} -> ${info.latest}',
            folders: [info.modId],
            url: info.download ?? info.page
          });
        }
      }, function(_):Void
      {
        FlxG.signals.postUpdate.remove(pollDirect);
        if (--pending == 0) finish(found, errors, onDone, quiet);
      });
    }
    for (id in ids)
    {
      final folders:Array<String> = targets.get(id) ?? [];
      GameBananaAPI.details(id, function(details:GameBananaDetails):Void
      {
        GameBananaLibrary.track(details, folders[0]);
        if (GameBananaLibrary.hasUpdate(details.mod)) found.push({
          id: id,
          name: details.mod.name,
          folders: folders,
          url: details.mod.url
        });
        if (--pending == 0) finish(found, errors, onDone, quiet);
      }, function(reason:String):Void
      {
        errors.push('$id: $reason');
        if (--pending == 0) finish(found, errors, onDone, quiet);
      });
    }
  }

  static function finish(found:Array<ModUpdateInfo>, errors:Array<String>, onDone:Null<Array<ModUpdateInfo>->Void>, quiet:Bool):Void
  {
    checking = false;
    found.sort((a, b) -> a.name.toLowerCase() < b.name.toLowerCase() ? -1 : 1);
    lastResult = found;
    lastErrors = errors;
    final target:FlxSave = store();
    Reflect.setField(target.data, 'lastCheck', Date.now().getTime() / 1000);
    target.flush();
    #if FEATURE_AUTO_INSTALL
    final automatic:Bool = funkin.modding.install.AutoInstall.updatesFound(found);
    #else
    final automatic:Bool = false;
    #end
    if (automatic) AntiCrash.notify(found.length == 1 ? 'Updating ${found[0].name}' : 'Updating ${found.length} mods');
    else if (found.length > 0) AntiCrash.notify(found.length == 1 ? 'Update available: ${found[0].name}' : '${found.length} mod updates available');
    else if (!quiet) AntiCrash.notify('All mods are up to date');
    if (onDone != null) onDone(found);
  }

  public static function report():String
  {
    if (checking) return 'Checking for mod updates...';
    final lines:Array<String> = [];
    for (info in lastResult)
      lines.push('${info.name} [${info.folders.join(', ')}] ${info.url}');
    if (lines.length == 0) lines.push('No updates found');
    for (error in lastErrors)
      lines.push('Error ${error}');
    return lines.join('\n');
  }
}
