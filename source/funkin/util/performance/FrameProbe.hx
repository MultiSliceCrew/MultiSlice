package funkin.util.performance;

import flixel.FlxG;
import flixel.util.FlxSignal.FlxTypedSignal;
import haxe.Timer;
import haxe.ds.Vector;
import lime.app.Application;

/**
 * What made a frame take too long.
 */
enum abstract HitchCause(String) to String
{
  var GARBAGE = 'Memory cleanup';
  var UPDATE = 'Game update';
  var DRAW = 'Drawing';
  var RENDER = 'GPU commands';
  var LOG = 'Log messages';
  var SYSTEM = 'System or GPU';
}

typedef Hitch =
{
  var stamp:Float;
  var ms:Float;
  var cause:HitchCause;
  var state:String;
}

/**
 * Measures where the time of every frame goes: game update, drawing, GPU commands, memory cleanup and waiting.
 * When a frame takes much longer than it should, it finds which of them did it.
 */
class FrameProbe
{
  /**
   * How many frames the history keeps.
   */
  public static inline final CAPACITY:Int = 240;

  static inline final HITCH_LOG:Int = 32;

  /**
   * Called when a frame took much longer than the target, except while changing screens.
   */
  public static final onHitch:FlxTypedSignal<Hitch->Void> = new FlxTypedSignal<Hitch->Void>();

  public static final onFrame:FlxTypedSignal<Void->Void> = new FlxTypedSignal<Void->Void>();

  public static final hitches:Array<Hitch> = [];

  public static var hitchCount(default, null):Int = 0;
  public static var running(default, null):Bool = false;
  public static var frames(default, null):Int = 0;

  public static var frameMs(default, null):Float = 0;
  public static var workMs(default, null):Float = 0;
  public static var updateMs(default, null):Float = 0;
  public static var drawMs(default, null):Float = 0;
  public static var renderMs(default, null):Float = 0;
  public static var garbageMs(default, null):Float = 0;

  /**
   * Smoothed values, for showing on screen.
   */
  public static var smoothWorkMs(default, null):Float = 0;

  public static var smoothUpdateMs(default, null):Float = 0;
  public static var smoothDrawMs(default, null):Float = 0;
  public static var smoothRenderMs(default, null):Float = 0;

  /**
   * Time a frame may take at the chosen framerate.
   */
  public static var targetMs(get, never):Float;

  /**
   * Whether the last frames belong to a screen change, which is expected to be slow.
   */
  public static var settling(get, never):Bool;

  static final frameHistory:Vector<Float> = new Vector<Float>(CAPACITY);
  static final workHistory:Vector<Float> = new Vector<Float>(CAPACITY);

  static var cursor:Int = 0;
  static var count:Int = 0;
  static var frameStart:Float = 0;
  static var sectionStart:Float = 0;
  static var updating:Float = 0;
  static var drawing:Float = 0;
  static var logMs:Float = 0;
  static var lastGarbage:Float = 0;
  static var settleFrames:Int = 0;

  public static function start():Void
  {
    final app:Null<Application> = Application.current;
    if (running || app == null || app.window == null) return;
    running = true;
    settleFrames = 30;
    lastGarbage = totalGarbage();
    app.onUpdate.add(begin, false, 20000);
    app.window.onRender.add(end, false, -20000);
    FlxG.signals.preUpdate.add(openSection);
    FlxG.signals.postUpdate.add(closeUpdate);
    FlxG.signals.preDraw.add(openSection);
    FlxG.signals.postDraw.add(closeDraw);
    FlxG.signals.preStateSwitch.add(settle);
    FlxG.signals.postStateSwitch.add(settle);
    FlxG.signals.focusGained.add(settle);
    FlxG.signals.focusLost.add(settle);
  }

  /**
   * Ignores the next frames, for work that is expected to be slow.
   */
  public static function settle():Void
  {
    settleFrames = 20;
  }

  /**
   * Counts time spent writing log messages.
   */
  public static inline function addLogTime(ms:Float):Void
  {
    logMs += ms;
  }

  /**
   * Frame times in milliseconds, the oldest first.
   */
  public static function eachFrame(limit:Int, visit:(index:Int, frame:Float, work:Float) -> Void):Int
  {
    final take:Int = Std.int(Math.min(limit, count));
    final first:Int = (cursor - take + CAPACITY) % CAPACITY;
    for (i in 0...take)
    {
      final at:Int = (first + i) % CAPACITY;
      visit(i, frameHistory[at], workHistory[at]);
    }
    return take;
  }

