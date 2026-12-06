package funkin.modding.multiscript;

#if FEATURE_MULTISCRIPT
import flixel.FlxG;
import funkin.modding.events.ScriptEvent;
import funkin.play.PlayState;
import haxe.io.Bytes;
import multiscript.MSError;
import multiscript.MultiScript;

class MultiScriptManager
{
  public static final EXTENSIONS:Array<String> = ['.ms', '.mss'];

  public static final BLOCKED_TYPES:Array<String> = ['sys', 'Sys', 'cpp.Lib', 'cpp.NativeSys', 'haxe.io.Process', 'lime.system.System', 'polymod'];

  public static var current(default, null):Null<MultiScriptManager> = null;

  public final game:PlayState;

  public final scripts:Array<MultiScript> = [];

  public var started(default, null):Bool = false;

  public static var SCRIPT_TIME_LIMIT:Float = 5;

  public function new(game:PlayState)
  {
    this.game = game;
    current = this;
    registerShared();
  }

  static function registerShared():Void
  {
    final shared:Map<String, Dynamic> = MultiScript.sharedGlobals;
    if (shared.exists('FlxG')) return;
    #if sys
    MultiScript.storageLoad = key -> {
      final path:String = storePath(key);
      return sys.FileSystem.exists(path) ? sys.io.File.getContent(path) : null;
    };
    MultiScript.storageSave = (key, json) -> {
      try
      {
        final path:String = storePath(key);
        final dir:String = haxe.io.Path.directory(path);
        if (!sys.FileSystem.exists(dir)) sys.FileSystem.createDirectory(dir);
        sys.io.File.saveContent(path, json);
      }
      catch (_:Dynamic) {}
    };
    #end
    shared.set('FlxG', flixel.FlxG);
    shared.set('FlxSprite', flixel.FlxSprite);
    shared.set('FlxText', flixel.text.FlxText);
    shared.set('FlxTween', flixel.tweens.FlxTween);
    shared.set('FlxEase', flixel.tweens.FlxEase);
    shared.set('FlxTimer', flixel.util.FlxTimer);
    shared.set('FlxMath', flixel.math.FlxMath);
    shared.set('FunkinSprite', funkin.graphics.FunkinSprite);
    shared.set('FunkinSound', funkin.audio.FunkinSound);
    shared.set('AudioEffects', funkin.audio.AudioEffects);
    shared.set('MusicPlaylists', funkin.audio.MusicPlaylists);
    shared.set('Conductor', funkin.Conductor);
    shared.set('Paths', funkin.Paths);
    shared.set('Preferences', funkin.Preferences);
    shared.set('PlayState', PlayState);
    shared.set('Constants', funkin.util.Constants);
    shared.set('color', Reflect.makeVarArgs(args -> {
      if (args.length >= 3) return flixel.util.FlxColor.fromRGB(Std.int(args[0]), Std.int(args[1]), Std.int(args[2]), args.length > 3 ? Std.int(args[3]) : 255);
      final value:Dynamic = args[0];
      if (Std.isOfType(value, String)) return flixel.util.FlxColor.fromString(value) ?? flixel.util.FlxColor.WHITE;
      return Std.int(value);
    }));
  }

  #if sys
  static function storePath(key:String):String
  {
    var dir:String = lime.system.System.applicationStorageDirectory;
    if (dir == null || dir.length == 0) dir = Sys.getCwd();
    final safe:String = ~/[^A-Za-z0-9._-]+/g.replace(key, '_');
    return haxe.io.Path.join([dir, 'multiscript-store', safe + '.json']);
  }
  #end

  public static function listScriptPaths(folders:Array<String>):Array<String>
  {
    final result:Array<String> = [];
    final all:Array<String> = openfl.utils.Assets.list();
    for (folder in folders)
    {
      final prefix:String = 'assets/' + (StringTools.endsWith(folder, '/') ? folder : folder + '/');
      final found:Array<String> = [];
      for (path in all)
      {
        if (!StringTools.startsWith(path, prefix) || path.substr(prefix.length).indexOf('/') >= 0) continue;
        if (!MultiScript.isScriptFile(path) || result.contains(path) || found.contains(path)) continue;
        found.push(path);
      }
      found.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
      for (path in found) result.push(path);
    }
    return result;
  }

  public function loadForSong():Void
  {
    final songId:String = game.currentSong?.id ?? '';
    final stageId:String = game.currentStageId;
    final folders:Array<String> = ['scripts', 'data/scripts'];
    if (songId != '')
    {
      folders.push('scripts/songs/$songId');
      folders.push('data/songs/$songId/scripts');
    }
    if (stageId != '') folders.push('scripts/stages/$stageId');
    for (path in funkin.modding.ModScope.filterGlobalScripts(listScriptPaths(folders), songId)) load(path);
  }

