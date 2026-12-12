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

class LuaScriptManager
{
  public static final EXTENSIONS:Array<String> = ['.lua', '.luau'#if FEATURE_PYTHON , '.py'#end #if FEATURE_JAVASCRIPT , '.js'#end];

  public static final HSCRIPT_EXTENSIONS:Array<String> = ['.hx', '.hscript', '.hxs'];

  public final hscripts:Array<PsychHScript> = [];

  public static var current(default, null):Null<LuaScriptManager> = null;

  public final game:PlayState;

  public final scripts:Array<LuaScript> = [];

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

  public function new(game:PlayState)
  {
    funkin.modding.psych.PsychHud.PsychHud.timeBarType = 'Time Left';
    this.game = game;
    current = this;
    LuaFunctions.imageIndex = null;
    funkin.modding.psych.PsychNoteFlags.clear();
    LuaScript.onError = (_, text) -> showMessage(text, FlxColor.RED);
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

  public function loadForSong():Void
  {
    final songId:String = game.currentSong?.id ?? '';
    funkin.modding.psych.PsychNoteRules.prepare(game.currentChart?.notes);
    final stageId:String = game.currentStageId;
    final folders:Array<String> = ['scripts', 'data/scripts'];
    if (songId != '')
    {
      folders.push('scripts/songs/$songId');
      folders.push('data/songs/$songId');
      folders.push('data/songs/$songId/scripts');
    }
    if (songId != '') folders.push('data/$songId');
    final originalFolder:String = funkin.modding.codename.CodenameSongs.originalFolder(songId);
    if (songId != '' && originalFolder != songId)
    {
      folders.push('data/$originalFolder');
      folders.push('data/songs/$originalFolder');
    }
    if (stageId != '')
    {
      folders.push('scripts/stages/$stageId');
      folders.push('data/stages/$stageId');
    }
    final nightmareVision:Bool = funkin.modding.nightmarevision.NightmareVisionMod.anyLoaded();
    if (nightmareVision && songId != '')
    {
      folders.push('songs/$songId');
      if (originalFolder != songId) folders.push('songs/$originalFolder');
    }
    final paths:Array<String> = listScriptPaths(folders);
    for (extension in EXTENSIONS)
    {
      if (stageId != '') addUnique(paths, 'assets/stages/$stageId$extension');
      for (name in usedEventNames()) addUnique(paths, 'assets/custom_events/$name$extension');
      for (name in usedNoteTypes()) addUnique(paths, 'assets/custom_notetypes/$name$extension');
    }
    for (path in funkin.modding.ModScope.filterGlobalScripts(paths, songId)) load(path);

    final hxPaths:Array<String> = listScriptPaths(folders, HSCRIPT_EXTENSIONS);
    for (extension in HSCRIPT_EXTENSIONS)
    {
      if (stageId != '') addUnique(hxPaths, 'assets/stages/$stageId$extension');
      for (name in usedEventNames()) addUnique(hxPaths, 'assets/custom_events/$name$extension');
      for (name in usedNoteTypes()) addUnique(hxPaths, 'assets/custom_notetypes/$name$extension');
      if (!nightmareVision) continue;
      for (name in usedEventNames()) addUnique(hxPaths, 'assets/${funkin.modding.nightmarevision.NightmareVisionMod.EVENT_FOLDER}/$name$extension');
      for (name in usedNoteTypes()) addUnique(hxPaths, 'assets/${funkin.modding.nightmarevision.NightmareVisionMod.NOTETYPE_FOLDER}/$name$extension');
      for (id in characterIds()) addUnique(hxPaths, 'assets/${funkin.modding.nightmarevision.NightmareVisionMod.CHARACTER_FOLDER}/$id$extension');
    }
    for (path in funkin.modding.ModScope.filterGlobalScripts(hxPaths, songId)) loadHScript(path);
    if ((scripts.length > 0 || hscripts.length > 0) && psychHud == null) psychHud = new funkin.modding.psych.PsychHud.PsychHud(game);
  }

  public var psychHud:Null<funkin.modding.psych.PsychHud.PsychHud> = null;

  public var healthBarBGOwned:Map<String, Bool> = [];

  public var camZoomingMult:Float = 1;

  public function syncHealthBar():Void
  {
    if (psychHud == null) return;
    funkin.modding.psych.PsychHealthBar.attach(game.healthBar, game.healthBarBG, healthBarBGOwned);
  }

  public function loadHScript(path:String):Null<PsychHScript>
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
      final script:Null<PsychHScript> = loadHScript(candidate);
      if (script == null) return false;
      if (started)
      {
        script.call('onCreate', []);
        script.call('onCreatePost', []);
      }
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

  public function callLuaOnly(name:String, args:Array<Dynamic>):Dynamic
  {
    var result:Dynamic = LuaScript.FUNCTION_CONTINUE;
    for (script in scripts)
    {
      if (script.closed) continue;
      final value:Dynamic = script.call(name, args);
      if (value == LuaScript.FUNCTION_STOP || value == false) result = LuaScript.FUNCTION_STOP;
    }
    return result;
  }

  public function callHScriptOnly(name:String, args:Array<Dynamic>):Dynamic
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
      if (!script.exists(name)) continue;
      final value:Dynamic = script.call(name, args);
      if (value == LuaScript.FUNCTION_STOP || value == false) result = LuaScript.FUNCTION_STOP;
    }
    return result;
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
    final script:LuaScript = new LuaScript(path, source, s -> LuaFunctions.register(s, this));
    if (!script.closed) scripts.push(script);
    return script;
  }

