package funkin.modding.install;

#if FEATURE_AUTO_INSTALL
import automodinstaller.AutoModInstaller;
import automodinstaller.FoundMod;
import automodinstaller.InstallMode;
import automodinstaller.InstallResult;
import automodinstaller.ModInfo;
import flixel.util.FlxSave;
import flixel.util.FlxSignal;
import flixel.util.FlxSignal.FlxTypedSignal;
import funkin.modding.PolymodHandler;
import funkin.modding.security.ModSecurity;
import funkin.modding.store.ModUpdates;
import funkin.modding.store.ModUpdates.ModUpdateInfo;
import funkin.ui.gamebanana.GameBananaLibrary;
import funkin.util.logging.AntiCrash;
import haxe.io.Path;
import polymod.Polymod.ModMetadata;
import polymod.mods.ModIntake;

using StringTools;

private typedef FoundNotes =
{
  notes:Array<String>,
  older:Bool
}

class AutoInstall
{
  public static final RECENT_DAYS:Int = 7;

  public static final RESULT_TIME:Float = 9;

  static final UPDATE_INTERVAL:Float = 21600;

  public static var installer(default, null):Null<AutoModInstaller> = null;

  public static var mode(default, null):InstallMode = OFF;

  public static var favorites(default, null):Bool = false;

  public static var chosen(default, null):Bool = false;

  public static var readable(default, null):Bool = true;

  public static var updates(default, null):Array<ModUpdateInfo> = [];

  public static var lastResult(default, null):Null<InstallResult> = null;

  public static var lastFailure(default, null):Null<InstallFailure> = null;

  public static var lastTime(default, null):Float = -1000;

  public static final onChange:FlxSignal = new FlxSignal();

  public static final onInstalled:FlxTypedSignal<InstallResult->Void> = new FlxTypedSignal();

  static var save:Null<FlxSave> = null;

  static var postponed:Map<Int, Bool> = [];

  static var askedNow:Bool = false;

  static var waitingUpdates:Array<ModUpdateInfo> = [];

  static var folder:Null<String> = null;

  public static function init():Void
  {
    if (installer != null || !AutoModInstaller.supported) return;
    final store:FlxSave = new FlxSave();
    store.bind('autoinstall', 'MultiSlice');
    save = store;
    final saved:Dynamic = Reflect.field(store.data, 'mode');
    chosen = saved != null;
    mode = InstallMode.parse(saved == null ? null : Std.string(saved), OFF);
    favorites = Reflect.field(store.data, 'favorites') == true;

    ModInfo.parse = text -> polymod.format.JsonTolerant.parse(text);
    final created:AutoModInstaller = new AutoModInstaller(ModInstaller.getModFolder(), Path.join([PolymodHandler.modDataDirectory(), 'installed-mods.json']));
    created.mode = mode;
    created.automaticSince = Reflect.field(store.data, 'since') ?? 0.0;
    created.accepts = accepts;
    created.plan = plan;
    created.mustAsk = mustAsk;
    created.canInstall = canInstall;
    created.listArchive = listArchive;
    created.onFound.add(found);
    created.onInstalled.add(installed);
    created.onFailed.add(failed);
    created.onGone.add(_ -> onChange.dispatch());
    created.onStarted.add(_ -> onChange.dispatch());
    created.onUndone.add(undone);
    created.onWatching.add(result ->
    {
      readable = result.readable;
      onChange.dispatch();
    });
    installer = created;
    FlxG.signals.postStateSwitch.add(stateSwitched);
    openfl.Lib.application.onExit.add(_ -> dispose());
    watch();
  }

  static function dispose():Void
  {
    installer?.dispose();
    installer = null;
  }

  public static function update():Void
  {
    final target:Null<AutoModInstaller> = installer;
    if (target == null) return;
    target.update();
    if (waitingUpdates.length > 0 && canInstall()) startUpdates();
  }

