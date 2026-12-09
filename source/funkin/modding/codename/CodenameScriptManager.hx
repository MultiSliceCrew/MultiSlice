package funkin.modding.codename;

import flixel.util.FlxColor;
import funkin.modding.codename.CodenameEvents;
import funkin.modding.codename.CodenameScript;
import funkin.modding.codename.CodenameSongs.CodenameSongInfo;
import funkin.modding.events.ScriptEvent;
import funkin.play.PlayState;
import funkin.play.character.BaseCharacter;

using StringTools;

class CodenameScriptManager
{
  public static final EXTENSIONS:Array<String> = ['.hx', '.hscript', '.hxs'];

  public static var current(default, null):Null<CodenameScriptManager> = null;

  public final game:PlayState;

  public final info:CodenameSongInfo;

  public final scripts:Array<CodenameScript> = [];

  final loaded:Array<String> = [];

  final shared:Map<String, Dynamic> = [];

  var strumLines:Null<CodenameStrumLines> = null;

  var camZooming:Bool = true;

  var zoomStrength:Float = 1;

  var savedZoomRate:Float = 4;

  final characterScripts:Map<BaseCharacter, Array<CodenameScript>> = [];

  var cameraTarget:Int = -1;

  var cameraOffsetX:Float = 0;

  var cameraOffsetY:Float = 0;

  var animDepth:Int = 0;

  final drawEvent:CodenameEvent = new CodenameEvent();

  final cameraPoint:flixel.math.FlxPoint = flixel.math.FlxPoint.get();

  public static function forGame(game:PlayState):Null<CodenameScriptManager>
  {
    final info:Null<CodenameSongInfo> = CodenameSongs.getInfo(game.currentSong?.id);
    if (info == null) return null;
    return new CodenameScriptManager(game, info);
  }

  public function new(game:PlayState, info:CodenameSongInfo)
  {
    this.game = game;
    this.info = info;
    current = this;
  }

  static function report(text:String):Void
  {
    #if FEATURE_LUA
    funkin.modding.lua.LuaScriptManager.showMessage(text, FlxColor.RED);
    #else
    lime.utils.Log.warn(text);
    #end
  }

  static function listFolder(folder:String):Array<String>
  {
    final prefix:String = 'assets/' + (folder.endsWith('/') ? folder : folder + '/');
    final result:Array<String> = [];
    for (path in openfl.utils.Assets.list())
    {
      if (!path.startsWith(prefix)) continue;
      if (path.substr(prefix.length).indexOf('/') >= 0) continue;
      final lower:String = path.toLowerCase();
      if (!EXTENSIONS.exists(ext -> lower.endsWith(ext))) continue;
      if (!result.contains(path)) result.push(path);
    }
    result.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
    return result;
  }

  static function findScript(base:String):Null<String>
  {
    final clean:String = base.startsWith('assets/') ? base : 'assets/$base';
    if (EXTENSIONS.exists(ext -> clean.toLowerCase().endsWith(ext)) && openfl.utils.Assets.exists(clean)) return clean;
    for (ext in EXTENSIONS)
    {
      if (openfl.utils.Assets.exists(clean + ext)) return clean + ext;
    }
    return null;
  }

  public function loadForSong():Void
  {
    final folder:String = info.folder;
    final difficulty:String = game.currentDifficulty ?? 'normal';
    final paths:Array<String> = [];
    for (dir in ['songs/$folder/scripts', 'songs/$folder/scripts/$difficulty', 'data/charts', 'songs'])
      for (path in listFolder(dir))
        if (!paths.contains(path)) paths.push(path);
    final stageId:String = info.stage;
    for (extension in CodenameSongs.stageScripts.get(stageId) ?? [])
      addPath(paths, findScript('data/scripts/$extension'));
    addPath(paths, findScript('data/stages/$stageId'));
    for (name in info.events) addPath(paths, findScript('data/events/$name'));
    for (name in info.noteTypes) addPath(paths, findScript('data/notes/$name'));
    addPath(paths, findScript('data/global'));

    for (path in paths) loadScript(path, game);

    final stage = game.currentStage;
    if (stage != null)
    {
      for (slot in ['bf', 'dad', 'gf'])
      {
        final character:Null<BaseCharacter> = stage.getCharacter(slot);
        if (character == null) continue;
        final characterId:String = CodenameSongs.originalCharacters.get(character.characterId) ?? character.characterId;
        final path:Null<String> = findScript('data/characters/$characterId');
        if (path != null) loadScript(path, character);
      }
    }
  }

