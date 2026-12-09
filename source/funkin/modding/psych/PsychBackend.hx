package funkin.modding.psych;

import flixel.util.FlxSave;
import haxe.Json;

using StringTools;

typedef PsychAchievementData =
{
  var name:String;
  var description:String;
  var ?hidden:Bool;
  var ?maxScore:Float;
  var ?maxDecimals:Int;
  var ?mod:String;
}

class PsychAchievements
{
  static final BUILTIN:Array<Array<Dynamic>> = [
    ['friday_night_play', 'Freaky on a Friday Night', 0], ['week1_nomiss', 'She Calls Me Daddy Too', 0], ['week2_nomiss', 'No More Tricks', 0],
    ['week3_nomiss', 'Call Me The Hitman', 0], ['week4_nomiss', 'Lady Killer', 0], ['week5_nomiss', 'Missless Christmas', 0],
    ['week6_nomiss', 'Highscore!!', 0], ['week7_nomiss', 'God Effing Damn It!', 0], ['ur_bad', 'What a Funkin\' Disaster!', 0],
    ['ur_good', 'Perfectionist', 0], ['roadkill_enthusiast', 'Roadkill Enthusiast', 50], ['oversinging', 'Oversinging Much...?', 0],
    ['hype', 'Hyperactive', 0], ['two_keys', 'Just the Two of Us', 0], ['toastie', 'Toaster Gamer', 0], ['debugger', 'Debugger', 0],
    ['pessy_easter_egg', 'Engine Gal Pal', 0]
  ];

  public static final achievements:Map<String, PsychAchievementData> = [];

  public static var onUnlock:Null<(name:String, data:PsychAchievementData) -> Void> = null;

  static var save:Null<FlxSave> = null;

  static var loaded:Bool = false;

  static function store():FlxSave
  {
    if (save == null)
    {
      save = new FlxSave();
      save.bind('psych-achievements', 'MultiSlice');
      if (save.data.unlocked == null) save.data.unlocked = [];
      if (save.data.scores == null) save.data.scores = {};
    }
    return save;
  }

  public static function reload():Void
  {
    achievements.clear();
    for (entry in BUILTIN)
      achievements.set(entry[0], {name: entry[1], description: '', maxScore: entry[2], maxDecimals: 0});
    for (path in ['assets/data/achievements.json', 'assets/achievements.json'])
    {
      if (!openfl.utils.Assets.exists(path)) continue;
      try
      {
        final list:Dynamic = Json.parse(openfl.utils.Assets.getText(path).trim());
        if (!Std.isOfType(list, Array)) continue;
        for (raw in (list : Array<Dynamic>))
        {
          if (raw == null || raw.save == null) continue;
          final key:String = Std.string(raw.save).trim();
          if (key.length == 0) continue;
          achievements.set(key, {
            name: raw.name ?? key,
            description: raw.description ?? '',
            hidden: raw.hidden == true,
            maxScore: raw.maxScore ?? 0,
            maxDecimals: raw.maxDecimals ?? 0,
            mod: 'mod'
          });
        }
      }
      catch (_:Dynamic) {}
    }
    loaded = true;
  }

  static inline function ensure():Void
  {
    if (!loaded) reload();
  }

  public static function exists(name:String):Bool
  {
    ensure();
    return achievements.exists(name);
  }

  public static function get(name:String):Null<PsychAchievementData>
  {
    ensure();
    return achievements.get(name);
  }

  public static function isUnlocked(name:String):Bool
  {
    final unlocked:Array<String> = store().data.unlocked;
    return unlocked.contains(name);
  }

  public static function unlock(name:String, autoStartPopup:Bool = true):Null<String>
  {
    final data:Null<PsychAchievementData> = get(name);
    if (data == null) return null;
    if (isUnlocked(name)) return name;
    final unlocked:Array<String> = store().data.unlocked;
    unlocked.push(name);
    store().flush();
    if (autoStartPopup)
    {
      funkin.audio.FunkinSound.playOnce(Paths.sound('confirmMenu'), 0.5);
      if (onUnlock != null) onUnlock(name, data);
    }
    return name;
  }

  public static function getScore(name:String):Float
  {
    final value:Dynamic = Reflect.field(store().data.scores, name);
    return value == null ? 0 : value;
  }

  public static function setScore(name:String, value:Float, saveIfNotUnlocked:Bool = true):Float
  {
    final data:Null<PsychAchievementData> = get(name);
    if (data == null) return -1;
    final maxScore:Float = data.maxScore ?? 0;
    if (maxScore < 1) return -1;
    if (isUnlocked(name)) return maxScore;
    var result:Float = value;
    if (result >= maxScore)
    {
      result = maxScore;
      unlock(name);
    }
    Reflect.setField(store().data.scores, name, result);
    if (saveIfNotUnlocked || result >= maxScore) store().flush();
    return result;
  }

  public static function addScore(name:String, value:Float = 1, saveIfNotUnlocked:Bool = true):Float
  {
    return setScore(name, getScore(name) + value, saveIfNotUnlocked);
  }

  public static function reset(name:String):Void
  {
    final unlocked:Array<String> = store().data.unlocked;
    unlocked.remove(name);
    Reflect.deleteField(store().data.scores, name);
    store().flush();
  }
}

class PsychDiscord
{
  public static var clientID:Null<String> = null;

  public static function changePresence(?details:String = 'In the Menus', ?state:String, ?smallImageKey:String, ?hasStartTimestamp:Bool, ?endTimestamp:Float,
      ?largeImageKey:String = 'icon'):Void
  {
    final remaining:Null<Float> = endTimestamp != null && endTimestamp > 0 ? endTimestamp / 1000 : null;
    funkin.api.discord.DiscordClient.DiscordClientSandboxed.setPresence({
      details: details,
      state: state ?? '',
      smallImageKey: smallImageKey,
      largeImageKey: largeImageKey == 'icon' ? null : largeImageKey,
      timeRemaining: remaining,
      showElapsed: hasStartTimestamp == true
    });
  }

  public static function resetClientID():Void
  {
    clientID = null;
  }
}

class PsychLanguage
{
  public static function getPhrase(key:String, ?defaultPhrase:String, ?values:Array<Dynamic>):String
  {
    final formatted:String = formatKey(key);
    var text:Null<String> = extension.language.Language.has(formatted) ? extension.language.Language.get(formatted) : null;
    if (text == null && extension.language.Language.has(key)) text = extension.language.Language.get(key);
    if (text == null) text = defaultPhrase ?? key;
    if (values != null)
      for (index => value in values)
        text = text.replace('{${index + 1}}', Std.string(value));
    return text;
  }

  public static function getFileTranslation(key:String):String
  {
    final lookup:String = key.trim().toLowerCase();
    return extension.language.Language.has(lookup) ? extension.language.Language.get(lookup) : key;
  }

  public static function formatKey(key:String):String
  {
    final buffer:StringBuf = new StringBuf();
    for (i in 0...key.length)
    {
      final char:String = key.charAt(i);
      final code:Int = key.charCodeAt(i);
      if ((code >= 'a'.code && code <= 'z'.code) || (code >= 'A'.code && code <= 'Z'.code) || (code >= '0'.code && code <= '9'.code) || char == '_')
        buffer.add(char.toLowerCase());
      else if (char == ' ') buffer.add('_');
    }
    return buffer.toString();
  }
}
