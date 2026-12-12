package funkin.util;

import lime.system.System;
#if (lime_opengl || lime_opengles)
import lime.graphics.opengl.GL;
import lime.graphics.opengl.GLQuery;
#end

/**
 * Device, processor and graphics information for the System debug display:
 * the device and processor names, the GPU name, how long the GPU takes to draw a frame and how much texture memory the game uses.
 */
#if cpp
@:cppFileCode('
#if defined(HX_WINDOWS)
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#pragma comment(lib, "advapi32.lib")
#elif defined(HX_MACOS) || defined(IPHONE) || defined(APPLETV)
#include <sys/types.h>
#include <sys/sysctl.h>
#endif

static ::String ms_sysctl_string(::String name)
{
#if defined(HX_MACOS) || defined(IPHONE) || defined(APPLETV)
	char buffer[256] = {0};
	size_t size = sizeof(buffer) - 1;
	if (sysctlbyname(name.utf8_str(), buffer, &size, NULL, 0) == 0) return ::String(buffer);
#endif
	return ::String("");
}

static int ms_sysctl_int(::String name)
{
#if defined(HX_MACOS) || defined(IPHONE) || defined(APPLETV)
	int value = 0;
	size_t size = sizeof(value);
	if (sysctlbyname(name.utf8_str(), &value, &size, NULL, 0) == 0) return value;
#endif
	return 0;
}

static ::String ms_windows_cpu()
{
#if defined(HX_WINDOWS)
	char buffer[256] = {0};
	DWORD size = sizeof(buffer);
	if (RegGetValueA(HKEY_LOCAL_MACHINE, "HARDWARE\\\\DESCRIPTION\\\\System\\\\CentralProcessor\\\\0", "ProcessorNameString", RRF_RT_REG_SZ, NULL, buffer, &size) == ERROR_SUCCESS) return ::String(buffer);
#endif
	return ::String("");
}
')
#end
class SystemStats
{
  static final GPU_BUSY_FILES:Array<String> = [
    '/sys/class/kgsl/kgsl-3d0/gpu_busy_percentage',
    '/sys/class/kgsl/kgsl-3d0/gpubusy',
    '/sys/kernel/gpu/gpu_busy',
    '/sys/class/misc/mali0/device/utilization',
    '/sys/devices/platform/mali.0/utilization',
    '/sys/class/drm/card0/device/gpu_busy_percent',
    '/sys/class/drm/card1/device/gpu_busy_percent'
  ];

  static var deviceCache:Null<String> = null;
  static var cpuCache:Null<String> = null;
  static var coresCache:Int = -1;
  static var busyFile:Null<String> = null;
  static var busyChecked:Bool = false;
  static var gpuCache:Null<String> = null;
  static var apiCache:Null<String> = null;
  static var preparing:Bool = false;

  /**
   * Whether the device, processor and core count have been read.
   */
  public static var ready(get, never):Bool;

  static function get_ready():Bool
  {
    return deviceCache != null && cpuCache != null && coresCache >= 0;
  }

  /**
   * Reads the device, processor and core count in the background, since some of them start a process.
   */
  public static function prepare():Void
  {
    if (ready || preparing) return;
    preparing = true;
    cpuInfo();
    #if target.threaded
    sys.thread.Thread.create(() ->
    {
      deviceName();
      cpuName();
      cpuCores();
      preparing = false;
    });
    #else
    deviceName();
    cpuName();
    cpuCores();
    preparing = false;
    #end
  }

  /**
   * The device name, such as "Samsung SM-S918B" or "MacBookPro18,3", or the computer name on desktops.
   */
  public static function deviceName():String
  {
    if (deviceCache != null) return deviceCache;
    var vendor:String = clean(System.deviceVendor);
    var model:String = clean(System.deviceModel);
    #if (mac || ios)
    if (model.length == 0) model = clean(sysctlString('hw.model'));
    if (model.length == 0) model = clean(sysctlString('hw.machine'));
    #end
    if (model.length > 0 && vendor.length > 0 && model.toLowerCase().indexOf(vendor.toLowerCase()) != 0) model = '$vendor $model';
    if (model.length == 0) model = vendor;
    if (model.length == 0) model = hostName();
    deviceCache = model.length > 0 ? model : 'Unknown device';
    return deviceCache;
  }

  /**
   * The operating system and its version.
   */
  public static function osName():String
  {
    final label:String = clean(System.platformLabel);
    return label.length > 0 ? label : '${clean(System.platformName)} ${clean(System.platformVersion)}'.trim();
  }

  /**
   * The processor name, such as "AMD Ryzen 7 5800X" or "Qualcomm SM8550".
   */
  public static function cpuName():String
  {
    if (cpuCache != null) return cpuCache;
    var name:String = '';
    #if android
    final manufacturer:String = property('ro.soc.manufacturer');
    final soc:String = property('ro.soc.model');
    if (soc.length > 0) name = (manufacturer.length > 0 && soc.toLowerCase().indexOf(manufacturer.toLowerCase()) < 0) ? '$manufacturer $soc' : soc;
    if (name.length == 0) name = cpuInfoField('Hardware');
    if (name.length == 0) name = property('ro.board.platform');
    if (name.length == 0) name = property('ro.hardware');
    #elseif linux
    name = cpuInfoField('model name');
    if (name.length == 0) name = cpuInfoField('Hardware');
    #elseif windows
    name = cpuInfo().name;
    if (name.length == 0) name = untyped __cpp__('ms_windows_cpu()');
    if (name.length == 0) name = Sys.getEnv('PROCESSOR_IDENTIFIER') ?? '';
    #elseif (ios || mac)
    name = extension.macro.apple.Hardware.chipName();
    #end
    name = ~/\s+/g.replace(clean(name), ' ');
    name = ~/\((R|TM)\)/gi.replace(name, '');
    name = ~/ CPU @ .*$/.replace(name, '');
    cpuCache = name.length > 0 ? name.trim() : 'Unknown processor';
    return cpuCache;
  }

  /**
   * The number of logical processor cores, or 0 when unknown.
   */
  public static function cpuCores():Int
  {
    if (coresCache >= 0) return coresCache;
    var cores:Int = 0;
    #if (android || linux)
    final info:String = readFile('/proc/cpuinfo');
    for (line in info.split('\n')) if (StringTools.startsWith(line, 'processor')) cores++;
    if (cores == 0)
    {
      final present:String = readFile('/sys/devices/system/cpu/present').trim();
      final range:Array<String> = present.split('-');
      if (range.length == 2) cores = Std.parseInt(range[1]) + 1;
    }
    #elseif windows
    cores = cpuInfo().cores;
    if (cores <= 0) cores = Std.parseInt(Sys.getEnv('NUMBER_OF_PROCESSORS') ?? '0') ?? 0;
    #elseif (mac || ios)
    cores = untyped __cpp__('ms_sysctl_int({0})', 'hw.logicalcpu');
    #end
    coresCache = cores;
    return cores;
  }

  static var cpuInfoCache:Null<lime.system.CPUInfo> = null;

  /**
   * Processor details from Lime: cores, memory, SIMD features and, on Windows and Mac, the processor name.
   */
  public static function cpuInfo():lime.system.CPUInfo
  {
    if (cpuInfoCache == null)
    {
      try
      {
        cpuInfoCache = System.getCPUInfo();
      }
      catch (e:Dynamic)
      {
        cpuInfoCache = new lime.system.CPUInfo();
      }
    }
    return cpuInfoCache;
  }

  /**
   * System memory as text, such as "8 GB", or an empty string when unknown.
   */
  public static function memoryLabel():String
  {
    final megabytes:Int = cpuInfo().ram;
    if (megabytes <= 0) return '';
    return megabytes >= 1024 ? '${Math.round(megabytes / 1024)} GB' : '$megabytes MB';
  }

  /**
   * The cores as text, such as "8 cores" or "6 cores (2P + 4E)" on Apple chips.
   */
  public static function coresLabel():String
  {
    #if (ios || mac)
    return extension.macro.apple.Hardware.coresLabel();
    #else
    final cores:Int = cpuCores();
    return cores > 0 ? '$cores cores' : '';
    #end
  }

  static var lastCpuTicks:Float = -1;
  static var lastCpuTime:Float = -1;
  static var cpuUsageCache:Float = -1;

  /**
   * How much of the whole processor the game uses, 0 to 100, or -1 when unknown.
   */
  public static function cpuUsage():Float
  {
    #if (ios || mac)
    return extension.macro.apple.Hardware.cpuUsage();
    #elseif (linux || android)
    final stat:String = readFile('/proc/self/stat');
    final close:Int = stat.lastIndexOf(')');
    if (close < 0) return cpuUsageCache;
    final fields:Array<String> = stat.substr(close + 2).split(' ');
    if (fields.length < 13) return cpuUsageCache;
    final ticks:Float = Std.parseFloat(fields[11]) + Std.parseFloat(fields[12]);
    final now:Float = haxe.Timer.stamp();
    if (lastCpuTime >= 0 && now - lastCpuTime >= 0.25)
    {
      final cores:Int = Std.int(Math.max(1, cpuCores()));
      cpuUsageCache = Math.max(0, Math.min(100, (ticks - lastCpuTicks) / 100 / (now - lastCpuTime) / cores * 100));
      lastCpuTicks = ticks;
      lastCpuTime = now;
    }
    else if (lastCpuTime < 0)
    {
      lastCpuTicks = ticks;
      lastCpuTime = now;
    }
    return cpuUsageCache;
    #else
    return -1;
    #end
  }

  /**
   * The GPU name from the graphics driver.
   */
  public static function gpuName():String
  {
    if (gpuCache != null) return gpuCache;
    #if (lime_opengl || lime_opengles)
    if (GL.context == null) return 'Unknown GPU';
    final renderer:String = clean(GL.getString(GL.RENDERER));
    gpuCache = renderer.length > 0 ? renderer : clean(GL.getString(GL.VENDOR));
    return gpuCache;
    #elseif lime_bgfx
    return lime.graphics.bgfx.BGFX.getRendererName(lime.graphics.bgfx.BGFX.getRendererType());
    #else
    return 'Unknown GPU';
    #end
  }

  /**
   * The graphics API and its version, such as "OpenGL ES 3.2".
   */
  public static function graphicsApi():String
  {
    if (apiCache != null) return apiCache;
    #if (lime_opengl || lime_opengles)
    if (GL.context == null) return '';
    final version:String = clean(GL.getString(GL.VERSION));
    final match:EReg = ~/^(OpenGL ES [0-9.]+|[0-9]+\.[0-9]+)/;
    apiCache = match.match(version) ? (StringTools.startsWith(match.matched(1), 'OpenGL') ? match.matched(1) : 'OpenGL ${match.matched(1)}') : version;
    return apiCache;
    #elseif lime_bgfx
    return 'bgfx';
    #else
    return '';
    #end
  }

  /**
   * Memory used by the game's textures and render targets on the GPU, in bytes.
   */
  public static function textureMemory():Float
  {
    #if lime_bgfx
    final stats = lime.graphics.bgfx.BGFX.getStats();
    if (stats != null && stats.textureMemoryUsed > 0) return stats.textureMemoryUsed + Math.max(0, stats.rtMemoryUsed);
    #end
    final context = FlxG.stage?.context3D;
    return context == null ? 0 : context.totalGPUMemory;
  }

  /**
   * How busy the whole GPU is, 0 to 100, from the driver, or -1 when the system does not share it.
   */
  public static function gpuBusy():Float
  {
    #if mac
    return extension.macro.apple.Hardware.gpuUtilization();
    #elseif (android || linux)
    if (!busyChecked)
    {
      busyChecked = true;
      for (path in GPU_BUSY_FILES)
      {
        if (parseBusy(path, readFile(path)) >= 0)
        {
          busyFile = path;
          break;
        }
      }
    }
    final path:Null<String> = busyFile;
    if (path == null) return -1;
    final value:Float = parseBusy(path, readFile(path));
    if (value < 0) busyFile = null;
    return value;
    #else
    return -1;
    #end
  }

  static function parseBusy(path:String, text:String):Float
  {
    final content:String = text.trim();
    if (content.length == 0) return -1;
    if (StringTools.endsWith(path, 'gpubusy'))
    {
      final parts:Array<String> = ~/\s+/g.split(content);
      if (parts.length < 2) return -1;
      final busy:Float = Std.parseFloat(parts[0]);
      final total:Float = Std.parseFloat(parts[1]);
      if (Math.isNaN(busy) || Math.isNaN(total)) return -1;
      return total <= 0 ? 0 : Math.min(100, busy / total * 100);
    }
    final value:Float = Std.parseFloat(~/[^0-9.]/g.replace(content.split(' ')[0], ''));
    return Math.isNaN(value) ? -1 : Math.max(0, Math.min(100, value));
  }

  /**
   * Milliseconds the GPU spent drawing the last frames, or -1 when the driver cannot time it.
   */
  public static var gpuFrameTime(get, never):Float;

  static function get_gpuFrameTime():Float
  {
    GpuTimer.poll();
    return GpuTimer.milliseconds;
  }

  /**
   * Starts or stops timing the GPU. Timing costs a little, so the System display turns it on only while it is shown.
   */
  public static function setGpuTiming(enabled:Bool):Void
  {
    GpuTimer.setEnabled(enabled);
  }

  static function hostName():String
  {
    #if windows
    return Sys.getEnv('COMPUTERNAME') ?? '';
    #elseif (linux || android)
    return readFile('/proc/sys/kernel/hostname').trim();
    #else
    return '';
    #end
  }

  static function cpuInfoField(field:String):String
  {
    for (line in readFile('/proc/cpuinfo').split('\n'))
    {
      final colon:Int = line.indexOf(':');
      if (colon < 0) continue;
      if (line.substr(0, colon).trim().toLowerCase() == field.toLowerCase()) return line.substr(colon + 1).trim();
    }
    return '';
  }

  #if android
  static function property(name:String):String
  {
    try
    {
      final process = new sys.io.Process('/system/bin/getprop', [name]);
      final value:String = process.stdout.readAll().toString().trim();
      process.close();
      return value;
    }
    catch (e:Dynamic)
    {
      return '';
    }
  }
  #end

  static function sysctlString(name:String):String
  {
    #if (mac || ios)
    return untyped __cpp__('ms_sysctl_string({0})', name);
    #else
    return '';
    #end
  }

  static function readFile(path:String):String
  {
    #if sys
    try
    {
      return sys.io.File.getContent(path);
    }
    catch (e:Dynamic)
    {
      return '';
    }
    #else
    return '';
    #end
  }

  static inline function clean(value:Null<String>):String
  {
    return value == null || value == 'null' ? '' : StringTools.trim(value);
  }
}

/**
 * Times the GPU work of each frame with timer queries, around OpenFL's render.
 */
private class GpuTimer
{
  public static var milliseconds(default, null):Float = -1;

  static inline final POOL:Int = 4;

  static var enabled:Bool = false;
  static var supported:Null<Bool> = null;
  #if (lime_opengl || lime_opengles)
  static var queries:Array<GLQuery> = [];
  #end
  static var pending:Array<Bool> = [];
  static var next:Int = 0;
  static var active:Int = -1;

  public static function setEnabled(value:Bool):Void
  {
    #if (lime_opengl || lime_opengles)
    if (value == enabled) return;
    final window = lime.app.Application.current?.window;
    if (window == null) return;
    enabled = value;
    if (value)
    {
      window.onRender.add(begin, false, 1000);
      window.onRender.add(end, false, -1000);
      window.onRenderContextLost.add(reset);
    }
    else
    {
      window.onRender.remove(begin);
      window.onRender.remove(end);
      window.onRenderContextLost.remove(reset);
      release();
      milliseconds = -1;
    }
    #elseif lime_bgfx
    enabled = value;
    #end
  }

  #if (lime_opengl || lime_opengles)
  static function isSupported():Bool
  {
    if (supported != null) return supported;
    var result:Bool = false;
    try
    {
      if (GL.context != null)
      {
        if (GL.type == OPENGL) result = GL.version >= 3.3 || hasExtension('GL_ARB_timer_query');
        else if (GL.type == OPENGLES) result = GL.version >= 3 && hasExtension('GL_EXT_disjoint_timer_query');
      }
    }
    catch (e:Dynamic)
    {
      result = false;
    }
    supported = result;
    return result;
  }

  static function hasExtension(name:String):Bool
  {
    final list:Null<String> = GL.getString(GL.EXTENSIONS);
    return list != null && list.indexOf(name) >= 0;
  }

  static function begin(_):Void
  {
    if (!enabled || !isSupported()) return;
    collect();
    if (queries.length == 0)
    {
      for (_ in 0...POOL)
      {
        queries.push(GL.createQuery());
        pending.push(false);
      }
    }
    if (pending[next]) return;
    GL.beginQuery(TIME_ELAPSED, queries[next]);
    active = next;
  }

  static function end(_):Void
  {
    if (active < 0) return;
    GL.endQuery(TIME_ELAPSED);
    pending[active] = true;
    active = -1;
    next = (next + 1) % POOL;
  }

  static function collect():Void
  {
    for (i in 0...queries.length)
    {
      if (!pending[i]) continue;
      if (GL.getQueryObjectui(queries[i], GL.QUERY_RESULT_AVAILABLE) == 0) continue;
      final nanoseconds:Float = GL.getQueryObjectui(queries[i], GL.QUERY_RESULT);
      pending[i] = false;
      final value:Float = nanoseconds / 1000000;
      if (value <= 0 || value > 1000) continue;
      milliseconds = milliseconds < 0 ? value : milliseconds + (value - milliseconds) * 0.1;
    }
  }

  static function release():Void
  {
    if (active >= 0)
    {
      GL.endQuery(TIME_ELAPSED);
      active = -1;
    }
    for (query in queries) GL.deleteQuery(query);
    reset();
  }

  static function reset():Void
  {
    queries = [];
    pending = [];
    next = 0;
    active = -1;
    supported = null;
  }

  static inline final TIME_ELAPSED:Int = 0x88BF;
  #end

  public static function poll():Void
  {
    #if lime_bgfx
    if (!enabled) return;
    final stats = lime.graphics.bgfx.BGFX.getStats();
    if (stats == null || stats.gpuTimerFreq <= 0) return;
    final value:Float = (stats.gpuTimeEnd - stats.gpuTimeBegin) * 1000 / stats.gpuTimerFreq;
    if (value <= 0 || value > 1000) return;
    milliseconds = milliseconds < 0 ? value : milliseconds + (value - milliseconds) * 0.1;
    #end
  }
}
