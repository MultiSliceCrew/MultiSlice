package funkin.ui.debug.script;

class ScriptClasses
{
  public static final PATHS:Array<String> = [
    'flixel.FlxBasic', 'flixel.FlxCamera', 'flixel.FlxG', 'flixel.FlxObject', 'flixel.FlxSprite', 'flixel.FlxState', 'flixel.FlxSubState',
    'flixel.addons.display.FlxBackdrop', 'flixel.addons.display.FlxRuntimeShader', 'flixel.addons.effects.FlxTrail', 'flixel.group.FlxSpriteGroup',
    'flixel.math.FlxMath', 'flixel.math.FlxPoint', 'flixel.math.FlxRect', 'flixel.sound.FlxSound', 'flixel.text.FlxText', 'flixel.tweens.FlxEase',
    'flixel.tweens.FlxTween', 'flixel.ui.FlxBar', 'flixel.util.FlxTimer', 'funkin.Conductor', 'funkin.Preferences', 'funkin.assets.Assets',
    'funkin.assets.Paths', 'funkin.audio.FunkinSound', 'funkin.audio.VoicesGroup', 'funkin.data.song.SongRegistry', 'funkin.data.stage.StageRegistry',
    'funkin.graphics.FunkinCamera', 'funkin.graphics.FunkinSprite', 'funkin.modding.MultiSlice', 'funkin.modding.module.Module',
    'funkin.modding.module.ModuleHandler', 'funkin.play.Countdown', 'funkin.play.GameOverSubState', 'funkin.play.PauseSubState', 'funkin.play.PlayState',
    'funkin.play.character.BaseCharacter', 'funkin.play.components.HealthIcon', 'funkin.play.cutscene.VideoCutscene', 'funkin.play.notes.NoteSprite',
    'funkin.play.notes.Strumline', 'funkin.play.notes.StrumlineNote', 'funkin.play.song.Song', 'funkin.play.stage.Bopper', 'funkin.play.stage.Stage',
    'funkin.save.Save', 'funkin.ui.freeplay.FreeplayState', 'funkin.ui.mainmenu.MainMenuState', 'funkin.ui.title.TitleState', 'funkin.util.Constants',
    'funkin.util.MathUtil', 'funkin.util.SongSequence', 'haxe.Json', 'haxe.Timer', 'Date', 'DateTools', 'Lambda', 'Math', 'Reflect', 'Std', 'StringTools',
    'Type'
  ];

  static final FIELD_TYPES:Map<String, String> = [
    'camGame' => 'funkin.graphics.FunkinCamera',
    'camHUD' => 'funkin.graphics.FunkinCamera',
    'camCutscene' => 'funkin.graphics.FunkinCamera',
    'camera' => 'flixel.FlxCamera',
    'currentStage' => 'funkin.play.stage.Stage',
    'currentSong' => 'funkin.play.song.Song',
    'currentChart' => 'funkin.play.song.Song',
    'playerStrumline' => 'funkin.play.notes.Strumline',
    'opponentStrumline' => 'funkin.play.notes.Strumline',
    'iconP1' => 'funkin.play.components.HealthIcon',
    'iconP2' => 'funkin.play.components.HealthIcon',
    'healthBar' => 'flixel.ui.FlxBar',
    'vocals' => 'funkin.audio.VoicesGroup',
    'boyfriend' => 'funkin.play.character.BaseCharacter',
    'dad' => 'funkin.play.character.BaseCharacter',
    'girlfriend' => 'funkin.play.character.BaseCharacter',
    'gf' => 'funkin.play.character.BaseCharacter',
    'game' => 'funkin.play.PlayState',
    'scale' => 'flixel.math.FlxPoint',
    'offset' => 'flixel.math.FlxPoint',
    'origin' => 'flixel.math.FlxPoint',
    'scroll' => 'flixel.math.FlxPoint',
    'scrollFactor' => 'flixel.math.FlxPoint',
    'music' => 'funkin.audio.FunkinSound',
    'animation' => 'flixel.animation.FlxAnimationController',
    'graphic' => 'flixel.graphics.FlxGraphic',
    'velocity' => 'flixel.math.FlxPoint',
    'acceleration' => 'flixel.math.FlxPoint',
    'camOther' => 'funkin.graphics.FunkinCamera'
  ];

