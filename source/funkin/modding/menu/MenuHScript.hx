package funkin.modding.menu;

#if FEATURE_LUA
import flixel.util.FlxColor;
import funkin.modding.lua.LuaFunctions;
import funkin.modding.lua.PsychLuaFunctions;
import polymod.hscript._internal.Expr;
import polymod.hscript._internal.Interp;
import polymod.hscript._internal.Parser;
import polymod.hscript._internal.PolymodScriptClass;

@:access(funkin.modding.lua.LuaFunctions)
class MenuHScript
{
  static final IMPORT:EReg = ~/^[ \t]*import[ \t]+([A-Za-z0-9_.]+)(?:[ \t]+as[ \t]+([A-Za-z0-9_]+))?[ \t]*;/gm;

  static final DEFAULT_CLASSES:Array<String> = [
    'flixel.FlxG', 'flixel.FlxSprite', 'flixel.FlxCamera', 'flixel.FlxObject', 'flixel.FlxBasic', 'flixel.text.FlxText', 'flixel.tweens.FlxTween',
    'flixel.tweens.FlxEase', 'flixel.util.FlxTimer', 'flixel.math.FlxMath', 'flixel.sound.FlxSound', 'flixel.group.FlxGroup',
    'flixel.group.FlxSpriteGroup', 'flixel.addons.display.FlxRuntimeShader', 'flixel.util.FlxColor', 'flixel.math.FlxPoint', 'flixel.util.FlxSave',
    'funkin.graphics.FunkinSprite', 'funkin.audio.FunkinSound', 'funkin.assets.Paths', 'funkin.Preferences', 'funkin.ui.MusicBeatState',
    'funkin.ui.mainmenu.MainMenuState', 'funkin.ui.freeplay.FreeplayState', 'funkin.ui.story.StoryMenuState', 'funkin.ui.title.TitleState',
    'funkin.ui.options.OptionsState', 'funkin.modding.menu.MenuScripts', 'StringTools', 'Reflect', 'Type', 'Math', 'Std', 'Lambda'
  ];

  final scripts:MenuScripts;

  public final name:String;

  public var closed(default, null):Bool = false;

  final parser:Parser;

  final interp:Interp;

  final decl:ClassDecl;

  public function new(scripts:MenuScripts, name:String)
  {
    this.scripts = scripts;
    this.name = name;
    parser = new Parser();
    parser.allowTypes = true;
    parser.allowJSON = true;
    interp = new Interp(null, null);
    interp.onError = (err, className, functionName) ->
    {
      final where:String = functionName == null ? this.name : '${this.name}: $functionName';
      scripts.showMessage('$where: ${describe(err)}', FlxColor.RED);
    };
    decl = {
      name: 'MenuHScript',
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
    @:privateAccess if (!Interp._scriptClassDescriptors.exists('MenuHScript')) Interp._scriptClassDescriptors.set('MenuHScript', decl);
    for (path in DEFAULT_CLASSES)
      addImport(path);
    setDefaults();
  }

  function setDefaults():Void
  {
    final vars:Map<String, Dynamic> = interp.variables;
    vars.set('state', scripts.state);
    vars.set('game', scripts.state);
    vars.set('scripts', scripts);
    vars.set('stateName', scripts.name);
    vars.set('Function_Stop', MenuScripts.FUNCTION_STOP);
    vars.set('Function_Continue', MenuScripts.FUNCTION_CONTINUE);
    vars.set('add', (object:flixel.FlxBasic) ->
    {
      if (scripts.cameras != null) object.cameras = scripts.cameras;
      return scripts.state.add(object);
    });
    vars.set('insert', (index:Int, object:flixel.FlxBasic) ->
    {
      if (scripts.cameras != null) object.cameras = scripts.cameras;
      return scripts.state.insert(index, object);
    });
    vars.set('remove', (object:flixel.FlxBasic, destroy:Bool = false) ->
    {
      scripts.state.remove(object, true);
      if (destroy) object.destroy();
      return object;
    });
    vars.set('setVar', (name:String, value:Dynamic) ->
    {
      MultiSlice.setGlobal('lua:$name', value);
      return value;
    });
    vars.set('getVar', (name:String) -> MultiSlice.getGlobal('lua:$name', null));
    vars.set('debugPrint', Reflect.makeVarArgs(args ->
    {
      scripts.showMessage([for (arg in args) Std.string(arg)].join(', '), FlxColor.WHITE);
      return null;
    }));
    vars.set('callOnScripts', (name:String, ?args:Array<Dynamic>) -> scripts.call(name, args));
    vars.set('setOnScripts', (name:String, value:Dynamic) -> scripts.set(name, value));
    for (functionName in scripts.functionNames())
    {
      vars.set(functionName, Reflect.makeVarArgs(args -> scripts.callFunction(functionName, args)));
    }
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
      scripts.showMessage('$name: ${describe(e)}', FlxColor.RED);
      closed = true;
      return false;
    }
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
    if (closed) return null;
    final func:Dynamic = interp.variables.get(funcName);
    if (func == null || !Reflect.isFunction(func)) return null;
    try
    {
      return Reflect.callMethod(null, func, args);
    }
    catch (e:Dynamic)
    {
      scripts.showMessage('$name: $funcName: ${describe(e)}', FlxColor.RED);
      return null;
    }
  }

  public function close():Void
  {
    closed = true;
    interp.variables.clear();
  }
}
#end
