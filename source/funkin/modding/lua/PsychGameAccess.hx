package funkin.modding.lua;

#if FEATURE_LUA
import funkin.modding.psych.PsychClass;
import funkin.modding.psych.PsychNoteAccess;

/**
 * Reads, changes and creates game objects with the names of Psych Engine.
 */
@:access(funkin.modding.lua.LuaFunctions)
@:access(funkin.modding.lua.PsychLuaFunctions)
class PsychGameAccess
{
  public static final NOT_FOUND:Dynamic = PsychLuaFunctions.NOT_FOUND;

  final manager:LuaScriptManager;

  final isPsych:Bool;

  public function new(manager:LuaScriptManager, isPsych:Bool = false)
  {
    this.manager = manager;
    this.isPsych = isPsych;
  }

  /**
   * One of the maps where Psych Engine 0.7 kept the objects of Lua scripts.
   */
  static function tagged(read:String->Dynamic, drop:String->Bool, keys:Void->Iterator<String>):Dynamic
  {
    return {
      get: (tag:String) -> read(tag) ?? MultiSlice.getGlobal('lua:$tag', null),
      exists: (tag:String) -> read(tag) != null || MultiSlice.hasGlobal('lua:$tag'),
      set: (tag:String, value:Dynamic) -> MultiSlice.setGlobal('lua:$tag', value),
      remove: (tag:String) ->
      {
        if (drop(tag)) return true;
        if (!MultiSlice.hasGlobal('lua:$tag')) return false;
        MultiSlice.removeGlobal('lua:$tag');
        return true;
      },
      keys: keys,
      iterator: () -> [for (tag in keys()) read(tag)].iterator()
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
        get: (name:String) -> manager.variable(name),
        set: (name:String, value:Dynamic) -> MultiSlice.setGlobal('lua:$name', value),
        exists: (name:String) -> manager.hasVariable(name),
        remove: (name:String) -> manager.removeVariable(name)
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
    final idOf = (character:Dynamic) -> character == null ? null : funkin.modding.psych.ModIdClaims.originalId(CHARACTER, Std.string(Reflect.getProperty(character, 'characterId')));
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

  public function create(cl:String, args:Array<Dynamic>):Dynamic
  {
    if (cl == 'Character' || cl == 'objects.Character' || cl == 'funkin.play.character.BaseCharacter')
    {
      final x:Float = LuaFunctions.toFloat(args.length > 0 ? args[0] : 0);
      final y:Float = LuaFunctions.toFloat(args.length > 1 ? args[1] : 0);
      final id:String = args.length > 2 && args[2] != null ? Std.string(args[2]) : 'bf';
      return PsychLuaFunctions.psychCharacter(x, y, id, args.length > 3 && args[3] == true);
    }
    switch (cl)
    {
      case 'PlayState' | 'states.PlayState' if (args.length == 0):
        return new funkin.modding.lua.PsychClasses.PsychNextSong();
      case 'ErrorHandledRuntimeShader' | 'shaders.ErrorHandledShader.ErrorHandledRuntimeShader':
        return new flixel.addons.display.FlxRuntimeShader(args[1], args[2]);
      case 'StrumNote' | 'objects.StrumNote':
        final strum = new funkin.play.notes.StrumlineNote(PsychClasses.noteStyle(manager), args[3] == 1, Std.int(LuaFunctions.toFloat(args[2])) % 4);
        strum.setPosition(LuaFunctions.toFloat(args[0]), LuaFunctions.toFloat(args[1]));
        return strum;
      case 'HealthIcon' | 'objects.HealthIcon':
        final icon = new funkin.play.components.HealthIcon(args[0] == null ? 'face' : Std.string(args[0]), 2);
        icon.autoUpdate = false;
        icon.flipX = args[1] == true;
        return icon;
      case 'ModchartSprite' | 'psychlua.ModchartSprite':
        return new funkin.graphics.FunkinSprite(LuaFunctions.toFloat(args[0]), LuaFunctions.toFloat(args[1]));
      case 'FlxAnimate' | 'PsychFlxAnimate' | 'flxanimate.FlxAnimate' | 'flxanimate.PsychFlxAnimate':
        final sprite:funkin.graphics.FunkinSprite = new funkin.graphics.FunkinSprite(LuaFunctions.toFloat(args[0]), LuaFunctions.toFloat(args[1]));
        if (args[2] != null) sprite.loadTextureAtlas(funkin.modding.psych.PsychImages.key(Std.string(args[2])));
        return sprite;
      default:
    }
    return NOT_FOUND;
  }

  public function gameField(f:String):Dynamic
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
        return tagged(tag -> manager.sprites.get(tag), tag -> manager.sprites.remove(tag), () -> manager.sprites.keys());
      case 'modchartTexts':
        return tagged(tag -> manager.texts.get(tag), tag -> manager.texts.remove(tag), () -> manager.texts.keys());
      case 'modchartTweens':
        return manager.tweens;
      case 'modchartTimers':
        return manager.timers;
      case 'modchartSounds':
        return manager.sounds;
      case 'modchartSaves':
        return @:privateAccess PsychExtraFunctions.saves;
      case 'members' if (isPsych):
        return PsychDrawOrder.members(manager.game);
      case 'insert' if (isPsych):
        return (position:Int, object:flixel.FlxBasic) -> PsychDrawOrder.insert(manager, position, object);
      case 'remove' if (isPsych):
        return (object:flixel.FlxBasic, ?splice:Bool) -> PsychDrawOrder.remove(manager.game, object, splice == true);
      case 'addBehindGF':
        return (object:flixel.FlxBasic) -> PsychDrawOrder.insertBehind(manager.game, manager.game.gf, object);
      case 'addBehindBF':
        return (object:flixel.FlxBasic) -> PsychDrawOrder.insertBehind(manager.game, manager.game.boyfriend, object);
      case 'addBehindDad':
        return (object:flixel.FlxBasic) -> PsychDrawOrder.insertBehind(manager.game, manager.game.dad, object);
      default:
    }
    if (LuaFunctions.gameHasField(manager.game, f)) return NOT_FOUND;
    if (f == 'startedCountdown') return manager.countdownStarted;
    final alias:Dynamic = PsychLuaFunctions.resolveAlias(manager, f);
    if (alias != NOT_FOUND) return Std.isOfType(alias, Array) ? (manager.noteGroup(f) ?? alias) : alias;
    if (manager.replaced.exists(f)) return manager.replaced.get(f);
    final method:Dynamic = PsychGameMethods.find(manager, f);
    if (method != null) return method;
    if (MultiSlice.hasGlobal('lua:$f')) return MultiSlice.getGlobal('lua:$f', null);
    return NOT_FOUND;
  }