  public function resolveScriptPath(path:String):Null<String>
  {
    final clean:String = path.startsWith('assets/') ? path.substr(7) : path;
    final candidates:Array<String> = [];
    for (base in [clean, 'scripts/$clean', 'data/scripts/$clean'])
    {
      candidates.push('assets/$base');
      if (!base.endsWith('.lua') && !base.endsWith('.luau') && !base.endsWith('.py') && !base.endsWith('.js'))
      {
        candidates.push('assets/$base.lua');
        candidates.push('assets/$base.luau');
        #if FEATURE_PYTHON
        candidates.push('assets/$base.py');
        #end
        #if FEATURE_JAVASCRIPT
        candidates.push('assets/$base.js');
        #end
      }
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
    if (started)
    {
      script.call('onCreate');
      script.call('onCreatePost');
    }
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

  public function setAll(name:String, value:Dynamic):Void
  {
    for (script in scripts) script.set(name, value);
    hscriptGlobals.set(name, value);
    for (script in hscripts) script.set(name, value);
  }

  public function callAll(name:String, ?args:Array<Dynamic>, ?hscriptArgs:Array<Dynamic>):Dynamic
  {
    if (name == 'onCreate' && hscripts.length > 0 && funkin.modding.nightmarevision.NightmareVisionMod.anyLoaded()) callHScriptOnly('onLoad', []);
    final hscriptResult:Dynamic = hscripts.length > 0 ? callHScriptOnly(name, hscriptArgs ?? args ?? []) : LuaScript.FUNCTION_CONTINUE;
    var result:Dynamic = LuaScript.FUNCTION_CONTINUE;
    var i:Int = 0;
    while (i < scripts.length)
    {
      final script:LuaScript = scripts[i];
      if (script.closed)
      {
        scripts.splice(i, 1);
        continue;
      }
      i++;
      if (name == 'onCreatePost') PsychLuaFunctions.updatePositions(script, game);
      final value:Dynamic = script.call(name, args);
      if (value == LuaScript.FUNCTION_STOP || value == false) result = LuaScript.FUNCTION_STOP;
    }
    if (name == 'onCreatePost') started = true;
    if (hscriptResult == LuaScript.FUNCTION_STOP) result = LuaScript.FUNCTION_STOP;
    return result;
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
    if (scripts.length == 0 && hscripts.length == 0) return;
    var result:Dynamic = LuaScript.FUNCTION_CONTINUE;
    switch (event.type)
    {
      case UPDATE:
        final update:UpdateScriptEvent = cast event;
        updateShaderTime(update.elapsed);
        psychHud?.update(update.elapsed);
        result = callAll('onUpdate', [update.elapsed]);
      case SONG_BEAT_HIT:
        final time:SongTimeScriptEvent = cast event;
        setAll('curBeat', time.beat);
        result = callAll('onBeatHit', [time.beat]);
        if (time.beat % 4 == 0)
        {
          setAll('curSection', Std.int(time.beat / 4));
          callAll('onSectionHit', [Std.int(time.beat / 4)]);
        }
      case SONG_STEP_HIT:
        final time:SongTimeScriptEvent = cast event;
        setAll('curStep', time.step);
        setAll('curBpm', Conductor.instance.bpm);
        setAll('curDecStep', Conductor.instance.currentStepTime);
        setAll('curDecBeat', Conductor.instance.currentBeatTime);
        result = callAll('onStepHit', [time.step]);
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
        }
      case NOTE_GHOST_MISS:
        final ghost:GhostMissNoteScriptEvent = cast event;
        result = callAll('noteMissPress', [(ghost.dir : Int)]);
      case SONG_START:
        result = callAll('onSongStart');
      case SONG_END:
        result = callAll('onEndSong');
      case COUNTDOWN_START:
        result = callAll('onStartCountdown');
        if (result != LuaScript.FUNCTION_STOP) result = callAll('onCountdownStarted');
        setAll('startedCountdown', true);
        countdownStarted = true;
      case COUNTDOWN_STEP:
        final countdown:CountdownScriptEvent = cast event;
        final step:String = Std.string(countdown.step);
        result = callAll('onCountdownTick', [PsychLuaFunctions.countdownIndex(step), step]);
      case PAUSE:
        setTweensPaused(true);
        result = callAll('onPause');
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
            result = callAll('onEvent', [data.eventKind, data.value, data.time]);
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
              setAll('mustHitSection', target == 0);
              setAll('gfSection', target == 2);
              callAll('onMoveCamera', [focus]);
            }
          }
        }
      default:
    }
    if (result == LuaScript.FUNCTION_STOP && event.cancelable) event.cancel();
  }

  var pushedEvents:Null<Array<SongEventData>> = null;

  final earlyApplied:Array<SongEventData> = [];

  public function pushEvents(events:Null<Array<SongEventData>>, force:Bool = false):Void
  {
    if (events == null || (scripts.length == 0 && hscripts.length == 0)) return;
    if (!force && pushedEvents == events) return;
    pushedEvents = events;
    final seen:Map<String, Bool> = [];
    for (data in events)
    {
      final value:Dynamic = data.value;
      final psychName:Dynamic = value == null ? null : Reflect.field(value, 'psychName') ?? (data.eventKind == 'PsychEvent' ? Reflect.field(value, 'name') : null);
      final name:String = psychName != null ? Std.string(psychName) : data.eventKind;
      final first:String = value == null ? '' : Std.string(Reflect.field(value, 'psychValue1') ?? Reflect.field(value, 'value1') ?? '');
      final second:String = value == null ? '' : Std.string(Reflect.field(value, 'psychValue2') ?? Reflect.field(value, 'value2') ?? '');
      if (!seen.exists(name))
      {
        seen.set(name, true);
        callAll('onEventPushed', [name, first, second, data.time]);
      }
      final early:Dynamic = callAll('eventEarlyTrigger', [name, first, second, data.time]);
      final offset:Float = Std.isOfType(early, Float) || Std.isOfType(early, Int) ? (early : Float) : 0;
      if (offset != 0 && !Math.isNaN(offset) && !earlyApplied.contains(data))
      {
        earlyApplied.push(data);
        data.time -= offset;
      }
    }
  }

  function refreshScore(miss:Bool):Void
  {
    if (callAll('preUpdateScore', [miss]) == LuaScript.FUNCTION_STOP) return;
    for (script in scripts)
    {
      if (!script.closed) PsychLuaFunctions.updateScore(script);
    }
    psychHud?.updateScore();
    callAll('onUpdateScore', [miss]);
    callAll('onRecalculateRating');
  }

  public function getCamera(name:Null<String>):FlxCamera
  {
    return switch ((name ?? '').toLowerCase())
    {
      case 'hud' | 'camhud': game.camHUD;
      case 'other' | 'camother' | 'cutscene' | 'camcutscene': game.camCutscene;
      default: game.camGame;
    };
  }

  public static function showMessage(text:String, color:FlxColor):Void
  {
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

  public function destroy():Void
  {
    for (frames in atlasCache)
    {
      if (frames != null && frames.parent != null) frames.parent.destroyOnNoUse = true;
    }
    atlasCache.clear();
    callAll('onDestroy');
    psychHud?.destroy();
    psychHud = null;
    extension.language.Language.onChange.remove(onLanguageChange);
    lime.system.Lifecycle.onBackground.remove(onAppBackground);
    lime.system.Lifecycle.onForeground.remove(onAppForeground);
    hscripts.resize(0);
    hscriptGlobals.clear();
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
    messages = [];
    if (current == this) current = null;
  }
}
#end
