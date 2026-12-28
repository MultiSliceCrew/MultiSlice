package funkin.modding.lua.luaj;

#if FEATURE_LUAJ
import flixel.FlxG;
import funkin.modding.lua.LuaScript.LuaCallback;
import funkin.modding.lua.LuaScript.LuaFunctionCallback;
import funkin.modding.lua.LuaScript.LuaMulti;
import funkin.modding.menu.MenuScripts;
import funkin.modding.psych.PsychClass;
import funkin.modding.security.ScriptAccess;
import funkin.play.PlayState;
import luaj.LuaJ;
import luaj.LuaJValues;
import polymod.hscript._internal.PolymodStaticAbstractReference;

using StringTools;

/**
 * Runs a LuaJ script with the functions, the objects and the classes that the other scripts of the game have.
 */
@:access(funkin.modding.lua.LuaScript)
@:access(funkin.modding.lua.LuaFunctions)
@:access(funkin.modding.lua.LuaScriptManager)
class LuaJRuntime extends LuaJ
{
  static final PSYCH_CONSTRUCTORS:Map<String, String> = [
    'funkin.play.notes.StrumlineNote' => 'StrumNote',
    'funkin.play.components.HealthIcon' => 'HealthIcon',
    'funkin.play.character.BaseCharacter' => 'Character',
    'animate.FlxAnimate' => 'FlxAnimate'
  ];

  static final QUIET_EVENTS:Array<String> = ['onUpdate', 'onUpdatePost', 'onSpawnNote'];

  static final SHOWN_ERRORS:Int = 6;

  static var ready:Bool = false;

  public final owner:LuaScript;

  public var modchartLink(default, null):Null<LuaJModchart> = null;

  var access:Null<PsychGameAccess> = null;

  var evaluating:Null<Array<String>> = null;

  final reported:Map<String, Bool> = [];

  final cached:Map<String, Dynamic> = [];

  final added:Array<flixel.FlxBasic> = [];

  var reportedCount:Int = 0;

  public static function init():Void
  {
    if (ready) return;
    ready = true;
    LuaJ.timeout = 10;
    LuaJ.memoryLimit = #if mobile 192 #else 512 #end;
    LuaJ.onPrint = (script, text) -> runtime(script).say(text);
    LuaJ.onError = (script, message) -> runtime(script).fail(message);
    LuaJ.onWarning = (script, message) -> runtime(script).fail(message);
    LuaJ.fileFinder = (script, name) -> runtime(script).locate(name);
    LuaJ.fileReader = path -> openfl.utils.Assets.getText(path);
    LuaJ.filePath = (_, path, write) -> !write && LuaJ.isInside(path) ? path : null;
    LuaJ.modchart = script -> runtime(script).modchartTarget();
    LuaJ.modchartNames = LuaJModchart.names;
    LuaJ.easeOf = LuaJModchart.easeOf;
    LuaJ.chartReader = (_, path, difficulty) -> LuaJChart.read(path, difficulty);
    #if FEATURE_FOXLITE
    LuaJ.function3D = LuaJ3D.find;
    #end
    extension.language.Language.onChange.add(_ -> updateLanguage());
    updateLanguage();
  }

  static inline function runtime(script:LuaJ):LuaJRuntime
  {
    return cast script;
  }

  static function updateLanguage():Void
  {
    final locale:String = (extension.language.Language.current : String) ?? 'en';
    LuaJ.language = locale.startsWith('pt') ? 'pt' : (locale.startsWith('es') ? 'es' : 'en');
  }

  public static function isLuaJ(path:String):Bool
  {
    return LuaJ.isLuaJ(path);
  }

  public function new(owner:LuaScript, path:String, source:String)
  {
    init();
    this.owner = owner;
    super(path, source);
  }

  var manager(get, never):Null<LuaScriptManager>;

  function get_manager():Null<LuaScriptManager>
  {
    return owner.manager;
  }

  var menu(get, never):Null<MenuScripts>;

  inline function get_menu():Null<MenuScripts>
  {
    return owner.menu;
  }

  function gameAccess():Null<PsychGameAccess>
  {
    final target:Null<LuaScriptManager> = manager;
    if (target == null) return null;
    if (access == null) access = new PsychGameAccess(target, owner.isPsych);
    return access;
  }

  function say(text:String):Void
  {
    final print:Null<Array<Dynamic>->Dynamic> = owner.getCallback('print');
    if (print != null) print([text]);
    else
      owner.reportPrint([text]);
  }

