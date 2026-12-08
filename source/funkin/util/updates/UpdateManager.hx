package funkin.util.updates;

import flixel.util.FlxSave;
import haxe.Json;
import lime.app.Application;

typedef GameRelease =
{
  tag:String,
  version:String,
  name:String,
  notes:String,
  url:String,
  published:String,
  prerelease:Bool,
  assetName:String,
  assetUrl:String,
  assetSize:Float
}

enum UpdateState
{
  Idle;
  Checking;
  Available(release:GameRelease);
  UpToDate;
  Failed(message:String);
  Downloading(progress:Float);
  Installing;
}

/**
 * Checks GitHub releases for a newer MultiSlice and installs it: on Android the APK is downloaded and the
 * installer opens, on other platforms the release page opens with the right file for the platform.
 */
class UpdateManager
{
  public static final OWNER:String = 'MultiSliceCrew';
  public static final REPO:String = 'MultiSlice';

  /**
   * Seconds between automatic checks.
   */
  public static var interval:Float = 43200;

  public static var state(default, null):UpdateState = Idle;

  public static var latest(default, null):Null<GameRelease> = null;

  /**
   * Called whenever `state` changes.
   */
  public static final onChange:flixel.util.FlxSignal.FlxTypedSignal<UpdateState->Void> = new flixel.util.FlxSignal.FlxTypedSignal<UpdateState->Void>();

  static var save:Null<FlxSave> = null;

  public static var autoCheck(get, set):Bool;

  public static var beta(get, set):Bool;

  public static var currentVersion(get, never):String;

  public static var canInstallInApp(get, never):Bool;

  static function store():FlxSave
  {
    if (save != null) return save;
    final result:FlxSave = new FlxSave();
    result.bind('updates', 'MultiSlice');
    save = result;
    return result;
  }

  static function read<T>(field:String, fallback:T):T
  {
    final value:Dynamic = Reflect.field(store().data, field);
    return value == null ? fallback : value;
  }

  static function write(field:String, value:Dynamic):Void
  {
    Reflect.setField(store().data, field, value);
    store().flush();
  }

  /**
   * Checks once `interval` passed since the last check and calls `onFound` with a release worth showing:
   * newer than this build and not skipped.
   */
  public static function checkIfDue(onFound:GameRelease->Void):Void
  {
    if (!autoCheck || state == Checking) return;
    final now:Float = Date.now().getTime() / 1000;
    final last:Float = read('lastCheck', 0.0);
    if (now - last < interval)
    {
      final cached:Null<GameRelease> = cachedRelease();
      if (cached != null && shouldShow(cached)) onFound(cached);
      return;
    }
    check(release -> if (release != null && shouldShow(release)) onFound(release));
  }

  /**
   * Checks now. `done` gets the newer release or null when up to date or the check failed.
   */
  public static function check(?done:Null<GameRelease>->Void):Void
  {
    if (state == Checking) return;
    setState(Checking);
    final url:String = 'https://api.github.com/repos/$OWNER/$REPO/releases?per_page=10';
    request(url, (data, error) ->
    {
      if (error != null)
      {
        setState(Failed(error));
        if (done != null) done(null);
        return;
      }
      write('lastCheck', Date.now().getTime() / 1000);
      final release:Null<GameRelease> = pickRelease(data);
      if (release != null) write('cachedRelease', Json.stringify(release));
      latest = release;
      if (release != null && compareVersions(release.version, currentVersion) > 0)
      {
        setState(Available(release));
        if (done != null) done(release);
      }
      else
      {
        setState(UpToDate);
        if (done != null) done(null);
      }
    });
  }

  /**
   * Updates to `release`: installs the APK on Android, opens the download page elsewhere.
   */
  public static function install(release:GameRelease, ?onError:String->Void):Void
  {
    #if android
    if (release.assetUrl.length > 0 && StringTools.endsWith(release.assetName.toLowerCase(), '.apk'))
    {
      setState(Downloading(0));
      androidmanager.app.Updater.install({
        tag: release.tag,
        version: release.version,
        name: release.name,
        notes: release.notes,
        url: release.url,
        published: release.published,
        prerelease: release.prerelease,
        apkName: release.assetName,
        apkUrl: release.assetUrl,
        apkSize: release.assetSize
      }, progress -> setState(Downloading(progress)), ok -> setState(ok ? Installing : Available(release)), message ->
        {
          setState(Failed(message));
          if (onError != null) onError(message);
        });
      return;
    }
    #end
    final target:String = #if ios release.url #else release.assetUrl.length > 0 ? release.assetUrl : release.url #end;
    if (target.length > 0) FlxG.openURL(target);
  }