  static function addPath(paths:Array<String>, path:Null<String>):Void
  {
    if (path != null && !paths.contains(path)) paths.push(path);
  }

  public function loadScript(path:String, parent:Dynamic):Null<CodenameScript>
  {
    if (loaded.contains(path) && parent == game) return null;
    var source:Null<String> = null;
    try
    {
      source = openfl.utils.Assets.getText(path);
    }
    catch (_:Dynamic)
    {
      source = null;
    }
    if (source == null) return null;
    loaded.push(path);
    final script:CodenameScript = new CodenameScript(path, report);
    setup(script, parent);
    if (!script.execute(source)) return null;
    scripts.push(script);
    if (Std.isOfType(parent, BaseCharacter))
    {
      final character:BaseCharacter = cast parent;
      final list:Array<CodenameScript> = characterScripts.get(character) ?? [];
      list.push(script);
      characterScripts.set(character, list);
    }
    return script;
  }

  function buildStrumLines():CodenameStrumLines
  {
    if (strumLines != null) return strumLines;
    final stage = game.currentStage;
    strumLines = new CodenameStrumLines([
      new CodenameStrumLine(game.opponentStrumline, stage?.getDad(), 'dad'),
      new CodenameStrumLine(game.playerStrumline, stage?.getBoyfriend(), 'boyfriend')
    ]);
    return strumLines;
  }

  function stageObject():Dynamic
  {
    final stage = game.currentStage;
    final sprites:Map<String, Dynamic> = [];
    if (stage != null)
    {
      @:privateAccess
      for (name => prop in stage.namedProps) sprites.set(name, prop);
    }
    return {
      stage: stage,
      stageSprites: sprites,
      defaultZoom: game.defaultCamZoom,
      getSprite: (name:String) -> stage?.getNamedProp(name),
      getCharPos: (name:String) -> null
    };
  }

  function setup(script:CodenameScript, parent:Dynamic):Void
  {
    final interp:CodenameInterp = script.interp;
    interp.setParent(parent);
    final stage = game.currentStage;
    final conductor = () -> Conductor.instance;
    final aliases:Map<String, CodenameAlias> = interp.aliases;
    aliases.set('game', {get: () -> game});
    aliases.set('bf', {get: () -> game.boyfriend});
    aliases.set('boyfriend', {get: () -> game.boyfriend});
    aliases.set('dad', {get: () -> game.dad});
    aliases.set('gf', {get: () -> game.gf});
    aliases.set('camGame', {get: () -> game.camGame});
    aliases.set('camHUD', {get: () -> game.camHUD});
    aliases.set('health', {get: () -> game.health, set: v -> game.health = v});
    aliases.set('defaultCamZoom', {get: () -> game.defaultCamZoom, set: v -> game.defaultCamZoom = v});
    aliases.set('curBeat', {get: () -> conductor().currentBeat});
    aliases.set('curStep', {get: () -> conductor().currentStep});
    aliases.set('curMeasure', {get: () -> conductor().currentMeasure});
    aliases.set('curBeatFloat', {get: () -> conductor().currentBeatTime});
    aliases.set('curStepFloat', {get: () -> conductor().currentStepTime});
    aliases.set('curMeasureFloat', {get: () -> conductor().currentMeasureTime});
    aliases.set('camZooming', {
      get: () -> camZooming,
      set: v ->
      {
        final enabled:Bool = v == true;
        if (enabled == camZooming) return v;
        camZooming = enabled;
        if (enabled) game.cameraZoomRate = savedZoomRate;
        else
        {
          savedZoomRate = game.cameraZoomRate;
          game.cameraZoomRate = 0;
        }
        return v;
      }
    });
    aliases.set('camZoomingInterval', {get: () -> game.cameraZoomRate, set: v -> game.cameraZoomRate = v});
    aliases.set('camZoomingStrength', {
      get: () -> zoomStrength,
      set: v ->
      {
        zoomStrength = v;
        game.cameraBopIntensity = 1 + (Constants.DEFAULT_BOP_INTENSITY - 1) * zoomStrength;
        return v;
      }
    });
    aliases.set('strumLines', {get: () -> buildStrumLines()});
    aliases.set('playerStrums', {get: () -> buildStrumLines().members[1]});
    aliases.set('cpuStrums', {get: () -> buildStrumLines().members[0]});
    aliases.set('stage', {get: () -> stageObject()});
    aliases.set('scoreTxt', {get: () -> Reflect.getProperty(game, 'scoreText')});
    aliases.set('comboGroup', {get: () -> game.comboPopUps});
    aliases.set('inst', {get: () -> FlxG.sound.music});
    aliases.set('downscroll', {get: () -> Preferences.downscroll});
    aliases.set('difficulty', {get: () -> game.currentDifficulty});
    aliases.set('isStoryMode', {get: () -> funkin.play.PlayStatePlaylist.isStoryMode});
    aliases.set('scrollSpeed', {
      get: () -> game.playerStrumline?.scrollSpeed ?? 1,
      set: v ->
      {
        if (game.playerStrumline != null) game.playerStrumline.scrollSpeed = v;
        if (game.opponentStrumline != null) game.opponentStrumline.scrollSpeed = v;
        return v;
      }
    });
    aliases.set('SONG', {
      get: () -> {
        meta: {
          name: info.folder,
          displayName: game.currentSong?.songName ?? info.folder,
          bpm: Conductor.instance.bpm
        },
        stage: info.stage,
        noteTypes: info.noteTypes
      }
    });
    aliases.set('Options', {
      get: () -> {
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
        volumeMusic: 1
      }
    });

    script.set('importScript', (path:String) ->
    {
      final found:Null<String> = findScript(path);
      return found == null ? null : loadScript(found, game);
    });
    script.set('setShared', (name:String, value:Dynamic) ->
    {
      shared.set(name, value);
      for (other in scripts) other.set(name, value);
      return value;
    });
    if (parent != game) script.set('character', parent);
    if (stage != null)
    {
      @:privateAccess
      for (name => prop in stage.namedProps)
        if (!interp.variables.exists(name)) script.set(name, prop);
    }
    for (name => value in shared) script.set(name, value);
  }

