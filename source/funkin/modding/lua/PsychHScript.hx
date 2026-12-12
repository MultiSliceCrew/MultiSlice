package funkin.modding.lua;

#if FEATURE_LUA
import flixel.util.FlxColor;
import flixel.input.gamepad.FlxGamepadInputID;
import funkin.play.PlayState;
import polymod.hscript._internal.Expr;
import polymod.hscript._internal.Interp;
import polymod.hscript._internal.Parser;
import polymod.hscript._internal.PolymodScriptClass;

using StringTools;

@:access(funkin.modding.lua.LuaFunctions)
@:access(funkin.modding.lua.PsychExtraFunctions)
class PsychHScript
{
  static final IMPORT:EReg = ~/^[ \t]*import[ \t]+([A-Za-z0-9_.]+)(?:[ \t]+as[ \t]+([A-Za-z0-9_]+))?[ \t]*;/gm;

  static final DEFAULT_CLASSES:Array<String> = [
    'flixel.FlxG', 'flixel.FlxSprite', 'flixel.FlxCamera', 'flixel.FlxObject', 'flixel.FlxBasic', 'flixel.text.FlxText', 'flixel.tweens.FlxTween',
    'flixel.tweens.FlxEase', 'flixel.util.FlxTimer', 'flixel.math.FlxMath', 'flixel.sound.FlxSound', 'flixel.group.FlxGroup',
    'flixel.group.FlxSpriteGroup', 'flixel.addons.display.FlxRuntimeShader', 'flixel.util.FlxColor', 'flixel.math.FlxPoint', 'flixel.util.FlxSave',
    'openfl.filters.ShaderFilter', 'openfl.filters.BlurFilter', 'StringTools', 'Reflect', 'Type', 'Math', 'Std', 'Lambda', 'animate.FlxAnimate'
  ];

  final manager:LuaScriptManager;

  final script:Null<LuaScript>;

  public final name:String;

  public var closed(default, null):Bool = false;

  final parser:Parser;

  final interp:Interp;

  final decl:ClassDecl;