  public static function cancel():Void
  {
    #if android
    androidmanager.app.Updater.cancel();
    #end
    if (latest != null) setState(Available(latest));
    else
      setState(Idle);
  }

  /**
   * Stops offering `version` until a newer one comes out.
   */
  public static function skip(version:String):Void
  {
    write('skipped', version);
  }

  public static function shouldShow(release:GameRelease):Bool
  {
    if (compareVersions(release.version, currentVersion) <= 0) return false;
    final skipped:String = read('skipped', '');
    return skipped.length == 0 || compareVersions(release.version, skipped) > 0;
  }

  public static function cachedRelease():Null<GameRelease>
  {
    final raw:String = read('cachedRelease', '');
    if (raw.length == 0) return null;
    final data:Null<GameRelease> = try Json.parse(raw) catch (e:Dynamic) null;
    if (data != null && data.prerelease && !beta) return null;
    return data;
  }

  /**
   * Compares versions like `v0.1.10` and `0.2.0-beta`. Positive when `a` is newer.
   */
  public static function compareVersions(a:String, b:String):Int
  {
    final left = splitVersion(a);
    final right = splitVersion(b);
    final count:Int = Std.int(Math.max(left.numbers.length, right.numbers.length));
    for (i in 0...count)
    {
      final x:Int = i < left.numbers.length ? left.numbers[i] : 0;
      final y:Int = i < right.numbers.length ? right.numbers[i] : 0;
      if (x != y) return x > y ? 1 : -1;
    }
    if (left.suffix == right.suffix) return 0;
    if (left.suffix.length == 0) return 1;
    if (right.suffix.length == 0) return -1;
    return left.suffix > right.suffix ? 1 : -1;
  }

