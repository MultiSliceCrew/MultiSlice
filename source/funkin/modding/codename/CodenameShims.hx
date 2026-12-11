package funkin.modding.codename;

import funkin.save.Save;

using StringTools;

typedef CodenameSongScore =
{
  var score:Int;
  var accuracy:Float;
  var misses:Int;
  var maxCombo:Int;
  var hits:Dynamic;
}

class CodenameHighscore
{
  public static function getSongHighscore(name:String, diff:String, ?changes:Array<Dynamic>):CodenameSongScore
  {
    final data = Save.instance.getSongScore(songId(name), diff.toLowerCase());
    if (data == null) return {score: 0, accuracy: 0, misses: 0, maxCombo: 0, hits: {}};
    final t = data.tallies;
    final total:Int = t.totalNotes > 0 ? t.totalNotes : 1;
    final weighted:Float = t.sick + t.good * 0.75 + t.bad * 0.35;
    return {
      score: data.score,
      accuracy: Math.min(1, weighted / total),
      misses: t.missed,
      maxCombo: t.maxCombo,
      hits: {sick: t.sick, good: t.good, bad: t.bad, shit: t.shit}
    };
  }

  public static function getWeekHighscore(name:String, diff:String):{score:Int}
  {
    final data = Save.instance.getLevelScore(name, diff.toLowerCase());
    return {score: data != null ? data.score : 0};
  }

  public static function hasBeaten(name:String, ?diff:String):Bool
  {
    return Save.instance.hasBeatenSong(songId(name), diff != null ? [diff.toLowerCase()] : null);
  }

  public static function saveSongHighscore(name:String, diff:String, score:Dynamic, ?changes:Array<Dynamic>):Bool
  {
    return false;
  }

  public static function save():Void
  {
    Save.instance.flush();
  }

  static function songId(name:String):String
  {
    return funkin.modding.psych.PsychDataConverter.formatSongPath(name);
  }
}

class CodenameWindowUtils
{
  public static var prefix(default, set):String = '';

  public static var suffix(default, set):String = '';

  public static var winTitle(get, set):String;

  static var baseTitle:Null<String> = null;

  public static function resetTitle():Void
  {
    prefix = '';
    suffix = '';
    if (baseTitle != null) setRaw(baseTitle);
  }

  public static function updateTitle():Void
  {
    final window = lime.app.Application.current?.window;
    if (window == null) return;
    if (baseTitle == null) baseTitle = window.title;
    setRaw(prefix + baseTitle + suffix);
  }

  public static function resetAffixes():Void
  {
    resetTitle();
  }

  static function setRaw(value:String):Void
  {
    final window = lime.app.Application.current?.window;
    if (window != null) window.title = value;
  }

  static function get_winTitle():String
  {
    if (baseTitle == null) baseTitle = lime.app.Application.current?.window?.title ?? 'Friday Night Funkin\'';
    return baseTitle;
  }

  static function set_winTitle(value:String):String
  {
    baseTitle = value;
    updateTitle();
    return value;
  }

  static function set_prefix(value:String):String
  {
    prefix = value ?? '';
    updateTitle();
    return prefix;
  }

  static function set_suffix(value:String):String
  {
    suffix = value ?? '';
    updateTitle();
    return suffix;
  }
}

class CodenameLogs
{
  public static function trace(text:Dynamic, ?level:Dynamic, ?color:Dynamic, ?tag:String):Void
  {
    final message:String = (tag != null ? '[$tag] ' : '') + Std.string(text);
    final name:String = level != null ? Std.string(level).toUpperCase() : 'INFO';
    if (name.contains('ERROR')) lime.utils.Log.error(message);
    else if (name.contains('WARN')) lime.utils.Log.warn(message);
    else
      lime.utils.Log.info(message);
  }

  public static function traceColored(chunks:Array<Dynamic>, ?level:Dynamic):Void
  {
    final parts:Array<String> = [];
    for (chunk in chunks)
    {
      if (chunk == null) continue;
      final text:Dynamic = Reflect.hasField(chunk, 'text') ? Reflect.field(chunk, 'text') : chunk;
      parts.push(Std.string(text));
    }
    CodenameLogs.trace(parts.join(''), level);
  }

  public static function logText(text:String, ?color:Dynamic):Dynamic
  {
    return {text: text, color: color};
  }
}