  public function new(manager:LuaScriptManager, ?script:LuaScript, ?name:String)
  {
    this.manager = manager;
    this.script = script;
    this.name = name ?? (script == null ? 'hscript' : script.path);
    parser = new Parser();
    parser.allowTypes = true;
    parser.allowJSON = true;
    interp = new PsychInterp(manager);
    interp.onError = (err, className, functionName) ->
    {
      final where:String = functionName == null ? this.name : '${this.name}: $functionName';
      LuaScriptManager.showMessage('$where: ${describe(err)}', FlxColor.RED);
    };
    decl = {
      name: 'PsychHScript',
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
    @:privateAccess if (!Interp._scriptClassDescriptors.exists('PsychHScript')) Interp._scriptClassDescriptors.set('PsychHScript', decl);
    for (path in DEFAULT_CLASSES) addImport(path);
    for (alias => path in PsychLuaFunctions.CLASS_ALIASES)
    {
      if (alias.indexOf('.') < 0) addImport(path, alias);
    }
    setDefaults();
  }

  function setDefaults():Void
  {
    final game:PlayState = manager.game;
    final vars:Map<String, Dynamic> = interp.variables;
    vars.set('game', game);
    vars.set('parentLua', script);
    vars.set('Function_Stop', LuaScript.FUNCTION_STOP);
    vars.set('Function_Continue', LuaScript.FUNCTION_CONTINUE);
    vars.set('Function_StopLua', LuaScript.FUNCTION_STOP);
    vars.set('Function_StopHScript', LuaScript.FUNCTION_CONTINUE);
    vars.set('Function_StopAll', LuaScript.FUNCTION_STOP);
    vars.set('StageData', {
      getStageFile: (stage:String) -> PsychLuaFunctions.stageFile(manager, stage),
      vanillaSongStage: (song:String) -> 'stage'
    });
    final prefs:Dynamic = PsychLuaFunctions.clientPrefs();
    prefs.data = PsychLuaFunctions.clientPrefs();
    vars.set('ClientPrefs', prefs);
    vars.set('setVar', (name:String, value:Dynamic) ->
    {
      MultiSlice.setGlobal('lua:$name', value);
      return value;
    });
    vars.set('getVar', (name:String) -> MultiSlice.getGlobal('lua:$name', null));
    vars.set('removeVar', (name:String) ->
    {
      final existed:Bool = MultiSlice.hasGlobal('lua:$name');
      MultiSlice.setGlobal('lua:$name', null);
      return existed;
    });
    vars.set('debugPrint', Reflect.makeVarArgs(args ->
    {
      LuaScriptManager.showMessage([for (arg in args) Std.string(arg)].join(', '), FlxColor.WHITE);
      return null;
    }));
    vars.set('createGlobalCallback', (name:String, func:Dynamic) ->
    {
      for (other in manager.scripts) other.addCallback(name, args -> Reflect.callMethod(null, func, args));
      return null;
    });
    vars.set('createCallback', (name:String, func:Dynamic, ?target:LuaScript) ->
    {
      final owner:Null<LuaScript> = target ?? script;
      if (owner != null) owner.addCallback(name, args -> Reflect.callMethod(null, func, args));
      else
        for (other in manager.scripts) other.addCallback(name, args -> Reflect.callMethod(null, func, args));
      return null;
    });
    vars.set('add', (object:flixel.FlxBasic) -> game.add(object));
    vars.set('insert', (position:Int, object:flixel.FlxBasic) -> game.insert(position, object));
    vars.set('remove', (object:flixel.FlxBasic, splice:Bool = false) -> game.remove(object, splice));
    vars.set('addBehindGF', (object:flixel.FlxBasic) -> insertBehind(game.gf, object));
    vars.set('addBehindBF', (object:flixel.FlxBasic) -> insertBehind(game.boyfriend, object));
    vars.set('addBehindDad', (object:flixel.FlxBasic) -> insertBehind(game.dad, object));
    vars.set('close', () ->
    {
      closed = true;
      return null;
    });
    setInputHelpers(vars, game);
    vars.set('getModSetting', (saveTag:String, ?modName:String) -> MultiSlice.getModOption(modName == null || modName == '' ? (script?.ownerMod ?? '') : modName,
      saveTag, null));
    vars.set('buildTarget', MultiSlice.getPlatform());
    vars.set('controls', funkin.PlayerSettings.player1.controls);
    vars.set('customSubstate', funkin.modding.lua.PsychExtraFunctions.PsychCustomSubstate.instance);
    vars.set('customSubstateName', funkin.modding.lua.PsychExtraFunctions.PsychCustomSubstate.instance == null ? 'unnamed' : Reflect.field(funkin.modding.lua.PsychExtraFunctions.PsychCustomSubstate.instance, 'name') ?? 'unnamed');
    vars.set('Countdown', {THREE: 0, TWO: 1, ONE: 2, GO: 3, START: 4});
    vars.set('scriptName', this.name);
    vars.set('modFolder', '');
    vars.set('callOnLuas', (funcName:String, ?args:Array<Dynamic>) -> manager.callLuaOnly(funcName, args ?? []));
    vars.set('setOnLuas', (varName:String, value:Dynamic) ->
    {
      for (other in manager.scripts) other.set(varName, value);
      return null;
    });
    vars.set('callOnHScript', (funcName:String, ?args:Array<Dynamic>) -> manager.callHScriptOnly(funcName, args ?? []));
    vars.set('addHaxeLibrary', (name:String, ?pkg:String) ->
    {
      addLibrary(name, pkg);
      return null;
    });
  }

  function insertBehind(target:Null<flixel.FlxBasic>, object:flixel.FlxBasic):flixel.FlxBasic
  {
    final game:PlayState = manager.game;
    final stage = game.currentStage;
    if (target != null && stage != null && Std.isOfType(object, flixel.FlxSprite) && Std.isOfType(target, flixel.FlxSprite)
      && stage.members.contains(cast target))
    {
      final sprite:flixel.FlxSprite = cast object;
      sprite.zIndex = (cast target : flixel.FlxSprite).zIndex - 1;
      stage.add(sprite);
      stage.refresh();
      return object;
    }
    final index:Int = target == null ? -1 : game.members.indexOf(target);
    return index < 0 ? game.add(object) : game.insert(index, object);
  }

  public function exists(funcName:String):Bool
  {
    final func:Dynamic = interp.variables.get(funcName);
    return func != null && Reflect.isFunction(func);
  }

  public function set(varName:String, value:Dynamic):Void
  {
    interp.variables.set(varName, value);
  }

  public function execute(source:String):Bool
  {
    final cleaned:String = IMPORT.map(source, rule ->
    {
      addImport(rule.matched(1), rule.matched(2));
      return '';
    });
    try
    {
      interp.executeEx(parser.parseString(cleaned, name));
      return true;
    }
    catch (e:Dynamic)
    {
      LuaScriptManager.showMessage('$name: ${describe(e)}', FlxColor.RED);
      closed = true;
      return false;
    }
  }

  public function addLibrary(name:String, ?pkg:String):Bool
  {
    final full:String = pkg == null || pkg.length == 0 ? name : '$pkg.$name';
    return addImport(full, name);
  }

  static function setInputHelpers(vars:Map<String, Dynamic>, game:PlayState):Void
  {
    vars.set('keyboardJustPressed', (name:String) -> LuaFunctions.checkKey(name, flixel.input.FlxInput.FlxInputState.JUST_PRESSED));
    vars.set('keyboardPressed', (name:String) -> LuaFunctions.checkKey(name, flixel.input.FlxInput.FlxInputState.PRESSED));
    vars.set('keyboardReleased', (name:String) -> LuaFunctions.checkKey(name, flixel.input.FlxInput.FlxInputState.JUST_RELEASED));
    vars.set('anyGamepadJustPressed', (name:String) -> FlxG.gamepads.anyJustPressed(flixel.input.gamepad.FlxGamepadInputID.fromString(name)));
    vars.set('anyGamepadPressed', (name:String) -> FlxG.gamepads.anyPressed(flixel.input.gamepad.FlxGamepadInputID.fromString(name)));
    vars.set('anyGamepadReleased', (name:String) -> FlxG.gamepads.anyJustReleased(flixel.input.gamepad.FlxGamepadInputID.fromString(name)));
    vars.set('gamepadJustPressed', (id:Int, name:String) -> PsychExtraFunctions.gamepadCheck(id, name, flixel.input.FlxInput.FlxInputState.JUST_PRESSED));
    vars.set('gamepadPressed', (id:Int, name:String) -> PsychExtraFunctions.gamepadCheck(id, name, flixel.input.FlxInput.FlxInputState.PRESSED));
    vars.set('gamepadReleased', (id:Int, name:String) -> PsychExtraFunctions.gamepadCheck(id, name, flixel.input.FlxInput.FlxInputState.JUST_RELEASED));
    vars.set('gamepadAnalogX', (id:Int, leftStick:Bool = true) ->
    {
      final pad = FlxG.gamepads.getByID(id);
      return pad == null ? 0.0 : pad.getXAxis(leftStick ? LEFT_ANALOG_STICK : RIGHT_ANALOG_STICK);
    });
    vars.set('gamepadAnalogY', (id:Int, leftStick:Bool = true) ->
    {
      final pad = FlxG.gamepads.getByID(id);
      return pad == null ? 0.0 : pad.getYAxis(leftStick ? LEFT_ANALOG_STICK : RIGHT_ANALOG_STICK);
    });
    vars.set('keyJustPressed', (name:String = '') -> LuaFunctions.checkControl(game, name, 'justPressed'));
    vars.set('keyPressed', (name:String = '') -> LuaFunctions.checkControl(game, name, 'pressed'));
    vars.set('keyReleased', (name:String = '') -> LuaFunctions.checkControl(game, name, 'justReleased'));
  }

  function addImport(path:String, ?alias:String):Bool
  {
    final mapped:String = PsychLuaFunctions.CLASS_ALIASES.get(path) ?? path;
    final parts:Array<String> = mapped.split('.');
    final name:String = alias ?? path.split('.').pop();
    final entry:ClassImport = {
      name: name,
      pkg: parts.slice(0, parts.length - 1),
      fullPath: mapped
    };
    if (PolymodScriptClass.importOverrides.exists(mapped) && PolymodScriptClass.importOverrides.get(mapped) == null) return false;
    final abs = PolymodScriptClass.abstractClassImpls.get(mapped);
    if (abs != null) entry.abs = abs;
    else
    {
      final cls:Null<Class<Dynamic>> = LuaFunctions.resolveClass(mapped);
      if (cls != null) entry.cls = cls;
      else
      {
        final enm:Null<Enum<Dynamic>> = Type.resolveEnum(mapped);
        if (enm == null) return false;
        entry.enm = enm;
      }
    }
    decl.imports.set(name, entry);
    return true;
  }

  public function run(code:String, ?values:Dynamic, ?funcName:String, ?funcArgs:Array<Dynamic>):Dynamic
  {
    if (values != null && Reflect.isObject(values))
    {
      for (field in Reflect.fields(values)) interp.variables.set(field, Reflect.field(values, field));
    }
    final source:String = IMPORT.map(code, rule ->
    {
      addImport(rule.matched(1), rule.matched(2));
      return '';
    });
    try
    {
      final program:Expr = parser.parseString(source, name + ':runHaxeCode');
      final result:Dynamic = interp.executeEx(program);
      if (funcName == null || funcName.length == 0) return result;
      return call(funcName, funcArgs ?? []);
    }
    catch (e:Dynamic)
    {
      LuaScriptManager.showMessage('$name:runHaxeCode: ${describe(e)}', FlxColor.RED);
      return null;
    }
  }

  static function describe(e:Dynamic):String
  {
    #if hscriptPos
    if (Std.isOfType(e, Error))
    {
      final err:Error = cast e;
      return 'line ${err.line}: ' + polymod.hscript._internal.Printer.errorToString(err, false);
    }
    #end
    return Std.string(e);
  }

  public function call(funcName:String, args:Array<Dynamic>):Dynamic
  {
    final func:Dynamic = interp.variables.get(funcName);
    if (func == null || !Reflect.isFunction(func)) return null;
    try
    {
      return Reflect.callMethod(null, func, args);
    }
    catch (e:Dynamic)
    {
      LuaScriptManager.showMessage('$name: $funcName: ${describe(e)}', FlxColor.RED);
      return null;
    }
  }
}

@:access(funkin.modding.lua.LuaFunctions)
@:access(funkin.modding.lua.PsychLuaFunctions)
class PsychInterp extends Interp
{
  static final GROUP_FIELDS:Array<String> = ['playerStrums', 'opponentStrums', 'strumLineNotes', 'notes', 'unspawnNotes', 'grpNoteSplashes'];

