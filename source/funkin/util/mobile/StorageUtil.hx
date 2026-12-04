package funkin.util.mobile;

#if android
import androidmanager.content.Context;
import androidmanager.content.Storage;
import androidmanager.os.Build.VERSION;
import androidmanager.os.Environment;
import androidmanager.tools.Permission;
import androidmanager.tools.PermissionUtils;
import androidmanager.widget.Toast;
import flixel.FlxG;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;

using StringTools;

enum abstract StorageType(String) from String to String
{
  public var Data = 'Data';
  public var Media = 'Media';
  public var Obb = 'Obb';
  public var External = 'External';
  public var SDCard = 'SDCard';

  public static final ALL:Array<StorageType> = [Data, Media, Obb, External, SDCard];

  public static function parse(raw:Null<String>):StorageType
  {
    final value:String = raw == null ? '' : raw.trim();
    for (type in ALL)
      if ((type : String).toLowerCase() == value.toLowerCase()) return type;
    return Data;
  }
}

typedef StorageSwitchCallbacks =
{
  @:optional var onProgress:(ratio:Float, current:String) -> Void;
  @:optional var onComplete:(success:Bool, message:String) -> Void;
}

class StorageUtil
{
  public static final EXTERNAL_FOLDER:String = '.MultiSlice';

  public static final COPIED_FOLDERS:Array<String> = ['mods', 'charts', 'backups', 'replays', 'screenshots'];

  public static final SAVE_BACKUP_FOLDER:String = 'backups/saves';

  static final CONFIG_FILE:String = 'storage-type.txt';

  static final HIDDEN_TYPES:Array<StorageType> = [Media, External, SDCard];

  public static var storageType(get, set):StorageType;

  public static var busy(default, null):Bool = false;

  public static var lastError(default, null):String = '';

  static function configPath():Null<String>
  {
    final filesDir:Null<String> = Context.getFilesDir();
    return filesDir == null ? null : Path.join([filesDir, CONFIG_FILE]);
  }

  static function get_storageType():StorageType
  {
    final path:Null<String> = configPath();
    if (path == null || !FileSystem.exists(path)) return Data;

    try
    {
      return StorageType.parse(File.getContent(path));
    }
    catch (e)
    {
      return Data;
    }
  }

  static function set_storageType(value:StorageType):StorageType
  {
    final path:Null<String> = configPath();
    if (path != null)
    {
      try
      {
        File.saveContent(path, value);
      }
      catch (e) {}
    }
    return value;
  }

  static function dataDirectory():String
  {
    return Path.addTrailingSlash(Context.getExternalFilesDir() ?? Context.getFilesDir() ?? Sys.getCwd());
  }

  public static function getDirectory(type:StorageType):Null<String>
  {
    final path:Null<String> = switch (type)
    {
      case External:
        final root:Null<String> = Environment.getExternalStorageDirectory();
        root == null || root.length == 0 ? null : Path.join([root, EXTERNAL_FOLDER]);
      case Media:
        Context.getExternalMediaDir();
      case Obb:
        Context.getObbDir();
      case SDCard:
        final card = Storage.sdCard;
        card == null || (card.state : String) != 'mounted' || card.appDirectory == null ? null : card.appDirectory;
      default:
        dataDirectory();
    }
    return path == null || path.length == 0 ? null : Path.addTrailingSlash(path);
  }

  public static function isAvailable(type:StorageType):Bool
  {
    if (type == Data) return true;
    if (type == External && !hasExternalAccess() && !canRequestExternalAccess()) return false;

    final path:Null<String> = getDirectory(type);
    if (path == null) return false;
    if (type == External && !hasExternalAccess()) return true;

    try
    {
      if (!FileSystem.exists(path)) FileSystem.createDirectory(path);
    }
    catch (e)
    {
      return false;
    }
    return Storage.isWritable(path);
  }

  public static function availableTypes():Array<StorageType>
  {
    return [for (type in StorageType.ALL) if (isAvailable(type)) type];
  }

  public static function freeSpace(type:StorageType):Float
  {
    final path:Null<String> = getDirectory(type);
    if (path == null) return -1;
    final space = Storage.getSpace(path);
    return space == null ? -1 : space.available;
  }

  public static function usedSpace(?directory:String):Float
  {
    final base:String = directory ?? Sys.getCwd();
    var total:Float = 0;
    for (folder in COPIED_FOLDERS)
    {
      final path:String = Path.join([base, folder]);
      if (FileSystem.exists(path)) total += Storage.getSize(path);
    }
    return total;
  }

  public static function describe(type:StorageType):String
  {
    final free:Float = freeSpace(type);
    return free < 0 ? type : '$type (${Storage.formatBytes(free)} free)';
  }

  public static function hasExternalAccess():Bool
  {
    if (VERSION.SDK_INT >= 30) return PermissionUtils.isExternalStorageManager();
    return PermissionUtils.hasPermissions([Permission.READ_EXTERNAL_STORAGE, Permission.WRITE_EXTERNAL_STORAGE]);
  }

  static function canRequestExternalAccess():Bool
  {
    return Environment.isExternalStorageMounted() && !Environment.isExternalStorageReadOnly();
  }

  public static function requestExternalAccess(callback:Bool->Void):Void
  {
    if (hasExternalAccess())
    {
      callback(true);
      return;
    }

    if (VERSION.SDK_INT >= 30)
    {
      PermissionUtils.requestManageExternalStorage(callback);
    }
    else
    {
      PermissionUtils.requestPermissions([Permission.READ_EXTERNAL_STORAGE, Permission.WRITE_EXTERNAL_STORAGE], (result) -> callback(result.denied.length == 0));
    }
  }