  public static function cameraField(camera:flixel.FlxCamera, f:String):Dynamic
  {
    return switch (f)
    {
      case 'setFilters': (list:Null<Array<openfl.filters.BitmapFilter>>) -> camera.filters = list;
      case 'getFilters': () -> camera.filters;
      case '_filters': camera.filters;
      default: NOT_FOUND;
    };
  }

  public function read(o:Dynamic, f:String):Dynamic
  {
    if (o == null) return NOT_FOUND;
    if (o == manager.game)
    {
      final value:Dynamic = gameField(f);
      if (value != NOT_FOUND) return value;
    }
    else if (PsychNoteAccess.isNote(o))
    {
      final value:Dynamic = PsychNoteAccess.get(o, f);
      if (value != PsychNoteAccess.NOT_FOUND) return value;
    }
    else if (Std.isOfType(o, flixel.FlxCamera))
    {
      final value:Dynamic = cameraField(cast o, f);
      if (value != NOT_FOUND) return value;
    }
    else if (Std.isOfType(o, PsychClass)) return (cast o : PsychClass).get(f);
    else if (Std.isOfType(o, flixel.FlxSprite))
    {
      final value:Dynamic = PsychObjectAccess.get(o, f);
      if (value != PsychObjectAccess.NOT_FOUND) return value;
      final method:Dynamic = PsychObjectAccess.method(o, f);
      if (method != null) return method;
    }
    else if (o == funkin.play.PlayState)
    {
      final emulated:Dynamic = PsychLuaFunctions.emulatedClassProperty(manager, 'PlayState', f);
      if (emulated != NOT_FOUND && emulated != null) return emulated;
    }
    return NOT_FOUND;
  }

  public function write(o:Dynamic, f:String, v:Dynamic):Bool
  {
    if (o == null) return false;
    if (o == manager.game && LuaScriptManager.REPLACEABLE.contains(f))
    {
      if (v == null || !Reflect.isFunction(v)) manager.replaced.remove(f);
      else
        manager.replaced.set(f, v);
      return true;
    }
    if (o == manager.game && !LuaFunctions.gameHasField(manager.game, f))
    {
      if (!PsychLuaFunctions.setAlias(manager, f, v)) MultiSlice.setGlobal('lua:$f', v);
      return true;
    }
    if (o == funkin.play.PlayState && PsychLuaFunctions.setEmulatedClassProperty(manager, 'PlayState', f, v)) return true;
    if (PsychNoteAccess.isNote(o) && PsychNoteAccess.set(o, f, v)) return true;
    if (PsychObjectAccess.set(o, f, v)) return true;
    if (f == '_filters' && Std.isOfType(o, flixel.FlxCamera))
    {
      (o : flixel.FlxCamera).filters = v;
      return true;
    }
    return false;
  }
}
#end