  function fail(message:String):Void
  {
    if (evaluating != null)
    {
      evaluating.push(message);
      return;
    }
    final isNew:Bool = !reported.exists(message) && reportedCount < SHOWN_ERRORS;
    if (isNew)
    {
      reported.set(message, true);
      reportedCount++;
    }
    owner.reportError(readable(message), isNew);
    if (memoryKB() >= LuaJ.memoryLimit * 1024 && LuaJ.memoryLimit > 0) owner.close();
  }

  static function readable(message:String):String
  {
    return message.replace('assets/', '');
  }

  /**
   * Runs an event of the game: moves the waits of the script and calls its function.
   */
  public function event(name:String, args:Array<Dynamic>):Dynamic
  {
    if (destroyed) return LuaScript.FUNCTION_CONTINUE;
    if (name == 'onUpdate' && args.length > 0)
    {
      final elapsed:Float = LuaFunctions.toFloat(args[0]);
      if (modchartLink != null) modchartLink.update();
      update(elapsed);
      if (destroyed) return LuaScript.FUNCTION_CONTINUE;
    }
    final result:Dynamic = exists(name) ? unwrap(call(name, args)) : null;
    if (modchartLink != null) modchartLink.flush();
    if (!destroyed && !QUIET_EVENTS.contains(name)) announce(name, args);
    return result ?? LuaScript.FUNCTION_CONTINUE;
  }

  function announce(name:String, args:Array<Dynamic>):Void
  {
    final value:Dynamic = args.length > 0 ? args[0] : null;
    switch (name)
    {
      case 'onBeatHit':
        signal('beat', value);
      case 'onStepHit':
        signal('step', value);
      default:
    }
    signal(name, value);
    if (name.length > 2 && name.startsWith('on')) signal(name.charAt(2).toLowerCase() + name.substr(3), value);
  }

  public function evaluate(source:String):{value:Dynamic, error:Null<String>}
  {
    evaluating = [];
    final value:Dynamic = eval(source);
    final errors:Array<String> = evaluating;
    evaluating = null;
    return {value: value, error: errors.length == 0 ? null : readable(errors.join('\n'))};
  }

  function modchartTarget():Null<LuaJModchart>
  {
    final target:Null<LuaScriptManager> = manager;
    if (target == null || !target.started || target.game.playerStrumline == null) return null;
    if (modchartLink == null) modchartLink = new LuaJModchart(target.game);
    return modchartLink;
  }

  /**
   * Forgets what the script took from the last menu or song, so it finds it again in the new one.
   */
  public function rebind():Void
  {
    if (modchartLink != null) modchartLink.destroy();
    modchartLink = null;
    access = null;
    added.resize(0);
    for (name => value in cached)
      if (get(name) == value) set(name, null);
    cached.clear();
  }

  function track(object:Null<flixel.FlxBasic>):Null<flixel.FlxBasic>
  {
    if (owner.isGlobal && object != null && !added.contains(object)) added.push(object);
    return object;
  }

  /**
   * Takes out what a global script put in the current menu or song, before it is loaded again.
   */
  public function removeAdded():Void
  {
    final scripts:Null<LuaScriptManager> = manager;
    for (object in added)
    {
      if (object.container != null) object.container.remove(object, true);
      else if (scripts != null) PsychDrawOrder.remove(scripts.game, object, true);
    }
    added.resize(0);
  }

  function remember(name:String, value:Dynamic):Dynamic
  {
    if (owner.isGlobal) cached.set(name, value);
    return fixed(value);
  }

  override function findGlobal(name:String):Dynamic
  {
    if (owner.getCallback(name) != null)
    {
      final type:Dynamic = classValue(name);
      return type ?? remember(name, bindCallback(name));
    }
    final helper:Dynamic = helperOf(name);
    if (helper != null) return remember(name, helper);
    final value:Dynamic = gameValue(name) ?? (name == 'bf' ? gameValue('boyfriend') : null);
    return value ?? classValue(name);
  }

  function bindCallback(name:String):Dynamic
  {
    return tableFunction(Reflect.makeVarArgs(args -> runCallback(name, args)));
  }

  function runCallback(name:String, args:Array<Dynamic>):Dynamic
  {
    final callback:Null<Array<Dynamic>->Dynamic> = owner.getCallback(name);
    if (callback == null || owner.closed) return null;
    try
    {
      return unwrap(callback(args));
    }
    catch (e:Dynamic)
    {
      fail('$name: $e');
      return null;
    }
  }