class CodenameDiscord
{
  public static var ready:Bool = true;

  public static function changePresence(details:String, ?state:String, ?smallImageKey:String):Void
  {
    #if FEATURE_DISCORD_RPC
    funkin.api.discord.DiscordClient.instance.setPresence({details: details, state: state ?? '', smallImageKey: smallImageKey});
    #end
  }

  public static function changePresenceSince(details:String, ?state:String, ?smallImageKey:String, ?time:Float):Void
  {
    changePresence(details, state, smallImageKey);
  }

  public static function changePresenceAdvanced(data:Dynamic):Void
  {
    if (data == null) return;
    #if FEATURE_DISCORD_RPC
    funkin.api.discord.DiscordClient.instance.setPresence({
      details: data.details,
      state: data.state ?? '',
      largeImageKey: data.largeImageKey,
      smallImageKey: data.smallImageKey,
      smallImageText: data.smallImageText,
      partyId: data.partyId,
      partySize: data.partySize,
      partyMax: data.partyMax
    });
    #end
  }

  public static function call(name:String, ?args:Array<Dynamic>):Void {}
}

class CodenameNativeAPI
{
  public static function showMessageBox(caption:String, message:String, ?icon:Dynamic):Void
  {
    lime.app.Application.current?.window?.alert(message, caption);
  }

  public static function setDarkMode(?title:String, enable:Bool = true):Void {}

  public static function allocConsole():Void {}

  public static function getFileAttributes(path:String):Int
  {
    return 0;
  }
}

class CodenameTranslation
{
  public static final LANG_FOLDER:String = 'languages';

  public static var curLanguage(default, null):String = '';

  public static var curLanguageName(get, never):String;

  public static var isDefaultLanguage(get, never):Bool;

  public static var defaultLanguage:String = 'en';

  static var strings:Map<String, String> = [];

  static var fallback:Map<String, String> = [];

  static var configs:Map<String, Map<String, String>> = [];

  static var loaded:Bool = false;

  static var loadedFor:String = '';

  static final ENTRY_NAMES:Array<String> = ['text', 'trans', 'lang', 'string', 'str'];

  public static function get(?id:String, ?params:Array<Dynamic>, ?def:String):String
  {
    ensure();
    if (id == null) return def ?? '';
    final raw:Null<String> = strings.get(id) ?? fallback.get(id);
    return format(raw ?? def ?? '{$id}', params);
  }

  public static function translate(?id:String, ?params:Array<Dynamic>, ?def:String):String
  {
    return get(id, params, def);
  }

  public static function translateDiff(?id:String, ?params:Array<Dynamic>):String
  {
    if (id == null) return '';
    return get('diff.' + id.toLowerCase(), params, id.toUpperCase());
  }

  public static function exists(id:String):Bool
  {
    ensure();
    return strings.exists(id) || fallback.exists(id);
  }

  public static function raw2Id(str:String):String
  {
    final words:Array<String> = ~/[^A-Za-z0-9]+/g.split(str.trim()).filter(w -> w.length > 0);
    final out:StringBuf = new StringBuf();
    for (i => word in words)
    {
      if (i == 0) out.add(word.charAt(0).toLowerCase() + word.substr(1));
      else
        out.add(word.charAt(0).toUpperCase() + word.substr(1));
    }
    return out.toString();
  }

  public static function setLanguage(?name:String):Void
  {
    loadedFor = Translations.currentCode();
    curLanguage = name ?? matchLanguage(loadedFor);
    reload();
  }

  public static function reload():Void
  {
    loaded = true;
    configs.clear();
    strings = load(curLanguage);
    fallback = curLanguage != defaultLanguage ? load(defaultLanguage) : [];
    if (configs.get(curLanguage)?.get('showMissingIds') == 'true') fallback = [];
  }

  public static function findAllLanguages():Array<String>
  {
    final prefix:String = 'assets/$LANG_FOLDER/';
    final found:Array<String> = [];
    for (path in openfl.utils.Assets.list())
    {
      if (!path.startsWith(prefix)) continue;
      final rest:String = path.substr(prefix.length);
      final slash:Int = rest.indexOf('/');
      if (slash <= 0) continue;
      final code:String = rest.substr(0, slash);
      if (!found.contains(code)) found.push(code);
    }
    found.sort(Reflect.compare);
    return found;
  }

