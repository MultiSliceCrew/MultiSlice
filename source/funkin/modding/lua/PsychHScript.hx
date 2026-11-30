package funkin.modding.lua;

#if FEATURE_LUA
import flixel.util.FlxColor;
import funkin.play.PlayState;
import polymod.hscript._internal.Expr;
import polymod.hscript._internal.Interp;
import polymod.hscript._internal.Parser;
import polymod.hscript._internal.PolymodScriptClass;

using StringTools;

@:access(funkin.modding.lua.LuaFunctions)
class PsychHScript
{
  static final IMPORT:EReg = ~/^[ \t]*import[ \t]+([A-Za-z0-9_.]+)(?:[ \t]+as[ \t]+([A-Za-z0-9_]+))?[ \t]*;/gm;

  static final DEFAULT_CLASSES:Array<String> = [
    'flixel.FlxG', 'flixel.FlxSprite', 'flixel.FlxCamera', 'flixel.FlxObject', 'flixel.FlxBasic', 'flixel.text.FlxText', 'flixel.tweens.FlxTween',
    'flixel.tweens.FlxEase', 'flixel.util.FlxTimer', 'flixel.math.FlxMath', 'flixel.sound.FlxSound', 'flixel.group.FlxGroup',
    'flixel.group.FlxSpriteGroup', 'flixel.addons.display.FlxRuntimeShader', 'flixel.util.FlxColor', 'flixel.math.FlxPoint', 'flixel.util.FlxSave',
    'openfl.filters.ShaderFilter', 'openfl.filters.BlurFilter', 'StringTools', 'Reflect', 'Type', 'Math', 'Std', 'Lambda'
  ];

  final manager:LuaScriptManager;

  final script:LuaScript;

  final parser:Parser;

  final interp:Interp;

  final decl:ClassDecl;

  public function new(manager:LuaScriptManager, script:LuaScript)
  {
    this.manager = manager;
    this.script = script;
    parser = new Parser();
    parser.allowTypes = true;
    parser.allowJSON = true;
    interp = new Interp(null, null);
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
    vars.set('ClientPrefs', {data: PsychLuaFunctions.clientPrefs()});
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
      (target ?? script).addCallback(name, args -> Reflect.callMethod(null, func, args));
      return null;
    });
    vars.set('addHaxeLibrary', (name:String, ?pkg:String) ->
    {
      addLibrary(name, pkg);
      return null;
    });
  }

  public function addLibrary(name:String, ?pkg:String):Bool
  {
    final full:String = pkg == null || pkg.length == 0 ? name : '$pkg.$name';
    return addImport(full, name);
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
      final program:Expr = parser.parseString(source, script.path + ':runHaxeCode');
      final result:Dynamic = interp.execute(program);
      if (funcName == null || funcName.length == 0) return result;
      return call(funcName, funcArgs ?? []);
    }
    catch (e:Dynamic)
    {
      LuaScriptManager.showMessage('${script.path}:runHaxeCode: ${Std.string(e)}', FlxColor.RED);
      return null;
    }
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
      LuaScriptManager.showMessage('${script.path}:runHaxeFunction $funcName: ${Std.string(e)}', FlxColor.RED);
      return null;
    }
  }
}
#end
