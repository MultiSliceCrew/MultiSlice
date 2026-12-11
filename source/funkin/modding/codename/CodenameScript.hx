package funkin.modding.codename;

import polymod.hscript._internal.Expr;
import polymod.hscript._internal.Interp;
import polymod.hscript._internal.Parser;
import polymod.hscript._internal.PolymodScriptClass;
import polymod.hscript._internal.Tools;

using StringTools;

typedef CodenameAlias =
{
  var get:Void->Dynamic;
  var ?set:Dynamic->Dynamic;
}

class CodenameInterp extends Interp
{
  public var parent:Dynamic = null;

  public var aliases:Map<String, CodenameAlias> = [];

  var parentFields:Map<String, Bool> = [];

  public function new()
  {
    super(null, null);
  }

  public function setParent(value:Dynamic):Void
  {
    parent = value;
    parentFields.clear();
    if (value == null) return;
    var cls:Null<Class<Dynamic>> = Type.getClass(value);
    while (cls != null)
    {
      for (field in Type.getInstanceFields(cls)) parentFields.set(field, true);
      cls = Type.getSuperClass(cls);
    }
  }

  function parentHas(id:String):Bool
  {
    if (parent == null) return false;
    if (parentFields.exists(id)) return true;
    return Reflect.getProperty(parent, id) != null;
  }

  override function resolve(id:String):Null<Dynamic>
  {
    if (variables.exists(id)) return variables.get(id);
    final alias:Null<CodenameAlias> = aliases.get(id);
    if (alias != null) return alias.get();
    if (parentHas(id)) return Reflect.getProperty(parent, id);
    return super.resolve(id);
  }

  override function setVar(id:String, v:Dynamic):Dynamic
  {
    if (variables.exists(id))
    {
      variables.set(id, v);
      return v;
    }
    final alias:Null<CodenameAlias> = aliases.get(id);
    if (alias != null && alias.set != null) return alias.set(v);
    if (parentHas(id))
    {
      Reflect.setProperty(parent, id, v);
      return v;
    }
    variables.set(id, v);
    return v;
  }

  override function get(o:Dynamic, f:String):Null<Dynamic>
  {
    if (Std.isOfType(o, CodenameCustomShader)) return (o : CodenameCustomShader).hget(f);
    if (f == 'setFilters' && Std.isOfType(o, flixel.FlxCamera))
    {
      final camera:flixel.FlxCamera = cast o;
      return (list:Null<Array<openfl.filters.BitmapFilter>>) -> camera.filters = list;
    }
    return super.get(o, f);
  }

  override function set(o:Dynamic, f:String, v:Dynamic):Null<Dynamic>
  {
    if (Std.isOfType(o, CodenameCustomShader)) return (o : CodenameCustomShader).hset(f, v);
    return super.set(o, f, v);
  }
}

class CodenameScript
{
  static final IMPORT:EReg = ~/^[ \t]*import[ \t]+([A-Za-z0-9_.*]+)(?:[ \t]+as[ \t]+([A-Za-z0-9_]+))?[ \t]*;/gm;

  static final MODIFIERS:EReg = ~/^([ \t]*)(?:(?:public|private|static|override|inline|dynamic)[ \t]+)+(var|final|function)\b/gm;