  final manager:LuaScriptManager;

  public function new(manager:LuaScriptManager)
  {
    super(null, null);
    this.manager = manager;
  }

  static function wrapGroup(list:Array<Dynamic>):Dynamic
  {
    return {
      members: list,
      length: list.length,
      forEach: (callback:Dynamic->Void) -> for (item in list) if (item != null) callback(item),
      forEachAlive: (callback:Dynamic->Void) -> for (item in list) if (item != null && Reflect.getProperty(item, 'alive') != false) callback(item)
    };
  }

  var variablesFacade:Null<Dynamic> = null;

  function luaObject(tag:String):Dynamic
  {
    final sprite:Dynamic = manager.sprites.get(tag);
    if (sprite != null) return sprite;
    return manager.texts.get(tag);
  }

  function psychVariables():Dynamic
  {
    if (variablesFacade == null)
    {
      variablesFacade = {
        get: (name:String) -> MultiSlice.getGlobal('lua:$name', null),
        set: (name:String, value:Dynamic) -> MultiSlice.setGlobal('lua:$name', value),
        exists: (name:String) -> MultiSlice.hasGlobal('lua:$name'),
        remove: (name:String) ->
        {
          final existed:Bool = MultiSlice.hasGlobal('lua:$name');
          MultiSlice.setGlobal('lua:$name', null);
          return existed;
        }
      };
    }
    return variablesFacade;
  }

