package funkin.ui.debug;

import funkin.ui.debug.stats.FrameTimeGraph;
import funkin.ui.debug.stats.StatRows;
import funkin.ui.debug.stats.StatStyle;
#if FEATURE_MINIAUDIO
import funkin.ui.debug.stats.FunkinAudioGraph;
#end
import funkin.util.performance.AntiLag;
import funkin.util.performance.FrameProbe;
import funkin.util.system.MemoryUtil;
import funkin.util.system.SystemStats;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.text.TextField;
import openfl.Lib;

/**
 * A panel with the framerate, the time of each frame, memory and details of the device, sound and inputs.
 */
class FunkinDebugDisplay extends Sprite
{
  static inline final PADDING:Int = 10;
  static inline final EDGE:Int = 3;
  static inline final HEADER_HEIGHT:Int = 46;
  static inline final GAP:Int = 8;

  static inline final COMPACT_WIDTH:Int = 154;
  static inline final COMPACT_HEIGHT:Int = 24;
  static inline final SIMPLE_WIDTH:Int = 214;
  static inline final ADVANCED_WIDTH:Int = 276;
  static inline final AUDIO_WIDTH:Int = 306;
  static inline final DETAILS_WIDTH:Int = 380;

  static inline final GRAPH_HEIGHT:Int = 46;
  static inline final NUMBERS_DELAY:Float = 0.2;
  static inline final DETAILS_DELAY:Float = 0.35;

  static inline final AUDIO_LINES:Int = 6;
  static inline final SYSTEM_LINES:Int = 9;
  static inline final INPUT_LINES:Int = 13;

  /**
   * What the last microphone latency test said.
   */
  public static var lastProbe:Null<String> = null;

  /**
   * Whether the panel shows the frame graph, where the time goes and memory.
   */
  public var isAdvanced(default, set):Bool = false;

  public var showAudio(default, set):Bool = false;

  /**
   * Shows the device, processor and GPU.
   */
  public var showSystem(default, set):Bool = false;

  /**
   * Shows the controller and keyboard inputs and which input made the menu actions fire.
   */
  public var showInput(default, set):Bool = false;

  /**
   * Shows only the framerate and the memory in one line, to fit in the bar of an editor.
   */
  public var compact(default, set):Bool = false;

  /**
   * The opacity of the panel, from `0` to `1`.
   */
  public var backgroundOpacity(default, set):Float = 0.5;

  /**
   * Size of the panel before scaling.
   */
  public var panelWidth(default, null):Int = SIMPLE_WIDTH;

  public var panelHeight(default, null):Int = 0;

  final background:Shape = new Shape();
  final accent:Shape = new Shape();

  var ready:Bool = false;
  var times:Array<Float> = [];
  var timesHead:Int = 0;
  var fps:Int = 0;
  var gcMem:Float = 0;
  var gcMemPeak:Float = 0;
  var taskMem:Float = 0;
  var taskMemPeak:Float = 0;
  var numbersTimer:Float = 0;
  var detailsTimer:Float = 0;
  var accentColor:Int = -1;
  var accentLoad:Float = -1;

  var fpsText:Null<TextField> = null;
  var unitText:Null<TextField> = null;
  var sideText:Null<TextField> = null;
  var versionText:Null<TextField> = null;
  var graph:Null<FrameTimeGraph> = null;
  var frameRows:Null<StatRows> = null;
  var memoryRows:Null<StatRows> = null;
  var steadyRows:Null<StatRows> = null;
  var detailRows:Null<StatRows> = null;
  #if FEATURE_MINIAUDIO
  var audioGraph:Null<FunkinAudioGraph> = null;
  #end

  public function new(x:Float = 10, y:Float = 10, color:Int = 0xFFFFFF):Void
  {
    super();
    this.x = x;
    this.y = y;
    mouseEnabled = false;
    mouseChildren = false;
    ready = true;
    build();
  }