  public function callAll(name:String, ?args:Array<Dynamic>):Void
  {
    var i:Int = 0;
    while (i < scripts.length)
    {
      final script:CodenameScript = scripts[i];
      if (script.closed)
      {
        scripts.splice(i, 1);
        continue;
      }
      i++;
      if (script.exists(name)) script.call(name, args ?? []);
    }
  }

  public function hasFunction(name:String):Bool
  {
    for (script in scripts)
      if (!script.closed && script.exists(name)) return true;
    return false;
  }

  function callCharacter(character:BaseCharacter, name:String, args:Array<Dynamic>):Bool
  {
    final list:Null<Array<CodenameScript>> = characterScripts.get(character);
    if (list == null) return false;
    var called:Bool = false;
    for (script in list)
    {
      if (script.closed || !script.exists(name)) continue;
      script.call(name, args);
      called = true;
    }
    return called;
  }

  public function characterPlayAnim(character:BaseCharacter, name:String, force:Bool, reverse:Bool):Null<CodenamePlayAnimEvent>
  {
    if (animDepth > 4 || !characterScripts.exists(character)) return null;
    final event:CodenamePlayAnimEvent = new CodenamePlayAnimEvent(name, force, reverse);
    animDepth++;
    final called:Bool = callCharacter(character, 'onPlayAnim', [event]);
    animDepth--;
    return called ? event : null;
  }

  public function characterDance(character:BaseCharacter):Bool
  {
    if (!characterScripts.exists(character)) return false;
    final event:CodenameDanceEvent = new CodenameDanceEvent();
    event.danced = true;
    callCharacter(character, 'onDance', [event]);
    return event.cancelled;
  }

  public function bopZoom():CodenameBopZoomEvent
  {
    final event:CodenameBopZoomEvent = new CodenameBopZoomEvent();
    event.zoomStrength = zoomStrength;
    callAll('onBopZoom', [event]);
    return event;
  }

  public function draw():Bool
  {
    drawEvent.cancelled = false;
    callAll('draw', [drawEvent]);
    return !drawEvent.cancelled;
  }

  public function postDraw():Void
  {
    callAll('postDraw', [drawEvent]);
  }

