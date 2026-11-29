package funkin.util.plugins;

#if FEATURE_VIDEO_RECORDING
import flixel.FlxBasic;
import funkin.util.recording.VideoRecorder;
import openfl.text.TextField;
import openfl.text.TextFormat;

@:nullSafety
class RecordingPlugin extends FlxBasic
{
  static var instance:Null<RecordingPlugin> = null;

  var notice:TextField;
  var noticeTime:Float = 0;
  var baseTitle:String = '';

  public static function initialize():Void
  {
    if (instance != null) return;
    final plugin:RecordingPlugin = new RecordingPlugin();
    instance = plugin;
    FlxG.plugins.addPlugin(plugin);
  }

  public function new()
  {
    super();

    notice = new TextField();
    notice.defaultTextFormat = new TextFormat('_sans', 16, 0xFFFFFF, true);
    notice.background = true;
    notice.backgroundColor = 0x202020;
    notice.selectable = false;
    notice.mouseEnabled = false;
    notice.autoSize = LEFT;
    notice.visible = false;
    FlxG.stage.addChild(notice);

    VideoRecorder.onStart.add(onStart);
    VideoRecorder.onStop.add(onStop);
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (FlxG.keys.justPressed.F9)
    {
      if (!VideoRecorder.toggle() && !VideoRecorder.recording && VideoRecorder.lastError.length > 0) show(VideoRecorder.lastError);
    }

    if (VideoRecorder.recording)
    {
      final seconds:Int = Std.int(VideoRecorder.elapsed);
      FlxG.stage.window.title = '$baseTitle [REC ${Std.int(seconds / 60)}:${StringTools.lpad(Std.string(seconds % 60), '0', 2)}]';
    }

    if (noticeTime > 0)
    {
      noticeTime -= elapsed;
      if (noticeTime <= 0) notice.visible = false;
    }
  }

  function onStart(path:String):Void
  {
    notice.visible = false;
    noticeTime = 0;
    baseTitle = FlxG.stage.window.title;
  }

  function onStop(path:String):Void
  {
    FlxG.stage.window.title = baseTitle;
    final error:String = VideoRecorder.lastError;
    show(error.length > 0 ? 'Recording stopped: $error' : 'Video saved: $path');
  }

  function show(text:String):Void
  {
    notice.text = ' $text ';
    notice.x = 10;
    notice.y = FlxG.stage.stageHeight - notice.height - 10;
    FlxG.stage.setChildIndex(notice, FlxG.stage.numChildren - 1);
    notice.visible = true;
    noticeTime = 4;
  }

  override public function destroy():Void
  {
    VideoRecorder.stop();
    super.destroy();
  }
}
#end