  static function unwrap(value:Dynamic):Dynamic
  {
    if (value == null) return null;
    if (Std.isOfType(value, LuaMulti)) return new LuaJValues([for (item in (cast value : LuaMulti).values) unwrap(item)]);
    if (Std.isOfType(value, hxluajit.wrapper.LuaObject.LuaObjectRef)) return (cast value : hxluajit.wrapper.LuaObject.LuaObjectRef).object;
    if (Std.isOfType(value, LuaFunctionCallback)) return (cast value : LuaFunctionCallback).fn;
    return value;
  }

  function helperOf(name:String):Dynamic
  {
    if (name == 'json' && owner.getCallback('jsonEncode') != null)
      return {encode: bindCallback('jsonEncode'), decode: bindCallback('jsonDecode')};
    if (name == 'makeText') return (x:Float, y:Float, width:Float, text:String, size:Int = 16) -> new flixel.text.FlxText(x, y, width, text, size);
    final scripts:Null<LuaScriptManager> = manager;
    if (scripts != null)
    {
      final game:PlayState = scripts.game;
      return switch (name)
      {
        case 'add': (object:flixel.FlxBasic) ->
          {
            scripts.addInFront(object);
            return track(object);
          };
        case 'insert': (position:Int, object:flixel.FlxBasic) -> track(PsychDrawOrder.insert(scripts, position, object));
        case 'remove': (object:flixel.FlxBasic, splice:Bool = false) -> PsychDrawOrder.remove(game, object, splice);
        case 'addBehindGF': (object:flixel.FlxBasic) -> PsychDrawOrder.insertBehind(game, game.gf, object);
        case 'addBehindBF': (object:flixel.FlxBasic) -> PsychDrawOrder.insertBehind(game, game.boyfriend, object);
        case 'addBehindDad': (object:flixel.FlxBasic) -> PsychDrawOrder.insertBehind(game, game.dad, object);
        case 'Countdown': {THREE: 0, TWO: 1, ONE: 2, GO: 3, START: 4};
        default: null;
      };
    }
    final state:Null<flixel.FlxState> = stateOf();
    if (state == null) return null;
    return switch (name)
    {
      case 'add': (object:flixel.FlxBasic) -> track(stateOf()?.add(object));
      case 'insert': (position:Int, object:flixel.FlxBasic) -> track(stateOf()?.insert(position, object));
      case 'remove': (object:flixel.FlxBasic, splice:Bool = true) -> stateOf()?.remove(object, splice);
      default: null;
    };
  }

  function stateOf():Null<flixel.FlxState>
  {
    final scripts:Null<MenuScripts> = menu;
    final state:Null<flixel.FlxState> = scripts == null ? FlxG.state : (scripts.destroyed ? null : scripts.state);
    return state == null || state.members == null ? null : state;
  }

  function gameValue(name:String):Dynamic
  {
    final scripts:Null<LuaScriptManager> = manager;
    final target:Null<PsychGameAccess> = gameAccess();
    if (scripts != null && target != null)
    {
      final value:Dynamic = target.gameField(name);
      if (value != PsychGameAccess.NOT_FOUND)
      {
        isField = true;
        return value;
      }
      if (LuaFunctions.gameHasField(scripts.game, name) && ScriptAccess.allows(scripts.game, name))
      {
        isField = true;
        return Reflect.getProperty(scripts.game, name);
      }
      return scripts.variable(name);
    }
    final state:Null<flixel.FlxState> = stateOf();
    if (name == 'game' || name == 'state') return state;
    final object:Null<flixel.FlxBasic> = menu?.getObject(name);
    if (object != null) return object;
    if (state == null || !hasField(state, name)) return null;
    isField = true;
    return read(state, name);
  }

  override function isGameField(name:String):Bool
  {
    final scripts:Null<LuaScriptManager> = manager;
    final target:Null<PsychGameAccess> = gameAccess();
    if (scripts != null && target != null) return LuaFunctions.gameHasField(scripts.game, name)
      || PsychLuaFunctions.resolveAlias(scripts, name) != PsychLuaFunctions.NOT_FOUND;
    final state:Null<flixel.FlxState> = stateOf();
    return state != null && hasField(state, name);
  }

  override function assignGlobal(name:String, value:Dynamic):Bool
  {
    final target:Dynamic = manager != null ? manager.game : stateOf();
    if (target == null) return false;
    write(target, name, value);
    return true;
  }

  override function classValue(name:String):Dynamic
  {
    final first:Null<Int> = name.charCodeAt(0);
    if (first == null || first < 'A'.code || first > 'Z'.code) return null;
    final found:Dynamic = typeOf(name);
    return found == null ? null : remember(name, found);
  }