  public static function choose(value:InstallMode, ?withFavorites:Bool):Void
  {
    final target:Null<AutoModInstaller> = installer;
    if (target == null) return;
    final now:Float = Date.now().getTime() / 1000;
    if (value == AUTO && mode != AUTO) target.automaticSince = now - 3600;
    mode = value;
    chosen = true;
    if (withFavorites != null) favorites = withFavorites;
    if (save != null)
    {
      Reflect.setField(save.data, 'mode', (value : String));
      Reflect.setField(save.data, 'favorites', favorites);
      Reflect.setField(save.data, 'since', target.automaticSince);
      save.flush();
    }
    target.mode = value;
    postponed = [];
    watch();
    if (value == AUTO && updates.length > 0) queueUpdates(updates);
    onChange.dispatch();
  }

  public static function wasAsked():Bool
  {
    return chosen || askedNow;
  }

  public static function markAsked():Void
  {
    askedNow = true;
  }

  public static function modeName():String
  {
    return switch (mode)
    {
      case ASK: 'Ask first';
      case AUTO: 'Automatic';
      default: 'Off';
    }
  }

  static function watch():Void
  {
    final target:Null<AutoModInstaller> = installer;
    if (target == null) return;
    if (mode == OFF)
    {
      target.unwatchAll();
      return;
    }
    if (folder == null) folder = AutoModInstaller.downloadsFolder();
    if (folder == null) return;
    target.watch(folder, {since: Date.now().getTime() / 1000 - RECENT_DAYS * AutoModInstaller.DAY, folders: #if desktop true #else false #end});
  }

  #if android
  public static function askForAccess():Void
  {
    funkin.util.mobile.StorageUtil.requestExternalAccess(allowed ->
    {
      if (allowed) watch();
      onChange.dispatch();
    });
  }
  #end

  public static function offers():Array<FoundMod>
  {
    final target:Null<AutoModInstaller> = installer;
    if (target == null) return [];
    final simple:Array<FoundMod> = [];
    var careful:Null<FoundMod> = null;
    for (item in target.waiting)
    {
      if (item.startsAt >= 0 || postponed.exists(item.id)) continue;
      if (!needsCare(item)) simple.push(item);
      else if (careful == null) careful = item;
    }
    return simple.length > 0 || careful == null ? simple : [careful];
  }

  public static function needsCare(item:FoundMod):Bool
  {
    return item.problem != null || mustAsk(item) || isOlder(item);
  }

  public static function counting():Null<FoundMod>
  {
    final target:Null<AutoModInstaller> = installer;
    if (target == null) return null;
    for (item in target.waiting)
      if (item.startsAt >= 0) return item;
    return null;
  }

  public static function accept(items:Array<FoundMod>):Void
  {
    for (item in items)
      installer?.accept(item);
    onChange.dispatch();
  }

  public static function refuse(items:Array<FoundMod>):Void
  {
    for (item in items)
      installer?.refuse(item);
    onChange.dispatch();
  }

  public static function postpone(items:Array<FoundMod>):Void
  {
    for (item in items)
      postponed.set(item.id, true);
    onChange.dispatch();
  }

  public static function stop(item:FoundMod):Void
  {
    final target:Null<AutoModInstaller> = installer;
    if (target == null) return;
    if (item.state == WAITING) target.refuse(item);
    else
      target.cancel(item);
    onChange.dispatch();
  }

  public static function undoLast():Void
  {
    final result:Null<InstallResult> = lastResult;
    if (result == null) return;
    lastResult = null;
    installer?.undo(result);
    onChange.dispatch();
  }

  public static function dismiss():Void
  {
    lastResult = null;
    lastFailure = null;
    onChange.dispatch();
  }

  public static function recent():Bool
  {
    return (lastResult != null || lastFailure != null) && haxe.Timer.stamp() - lastTime < RESULT_TIME;
  }

  public static function heading(items:Array<FoundMod>):String
  {
    if (items.length != 1) return 'Install ${items.length} mods?';
    return isOlder(items[0]) ? 'Replace "${items[0].title}" with an older version?' : '${verb(items)} "${items[0].title}"?';
  }

  public static function verb(items:Array<FoundMod>):String
  {
    if (items.length != 1) return 'Install all';
    return isOlder(items[0]) ? 'Replace' : (items[0].updating ? 'Update' : 'Install');
  }

  static function isOlder(item:FoundMod):Bool
  {
    return (item.data : Null<FoundNotes>)?.older == true;
  }

  public static function describe(items:Array<FoundMod>):String
  {
    final lines:Array<String> = [];
    for (item in items)
    {
      if (lines.length >= 7)
      {
        lines.push('...');
        break;
      }
      for (mod in item.mods)
      {
        final parts:Array<String> = [items.length > 1 || item.mods.length > 1 ? mod.title : 'In your downloads'];
        if (mod.version != null) parts.push(mod.version);
        if (mod.authors.length > 0) parts.push('by ${mod.authors.slice(0, 3).join(', ')}');
        lines.push(parts.join('  '));
      }
      final found:Null<FoundNotes> = item.data;
      if (found != null && items.length < 4)
        for (note in found.notes)
          lines.push(note);
      if (item.programs() > 0) lines.push('It has programs inside. Only install it if you trust who made it.');
      if (item.problem != null) lines.push(item.problem);
    }
    return lines.join('\n');
  }

  static function accepts(item:FoundMod):Bool
  {
    for (mod in item.mods)
    {
      if (mod.kind == PROJECT && (mod.meta == null || Reflect.field(mod.meta, 'id') == null || Reflect.field(mod.meta, 'name') == null)) mod.wanted = false;
    }
    return item.wanted.length > 0;
  }

  static function plan(item:FoundMod):Void
  {
    final all:Array<ModMetadata> = PolymodHandler.getAllModsIncludingIncompatible();
    final enabled:Array<String> = PolymodHandler.loadedModIds;
    final notes:Array<String> = [];
    var older:Bool = false;
    for (mod in item.wanted)
    {
      final name:String = ModInstaller.sanitizeName(mod.folder);
      final meta:ModMetadata = metadataOf(mod, name);
      final report:ModIntakeReport = ModIntake.check(meta, name, all, enabled);
      mod.folder = report.folder;
      mod.replace = report.replace && !item.archive;
      if (report.relation == OLDER) older = true;
      if (report.installed != null) mod.installedVersion = Std.string(report.installed.modVersion);
      for (path in report.keep)
        if (!item.keep.contains(path)) item.keep.push(path);
      for (line in ModIntake.summary(report))
        notes.push(item.wanted.length > 1 ? '${mod.title}: $line' : line);
    }
    item.data = ({notes: notes, older: older} : FoundNotes);
  }

  static function metadataOf(mod:ModInfo, folder:String):ModMetadata
  {
    final read:Null<ModMetadata> = mod.kind == POLYMOD || mod.kind == PROJECT ? ModIntake.read(mod.metaText, mod.metaFile, folder) : null;
    if (read != null) return read;
    final result:ModMetadata = new ModMetadata();
    result.id = folder;
    result.dirName = folder;
    result.title = mod.title;
    result.description = mod.description;
    result.homepage = mod.homepage ?? '';
    result.modVersion = '1.0.0';
    result.contributors = [for (author in mod.authors) {name: author}];
    return result;
  }

  static function mustAsk(item:FoundMod):Bool
  {
    if (item.programs() > 0) return true;
    for (mod in item.wanted)
      if (mod.replace && ModSecurity.isUserTrusted(mod.folder)) return true;
    return false;
  }

  static function inModMenus():Bool
  {
    return FlxG.state is funkin.ui.modmenu.ModMenuState || FlxG.state is funkin.ui.gamebanana.GameBananaState;
  }

  static function canInstall():Bool
  {
    if (inModMenus()) return true;
    if (!(FlxG.state is funkin.ui.mainmenu.MainMenuState) && !(FlxG.state is funkin.ui.title.TitleState)) return false;
    final target:Null<AutoModInstaller> = installer;
    if (target == null) return false;
    for (item in target.queue.concat([for (waiting in target.waiting) if (waiting.startsAt >= 0) waiting]))
      for (mod in item.wanted)
        if (mod.replace && PolymodHandler.loadedModIds.contains(mod.folder)) return false;
    for (info in waitingUpdates)
      for (name in info.folders)
        if (PolymodHandler.loadedModIds.contains(name)) return false;
    return true;
  }

  static function listArchive(path:String):Null<Array<String>>
  {
    #if cpp
    final names:Array<String> = [];
    final keep = (name:String, size:Float, data:Null<haxe.io.BytesData>) ->
    {
      names.push(name.replace('\\', '/'));
      return false;
    };
    try
    {
      if (path.toLowerCase().endsWith('.7z')) funkin.modding.archive.SevenZipNative.walk(path, keep);
      else
        funkin.modding.archive.RarNative.walk(path, keep);
    }
    catch (e:Dynamic)
    {
      return null;
    }
    return names.length == 0 ? null : names;
    #else
    return null;
    #end
  }

  static function found(item:FoundMod):Void
  {
    onChange.dispatch();
    if (inModMenus() || item.startsAt >= 0) return;
    AntiCrash.notify('"${item.title}" is in your downloads. Open Mods to ${item.updating ? 'update' : 'install'} it.');
  }

  static function installed(result:InstallResult):Void
  {
    lastResult = result;
    lastFailure = null;
    lastTime = haxe.Timer.stamp();
    for (mod in result.found.mods)
    {
      final id:Null<Int> = ModUpdates.idFromUrl(mod.homepage);
      if (id != null && result.found.mods.length == 1) GameBananaLibrary.linkFolders(id, null, [for (entry in result.folders) entry.folder]);
    }
    funkin.util.mobile.DeviceSupport.haptic(CONFIRM);
    onInstalled.dispatch(result);
    onChange.dispatch();
    if (!inModMenus()) AntiCrash.notify('"${result.found.title}" was ${result.found.updating ? 'updated' : 'installed'}. Open Mods to ${result.found.updating ? 'see' : 'turn'} it${result.found.updating ? '' : ' on'}.');
  }

  static function failed(failure:InstallFailure):Void
  {
    onChange.dispatch();
    if (failure.code == 'cancelled') return;
    lastResult = null;
    lastFailure = failure;
    lastTime = haxe.Timer.stamp();
    if (!inModMenus()) AntiCrash.notify('Could not install "${failure.found?.title ?? Path.withoutDirectory(failure.path)}": ${failure.reason}');
  }

  static function undone(folders:Array<UndoneFolder>):Void
  {
    onInstalled.dispatch(null);
    onChange.dispatch();
  }

  static function stateSwitched():Void
  {
    final target:Null<AutoModInstaller> = installer;
    if (target == null) return;
    target.paused = FlxG.state is funkin.play.PlayState;
    if (mode != OFF && inModMenus() && Date.now().getTime() / 1000 - ModUpdates.lastCheck() > UPDATE_INTERVAL) ModUpdates.check(null, true);
  }

  public static function updatesFound(list:Array<ModUpdateInfo>):Bool
  {
    updates = [for (info in list) if (info.id > 0) info];
    if (updates.length == 0 || mode != AUTO) return false;
    queueUpdates(updates);
    return true;
  }

  public static function queueUpdates(list:Array<ModUpdateInfo>):Void
  {
    for (info in list)
    {
      var known:Bool = false;
      for (other in waitingUpdates)
        if (other.id == info.id) known = true;
      if (!known) waitingUpdates.push(info);
    }
    updates = [for (info in updates) if (!list.contains(info)) info];
    onChange.dispatch();
  }

  public static function skipUpdates():Void
  {
    updates = [];
    onChange.dispatch();
  }

  static function startUpdates():Void
  {
    final list:Array<ModUpdateInfo> = waitingUpdates;
    waitingUpdates = [];
    for (info in list)
      funkin.ui.gamebanana.GameBananaInstall.byId(info.id, info.name, reason -> AntiCrash.notify('Could not update ${info.name}: $reason'));
  }

  public static function favored(mod:funkin.ui.gamebanana.GameBananaAPI.GameBananaMod):Bool
  {
    if (mode != AUTO || !favorites || GameBananaLibrary.isInstalled(mod.id)) return false;
    funkin.ui.gamebanana.GameBananaInstall.byId(mod.id, mod.name, reason -> AntiCrash.notify('Could not install "${mod.name}": $reason'));
    return true;
  }
}
#end
