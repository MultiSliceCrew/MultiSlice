package funkin.ui.debug;

import flixel.util.FlxStringUtil;
import funkin.ui.debug.stats.FunkinStatsGraph;
#if FEATURE_MINIAUDIO
import funkin.ui.debug.stats.FunkinAudioGraph;
#end
import funkin.util.MemoryUtil;
import funkin.util.SystemStats;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.text.TextField;
import openfl.text.TextFormat;
import openfl.Lib;

/**
 * A debug overlay showing useful info.
 */
class FunkinDebugDisplay extends Sprite
{
  static final UPDATE_DELAY:Int = 100;
  static final INNER_RECT_DIFF:Int = 3;
  static final OUTER_RECT_DIMENSIONS:Array<Int> = [234, 201];
  static final OTHERS_OFFSET:Int = 8;
  static final BG_CORNER_WIDTH:Int = 20;
  static final SIMPLE_ENGINE_LINE_HEIGHT:Int = 16;

  /**
   * Indicates whether the debug display is in advanced mode.
   */
  public var isAdvanced(default, set):Bool = false;

  public var showAudio(default, set):Bool = false;

  static final AUDIO_LINES:Int = 6;

  /**
   * Shows the device, processor and GPU.
   */
  public var showSystem(default, set):Bool = false;

  static final SYSTEM_LINES:Int = 8;

  static final SYSTEM_LINE_LENGTH:Int = 44;

  /**
   * The opacity of the debug display's background.
   */
  public var backgroundOpacity(default, set):Float = 0.5;

  var deltaTimeout:Float;
  var times:Array<Float>;

  var timesHead:Int = 0;
  var color:Int;
  var fps:Int;
  var fpsPeak:Int;
  var gcMem:Float;
  var gcMemPeak:Float;
  var taskMem:Float;
  var taskMemPeak:Float;
  var background:Shape;
  var fpsGraph:FunkinStatsGraph;
  var gcMemGraph:FunkinStatsGraph;
  var taskMemGraph:FunkinStatsGraph;
  var infoDisplay:TextField;
  #if FEATURE_MINIAUDIO
  var audioGraph:Null<FunkinAudioGraph>;
  #end

  public function new(x:Float = 10, y:Float = 10, color:Int = 0x000000):Void
  {
    super();

    this.x = x;
    this.y = y;

    this.deltaTimeout = 0.0;
    this.times = [];
    this.color = color;

    this.fps = 0;
    this.fpsPeak = 0;
    this.gcMem = 0.0;
    this.gcMemPeak = 0.0;
    this.taskMem = 0.0;
    this.taskMemPeak = 0.0;

    this.backgroundOpacity = 0;
    this.isAdvanced = false;
  }

  function buildDebugDisplay(advanced:Bool):Void
  {
    removeChildren(0, numChildren);
    #if FEATURE_MINIAUDIO
    audioGraph = null;
    #end

    var bgWidthMultiplier:Float = advanced ? 1 : 0.75;

    if (MemoryUtil.supportsGCMem() || MemoryUtil.supportsTaskMem())
    {
      bgWidthMultiplier = 1;
    }

    var bgHeightMultiplier:Float = advanced ? 0.45 : 0.15;

    if (MemoryUtil.supportsGCMem() && MemoryUtil.supportsTaskMem())
    {
      bgHeightMultiplier = advanced ? 1 : 0.3;
    }
    else if (MemoryUtil.supportsGCMem() || MemoryUtil.supportsTaskMem())
    {
      bgHeightMultiplier = advanced ? 0.7 : 0.2;
    }

    var extraHeight:Float = advanced ? 0 : SIMPLE_ENGINE_LINE_HEIGHT;
    if (!advanced && showAudio)
    {
      #if FEATURE_MINIAUDIO
      extraHeight += FunkinAudioGraph.HEIGHT + OTHERS_OFFSET;
      #else
      extraHeight += SIMPLE_ENGINE_LINE_HEIGHT * (AUDIO_LINES + 0.5);
      #end
      bgWidthMultiplier = 1.25;
    }
    if (!advanced && showSystem)
    {
      extraHeight += SIMPLE_ENGINE_LINE_HEIGHT * (SYSTEM_LINES + 0.5);
      bgWidthMultiplier = 1.4;
    }

    background = new Shape();
    background.graphics.beginFill(0x3D3F41, 1);
    background.graphics.drawRoundRect(
      0,
      0,
      (OUTER_RECT_DIMENSIONS[0] * bgWidthMultiplier) + (INNER_RECT_DIFF * 2),
      (OUTER_RECT_DIMENSIONS[1] * bgHeightMultiplier) + extraHeight + (INNER_RECT_DIFF * 2),
      BG_CORNER_WIDTH
    );
    background.graphics.endFill();
    background.graphics.beginFill(0x2C2F30, 1);
    background.graphics.drawRoundRect(
      INNER_RECT_DIFF,
      INNER_RECT_DIFF,
      OUTER_RECT_DIMENSIONS[0] * bgWidthMultiplier,
      (OUTER_RECT_DIMENSIONS[1] * bgHeightMultiplier) + extraHeight,
      BG_CORNER_WIDTH - (INNER_RECT_DIFF * 2)
    );
    background.graphics.endFill();
    background.alpha = backgroundOpacity;
    addChild(background);

    if (advanced)
    {
      createAdvancedElements();
      updateAdvancedDisplay();
    }
    else
    {
      createSimpleElements();
      updateSimpleDisplay();
    }
  }

