package funkin.memory;

import flixel.FlxG;
import flixel.graphics.FlxGraphic;
import flixel.util.FlxSignal.FlxTypedSignal;
import funkin.assets.FunkinBitmapFrontend;
import funkin.util.MemoryUtil;

enum abstract MemoryPressure(Int) from Int to Int
{
  var NORMAL = 0;
  var ELEVATED = 1;
  var HIGH = 2;
  var CRITICAL = 3;

  public function toString():String
  {
    return switch (this)
    {
      case 1: 'ELEVATED';
      case 2: 'HIGH';
      case 3: 'CRITICAL';
      default: 'NORMAL';
    }
  }
}

typedef TextureEntry =
{
  var key:String;
  var bytes:Int;
  var width:Int;
  var height:Int;
  var useCount:Int;
  var gpuOnly:Bool;
}

typedef TextureReport =
{
  var count:Int;
  var bytes:Float;
  var unused:Int;
  var unusedBytes:Float;
  var largest:Array<TextureEntry>;
}

typedef StateMemoryRecord =
{
  var state:String;
  var visits:Int;
  var firstUsed:Float;
  var lastUsed:Float;
  var firstTextures:Int;
  var lastTextures:Int;
}

class MemoryManager
{
  public static final onPressureChange:FlxTypedSignal<MemoryPressure->Void> = new FlxTypedSignal<MemoryPressure->Void>();

  public static final onTrim:FlxTypedSignal<(Bool, Float) -> Void> = new FlxTypedSignal<(Bool, Float) -> Void>();

  public static final onLeakSuspected:FlxTypedSignal<(String, Float) -> Void> = new FlxTypedSignal<(String, Float) -> Void>();

  public static var enabled:Bool = true;

  public static var autoTrim:Bool = true;

  public static var trimOnBackground:Bool = true;

  public static var checkInterval:Float = 2;

  public static var trimCooldown:Float = 10;

  public static var leakThreshold:Float = 64 * 1024 * 1024;

  public static var budget(get, set):Float;

  public static var pressure(default, null):MemoryPressure = NORMAL;

  public static var used(default, null):Float = 0;

  public static var peak(default, null):Float = 0;

  public static var usage(get, never):Float;

  public static var trims(default, null):Int = 0;

  public static var lastTrimFreed(default, null):Float = 0;

  public static var textures(default, null):TextureReport = emptyReport();

  public static final history:Map<String, StateMemoryRecord> = [];

  static var initialized:Bool = false;

  static var budgetOverride:Float = -1;

  static var detectedBudget:Float = -1;

  static var timer:Float = 0;

  static var cooldown:Float = 0;

  static var systemLow:Bool = false;

  static var systemCheck:Int = 0;

  public static function init():Void
  {
    if (initialized) return;
    initialized = true;
    detectedBudget = detectBudget();
    FlxG.signals.postUpdate.add(update);
    FlxG.signals.postStateSwitch.add(recordState);
    lime.system.Lifecycle.onLowMemory.add(onSystemLowMemory);
    lime.system.Lifecycle.onBackground.add(onBackground);
    sample();
  }

  static function get_budget():Float
  {
    return budgetOverride > 0 ? budgetOverride : detectedBudget;
  }

  static function set_budget(value:Float):Float
  {
    budgetOverride = value;
    return get_budget();
  }

  static function get_usage():Float
  {
    final b:Float = budget;
    return b > 0 ? used / b : 0;
  }

  public static function measure():Float
  {
    if (MemoryUtil.supportsTaskMem())
    {
      final task:Float = MemoryUtil.getTaskMemory();
      if (task > 0) return task;
    }
    return MemoryUtil.getGCMemory();
  }