  function build():Void
  {
    if (!ready) return;
    graph?.dispose();
    removeChildren(0, numChildren);
    graph = null;
    frameRows = null;
    memoryRows = null;
    steadyRows = null;
    detailRows = null;
    #if FEATURE_MINIAUDIO
    audioGraph = null;
    #end

    if (compact)
    {
      buildCompact();
      return;
    }
    panelWidth = if (isAdvanced) ADVANCED_WIDTH else if (showInput || showSystem) DETAILS_WIDTH else if (showAudio) AUDIO_WIDTH else SIMPLE_WIDTH;
    addChild(background);
    addChild(accent);

    var bottom:Int = buildHeader();
    if (isAdvanced) bottom = buildAdvanced(bottom);
    else if (showAudio) bottom = buildAudio(bottom);
    else if (showInput) bottom = buildDetails(bottom, 'Inputs', INPUT_LINES, 62);
    else if (showSystem) bottom = buildDetails(bottom, 'Device', SYSTEM_LINES, 72);

    versionText = StatStyle.field(10, StatStyle.DIM, innerWidth(), 16);
    versionText.x = PADDING + EDGE - 2;
    versionText.y = bottom;
    versionText.text = engineLabel();
    addChild(versionText);

    panelHeight = bottom + 20;
    drawBackground();
    accentColor = -1;
    detailsTimer = 0;
    numbersTimer = 0;
    refreshNumbers();
    refreshDetails();
  }

  function buildCompact():Void
  {
    panelWidth = COMPACT_WIDTH;
    panelHeight = COMPACT_HEIGHT;
    versionText = null;
    addChild(background);
    addChild(accent);

    fpsText = StatStyle.field(14, StatStyle.TEXT, 40, 20);
    fpsText.x = EDGE + 6;
    fpsText.y = 2;
    addChild(fpsText);

    unitText = StatStyle.field(10, StatStyle.DIM, 30, 16);
    unitText.y = 5;
    unitText.text = 'FPS';
    addChild(unitText);

    sideText = StatStyle.field(11, StatStyle.TEXT, 80, 18, RIGHT);
    sideText.x = panelWidth - 80 - 6;
    sideText.y = 4;
    addChild(sideText);

    drawBackground();
    accentColor = -1;
    numbersTimer = 0;
    refreshNumbers();
  }

  inline function innerWidth():Int return panelWidth - PADDING * 2 - EDGE;

  function buildHeader():Int
  {
    final left:Int = PADDING + EDGE;
    fpsText = StatStyle.field(30, StatStyle.TEXT, 76, 38);
    fpsText.x = left - 3;
    fpsText.y = 5;
    addChild(fpsText);

    unitText = StatStyle.field(11, StatStyle.DIM, 40, 18);
    unitText.y = 21;
    unitText.text = 'FPS';
    addChild(unitText);

    sideText = StatStyle.field(12, StatStyle.TEXT, 140, 36, RIGHT);
    sideText.x = panelWidth - PADDING - 140 + 2;
    sideText.y = 8;
    addChild(sideText);
    return HEADER_HEIGHT;
  }

  function buildAdvanced(top:Int):Int
  {
    final left:Int = PADDING + EDGE;
    final width:Int = innerWidth();
    graph = new FrameTimeGraph(width, GRAPH_HEIGHT);
    graph.x = left;
    graph.y = top;
    addChild(graph);
    var y:Int = top + GRAPH_HEIGHT + GAP;

    frameRows = new StatRows('Frame time', width, 4, 130, true);
    y = place(frameRows, left, y);
    memoryRows = new StatRows('Memory', width, MemoryUtil.supportsTaskMem() ? 3 : 2, 90, true);
    y = place(memoryRows, left, y);
    steadyRows = new StatRows('Stability', width, 3, 90, false);
    return place(steadyRows, left, y);
  }