  function createAdvancedElements():Void
  {
    var graphsWidth:Int = OUTER_RECT_DIMENSIONS[0] + (INNER_RECT_DIFF * 2) - (OTHERS_OFFSET * 3);
    var graphsHeight:Int = 25;

    fpsGraph = new FunkinStatsGraph(OTHERS_OFFSET, OTHERS_OFFSET + 49, graphsWidth, graphsHeight, color);
    fpsGraph.textDisplay.y = -49;
    fpsGraph.minValue = 0;
    addChild(fpsGraph);

    if (MemoryUtil.supportsGCMem())
    {
      gcMemGraph = new FunkinStatsGraph(OTHERS_OFFSET, Math.floor(OTHERS_OFFSET + (fpsGraph.y + fpsGraph.axisHeight) + 22), graphsWidth, graphsHeight, color);
      gcMemGraph.minValue = 0;
      addChild(gcMemGraph);
    }

    if (MemoryUtil.supportsTaskMem())
    {
      taskMemGraph = new FunkinStatsGraph(
        OTHERS_OFFSET,
        Math.floor(OTHERS_OFFSET + (gcMemGraph.y + gcMemGraph.axisHeight) + 22),
        graphsWidth,
        graphsHeight,
        color
      );
      taskMemGraph.minValue = 0;
      addChild(taskMemGraph);
    }
  }

  function createSimpleElements():Void
  {
    infoDisplay = new TextField();
    infoDisplay.x = OTHERS_OFFSET;
    infoDisplay.y = OTHERS_OFFSET;
    infoDisplay.width = 500;
    infoDisplay.selectable = false;
    infoDisplay.mouseEnabled = false;
    infoDisplay.defaultTextFormat = new TextFormat('Monsterrat', 12, color, JUSTIFY);
    infoDisplay.antiAliasType = NORMAL;
    infoDisplay.multiline = true;
    infoDisplay.height = (showAudio || showSystem) ? 260 : 100;
    addChild(infoDisplay);
    #if FEATURE_MINIAUDIO
    if (showAudio)
    {
      infoDisplay.height = 100;
      var lines:Int = 2;
      if (MemoryUtil.supportsGCMem()) lines++;
      if (MemoryUtil.supportsTaskMem()) lines++;
      final graphWidth:Int = Std.int(OUTER_RECT_DIMENSIONS[0] * 1.25) - OTHERS_OFFSET * 2;
      audioGraph = new FunkinAudioGraph(OTHERS_OFFSET, OTHERS_OFFSET + lines * SIMPLE_ENGINE_LINE_HEIGHT + 4, graphWidth, color);
      addChild(audioGraph);
    }
    #end
  }

