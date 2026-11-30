package funkin;

import extension.language.Language;
import extension.language.Locale;

typedef LanguageOption =
{
  var code:String;
  var label:String;
}

class Translations
{
  public static final SYSTEM:String = '';

  public static final LANGUAGES:Array<LanguageOption> = [
    {code: 'en', label: 'English'},
    {code: 'pt-BR', label: 'Portuguese (Brazil)'},
    {code: 'es', label: 'Spanish'},
    {code: 'fr', label: 'French'},
    {code: 'it', label: 'Italian'},
    {code: 'de', label: 'German'}
  ];

  static final FOLDERS:Array<String> = ['assets/multi/languages', 'assets/languages'];

  static var ready:Bool = false;

  public static function init():Void
  {
    if (!ready)
    {
      ready = true;
      Language.fallback = 'en';
      Language.trackMissing = false;
      Language.reader = readText;
      Language.lister = listFiles;
      reload();
    }
    apply(Preferences.language);
  }

  public static function reload():Void
  {
    var previous:Locale = Language.current;
    Language.clear();
    for (folder in FOLDERS)
      Language.loadFolder(folder);
    if (ready) Language.set(previous);
  }

  public static function apply(code:Null<String>):Void
  {
    if (code == null || code == SYSTEM) Language.useSystem('en');
    else
      Language.set(code);
  }

  public static function currentCode():String
  {
    var current:Locale = Language.current;
    for (option in LANGUAGES)
      if (current.sameLanguage(option.code)) return option.code;
    return 'en';
  }

  public static function labelOf(code:String):String
  {
    for (option in LANGUAGES)
      if (option.code == code) return option.label;
    return code;
  }

  public static inline function get(key:String, ?params:Dynamic, ?defaultText:String):String
  {
    return Language.get(key, params, defaultText);
  }

  public static function hudText(key:String, defaultText:String, ?params:Dynamic):String
  {
    return extension.language.Text.fold(Language.get(key, params, defaultText));
  }

  public static function formatScore(score:Float):String
  {
    return Language.formatNumber(Math.round(score), 0);
  }

  public static function label(section:String, text:String):String
  {
    if (text == null) return '';
    return Language.get(section + '.' + slug(text), null, text);
  }

  public static function prefName(name:String):String
  {
    return Language.get('preferences.' + slug(name) + '.name', null, name);
  }

  public static function prefDesc(name:String, desc:String):String
  {
    return Language.get('preferences.' + slug(name) + '.desc', null, desc);
  }

  public static function prefValue(value:String):String
  {
    return Language.get('preferences.value.' + slug(value), null, value);
  }

  public static function slug(text:String):String
  {
    var buf:StringBuf = new StringBuf();
    var dash:Bool = false;
    var lower:String = text.toLowerCase();
    for (i in 0...lower.length)
    {
      var code:Int = lower.charCodeAt(i);
      var valid:Bool = (code >= 'a'.code && code <= 'z'.code) || (code >= '0'.code && code <= '9'.code);
      if (valid)
      {
        if (dash && buf.length > 0) buf.add('-');
        buf.addChar(code);
        dash = false;
      }
      else
        dash = true;
    }
    return buf.toString();
  }

  static function readText(path:String):Null<String>
  {
    try
    {
      if (openfl.utils.Assets.exists(path, TEXT)) return openfl.utils.Assets.getText(path);
    }
    catch (_:Dynamic) {}
    #if sys
    try
    {
      if (sys.FileSystem.exists(path) && !sys.FileSystem.isDirectory(path)) return sys.io.File.getContent(path);
    }
    catch (_:Dynamic) {}
    #end
    return null;
  }

  static function listFiles(path:String):Array<String>
  {
    var found:Array<String> = [];
    try
    {
      for (asset in openfl.utils.Assets.list(TEXT))
        if (StringTools.startsWith(asset, path + '/') && found.indexOf(asset) < 0) found.push(asset);
    }
    catch (_:Dynamic) {}
    found.sort(Reflect.compare);
    return found;
  }
}