  function buildAudio(top:Int):Int
  {
    final left:Int = PADDING + EDGE;
    #if FEATURE_MINIAUDIO
    audioGraph = new FunkinAudioGraph(left, top, innerWidth(), StatStyle.TEXT);
    addChild(audioGraph);
    return top + FunkinAudioGraph.HEIGHT + GAP;
    #else
    return buildDetails(top, 'Sound', AUDIO_LINES, 72);
    #end
  }

  function buildDetails(top:Int, title:String, lines:Int, nameWidth:Int):Int
  {
    detailRows = new StatRows(title, innerWidth(), lines, nameWidth, false);
    return place(detailRows, PADDING + EDGE, top);
  }

  function place(rows:StatRows, x:Int, y:Int):Int
  {
    rows.x = x;
    rows.y = y;
    addChild(rows);
    return y + rows.rowsHeight + GAP;
  }

  function drawBackground():Void
  {
    final graphics = background.graphics;
    graphics.clear();
    graphics.beginFill(StatStyle.LINE);
    graphics.drawRoundRect(0, 0, panelWidth, panelHeight, 10);
    graphics.endFill();
    graphics.beginFill(StatStyle.SURFACE);
    graphics.drawRoundRect(1, 1, panelWidth - 2, panelHeight - 2, 8);
    graphics.endFill();
    background.alpha = backgroundOpacity;
  }

  function drawAccent(color:Int, load:Float):Void
  {
    if (color == accentColor && Math.abs(load - accentLoad) < 0.02) return;
    accentColor = color;
    accentLoad = load;
    final graphics = accent.graphics;
    graphics.clear();
    graphics.beginFill(color);
    graphics.drawRect(1, 6, EDGE, panelHeight - 12);
    graphics.endFill();
    if (compact) return;
    graphics.beginFill(StatStyle.LINE);
    graphics.drawRect(PADDING + EDGE, HEADER_HEIGHT - 6, innerWidth(), 2);
    graphics.endFill();
    graphics.beginFill(color);
    graphics.drawRect(PADDING + EDGE, HEADER_HEIGHT - 6, Math.max(1, innerWidth() * Math.min(1, load)), 2);
    graphics.endFill();
  }

  override function __enterFrame(deltaTime:Float):Void
  {
    countFrame();
    #if FEATURE_MINIAUDIO
    if (audioGraph != null) audioGraph.tick(deltaTime);
    #end
    if (graph != null) graph.refresh();

    final elapsed:Float = deltaTime / Constants.MS_PER_SEC;
    numbersTimer += elapsed;
    if (numbersTimer >= NUMBERS_DELAY)
    {
      numbersTimer = 0;
      refreshNumbers();
    }
    detailsTimer += elapsed;
    if (detailsTimer >= DETAILS_DELAY)
    {
      detailsTimer = 0;
      refreshDetails();
    }
  }

  function countFrame():Void
  {
    final now:Float = Lib.getTimer();
    times.push(now);
    final cutoff:Float = now - Constants.MS_PER_SEC;
    while (timesHead < times.length && times[timesHead] < cutoff) timesHead++;
    if (timesHead > 256 && timesHead * 2 > times.length)
    {
      times.splice(0, timesHead);
      timesHead = 0;
    }
    fps = times.length - timesHead;
  }

  function sampleMemory():Void
  {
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
  }

