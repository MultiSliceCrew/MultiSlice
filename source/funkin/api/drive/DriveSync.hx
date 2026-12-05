package funkin.api.drive;

#if FEATURE_GOOGLE_DRIVE
import funkin.modding.PolymodHandler;
import funkin.save.Save;
import google.drive.Drive;
import google.drive.DriveError;
import google.drive.DriveFile;
import google.drive.Query;
import google.drive.auth.DeviceCode;
import google.drive.auth.OAuth;
import google.drive.auth.TokenStore.FileTokenStore;
import haxe.io.Bytes;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;

class DriveSync
{
  public static inline final SAVE_FILE:String = 'multislice.save';
  public static inline final MODS_FOLDER:String = 'MultiSlice/Mods';
  public static inline final MAX_MOD_BYTES:Float = 1024 * 1024 * 1024;

  static final BUILD_CLIENT_ID:String = funkin.util.macro.MacroUtil.getDefine('GOOGLE_DRIVE_CLIENT_ID', '');
  static final BUILD_CLIENT_SECRET:String = funkin.util.macro.MacroUtil.getDefine('GOOGLE_DRIVE_CLIENT_SECRET', '');

  public static var busy(default, null):Bool = false;

  static var auth:Null<OAuth> = null;
  static var drive:Null<Drive> = null;

  public static var configured(get, never):Bool;

  static function get_configured():Bool
  {
    return clientId().length > 0;
  }

  public static var signedIn(get, never):Bool;

  static function get_signedIn():Bool
  {
    return init() && auth.signedIn;
  }

  static function storagePath(file:String):String
  {
    var dir:String = lime.system.System.applicationStorageDirectory;
    if (dir == null || dir.length == 0) dir = Sys.getCwd();
    return Path.join([dir, file]);
  }

  static function readClientFile():Null<Dynamic>
  {
    final path:String = storagePath('google-drive-client.json');
    if (!FileSystem.exists(path)) return null;
    return try haxe.Json.parse(File.getContent(path)) catch (_:Dynamic) null;
  }

  public static function clientId():String
  {
    final custom:Null<Dynamic> = readClientFile();
    if (custom != null && custom.id != null && Std.string(custom.id).length > 0) return Std.string(custom.id);
    return BUILD_CLIENT_ID;
  }

  static function clientSecret():Null<String>
  {
    final custom:Null<Dynamic> = readClientFile();
    if (custom != null && custom.id != null && Std.string(custom.id).length > 0) return custom.secret == null ? null : Std.string(custom.secret);
    return BUILD_CLIENT_SECRET.length > 0 ? BUILD_CLIENT_SECRET : null;
  }

  public static function setClient(id:String, ?secret:String):Void
  {
    final path:String = storagePath('google-drive-client.json');
    if (id == null || id.length == 0)
    {
      if (FileSystem.exists(path)) FileSystem.deleteFile(path);
    }
    else
    {
      File.saveContent(path, haxe.Json.stringify({id: id, secret: secret}));
    }
    auth = null;
    drive = null;
  }

  static function init():Bool
  {
    if (drive != null) return true;
    final id:String = clientId();
    if (id.length == 0) return false;
    auth = new OAuth(id, clientSecret(), [OAuth.SCOPE_APPDATA, OAuth.SCOPE_FILE], new FileTokenStore(storagePath('google-drive-token.json')));
    auth.openUrl = url -> funkin.util.WindowUtil.openURL(url);
    drive = new Drive(auth);
    return true;
  }

  static function begin(done:Null<String>->Void):Bool
  {
    if (!init())
    {
      done('Google Drive has no client ID. Set GOOGLE_DRIVE_CLIENT_ID in .env or use: drive client <id> [secret]');
      return false;
    }
    if (busy)
    {
      done('Google Drive is busy');
      return false;
    }
    busy = true;
    return true;
  }

  static function finish(done:Null<String>->Void, ?error:DriveError, ?message:String):Void
  {
    busy = false;
    done(error != null ? error.toString() : message);
  }

  public static function signIn(onCode:DeviceCode->Void, done:Null<String>->Void):Void
  {
    if (!begin(done)) return;
    auth.signInWithDevice(onCode, (token, error) -> finish(done, error));
  }

