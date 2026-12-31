package funkin.audio.engine;

import funkin.save.Save;
import lime.media.AudioManager;

@:nullSafety
class AudioBuffering
{
  public static final STEPS:Array<Int> = [5, 10, 15, 20];

  public static final WINDOW:Float = 10;

  public static final TOLERANCE:Int = 6;

  public static var enabled:Bool = true;

  public static var pending(default, null):Int = 0;

  static var elapsedInWindow:Float = 0;
  static var before:Int = 0;

  public static function init():Void
  {
    final saved:Int = Save?.instance?.options?.audioPeriod ?? 0;
    if (saved > AudioManager.period) AudioManager.period = saved;
    forget();
  }

  public static function update(elapsed:Float):Void
  {
    if (!enabled || pending > 0) return;

    elapsedInWindow += elapsed;
    final found:Int = AudioManager.glitches - before;
    if (found >= TOLERANCE)
    {
      pending = nextStep(AudioManager.period);
      forget();
    }
    else if (elapsedInWindow >= WINDOW)
    {
      forget();
    }
  }

  public static function apply():Bool
  {
    if (pending <= 0) return false;

    final wanted:Int = pending;
    pending = 0;
    AudioManager.period = wanted;
    forget();
    if (AudioManager.period != wanted) return false;

    final save:Null<Save> = Save.instance;
    if (save?.options != null)
    {
      save.options.audioPeriod = wanted;
      Save.system.flush();
    }
    return true;
  }

  public static function nextStep(period:Int):Int
  {
    for (step in STEPS)
      if (step > period) return step;
    return 0;
  }

  public static function forget():Void
  {
    elapsedInWindow = 0;
    before = AudioManager.glitches;
  }
}