  function refreshNumbers():Void
  {
    if (fpsText == null || unitText == null || sideText == null) return;
    sampleMemory();

    final target:Float = FrameProbe.targetMs;
    final average:Float = fps > 0 ? 1000 / fps : target;
    final color:Int = fps == 0 ? StatStyle.DIM : StatStyle.byRatio(average / target, 1.08, 1.4);
    StatStyle.setText(fpsText, '$fps');
    unitText.x = fpsText.x + fpsText.textWidth + 7;
    drawAccent(color, AntiLag.load);
    if (compact)
    {
      StatStyle.setText(sideText, StatStyle.bytes(MemoryUtil.supportsTaskMem() ? taskMem : gcMem));
      return;
    }

    if (isAdvanced)
    {
      final steady:Float = FrameProbe.averageMs();
      final averageFps:Int = steady > 0 ? Math.round(1000 / steady) : 0;
      StatStyle.setText(sideText, 'AVG $averageFps\n1% LOW ${Math.round(FrameProbe.lowFps(1))}');
      refreshAdvanced(target);
      return;
    }

    final memory:Float = MemoryUtil.supportsTaskMem() ? taskMem : gcMem;
    StatStyle.setText(sideText, '${StatStyle.ms(FrameProbe.smoothWorkMs)}\n${StatStyle.bytes(memory)}');
  }

  function refreshAdvanced(target:Float):Void
  {
    if (frameRows != null)
    {
      frameTime(0, 'Update', FrameProbe.smoothUpdateMs, target);
      frameTime(1, 'Draw', FrameProbe.smoothDrawMs, target);
      frameTime(2, 'GPU commands', FrameProbe.smoothRenderMs, target);
      frameTime(3, 'Total', FrameProbe.smoothWorkMs, target);
      frameRows.drawLevels();
    }

    if (memoryRows != null)
    {
      var row:Int = 0;
      memory(row++, 'Haxe', gcMem, gcMemPeak);
      if (MemoryUtil.supportsTaskMem()) memory(row++, 'Process', taskMem, taskMemPeak);
      final textures:Float = SystemStats.textureMemory();
      memory(row, 'Textures', textures, Math.max(textures, taskMemPeak));
      memoryRows.drawLevels();
    }

    if (steadyRows != null)
    {
      final last = FrameProbe.hitches.length > 0 ? FrameProbe.hitches[FrameProbe.hitches.length - 1] : null;
      steadyRows.set(0, 'Slow frames', '${FrameProbe.hitchCount}', FrameProbe.hitchCount > 0 ? StatStyle.WARN : StatStyle.TEXT);
      steadyRows.set(1, 'Last', last == null ? '-' : '${Math.round(last.ms)} ms, ${last.cause}');
      steadyRows.set(2, 'GPU wait', StatStyle.ms(funkin.util.performance.LatencyLimiter.waitMs()));
    }
  }

  function frameTime(row:Int, name:String, value:Float, target:Float):Void
  {
    frameRows?.set(row, name, StatStyle.ms(value));
    frameRows?.level(row, value / target, StatStyle.byRatio(value / target, 0.75, 1));
  }

  function memory(row:Int, name:String, value:Float, peak:Float):Void
  {
    memoryRows?.set(row, name, StatStyle.bytes(value));
    memoryRows?.level(row, peak > 0 ? value / peak : 0, StatStyle.ACCENT);
  }

  function refreshDetails():Void
  {
    if (detailRows == null) return;
    final lines:Array<String> = if (showInput) funkin.ui.debug.stats.InputMonitor.lines() else if (showSystem) systemLines() else audioLines();
    for (index => line in lines)
    {
      final split:Int = line.indexOf(': ');
      if (split <= 0 || split > 10) detailRows.setLine(index, line);
      else
        detailRows.set(index, line.substr(0, split), line.substr(split + 2));
    }
    detailRows.clearFrom(lines.length);
  }

  static var cachedEngineLabel:Null<String> = null;

  static function engineLabel():String
  {
    if (cachedEngineLabel == null)
    {
      final version:Null<String> = lime.app.Application.current?.meta?.get('version');
      cachedEngineLabel = '${funkin.modding.MultiSlice.ENGINE_NAME} ${version ?? '0.0.1'} develop';
    }
    return cachedEngineLabel;
  }

