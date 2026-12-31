package funkin.modding.lua;

#if FEATURE_LUA
import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.text.FlxText;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import funkin.graphics.FunkinSprite;
import funkin.modding.events.ScriptEvent;
import funkin.data.song.SongData.SongEventData;
import funkin.play.PlayState;

@:access(funkin.modding.lua.LuaFunctions)
@:access(funkin.play.PlayState)
@:access(funkin.play.notes.Strumline)
class LuaScriptManager
{
  public static final EXTENSIONS:Array<String> = ['.lua', '.luau'#if FEATURE_LUAJ , '.luaj', '.luajx', '.luajxx'#end #if FEATURE_PYTHON , '.py'#end #if FEATURE_JAVASCRIPT , '.js'#end];

  public static final HSCRIPT_EXTENSIONS:Array<String> = ['.hx', '.hscript', '.hxs'];

  public final hscripts:Array<PsychHScript> = [];

  public static var current(default, null):Null<LuaScriptManager> = null;

  public final game:PlayState;

  public final scripts:Array<LuaScript> = [];

  /**
   * Scripts that were running before the song and go on after it.
   */
  public final shared:Array<LuaScript> = [];

  public final sprites:Map<String, FunkinSprite> = [];

  public final texts:Map<String, FlxText> = [];

  public final tweens:Map<String, FlxTween> = [];

  public final timers:Map<String, FlxTimer> = [];

  public final shaderSources:Map<String, {fragment:Null<String>, vertex:Null<String>}> = [];

  public final shaders:Map<String, flixel.addons.display.FlxRuntimeShader> = [];


  public final registeredModifiers:Array<String> = [];

  public var started(default, null):Bool = false;

  public var countdownStarted:Bool = false;

  public final atlasCache:Map<String, flixel.graphics.frames.FlxAtlasFrames> = [];

  public final sounds:Map<String, funkin.audio.FunkinSound> = [];

  public var backLayerCount:Int = 0;

  static var messages:Array<FlxText> = [];

  public static var restarting:Bool = false;

  public static var seenCutscene:Bool = false;

  public final animOffsets:Map<String, Map<String, Array<Float>>> = [];

  public var dialogueCount:Int = 0;

  public var ending(default, null):Bool = false;

  public final psychState:PsychGameState;

  public final globalCallbacks:Map<String, Array<Dynamic>->Dynamic> = [];

  public function new(game:PlayState)
  {
    funkin.modding.psych.PsychHud.PsychHud.timeBarType = 'Time Left';
    this.game = game;
    PsychObjectAccess.clear();
    funkin.modding.psych.PsychUI.reset();
    psychState = new PsychGameState(this);
    if (!restarting) seenCutscene = false;
    restarting = false;
    current = this;
    funkin.modding.psych.PsychImages.forget();
    funkin.modding.psych.PsychNoteFlags.clear();
    LuaScript.onError = (_, text) -> showMessage(text, FlxColor.RED, false);
    extension.language.Language.onChange.add(onLanguageChange);
    lime.system.Lifecycle.onBackground.add(onAppBackground);
    lime.system.Lifecycle.onForeground.add(onAppForeground);
  }

  function setTweensPaused(paused:Bool):Void
  {
    for (tween in tweens)
      if (tween != null) tween.active = !paused;
    for (sprite in sprites)
    {
      if (sprite == null) continue;
      if (paused) flixel.tweens.FlxTween.pauseTweensOf(sprite);
      else
        flixel.tweens.FlxTween.resumeTweensOf(sprite);
    }
    final owned:Array<flixel.util.FlxTimer> = [for (timer in timers) timer];
    if (owned.length == 0) return;
    if (paused) flixel.util.FlxTimer.globalManager.pauseAll(timer -> owned.contains(timer));
    else
      flixel.util.FlxTimer.globalManager.resumeAll(timer -> owned.contains(timer));
  }

  function onLanguageChange(locale:extension.language.Locale):Void
  {
    callAll('onLanguageChange', [(locale : String)]);
  }

  function onAppBackground():Void
  {
    callAll('onAppBackground');
  }

  function onAppForeground(seconds:Float):Void
  {
    callAll('onAppForeground', [seconds]);
  }

  public static function listScriptPaths(folders:Array<String>, ?extensions:Array<String>):Array<String>
  {
    final wanted:Array<String> = extensions ?? EXTENSIONS;
    final result:Array<String> = [];
    final all:Array<String> = openfl.utils.Assets.list();
    for (folder in folders)
    {
      final prefix:String = 'assets/' + (folder.endsWith('/') ? folder : folder + '/');
      final found:Array<String> = [];
      for (path in all)
      {
        if (!path.startsWith(prefix)) continue;
        final rest:String = path.substr(prefix.length);
        if (rest.indexOf('/') >= 0) continue;
        final lower:String = path.toLowerCase();
        if (!wanted.exists(ext -> lower.endsWith(ext))) continue;
        if (!found.contains(path) && !result.contains(path)) found.push(path);
      }
      found.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
      for (path in found) result.push(path);
    }
    return result;
  }

  public function songOwner():Null<String>
  {
    return funkin.modding.core.ModScope.songOwner(game.currentSong?.id);
  }

  public function loadForSong():Void
  {
    #if FEATURE_LUAJ
    funkin.modding.lua.luaj.LuaJGlobals.enterSong(this);
    #end
    final songId:String = game.currentSong?.id ?? '';
    funkin.modding.psych.PsychNoteRules.prepare(game.currentChart?.notes);
    if (PsychLuaFunctions.emulatedClassProperty(this, 'PlayState', 'isPixelStage') == true) funkin.modding.psych.PsychNoteLook.baseScale = 6;
    final stageId:String = game.currentStageId;
    final folders:Array<String> = [];
    if (songId != '')
    {
      folders.push('scripts/songs/$songId');
      folders.push('data/songs/$songId');
      folders.push('data/songs/$songId/scripts');
      folders.push('data/$songId');
    }
    final originalFolder:String = funkin.modding.codename.CodenameSongs.originalFolder(songId);
    if (songId != '' && originalFolder != songId)
    {
      folders.push('data/$originalFolder');
      folders.push('data/songs/$originalFolder');
    }
    final nightmareVision:Bool = funkin.modding.nightmarevision.NightmareVisionMod.anyLoaded();
    if (nightmareVision && songId != '')
    {
      folders.push('songs/$songId');
      if (originalFolder != songId) folders.push('songs/$originalFolder');
    }

    final early:Array<String> = ['scripts', 'data/scripts'];
    if (stageId != '')
    {
      early.push('scripts/stages/$stageId');
      early.push('data/stages/$stageId');
    }
    final earlyFiles:Array<String> = [];
    if (stageId != '') addStageFile(earlyFiles, stageId);
    final earlyLua:Array<String> = songScripts(early, earlyFiles, EXTENSIONS, songId);
    final earlyHx:Array<String> = songScripts(early, earlyFiles, HSCRIPT_EXTENSIONS, songId);

    final lateFiles:Array<String> = [];
    for (name in usedNoteTypes()) lateFiles.push('custom_notetypes/$name');
    for (name in usedEventNames()) lateFiles.push('custom_events/$name');
    final lateLua:Array<String> = songScripts(folders, lateFiles, EXTENSIONS, songId);
    if (nightmareVision)
    {
      for (name in usedNoteTypes()) lateFiles.push('${funkin.modding.nightmarevision.NightmareVisionMod.NOTETYPE_FOLDER}/$name');
      for (name in usedEventNames()) lateFiles.push('${funkin.modding.nightmarevision.NightmareVisionMod.EVENT_FOLDER}/$name');
      for (id in characterIds()) lateFiles.push('${funkin.modding.nightmarevision.NightmareVisionMod.CHARACTER_FOLDER}/$id');
    }
    final lateHx:Array<String> = songScripts(folders, lateFiles, HSCRIPT_EXTENSIONS, songId);

    if (earlyLua.length + earlyHx.length + lateLua.length + lateHx.length > 0) game.refresh();
    loadingEarly = true;
    for (path in earlyLua) startScript(load(path));
    for (path in earlyHx) loadHScript(path, true);
    for (id in songCharacters()) loadCharacterScripts(id);
    if ((scripts.length > 0 || hscripts.length > 0 || lateLua.length > 0 || lateHx.length > 0) && psychHud == null) createHud();
    loadingEarly = false;
    for (path in lateLua) startScript(load(path));
    for (path in lateHx) loadHScript(path, true);
    if (psychHud != null) refreshScore(false, false);
  }

  var loadingEarly:Bool = false;

  function startScript(script:Null<LuaScript>):Void
  {
    if (script != null && !script.closed) script.call('onCreate');
  }

  function songScripts(folders:Array<String>, files:Array<String>, extensions:Array<String>, songId:String):Array<String>
  {
    final folderPaths:Array<String> = listScriptPaths(folders, extensions);
    final paths:Array<String> = [];
    final isEarly:Bool = folders.contains('scripts');
    if (isEarly) for (path in folderPaths) paths.push(path);
    for (file in files)
      for (extension in extensions) addUnique(paths, 'assets/$file$extension');
    if (!isEarly) for (path in folderPaths) if (!paths.contains(path)) paths.push(path);
    return funkin.modding.core.ModScope.filterGlobalScripts(paths, songId);
  }

  function addStageFile(files:Array<String>, stageId:String):Void
  {
    files.push('stages/$stageId');
    #if sys
    final original:String = funkin.modding.psych.ModIdClaims.originalId(STAGE, stageId);
    if (original != stageId) files.push(funkin.modding.psych.ModIdClaims.ownFile(STAGE, stageId, 'assets/stages/$original').substr('assets/'.length));
    #end
  }

  function songCharacters():Array<String>
  {
    final stage = game.currentStage;
    final result:Array<String> = [];
    final push = (id:Null<String>) -> if (id != null && id.length > 0 && !result.contains(id)) result.push(id);
    if (stage != null) for (character in [stage.getGirlfriend(), stage.getDad(), stage.getBoyfriend()]) push(character?.characterId);
    final events = game.currentChart?.events;
    if (events != null) for (event in events) if (event.eventKind == 'ChangeCharacter' && event.value != null) push(Reflect.field(event.value, 'char'));
    return result;
  }

  public function loadCharacterScripts(id:Null<String>):Void
  {
    if (id == null || id.length == 0) return;
    final name:String = funkin.modding.psych.ModIdClaims.originalId(CHARACTER, id);
    final lua:Array<String> = [];
    final hx:Array<String> = [];
    for (extension in EXTENSIONS) addUnique(lua, funkin.modding.psych.ModIdClaims.ownFile(CHARACTER, id, 'assets/characters/$name$extension'));
    for (extension in HSCRIPT_EXTENSIONS) addUnique(hx, funkin.modding.psych.ModIdClaims.ownFile(CHARACTER, id, 'assets/characters/$name$extension'));
    final songId:String = game.currentSong?.id ?? '';
    for (path in lua) if (funkin.modding.core.ModScope.canRunGlobalScript(path, songId) && findScript(path) == null) startScript(load(path));
    for (path in hx) if (funkin.modding.core.ModScope.canRunGlobalScript(path, songId) && findHScript(path) == null) loadHScript(path, true);
  }

  function hudIndex():Int
  {
    var lowest:Int = game.members.length;
    final parts:Array<FlxBasic> = [
      game.healthBarBG, game.healthBar, game.iconP1, game.iconP2, game.scoreText, game.opponentStrumline, game.playerStrumline, psychHud?.scoreTxt,
      psychHud?.timeBar, psychHud?.timeTxt, psychHud?.botplayTxt
    ];
    for (part in parts)
    {
      final index:Int = part == null ? -1 : game.members.indexOf(part);
      if (index >= 0 && index < lowest) lowest = index;
    }
    return lowest;
  }

  public function addInFront(object:FlxBasic):Void
  {
    if (!loadingEarly)
    {
      game.add(object);
      return;
    }
    game.remove(object, true);
    game.insert(hudIndex(), object);
  }

  public function addBehind(object:FlxBasic):Void
  {
    game.remove(object, true);
    final stage = game.currentStage;
    final index:Int = stage == null ? -1 : game.members.indexOf(stage);
    game.insert(index < 0 ? 0 : index, object);
  }

  public function settleOrder():Void
  {
    if (psychHud == null) return;
    var highest:Null<Int> = null;
    for (member in game.members)
    {
      if (member == null) continue;
      if (highest != null && member.zIndex < highest) member.zIndex = highest;
      highest = member.zIndex;
    }
  }

  public function needsFreshState():Bool
  {
    for (script in scripts) if (script.isPsych) return true;
    for (script in hscripts) if (script.isPsych) return true;
    return false;
  }

  function createHud():Void
  {
    final hud = new funkin.modding.psych.PsychHud.PsychHud(game, funkin.modding.psych.PsychDataConverter.isPsychOwner(songOwner()));
    hud.shouldUpdateTime = () -> psychState.flag('updateTime');
    hud.songLength = () -> LuaFunctions.toFloat(psychState.get('songLength'));
    psychHud = hud;
  }

  public var psychHud:Null<funkin.modding.psych.PsychHud.PsychHud> = null;

  public var healthBarBGOwned:Map<String, Bool> = [];

  public var camZoomingMult:Float = 1;

  public function syncHealthBar():Void
  {
    if (psychHud == null) return;
    funkin.modding.psych.PsychHealthBar.attach(game.healthBar, game.healthBarBG, healthBarBGOwned);
  }

  public function loadHScript(path:String, start:Bool = false):Null<PsychHScript>
  {
    var source:Null<String> = null;
    try
    {
      source = openfl.utils.Assets.getText(path);
    }
    catch (e:Dynamic)
    {
      source = null;
    }
    if (source == null) return null;
    final script:PsychHScript = new PsychHScript(this, null, path);
    for (name => value in hscriptGlobals) script.set(name, value);
    if (!script.execute(source)) return null;
    hscripts.push(script);
    if (start)
    {
      if (funkin.modding.nightmarevision.NightmareVisionMod.anyLoaded() && script.exists('onLoad')) script.call('onLoad', []);
      if (script.exists('onCreate')) script.call('onCreate', []);
    }
    return script;
  }

  final hscriptGlobals:Map<String, Dynamic> = [];

  public function findHScript(path:String):Null<PsychHScript>
  {
    final clean:String = path.startsWith('assets/') ? path : 'assets/$path';
    for (script in hscripts)
    {
      if (script.closed) continue;
      if (script.name == path || script.name == clean || script.name == '$clean.hx' || script.name == 'assets/scripts/$path' || script.name == 'assets/scripts/$path.hx') return script;
    }
    return null;
  }

  public function addHScriptFile(path:String):Bool
  {
    final clean:String = path.startsWith('assets/') ? path.substr(7) : path;
    for (candidate in ['assets/$clean', 'assets/$clean.hx', 'assets/scripts/$clean', 'assets/scripts/$clean.hx'])
    {
      if (!openfl.utils.Assets.exists(candidate)) continue;
      if (findHScript(candidate) != null) return false;
      final script:Null<PsychHScript> = loadHScript(candidate, true);
      if (script == null) return false;
      if (started && !script.isPsych) script.call('onCreatePost', []);
      return true;
    }
    return false;
  }

  public function removeHScriptFile(path:String):Bool
  {
    final script:Null<PsychHScript> = findHScript(path);
    if (script == null) return false;
    if (script.exists('onDestroy')) script.call('onDestroy', []);
    hscripts.remove(script);
    return true;
  }

  static final PSYCH_BEAT_CALLBACKS:Array<String> = ['onBeatHit', 'onStepHit', 'onSectionHit'];

  static function isStop(value:Dynamic, psych:Bool):Bool
  {
    return value == LuaScript.FUNCTION_STOP || (value == false && !psych);
  }

  static function excluded(value:Dynamic, excludeValues:Null<Array<Dynamic>>):Bool
  {
    return value == null || (excludeValues == null ? value == LuaScript.FUNCTION_CONTINUE : excludeValues.contains(value));
  }

  public function hasPsychScripts():Bool
  {
    return psychPaths().length > 0;
  }

  function psychPaths():Array<String>
  {
    final result:Array<String> = [for (script in scripts) if (script.isPsych) script.path];
    for (script in hscripts) if (script.isPsych) result.push(script.name);
    return result;
  }

  function callNative(name:String, args:Array<Dynamic>):Dynamic
  {
    final skipped:Array<String> = psychPaths();
    final result:Dynamic = callLuaOnly(name, args, false, skipped);
    if (hscripts.length == 0 || result == LuaScript.FUNCTION_STOP) return result;
    final other:Dynamic = callHScriptOnly(name, args, false, skipped);
    return other == LuaScript.FUNCTION_CONTINUE ? result : other;
  }

  function skipsCallback(psych:Bool, name:String, args:Array<Dynamic>):Bool
  {
    if (!psych || !PSYCH_BEAT_CALLBACKS.contains(name)) return false;
    final value:Dynamic = args[0];
    return Std.isOfType(value, Int) && (value : Int) <= 0;
  }

  public function callLuaOnly(name:String, args:Array<Dynamic>, ignoreStops:Bool = false, ?exclusions:Array<String>, ?excludeValues:Array<Dynamic>,
      raw:Bool = false):Dynamic
  {
    var result:Dynamic = LuaScript.FUNCTION_CONTINUE;
    var i:Int = 0;
    while (i < scripts.length + shared.length)
    {
      final script:LuaScript = i < scripts.length ? scripts[i] : shared[i - scripts.length];
      if (script.closed)
      {
        if (i < scripts.length) scripts.splice(i, 1);
        else
          shared.splice(i - scripts.length, 1);
        continue;
      }
      i++;
      if (exclusions != null && exclusions.contains(script.path)) continue;
      if (skipsCallback(script.isPsych, name, args)) continue;
      var value:Dynamic = script.call(name, args);
      if (!raw && isStop(value, script.isPsych)) value = LuaScript.FUNCTION_STOP;
      if (excluded(value, excludeValues)) continue;
      if (value == LuaScript.FUNCTION_STOP_LUA || value == LuaScript.FUNCTION_STOP_ALL)
      {
        result = value;
        if (ignoreStops) continue;
        break;
      }
      if (raw || result != LuaScript.FUNCTION_STOP) result = value;
    }
    return result;
  }

  public function callHScriptOnly(name:String, args:Array<Dynamic>, ignoreStops:Bool = false, ?exclusions:Array<String>, ?excludeValues:Array<Dynamic>,
      raw:Bool = false):Dynamic
  {
    var result:Dynamic = LuaScript.FUNCTION_CONTINUE;
    var i:Int = 0;
    while (i < hscripts.length)
    {
      final script:PsychHScript = hscripts[i];
      if (script.closed)
      {
        hscripts.splice(i, 1);
        continue;
      }
      i++;
      if (exclusions != null && exclusions.contains(script.name)) continue;
      if (!script.exists(name) || skipsCallback(script.isPsych, name, args)) continue;
      var value:Dynamic = script.call(name, args);
      if (!raw && isStop(value, script.isPsych)) value = LuaScript.FUNCTION_STOP;
      if (excluded(value, excludeValues)) continue;
      if (value == LuaScript.FUNCTION_STOP_HSCRIPT || value == LuaScript.FUNCTION_STOP_ALL)
      {
        result = value;
        if (ignoreStops) continue;
        break;
      }
      if (raw || result != LuaScript.FUNCTION_STOP) result = value;
    }
    return result;
  }

  public function callScripts(name:String, args:Array<Dynamic>, ignoreStops:Bool = false, ?exclusions:Array<String>, ?excludeValues:Array<Dynamic>):Dynamic
  {
    final result:Dynamic = callLuaOnly(name, args, ignoreStops, exclusions, excludeValues, true);
    if (hscripts.length == 0 || !excluded(result, excludeValues)) return result;
    return callHScriptOnly(name, args, ignoreStops, exclusions, excludeValues, true);
  }

  static function addUnique(paths:Array<String>, path:String):Void
  {
    if (!paths.contains(path) && openfl.utils.Assets.exists(path)) paths.push(path);
  }

  function usedEventNames():Array<String>
  {
    final result:Array<String> = [];
    final events = game.currentChart?.events;
    if (events == null) return result;
    for (event in events)
    {
      final value:Dynamic = event.value;
      final name:Dynamic = value == null ? null : (Reflect.field(value, 'psychName') ?? (event.eventKind == 'PsychEvent' ? Reflect.field(value, 'name') : null));
      if (name != null && !result.contains(Std.string(name))) result.push(Std.string(name));
    }
    return result;
  }

  function characterIds():Array<String>
  {
    final stage = game.currentStage;
    if (stage == null) return [];
    final result:Array<String> = [];
    for (character in [stage.getBoyfriend(), stage.getDad(), stage.getGirlfriend()])
    {
      if (character != null && !result.contains(character.characterId)) result.push(character.characterId);
    }
    return result;
  }

  function usedNoteTypes():Array<String>
  {
    final result:Array<String> = [];
    final notes = game.currentChart?.notes;
    if (notes == null) return result;
    for (note in notes)
    {
      final kind:Null<String> = note.kind;
      if (kind != null && kind.length > 0 && !result.contains(kind)) result.push(kind);
    }
    return result;
  }

  public function load(path:String):Null<LuaScript>
  {
    var source:Null<String> = null;
    try
    {
      source = openfl.utils.Assets.getText(path);
    }
    catch (e:Dynamic)
    {
      source = null;
    }
    if (source == null) return null;
    final script:LuaScript = new LuaScript(path, source, bind);
    if (!script.closed) scripts.push(script);
    return script;
  }

  public function bind(script:LuaScript):Void
  {
    script.manager = this;
    LuaFunctions.register(script, this);
    for (name => callback in globalCallbacks) script.addCallback(name, callback);
  }

  public function resolveScriptPath(path:String):Null<String>
  {
    final clean:String = path.startsWith('assets/') ? path.substr(7) : path;
    final candidates:Array<String> = [];
    for (base in [clean, 'scripts/$clean', 'data/scripts/$clean'])
    {
      candidates.push('assets/$base');
      if (!EXTENSIONS.exists(extension -> base.endsWith(extension))) for (extension in EXTENSIONS) candidates.push('assets/$base$extension');
    }
    for (candidate in candidates)
    {
      if (openfl.utils.Assets.exists(candidate)) return candidate;
    }
    return null;
  }

  public function findScript(path:String):Null<LuaScript>
  {
    final resolved:Null<String> = resolveScriptPath(path);
    for (script in scripts)
    {
      if (!script.closed && (script.path == resolved || script.path == path)) return script;
    }
    return null;
  }

  public function addScript(path:String, allowDuplicate:Bool = false):Bool
  {
    final resolved:Null<String> = resolveScriptPath(path);
    if (resolved == null) return false;
    if (!allowDuplicate && findScript(resolved) != null) return false;
    final script:Null<LuaScript> = load(resolved);
    if (script == null || script.closed) return false;
    script.call('onCreate');
    if (started && !script.isPsych) script.call('onCreatePost');
    return true;
  }

  public function removeScript(path:String):Bool
  {
    final script:Null<LuaScript> = findScript(path);
    if (script == null) return false;
    script.call('onDestroy');
    script.close();
    scripts.remove(script);
    return true;
  }

  public function setAll(name:String, value:Dynamic, ?exclusions:Array<String>):Void
  {
    setOnLuas(name, value, exclusions);
    setOnHScripts(name, value, exclusions);
  }

  public function setOnLuas(name:String, value:Dynamic, ?exclusions:Array<String>):Void
  {
    for (script in scripts)
      if (exclusions == null || !exclusions.contains(script.path)) script.set(name, value);
    for (script in shared)
      if (exclusions == null || !exclusions.contains(script.path)) script.set(name, value);
  }

  public function setOnHScripts(name:String, value:Dynamic, ?exclusions:Array<String>):Void
  {
    hscriptGlobals.set(name, value);
    for (script in hscripts)
      if (exclusions == null || !exclusions.contains(script.name)) script.set(name, value);
  }

  public function variable(name:String):Dynamic
  {
    final global:Dynamic = MultiSlice.getGlobal('lua:$name', null);
    if (global != null) return global;
    final sprite:Null<FunkinSprite> = sprites.get(name);
    if (sprite != null) return sprite;
    final text:Null<FlxText> = texts.get(name);
    if (text != null) return text;
    if (name.startsWith('tween_')) return tweens.get(name.substr(6));
    if (name.startsWith('timer_')) return timers.get(name.substr(6));
    if (name.startsWith('sound_')) return sounds.get(name.substr(6));
    return null;
  }

  public function hasVariable(name:String):Bool
  {
    return MultiSlice.hasGlobal('lua:$name') || variable(name) != null;
  }

  public function removeVariable(name:String):Bool
  {
    final existed:Bool = hasVariable(name);
    if (MultiSlice.hasGlobal('lua:$name')) MultiSlice.removeGlobal('lua:$name');
    else if (sprites.exists(name)) sprites.remove(name);
    else
      texts.remove(name);
    return existed;
  }

  public static function cleanTag(tag:Dynamic):String
  {
    final text:String = tag == null ? '' : Std.string(tag);
    return text.trim().replace(' ', '_').replace('.', '');
  }

  public static function tagKey(tag:Dynamic, prefix:String):String
  {
    final text:String = tag == null ? '' : Std.string(tag);
    return cleanTag(text.startsWith(prefix) ? text.substr(prefix.length) : text);
  }

  public function callAll(name:String, ?args:Array<Dynamic>, ?hscriptArgs:Array<Dynamic>):Dynamic
  {
    if (name == 'onCreatePost')
    {
      for (script in scripts) PsychLuaFunctions.updatePositions(script, game);
    }
    final callArgs:Array<Dynamic> = args ?? [];
    final luaResult:Dynamic = callLuaOnly(name, callArgs);
    var result:Dynamic = luaResult;
    final blocked:Bool = luaResult == LuaScript.FUNCTION_STOP || luaResult == LuaScript.FUNCTION_STOP_HSCRIPT || luaResult == LuaScript.FUNCTION_STOP_ALL;
    if (hscripts.length > 0 && !blocked)
    {
      final hscriptResult:Dynamic = callHScriptOnly(name, hscriptArgs ?? callArgs);
      if (hscriptResult != LuaScript.FUNCTION_CONTINUE) result = hscriptResult;
    }
    if (name == 'onCreatePost') started = true;
    return switch (result)
    {
      case LuaScript.FUNCTION_STOP_LUA | LuaScript.FUNCTION_STOP_HSCRIPT | LuaScript.FUNCTION_STOP_ALL: LuaScript.FUNCTION_CONTINUE;
      default: result;
    };
  }

  var currentSection:Int = -1;

  var lastBpm:Float = -1;

  function updateSection(beat:Float):Void
  {
    final index:Int = funkin.modding.psych.PsychSong.indexAt(game, beat);
    if (index < 0 || index == currentSection) return;
    currentSection = index;
    applySection(index);
    callAll('onSectionHit', [index]);
  }

  function applySection(index:Int):Void
  {
    setAll('curSection', index);
    final section = funkin.modding.psych.PsychSong.sectionAt(game, index);
    if (section == null) return;
    final previous = funkin.modding.psych.PsychSong.sectionAt(game, index - 1);
    if (previous != null && previous.mustHit == section.mustHit && previous.gf == section.gf && !game.isCameraOnForcedPos)
      callAll('onMoveCamera', [section.gf ? 'gf' : (section.mustHit ? 'boyfriend' : 'dad')]);
    setAll('mustHitSection', section.mustHit);
    setAll('altAnim', section.alt);
    setAll('gfSection', section.gf);
  }

  final alphaLinked:Array<Bool> = [for (i in 0...8) false];

  public function syncNoteAlpha():Void
  {
    final lines:Array<Null<funkin.play.notes.Strumline>> = [game.playerStrumline, game.opponentStrumline];
    for (index in 0...lines.length)
    {
      final line:Null<funkin.play.notes.Strumline> = lines[index];
      if (line == null || line.strumlineNotes == null) continue;
      final alphas:Array<Float> = [];
      var linked:Bool = false;
      for (direction in 0...4)
      {
        final strum = line.strumlineNotes.members[direction];
        final alpha:Float = strum == null ? 1 : strum.alpha * (strum.visible ? 1 : 0);
        alphas.push(alpha);
        final slot:Int = index * 4 + direction;
        if (alpha < 1) alphaLinked[slot] = true;
        if (alphaLinked[slot]) linked = true;
      }
      if (!linked) continue;
      if (line.notes != null)
      {
        for (note in line.notes.members)
        {
          if (note == null || !note.alive) continue;
          final direction:Int = (note.direction : Int) % 4;
          if (alphaLinked[index * 4 + direction]) note.alpha = alphas[direction];
        }
      }
      if (line.holdNotes != null)
      {
        for (hold in line.holdNotes.members)
        {
          if (hold == null || !hold.alive) continue;
          final direction:Int = (hold.noteDirection : Int) % 4;
          if (alphaLinked[index * 4 + direction]) hold.alpha = alphas[direction] * hold.baseAlpha;
        }
      }
    }
  }

  public function onScriptEvent(event:ScriptEvent):Void
  {
    if (scripts.length == 0 && hscripts.length == 0 && shared.length == 0) return;
    var result:Dynamic = LuaScript.FUNCTION_CONTINUE;
    switch (event.type)
    {
      case UPDATE:
        final update:UpdateScriptEvent = cast event;
        updateShaderTime(update.elapsed);
        updateHolds();
        PsychObjectAccess.update(update.elapsed);
        psychHud?.update(update.elapsed);
        if (scripts.length + hscripts.length + shared.length > 0)
        {
          setAll('cameraX', game.cameraFollowPoint.x);
          setAll('cameraY', game.cameraFollowPoint.y);
        }
        result = callAll('onUpdate', [update.elapsed]);
      case SONG_BEAT_HIT:
        final time:SongTimeScriptEvent = cast event;
        setAll('curBeat', time.beat);
        psychHud?.bopIcons();
        result = callAll('onBeatHit', [time.beat]);
        updateSection(time.beat);
      case SONG_STEP_HIT:
        final time:SongTimeScriptEvent = cast event;
        setAll('curStep', time.step);
        final bpm:Float = Conductor.instance.bpm;
        if (bpm != lastBpm)
        {
          lastBpm = bpm;
          setAll('curBpm', bpm);
          setAll('crochet', Conductor.instance.beatLengthMs);
          setAll('stepCrochet', Conductor.instance.stepLengthMs);
        }
        setAll('curDecStep', Conductor.instance.currentStepTime);
        setAll('curDecBeat', Conductor.instance.currentBeatTime);
        result = callAll('onStepHit', [time.step]);
        if (time.step % Constants.STEPS_PER_BEAT != 0) updateSection(time.step / Constants.STEPS_PER_BEAT);
      case NOTE_HIT:
        final hit:HitNoteScriptEvent = cast event;
        final note = hit.note;
        if (note != null && note.noteData != null)
        {
          final args:Array<Dynamic> = [
            PsychLuaFunctions.noteIndex(game, note),
            note.noteData.getDirection(),
            note.noteData.kind ?? '',
            false,
            hit.judgement ?? ''
          ];
          final pre:Dynamic = note.noteData.getMustHitNote() ? callAll('goodNoteHitPre', args, [note]) : callAll('opponentNoteHitPre', args, [note]);
          result = note.noteData.getMustHitNote() ? callAll('goodNoteHit', args, [note]) : callAll('opponentNoteHit', args, [note]);
          if (pre == LuaScript.FUNCTION_STOP) result = pre;
          if (note.noteData.getMustHitNote()) refreshScore(false);
        }
      case NOTE_INCOMING:
        final incoming:NoteScriptEvent = cast event;
        final note = incoming.note;
        if (note != null && note.noteData != null)
        {
          result = callAll('onSpawnNote', [
            PsychLuaFunctions.noteIndex(game, note),
            note.noteData.getDirection(),
            note.noteData.kind ?? '',
            false,
            note.noteData.time
          ], [note]);
        }
      case NOTE_MISS:
        final miss:NoteScriptEvent = cast event;
        if (miss.note != null && miss.note.noteData != null)
        {
          result = callAll('noteMiss', [
            PsychLuaFunctions.noteIndex(game, miss.note),
            miss.note.noteData.getDirection(),
            miss.note.noteData.kind ?? '',
            false
          ], [miss.note]);
          refreshScore(true);
          if (miss.note.noteData.getMustHitNote() && psychState.flag('instakillOnMiss')) game.health = Constants.HEALTH_MIN;
        }
      case NOTE_GHOST_MISS:
        final ghost:GhostMissNoteScriptEvent = cast event;
        result = callAll('noteMissPress', [(ghost.dir : Int)]);
        if (psychState.flag('instakillOnMiss')) game.health = Constants.HEALTH_MIN;
      case SONG_START:
        ending = false;
        setAll('songLength', FlxG.sound.music?.length ?? 0.0);
        psychHud?.songStarted();
        result = callAll('onSongStart');
      case SONG_END:
        ending = true;
        result = callAll('onEndSong');
      case COUNTDOWN_START:
        result = callAll('onStartCountdown');
        if (result != LuaScript.FUNCTION_STOP) result = callAll('onCountdownStarted');
        if (result != LuaScript.FUNCTION_STOP) seenCutscene = true;
        setAll('startedCountdown', result != LuaScript.FUNCTION_STOP);
        countdownStarted = result != LuaScript.FUNCTION_STOP;
      case COUNTDOWN_STEP:
        final countdown:CountdownScriptEvent = cast event;
        final step:String = Std.string(countdown.step);
        final index:Int = PsychLuaFunctions.countdownIndex(step);
        psychState.setCountdownGraphic(index, funkin.play.Countdown.graphic);
        result = callAll('onCountdownTick', [index, step], [index, index]);
      case PAUSE:
        setTweensPaused(true);
        result = psychState.flag('canPause') ? callAll('onPause') : LuaScript.FUNCTION_STOP;
        if (result == LuaScript.FUNCTION_STOP) setTweensPaused(false);
      case RESUME:
        setTweensPaused(false);
        result = callAll('onResume');
      case GAME_OVER:
        setAll('inGameOver', true);
        result = callAll('onGameOver');
      case SONG_RETRY:
        result = callAll('onRestart');
      case SONG_EVENT:
        final songEvent:SongEventScriptEvent = cast event;
        final data = songEvent.eventData;
        if (data != null)
        {
          final value:Dynamic = data.value;
          final psychName:Dynamic = value == null ? null : Reflect.field(value, 'psychName') ?? (data.eventKind == 'PsychEvent' ? Reflect.field(value, 'name') : null);
          if (psychName != null)
          {
            final first:Dynamic = Reflect.field(value, 'psychValue1') ?? Reflect.field(value, 'value1') ?? '';
            final second:Dynamic = Reflect.field(value, 'psychValue2') ?? Reflect.field(value, 'value2') ?? '';
            result = callAll('onEvent', [Std.string(psychName), Std.string(first), Std.string(second), data.time]);
          }
          else
          {
            result = callNative('onEvent', [data.eventKind, data.value, data.time]);
          }
          if (data.eventKind == 'FocusCamera' && value != null)
          {
            final target:Int = Std.int(funkin.modding.psych.PsychChartConverter.toFloat(Reflect.field(value, 'char'), -1));
            final focus:Null<String> = switch (target)
            {
              case 0: 'boyfriend';
              case 1: 'dad';
              case 2: 'gf';
              default: null;
            };
            if (focus != null)
            {
              callAll('onMoveCamera', [focus]);
            }
          }
        }
      default:
    }
    if (result == LuaScript.FUNCTION_STOP && event.cancelable) event.cancel();
  }

  final holdSteps:haxe.ds.ObjectMap<Dynamic, Int> = new haxe.ds.ObjectMap();

  function hasCallback(name:String):Bool
  {
    for (script in scripts) if (!script.closed && script.exists(name)) return true;
    for (script in hscripts) if (!script.closed && script.exists(name)) return true;
    return false;
  }

  function updateHolds():Void
  {
    final position:Float = Conductor.instance.songPosition;
    for (strumline in [game.playerStrumline, game.opponentStrumline])
    {
      if (strumline == null || strumline.holdNotes == null) continue;
      for (hold in strumline.holdNotes.members)
      {
        if (hold == null || !hold.alive || !hold.hitNote || hold.missedNote || hold.noteData == null) continue;
        final data = hold.noteData;
        final player:Bool = data.getMustHitNote();
        final name:String = player ? 'goodNoteHit' : 'opponentNoteHit';
        final stepLength:Float = Math.max(1, Conductor.instance.stepLengthMs);
        final total:Int = Math.round(data.length / stepLength);
        final passed:Int = Std.int(Math.min(total, Math.floor((position - data.time) / stepLength) + 1));
        final key:Dynamic = data;
        var step:Int = holdSteps.get(key) ?? 0;
        if (step >= passed) continue;
        holdSteps.set(key, passed);
        if (!hasCallback(name)) continue;
        while (step < passed)
        {
          final piece:Dynamic = {
            _note: data,
            strumTime: data.time + step * stepLength,
            noteData: data.getDirection(),
            mustPress: player,
            noteType: data.kind ?? '',
            isSustainNote: true,
            sustainLength: 0,
            parent: {_note: data}
          };
          callAll(name, [0, data.getDirection(), data.kind ?? '', true], [piece]);
          step++;
        }
      }
    }
  }

  var pushedEvents:Null<Array<SongEventData>> = null;

  final earlyApplied:Array<SongEventData> = [];

  public function pushEvents(events:Null<Array<SongEventData>>, force:Bool = false):Void
  {
    if (events == null || (scripts.length == 0 && hscripts.length == 0)) return;
    if (!force && pushedEvents == events) return;
    pushedEvents = events;
    var moved:Bool = false;
    for (data in events)
    {
      final value:Dynamic = data.value;
      final psychName:Dynamic = value == null ? null : Reflect.field(value, 'psychName') ?? (data.eventKind == 'PsychEvent' ? Reflect.field(value, 'name') : null);
      final name:String = psychName != null ? Std.string(psychName) : data.eventKind;
      final first:String = value == null ? '' : Std.string(Reflect.field(value, 'psychValue1') ?? Reflect.field(value, 'value1') ?? '');
      final second:String = value == null ? '' : Std.string(Reflect.field(value, 'psychValue2') ?? Reflect.field(value, 'value2') ?? '');
      final args:Array<Dynamic> = [name, first, second, data.time];
      if (psychName == null) callNative('onEventPushed', args);
      else
        callAll('onEventPushed', args);
      final early:Dynamic = psychName == null ? callNative('eventEarlyTrigger', args) : callAll('eventEarlyTrigger', args);
      var offset:Float = Std.isOfType(early, Float) || Std.isOfType(early, Int) ? (early : Float) : 0;
      if (offset == 0 && name == 'Kill Henchmen') offset = 280;
      if (offset != 0 && !Math.isNaN(offset) && !earlyApplied.contains(data))
      {
        earlyApplied.push(data);
        data.time -= offset;
        moved = true;
      }
    }
    if (moved) haxe.ds.ArraySort.sort(events, (a, b) -> Reflect.compare(a.time, b.time));
  }

  public static final REPLACEABLE:Array<String> = ['updateScore', 'updateScoreText', 'fullComboFunction', 'updateIconsScale', 'updateIconsPosition'];

  public final replaced:Map<String, Dynamic> = [];

  public final ratings:Map<String, Dynamic> = [];

  function callReplaced(name:String, args:Array<Dynamic>):Bool
  {
    final func:Dynamic = replaced.get(name);
    if (func == null) return false;
    try
    {
      Reflect.callMethod(null, func, args);
    }
    catch (e:Dynamic)
    {
      replaced.remove(name);
      showMessage('$name: $e', FlxColor.RED);
    }
    return true;
  }

  public function pushScore():Void
  {
    psychState.syncRatings();
    for (name => value in PsychLuaFunctions.scoreValues(this))
    {
      for (script in scripts) if (!script.closed) script.set(name, value);
      for (script in hscripts) if (!script.closed) script.set(name, value);
    }
  }

  public function onSongReset():Void
  {
    if (psychHud != null || scripts.length > 0 || hscripts.length > 0) refreshScore(false, false);
  }

  public function refreshScore(miss:Bool, bop:Bool = true):Void
  {
    pushScore();
    if (callAll('onRecalculateRating') != LuaScript.FUNCTION_STOP)
    {
      ratings.clear();
      callReplaced('fullComboFunction', []);
    }
    pushScore();
    if (!callReplaced('updateScore', [miss, bop])) updateScoreNow(miss, bop);
  }

  public function updateScoreNow(miss:Bool, bop:Bool = true):Void
  {
    if (callAll('preUpdateScore', [miss]) == LuaScript.FUNCTION_STOP) return;
    updateScoreText();
    if (!miss && bop && !game.isBotPlayMode) scoreBop();
    callAll('onUpdateScore', [miss]);
  }

  public function updateScoreText():Void
  {
    if (!callReplaced('updateScoreText', [])) psychHud?.updateScore(this);
  }

  public function scoreBop():Void
  {
    if (PsychLuaFunctions.emulatedClassProperty(this, 'ClientPrefs', 'data.scoreZoom') == true) psychHud?.scoreBop();
  }

  public function updateIcons(elapsed:Float):Void
  {
    if (psychHud == null || !psychHud.ownsIcons) return;
    psychHud.prepareIcons();
    if (!callReplaced('updateIconsScale', [elapsed])) psychHud.scaleIcons(elapsed);
    if (!callReplaced('updateIconsPosition', [])) psychHud.placeIcons();
  }

  public function getCamera(name:Null<String>):FlxCamera
  {
    return switch ((name ?? '').toLowerCase())
    {
      case 'hud' | 'camhud': game.camHUD;
      case 'other' | 'camother' | 'cutscene' | 'camcutscene': game.camCutscene;
      default:
        final custom:Dynamic = name == null ? null : variable(name);
        Std.isOfType(custom, FlxCamera) ? custom : game.camGame;
    };
  }

  public static function showMessage(text:String, color:FlxColor, log:Bool = true):Void
  {
    if (log)
    {
      if (color == FlxColor.RED) lime.utils.Log.warn('[Script] $text');
      else
        lime.utils.Log.info('[Script] $text');
    }
    final state:Null<PlayState> = PlayState.instance;
    if (state == null || state.camCutscene == null) return;
    for (message in messages) message.y += 22;
    final message:FlxText = new FlxText(10, 10, FlxG.width - 20, text, 16);
    message.setFormat(funkin.assets.Paths.font('ui/fonts/VCR OSD Mono'), 16, color, LEFT, OUTLINE, FlxColor.BLACK);
    message.scrollFactor.set();
    message.cameras = [state.camCutscene];
    state.add(message);
    messages.push(message);
    FlxTween.tween(message, {alpha: 0}, 1.5, {
      startDelay: 5,
      onComplete: _ ->
      {
        messages.remove(message);
        state.remove(message, true);
        message.destroy();
      }
    });
    while (messages.length > 12)
    {
      final old:FlxText = messages.shift();
      state.remove(old, true);
      old.destroy();
    }
  }

  function updateShaderTime(elapsed:Float):Void
  {
    for (shader in shaders)
    {
      try
      {
        shader.advanceTime(elapsed);
      }
      catch (e:Dynamic) {}
    }
  }

  final noteGroups:Map<String, funkin.modding.psych.PsychNoteGroup> = [];

  /**
   * One of the note groups that `PlayState` has in Psych Engine, or `null` when the name is not one of them.
   */
  public function noteGroup(name:String):Null<funkin.modding.psych.PsychNoteGroup>
  {
    final existing:Null<funkin.modding.psych.PsychNoteGroup> = noteGroups.get(name);
    if (existing != null) return existing;
    final both = () -> [game.opponentStrumline, game.playerStrumline];
    final layers:Null<Void->Array<FlxBasic>> = switch (name)
    {
      case 'playerStrums': () -> [game.playerStrumline?.strumlineNotes];
      case 'opponentStrums': () -> [game.opponentStrumline?.strumlineNotes];
      case 'strumLineNotes': () -> [for (line in both()) line?.strumlineNotes];
      case 'grpNoteSplashes': () -> [for (line in both()) line?.noteSplashes];
      case 'notes':
        () ->
        {
          final result:Array<FlxBasic> = [];
          for (line in both())
          {
            result.push(line?.notes);
            result.push(line?.holdNotes);
          }
          return result;
        };
      default: null;
    };
    if (layers == null) return null;
    final created = new funkin.modding.psych.PsychNoteGroup(() -> PsychLuaFunctions.resolveAlias(this, name) ?? [], layers, object ->
    {
      psychState.get('noteGroup').add(object);
      return object;
    });
    noteGroups.set(name, created);
    return created;
  }

  public function destroy():Void
  {
    for (frames in atlasCache)
    {
      if (frames != null && frames.parent != null) frames.parent.destroyOnNoUse = true;
    }
    atlasCache.clear();
    #if FEATURE_LUAJ
    funkin.modding.lua.luaj.LuaJGlobals.leaveSong(this);
    #end
    callAll('onDestroy');
    psychHud?.destroy();
    psychHud = null;
    extension.language.Language.onChange.remove(onLanguageChange);
    lime.system.Lifecycle.onBackground.remove(onAppBackground);
    lime.system.Lifecycle.onForeground.remove(onAppForeground);
    hscripts.resize(0);
    hscriptGlobals.clear();
    holdSteps.clear();
    globalCallbacks.clear();
    animOffsets.clear();
    for (sound in sounds) sound.stop();
    sounds.clear();
    for (name in registeredModifiers) funkin.play.modchart.ModchartManager.unregisterModifier(name);
    registeredModifiers.resize(0);
    for (script in scripts) script.close();
    scripts.resize(0);
    for (tween in tweens) tween.cancel();
    for (timer in timers) timer.cancel();
    tweens.clear();
    timers.clear();
    sprites.clear();
    texts.clear();
    shaders.clear();
    shaderSources.clear();
    replaced.clear();
    messages = [];
    noteGroups.clear();
    PsychClasses.restoreDisplay();
    funkin.modding.psych.PsychSong.clear();
    if (current == this) current = null;
  }
}
#end