  public static function averageMs():Float
  {
    if (count == 0) return 0;
    var total:Float = 0;
    for (i in 0...count) total += frameHistory[i];
    return total / count;
  }

  /**
   * The framerate of the slowest frames in the history.
   * @param percent `1` for the 1% low.
   */
  public static function lowFps(percent:Float):Float
  {
    if (count == 0) return 0;
    final sorted:Array<Float> = [for (i in 0...count) frameHistory[i]];
    sorted.sort((a, b) -> a < b ? 1 : (a > b ? -1 : 0));
    final take:Int = Std.int(Math.max(1, Math.floor(count * percent / 100)));
    var total:Float = 0;
    for (i in 0...take) total += sorted[i];
    return total > 0 ? 1000 * take / total : 0;
  }

  static function begin(_:Float):Void
  {
    final now:Float = Timer.stamp();
    if (frameStart > 0) finishFrame((now - frameStart) * 1000);
    frameStart = now;
    updating = 0;
    drawing = 0;
    logMs = 0;
  }

  static function end(_:Dynamic):Void
  {
    if (frameStart <= 0) return;
    workMs = (Timer.stamp() - frameStart) * 1000;
    updateMs = updating;
    drawMs = drawing;
    renderMs = Math.max(0, workMs - updating - drawing);
    smoothWorkMs += (workMs - smoothWorkMs) * 0.1;
    smoothUpdateMs += (updateMs - smoothUpdateMs) * 0.1;
    smoothDrawMs += (drawMs - smoothDrawMs) * 0.1;
    smoothRenderMs += (renderMs - smoothRenderMs) * 0.1;
    onFrame.dispatch();
  }

  static function openSection():Void
  {
    sectionStart = Timer.stamp();
  }

  static function closeUpdate():Void
  {
    if (sectionStart > 0) updating += (Timer.stamp() - sectionStart) * 1000;
    sectionStart = 0;
  }

  static function closeDraw():Void
  {
    if (sectionStart > 0) drawing += (Timer.stamp() - sectionStart) * 1000;
    sectionStart = 0;
  }

  static function finishFrame(ms:Float):Void
  {
    final garbage:Float = totalGarbage();
    garbageMs = Math.max(0, garbage - lastGarbage);
    lastGarbage = garbage;
    frameMs = ms;
    frames++;

    if (settleFrames > 0)
    {
      settleFrames--;
      return;
    }

    frameHistory[cursor] = ms;
    workHistory[cursor] = workMs;
    cursor = (cursor + 1) % CAPACITY;
    if (count < CAPACITY) count++;

    final target:Float = targetMs;
    if (ms > target * 2.2 && ms > target + 12) addHitch(ms);
  }

  static function addHitch(ms:Float):Void
  {
    final hitch:Hitch = {
      stamp: Timer.stamp(),
      ms: ms,
      cause: findCause(ms),
      state: stateName()
    };
    hitchCount++;
    hitches.push(hitch);
    while (hitches.length > HITCH_LOG) hitches.shift();
    onHitch.dispatch(hitch);
  }

  static function stateName():String
  {
    final state:Null<flixel.FlxState> = FlxG.state;
    if (state == null) return 'no screen';
    final target:flixel.FlxState = state.subState ?? state;
    return (Type.getClassName(Type.getClass(target)) ?? 'unknown').split('.').pop() ?? 'unknown';
  }

  static function findCause(ms:Float):HitchCause
  {
    final excess:Float = ms - targetMs;
    if (garbageMs > excess * 0.4) return GARBAGE;
    if (logMs > excess * 0.4) return LOG;
    final waiting:Float = ms - workMs;
    if (waiting > workMs) return SYSTEM;
    if (updateMs >= drawMs && updateMs >= renderMs) return UPDATE;
    return drawMs >= renderMs ? DRAW : RENDER;
  }

  static inline function totalGarbage():Float
  {
    #if cpp
    return hxcpp.GcStats.totalPauseMs;
    #else
    return 0;
    #end
  }

  static function get_targetMs():Float
  {
    final fps:Int = FlxG.drawFramerate;
    if (fps > 0 && fps < 1000) return 1000 / fps;
    final refresh:Int = Math.round(Application.current?.window?.refreshRate ?? 0);
    return 1000 / (refresh > 0 ? refresh : 60);
  }

  static inline function get_settling():Bool return settleFrames > 0;
}
