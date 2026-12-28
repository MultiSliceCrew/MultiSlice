package funkin.modding.lua;

#if FEATURE_LUA
import flixel.util.FlxColor;
import flixel.input.gamepad.FlxGamepadInputID;
import funkin.modding.psych.PsychClass;
import funkin.modding.psych.PsychNoteAccess;
import funkin.play.PlayState;
import polymod.hscript._internal.Expr;
import polymod.hscript._internal.Interp;
import polymod.hscript._internal.Parser;
import polymod.hscript._internal.PolymodScriptClass;
import polymod.hscript._internal.Tools;

using StringTools;

@:access(funkin.modding.lua.LuaFunctions)
@:access(funkin.modding.lua.PsychExtraFunctions)
class PsychHScript
{
  static final DEFAULT_CLASSES:Array<String> = [
    'flixel.FlxG', 'flixel.FlxSprite', 'flixel.FlxCamera', 'flixel.FlxObject', 'flixel.FlxBasic', 'flixel.text.FlxText', 'flixel.tweens.FlxTween',
    'flixel.tweens.FlxEase', 'flixel.util.FlxTimer', 'flixel.math.FlxMath', 'flixel.sound.FlxSound', 'flixel.group.FlxGroup',
    'flixel.group.FlxSpriteGroup', 'flixel.addons.display.FlxRuntimeShader', 'flixel.util.FlxColor', 'flixel.math.FlxPoint', 'flixel.util.FlxSave',
    'flixel.text.FlxText.FlxTextBorderStyle', 'flixel.addons.display.FlxBackdrop', 'flixel.graphics.frames.FlxAtlasFrames', 'flixel.math.FlxRect',
    'haxe.ds.StringMap', 'haxe.ds.IntMap', 'openfl.display.BlendMode', 'openfl.filters.ShaderFilter', 'openfl.filters.BlurFilter', 'StringTools', 'Reflect', 'Type', 'Math', 'Std', 'Lambda', 'animate.FlxAnimate'
  ];

  final manager:LuaScriptManager;

  final script:Null<LuaScript>;

  public final name:String;

  public var closed(default, null):Bool = false;

  public var isPsych(default, null):Bool = false;

  final modFolder:Null<String>;

  final parser:Parser;

  final interp:Interp;

  final decl:ClassDecl;