  public static final CLASS_ALIASES:Map<String, String> = [
    'funkin.game.PlayState' => 'funkin.play.PlayState',
    'funkin.game.Character' => 'funkin.play.character.BaseCharacter',
    'funkin.game.HealthIcon' => 'funkin.play.components.HealthIcon',
    'funkin.game.Note' => 'funkin.play.notes.NoteSprite',
    'funkin.game.Strum' => 'funkin.play.notes.StrumlineNote',
    'funkin.game.StrumLine' => 'funkin.play.notes.Strumline',
    'funkin.game.Stage' => 'funkin.play.stage.Stage',
    'funkin.game.GameOverSubstate' => 'funkin.play.GameOverSubState',
    'funkin.backend.FunkinSprite' => 'funkin.graphics.FunkinSprite',
    'funkin.backend.FunkinText' => 'flixel.text.FlxText',
    'funkin.backend.MusicBeatState' => 'funkin.ui.MusicBeatState',
    'funkin.backend.MusicBeatSubstate' => 'funkin.ui.MusicBeatSubState',
    'funkin.backend.system.Conductor' => 'funkin.Conductor',
    'funkin.backend.assets.Paths' => 'funkin.Paths',
    'funkin.backend.utils.CoolUtil' => 'funkin.modding.codename.CodenameCoolUtil',
    'funkin.backend.shaders.CustomShader' => 'funkin.modding.codename.CodenameScript.CodenameCustomShader',
    'funkin.backend.shaders.FunkinShader' => 'funkin.modding.codename.CodenameScript.CodenameCustomShader',
    'funkin.menus.PauseSubState' => 'funkin.play.PauseSubState',
    'funkin.game.cutscenes.VideoCutscene' => 'funkin.modding.compat.VideoCutscene',
    'funkin.backend.scripting.ModState' => 'funkin.modding.codename.CodenameStateScripts.CodenameModState',
    'funkin.backend.scripting.ModSubState' => 'funkin.modding.codename.CodenameStateScripts.CodenameModSubState',
    'ModState' => 'funkin.modding.codename.CodenameStateScripts.CodenameModState',
    'funkin.menus.ui.Alphabet' => 'funkin.modding.codename.CodenameAlphabet',
    'Alphabet' => 'funkin.modding.codename.CodenameAlphabet',
    'funkin.game.HudCamera' => 'flixel.FlxCamera',
    'HudCamera' => 'flixel.FlxCamera',
    'funkin.menus.MainMenuState' => 'funkin.ui.mainmenu.MainMenuState',
    'funkin.menus.FreeplayState' => 'funkin.ui.freeplay.FreeplayState',
    'funkin.menus.StoryMenuState' => 'funkin.ui.story.StoryMenuState',
    'funkin.menus.TitleState' => 'funkin.ui.title.TitleState',
    'funkin.menus.PauseSubstate' => 'funkin.play.PauseSubState',
    'funkin.game.GameOverSubState' => 'funkin.play.GameOverSubState',
    'GameOverSubstate' => 'funkin.play.GameOverSubState',
    'Boyfriend' => 'funkin.play.character.BaseCharacter',
    'funkin.backend.scripting.events.CancellableEvent' => 'funkin.modding.codename.CodenameEvents.CodenameEvent',
    'ModSubState' => 'funkin.modding.codename.CodenameStateScripts.CodenameModSubState',
    'PlayState' => 'funkin.play.PlayState',
    'Character' => 'funkin.play.character.BaseCharacter',
    'HealthIcon' => 'funkin.play.components.HealthIcon',
    'FunkinSprite' => 'funkin.graphics.FunkinSprite',
    'FunkinText' => 'flixel.text.FlxText',
    'Conductor' => 'funkin.Conductor',
    'Paths' => 'funkin.Paths',
    'CoolUtil' => 'funkin.modding.codename.CodenameCoolUtil',
    'CustomShader' => 'funkin.modding.codename.CodenameScript.CodenameCustomShader',
    'Note' => 'funkin.play.notes.NoteSprite',
    'Strum' => 'funkin.play.notes.StrumlineNote',
    'funkin.savedata.FunkinSave' => 'funkin.modding.codename.CodenameShims.CodenameHighscore',
    'funkin.savedata.HighscoreChange' => 'funkin.modding.codename.CodenameShims.CodenameHighscore',
    'funkin.backend.utils.WindowUtils' => 'funkin.modding.codename.CodenameShims.CodenameWindowUtils',
    'funkin.backend.system.Logs' => 'funkin.modding.codename.CodenameShims.CodenameLogs',
    'funkin.backend.utils.DiscordUtil' => 'funkin.modding.codename.CodenameShims.CodenameDiscord',
    'funkin.backend.utils.NativeAPI' => 'funkin.modding.codename.CodenameShims.CodenameNativeAPI',
    'funkin.backend.utils.TranslationUtil' => 'funkin.modding.codename.CodenameShims.CodenameTranslation',
    'FunkinSave' => 'funkin.modding.codename.CodenameShims.CodenameHighscore',
    'Highscore' => 'funkin.modding.codename.CodenameShims.CodenameHighscore',
    'WindowUtils' => 'funkin.modding.codename.CodenameShims.CodenameWindowUtils',
    'Logs' => 'funkin.modding.codename.CodenameShims.CodenameLogs',
    'DiscordUtil' => 'funkin.modding.codename.CodenameShims.CodenameDiscord',
    'NativeAPI' => 'funkin.modding.codename.CodenameShims.CodenameNativeAPI',
    'TranslationUtil' => 'funkin.modding.codename.CodenameShims.CodenameTranslation',
    'TU' => 'funkin.modding.codename.CodenameShims.CodenameTranslation'
  ];