  function systemLines():Array<String>
  {
    final lines:Array<String> = [];
    if (!SystemStats.ready)
    {
      SystemStats.prepare();
      lines.push('Device: reading...');
    }
    else
    {
      final memory:String = SystemStats.memoryLabel();
      lines.push('Device: ${SystemStats.deviceName()}');
      if (memory.length > 0) lines.push('RAM: $memory');
      lines.push('System: ${SystemStats.osName()}');
      final cores:String = SystemStats.coresLabel();
      lines.push('CPU: ${SystemStats.cpuName()}');
      final usage:Float = SystemStats.cpuUsage();
      lines.push('CPU use: ' + (usage >= 0 ? '${Math.round(usage)}%' : '-') + (cores.length > 0 ? ', $cores' : ''));
    }
    lines.push('GPU: ${SystemStats.gpuName()}');
    final api:String = SystemStats.graphicsApi();
    if (api.length > 0) lines.push('API: $api');
    final gpuTime:Float = SystemStats.gpuFrameTime;
    final busy:Float = SystemStats.gpuBusy();
    var usage:String = gpuTime >= 0 ? '${StatStyle.ms(gpuTime)} per frame' : '-';
    if (gpuTime >= 0 && fps > 0) usage += ', ${Math.round(Math.min(100, gpuTime * fps / 10))}%';
    if (busy >= 0) usage += ', load ${Math.round(busy)}%';
    lines.push('GPU use: $usage');
    lines.push('Textures: ${StatStyle.bytes(SystemStats.textureMemory())}');
    return lines;
  }

  function audioLines():Array<String>
  {
    final lines:Array<String> = [];
    #if FEATURE_MINIAUDIO
    if (funkin.audio.calibrated.CalibratedAudio.ready)
    {
      var device:String = miniaudio.MiniAudio.device;
      if (device.length > 28) device = device.substr(0, 25) + '...';
      lines.push('AUDIO: $device');
      lines.push('ENGINE: ${miniaudio.MiniAudio.backend}, ${miniaudio.MiniAudio.sampleRate()} Hz, ${Math.round(miniaudio.MiniAudio.latency)} ms');
      final stats = miniaudio.MiniAudioDebug.stats();
      lines.push('THREAD: ${Math.round(stats.load * 100)}% (peak ${Math.round(stats.loadPeak * 100)}%), overruns ${stats.overloads}, voices ${stats.voices}, ${Math.round(stats.memoryUsed / 104857.6) / 10} MB');
    }
    else
      lines.push('AUDIO: default output');
    #else
    lines.push('AUDIO: default output');
    #end
    var route:String = funkin.audio.calibrated.CalibratedAudio.getOutputRoute();
    route = ~/\s*~?\d+(\.\d+)?\s*ms\s*$/.replace(route, '');
    lines.push('OUTPUT: ${Math.round(funkin.audio.calibrated.CalibratedAudio.getOutputLatency())} ms' + (route.length > 0 ? ' ($route)' : ''));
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

  function set_isAdvanced(value:Bool):Bool
  {
    if (value == isAdvanced) return value;
    isAdvanced = value;
    build();
    return value;
  }

  function set_showAudio(value:Bool):Bool
  {
    if (value == showAudio) return value;
    showAudio = value;
    build();
    return value;
  }

  function set_showInput(value:Bool):Bool
  {
    if (value == showInput) return value;
    showInput = value;
    if (value) funkin.ui.debug.stats.InputMonitor.start();
    else
      funkin.ui.debug.stats.InputMonitor.stop();
    build();
    return value;
  }

  function set_showSystem(value:Bool):Bool
  {
    if (value == showSystem) return value;
    showSystem = value;
    SystemStats.setGpuTiming(value);
    if (value) SystemStats.prepare();
    build();
    return value;
  }

  function set_compact(value:Bool):Bool
  {
    if (value == compact) return value;
    compact = value;
    build();
    return value;
  }

  function set_backgroundOpacity(value:Float):Float
  {
    backgroundOpacity = value;
    if (ready) background.alpha = value;
    return value;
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

  /**
   * Controller and keyboard inputs.
   */
  public var Input;
}
