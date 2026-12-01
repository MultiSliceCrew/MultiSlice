package funkin.util;

#if (lime_cffi && !html5)
import lime.ui.Window;
import lime.ui.WindowFlashMode;
import lime.ui.WindowProgressState;
#end

class WindowProgress
{
  public static var flashAfter:Float = 2.0;

  static var active:Bool = false;

  static var startedAt:Float = 0;

  public static function start():Void
  {
    #if (lime_cffi && !html5)
    final window:Null<Window> = currentWindow();
    if (window == null) return;
    active = true;
    startedAt = haxe.Timer.stamp();
    window.setProgress(WindowProgressState.INDETERMINATE);
    #end
  }

  public static function set(value:Float):Void
  {
    #if (lime_cffi && !html5)
    if (!active) return;
    final window:Null<Window> = currentWindow();
    if (window == null) return;
    window.setProgress(WindowProgressState.NORMAL, value);
    #end
  }

  public static function fail():Void
  {
    #if (lime_cffi && !html5)
    final window:Null<Window> = currentWindow();
    if (window == null) return;
    active = false;
    window.setProgress(WindowProgressState.ERROR, 1);
    window.flash(WindowFlashMode.UNTIL_FOCUSED);
    #end
  }

  public static function finish(notify:Bool = true):Void
  {
    #if (lime_cffi && !html5)
    if (!active) return;
    active = false;
    final window:Null<Window> = currentWindow();
    if (window == null) return;
    window.progressState = WindowProgressState.NONE;
    @:privateAccess
    final unfocused:Bool = FlxG.game != null && FlxG.game._lostFocus;
    if (notify && unfocused && haxe.Timer.stamp() - startedAt >= flashAfter) window.flash(WindowFlashMode.UNTIL_FOCUSED);
    #end
  }

  #if (lime_cffi && !html5)
  static function currentWindow():Null<Window>
  {
    final application:Null<lime.app.Application> = lime.app.Application.current;
    return application == null ? null : application.window;
  }
  #end
}