  static final DEFAULT_CLASSES:Array<String> = [
    'flixel.FlxG', 'flixel.FlxSprite', 'flixel.FlxCamera', 'flixel.FlxObject', 'flixel.FlxBasic', 'flixel.text.FlxText', 'flixel.tweens.FlxTween',
    'flixel.tweens.FlxEase', 'flixel.util.FlxTimer', 'flixel.math.FlxMath', 'flixel.sound.FlxSound', 'flixel.group.FlxGroup',
    'flixel.group.FlxSpriteGroup', 'flixel.addons.display.FlxRuntimeShader', 'flixel.util.FlxColor', 'flixel.math.FlxPoint', 'flixel.util.FlxSave',
    'flixel.math.FlxAngle', 'flixel.util.FlxGradient', 'flixel.effects.FlxFlicker', 'openfl.filters.ShaderFilter', 'openfl.filters.BlurFilter',
    'StringTools', 'Reflect', 'Type', 'Math', 'Std', 'Lambda', 'funkin.play.PlayState', 'funkin.graphics.FunkinSprite', 'funkin.Conductor', 'funkin.Paths', 'funkin.audio.AudioEffects', 'funkin.audio.MusicPlaylists',
    'funkin.modding.codename.CodenameCoolUtil', 'funkin.modding.codename.CodenameScript.CodenameCustomShader'
  ];

  static final EXTRA_IMPORTS:Array<Array<String>> = [
    ['haxe.Json', 'Json'], ['Xml', 'Xml'], ['Date', 'Date'], #if sys ['Sys', 'Sys'], #end
    ['openfl.utils.Assets', 'Assets'], ['lime.app.Application', 'Application'], ['openfl.display.BlendMode', 'BlendMode'],
    ['flixel.group.FlxGroup.FlxTypedGroup', 'FlxTypedGroup'], ['flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup', 'FlxTypedSpriteGroup'],
    ['flixel.addons.text.FlxTypeText', 'FlxTypeText'], ['flixel.util.FlxAxes', 'FlxAxes'], ['flixel.system.FlxAssets', 'FlxAssets'],
    ['animate.FlxAnimate', 'FlxAnimate'], ['funkin.modding.codename.CodenameAlphabet', 'Alphabet'], ['flixel.FlxCamera', 'HudCamera'],
    ['funkin.play.notes.Strumline', 'StrumLine'], ['funkin.play.notes.NoteSprite', 'Note'], ['funkin.play.notes.StrumlineNote', 'Strum'],
    ['funkin.play.GameOverSubState', 'GameOverSubstate'], ['funkin.play.PauseSubState', 'PauseSubState'], ['funkin.play.PauseSubState', 'PauseSubstate'],
    ['funkin.ui.mainmenu.MainMenuState', 'MainMenuState'], ['funkin.ui.freeplay.FreeplayState', 'FreeplayState'],
    ['funkin.ui.story.StoryMenuState', 'StoryMenuState'], ['funkin.ui.title.TitleState', 'TitleState'], ['flixel.text.FlxText', 'FunkinText'],
    ['funkin.play.character.BaseCharacter', 'Boyfriend'], ['funkin.modding.codename.CodenameEvents.CodenameEvent', 'CancellableEvent'],
    ['funkin.modding.codename.CodenameShims.CodenameHighscore', 'FunkinSave'], ['funkin.modding.codename.CodenameShims.CodenameWindowUtils', 'WindowUtils'],
    ['funkin.modding.codename.CodenameShims.CodenameLogs', 'Logs'], ['funkin.modding.codename.CodenameShims.CodenameDiscord', 'DiscordUtil'],
    ['funkin.modding.codename.CodenameShims.CodenameNativeAPI', 'NativeAPI'], ['funkin.modding.codename.CodenameShims.CodenameTranslation', 'TranslationUtil'],
    ['funkin.modding.codename.CodenameShims.CodenameTranslation', 'TU']
  ];