  public static function cancelSignIn():Void
  {
    if (auth != null) auth.cancelDeviceSignIn();
    busy = false;
  }

  public static function signOut(done:Void->Void):Void
  {
    if (!init())
    {
      done();
      return;
    }
    auth.signOut(true, done);
  }

  public static function account(done:(Null<String>, Null<String>) -> Void):Void
  {
    if (!signedIn)
    {
      done(null, 'Not signed in to Google Drive');
      return;
    }
    drive.about((info, error) ->
    {
      if (error != null) done(null, error.toString());
      else
        done('${info.user} <${info.email}> ${formatBytes(info.usage)} / ${info.limit > 0 ? formatBytes(info.limit) : 'unlimited'}', null);
    });
  }

  public static function backupSave(done:Null<String>->Void):Void
  {
    if (Save.system != null) Save.system.flush();
    final content:Null<String> = Save.exportSaveString();
    if (content == null)
    {
      done('There is no save data to back up');
      return;
    }
    if (!begin(done)) return;
    drive.save(SAVE_FILE, Bytes.ofString(content), {appData: true, mimeType: 'application/json'}, (file, error) -> finish(done, error));
  }

  public static function restoreSave(done:Null<String>->Void):Void
  {
    if (!begin(done)) return;
    drive.load(SAVE_FILE, null, true, (bytes, error) ->
    {
      if (error != null)
      {
        finish(done, error.status == 404 ? null : error, error.status == 404 ? 'There is no save backup on Google Drive' : null);
        return;
      }
      if (!Save.importSaveString(bytes.toString())) finish(done, null, 'The save backup on Google Drive is not valid');
      else
        finish(done);
    });
  }

  public static function localMods():Array<String>
  {
    final root:String = PolymodHandler.MOD_FOLDER;
    if (!FileSystem.exists(root)) return [];
    return [
      for (name in FileSystem.readDirectory(root))
        if (FileSystem.isDirectory(Path.join([root, name])) && !StringTools.startsWith(name, '.')) name
    ];
  }

  public static function backupMods(onProgress:(Int, Int, String) -> Void, done:Null<String>->Void):Void
  {
    final mods:Array<String> = localMods();
    if (mods.length == 0)
    {
      done('There are no mods to back up');
      return;
    }
    if (!begin(done)) return;
    drive.ensureFolder(MODS_FOLDER, (folderId, error) ->
    {
      if (error != null)
      {
        finish(done, error);
        return;
      }
      final skipped:Array<String> = [];
      function next(index:Int):Void
      {
        if (index >= mods.length)
        {
          finish(done, null, skipped.length > 0 ? 'Skipped (too big or unreadable): ${skipped.join(', ')}' : null);
          return;
        }
        final name:String = mods[index];
        onProgress(index, mods.length, name);
        zipModAsync(name, zipPath ->
        {
          if (zipPath == null)
          {
            skipped.push(name);
            next(index + 1);
            return;
          }
          drive.find('$name.zip', folderId, false, (existing, findError) ->
          {
            drive.uploadFile(zipPath, '$name.zip', {
              parents: [folderId],
              mimeType: 'application/zip',
              replaceId: existing == null ? null : existing.id
            }, (file, uploadError) ->
              {
                deleteQuietly(zipPath);
                if (uploadError != null)
                {
                  finish(done, uploadError);
                  return;
                }
                next(index + 1);
              });
          });
        });
      }
      next(0);
    });
  }

  public static function remoteMods(done:(Null<Array<DriveFile>>, Null<String>) -> Void):Void
  {
    if (!signedIn)
    {
      done(null, 'Not signed in to Google Drive');
      return;
    }
    drive.ensureFolder(MODS_FOLDER, (folderId, error) ->
    {
      if (error != null)
      {
        done(null, error.toString());
        return;
      }
      drive.listAll(Query.inFolder(folderId).and(Query.notFolders()).and(Query.notTrashed()), null, (files, listError) ->
      {
        if (listError != null) done(null, listError.toString());
        else
          done([for (file in files) if (StringTools.endsWith(file.name.toLowerCase(), '.zip')) file], null);
      });
    });
  }