  static function detectBudget():Float
  {
    #if android
    try
    {
      final info = androidmanager.os.Device.getMemoryInfo();
      if (info != null && info.total > 0)
      {
        final share:Float = androidmanager.os.Device.lowRamDevice ? 0.3 : 0.45;
        return Math.max(256 * 1024 * 1024, info.total * share);
      }
    }
    catch (e:Dynamic) {}
    return 1536 * 1024 * 1024;
    #elseif ios
    return 1536 * 1024 * 1024;
    #elseif web
    return 1024 * 1024 * 1024;
    #else
    return 4096.0 * 1024 * 1024;
    #end
  }

  static function update():Void
  {
    if (!enabled) return;
    final elapsed:Float = FlxG.elapsed;
    if (cooldown > 0) cooldown -= elapsed;
    timer += elapsed;
    if (timer < checkInterval) return;
    timer = 0;
    sample();
  }

  public static function sample():Void
  {
    used = measure();
    if (used > peak) peak = used;
    #if android
    systemCheck++;
    if (systemCheck >= 3)
    {
      systemCheck = 0;
      try
      {
        final info = androidmanager.os.Device.getMemoryInfo();
        systemLow = info != null && info.lowMemory;
      }
      catch (e:Dynamic)
      {
        systemLow = false;
      }
    }
    #end
    textures = scanTextures(8);
    setPressure(evaluate());
  }

  static function evaluate():MemoryPressure
  {
    if (systemLow) return CRITICAL;
    final u:Float = usage;
    if (u >= 0.95) return CRITICAL;
    if (u >= 0.85) return HIGH;
    if (u >= 0.7) return ELEVATED;
    return NORMAL;
  }

  static function setPressure(value:MemoryPressure):Void
  {
    if (value != pressure)
    {
      pressure = value;
      onPressureChange.dispatch(value);
    }
    if (autoTrim && cooldown <= 0 && (value : Int) >= (HIGH : Int)) trim((value : Int) >= (CRITICAL : Int));
  }

  public static function trim(aggressive:Bool = false):Float
  {
    final before:Float = measure();
    if (aggressive) FunkinBitmapFrontend.instance.clearUnused();
    #if (cpp || hl || (js && html5))
    MemoryUtil.collect(true);
    #end
    #if cpp
    if (aggressive) MemoryUtil.compact();
    #end
    final after:Float = measure();
    lastTrimFreed = Math.max(0, before - after);
    trims++;
    cooldown = trimCooldown;
    used = after;
    textures = scanTextures(8);
    onTrim.dispatch(aggressive, lastTrimFreed);
    return lastTrimFreed;
  }

  static function onSystemLowMemory():Void
  {
    systemLow = true;
    cooldown = 0;
    trim(true);
    setPressure(CRITICAL);
  }

  static function onBackground():Void
  {
    if (!enabled || !trimOnBackground) return;
    cooldown = 0;
    trim(true);
  }

  static function emptyReport():TextureReport
  {
    return {count: 0, bytes: 0, unused: 0, unusedBytes: 0, largest: []};
  }

  public static function graphicBytes(graphic:Null<FlxGraphic>):Int
  {
    if (graphic == null || graphic.bitmap == null) return 0;
    return graphic.bitmap.memorySize;
  }

  public static function scanTextures(limit:Int = 10):TextureReport
  {
    final report:TextureReport = emptyReport();
    final entries:Array<TextureEntry> = [];
    try
    {
      final cache = FunkinBitmapFrontend.instance.stagedFlxGraphic;
      for (key in cache.keys())
      {
        final graphic:Null<FlxGraphic> = cache.get(key, false);
        if (graphic == null || graphic.bitmap == null) continue;
        final bytes:Int = graphicBytes(graphic);
        report.count++;
        report.bytes += bytes;
        if (graphic.useCount <= 0 && !graphic.persist)
        {
          report.unused++;
          report.unusedBytes += bytes;
        }
        entries.push({
          key: key,
          bytes: bytes,
          width: graphic.bitmap.width,
          height: graphic.bitmap.height,
          useCount: graphic.useCount,
          gpuOnly: graphic.bitmap.image == null || !graphic.bitmap.readable
        });
      }
    }
    catch (e:Dynamic) {}
    entries.sort((a, b) -> b.bytes - a.bytes);
    report.largest = entries.slice(0, limit);
    return report;
  }