  public function substateOpened(substate:Dynamic):Bool
  {
    final event:CodenameStateEvent = new CodenameStateEvent(substate);
    callAll('onSubstateOpen', [event]);
    return !event.cancelled;
  }

  public function substateClosed(substate:Dynamic):Bool
  {
    final event:CodenameStateEvent = new CodenameStateEvent(substate);
    callAll('onSubstateClose', [event]);
    return !event.cancelled;
  }

  function updateCamera():Void
  {
    if (cameraTarget < 0 || game.isCameraOnForcedPos || !hasFunction('onCameraMove')) return;
    final stage = game.currentStage;
    if (stage == null) return;
    final character:Null<BaseCharacter> = switch (cameraTarget)
    {
      case 0: stage.getBoyfriend();
      case 1: stage.getDad();
      default: stage.getGirlfriend();
    };
    if (character == null) return;
    cameraPoint.set(character.cameraFocusPoint.x + cameraOffsetX, character.cameraFocusPoint.y + cameraOffsetY);
    final line:Null<CodenameStrumLine> = cameraTarget == 2 ? null : buildStrumLines().members[cameraTarget == 0 ? 1 : 0];
    final event:CodenameCamMoveEvent = new CodenameCamMoveEvent(cameraPoint, line);
    callAll('onCameraMove', [event]);
    if (!event.cancelled) game.cameraFollowPoint.setPosition(event.position.x, event.position.y);
  }

  function trackCamera(eventKind:String, value:Dynamic):Void
  {
    if (eventKind != 'FocusCamera' || value == null) return;
    final rawChar:Dynamic = Std.isOfType(value, Int) ? value : Reflect.field(value, 'char');
    final char:Int = rawChar == null ? 0 : Std.int(Std.parseFloat(Std.string(rawChar)));
    cameraTarget = char >= 0 && char <= 2 ? char : -1;
    final x:Dynamic = Std.isOfType(value, Int) ? null : Reflect.field(value, 'x');
    final y:Dynamic = Std.isOfType(value, Int) ? null : Reflect.field(value, 'y');
    cameraOffsetX = x == null ? 0 : Std.parseFloat(Std.string(x));
    cameraOffsetY = y == null ? 0 : Std.parseFloat(Std.string(y));
    if (Math.isNaN(cameraOffsetX)) cameraOffsetX = 0;
    if (Math.isNaN(cameraOffsetY)) cameraOffsetY = 0;
  }

  function noteEvent(note:Dynamic, player:Bool):CodenameNoteEvent
  {
    final result:CodenameNoteEvent = new CodenameNoteEvent();
    result.note = note;
    result.player = player;
    final data:Dynamic = note == null ? null : Reflect.field(note, 'noteData');
    if (data != null)
    {
      result.direction = data.getDirection();
      final kind:String = data.kind ?? '';
      result.noteType = switch (kind)
      {
        case 'alt': 'Alt Anim Note';
        case 'noanim': 'No Anim Note';
        default: kind;
      };
    }
    final character:Null<BaseCharacter> = player ? game.boyfriend : game.dad;
    result.character = character;
    if (character != null) result.characters.push(character);
    result.strumLine = buildStrumLines().members[player ? 1 : 0];
    return result;
  }