  final characterMaps:Map<String, Dynamic> = [];

  function characterMap(role:String):Dynamic
  {
    final existing:Null<Dynamic> = characterMaps.get(role);
    if (existing != null) return existing;
    final stored:Map<String, Dynamic> = [];
    final current = () ->
    {
      final value:Dynamic = PsychLuaFunctions.resolveAlias(manager, role);
      return value == PsychLuaFunctions.NOT_FOUND ? null : value;
    };
    final idOf = (character:Dynamic) -> character == null ? null : Std.string(Reflect.getProperty(character, 'characterId'));
    final facade:Dynamic = {
      get: (name:String) ->
      {
        final active:Dynamic = current();
        if (active != null && idOf(active) == name) return active;
        return stored.get(name) ?? (active != null && name == null ? active : null);
      },
      set: (name:String, value:Dynamic) -> stored.set(name, value),
      exists: (name:String) -> stored.exists(name) || idOf(current()) == name,
      remove: (name:String) -> stored.remove(name),
      keys: () ->
      {
        final names:Array<String> = [for (name in stored.keys()) name];
        final active:Null<String> = idOf(current());
        if (active != null && !names.contains(active)) names.push(active);
        return names.iterator();
      },
      clear: () -> stored.clear()
    };
    characterMaps.set(role, facade);
    return facade;
  }