  static function recordState():Void
  {
    if (!enabled || FlxG.state == null) return;
    final name:String = Type.getClassName(Type.getClass(FlxG.state)) ?? 'unknown';
    final now:Float = measure();
    final scan:TextureReport = scanTextures(0);
    final record:Null<StateMemoryRecord> = history.get(name);
    if (record == null)
    {
      history.set(name, {
        state: name,
        visits: 1,
        firstUsed: now,
        lastUsed: now,
        firstTextures: scan.count,
        lastTextures: scan.count
      });
      return;
    }
    record.visits++;
    record.lastUsed = now;
    record.lastTextures = scan.count;
    final growth:Float = record.lastUsed - record.firstUsed;
    if (record.visits >= 3 && growth >= leakThreshold) onLeakSuspected.dispatch(name, growth);
  }

  public static function leakCandidates():Array<StateMemoryRecord>
  {
    final out:Array<StateMemoryRecord> = [for (r in history) if (r.visits >= 2 && r.lastUsed - r.firstUsed >= leakThreshold) r];
    out.sort((a, b) -> Std.int((b.lastUsed - b.firstUsed) - (a.lastUsed - a.firstUsed)));
    return out;
  }

  public static function format(bytes:Float):String
  {
    if (bytes >= 1024 * 1024 * 1024) return '${Math.round(bytes / (1024 * 1024 * 1024) * 100) / 100}gb';
    if (bytes >= 1024 * 1024) return '${Math.round(bytes / (1024 * 1024) * 10) / 10}mb';
    if (bytes >= 1024) return '${Math.round(bytes / 1024)}kb';
    return '${Std.int(bytes)}b';
  }

  public static function summary():String
  {
    return 'MEM ${format(used)} / ${format(budget)} (${Math.round(usage * 100)}%) ${pressure.toString()} | TEX ${format(textures.bytes)} (${textures.count})';
  }

  public static function report():String
  {
    final scan:TextureReport = scanTextures(25);
    final lines:Array<String> = [];
    lines.push('MultiSlice memory report');
    lines.push('Used: ${format(used)}  Peak: ${format(peak)}  Budget: ${format(budget)}  Pressure: ${pressure.toString()}');
    lines.push('GC: ${format(MemoryUtil.getGCMemory())}  Trims: $trims  Last trim freed: ${format(lastTrimFreed)}');
    lines.push('');
    lines.push('Textures: ${scan.count} using ${format(scan.bytes)}, ${scan.unused} unused using ${format(scan.unusedBytes)}');
    for (entry in scan.largest)
    {
      lines.push('  ${format(entry.bytes)}  ${entry.width}x${entry.height}  uses ${entry.useCount}${entry.gpuOnly ? ' gpu' : ''}  ${entry.key}');
    }
    lines.push('');
    lines.push('States:');
    for (record in history)
    {
      lines.push('  ${record.state}  visits ${record.visits}  first ${format(record.firstUsed)}  last ${format(record.lastUsed)}  textures ${record.firstTextures} -> ${record.lastTextures}');
    }
    final leaks = leakCandidates();
    if (leaks.length > 0)
    {
      lines.push('');
      lines.push('Possible leaks:');
      for (record in leaks)
        lines.push('  ${record.state} grew ${format(record.lastUsed - record.firstUsed)} over ${record.visits} visits');
    }
    return lines.join('\n');
  }

  public static function saveReport():Null<String>
  {
    #if sys
    try
    {
      final dir:String = funkin.util.logging.CrashHandler.LOG_FOLDER;
      funkin.util.FileUtil.createDirIfNotExists(dir);
      final path:String = '$dir/memory-${funkin.util.DateUtil.generateTimestamp()}.txt';
      sys.io.File.saveContent(path, report());
      return path;
    }
    catch (e:Dynamic) {}
    #end
    return null;
  }

  public static function resetHistory():Void
  {
    history.clear();
    peak = used;
  }
}