  override function __enterFrame(deltaTime:Float):Void
  {
    #if FEATURE_MINIAUDIO
    if (audioGraph != null) audioGraph.tick(deltaTime);
    #end
    var currentTime:Float = Lib.getTimer();

    times.push(currentTime);

    var cutoff:Float = currentTime - Constants.MS_PER_SEC;
    while (timesHead < times.length && times[timesHead] < cutoff)
    {
      timesHead++;
    }

    if (timesHead > 256 && timesHead * 2 > times.length)
    {
      times.splice(0, timesHead);
      timesHead = 0;
    }

    if (deltaTimeout < UPDATE_DELAY)
    {
      deltaTimeout += deltaTime;
      return;
    }

    fps = times.length - timesHead;

    if (fps > fpsPeak) fpsPeak = fps;

    if (MemoryUtil.supportsGCMem())
    {
      gcMem = MemoryUtil.getGCMemory();

      if (gcMem > gcMemPeak) gcMemPeak = gcMem;
    }

    if (MemoryUtil.supportsTaskMem())
    {
      taskMem = MemoryUtil.getTaskMemory();

      if (taskMem > taskMemPeak) taskMemPeak = taskMem;
    }

    if (isAdvanced)
    {
      updateAdvancedDisplay();
    }
    else
    {
      updateSimpleDisplay();
    }

    deltaTimeout = 0.0;
  }

  function updateAdvancedDisplay():Void
  {
    updateFPSGraph();
    updateGcMemGraph();
    updateTaskMemGraph();

    var info:Array<String> = [];
    info.push('FPS: $fps');
    info.push('AVG FPS: ${Math.floor(fpsGraph.average())}');
    info.push('1% LOW FPS: ${Math.floor(fpsGraph.lowest())}');
    fpsGraph.textDisplay.text = info.join('\n');

    if (gcMemGraph != null)
    {
      gcMemGraph.textDisplay.text = 'GC MEM: ${FlxStringUtil.formatBytes(gcMem).toLowerCase()} / ${FlxStringUtil.formatBytes(gcMemPeak).toLowerCase()}';
    }

    if (taskMemGraph != null)
    {
      taskMemGraph.textDisplay.text = 'TASK MEM: ${FlxStringUtil.formatBytes(taskMem).toLowerCase()} / ${FlxStringUtil.formatBytes(taskMemPeak).toLowerCase()}';
    }
  }

  static var cachedEngineLabel:Null<String> = null;

  static function engineLabel():String
  {
    if (cachedEngineLabel == null)
    {
      final version:Null<String> = lime.app.Application.current?.meta?.get('version');
      cachedEngineLabel = '${funkin.modding.MultiSlice.ENGINE_NAME} v${version ?? '0.0.1'}-develop';
    }
    return cachedEngineLabel;
  }