  public function load(path:String):Null<MultiScript>
  {
    final data:Dynamic = readAsset(path);
    if (data == null) return null;
    try
    {
      final script:MultiScript = MultiScript.fromData(data, path);
      script.blockedTypes = BLOCKED_TYPES;
      script.onPrint = text -> FlxG.log.notice('[$path] $text');
      script.importer = request -> resolveImport(path, request);
      script.timeLimit = SCRIPT_TIME_LIMIT;
      script.onError = e -> report(e.describe());
      script.set('game', game);
      script.set('scriptPath', path);
      script.execute();
      scripts.push(script);
      if (started)
      {
        call(script, 'onCreate');
        call(script, 'onCreatePost');
      }
      return script;
    }
    catch (e:MSError)
    {
      report(e.describe());
    }
    catch (e:haxe.Exception)
    {
      report(path + ': ' + e.message);
    }
    return null;
  }

  static function readAsset(path:String):Dynamic
  {
    if (!openfl.utils.Assets.exists(path)) return null;
    try
    {
      if (StringTools.endsWith(path.toLowerCase(), '.mss')) return openfl.utils.Assets.getBytes(path);
      return openfl.utils.Assets.getText(path);
    }
    catch (e:haxe.Exception)
    {
      return null;
    }
  }

  function resolveImport(from:String, request:String):Dynamic
  {
    final directory:String = haxe.io.Path.directory(from);
    final clean:String = StringTools.startsWith(request, 'assets/') ? request.substr(7) : request;
    final bases:Array<String> = [haxe.io.Path.normalize(directory + '/' + request), 'assets/' + clean, 'assets/scripts/' + clean];
    for (base in bases)
    {
      for (candidate in [base, base + '.ms', base + '.mss'])
      {
        final data:Dynamic = readAsset(candidate);
        if (data != null) return data;
      }
    }
    return null;
  }

  function report(message:String):Void
  {
    FlxG.log.error(message);
    funkin.util.logging.AntiCrash.notify('MultiScript: ' + message);
  }

  function call(script:MultiScript, name:String, ?args:Array<Dynamic>):Dynamic
  {
    if (!script.exists(name)) return null;
    try
    {
      return script.call(name, args);
    }
    catch (e:MSError)
    {
      report(e.describe());
    }
    catch (e:haxe.Exception)
    {
      report(script.name + ': ' + e.message);
    }
    return null;
  }

  public function setAll(name:String, value:Dynamic):Void
  {
    for (script in scripts) script.set(name, value);
  }

  public function callAll(name:String, ?args:Array<Dynamic>):Bool
  {
    var stopped:Bool = false;
    for (script in scripts.copy())
    {
      if (call(script, name, args) == false) stopped = true;
    }
    if (name == 'onCreatePost') started = true;
    return !stopped;
  }

  public function onScriptEvent(event:ScriptEvent):Void
  {
    if (scripts.length == 0) return;
    var keepGoing:Bool = true;
    switch (event.type)
    {
      case UPDATE:
        final elapsed:Float = (cast event : UpdateScriptEvent).elapsed;
        for (script in scripts.copy()) script.update(elapsed);
        keepGoing = callAll('onUpdate', [elapsed]);
      case SONG_BEAT_HIT:
        final time:SongTimeScriptEvent = cast event;
        setAll('curBeat', time.beat);
        keepGoing = callAll('onBeatHit', [time.beat]);
      case SONG_STEP_HIT:
        final time:SongTimeScriptEvent = cast event;
        setAll('curStep', time.step);
        keepGoing = callAll('onStepHit', [time.step]);
      default:
        keepGoing = callAll(eventFunctionName(event.type), [event]);
    }
    if (!keepGoing && event.cancelable) event.cancelEvent();
  }

  public static function eventFunctionName(type:String):String
  {
    final buffer:StringBuf = new StringBuf();
    buffer.add('on');
    for (part in type.toLowerCase().split('_'))
    {
      if (part.length == 0) continue;
      buffer.add(part.charAt(0).toUpperCase());
      buffer.add(part.substr(1));
    }
    return buffer.toString();
  }

  public function reloadAll():Int
  {
    var count:Int = 0;
    for (script in scripts.copy())
    {
      final data:Dynamic = readAsset(script.name);
      if (data == null || !Std.isOfType(data, String)) continue;
      if (script.reload(data)) count++;
    }
    return count;
  }

  public function startProfile():Void
  {
    for (script in scripts) script.startProfile();
  }

  public function profileReport(limit:Int = 10):String
  {
    final parts:Array<String> = [];
    for (script in scripts)
    {
      final report:String = script.profileReport(limit);
      script.stopProfile();
      if (report.length > 0) parts.push('[${script.name}]\n$report');
    }
    return parts.length > 0 ? parts.join('\n') : 'No profile data';
  }

  public function destroy():Void
  {
    for (script in scripts.copy()) script.destroy();
    scripts.resize(0);
    if (current == this) current = null;
  }
}
#end
