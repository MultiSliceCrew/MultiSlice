package funkin.save;

import flixel.util.FlxSave;
import flixel.util.FlxSignal.FlxTypedSignal;
import haxe.Timer;

typedef AutoSaveBackup =
{
  slot:Int,
  time:Float,
  path:String,
  size:Int
}

@:access(funkin.save.Save)
class AutoSave
{
  public static final INTERVALS:Array<Int> = [0, 1, 2, 5, 10];

  public static final onSaved = new FlxTypedSignal<(reason:String, written:Bool) -> Void>();

  public static var intervalMinutes(get, set):Int;
  public static var showIndicator(get, set):Bool;
  public static var backupCount(get, set):Int;
  public static var backupIntervalMinutes:Float = 20;

  public static var lastSaveTime(default, null):Float = 0;
  public static var lastReason(default, null):String = '';
  public static var saveCount(default, null):Int = 0;
  public static var skippedCount(default, null):Int = 0;
  public static var pendingReason(default, null):Null<String> = null;
  public static var initialized(default, null):Bool = false;

  static var settings:Null<FlxSave> = null;
  static var lastSignature:Int = 0;
  static var lastCheck:Float = 0;
  static var lastBackup:Float = 0;
  static var indicator:Null<openfl.text.TextField> = null;
  static var indicatorTime:Float = 0;

  public static function init():Void
  {
    if (initialized) return;
    initialized = true;
    lastCheck = Timer.stamp();
    lastBackup = Timer.stamp();
    lastSignature = signature();

    FlxG.signals.postUpdate.add(update);
    FlxG.signals.preStateSwitch.add(() -> request('state switch'));
    FlxG.signals.focusLost.add(() -> saveNow('focus lost'));
    lime.app.Application.current.onExit.add(_ -> saveNow('exit', true));
    lime.system.Lifecycle.onTerminate.add(() -> saveNow('terminate', true));
    lime.system.Lifecycle.onLowMemory.add(() -> saveNow('low memory'));
  }

  public static function request(reason:String):Void
  {
    pendingReason = reason;
  }

  public static function saveNow(reason:String = 'manual', force:Bool = false):Bool
  {
    pendingReason = null;
    lastCheck = Timer.stamp();
    final current:Int = signature();
    if (!force && current == lastSignature)
    {
      skippedCount++;
      onSaved.dispatch(reason, false);
      return false;
    }
    try
    {
      Save.system.flush();
    }
    catch (e:Dynamic)
    {
      return false;
    }
    lastSignature = current;
    lastSaveTime = Date.now().getTime();
    lastReason = reason;
    saveCount++;
    if (backupCount > 0 && Timer.stamp() - lastBackup >= backupIntervalMinutes * 60) writeBackup();
    if (showIndicator) flashIndicator();
    onSaved.dispatch(reason, true);
    return true;
  }

  public static function canSaveNow():Bool
  {
    final state = FlxG.state;
    if (state == null) return false;
    if (Std.isOfType(state, funkin.play.PlayState) && state.subState == null) return false;
    if (funkin.ui.transition.Transition.isTransitionActive()) return false;
    return true;
  }

  static function update():Void
  {
    updateIndicator();
    final interval:Int = intervalMinutes;
    if (pendingReason == null && interval > 0 && Timer.stamp() - lastCheck >= interval * 60) pendingReason = 'timer';
    if (pendingReason != null && canSaveNow()) saveNow(pendingReason);
  }

  static function signature():Int
  {
    try
    {
      final serializer = new haxe.Serializer();
      serializer.useCache = true;
      serializer.serialize(FlxG.save.data);
      return haxe.crypto.Crc32.make(haxe.io.Bytes.ofString(serializer.toString()));
    }
    catch (_:Dynamic)
    {
      return 0;
    }
  }

  public static function backupFolder():String
  {
    #if sys
    return haxe.io.Path.join([lime.system.System.applicationStorageDirectory, 'backups']);
    #else
    return '';
    #end
  }