  static final NEUTRAL:EReg = ~/^(get|set)_|^_|hx_|^hget|^superClass|^toString$|__/;

  static final members:Map<String, Array<String>> = [];

  static final statics:Map<String, Array<String>> = [];

  static var short:Null<Map<String, String>> = null;

  public static function names():Map<String, String>
  {
    final ready:Null<Map<String, String>> = short;
    if (ready != null) return ready;
    final result:Map<String, String> = [];
    for (path in PATHS)
    {
      if (Type.resolveClass(path) == null) continue;
      result.set(path.substr(path.lastIndexOf('.') + 1), path);
    }
    short = result;
    return result;
  }

  public static function pathOf(name:String, text:String):Null<String>
  {
    final written:EReg = new EReg('\\bimport\\s+([\\w.]+\\.$name)\\b', '');
    if (written.match(text)) return written.matched(1);
    return names().get(name);
  }

  static function clean(fields:Array<String>):Array<String>
  {
    final result:Array<String> = [for (field in fields) if (!NEUTRAL.match(field)) field];
    result.sort((a, b) -> a.toLowerCase() < b.toLowerCase() ? -1 : 1);
    return result;
  }

  public static function fieldsOf(path:String, instance:Bool):Array<String>
  {
    final store:Map<String, Array<String>> = instance ? members : statics;
    final known:Null<Array<String>> = store.get(path);
    if (known != null) return known;
    final type:Null<Class<Dynamic>> = Type.resolveClass(path);
    final result:Array<String> = type == null ? [] : clean(instance ? Type.getInstanceFields(type) : Type.getClassFields(type));
    store.set(path, result);
    return result;
  }

  public static function membersOf(chain:Array<String>, text:String):Array<String>
  {
    if (chain.length == 0) return [];
    var name:String = chain[0];
    var path:Null<String> = null;
    var instance:Bool = false;
    final first:Null<String> = name.charAt(0) == name.charAt(0).toUpperCase() ? pathOf(name, text) : null;
    if (first != null) path = first;
    else
    {
      path = name == 'this' || name == 'super' ? baseClass(text) : variableType(name, text) ?? FIELD_TYPES.get(name);
      instance = true;
    }
    if (path == null) return [];
    for (i in 1...chain.length)
    {
      name = chain[i];
      if (name == 'instance') instance = true;
      else
      {
        path = (path == 'flixel.FlxG' && !instance ? liveType(name) : null) ?? FIELD_TYPES.get(name);
        instance = true;
        if (path == null) return [];
      }
    }
    return fieldsOf(path, instance);
  }

  static function liveType(name:String):Null<String>
  {
    final value:Dynamic = try Reflect.getProperty(flixel.FlxG, name) catch (e:Dynamic) null;
    final type:Null<Class<Dynamic>> = value == null || Std.isOfType(value, String) ? null : Type.getClass(value);
    return type == null ? null : Type.getClassName(type);
  }

  static function baseClass(text:String):Null<String>
  {
    final pattern:EReg = ~/\bclass\s+\w+\s+extends\s+([\w.]+)/;
    if (!pattern.match(text)) return null;
    final name:String = pattern.matched(1);
    return name.indexOf('.') >= 0 ? name : pathOf(name, text);
  }

  static function variableType(name:String, text:String):Null<String>
  {
    final declared:EReg = new EReg('\\b$name\\s*:\\s*(?:Null<)?([A-Z]\\w*)', '');
    if (declared.match(text)) return pathOf(declared.matched(1), text);
    final made:EReg = new EReg('\\b$name\\s*=\\s*(?:new\\s+)?([A-Z]\\w*)\\s*(\\(|\\.create|\\.instance|\\.new)', '');
    return made.match(text) ? pathOf(made.matched(1), text) : null;
  }

  public static function baseMethods(text:String):Array<String>
  {
    final path:Null<String> = baseClass(text);
    return path == null ? [] : fieldsOf(path, true);
  }
}