  /**
   * Release notes without the Markdown marks, for plain text.
   */
  public static function plainNotes(notes:String, maxLength:Int = 1200):String
  {
    var text:String = notes ?? '';
    text = ~/\r/g.replace(text, '');
    text = ~/^#+\s*/gm.replace(text, '');
    text = ~/\*\*(.+?)\*\*/g.replace(text, '$1');
    text = ~/__(.+?)__/g.replace(text, '$1');
    text = ~/`([^`]*)`/g.replace(text, '$1');
    text = ~/!\[[^\]]*\]\([^)]*\)/g.replace(text, '');
    text = ~/\[([^\]]+)\]\([^)]*\)/g.replace(text, '$1');
    text = ~/^\s*[-*]\s+/gm.replace(text, '• ');
    text = ~/\n{3,}/g.replace(text, '\n\n');
    text = StringTools.trim(text);
    if (text.length > maxLength) text = text.substr(0, maxLength - 3) + '...';
    return text.length > 0 ? text : 'No notes for this release.';
  }

  static function setState(next:UpdateState):Void
  {
    state = next;
    onChange.dispatch(next);
  }

  static function splitVersion(version:String):{numbers:Array<Int>, suffix:String}
  {
    var text:String = StringTools.trim(version ?? '');
    if (text.length > 0 && (text.charAt(0) == 'v' || text.charAt(0) == 'V')) text = text.substr(1);
    final space:Int = text.indexOf(' ');
    if (space >= 0) text = text.substr(0, space);
    final plus:Int = text.indexOf('+');
    if (plus >= 0) text = text.substr(0, plus);
    final dash:Int = text.indexOf('-');
    final suffix:String = dash >= 0 ? text.substr(dash + 1).toLowerCase() : '';
    final core:String = dash >= 0 ? text.substr(0, dash) : text;
    final numbers:Array<Int> = [];
    final digits:EReg = ~/^(\d+)/;
    for (part in core.split('.'))
      numbers.push(digits.match(part) ? Std.parseInt(digits.matched(1)) : 0);
    return {numbers: numbers, suffix: suffix};
  }

  static function pickRelease(data:Dynamic):Null<GameRelease>
  {
    final list:Array<Dynamic> = Std.isOfType(data, Array) ? data : [];
    var best:Null<GameRelease> = null;
    for (entry in list)
    {
      if (entry == null || entry.draft == true) continue;
      if (entry.prerelease == true && !beta) continue;
      final tag:String = entry.tag_name != null ? Std.string(entry.tag_name) : '';
      if (tag.length == 0) continue;
      final assets:Array<Dynamic> = entry.assets != null ? entry.assets : [];
      final asset:Null<Dynamic> = pickAsset(assets);
      final release:GameRelease = {
        tag: tag,
        version: tag,
        name: entry.name != null && Std.string(entry.name).length > 0 ? Std.string(entry.name) : tag,
        notes: entry.body != null ? Std.string(entry.body) : '',
        url: entry.html_url != null ? Std.string(entry.html_url) : 'https://github.com/$OWNER/$REPO/releases',
        published: entry.published_at != null ? Std.string(entry.published_at) : '',
        prerelease: entry.prerelease == true,
        assetName: asset != null ? Std.string(asset.name) : '',
        assetUrl: asset != null ? Std.string(asset.browser_download_url) : '',
        assetSize: asset != null && asset.size != null ? asset.size : 0
      };
      if (best == null || compareVersions(release.version, best.version) > 0) best = release;
    }
    return best;
  }

  static function platformWords():Array<String>
  {
    #if android
    return ['.apk'];
    #elseif ios
    return ['.ipa'];
    #elseif windows
    return ['windows', 'win64', 'win'];
    #elseif mac
    return ['mac', 'macos', 'osx', '.dmg'];
    #elseif linux
    return ['linux', '.appimage', '.tar.gz'];
    #else
    return [];
    #end
  }

  static function pickAsset(assets:Array<Dynamic>):Null<Dynamic>
  {
    final words:Array<String> = platformWords();
    final matching:Array<Dynamic> = [
      for (asset in assets)
        if (asset != null && asset.name != null && [for (word in words) if (Std.string(asset.name).toLowerCase().indexOf(word) >= 0) word].length > 0) asset
    ];
    if (matching.length == 0) return null;
    #if android
    final abi:String = #if HXCPP_ARM64 'arm64' #elseif HXCPP_ARMV7 'armv7' #elseif HXCPP_X86_64 'x86_64' #else '' #end;
    if (abi.length > 0)
    {
      for (asset in matching)
        if (Std.string(asset.name).toLowerCase().indexOf(abi) >= 0) return asset;
    }
    #end
    return matching[0];
  }

  static function request(url:String, done:(Dynamic, Null<String>) -> Void):Void
  {
    #if (sys && target.threaded)
    sys.thread.Thread.create(function()
    {
      var result:Dynamic = null;
      var error:Null<String> = null;
      try
      {
        final http:haxe.Http = new haxe.Http(url);
        http.setHeader('Accept', 'application/vnd.github+json');
        http.setHeader('User-Agent', 'MultiSlice');
        http.onData = text -> result = Json.parse(text);
        http.onError = message -> error = message;
        http.request(false);
      }
      catch (e:Dynamic)
      {
        error = Std.string(e);
      }
      haxe.MainLoop.runInMainThread(() -> done(result, error));
    });
    #else
    done(null, 'Updates are not supported on this platform');
    #end
  }

  static function get_autoCheck():Bool
    return read('autoCheck', true);

  static function set_autoCheck(value:Bool):Bool
  {
    write('autoCheck', value);
    return value;
  }

  static function get_beta():Bool
    return read('beta', false);

  static function set_beta(value:Bool):Bool
  {
    write('beta', value);
    write('lastCheck', 0.0);
    return value;
  }

  static function get_currentVersion():String
  {
    final version:Null<String> = Application.current?.meta?.get('version');
    return version ?? '0.0.0';
  }

  static function get_canInstallInApp():Bool
  {
    #if android
    return true;
    #else
    return false;
    #end
  }
}
