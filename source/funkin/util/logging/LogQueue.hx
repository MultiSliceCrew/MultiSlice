package funkin.util.logging;

import haxe.PosInfos;
import haxe.Timer;
#if (sys && target.threaded)
import sys.thread.Deque;
import sys.thread.Mutex;
import sys.thread.Thread;
#end

typedef LogSource =
{
  var name:String;
  var second:Int;
  var count:Int;
  var hidden:Int;
}

/**
 * Writes log messages from another thread, because printing can stop the game for several milliseconds on phones and
 * consoles. A line of code that prints on every frame is cut to a few messages per second, with a note of how many
 * were left out.
 */
class LogQueue
{
  /**
   * How many messages the same line of code may print per second. `0` removes the limit.
   */
  public static var perSecond:Int = 40;

  public static var hiddenTotal(default, null):Int = 0;
  public static var writtenTotal(default, null):Int = 0;

  static final sources:Map<String, Map<Int, LogSource>> = [];

  #if (sys && target.threaded)
  static final queue:Deque<String> = new Deque<String>();
  static final lock:Mutex = new Mutex();
  static var worker:Null<Thread> = null;
  static var pending:Int = 0;
  static var direct:Bool = false;
  #end

  /**
   * Whether a message from this line of code can be printed now.
   */
  public static function allow(info:Null<PosInfos>):Bool
  {
    if (info == null || perSecond <= 0) return true;
    acquire();
    var lines:Null<Map<Int, LogSource>> = sources.get(info.fileName);
    if (lines == null) sources.set(info.fileName, lines = []);
    final second:Int = Std.int(Timer.stamp());
    var source:Null<LogSource> = lines.get(info.lineNumber);
    if (source == null) lines.set(info.lineNumber, source = {name: '${info.fileName}:${info.lineNumber}', second: second, count: 0, hidden: 0});
    var note:Null<String> = null;
    if (source.second != second)
    {
      if (source.hidden > 0) note = '${source.name}: ${source.hidden} more messages like this were hidden';
      source.second = second;
      source.count = 0;
      source.hidden = 0;
    }
    source.count++;
    final allowed:Bool = source.count <= perSecond;
    if (!allowed)
    {
      source.hidden++;
      hiddenTotal++;
    }
    release();
    if (note != null) write(note);
    return allowed;
  }

  public static function write(line:String):Void
  {
    writtenTotal++;
    #if (sys && target.threaded)
    if (!direct)
    {
      lock.acquire();
      pending++;
      if (worker == null) worker = Thread.create(work);
      lock.release();
      queue.add(line);
      return;
    }
    #end
    #if sys
    Sys.println(line);
    #end
  }

  /**
   * Waits until every message is printed.
   */
  public static function flush(timeout:Float = 0.25):Void
  {
    #if (sys && target.threaded)
    final end:Float = Timer.stamp() + timeout;
    while (pending > 0 && Timer.stamp() < end) Sys.sleep(0.001);
    #end
  }

  /**
   * Prints everything right away from now on, for when the game is closing.
   */
  public static function finish():Void
  {
    #if (sys && target.threaded)
    flush();
    direct = true;
    #end
  }

  #if (sys && target.threaded)
  static function work():Void
  {
    #if cpp
    funkin.util.performance.Processor.quietThread('MS log');
    #end
    while (true)
    {
      final line:Null<String> = queue.pop(true);
      if (line == null) continue;
      Sys.println(line);
      lock.acquire();
      pending--;
      lock.release();
    }
  }
  #end

  static inline function acquire():Void
  {
    #if (sys && target.threaded)
    lock.acquire();
    #end
  }

  static inline function release():Void
  {
    #if (sys && target.threaded)
    lock.release();
    #end
  }
}
