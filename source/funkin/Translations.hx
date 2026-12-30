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
    {code: 'de', label: 'German'},
    {code: 'ja', label: 'Japanese'},
    {code: 'zh-CN', label: 'Chinese (Simplified)'},
    {code: 'ru', label: 'Russian'},
    {code: 'ar', label: 'Arabic'},
    {code: 'tr', label: 'Turkish'}
  ];

  static final LANGUAGE_FONTS:Map<String, Array<String>> = [
    'ja' => ['ui/fonts/NotoSansJP-Bold', 'otf'],
    'zh' => ['ui/fonts/NotoSansSC-Bold', 'otf'],
    'ru' => ['ui/fonts/NotoSans-Bold', 'ttf'],
    'ar' => ['ui/fonts/NotoSansArabic-Bold', 'ttf'],
    'tr' => ['ui/fonts/NotoSans-Bold', 'ttf']
  ];

  static final EXTRA_FALLBACK_CHARS:String = 'ğĞıİşŞ';

  static final FOLDERS:Array<String> = ['assets/languages'];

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
      FlxG.signals.focusGained.add(refreshSystem);
    }
    apply(Preferences.language);
  }

  public static function reload():Void
  {
    var previous:Locale = Language.current;
    Language.clear();
    for (folder in FOLDERS)
      Language.loadFolder(folder);
    if (!ready) return;
    if (Preferences.language == SYSTEM) Language.useSystem('en');
    else
      Language.set(previous);
  }

  public static function refreshSystem():Void
  {
    if (Language.refreshSystem()) applyFonts();
  }

  public static function systemCode():String
  {
    final match = Language.systemMatch('en');
    for (option in LANGUAGES)
      if (match.sameLanguage(option.code)) return option.code;
    return 'en';
  }

  public static function systemLabel():String
  {
    return '${Language.getDisplay('preferences.value.system', null, 'System')} (${labelOf(systemCode())})';
  }

  public static function apply(code:Null<String>):Void
  {
    if (code == null || code == SYSTEM) Language.useSystem('en');
    else
      Language.set(code);
    applyFonts();
    funkin.assets.paths.AssetVariants.refresh();
  }

  public static function cjkFont():Null<String>
  {
    return fontFor(Language.current.language);
  }

  public static function fontFor(language:String):Null<String>
  {
    final entry:Null<Array<String>> = LANGUAGE_FONTS.get(language);
    if (entry == null) return null;
    final path:String = funkin.assets.Paths.font(entry[0], entry[1], false);
    return openfl.utils.Assets.exists(path, FONT) ? path : null;
  }

  static function applyFonts():Void
  {
    final font:Null<String> = cjkFont();
    flixel.text.FlxText.fontRedirect = null;
    flixel.text.FlxText.fontFallback = font == null ? null : ((_, text) -> needsFallback(text) ? font : null);
    funkin.ui.text.AtlasText.AtlasChar.fallbackFont = font ?? fontFor('ru') ?? fontFor('zh');
  }

  public static function needsFallback(text:Null<String>):Bool
  {
    if (text == null) return false;
    for (i in 0...text.length)
    {
      final code:Int = StringTools.fastCodeAt(text, i);
      if (code > 0x24F && (code < 0x2000 || code > 0x206F) && (code < 0x20A0 || code > 0x20CF)) return true;
      if (code > 0x7F && EXTRA_FALLBACK_CHARS.indexOf(String.fromCharCode(code)) >= 0) return true;
    }
    return false;
  }

  public static inline function isRTL():Bool
  {
    return Language.isRTL();
  }

  public static inline function display(text:String):String
  {
    return Language.display(text);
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
    return Language.getDisplay(key, params, defaultText);
  }

  public static function hudText(key:String, defaultText:String, ?params:Dynamic):String
  {
    return Language.display(extension.language.Text.fold(Language.get(key, params, defaultText)));
  }

  public static function formatScore(score:Float):String
  {
    return Language.formatNumber(Math.round(score), 0);
  }

  public static function label(section:String, text:String):String
  {
    if (text == null) return '';
    return Language.getDisplay(section + '.' + slug(text), null, text);
  }

  public static function prefName(name:String):String
  {
    return Language.getDisplay('preferences.' + slug(name) + '.name', null, name);
  }

  public static function prefDesc(name:String, desc:String):String
  {
    return Language.getDisplay('preferences.' + slug(name) + '.desc', null, desc);
  }

  public static function prefValue(value:String):String
  {
    return Language.getDisplay('preferences.value.' + slug(value), null, value);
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