  public final name:String;

  public var closed:Bool = false;

  public final interp:CodenameInterp;

  final parser:Parser;

  final decl:ClassDecl;

  final onError:String->Void;

  public function new(name:String, onError:String->Void)
  {
    this.name = name;
    this.onError = onError;
    parser = new Parser();
    parser.allowTypes = true;
    parser.allowJSON = true;
    parser.allowMetadata = true;
    interp = new CodenameInterp();
    decl = {
      name: 'CodenameScript',
      params: {},
      meta: [],
      isPrivate: false,
      extend: null,
      implement: [],
      staticFields: [],
      fields: [],
      isExtern: false,
      isFinal: false,
      pkg: [],
      imports: new Map<String, ClassImport>(),
      usings: new Map<String, ClassImport>(),
      importsToValidate: new Map<String, ClassImport>(),
      usingsToValidate: new Map<String, ClassImport>()
    };
    @:privateAccess interp._classDeclOverride = decl;
    @:privateAccess if (!Interp._scriptClassDescriptors.exists('CodenameScript')) Interp._scriptClassDescriptors.set('CodenameScript', decl);
    for (path in DEFAULT_CLASSES) addImport(path, path.split('.').pop());
    addImport('funkin.modding.codename.CodenameCoolUtil', 'CoolUtil');
    addImport('funkin.modding.codename.CodenameScript.CodenameCustomShader', 'CustomShader');
    addImport('funkin.play.character.BaseCharacter', 'Character');
    addImport('funkin.play.components.HealthIcon', 'HealthIcon');
    addImport('funkin.modding.codename.CodenameStateScripts.CodenameModState', 'ModState');
    addImport('funkin.modding.codename.CodenameStateScripts.CodenameModSubState', 'ModSubState');
    for (entry in EXTRA_IMPORTS) addImport(entry[0], entry[1]);
    interp.variables.set('engine', {name: 'Codename Engine', build: 2675, commit: 0, hash: '', runtime: 'MultiSlice'});
    interp.variables.set('Options', {
      downscroll: Preferences.downscroll,
      lowMemoryMode: false,
      camZoomOnBeat: Preferences.zoomCamera,
      antialiasing: true,
      gameplayShaders: true,
      flashingMenu: Preferences.flashingLights,
      week6PixelPerfect: false,
      splashesEnabled: true,
      ghostTapping: true,
      volumeSFX: 1,
      volumeMusic: 1,
      naughtyness: Preferences.naughtyness,
      autoPause: Preferences.autoPause,
      framerate: Preferences.framerate,
      fpsCounter: Std.string(Preferences.debugDisplay).toLowerCase() != "off",
      colorHealthBar: true,
      songOffset: Preferences.globalOffset,
      hitWindow: 250,
      language: Translations.currentCode(),
      streamedMusic: false,
      streamedVocals: false,
      quality: 1,
      save: () -> null,
      applySettings: () -> null
    });
    interp.variables.set('__script__', this);
    interp.variables.set('disableScript', () ->
    {
      closed = true;
      return null;
    });
  }

  public function set(name:String, value:Dynamic):Void
  {
    interp.variables.set(name, value);
  }

  public function get(name:String):Dynamic
  {
    return interp.variables.get(name);
  }

