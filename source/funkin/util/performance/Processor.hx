package funkin.util.performance;

#if cpp
import hxcpp.Cpu;
import lime.system.ThreadPool;

/**
 * Tells the system which threads matter, so the ones that make the frames get the fast cores of phones, tablets and hybrid
 * processors, and the work behind them doesn't take their time.
 */
class Processor
{
  /**
   * Whether the threads behind the game work at full strength, which they do while something loads.
   */
  public static var hurrying(default, null):Bool = true;

  static var initialized:Bool = false;
  static var hurries:Int = 0;

  /**
   * Call it from the main thread.
   */
  public static function init():Void
  {
    if (initialized) return;
    initialized = true;
    Cpu.setThreadName('MultiSlice');
    Cpu.setRole(Main, systemFollowsFrames());
    apply(false);
  }

  /**
   * Whether the system already knows how long each frame takes, and chooses the cores by itself with that.
   */
  static function systemFollowsFrames():Bool
  {
    #if android
    return lime.system.PerformanceHint.supported;
    #else
    return false;
    #end
  }

  /**
   * Makes the threads behind the game go as fast as they can, until `endHurry`.
   */
  public static function beginHurry():Void
  {
    hurries++;
    if (hurries == 1) apply(true);
  }

  public static function endHurry():Void
  {
    if (hurries == 0) return;
    hurries--;
    if (hurries == 0) apply(false);
  }

  static function apply(hurry:Bool):Void
  {
    if (hurrying == hurry) return;
    hurrying = hurry;
    ThreadPool.workerSetup = hurry ? work : help;
  }

  static function work():Void
  {
    Cpu.setThreadName('MS worker');
    Cpu.setRole(Worker);
  }

  static function help():Void
  {
    Cpu.setThreadName('MS worker');
    Cpu.setRole(Background);
  }

  /**
   * Call it at the start of a thread that must not take time from the game.
   */
  public static function quietThread(name:String):Void
  {
    Cpu.setThreadName(name);
    Cpu.setRole(Background);
  }
}
#end