  public static function writeBackup():Bool
  {
    #if sys
    lastBackup = Timer.stamp();
    if (Save._instance == null) return false;
    try
    {
      final folder:String = backupFolder();
      if (!sys.FileSystem.exists(folder)) sys.FileSystem.createDirectory(folder);
      final backups = listBackups();
      var slot:Int = 0;
      if (backups.length >= backupCount)
      {
        var oldest = backups[0];
        for (backup in backups)
          if (backup.time < oldest.time) oldest = backup;
        slot = oldest.slot;
      }
      else
      {
        final used:Array<Int> = [for (backup in backups) backup.slot];
        while (used.contains(slot))
          slot++;
      }
      return lime.system.AtomicFile.saveContent(backupPath(slot), Save._instance.exportMultiSliceSave(), false);
    }
    catch (_:Dynamic)
    {
      return false;
    }
    #else
    return false;
    #end
  }

  public static function listBackups():Array<AutoSaveBackup>
  {
    final result:Array<AutoSaveBackup> = [];
    #if sys
    final folder:String = backupFolder();
    if (!sys.FileSystem.exists(folder)) return result;
    final pattern = ~/^autosave-([0-9]+)\.save$/;
    for (file in sys.FileSystem.readDirectory(folder))
    {
      if (!pattern.match(file)) continue;
      final path:String = haxe.io.Path.join([folder, file]);
      try
      {
        final stat = sys.FileSystem.stat(path);
        result.push({
          slot: Std.parseInt(pattern.matched(1)) ?? 0,
          time: stat.mtime.getTime(),
          path: path,
          size: Std.int(stat.size)
        });
      }
      catch (_:Dynamic) {}
    }
    result.sort((a, b) -> a.time > b.time ? -1 : (a.time < b.time ? 1 : 0));
    #end
    return result;
  }

  public static function restoreBackup(index:Int):Bool
  {
    #if sys
    final backups = listBackups();
    if (index < 0 || index >= backups.length) return false;
    final content:Null<String> = lime.system.AtomicFile.getContent(backups[index].path);
    final data:Null<Dynamic> = Save.parseMultiSliceSave(content);
    if (data == null) return false;
    Save.applyLoadedData(data);
    lastSignature = signature();
    return true;
    #else
    return false;
    #end
  }

  static inline function backupPath(slot:Int):String
  {
    return haxe.io.Path.join([backupFolder(), 'autosave-$slot.save']);
  }

  static function flashIndicator():Void
  {
    final stage = openfl.Lib.current.stage;
    if (stage == null) return;
    if (indicator == null)
    {
      final field = new openfl.text.TextField();
      field.selectable = false;
      field.mouseEnabled = false;
      field.autoSize = openfl.text.TextFieldAutoSize.RIGHT;
      field.defaultTextFormat = new openfl.text.TextFormat('_sans', 14, 0xFFFFFF, true);
      field.text = 'Saved';
      field.filters = [new openfl.filters.GlowFilter(0x000000, 0.8, 3, 3, 4)];
      indicator = field;
    }
    final field = indicator;
    if (field == null) return;
    if (field.parent == null) stage.addChild(field);
    field.x = stage.stageWidth - field.width - 12;
    field.y = stage.stageHeight - field.height - 10;
    field.alpha = 1;
    indicatorTime = 1.6;
  }

  static function updateIndicator():Void
  {
    final field = indicator;
    if (field == null || field.parent == null) return;
    indicatorTime -= FlxG.elapsed;
    if (indicatorTime <= 0)
    {
      field.parent.removeChild(field);
      return;
    }
    field.alpha = Math.min(1, indicatorTime / 0.5);
  }

  static function store():FlxSave
  {
    if (settings != null) return settings;
    final result:FlxSave = new FlxSave();
    result.bind('autosave', 'MultiSlice');
    settings = result;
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

  static function get_intervalMinutes():Int
    return read('interval', 2);

  static function set_intervalMinutes(value:Int):Int
  {
    write('interval', value < 0 ? 0 : value);
    lastCheck = Timer.stamp();
    return value;
  }

  static function get_showIndicator():Bool
    return read('indicator', false);

  static function set_showIndicator(value:Bool):Bool
  {
    write('indicator', value);
    return value;
  }

  static function get_backupCount():Int
    return read('backups', 3);

  static function set_backupCount(value:Int):Int
  {
    write('backups', value < 0 ? 0 : value);
    return value;
  }
}