  public static function currentDirectory():String
  {
    final type:StorageType = storageType;
    if (type != Data && (!isAvailable(type) || (type == External && !hasExternalAccess()))) return getDirectory(Data);
    return getDirectory(type) ?? getDirectory(Data);
  }

  public static function prepare(directory:String, type:StorageType):Void
  {
    if (!FileSystem.exists(directory)) FileSystem.createDirectory(directory);
    final mods:String = Path.join([directory, 'mods']);
    if (!FileSystem.exists(mods)) FileSystem.createDirectory(mods);
    if (HIDDEN_TYPES.contains(type)) Storage.createNoMedia(directory);
  }

  public static function applyWorkingDirectory():Void
  {
    final type:StorageType = storageType;
    final target:String = currentDirectory();

    try
    {
      prepare(target, target == getDirectory(type) ? type : Data);
      if (Path.addTrailingSlash(Sys.getCwd()) != target) Sys.setCwd(target);
      if (type != Data && target != getDirectory(type)) Toast.makeText('$type storage is not available, using Data.');
    }
    catch (e)
    {
      final fallback:String = getDirectory(Data);
      if (!FileSystem.exists(fallback)) FileSystem.createDirectory(fallback);
      Sys.setCwd(fallback);
    }
  }

  public static function switchTo(type:StorageType, removeOld:Bool = false, ?callbacks:StorageSwitchCallbacks):Void
  {
    if (busy)
    {
      finish(callbacks, false, 'Storage is already being moved.');
      return;
    }

    if (type == External && !hasExternalAccess())
    {
      requestExternalAccess(function(granted:Bool):Void
      {
        if (granted) moveTo(type, removeOld, callbacks);
        else
          finish(callbacks, false, 'Storage access denied.');
      });
      return;
    }

    moveTo(type, removeOld, callbacks);
  }

  static function moveTo(type:StorageType, removeOld:Bool, callbacks:Null<StorageSwitchCallbacks>):Void
  {
    final previous:String = Path.addTrailingSlash(Sys.getCwd());
    final target:Null<String> = getDirectory(type);

    if (target == null || !isAvailable(type))
    {
      finish(callbacks, false, '$type storage is not available.');
      return;
    }

    if (target == previous)
    {
      storageType = type;
      finish(callbacks, true, 'Storage set to $type.');
      return;
    }

    try
    {
      prepare(target, type);
    }
    catch (e)
    {
      finish(callbacks, false, 'Could not create $target.');
      return;
    }

    final needed:Float = usedSpace(previous);
    if (!Storage.hasSpaceFor(needed, target))
    {
      finish(callbacks, false, 'Not enough space, ${Storage.formatBytes(needed)} needed.');
      return;
    }

    busy = true;
    backupSaves(previous);
    final folders:Array<String> = [for (folder in COPIED_FOLDERS) if (FileSystem.exists(Path.join([previous, folder]))) folder];
    Toast.makeText('Moving files to $type...');

    copyNext(folders, 0, previous, target, callbacks, function(errors:Array<String>):Void
    {
      busy = false;

      if (errors.length > 0)
      {
        finish(callbacks, false, 'Some files could not be copied: ${errors.join(', ')}');
        return;
      }

      storageType = type;
      Sys.setCwd(target);

      if (removeOld) for (folder in folders)
        Storage.delete(Path.join([previous, folder]));

      finish(callbacks, true, 'Storage set to ${describe(type)}.');
    });
  }

  static function copyNext(folders:Array<String>, index:Int, from:String, to:String, callbacks:Null<StorageSwitchCallbacks>, done:Array<String>->Void,
      ?errors:Array<String>):Void
  {
    final failed:Array<String> = errors ?? [];
    if (index >= folders.length)
    {
      done(failed);
      return;
    }

    final folder:String = folders[index];
    Storage.copy(Path.join([from, folder]), Path.join([to, folder]), false, {
      onProgress: function(current:Int, total:Int, file:String):Void
      {
        if (callbacks?.onProgress == null) return;
        final part:Float = total <= 0 ? 0 : current / total;
        callbacks.onProgress((index + part) / folders.length, file);
      },
      onComplete: function(success:Bool, result:String):Void
      {
        if (!success) failed.push(folder);
        copyNext(folders, index + 1, from, to, callbacks, done, failed);
      }
    });
  }

  static function finish(callbacks:Null<StorageSwitchCallbacks>, success:Bool, message:String):Void
  {
    lastError = success ? '' : message;
    Toast.makeText(message);
    if (callbacks?.onComplete != null) callbacks.onComplete(success, message);
  }

  public static function saveBackupDirectory(?directory:String):String
  {
    return Path.join([directory ?? Sys.getCwd(), SAVE_BACKUP_FOLDER]);
  }

  public static function backupSaves(?directory:String, keep:Int = 5):Null<String>
  {
    if (FlxG.save == null || !FlxG.save.isBound) return null;
    try
    {
      FlxG.save.flush();
      return FlxG.save.rotateBackup(saveBackupDirectory(directory), keep);
    }
    catch (e)
    {
      return null;
    }
  }

  public static function listSaveBackups(?directory:String):Array<String>
  {
    if (FlxG.save == null || !FlxG.save.isBound) return [];
    return FlxG.save.listBackups(saveBackupDirectory(directory));
  }

  public static function restoreLatestSave(?directory:String):Bool
  {
    final backups:Array<String> = listSaveBackups(directory);
    if (backups.length == 0) return false;
    return FlxG.save.restore(backups[backups.length - 1]);
  }
}
#end
