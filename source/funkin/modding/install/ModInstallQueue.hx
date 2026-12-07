package funkin.modding.install;

#if (FEATURE_ONE_CLICK_INSTALL && sys)
import flixel.util.FlxSignal.FlxTypedSignal;
import funkin.modding.install.ModInstaller.OneClickMod;
import funkin.modding.install.ModInstaller.OneClickRequest;
import funkin.ui.gamebanana.GameBananaLibrary;
import funkin.util.logging.AntiCrash;

enum ModInstallStage
{
  Waiting;
  LookingUp;
  Downloading;
  Installing;
  Done;
  Failed;
  Cancelled;
}

class ModInstallTask
{
  public var request(default, null):OneClickRequest;
  public var name:String;
  public var gameBananaId(default, null):Null<Int>;
  public var stage:ModInstallStage = Waiting;
  public var progress:Float = 0;
  public var loaded:Int = 0;
  public var total:Int = 0;
  public var speed:Float = 0;
  public var message:String = 'Waiting';
  public var paths:Array<String> = [];
  public var replace:Array<String>;
  public var attempts:Int = 0;
  public var requirement:Bool = false;
  public var mod:Null<OneClickMod> = null;
  public var retryAt:Float = -1;
  public var token:Int = 0;
  public var onDone:Null<ModInstallTask->Void> = null;

  public function new(request:OneClickRequest, name:String, replace:Array<String>)
  {
    this.request = request;
    this.name = name;
    this.replace = replace;
    gameBananaId = request.itemId == null || (request.modelName != null && request.modelName != 'Mod') ? null : Std.parseInt(request.itemId);
  }

  public var finished(get, never):Bool;

  function get_finished():Bool
  {
    return stage == Done || stage == Failed || stage == Cancelled;
  }

  public var running(get, never):Bool;

  function get_running():Bool
  {
    return stage == LookingUp || stage == Downloading || stage == Installing;
  }

  public function estimate():String
  {
    if (stage != Downloading || speed < 1 || total <= 0) return '';
    final seconds:Int = Math.ceil((total - loaded) / speed);
    if (seconds < 60) return '${seconds}s left';
    final minutes:Int = Math.floor(seconds / 60);
    if (minutes < 60) return '${minutes}m ${seconds % 60}s left';
    return '${Math.floor(minutes / 60)}h ${minutes % 60}m left';
  }
}

class ModInstallQueue
{
  public static final MAX_ATTEMPTS:Int = 3;

  public static final RETRY_DELAYS:Array<Float> = [3, 10];

  public static var tasks(default, null):Array<ModInstallTask> = [];

  public static final onChange:FlxTypedSignal<ModInstallTask->Void> = new FlxTypedSignal<ModInstallTask->Void>();

  public static final onInstalled:FlxTypedSignal<ModInstallTask->Void> = new FlxTypedSignal<ModInstallTask->Void>();

  public static var installedCount(default, null):Int = 0;

  static var current:Null<ModInstallTask> = null;

  static var nextToken:Int = 0;

  static var sampleTime:Float = 0;

  static var sampleBytes:Int = 0;

  public static function add(request:OneClickRequest, ?name:String, ?replace:Array<String>, front:Bool = false):ModInstallTask
  {
    final existing:Null<ModInstallTask> = find(request);
    if (existing != null && !existing.finished) return existing;
    if (existing != null) tasks.remove(existing);
    final task:ModInstallTask = new ModInstallTask(request, name ?? 'Mod ${request.itemId}', replace ?? []);
    if (task.replace.length == 0 && task.gameBananaId != null) task.replace = presentFolders(GameBananaLibrary.linkedFolders(task.gameBananaId));
    if (front)
    {
      var index:Int = 0;
      while (index < tasks.length && (tasks[index].running || tasks[index].finished))
        index++;
      tasks.insert(index, task);
    }
    else
      tasks.push(task);
    changed(task);
    return task;
  }

  static function presentFolders(folders:Array<String>):Array<String>
  {
    return [for (folder in folders) if (sys.FileSystem.exists(ModInstaller.installedPath(folder))) folder];
  }

  public static function find(request:OneClickRequest):Null<ModInstallTask>
  {
    for (task in tasks)
      if (task.request.itemId == request.itemId && task.request.modelName == request.modelName && (request.fileId == null || task.request.fileId == null || task.request.fileId == request.fileId)) return task;
    return null;
  }

  public static function forGameBanana(id:Int):Null<ModInstallTask>
  {
    var result:Null<ModInstallTask> = null;
    for (task in tasks)
      if (task.gameBananaId == id) result = task;
    return result;
  }

  public static function busy():Bool
  {
    return current != null;
  }

  public static function pending():Int
  {
    var count:Int = 0;
    for (task in tasks)
      if (!task.finished) count++;
    return count;
  }

  public static function cancel(task:ModInstallTask):Void
  {
    if (task.finished) return;
    if (task == current)
    {
      ModInstaller.cancelDownload();
      ModInstaller.cancelInstall();
      funkin.util.mobile.DeviceSupport.keepScreenOn('mod-download', false);
      current = null;
    }
    task.token = -1;
    task.stage = Cancelled;
    task.message = 'Cancelled';
    changed(task);
  }

  public static function retry(task:ModInstallTask):Void
  {
    if (!task.finished) return;
    task.stage = Waiting;
    task.attempts = 0;
    task.progress = 0;
    task.retryAt = -1;
    task.message = 'Waiting';
    changed(task);
  }

  public static function remove(task:ModInstallTask):Void
  {
    cancel(task);
    tasks.remove(task);
    changed(task);
  }

  public static function clearFinished():Void
  {
    tasks = [for (task in tasks) if (!task.finished) task];
    onChange.dispatch(null);
  }

