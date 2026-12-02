package funkin.util.plugins;

import flixel.FlxBasic;
import funkin.memory.MemoryManager;

@:nullSafety
class MemoryGCPlugin extends FlxBasic
{
  public function new()
  {
    super();
  }

  public static function initialize():Void
  {
    FlxG.plugins.addPlugin(new MemoryGCPlugin());
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (FlxG.keys.justPressed.INSERT)
    {
      if (FlxG.keys.pressed.SHIFT)
      {
        final path:Null<String> = MemoryManager.saveReport();
        funkin.util.mobile.DeviceSupport.toast(path != null ? 'Memory report saved to $path' : 'Could not save the memory report');
      }
      else
      {
        MemoryManager.trim(FlxG.keys.pressed.CONTROL);
      }
    }
  }
}
