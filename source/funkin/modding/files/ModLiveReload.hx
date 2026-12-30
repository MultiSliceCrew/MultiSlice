package funkin.modding.files;

import funkin.modding.core.ModScope;
#if sys
import funkin.util.logging.AntiCrash;
import openfl.display.BitmapData;
import polymod.Polymod;
import polymod.backends.PolymodAssetLibrary;
import polymod.mods.ModWatcher;

using StringTools;

class ModLiveReload
{
  public static var enabled(default, set):Bool = #if mobile false #else true #end;

  public static var interval:Float = 1.0;

  public static var imagesReloaded(default, null):Int = 0;

  public static var scriptsReloaded(default, null):Int = 0;

  public static var changesSeen(default, null):Int = 0;

  public static var lastChanges(default, null):Array<ModChange> = [];

  public static var onApplied(default, null):lime.app.Event<Array<ModChange>->Void> = new lime.app.Event<Array<ModChange>->Void>();

  static var watcher:Null<ModWatcher> = null;

  static inline final OWN_TIME:Float = 8;

  static final written:Map<String, Float> = [];

  static final writtenLock:sys.thread.Mutex = new sys.thread.Mutex();

  static var hooked:Bool = false;

  public static function restart():Void
  {
    stop();
    if (!enabled) return;
    watcher = Polymod.watchLoadedMods(interval);
    if (watcher == null || watcher.dirs.length == 0)
    {
      watcher = null;
      return;
    }
    watcher.start();
    if (!hooked)
    {
      hooked = true;
      FlxG.signals.postUpdate.add(update);
    }
  }

  public static function stop():Void
  {
    if (watcher != null) watcher.stop();
    watcher = null;
  }

  public static function wrote(path:String):Void
  {
    if (watcher == null || path == null) return;
    final key:String = fullPath(path);
    writtenLock.acquire();
    written.set(key, haxe.Timer.stamp());
    writtenLock.release();
  }

  static function isOurs(change:ModChange):Bool
  {
    final key:String = fullPath(change.modDir + '/' + change.path);
    writtenLock.acquire();
    final time:Null<Float> = written.get(key);
    if (time != null) written.remove(key);
    writtenLock.release();
    return time != null && haxe.Timer.stamp() - time < interval + OWN_TIME;
  }

  static function fullPath(path:String):String
  {
    return haxe.io.Path.normalize(sys.FileSystem.absolutePath(path)).toLowerCase();
  }

  public static function report():String
  {
    if (watcher == null) return 'live reload: ${enabled ? 'on, no mods loaded' : 'off'}';
    return 'live reload: watching ${watcher.files} files in ${watcher.dirs.length} mods, ${watcher.scans} scans (last ${Math.round(watcher.lastScanMs)} ms), $changesSeen changes, $imagesReloaded images and $scriptsReloaded scripts reloaded';
  }

  static function update():Void
  {
    if (watcher == null) return;
    final changes:Array<ModChange> = watcher.poll();
    if (changes.length > 0) apply(changes);
  }