  public static function cancelAll():Void
  {
    for (task in tasks.copy())
      cancel(task);
  }

  static function changed(task:Null<ModInstallTask>):Void
  {
    onChange.dispatch(task);
  }

  static function menuInstalling():Bool
  {
    final menu = funkin.ui.modmenu.ModMenuState.instance;
    return menu != null && menu.installer != null && menu.installer.isInstalling();
  }

  public static function update():Void
  {
    if (current != null || menuInstalling()) return;
    final now:Float = haxe.Timer.stamp();
    for (task in tasks)
    {
      if (task.stage != Waiting) continue;
      if (task.retryAt > now) continue;
      start(task);
      return;
    }
  }

  static function start(task:ModInstallTask):Void
  {
    current = task;
    final token:Int = ++nextToken;
    task.token = token;
    task.attempts++;
    task.stage = LookingUp;
    task.progress = 0;
    task.message = 'Looking it up on GameBanana';
    changed(task);
    ModInstaller.fetchMetadata(task.request, mod ->
    {
      if (task.token != token) return;
      task.mod = mod;
      task.name = mod.name;
      if (task.replace.length == 0 && ModInstaller.isAlreadyInstalled(mod))
      {
        finish(task, Done, 'Already installed');
        return;
      }
      download(task, mod, token);
    }, reason -> failed(task, token, reason, true));
  }

  static function download(task:ModInstallTask, mod:OneClickMod, token:Int):Void
  {
    task.stage = Downloading;
    task.total = mod.filesize;
    task.loaded = 0;
    task.speed = 0;
    task.message = 'Downloading';
    sampleTime = haxe.Timer.stamp();
    sampleBytes = 0;
    changed(task);
    ModInstaller.download(mod, (loaded, total) ->
    {
      if (task.token != token) return;
      task.loaded = loaded;
      if (total > 0) task.total = total;
      task.progress = task.total > 0 ? loaded / task.total : 0;
      final now:Float = haxe.Timer.stamp();
      if (now - sampleTime >= 0.5)
      {
        final sample:Float = (loaded - sampleBytes) / (now - sampleTime);
        task.speed = task.speed <= 0 ? sample : task.speed * 0.7 + sample * 0.3;
        sampleTime = now;
        sampleBytes = loaded;
      }
      task.message = 'Downloading ${Math.round(task.progress * 100)}%';
      changed(task);
    }, archive ->
    {
      if (task.token != token) return;
      install(task, mod, archive, token);
    }, reason -> failed(task, token, reason, reason.indexOf('trust') < 0));
  }

  static function install(task:ModInstallTask, mod:OneClickMod, archive:String, token:Int):Void
  {
    task.stage = Installing;
    task.progress = 0;
    task.message = task.replace.length > 0 ? 'Updating' : 'Installing';
    changed(task);
    ModInstaller.install(mod, archive, ratio ->
    {
      if (task.token != token) return;
      task.progress = ratio;
      task.message = '${task.replace.length > 0 ? 'Updating' : 'Installing'} ${Math.round(ratio * 100)}%';
      changed(task);
    }, paths ->
    {
      if (task.token != token) return;
      if (paths.length == 0)
      {
        failed(task, token, 'The archive had no mod in it.', false);
        return;
      }
      final finalPaths:Array<String> = task.replace.length > 0 ? ModInstaller.replaceInstalled(paths, task.replace) : paths;
      task.paths = finalPaths;
      if (task.gameBananaId != null)
      {
        final fileId:Null<Int> = mod.fileId == null ? null : Std.parseInt(mod.fileId);
        GameBananaLibrary.linkFolders(task.gameBananaId, fileId, finalPaths);
      }
      queueRequirements(mod);
      installedCount++;
      finish(task, Done, task.replace.length > 0 ? 'Updated' : 'Installed');
      if (task.onDone != null) task.onDone(task);
      onInstalled.dispatch(task);
    }, reason -> failed(task, token, reason, false));
  }

  static function queueRequirements(mod:OneClickMod):Void
  {
    for (requirement in mod.requirements)
    {
      final request:Null<OneClickRequest> = ModInstaller.requestForRequirement(requirement);
      if (request == null) continue;
      final id:Null<Int> = Std.parseInt(request.itemId);
      if (id != null && GameBananaLibrary.linkedFolders(id).length > 0) continue;
      final existing:Null<ModInstallTask> = find(request);
      if (existing != null && existing.stage != Failed && existing.stage != Cancelled) continue;
      add(request, requirement.name, null, true).requirement = true;
    }
  }

  static function failed(task:ModInstallTask, token:Int, reason:String, canRetry:Bool):Void
  {
    if (task.token != token) return;
    if (canRetry && task.attempts < MAX_ATTEMPTS && funkin.util.mobile.DeviceSupport.online)
    {
      current = null;
      task.stage = Waiting;
      final delay:Float = RETRY_DELAYS[Std.int(Math.min(task.attempts - 1, RETRY_DELAYS.length - 1))];
      task.retryAt = haxe.Timer.stamp() + delay;
      task.message = 'Trying again in ${Math.round(delay)}s: $reason';
      changed(task);
      return;
    }
    finish(task, Failed, reason);
  }

  static function finish(task:ModInstallTask, stage:ModInstallStage, message:String):Void
  {
    if (current == task) current = null;
    task.stage = stage;
    task.message = message;
    task.progress = stage == Done ? 1 : task.progress;
    changed(task);
    if (funkin.ui.modmenu.ModMenuState.instance == null)
    {
      if (stage == Done && message != 'Already installed') AntiCrash.notify('$message ${task.name}');
      else if (stage == Failed) AntiCrash.notify('Could not install ${task.name}: $message');
    }
  }
}
#end