  public function new(manager:LuaScriptManager, ?script:LuaScript, ?name:String)
  {
    this.manager = manager;
    this.script = script;
    this.name = name ?? (script == null ? 'hscript' : script.path);
    modFolder = script != null ? script.ownerMod : funkin.modding.core.ModScope.ownerOf(this.name);
    isPsych = funkin.modding.psych.PsychDataConverter.isPsychOwner(modFolder);
    parser = new Parser();
    parser.allowTypes = true;
    parser.allowJSON = true;
    interp = new PsychInterp(manager, isPsych);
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
    vars.set('Function_StopLua', LuaScript.FUNCTION_STOP_LUA);
    vars.set('Function_StopHScript', LuaScript.FUNCTION_STOP_HSCRIPT);
    vars.set('Function_StopAll', LuaScript.FUNCTION_STOP_ALL);
    vars.set('this', this);
    final classes:PsychClasses = PsychClasses.of(manager, modFolder);
    for (className in PsychClasses.NAMES) vars.set(className, classes.find(className));
    vars.set('setVar', (name:String, value:Dynamic) ->
    {
      MultiSlice.setGlobal('lua:$name', value);
      return value;
    });
    vars.set('getVar', (name:String) -> manager.variable(name));
    vars.set('removeVar', (name:String) -> manager.removeVariable(name));
    vars.set('debugPrint', (text:Dynamic, ?color:FlxColor) ->
    {
      LuaScriptManager.showMessage(Std.string(text), color ?? FlxColor.WHITE);
      return null;
    });
    vars.set('createGlobalCallback', (name:String, func:Dynamic) ->
    {
      final callback:Array<Dynamic>->Dynamic = args -> Reflect.callMethod(null, func, args);
      manager.globalCallbacks.set(name, callback);
      for (other in manager.scripts) if (!other.closed) other.addCallback(name, callback);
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
    vars.set('add', (object:flixel.FlxBasic) ->
    {
      manager.addInFront(object);
      return object;
    });
    vars.set('insert', (position:Int, object:flixel.FlxBasic) -> PsychDrawOrder.insert(manager, position, object));
    vars.set('remove', (object:flixel.FlxBasic, splice:Bool = false) -> PsychDrawOrder.remove(game, object, splice));
    vars.set('addBehindGF', (object:flixel.FlxBasic) -> PsychDrawOrder.insertBehind(game, game.gf, object));
    vars.set('addBehindBF', (object:flixel.FlxBasic) -> PsychDrawOrder.insertBehind(game, game.boyfriend, object));
    vars.set('addBehindDad', (object:flixel.FlxBasic) -> PsychDrawOrder.insertBehind(game, game.dad, object));
    vars.set('close', () ->
    {
      closed = true;
      return null;
    });
    setInputHelpers(vars, game);
    vars.set('getModSetting', (saveTag:String, ?modName:String) -> PsychLuaFunctions.modSetting(modName == null || modName == '' ? (modFolder ?? '') : modName,
      saveTag));
    vars.set('buildTarget', MultiSlice.getPlatform() == 'web' ? 'browser' : MultiSlice.getPlatform());
    vars.set('controls', isPsych ? classes.find('Controls').get('instance') : (funkin.PlayerSettings.player1.controls : Dynamic));
    vars.set('customSubstate', funkin.modding.lua.PsychExtraFunctions.PsychCustomSubstate.instance);
    vars.set('customSubstateName', funkin.modding.lua.PsychExtraFunctions.PsychCustomSubstate.instance == null ? 'unnamed' : Reflect.field(funkin.modding.lua.PsychExtraFunctions.PsychCustomSubstate.instance, 'name') ?? 'unnamed');
    vars.set('Countdown', {THREE: 0, TWO: 1, ONE: 2, GO: 3, START: 4});
    vars.set('scriptName', this.name);
    vars.set('modFolder', modFolder);
    vars.set('callOnLuas', (funcName:String, ?args:Array<Dynamic>, ?ignoreStops:Bool, ?exclusions:Array<String>, ?excludeValues:Array<Dynamic>) -> manager.callLuaOnly(funcName,
      args ?? [], ignoreStops == true, exclusions, excludeValues, true));
    vars.set('setOnLuas', (varName:String, value:Dynamic, ?exclusions:Array<String>) -> manager.setOnLuas(varName, value, exclusions));
    vars.set('setOnScripts', (varName:String, value:Dynamic, ?exclusions:Array<String>) -> manager.setAll(varName, value, exclusions));
    vars.set('setOnHScript', (varName:String, value:Dynamic, ?exclusions:Array<String>) -> manager.setOnHScripts(varName, value, exclusions));
    vars.set('callOnHScript', (funcName:String, ?args:Array<Dynamic>, ?ignoreStops:Bool, ?exclusions:Array<String>, ?excludeValues:Array<Dynamic>) -> manager.callHScriptOnly(funcName,
      args ?? [], ignoreStops == true, exclusions, excludeValues, true));
    vars.set('callOnScripts', (funcName:String, ?args:Array<Dynamic>, ?ignoreStops:Bool, ?exclusions:Array<String>, ?excludeValues:Array<Dynamic>) -> manager.callScripts(funcName,
      args ?? [], ignoreStops == true, exclusions, excludeValues));
    vars.set('addHaxeLibrary', (name:String, ?pkg:String) ->
    {
      addLibrary(name, pkg);
      return null;
    });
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
    try
    {
      runProgram(interp, parser.parseString(clean(source), name));
      return true;
    }
    catch (e:Dynamic)
    {
      LuaScriptManager.showMessage('$name: ${describe(e)}', FlxColor.RED);
      closed = true;
      return false;
    }
  }

  public static function runProgram(interp:Interp, program:Expr):Dynamic
  {
    final list:Array<Expr> = switch (Tools.expr(program))
    {
      case EBlock(items): items;
      default: [program];
    };
    final body:Array<Expr> = [];
    for (item in list)
    {
      switch (Tools.expr(item))
      {
        case EFunction(_, _, funcName, _) if (funcName != null):
          interp.variables.set(funcName, interp.executeEx(item));
        case EVar(varName, _, value, _) | EFinal(varName, _, value, _):
          body.push(Tools.mk(EBinop('=', Tools.mk(EIdent(varName), item), value ?? Tools.mk(EIdent('null'), item)), item));
        default:
          body.push(item);
      }
    }
    return body.length == 0 ? null : interp.executeEx(Tools.mk(EBlock(body), program));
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

  function clean(source:String):String
  {
    return funkin.modding.psych.PsychScriptSource.clean(source, (path, alias) -> addImport(path, alias), path -> addUsing(path));
  }

  function addImport(path:String, ?alias:String):Bool
  {
    if (importEmulated(path, alias) || importType(path, alias)) return true;
    final parts:Array<String> = path.split('.');
    if (parts.length < 2) return false;
    final module:String = parts[parts.length - 2];
    if (module.charAt(0) == module.charAt(0).toLowerCase()) return false;
    final name:String = parts.pop();
    if (importMember(parts.join('.'), name, alias ?? name)) return true;
    parts.pop();
    return importType(parts.concat([name]).join('.'), alias ?? name);
  }

  /**
   * Imports a class of Psych Engine that this engine provides in its own way.
   */
  function importEmulated(path:String, ?alias:String):Bool
  {
    final found:Null<PsychClass> = PsychClasses.of(manager, modFolder).find(path);
    if (found == null) return false;
    final name:String = PsychClasses.simpleName(path);
    if (alias != null && alias != name) interp.variables.set(alias, found);
    else if (!interp.variables.exists(name)) interp.variables.set(name, found);
    return true;
  }

  /**
   * Imports a static field or function, like `import haxe.Timer.stamp;`.
   */
  function importMember(owner:String, member:String, name:String):Bool
  {
    final emulated:Null<PsychClass> = PsychClasses.of(manager, modFolder).find(owner);
    var value:Dynamic = emulated?.get(member);
    if (value == null)
    {
      final cls:Null<Class<Dynamic>> = LuaFunctions.resolveClass(owner);
      if (cls != null) value = Reflect.getProperty(cls, member);
    }
    if (value == null) return false;
    interp.variables.set(name, value);
    return true;
  }

  function addUsing(path:String):Bool
  {
    if (!importType(path)) return false;
    final name:String = path.split('.').pop();
    final entry:Null<ClassImport> = decl.imports.get(name);
    if (entry == null) return false;
    decl.usings.set(name, entry);
    return true;
  }

  function importType(path:String, ?alias:String):Bool
  {
    final mapped:String = polymod.Polymod.resolveModulePath(PsychLuaFunctions.CLASS_ALIASES.get(path) ?? path);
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
    try
    {
      final program:Expr = parser.parseString(clean(code), name + ':runHaxeCode');
      final result:Dynamic = runProgram(interp, program);
      if (funcName != null && funcName.length > 0) return call(funcName, funcArgs ?? []);
      return Reflect.isFunction(result) ? null : result;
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
  final manager:LuaScriptManager;

  final isPsych:Bool;

  final access:PsychGameAccess;

  public function new(manager:LuaScriptManager, isPsych:Bool = false)
  {
    super(null, null);
    this.manager = manager;
    this.isPsych = isPsych;
    access = new PsychGameAccess(manager, isPsych);
  }

  override function cnew(cl:String, args:Array<Dynamic>):Dynamic
  {
    final emulated:Null<PsychClass> = variables.exists(cl) ? Std.downcast(variables.get(cl), PsychClass) : PsychClasses.of(manager).find(cl);
    if (emulated != null && emulated.canCreate()) return emulated.create(args);
    final created:Dynamic = access.create(cl, args);
    return created == PsychGameAccess.NOT_FOUND ? super.cnew(cl, args) : created;
  }

  override function resolve(id:String):Null<Dynamic>
  {
    if (id == 'this' && variables.exists('this')) return variables.get('this');
    if (id == 'super' || id == 'null' || id == 'this') return super.resolve(id);
    if (variables.exists(id))
    {
      final own:Dynamic = variables.get(id);
      return Std.isOfType(own, PsychClass) ? own : super.resolve(id);
    }
    final decl = getClassDecl();
    if (decl != null && decl.imports.exists(id)) return super.resolve(id);
    final value:Dynamic = access.gameField(id);
    if (value != PsychGameAccess.NOT_FOUND) return value;
    if (LuaFunctions.gameHasField(manager.game, id)) return Reflect.getProperty(manager.game, id);
    final pack:Null<PsychClass> = isPsych ? PsychClasses.of(manager).packageOf(id) : null;
    if (pack != null) return pack;
    try
    {
      return super.resolve(id);
    }
    catch (e:Error)
    {
      if (isMissing(e, id)) unknownVariable(id);
      throw e;
    }
  }

  /**
   * Whether an error says that a name does not exist. Those errors can come from the interpreter of another script,
   * with the file and the line of that script.
   */
  static function isMissing(e:Error, name:String):Bool
  {
    return switch (#if hscriptPos e.e #else e #end)
    {
      case EInvalidAccess(field): field == name;
      default: false;
    };
  }

  override function get(o:Dynamic, f:String):Null<Dynamic>
  {
    final value:Dynamic = access.read(o, f);
    if (value != PsychGameAccess.NOT_FOUND) return value;
    try
    {
      return super.get(o, f);
    }
    catch (e:Error)
    {
      if (isMissing(e, f)) error(EInvalidAccess(f));
      throw e;
    }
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
    if (access.write(o, f, v)) return v;
    return super.set(o, f, v);
  }
}
#end