  public function exists(funcName:String):Bool
  {
    final func:Dynamic = interp.variables.get(funcName);
    return func != null && Reflect.isFunction(func);
  }

  public function addImport(path:String, ?alias:String):Bool
  {
    final mapped:String = CLASS_ALIASES.get(path) ?? path;
    final parts:Array<String> = mapped.split('.');
    final shortName:String = alias ?? path.split('.').pop();
    final entry:ClassImport = {
      name: shortName,
      pkg: parts.slice(0, parts.length - 1),
      fullPath: mapped
    };
    if (PolymodScriptClass.importOverrides.exists(mapped) && PolymodScriptClass.importOverrides.get(mapped) == null) return false;
    final abs = PolymodScriptClass.abstractClassImpls.get(mapped);
    if (abs != null) entry.abs = abs;
    else
    {
      var cls:Null<Class<Dynamic>> = Type.resolveClass(mapped);
      if (cls == null && parts.length > 2)
      {
        final flattened:String = parts.slice(0, parts.length - 2).concat([parts[parts.length - 1]]).join('.');
        cls = Type.resolveClass(flattened);
      }
      if (cls != null) entry.cls = cls;
      else
      {
        final enm:Null<Enum<Dynamic>> = Type.resolveEnum(mapped);
        if (enm == null) return false;
        entry.enm = enm;
      }
    }
    decl.imports.set(shortName, entry);
    return true;
  }

  function prepare(source:String):String
  {
    final withoutImports:String = IMPORT.map(source, rule ->
    {
      final path:String = rule.matched(1);
      if (!path.endsWith('*')) addImport(path, rule.matched(2));
      return '';
    });
    return MODIFIERS.replace(withoutImports, '$1$2');
  }

  public function execute(source:String):Bool
  {
    try
    {
      final program:Expr = parser.parseString(prepare(source), name);
      switch (Tools.expr(program))
      {
        case EBlock(list):
          for (item in list) runTopLevel(item);
        default:
          runTopLevel(program);
      }
      return true;
    }
    catch (e:Dynamic)
    {
      onError('$name: ${Std.string(e)}');
      closed = true;
      return false;
    }
  }

  function runTopLevel(item:Expr):Void
  {
    switch (Tools.expr(item))
    {
      case EVar(varName, _, value, _) | EFinal(varName, _, value, _):
        interp.variables.set(varName, value == null ? null : interp.execute(value));
      case EFunction(_, _, funcName, _) if (funcName != null):
        interp.variables.set(funcName, interp.execute(item));
      default:
        interp.execute(item);
    }
  }

  public function call(funcName:String, ?args:Array<Dynamic>):Dynamic
  {
    if (closed) return null;
    final func:Dynamic = interp.variables.get(funcName);
    if (func == null || !Reflect.isFunction(func)) return null;
    try
    {
      return Reflect.callMethod(null, func, args ?? []);
    }
    catch (e:Dynamic)
    {
      onError('$name: $funcName: ${Std.string(e)}');
      return null;
    }
  }
}

class CodenameCustomShader extends flixel.addons.display.FlxRuntimeShader
{
  public final shaderName:String;

  final values:Map<String, Dynamic> = [];

  public function new(name:String, glslVersion:String = '120')
  {
    shaderName = name;
    super(read('shaders/$name.frag'), read('shaders/$name.vert'));
  }

  static function read(path:String):Null<String>
  {
    for (candidate in ['assets/$path', path])
    {
      if (openfl.utils.Assets.exists(candidate)) return openfl.utils.Assets.getText(candidate);
    }
    return null;
  }

  public function hget(field:String):Dynamic
  {
    if (values.exists(field)) return values.get(field);
    return Reflect.getProperty(this, field);
  }

  public function hset(field:String, value:Dynamic):Dynamic
  {
    if (Reflect.hasField(this, field) || field == 'data')
    {
      Reflect.setProperty(this, field, value);
      return value;
    }
    values.set(field, value);
    try
    {
      if (hasParameter(field)) setValue(field, value);
    }
    catch (_:Dynamic) {}
    return value;
  }
}