  public static function getConfig(lang:String, key:String):Null<String>
  {
    ensure();
    if (!configs.exists(lang)) load(lang);
    return configs.get(lang)?.get(key);
  }

  public static function format(text:String, ?params:Array<Dynamic>):String
  {
    if (params == null || params.length == 0) return text;
    return ~/\{(\d+)\}/g.map(text, re ->
    {
      final index:Null<Int> = Std.parseInt(re.matched(1));
      return index != null && index < params.length ? Std.string(params[index]) : re.matched(0);
    });
  }

  static function ensure():Void
  {
    final code:String = Translations.currentCode();
    if (loaded && code == loadedFor) return;
    loadedFor = code;
    curLanguage = matchLanguage(code);
    reload();
  }

  static function matchLanguage(code:String):String
  {
    final all:Array<String> = findAllLanguages();
    final lower:String = code.toLowerCase().replace('_', '-');
    for (lang in all)
      if (lang.toLowerCase().replace('_', '-') == lower) return lang;
    final base:String = lower.split('-')[0];
    for (lang in all)
      if (lang.toLowerCase().split('-')[0].split('_')[0] == base) return lang;
    return all.contains(defaultLanguage) ? defaultLanguage : (all.length > 0 ? all[0] : defaultLanguage);
  }

  static function load(lang:String):Map<String, String>
  {
    final result:Map<String, String> = [];
    final config:Map<String, String> = ['name' => lang, 'credits' => '', 'version' => '1.0.0'];
    final prefix:String = 'assets/$LANG_FOLDER/$lang/';
    final files:Array<String> = [];
    for (path in openfl.utils.Assets.list())
    {
      if (!path.startsWith(prefix) || path.substr(prefix.length).indexOf('/') >= 0) continue;
      if (path.toLowerCase().endsWith('.xml') && !files.contains(path)) files.push(path);
      if (path.toLowerCase().endsWith('config.ini'))
      {
        try
        {
          for (line in openfl.utils.Assets.getText(path).split('\n'))
          {
            final clean:String = line.trim();
            if (clean.length == 0 || clean.startsWith(';') || clean.startsWith('#') || clean.startsWith('[')) continue;
            final eq:Int = clean.indexOf('=');
            if (eq <= 0) continue;
            var value:String = clean.substr(eq + 1).trim();
            if (value.length >= 2 && value.startsWith('"') && value.endsWith('"')) value = value.substr(1, value.length - 2);
            config.set(clean.substr(0, eq).trim(), value);
          }
        }
        catch (_:Dynamic) {}
      }
    }
    files.sort(Reflect.compare);
    if (!config.exists('name') || config.get('name') == lang)
    {
      if (files.length > 0) config.set('name', haxe.io.Path.withoutExtension(haxe.io.Path.withoutDirectory(files[0])));
    }
    for (file in files)
    {
      try
      {
        final root:Xml = Xml.parse(openfl.utils.Assets.getText(file)).firstElement();
        if (root == null || root.nodeName != 'language') continue;
        readGroup(root, root.get('prefix') ?? '', result);
      }
      catch (_:Dynamic) {}
    }
    configs.set(lang, config);
    return result;
  }

  static function readGroup(node:Xml, prefix:String, out:Map<String, String>):Void
  {
    for (child in node.elements())
    {
      if (child.nodeName == 'group')
      {
        readGroup(child, prefix + (child.get('prefix') ?? ''), out);
        continue;
      }
      if (!ENTRY_NAMES.contains(child.nodeName)) continue;
      final id:Null<String> = child.get('id');
      if (id == null) continue;
      final key:String = prefix + id;
      if (out.exists(key)) continue;
      var text:String = child.exists('string') ? child.get('string') : innerText(child);
      if (child.get('notrim') != 'true') text = text.trim();
      text = text.replace('\r', '').replace('\\n', '\n');
      out.set(key, text);
    }
  }

  static function innerText(node:Xml):String
  {
    final buf:StringBuf = new StringBuf();
    for (child in node)
    {
      if (child.nodeType == Xml.PCData || child.nodeType == Xml.CData) buf.add(child.nodeValue);
    }
    return buf.toString();
  }

  static function get_curLanguageName():String
  {
    return getConfig(curLanguage, 'name') ?? curLanguage;
  }

  static function get_isDefaultLanguage():Bool
  {
    ensure();
    return curLanguage == defaultLanguage;
  }
}
