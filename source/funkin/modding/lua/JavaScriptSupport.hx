package funkin.modding.lua;

#if FEATURE_JAVASCRIPT
import extension.javascript.JavaScript;

using StringTools;

class JavaScriptSupport
{
  public static final FOLDERS:Array<String> = ['scripts/', 'data/scripts/', 'scripts/js/', ''];

  static var ready:Bool = false;

  public static function init():Void
  {
    if (ready) return;
    ready = true;
    JavaScript.init();
    JavaScript.timeLimit = 3000;
    JavaScript.memoryLimit = 256;
    JavaScript.loader = loadModule;
    JavaScript.onPrint = line -> lime.utils.Log.info('[JavaScript] $line');
  }

  static function loadModule(path:String):Null<String>
  {
    var clean:String = path.replace('\\', '/');
    while (clean.startsWith('./'))
      clean = clean.substr(2);
    if (clean.indexOf('..') >= 0) return null;
    for (folder in FOLDERS)
    {
      for (candidate in ['assets/' + folder + clean, 'assets/' + folder + clean + '.js'])
        if (openfl.utils.Assets.exists(candidate)) return openfl.utils.Assets.getText(candidate);
    }
    return null;
  }
}
#end