  public static function apply(changes:Array<ModChange>):Void
  {
    changesSeen += changes.length;
    lastChanges = changes;
    Polymod.forgetFiles(changes);
    ModScope.clearCache();
    funkin.play.components.IconPaths.clearCache();
    var structural:Bool = false;
    for (change in changes)
      if (change.kind != CHANGED) structural = true;
    if (structural)
    {
      funkin.modding.psych.PsychImages.forget();
      funkin.assets.paths.AssetVariants.forget();
    }

    final live:Array<String> = [];
    final later:Array<String> = [];
    for (change in changes)
    {
      final name:String = haxe.io.Path.withoutDirectory(change.path);
      switch (change.extension)
      {
        case 'png' | 'jpg' | 'jpeg':
          final count:Int = reloadImage(change);
          if (count > 0) live.push(name);
          else if (count < 0) later.push(name);
        case 'luajg' | 'luajgx':
          #if FEATURE_LUAJ
          funkin.modding.lua.luaj.LuaJGlobals.reload();
          scriptsReloaded++;
          #end
          live.push(name);
        case 'lua' | 'luau' | 'luaj' | 'luajx' | 'luajxx':
          if (reloadLua(change)) live.push(name);
          else if (!isOurs(change)) later.push(name);
        case 'json' | 'xml' | 'txt' | 'hxc' | 'hx' | 'ms' | 'mss' | 'py' | 'js' | 'ogg' | 'mp3' | 'wav':
          if (!isOurs(change)) later.push(name);
        default:
      }
    }

    if (live.length > 0 || later.length > 0)
    {
      final lines:Array<String> = [];
      if (live.length > 0) lines.push('Updated live: ' + summarize(live));
      if (later.length > 0) lines.push('Changed, reload with F5 or restart the song: ' + summarize(later));
      AntiCrash.notify(lines.join('\n'));
    }
    onApplied.dispatch(changes);
  }

  static function summarize(names:Array<String>):String
  {
    if (names.length <= 3) return names.join(', ');
    return names.slice(0, 3).join(', ') + ' and ${names.length - 3} more';
  }

  static function reloadImage(change:ModChange):Int
  {
    if (change.kind == REMOVED) return -1;
    final target:String = change.path.toLowerCase();
    final matches:Array<flixel.graphics.FlxGraphic> = [];
    for (graphic in FlxG.bitmap.graphics())
    {
      if (graphic == null || graphic.isDestroyed || graphic.key == null) continue;
      if (matchesChange(graphic.key, target, change)) matches.push(graphic);
    }
    if (matches.length == 0) return 0;

    var bitmap:Null<BitmapData> = null;
    try
    {
      bitmap = BitmapData.fromBytes(sys.io.File.getBytes(change.modDir + '/' + change.path));
    }
    catch (e:Dynamic)
    {
      bitmap = null;
    }
    if (bitmap == null) return -1;

    var updated:Int = 0;
    for (graphic in matches)
    {
      if (Math.round(graphic.width) != bitmap.width || Math.round(graphic.height) != bitmap.height)
      {
        updated = -1;
        continue;
      }
      funkin.assets.cache.FunkinAssetCache.instance.removeBitmapData(graphic.key);
      graphic.bitmap = bitmap;
      if (updated >= 0) updated++;
      imagesReloaded++;
    }
    return updated;
  }

  static function matchesChange(key:String, target:String, change:ModChange):Bool
  {
    final scope = PolymodAssetLibrary.scopeOf(key);
    final plain:String = (scope != null ? scope.id : key).toLowerCase();
    final colon:Int = plain.indexOf(':');
    final path:String = colon >= 0 && colon < 16 ? plain.substr(colon + 1) : plain;
    if (!path.endsWith('/' + target) && path != target && path != 'assets/' + target) return false;
    if (scope != null) return scope.modId == change.modId;
    final owner:Null<String> = ModScope.ownerOf(change.assetId);
    return owner == null || owner == change.modId;
  }

  static function reloadLua(change:ModChange):Bool
  {
    #if FEATURE_LUA
    final manager = funkin.play.PlayState.instance?.luaScripts;
    if (manager == null) return false;
    final existing = manager.findScript(change.assetId);
    if (change.kind == REMOVED)
    {
      if (existing == null) return false;
      manager.removeScript(change.assetId);
      scriptsReloaded++;
      return true;
    }
    if (existing == null) return false;
    manager.removeScript(change.assetId);
    final added:Bool = manager.addScript(change.assetId);
    if (added) scriptsReloaded++;
    return added;
    #else
    return false;
    #end
  }

  static function set_enabled(value:Bool):Bool
  {
    if (enabled == value) return value;
    enabled = value;
    if (value) restart();
    else
      stop();
    return value;
  }
}
#end