  function updateSimpleDisplay():Void
  {
    if (infoDisplay != null)
    {
      var info:Array<String> = [];

      info.push('FPS: $fps');

      if (MemoryUtil.supportsGCMem())
      {
        info.push('GC MEM: ${FlxStringUtil.formatBytes(gcMem).toLowerCase()} / ${FlxStringUtil.formatBytes(gcMemPeak).toLowerCase()}');
      }

      if (MemoryUtil.supportsTaskMem())
      {
        info.push('TASK MEM: ${FlxStringUtil.formatBytes(taskMem).toLowerCase()} / ${FlxStringUtil.formatBytes(taskMemPeak).toLowerCase()}');
      }

      info.push(engineLabel());

      if (showAudio #if FEATURE_MINIAUDIO && audioGraph == null #end)
      {
        info.push('');
        for (line in audioLines()) info.push(line);
      }

      if (showSystem)
      {
        info.push('');
        for (line in systemLines()) info.push(line.length > SYSTEM_LINE_LENGTH ? line.substr(0, SYSTEM_LINE_LENGTH - 3) + '...' : line);
      }

      infoDisplay.text = info.join('\n');
    }
  }

  function systemLines():Array<String>
  {
    final lines:Array<String> = [];
    if (!SystemStats.ready)
    {
      SystemStats.prepare();
      lines.push('DEVICE: reading...');
    }
    else
    {
      final memory:String = SystemStats.memoryLabel();
      lines.push('DEVICE: ${SystemStats.deviceName()}' + (memory.length > 0 ? ' ($memory)' : ''));
      lines.push('OS: ${SystemStats.osName()}');
      final cores:String = SystemStats.coresLabel();
      lines.push('CPU: ${SystemStats.cpuName()}' + (cores.length > 0 ? ' ($cores)' : ''));
      final usage:Float = SystemStats.cpuUsage();
      if (usage >= 0) lines.push('CPU USE: ${Math.round(usage)}%');
    }
    lines.push('GPU: ${SystemStats.gpuName()}');
    final api:String = SystemStats.graphicsApi();
    if (api.length > 0) lines.push('API: $api');
    final gpuTime:Float = SystemStats.gpuFrameTime;
    final busy:Float = SystemStats.gpuBusy();
    var usage:String = gpuTime >= 0 ? '${formatMs(gpuTime)} ms/frame' : 'frame time n/a';
    if (gpuTime >= 0 && fps > 0) usage += ' (${Math.round(Math.min(100, gpuTime * fps / 10))}%)';
    if (busy >= 0) usage += ' | LOAD ${Math.round(busy)}%';
    lines.push('GPU USE: $usage');
    lines.push('VRAM: ${FlxStringUtil.formatBytes(SystemStats.textureMemory()).toLowerCase()} in textures');
    return lines;
  }

  static function formatMs(value:Float):String
  {
    final rounded:Float = Math.round(value * 10) / 10;
    final text:String = Std.string(rounded);
    return text.indexOf('.') < 0 ? '$text.0' : text;
  }

  public static var lastProbe:Null<String> = null;

  function audioLines():Array<String>
  {
    final lines:Array<String> = [];
    #if FEATURE_MINIAUDIO
    if (funkin.audio.CalibratedAudio.ready)
    {
      var device:String = miniaudio.MiniAudio.device;
      if (device.length > 28) device = device.substr(0, 25) + '...';
      lines.push('AUDIO: $device');
      lines.push('ENGINE: ${miniaudio.MiniAudio.backend}, ${miniaudio.MiniAudio.sampleRate()} Hz, ${Math.round(miniaudio.MiniAudio.latency)} ms');
    }
    else
      lines.push('AUDIO: default output');
    #else
    lines.push('AUDIO: default output');
    #end
    var route:String = funkin.audio.CalibratedAudio.getOutputRoute();
    route = ~/\s*~?\d+(\.\d+)?\s*ms\s*$/.replace(route, '');
    lines.push('OUTPUT: ${Math.round(funkin.audio.CalibratedAudio.getOutputLatency())} ms' + (route.length > 0 ? ' ($route)' : ''));
    final conductor = Conductor.instance;
    lines.push('OFFSET: ${conductor.globalOffset} ms | AV: ${conductor.audioVisualOffset} ms | COMP: ${Math.round(conductor.outputLatency)} ms');
    final music = FlxG.sound.music;
    if (music != null && music.playing)
    {
      final drift:Float = (conductor.songPosition - conductor.combinedOffset) - music.time;
      lines.push('SYNC: ${Math.round(music.time)} ms, drift ${drift >= 0 ? '+' : ''}${Math.round(drift)} ms');
    }
    else
      lines.push('SYNC: no music playing');
    lines.push('MIC TEST: ${lastProbe ?? 'not run (latencytest)'}');
    return lines;
  }

  function updateFPSGraph():Void
  {
    fpsGraph.maxValue = fpsPeak;
    fpsGraph.update(fps);
  }

  function updateGcMemGraph():Void
  {
    if (gcMemGraph != null)
    {
      gcMemGraph.maxValue = gcMemPeak;
      gcMemGraph.update(gcMem);
    }
  }

  function updateTaskMemGraph():Void
  {
    if (taskMemGraph != null)
    {
      taskMemGraph.maxValue = taskMemPeak;
      taskMemGraph.update(taskMem);
    }
  }

  function set_isAdvanced(value:Bool):Bool
  {
    buildDebugDisplay(value);

    return isAdvanced = value;
  }

  function set_showAudio(value:Bool):Bool
  {
    if (value == showAudio) return value;
    showAudio = value;
    buildDebugDisplay(isAdvanced);
    return value;
  }

  function set_showSystem(value:Bool):Bool
  {
    if (value == showSystem) return value;
    showSystem = value;
    SystemStats.setGpuTiming(value);
    if (value) SystemStats.prepare();
    buildDebugDisplay(isAdvanced);
    return value;
  }

  function set_backgroundOpacity(value:Float):Float
  {
    if (background != null) background.alpha = value;

    return backgroundOpacity = value;
  }
}

// Note: the string values here are deduced
// so we dont need to do `Off = 'Off'` or nothin
// https://haxe.org/manual/types-abstract-enum.html

enum abstract DebugDisplayMode(String) from String to String
{
  /**
   * Debug display is disabled.
   */
  public var Off;

  /**
   * Simple debug display.
   * FPS and Memory counters only.
   */
  public var Simple;

  /**
   * Advanced debug display.
   * Full FPS and Memory info.
   */
  public var Advanced;

  public var Audio;

  /**
   * Device, processor and GPU info.
   */
  public var System;
}