  override function importType(name:String):Dynamic
  {
    if (name == null) return null;
    final found:Dynamic = typeOf(name);
    if (found == null && ScriptAccess.isBlocked(ScriptAccess.fullName(name))) throw 'class \'$name\' is blocked for scripts';
    return found;
  }

  function typeOf(name:String):Dynamic
  {
    final scripts:Null<LuaScriptManager> = manager;
    if (scripts != null)
    {
      final emulated:Null<PsychClass> = PsychClasses.of(scripts, owner.ownerMod).find(name);
      if (emulated != null) return emulated;
    }
    return ScriptAccess.findType(PsychLuaFunctions.CLASS_ALIASES.get(name) ?? name);
  }

  override function read(target:Dynamic, name:String):Dynamic
  {
    if (Std.isOfType(target, PolymodStaticAbstractReference)) return readAbstract(cast target, name);
    if (!ScriptAccess.allows(target, name)) throw 'field \'$name\' is blocked for scripts';
    if (Std.isOfType(target, PsychClass))
    {
      final psych:PsychClass = cast target;
      return name == 'new' && psych.canCreate() ? Reflect.makeVarArgs(args -> psych.create(args)) : psych.get(name);
    }
    final value:Dynamic = gameAccess()?.read(target, name) ?? PsychGameAccess.NOT_FOUND;
    return value != PsychGameAccess.NOT_FOUND ? value : Reflect.getProperty(target, name);
  }

  static function readAbstract(reference:PolymodStaticAbstractReference, name:String):Dynamic
  {
    if (name == 'new') return Reflect.makeVarArgs(args -> reference.instantiate(args));
    try
    {
      return reference.getField(name);
    }
    catch (e:Dynamic)
    {
      if (Std.string(e).indexOf('blacklisted') >= 0) throw e;
      return null;
    }
  }

  override function write(target:Dynamic, name:String, value:Dynamic):Void
  {
    if (!ScriptAccess.allows(target, name)) throw 'field \'$name\' is blocked for scripts';
    if (Std.isOfType(target, PolymodStaticAbstractReference))
    {
      (cast target : PolymodStaticAbstractReference).setField(name, value);
      return;
    }
    if (Std.isOfType(target, PsychClass))
    {
      (cast target : PsychClass).set(name, value);
      return;
    }
    final psych:Null<PsychGameAccess> = gameAccess();
    if (psych != null && psych.write(target, name, value)) return;
    if (name == 'blend' && Std.isOfType(value, String))
    {
      final mode:openfl.display.BlendMode = (value : String).toLowerCase();
      value = mode;
    }
    Reflect.setProperty(target, name, value);
  }

  override function instantiate(type:Dynamic, args:Array<Dynamic>):Dynamic
  {
    final psych:Null<PsychGameAccess> = gameAccess();
    final name:Null<String> = Std.isOfType(type, Class) ? Type.getClassName(type) : null;
    if (psych != null && name != null)
    {
      final alias:Null<String> = PSYCH_CONSTRUCTORS.get(name);
      if (alias != null) return psych.create(alias, args);
    }
    return Type.createInstance(type, args);
  }

  override function callValue(target:Dynamic, args:Array<Dynamic>):Dynamic
  {
    if (Std.isOfType(target, PsychClass) && (cast target : PsychClass).canCreate()) return (cast target : PsychClass).create(args);
    if (Std.isOfType(target, PolymodStaticAbstractReference))
    {
      final reference:PolymodStaticAbstractReference = cast target;
      final isColor:Bool = args.length == 1 && Std.isOfType(args[0], String) && reference.absName.endsWith('FlxColor');
      return isColor ? LuaFunctions.parseColor(args[0], flixel.util.FlxColor.WHITE) : reference.instantiate(args);
    }
    return super.callValue(target, args);
  }

  override public function destroy():Void
  {
    if (modchartLink != null) modchartLink.destroy();
    modchartLink = null;
    super.destroy();
  }

  override function knownNames():Array<String>
  {
    return [for (name in owner.callbackNames.keys()) name];
  }

  function locate(name:String):Null<String>
  {
    if (name == null || name.length == 0 || name.indexOf('..') >= 0) return null;
    final folder:String = haxe.io.Path.directory(origin);
    final clean:String = name.startsWith('assets/') ? name.substr('assets/'.length) : name;
    for (candidate in [folder.length > 0 ? '$folder/$clean' : clean, 'assets/scripts/$clean', 'assets/$clean', 'assets/data/scripts/$clean'])
    {
      if (openfl.utils.Assets.exists(candidate)) return candidate;
    }
    return null;
  }
}
#end