  override function cnew(cl:String, args:Array<Dynamic>):Dynamic
  {
    if (cl == 'Character' || cl == 'objects.Character' || cl == 'funkin.play.character.BaseCharacter')
    {
      final x:Float = LuaFunctions.toFloat(args.length > 0 ? args[0] : 0);
      final y:Float = LuaFunctions.toFloat(args.length > 1 ? args[1] : 0);
      final id:String = args.length > 2 && args[2] != null ? Std.string(args[2]) : 'bf';
      return PsychLuaFunctions.psychCharacter(x, y, id, args.length > 3 && args[3] == true);
    }
    return super.cnew(cl, args);
  }

  function gameField(f:String):Dynamic
  {
    switch (f)
    {
      case 'getLuaObject':
        return (tag:String, ?text:Bool) -> luaObject(tag);
      case 'createRuntimeShader':
        return (name:String) -> Preferences.useShaders ? LuaFunctions.createShader(manager, name) : null;
      case 'variables':
        return psychVariables();
      case 'boyfriendMap' | 'dadMap' | 'gfMap':
        return characterMap(f.substr(0, f.length - 3));
      case 'modchartSprites':
        return {get: (tag:String) -> manager.sprites.get(tag), exists: (tag:String) -> manager.sprites.exists(tag)};
      case 'modchartTexts':
        return {get: (tag:String) -> manager.texts.get(tag), exists: (tag:String) -> manager.texts.exists(tag)};
      default:
    }
    if (LuaFunctions.gameHasField(manager.game, f)) return PsychLuaFunctions.NOT_FOUND;
    if (f == 'startedCountdown') return manager.countdownStarted;
    final alias:Dynamic = PsychLuaFunctions.resolveAlias(manager, f);
    if (alias != PsychLuaFunctions.NOT_FOUND)
    {
      if (GROUP_FIELDS.contains(f) && Std.isOfType(alias, Array)) return wrapGroup(alias);
      return alias;
    }
    if (MultiSlice.hasGlobal('lua:$f')) return MultiSlice.getGlobal('lua:$f', null);
    return PsychLuaFunctions.NOT_FOUND;
  }