  public static function restoreMods(onProgress:(Int, Int, String) -> Void, done:Null<String>->Void):Void
  {
    if (!init())
    {
      begin(done);
      return;
    }
    if (busy)
    {
      done('Google Drive is busy');
      return;
    }
    remoteMods((files, error) ->
    {
      if (error != null)
      {
        done(error);
        return;
      }
      if (files.length == 0)
      {
        done('There are no mod backups on Google Drive');
        return;
      }
      busy = true;
      FlxG.signals.postUpdate.add(pumpInstaller);
      final failed:Array<String> = [];
      function end():Void
      {
        FlxG.signals.postUpdate.remove(pumpInstaller);
        PolymodHandler.forceReloadAssets();
        finish(done, null, failed.length > 0 ? 'Could not restore: ${failed.join(', ')}' : null);
      }
      function next(index:Int):Void
      {
        if (index >= files.length)
        {
          end();
          return;
        }
        final file:DriveFile = files[index];
        final modName:String = Path.withoutExtension(file.name);
        onProgress(index, files.length, modName);
        final target:String = tempPath('$modName.zip');
        drive.downloadTo(file.id, target, downloadError ->
        {
          if (downloadError != null)
          {
            failed.push(modName);
            deleteQuietly(target);
            next(index + 1);
            return;
          }
          funkin.modding.install.ModInstaller.installArchive(target, modName, true, _ -> {}, _ -> next(index + 1), installError ->
          {
            failed.push(modName);
            next(index + 1);
          });
        });
      }
      next(0);
    });
  }

  static function pumpInstaller():Void
  {
    funkin.modding.install.ModInstaller.pump();
  }

  static function tempPath(file:String):String
  {
    final dir:String = storagePath('drive-temp');
    if (!FileSystem.exists(dir)) FileSystem.createDirectory(dir);
    return Path.join([dir, file]);
  }

  static function deleteQuietly(path:String):Void
  {
    try
    {
      if (FileSystem.exists(path)) FileSystem.deleteFile(path);
    }
    catch (_:Dynamic) {}
  }

  static function zipModAsync(name:String, done:Null<String>->Void):Void
  {
    final source:String = Path.join([PolymodHandler.MOD_FOLDER, name]);
    final target:String = tempPath('$name.zip');
    #if target.threaded
    sys.thread.Thread.create(() ->
    {
      final result:Null<String> = zipFolder(source, target);
      google.drive.net.MainThread.run(() -> done(result));
    });
    #else
    done(zipFolder(source, target));
    #end
  }

  static function zipFolder(source:String, target:String):Null<String>
  {
    final files:Array<String> = [];
    var total:Float = 0;
    function walk(dir:String, prefix:String):Void
    {
      for (entry in FileSystem.readDirectory(dir))
      {
        final full:String = Path.join([dir, entry]);
        final relative:String = prefix.length > 0 ? '$prefix/$entry' : entry;
        if (FileSystem.isDirectory(full)) walk(full, relative);
        else
        {
          total += FileSystem.stat(full).size;
          files.push(relative);
        }
      }
    }
    try
    {
      walk(source, '');
      if (total > MAX_MOD_BYTES || files.length == 0) return null;
      final output = File.write(target, true);
      final writer = new haxe.zip.Writer(output);
      for (relative in files)
      {
        final data:Bytes = File.getBytes(Path.join([source, relative]));
        final entry:haxe.zip.Entry = {
          fileName: relative,
          fileSize: data.length,
          fileTime: Date.now(),
          compressed: false,
          dataSize: data.length,
          data: data,
          crc32: haxe.crypto.Crc32.make(data)
        };
        writer.writeEntryHeader(entry);
        output.writeFullBytes(data, 0, data.length);
        entry.data = null;
      }
      writer.writeCDR();
      output.close();
      return target;
    }
    catch (_:Dynamic)
    {
      deleteQuietly(target);
      return null;
    }
  }

  public static function formatBytes(value:Float):String
  {
    if (value >= 1024 * 1024 * 1024) return '${Math.round(value / (1024 * 1024 * 1024) * 10) / 10} GB';
    if (value >= 1024 * 1024) return '${Math.round(value / (1024 * 1024) * 10) / 10} MB';
    return '${Math.round(value / 1024)} KB';
  }
}
#end
