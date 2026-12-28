package funkin.util.logging;

import flixel.FlxG;

/**
 * Watches the game from a second thread and notices when it stops responding.
 *
 * - After `abortAfter` seconds frozen, it asks every running HScript loop to stop, which unsticks endless script loops.
 * - After `reportAfter` seconds frozen, it writes a freeze log with the state, the last activity and memory use.
 * - When the game moves again, it tells the player how long it froze.
 *
 * Long work that is expected to block (like loading a big file) can call `pulse()` now and then, or `mark()` to say what it is doing.
 */
class FreezeWatchdog
{
  /**
   * Turn off to stop watching.
   */
  public static var enabled:Bool = true;

  /**
   * Seconds frozen before running script loops are asked to stop.
   */
  public static var abortAfter:Float = 6;

  /**
   * Seconds frozen before a freeze log is written.
   */
  public static var reportAfter:Float = 12;

  /**
   * Freezes shorter than this are not reported to the player when the game moves again.
   */
  public static var noticeAfter:Float = 3;

  /**
   * How many freezes were seen since the game started.
   */
  public static var freezes(default, null):Int = 0;

  /**
   * The longest freeze seen, in seconds.
   */
  public static var longest(default, null):Float = 0;

  static var heartbeat:Float = 0;
  static var activity:String = '';
  static var paused:Bool = false;
  static var aborted:Bool = false;
  static var reported:Bool = false;
  static var frozenFor:Float = 0;
  static var started:Bool = false;

  /**
   * Starts watching. Call once, after the game is created.
   */
  public static function init():Void
  {
    if (started) return;
    started = true;
    heartbeat = stamp();
    FlxG.signals.preUpdate.add(pulse);
    FlxG.signals.postDraw.add(pulse);
    FlxG.signals.focusLost.add(() -> paused = true);
    FlxG.signals.focusGained.add(() ->
    {
      heartbeat = stamp();
      paused = false;
    });
    lime.system.Lifecycle.onBackground.add(() -> paused = true);
    lime.system.Lifecycle.onForeground.add(_ ->
    {
      heartbeat = stamp();
      paused = false;
    });
    #if target.threaded
    sys.thread.Thread.create(watch);
    #end
  }

  /**
   * Tells the watchdog the game is still alive. Called every frame by itself.
   */
  public static function pulse():Void
  {
    final now:Float = stamp();
    if (frozenFor > 0) recovered(now - heartbeat);
    heartbeat = now;
  }

  /**
   * Says what the game is doing, so a freeze log can tell where it got stuck.
   */
  public static function mark(what:String):Void
  {
    activity = what;
    pulse();
  }

  /**
   * Stops watching for a while, for work that is known to take long and cannot pulse.
   */
  public static function suspend(value:Bool):Void
  {
    paused = value;
    heartbeat = stamp();
  }

  static function recovered(seconds:Float):Void
  {
    final frozen:Float = Math.max(seconds, frozenFor);
    frozenFor = 0;
    polymod.hscript._internal.Interp.abortRequested = false;
    final wasAborted:Bool = aborted;
    aborted = false;
    reported = false;
    freezes++;
    if (frozen > longest) longest = frozen;
    if (frozen >= noticeAfter)
    {
      final rounded:Float = Math.round(frozen * 10) / 10;
      AntiCrash.notify(wasAborted ? 'The game froze for ${rounded}s, a script loop was stopped' : 'The game froze for ${rounded}s and recovered');
    }
  }

  #if target.threaded
  static function watch():Void
  {
    #if cpp
    funkin.util.performance.Processor.quietThread('MS watchdog');
    #end
    while (true)
    {
      Sys.sleep(0.5);
      if (!enabled || paused) continue;
      final stalled:Float = stamp() - heartbeat;
      if (stalled < 1.5) continue;
      frozenFor = stalled;
      if (!aborted && stalled >= abortAfter)
      {
        aborted = true;
        polymod.hscript._internal.Interp.abortRequested = true;
      }
      if (!reported && stalled >= reportAfter)
      {
        reported = true;
        writeReport(stalled);
      }
    }
  }
  #end

  static function writeReport(stalled:Float):Void
  {
    #if sys
    try
    {
      final lines:Array<String> = [];
      lines.push('The game stopped responding for ${Math.round(stalled)} seconds.');
      lines.push('State: ${stateName()}');
      if (activity.length > 0) lines.push('Last activity: $activity');
      lines.push('Script loops asked to stop: $aborted');
      lines.push('Memory: ${Math.round(funkin.util.system.MemoryUtil.getGCMemory() / (1024 * 1024))} MB');
      lines.push('Recent states: ${AntiCrash.getStateHistory()}');
      funkin.util.file.FileUtil.createDirIfNotExists(CrashHandler.LOG_FOLDER);
      sys.io.File.saveContent('${CrashHandler.LOG_FOLDER}/freeze-${funkin.util.DateUtil.generateTimestamp()}.log', lines.join('\n'));
    }
    catch (_) {}
    #end
  }

  static function stateName():String
  {
    try
    {
      final state = FlxG.state;
      return state == null ? 'none' : Type.getClassName(Type.getClass(state)) ?? 'unknown';
    }
    catch (_)
    {
      return 'unknown';
    }
  }

  static inline function stamp():Float
  {
    return haxe.Timer.stamp();
  }
}