  static function noteField(note:funkin.play.notes.NoteSprite, f:String):Dynamic
  {
    final data = note.noteData;
    return switch (f)
    {
      case 'noteData': data == null ? 0 : data.getDirection();
      case 'strumTime': data == null ? 0 : data.time;
      case 'mustPress': data == null ? false : data.getMustHitNote();
      case 'noteType': data == null ? '' : (data.kind ?? '');
      case 'sustainLength': data == null ? 0 : data.length;
      case 'isSustainNote': false;
      case 'wasGoodHit' | 'hitByOpponent': note.hasBeenHit;
      case 'tooLate': note.hasMissed;
      case 'canBeHit': note.mayHit;
      case 'ignoreNote' | 'hitCausesMiss' | 'noMissAnimation': funkin.modding.psych.PsychNoteFlags.bool(data, f);
      case 'noAnimation': funkin.modding.psych.PsychNoteFlags.noAnimation(data);
      case 'multAlpha': funkin.modding.psych.PsychNoteFlags.has(data, f) ? funkin.modding.psych.PsychNoteFlags.get(data, f) : 1;
      case 'gfNote': funkin.modding.psych.PsychNoteFlags.isGfNote(data);
      case 'rgbShader': data == null ? null : new funkin.modding.psych.PsychRGBReference(note);
      default: PsychLuaFunctions.NOT_FOUND;
    };
  }

  public static function cameraField(camera:flixel.FlxCamera, f:String):Dynamic
  {
    return switch (f)
    {
      case 'setFilters': (list:Null<Array<openfl.filters.BitmapFilter>>) -> camera.filters = list;
      case 'getFilters': () -> camera.filters;
      case '_filters': camera.filters;
      default: PsychLuaFunctions.NOT_FOUND;
    };
  }

  override function get(o:Dynamic, f:String):Null<Dynamic>
  {
    if (o != null)
    {
      if (o == manager.game)
      {
        final value:Dynamic = gameField(f);
        if (value != PsychLuaFunctions.NOT_FOUND) return value;
      }
      else if (Std.isOfType(o, funkin.play.notes.NoteSprite))
      {
        final value:Dynamic = noteField(cast o, f);
        if (value != PsychLuaFunctions.NOT_FOUND) return value;
      }
      else if (Std.isOfType(o, flixel.FlxCamera))
      {
        final value:Dynamic = cameraField(cast o, f);
        if (value != PsychLuaFunctions.NOT_FOUND) return value;
      }
      else if (o == funkin.play.PlayState)
      {
        final emulated:Dynamic = PsychLuaFunctions.emulatedClassProperty(manager, 'PlayState', f);
        if (emulated != PsychLuaFunctions.NOT_FOUND && emulated != null) return emulated;
      }
    }
    return super.get(o, f);
  }

  override function setVar(id:String, v:Dynamic):Dynamic
  {
    if (!variables.exists(id))
    {
      variables.set(id, v);
      return v;
    }
    return super.setVar(id, v);
  }

  override function set(o:Dynamic, f:String, v:Dynamic):Null<Dynamic>
  {
    if (o != null && o == manager.game && !LuaFunctions.gameHasField(manager.game, f))
    {
      if (!PsychLuaFunctions.setAlias(manager, f, v)) MultiSlice.setGlobal('lua:$f', v);
      return v;
    }
    if (o != null && Std.isOfType(o, funkin.play.notes.NoteSprite) && noteField(cast o, f) != PsychLuaFunctions.NOT_FOUND && f != 'multAlpha') return v;
    if (o != null && f == '_filters' && Std.isOfType(o, flixel.FlxCamera))
    {
      (o : flixel.FlxCamera).filters = v;
      return v;
    }
    return super.set(o, f, v);
  }
}
#end