  public function onScriptEvent(event:ScriptEvent):Void
  {
    if (scripts.length == 0) return;
    switch (event.type)
    {
      case UPDATE:
        final update:UpdateScriptEvent = cast event;
        callAll('update', [update.elapsed]);
        updateCamera();
      case SONG_BEAT_HIT:
        final time:SongTimeScriptEvent = cast event;
        callAll('beatHit', [time.beat]);
        if (time.beat >= 0 && time.beat % 4 == 0) callAll('measureHit', [Std.int(time.beat / 4)]);
      case SONG_STEP_HIT:
        final time:SongTimeScriptEvent = cast event;
        callAll('stepHit', [time.step]);
      case NOTE_HIT:
        final hit:HitNoteScriptEvent = cast event;
        if (hit.note == null || hit.note.noteData == null) return;
        final player:Bool = hit.note.noteData.getMustHitNote();
        final ev:CodenameNoteEvent = noteEvent(hit.note, player);
        ev.rating = hit.judgement ?? '';
        ev.score = hit.score;
        ev.healthGain = hit.healthChange;
        ev.showSplash = hit.doesNotesplash;
        callAll(player ? 'onPlayerHit' : 'onDadHit', [ev]);
        callAll('onNoteHit', [ev]);
        if (ev.cancelled) hit.cancel();
        hit.score = ev.score;
        hit.healthChange = ev.healthGain;
        hit.doesNotesplash = ev.showSplash;
        callAll('onPostNoteHit', [ev]);
      case NOTE_MISS:
        final miss:NoteScriptEvent = cast event;
        final ev:CodenameNoteEvent = noteEvent(miss.note, true);
        ev.healthGain = miss.healthChange;
        callAll('onPlayerMiss', [ev]);
        if (ev.cancelled) miss.cancel();
        miss.healthChange = ev.healthGain;
        if (!ev.playMissSound) miss.playSound = false;
        callAll('onPostPlayerMiss', [ev]);
      case NOTE_GHOST_MISS:
        final ghost:GhostMissNoteScriptEvent = cast event;
        final ev:CodenameNoteEvent = noteEvent(null, true);
        ev.ghostMiss = true;
        ev.direction = (ghost.dir : Int);
        ev.healthGain = ghost.healthChange;
        callAll('onPlayerMiss', [ev]);
        if (ev.cancelled) ghost.cancel();
        ghost.healthChange = ev.healthGain;
        if (ev.animCancelled) ghost.playAnim = false;
        if (!ev.playMissSound) ghost.playSound = false;
      case SONG_START:
        callAll('onSongStart');
        callAll('onStartSong');
      case SONG_END:
        final ev:CodenameEvent = new CodenameEvent();
        callAll('onSongEnd', [ev]);
        if (ev.cancelled) event.cancel();
      case COUNTDOWN_START:
        final ev:CodenameEvent = new CodenameEvent();
        callAll('onStartCountdown', [ev]);
        if (ev.cancelled) event.cancel();
        else
          callAll('onPostStartCountdown');
      case COUNTDOWN_STEP:
        final countdown:CountdownScriptEvent = cast event;
        final ev:CodenameCountdownEvent = new CodenameCountdownEvent();
        ev.swagCounter = countdownIndex(Std.string(countdown.step));
        callAll('onCountdown', [ev]);
        if (ev.cancelled) event.cancel();
        callAll('onPostCountdown', [ev]);
      case PAUSE:
        final ev:CodenameEvent = new CodenameEvent();
        callAll('onGamePause', [ev]);
        if (ev.cancelled) event.cancel();
      case GAME_OVER:
        final ev:CodenameEvent = new CodenameEvent();
        callAll('onGameOver', [ev]);
        if (ev.cancelled) event.cancel();
        callAll('onPostGameOver', [ev]);
      case FOCUS_GAINED:
        callAll('onFocus');
      case FOCUS_LOST:
        callAll('onFocusLost');
      case SONG_EVENT:
        final songEvent:SongEventScriptEvent = cast event;
        final data = songEvent.eventData;
        if (data == null || data.value == null) return;
        trackCamera(data.eventKind, data.value);
        final name:Dynamic = Reflect.field(data.value, 'cneName');
        if (name == null) return;
        final rawParams:Dynamic = Reflect.field(data.value, 'cneParams');
        final params:Array<Dynamic> = Std.isOfType(rawParams, Array) ? rawParams : [];
        final ev:CodenameChartEvent = new CodenameChartEvent(Std.string(name), params, data.time);
        callAll('onEvent', [ev]);
        if (ev.cancelled)
        {
          event.cancel();
          return;
        }
        if (name == 'HScript Call' && params.length > 0)
        {
          final args:Array<Dynamic> = params.length > 1 && params[1] != null ? [for (part in Std.string(params[1]).split(',')) part] : [];
          callAll(Std.string(params[0]), args);
        }
        callAll('onPostEvent', [ev]);
      default:
    }
  }

  static function countdownIndex(step:String):Int
  {
    return switch (step.toUpperCase())
    {
      case 'THREE': 0;
      case 'TWO': 1;
      case 'ONE': 2;
      case 'GO': 3;
      default: 4;
    };
  }

  public function destroy():Void
  {
    callAll('destroy');
    scripts.resize(0);
    loaded.resize(0);
    characterScripts.clear();
    cameraPoint.put();
    shared.clear();
    if (current == this) current = null;
  }
}
