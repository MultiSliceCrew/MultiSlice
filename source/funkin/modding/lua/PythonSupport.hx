package funkin.modding.lua;

#if FEATURE_PYTHON
import extension.python.Python;

using StringTools;

class PythonSupport
{
  public static final FOLDERS:Array<String> = ['scripts/', 'data/scripts/', 'scripts/python/', ''];

  static var ready:Bool = false;

  public static function init():Void
  {
    if (ready) return;
    ready = true;
    Python.init();
    Python.timeLimit = 3000;
    Python.loader = loadModule;
    Python.onPrint = line -> lime.utils.Log.info('[Python] $line');
  }

  static function loadModule(path:String):Null<String>
  {
    final clean:String = path.replace('\\', '/');
    for (folder in FOLDERS)
    {
      final candidate:String = 'assets/' + folder + clean;
      if (openfl.utils.Assets.exists(candidate)) return openfl.utils.Assets.getText(candidate);
    }
    return null;
  }
}
#end
