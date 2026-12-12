package funkin.modding.lua;

#if FEATURE_LUA
import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.audio.FunkinSound;
import funkin.graphics.FunkinSprite;
import funkin.play.PlayState;
import funkin.play.PlayStatePlaylist;
import funkin.play.character.BaseCharacter;
import funkin.play.notes.NoteSprite;
import funkin.play.notes.Strumline;

using StringTools;

@:access(funkin.modding.lua.LuaFunctions)
@:access(funkin.play.PlayState)
class PsychLuaFunctions
{
  public static final PSYCH_VERSION:String = '1.0.4';

  public static function setGlobals(script:LuaScript, game:PlayState):Void
  {
    script.set('Function_Stop', LuaScript.FUNCTION_STOP);
    script.set('Function_Continue', LuaScript.FUNCTION_CONTINUE);
    script.set('Function_StopLua', LuaScript.FUNCTION_STOP);
    script.set('Function_StopAll', LuaScript.FUNCTION_STOP);
    script.set('Function_StopHScript', LuaScript.FUNCTION_CONTINUE);
    script.set('luaDebugMode', false);
    script.set('luaDeprecatedWarnings', true);
    script.set('psychVersion', PSYCH_VERSION);
    script.set('buildTarget', MultiSlice.getPlatform());
    script.set('currentModDirectory', '');

    final chart = game.currentChart;
    final difficulties:Array<String> = game.currentSong?.listDifficulties(game.currentVariation) ?? [];
    script.set('songPath', game.currentSong?.id ?? '');
    script.set('curStage', game.currentStageId);
    script.set('difficultyName', game.currentDifficulty);
    script.set('difficulty', Std.int(Math.max(0, difficulties.indexOf(game.currentDifficulty))));
    script.set('difficultyPath', game.currentDifficulty);
    script.set('difficultyNameTranslation', funkin.modding.psych.PsychBackend.PsychLanguage.getPhrase('difficulty_${game.currentDifficulty}', game.currentDifficulty));
    script.set('loadedSongName', game.currentSong?.songName ?? '');
    script.set('loadedSongPath', game.currentSong?.id ?? '');
    script.set('chartPath', 'data/${game.currentSong?.id ?? ''}/${game.currentSong?.id ?? ''}.json');
    script.set('deaths', game.deathCounter);
    script.set('noteSkinPostfix', '');
    script.set('splashSkinPostfix', '');
    script.set('weekRaw', 0);
    script.set('week', '');
    script.set('seenCutscene', false);
    script.set('hasVocals', game.vocals != null);
    script.set('scrollSpeed', chart?.scrollSpeed ?? 1.0);
    script.set('songLength', FlxG.sound.music?.length ?? 0.0);
    script.set('curBpm', Conductor.instance.bpm);
    script.set('startedCountdown', false);
    script.set('inGameOver', false);
    script.set('mustHitSection', false);
    script.set('altAnim', false);
    script.set('gfSection', false);
    script.set('healthGainMult', 1.0);
    script.set('healthLossMult', 1.0);
    script.set('instakillOnMiss', false);
    script.set('botPlay', game.isBotPlayMode);
    script.set('boyfriendName', characterName(game, 'player'));
    script.set('dadName', characterName(game, 'opponent'));
    script.set('gfName', characterName(game, 'girlfriend'));
    script.set('practice', game.isPracticeMode);
    script.set('playbackRate', game.playbackRate);
    script.set('guitarHeroSustains', true);
    script.set('framerate', Preferences.framerate);
    script.set('ghostTapping', Preferences.ghostTapping);
    script.set('version', PSYCH_VERSION);
    script.set('engineVersion', funkin.util.Constants.VERSION);
    script.set('hideHud', Preferences.hideHud);
    script.set('timeBarType', funkin.modding.psych.PsychHud.PsychHud.timeBarType);
    script.set('scoreZoom', Preferences.scoreZoom);
    script.set('cameraZoomOnBeat', Preferences.zoomCamera);
    script.set('flashingLights', Preferences.flashingLights);
    script.set('noteOffset', Preferences.globalOffset);
    script.set('healthBarAlpha', Preferences.healthBarOpacity / 100);
    script.set('noResetButton', Preferences.noReset);
    script.set('lowQuality', Preferences.useLowQuality);
    script.set('shadersEnabled', Preferences.useShaders);
    script.set('antialiasing', Preferences.useAntialiasing);
    script.set('curDecBeat', 0.0);
    script.set('curDecStep', 0.0);
    updateScore(script);
    updatePositions(script, game);
  }

  public static function characterName(game:PlayState, slot:String):String
  {
    final character:Null<funkin.play.character.BaseCharacter> = switch (slot)
    {
      case 'player': game.currentStage?.getBoyfriend();
      case 'opponent': game.currentStage?.getDad();
      default: game.currentStage?.getGirlfriend();
    };
    if (character != null) return character.characterId;
    final characters = game.currentChart?.characters;
    final fromChart:Null<String> = characters == null ? null : switch (slot)
    {
      case 'player': characters.player;
      case 'opponent': characters.opponent;
      default: characters.girlfriend;
    };
    return fromChart ?? '';
  }

  public static function updateScore(script:LuaScript):Void
  {
    final tallies = Highscore.tallies;
    final game:Null<PlayState> = PlayState.instance;
    script.set('score', game == null ? 0 : Std.int(game.songScore));
    script.set('misses', tallies.missed);
    script.set('hits', tallies.totalNotesHit);
    script.set('combo', tallies.combo);
    script.set('rating', currentRating());
    script.set('ratingName', currentRatingName());
    script.set('ratingFC', ratingFC(tallies));
  }

  public static function currentRating():Float
  {
    final tallies = Highscore.tallies;
    final total:Int = tallies.totalNotesHit + tallies.missed;
    return total == 0 ? 0 : (tallies.sick + tallies.good * 0.67 + tallies.bad * 0.34) / total;
  }

  public static function currentRatingName():String
  {
    final tallies = Highscore.tallies;
    return ratingName(currentRating(), tallies.totalNotesHit + tallies.missed);
  }

  static function ratingName(rating:Float, total:Int):String
  {
    if (total == 0) return '?';
    if (rating >= 1) return 'Perfect!!';
    if (rating >= 0.9) return 'Sick!';
    if (rating >= 0.8) return 'Great';
    if (rating >= 0.7) return 'Good';
    if (rating >= 0.69) return 'Nice';
    if (rating >= 0.6) return 'Meh';
    if (rating >= 0.5) return 'Bruh';
    if (rating >= 0.4) return 'Bad';
    if (rating >= 0.2) return 'Shit';
    return 'You Suck!';
  }

  public static function ratingFC(tallies:Highscore.Tallies):String
  {
    if (tallies.missed > 0) return tallies.missed < 10 ? 'SDCB' : 'Clear';
    if (tallies.shit > 0 || tallies.bad > 0) return 'FC';
    if (tallies.good > 0) return 'GFC';
    if (tallies.sick > 0) return 'SFC';
    return '';
  }

  public static function updatePositions(script:LuaScript, game:PlayState):Void
  {
    final stage = game.currentStage;
    if (stage != null)
    {
      for (entry in [
        {name: 'Boyfriend', character: stage.getBoyfriend()},
        {name: 'Opponent', character: stage.getDad()},
        {name: 'Girlfriend', character: stage.getGirlfriend()}
      ])
      {
        if (entry.character == null) continue;
        script.set('default${entry.name}X', groupX(entry.character));
        script.set('default${entry.name}Y', groupY(entry.character));
      }
    }
    for (entry in [{name: 'Player', strumline: game.playerStrumline}, {name: 'Opponent', strumline: game.opponentStrumline}])
    {
      if (entry.strumline == null) continue;
      for (i in 0...entry.strumline.strumlineNotes.members.length)
      {
        final strum:Null<FlxSprite> = entry.strumline.strumlineNotes.members[i];
        if (strum == null) continue;
        script.set('default${entry.name}StrumX$i', strum.x);
        script.set('default${entry.name}StrumY$i', strum.y);
      }
    }
  }

  public static function midpoint(object:Null<FlxSprite>, horizontal:Bool, graphic:Bool):Float
  {
    if (object == null) return 0.0;
    if (Std.isOfType(object, BaseCharacter))
    {
      final character:BaseCharacter = cast object;
      if (character.psychShift != null)
      {
        return horizontal ? character.x + character.psychShift.x + (graphic ? character.frameWidth * Math.abs(character.scale.x) : character.width) / 2 : character.y
          + character.psychShift.y + (graphic ? character.frameHeight * Math.abs(character.scale.y) : character.height) / 2;
      }
    }
    final point = graphic ? object.getGraphicMidpoint() : object.getMidpoint();
    final value:Float = horizontal ? point.x : point.y;
    point.put();
    return value;
  }

  public static function psychCharacter(x:Float, y:Float, id:String, isPlayer:Bool):Null<BaseCharacter>
  {
    final character:Null<BaseCharacter> = funkin.modding.compat.CharacterDataParser.fetchCharacter(id);
    if (character == null) return null;
    character.characterType = OTHER;
    final scale:Float = character.getBaseScale();
    character.setScale(scale);
    character.flipX = isPlayer ? !character.getDataFlipX() : character.getDataFlipX();
    final growX:Float = (scale - 1) * character.frameWidth / 2;
    final growY:Float = (scale - 1) * character.frameHeight / 2;
    final offsetX:Float = character.globalOffsets[0] * character.scale.x;
    final offsetY:Float = character.globalOffsets[1] * character.scale.y;
    character.psychShift = flixel.math.FlxPoint.get(growX + offsetX, growY + offsetY);
    character.psychGroupShift = flixel.math.FlxPoint.get(growX + offsetX, growY + offsetY);
    character.x = x - character.psychShift.x;
    character.y = y - character.psychShift.y;
    character.dance(true);
    return character;
  }

  public static function psychX(character:BaseCharacter):Float
  {
    return character.x + (character.psychShift?.x ?? 0);
  }

  public static function psychY(character:BaseCharacter):Float
  {
    return character.y + (character.psychShift?.y ?? 0);
  }

  public static function groupX(character:BaseCharacter):Float
  {
    return character.x + (character.psychGroupShift?.x ?? 0);
  }

  public static function groupY(character:BaseCharacter):Float
  {
    return character.y + (character.psychGroupShift?.y ?? 0);
  }

  public static function countdownIndex(step:String):Int
  {
    return switch (step.toUpperCase())
    {
      case 'THREE': 0;
      case 'TWO': 1;
      case 'ONE': 2;
      case 'GO': 3;
      case 'AFTER': 4;
      default: -1;
    };
  }

  public static function noteIndex(game:PlayState, note:NoteSprite):Int
  {
    var offset:Int = 0;
    for (strumline in [game.opponentStrumline, game.playerStrumline])
    {
      if (strumline == null) continue;
      final index:Int = strumline.notes.members.indexOf(note);
      if (index >= 0) return offset + index;
      offset += strumline.notes.members.length;
    }
    for (index => loose in looseNotes)
      if (loose == note) return index;
    final index:Int = LOOSE_NOTE_BASE + (looseCounter++ % 64);
    looseNotes.set(index, note);
    return index;
  }

  static final LOOSE_NOTE_BASE:Int = 100000;

  static final looseNotes:Map<Int, NoteSprite> = [];

  static var looseCounter:Int = 0;

  static function activeNotes(game:PlayState):Array<NoteSprite>
  {
    final result:Array<NoteSprite> = [];
    for (strumline in [game.opponentStrumline, game.playerStrumline])
    {
      if (strumline == null) continue;
      for (note in strumline.notes.members) result.push(note);
    }
    return result;
  }

  static var pendingCache:Array<Dynamic> = [];

  static var pendingCacheTick:Float = -1;

  static var pendingCacheGame:Null<PlayState> = null;

  static function pendingNotes(game:PlayState):Array<Dynamic>
  {
    final tick:Float = FlxG.game.ticks;
    if (pendingCacheGame == game && pendingCacheTick == tick) return pendingCache;
    final result:Array<Dynamic> = [];
    pendingCache = result;
    pendingCacheTick = tick;
    pendingCacheGame = game;
    final notes = game.currentChart?.notes;
    if (notes == null) return result;
    final position:Float = Conductor.instance.songPosition;
    for (note in notes)
    {
      if (note.time < position) continue;
      final entry:Dynamic = {
        strumTime: note.time,
        noteData: note.getDirection(),
        mustPress: note.getMustHitNote(),
        noteType: note.kind ?? '',
        isSustainNote: false,
        sustainLength: note.length,
        texture: '',
        _note: note
      };
      for (field in funkin.modding.psych.PsychNoteFlags.FIELDS)
        if (funkin.modding.psych.PsychNoteFlags.has(note, field)) Reflect.setField(entry, field, funkin.modding.psych.PsychNoteFlags.get(note, field));
      entry.reloadNote = function(?prefix:String, ?skin:String, ?postfix:String):Void
      {
        funkin.modding.psych.PsychNoteSkin.apply(entry, skin != null && skin != '' ? skin : entry.texture);
      };
      result.push(entry);
    }
    return result;
  }

  static function strumGroup(game:PlayState, name:String):Null<Array<FlxSprite>>
  {
    return switch (name)
    {
      case 'playerStrums': game.playerStrumline == null ? null : cast game.playerStrumline.strumlineNotes.members;
      case 'opponentStrums': game.opponentStrumline == null ? null : cast game.opponentStrumline.strumlineNotes.members;
      case 'strumLineNotes':
        final result:Array<FlxSprite> = [];
        for (strumline in [game.opponentStrumline, game.playerStrumline])
        {
          if (strumline != null) for (strum in strumline.strumlineNotes.members) result.push(strum);
        }
        result;
      default: null;
    };
  }

  public static final NOT_FOUND:Dynamic = {};

  static final cameraPosition:funkin.modding.psych.PsychCameraPosition = new funkin.modding.psych.PsychCameraPosition();

  public static final INSTANCE_PREFIX:String = '##PSYCHLUA_STRINGTOOBJ';

  public static final CLASS_ALIASES:Map<String, String> = [
    'PlayState' => 'funkin.play.PlayState',
    'states.PlayState' => 'funkin.play.PlayState',
    'Conductor' => 'funkin.Conductor',
    'backend.Conductor' => 'funkin.Conductor',
    'Paths' => 'funkin.Paths',
    'backend.Paths' => 'funkin.Paths',
    'Character' => 'funkin.play.character.BaseCharacter',
    'objects.Character' => 'funkin.play.character.BaseCharacter',
    'HealthIcon' => 'funkin.play.components.HealthIcon',
    'objects.HealthIcon' => 'funkin.play.components.HealthIcon',
    'MusicBeatState' => 'funkin.ui.MusicBeatState',
    'backend.MusicBeatState' => 'funkin.ui.MusicBeatState',
    'MusicBeatSubstate' => 'funkin.ui.MusicBeatSubState',
    'backend.MusicBeatSubstate' => 'funkin.ui.MusicBeatSubState',
    'GameOverSubstate' => 'funkin.play.GameOverSubState',
    'substates.GameOverSubstate' => 'funkin.play.GameOverSubState',
    'PauseSubState' => 'funkin.play.PauseSubState',
    'substates.PauseSubState' => 'funkin.play.PauseSubState',
    'Note' => 'funkin.play.notes.NoteSprite',
    'objects.Note' => 'funkin.play.notes.NoteSprite',
    'StrumNote' => 'funkin.play.notes.StrumlineNote',
    'objects.StrumNote' => 'funkin.play.notes.StrumlineNote',
    'FlxG' => 'flixel.FlxG',
    'AudioEffects' => 'funkin.audio.AudioEffects',
    'FlxSprite' => 'flixel.FlxSprite',
    'FlxText' => 'flixel.text.FlxText',
    'FlxTween' => 'flixel.tweens.FlxTween',
    'FlxEase' => 'flixel.tweens.FlxEase',
    'FlxTimer' => 'flixel.util.FlxTimer',
    'FlxCamera' => 'flixel.FlxCamera',
    'FlxMath' => 'flixel.math.FlxMath',
    'Achievements' => 'funkin.modding.psych.PsychAchievements',
    'backend.Achievements' => 'funkin.modding.psych.PsychAchievements',
    'DiscordClient' => 'funkin.modding.psych.PsychDiscord',
    'backend.DiscordClient' => 'funkin.modding.psych.PsychDiscord',
    'backend.Discord.DiscordClient' => 'funkin.modding.psych.PsychDiscord',
    'Language' => 'funkin.modding.psych.PsychLanguage',
    'backend.Language' => 'funkin.modding.psych.PsychLanguage',
    'Alphabet' => 'funkin.modding.codename.CodenameAlphabet',
    'objects.Alphabet' => 'funkin.modding.codename.CodenameAlphabet',
    'PsychCamera' => 'flixel.FlxCamera',
    'backend.PsychCamera' => 'flixel.FlxCamera',
    'CustomSubstate' => 'funkin.modding.lua.PsychCustomSubstate',
    'psychlua.CustomSubstate' => 'funkin.modding.lua.PsychCustomSubstate',
    'FlxAnimate' => 'animate.FlxAnimate',
    'BGSprite' => 'funkin.modding.psych.PsychBGSprite',
    'objects.BGSprite' => 'funkin.modding.psych.PsychBGSprite',
    'funkin.objects.BGSprite' => 'funkin.modding.psych.PsychBGSprite',
    'funkin.states.PlayState' => 'funkin.play.PlayState',
    'funkin.backend.Conductor' => 'funkin.Conductor',
    'funkin.Paths' => 'funkin.Paths',
    'funkin.objects.Character' => 'funkin.play.character.BaseCharacter',
    'funkin.objects.HealthIcon' => 'funkin.play.components.HealthIcon',
    'funkin.objects.note.Note' => 'funkin.play.notes.NoteSprite',
    'funkin.objects.note.StrumNote' => 'funkin.play.notes.StrumlineNote',
    'funkin.backend.MusicBeatState' => 'funkin.ui.MusicBeatState',
    'funkin.backend.MusicBeatSubstate' => 'funkin.ui.MusicBeatSubState',
    'funkin.states.substates.GameOverSubstate' => 'funkin.play.GameOverSubState',
    'funkin.states.substates.PauseSubState' => 'funkin.play.PauseSubState',
    'funkin.backend.FunkinCamera' => 'flixel.FlxCamera',
    'funkin.objects.Alphabet' => 'funkin.modding.codename.CodenameAlphabet',
    'funkin.audio.FunkinSound' => 'funkin.audio.FunkinSound',
    'animate.FlxAnimateFrames' => 'animate.FlxAnimateFrames'
  ];

  static final prefOverrides:Map<String, Dynamic> = [];

  static var prefOwner:Null<LuaScriptManager> = null;

  static function overridesFor(manager:LuaScriptManager):Map<String, Dynamic>
  {
    if (prefOwner != manager)
    {
      prefOwner = manager;
      prefOverrides.clear();
    }
    return prefOverrides;
  }

  static final characterCache:Map<String, Dynamic> = [];

  static final stageCache:Map<String, Dynamic> = [];

  static var cacheOwner:Null<LuaScriptManager> = null;

  static function checkCache(manager:LuaScriptManager):Void
  {
    if (cacheOwner == manager) return;
    cacheOwner = manager;
    characterCache.clear();
    stageCache.clear();
  }

  static function readAssetJson(paths:Array<String>):Dynamic
  {
    for (path in paths)
    {
      try
      {
        if (!openfl.utils.Assets.exists(path)) continue;
        return haxe.Json.parse(funkin.util.JsonUtil.clean(openfl.utils.Assets.getText(path)));
      }
      catch (e:Dynamic) {}
    }
    return null;
  }

  public static function resolveInstances(manager:LuaScriptManager, value:Dynamic):Dynamic
  {
    if (Std.isOfType(value, String))
    {
      final text:String = value;
      if (!text.startsWith(INSTANCE_PREFIX)) return value;
      final parts:Array<String> = text.substr(INSTANCE_PREFIX.length).split('::').filter(part -> part.length > 0);
      if (parts.length == 0) return null;
      if (parts.length > 1)
      {
        final cls:Null<Class<Dynamic>> = LuaFunctions.resolveClass(parts[1]);
        return cls == null ? null : LuaFunctions.getChain(cls, parts[0]);
      }
      return LuaFunctions.getPath(manager, parts[0]);
    }
    if (Std.isOfType(value, Array))
    {
      return [for (item in (value : Array<Dynamic>)) resolveInstances(manager, item)];
    }
    return value;
  }

  public static function stageFile(manager:LuaScriptManager, ?stageId:String):Dynamic
  {
    checkCache(manager);
    final game:PlayState = manager.game;
    final id:String = stageId == null || stageId.length == 0 ? game.currentStageId : stageId;
    final cached:Dynamic = stageCache.get(id);
    if (cached != null) return cached;
    final result:Dynamic = {
      directory: '',
      defaultZoom: id == game.currentStageId ? (game.currentStage?.camZoom ?? 1.05) : 1.05,
      isPixelStage: false,
      stageUI: 'normal',
      boyfriend: [770.0, 100.0],
      girlfriend: [400.0, 130.0],
      opponent: [100.0, 100.0],
      hide_girlfriend: false,
      camera_boyfriend: [0.0, 0.0],
      camera_opponent: [0.0, 0.0],
      camera_girlfriend: [0.0, 0.0],
      camera_speed: 1.0
    };
    final raw:Dynamic = readAssetJson(['assets/stages/$id.json', 'assets/data/stages/$id.json']);
    if (raw != null && Reflect.isObject(raw))
    {
      for (field in Reflect.fields(raw)) Reflect.setField(result, field, Reflect.field(raw, field));
    }
    stageCache.set(id, result);
    return result;
  }

  public static function clientPrefs():Dynamic
  {
    return {
      downScroll: Preferences.downscroll,
      middleScroll: Preferences.middlescroll,
      ghostTapping: Preferences.ghostTapping,
      flashing: Preferences.flashingLights,
      camZooms: Preferences.zoomCamera,
      framerate: Preferences.framerate,
      lowQuality: false,
      shaders: true,
      antialiasing: true,
      globalAntialiasing: true,
      noteSplashes: true,
      splashAlpha: 0.6,
      hideHud: false,
      noteOffset: 0,
      healthBarAlpha: 1.0,
      timeBarType: 'Time Left',
      scoreZoom: true,
      noReset: false,
      guitarHeroSustains: true,
      comboStacking: true,
      pauseMusic: 'Tea Time',
      checkForUpdates: false,
      ratingOffset: 0,
      hitsoundVolume: 0,
      noteSkin: 'Default',
      splashSkin: 'Psych',
      cacheOnGPU: false,
      sickWindow: 45,
      goodWindow: 90,
      badWindow: 135,
      safeFrames: 10
    };
  }

  static function characterJson(character:BaseCharacter):Dynamic
  {
    final manager:Null<LuaScriptManager> = LuaScriptManager.current;
    if (manager != null) checkCache(manager);
    final id:String = character.characterId;
    if (characterCache.exists(id)) return characterCache.get(id);
    final raw:Dynamic = readAssetJson(['assets/characters/$id.json', 'assets/data/characters/$id.json']);
    characterCache.set(id, raw);
    return raw;
  }

  static function floatArray(value:Dynamic, fallback:Array<Float>):Array<Float>
  {
    if (!Std.isOfType(value, Array)) return fallback.copy();
    final list:Array<Dynamic> = value;
    return [for (i in 0...fallback.length) i < list.length ? LuaFunctions.toFloat(list[i], fallback[i]) : fallback[i]];
  }

  @:access(funkin.play.character.BaseCharacter)
  public static function characterField(character:BaseCharacter, field:String):Dynamic
  {
    switch (field)
    {
      case 'healthColorArray' | 'cameraPosition' | 'positionArray' | 'singDuration' | 'healthIcon' | 'curCharacter' | 'isPlayer' | 'jsonScale'
        | 'imageFile' | 'originalFlipX' | 'noAntialiasing' | 'idleSuffix' | 'danceIdle' | 'stunned' | 'specialAnim' | 'skipDance' | 'hasMissAnimations'
        | 'vocalsFile':
      default:
        return NOT_FOUND;
    }
    final raw:Dynamic = characterJson(character);
    final rawField:String->Dynamic = (name:String) -> raw == null ? null : Reflect.field(raw, name);
    final result:Dynamic = switch (field)
    {
      case 'healthColorArray': ([for (value in floatArray(rawField('healthbar_colors'), [161, 161, 161])) Std.int(value)] : Dynamic);
      case 'cameraPosition': floatArray(rawField('camera_position'), [character._data.cameraOffsets[0], character._data.cameraOffsets[1]]);
      case 'positionArray': floatArray(rawField('position'), [0, 0]);
      case 'singDuration': LuaFunctions.toFloat(rawField('sing_duration'), 4);
      case 'healthIcon': rawField('healthicon') ?? character._data.healthIcon?.id ?? character.characterId;
      case 'curCharacter': character.characterId;
      case 'isPlayer': Std.string(character.characterType) == 'BF';
      case 'jsonScale': LuaFunctions.toFloat(rawField('scale'), character._data.scale ?? 1);
      case 'imageFile': rawField('image') ?? character._data.assetPath;
      case 'originalFlipX': rawField('flip_x') == true;
      case 'noAntialiasing': rawField('no_antialiasing') == true;
      case 'idleSuffix': '';
      case 'danceIdle': character.hasAnimation('danceLeft');
      case 'specialAnim': character.specialAnim;
      case 'stunned' | 'skipDance': false;
      case 'hasMissAnimations': character.hasAnimation('singLEFTmiss');
      case 'vocalsFile': rawField('vocals_file') ?? '';
      default: NOT_FOUND;
    };
    return result;
  }

  public static function emulatedClassMethod(manager:LuaScriptManager, className:String, method:String, args:Dynamic):Dynamic
  {
    final list:Array<Dynamic> = Std.isOfType(args, Array) ? args : (args == null ? [] : [args]);
    switch (className)
    {
      case 'StageData' | 'backend.StageData':
        return switch (method)
        {
          case 'getStageFile': stageFile(manager, list.length > 0 && list[0] != null ? Std.string(list[0]) : null);
          case 'vanillaSongStage': 'stage';
          default: null;
        };
      case 'Paths' | 'backend.Paths':
        if (method == 'formatToSongPath') return funkin.modding.psych.PsychDataConverter.formatSongPath(Std.string(list[0]));
        return NOT_FOUND;
      case 'CoolUtil' | 'backend.CoolUtil':
        return switch (method)
        {
          case 'boundTo': Math.max(LuaFunctions.toFloat(list[1]), Math.min(LuaFunctions.toFloat(list[2]), LuaFunctions.toFloat(list[0])));
          case 'floorDecimal':
            final factor:Float = Math.pow(10, LuaFunctions.toFloat(list[1]));
            Math.floor(LuaFunctions.toFloat(list[0]) * factor) / factor;
          case 'quantize': Math.round(LuaFunctions.toFloat(list[0]) * LuaFunctions.toFloat(list[1], 1)) / LuaFunctions.toFloat(list[1], 1);
          case 'browserLoad':
            null;
          default: NOT_FOUND;
        };
      default:
        return NOT_FOUND;
    }
  }

  static final DEPRECATED_ALIASES:Array<Array<String>> = [
    ['setLuaSpriteScrollFactor', 'setScrollFactor'],
    ['luaSpriteAddAnimationByPrefix', 'addAnimationByPrefix'],
    ['luaSpriteAddAnimationByIndices', 'addAnimationByIndices'],
    ['luaSpritePlayAnimation', 'playAnim'],
    ['luaSpriteMakeGraphic', 'makeGraphic'],
    ['setLuaSpriteCamera', 'setObjectCamera'],
    ['scaleLuaSprite', 'scaleObject'],
    ['addAnimationByIndicesLoop', 'addAnimationByIndices'],
    ['objectPlayAnim', 'objectPlayAnimation']
  ];

  public static function registerDeprecated(script:LuaScript):Void
  {
    for (pair in DEPRECATED_ALIASES) script.aliasCallback(pair[0], pair[1]);
    final setProperty:Null<Array<Dynamic>->Dynamic> = script.getCallback('setProperty');
    final getProperty:Null<Array<Dynamic>->Dynamic> = script.getCallback('getProperty');
    if (setProperty != null) script.addCallback('setPropertyLuaSprite', args -> setProperty([Std.string(args[0]) + '.' + Std.string(args[1]), args[2]]));
    if (getProperty != null) script.addCallback('getPropertyLuaSprite', args -> getProperty([Std.string(args[0]) + '.' + Std.string(args[1])]));
  }

  public static function setEmulatedClassProperty(manager:LuaScriptManager, className:String, field:String, value:Dynamic):Bool
  {
    switch (className)
    {
      case 'ClientPrefs' | 'backend.ClientPrefs':
        final name:String = StringTools.startsWith(field, 'data.') ? field.substr(5) : field;
        switch (name)
        {
          case 'timeBarType':
            funkin.modding.psych.PsychHud.PsychHud.timeBarType = Std.string(value);
            manager.psychHud?.refreshVisibility();
            return true;
          default:
            overridesFor(manager).set(name, value);
            return true;
        }
      default:
        return false;
    }
  }

  public static function emulatedClassProperty(manager:LuaScriptManager, className:String, field:String):Dynamic
  {
    final game:PlayState = manager.game;
    switch (className)
    {
      case 'ClientPrefs' | 'backend.ClientPrefs':
        final name:String = StringTools.startsWith(field, 'data.') ? field.substr(5) : field;
        final overrides:Map<String, Dynamic> = overridesFor(manager);
        if (overrides.exists(name)) return overrides.get(name);
        return switch (name)
        {
          case 'sickWindow': 45;
          case 'goodWindow': 90;
          case 'badWindow': 135;
          case 'safeFrames': 10;
          case 'downScroll': Preferences.downscroll;
          case 'middleScroll': Preferences.middlescroll;
          case 'ghostTapping': Preferences.ghostTapping;
          case 'flashing': Preferences.flashingLights;
          case 'camZooms': Preferences.zoomCamera;
          case 'framerate': Preferences.framerate;
          case 'lowQuality': Preferences.useLowQuality;
          case 'shaders': Preferences.useShaders;
          case 'antialiasing' | 'globalAntialiasing': Preferences.useAntialiasing;
          case 'noteSplashes': Preferences.noteSplashes;
          case 'splashAlpha': Preferences.splashOpacity / 100;
          case 'hideHud': Preferences.hideHud;
          case 'noteOffset': Preferences.globalOffset;
          case 'healthBarAlpha': Preferences.healthBarOpacity / 100;
          case 'timeBarType': funkin.modding.psych.PsychHud.PsychHud.timeBarType;
          case 'scoreZoom': Preferences.scoreZoom;
          case 'noReset': Preferences.noReset;
          case 'guitarHeroSustains': true;
          case 'cacheOnGPU': false;
          case 'comboStacking': true;
          case 'pauseMusic': 'Tea Time';
          case 'checkForUpdates': false;
          case 'ratingOffset': 0;
          case 'hitsoundVolume': Preferences.hitsoundVolume / 100;
          case 'noteSkin': 'Default';
          case 'splashSkin': 'Psych';
          case 'discordRPC': #if FEATURE_DISCORD_RPC Preferences.enabledDiscordRPC #else false #end;
          case 'fixedTimestep': false;
          case 'showFPS': #if FEATURE_DEBUG_DISPLAY Preferences.debugDisplay != funkin.ui.debug.FunkinDebugDisplay.DebugDisplayMode.Off #else false #end;
          case 'arrowHSV': [for (i in 0...4) [0, 0, 0]];
          case 'arrowRGB' | 'arrowRGBPixel': [for (i in 0...4) [for (color in funkin.play.notes.NoteColors.psychPalette(i)) (color : Int)]];
          case 'language': (extension.language.Language.current : String);
          case 'gameplaySettings': {scrollspeed: 1, scrolltype: 'multiplicative', songspeed: 1, healthgain: 1, healthloss: 1, instakill: false, practice: false, botplay: false, opponentplay: false};
          default: null;
        }
      case 'PlayState' | 'states.PlayState':
        return switch (field)
        {
          case 'curStage': game.currentStageId;
          case 'isStoryMode': funkin.play.PlayStatePlaylist.isStoryMode;
          case 'chartingMode': game.isChartingMode;
          case 'storyDifficulty': game.currentDifficulty;
          case 'SONG.song': game.currentSong?.songName;
          case 'SONG.arrowSkin': funkin.modding.psych.PsychNoteSkin.skinOfStyle(game.getNoteStyle('player'));
          case 'SONG.splashSkin': '';
          case 'SONG.disableNoteRGB': !funkin.play.notes.NoteColors.enabled || !funkin.play.notes.NoteColors.psychRGB;
          case 'SONG.speed': game.playerStrumline?.scrollSpeed ?? 1.0;
          case 'instance': game;
          default:
            final value:Dynamic = resolveAlias(manager, field);
            value != NOT_FOUND ? value : LuaFunctions.getChain(game, field);
        }
      default:
        return NOT_FOUND;
    }
  }

  public static function resolveAlias(manager:LuaScriptManager, name:String):Dynamic
  {
    final game:PlayState = manager.game;
    return switch (name)
    {
      case 'boyfriendGroup': game.currentStage?.getBoyfriend();
      case 'dadGroup': game.currentStage?.getDad();
      case 'gfGroup': game.currentStage?.getGirlfriend();
      case 'camOther': game.camCutscene;
      case 'singAnimations': ['singLEFT', 'singDOWN', 'singUP', 'singRIGHT'];
      case 'scoreTxt': manager.psychHud != null ? (manager.psychHud.scoreTxt : Dynamic) : (game.scoreText : Dynamic);
      case 'songScore': Std.int(game.songScore);
      case 'comboGroup': game.comboPopUps;
      case 'camZoomingMult': manager.camZoomingMult;
      case 'boyfriendName': characterName(game, 'player');
      case 'dadName': characterName(game, 'opponent');
      case 'gfName': characterName(game, 'girlfriend');
      case 'timeBar': manager.psychHud?.timeBar;
      case 'timeBarBG': manager.psychHud?.timeBar?.bg;
      case 'vocals': game.vocals;
      case 'eventNotes': pendingEvents(game);
      case 'timeTxt': manager.psychHud?.timeTxt;
      case 'botplayTxt': manager.psychHud?.botplayTxt;
      case 'songPercent': manager.psychHud?.songPercent ?? 0.0;
      case 'ratingPercent': currentRating();
      case 'ratingName': currentRatingName();
      case 'ratingFC': ratingFC(Highscore.tallies);
      case 'totalPlayed': Highscore.tallies.totalNotesHit + Highscore.tallies.missed;
      case 'totalNotesHit': Highscore.tallies.sick + Highscore.tallies.good * 0.67 + Highscore.tallies.bad * 0.34;
      case 'camFollow': game.cameraFollowPoint;
      case 'camFollowPos': cameraPosition;
      case 'defaultCamZoom': game.currentCameraZoom;
      case 'songMisses': Highscore.tallies.missed;
      case 'songHits': Highscore.tallies.totalNotesHit;
      case 'combo': Highscore.tallies.combo;
      case 'sicks': Highscore.tallies.sick;
      case 'goods': Highscore.tallies.good;
      case 'bads': Highscore.tallies.bad;
      case 'shits': Highscore.tallies.shit;
      case 'cpuControlled': game.isBotPlayMode;
      case 'practiceMode': game.isPracticeMode;
      case 'inCutscene': game.isInCutscene;
      case 'songSpeed': game.playerStrumline?.scrollSpeed ?? 1.0;
      case 'inst': FlxG.sound.music;
      case 'notes': activeNotes(game);
      case 'grpNoteSplashes': noteSplashes(game);
      case 'unspawnNotes': pendingNotes(game);
      case 'playerStrums' | 'opponentStrums' | 'strumLineNotes': strumGroup(game, name);
      case 'game' | 'this' | 'instance': game;
      case 'boyfriendCameraOffset': floatArray(Reflect.field(stageFile(manager), 'camera_boyfriend'), [0, 0]);
      case 'opponentCameraOffset': floatArray(Reflect.field(stageFile(manager), 'camera_opponent'), [0, 0]);
      case 'girlfriendCameraOffset': floatArray(Reflect.field(stageFile(manager), 'camera_girlfriend'), [0, 0]);
      case 'cameraSpeed': game.cameraSpeedOverride ?? LuaFunctions.toFloat(Reflect.field(stageFile(manager), 'camera_speed'), 1);
      case 'camZooming': Preferences.zoomCamera && game.camZooming;
      case 'isPixelStage': Reflect.field(stageFile(manager), 'isPixelStage') == true;
      case 'stageData': stageFile(manager);
      default: NOT_FOUND;
    };
  }

  @:access(funkin.play.notes.Strumline)
  static function noteSplashes(game:PlayState):Array<Dynamic>
  {
    final result:Array<Dynamic> = [];
    for (strumline in [game.playerStrumline, game.opponentStrumline])
    {
      if (strumline == null || strumline.noteSplashes == null) continue;
      for (splash in strumline.noteSplashes.members) if (splash != null) result.push(splash);
    }
    return result;
  }

  public static function setAlias(manager:LuaScriptManager, name:String, value:Dynamic):Bool
  {
    final game:PlayState = manager.game;
    switch (name)
    {
      case 'defaultCamZoom':
        game.currentCameraZoom = LuaFunctions.toFloat(value, game.currentCameraZoom);
      case 'camZoomingMult':
        final mult:Float = LuaFunctions.toFloat(value, 1);
        manager.camZoomingMult = mult;
        game.cameraBopIntensity = 1 + (funkin.util.Constants.DEFAULT_BOP_INTENSITY - 1) * mult;
        game.hudCameraZoomIntensity = 0.03 * mult;
      case 'cameraSpeed':
        game.cameraSpeedOverride = value == null ? null : LuaFunctions.toFloat(value, 1);
        if (game.subState == null) FlxG.camera.followLerp = game.getCameraFollowRate();
      case 'songMisses':
        Highscore.tallies.missed = Std.int(LuaFunctions.toFloat(value));
      case 'songHits':
        Highscore.tallies.totalNotesHit = Std.int(LuaFunctions.toFloat(value));
      case 'combo':
        Highscore.tallies.combo = Std.int(LuaFunctions.toFloat(value));
      case 'cpuControlled':
        game.isBotPlayMode = value == true;
      case 'practiceMode':
        game.isPracticeMode = value == true;
      case 'inCutscene':
        game.isInCutscene = value == true;
      case 'showRating':
        if (game.comboPopUps != null) game.comboPopUps.showRating = value != false;
        MultiSlice.setGlobal('lua:showRating', value != false);
      case 'showComboNum' | 'showCombo':
        if (game.comboPopUps != null) game.comboPopUps.showComboNum = value != false;
        MultiSlice.setGlobal('lua:$name', value != false);
      case 'songSpeed':
        final speed:Float = LuaFunctions.toFloat(value, 1);
        if (game.playerStrumline != null) game.playerStrumline.scrollSpeed = speed;
        if (game.opponentStrumline != null) game.opponentStrumline.scrollSpeed = speed;
      default:
        return false;
    }
    return true;
  }

  static function reorder(manager:LuaScriptManager, tag:Dynamic, mode:String, otherTag:Dynamic):Bool
  {
    final game:PlayState = manager.game;
    final object:Null<FlxBasic> = LuaFunctions.getBasic(manager, Std.string(tag));
    if (object == null) return false;
    final other:Null<FlxBasic> = otherTag == null ? null : LuaFunctions.getBasic(manager, Std.string(otherTag));
    if ((mode == 'before' || mode == 'after' || mode == 'swap') && other == null) return false;
    final stage = game.currentStage;
    if (stage != null && stage.members.contains(cast object))
    {
      var lowest:Int = 0;
      var highest:Int = 0;
      for (member in stage.members)
      {
        if (member == null || member == object) continue;
        if (member.zIndex < lowest) lowest = member.zIndex;
        if (member.zIndex > highest) highest = member.zIndex;
      }
      switch (mode)
      {
        case 'front':
          object.zIndex = highest + 1;
        case 'back':
          object.zIndex = lowest - 1;
        case 'before':
          object.zIndex = other.zIndex - 1;
        case 'after':
          object.zIndex = other.zIndex + 1;
        case 'swap':
          final z:Int = object.zIndex;
          object.zIndex = other.zIndex;
          other.zIndex = z;
        default:
          return false;
      }
      stage.refresh();
      return true;
    }
    switch (mode)
    {
      case 'front':
        game.moveToFront(object);
      case 'back':
        game.moveToBack(object);
      case 'before':
        game.insertBefore(other, object);
      case 'after':
        game.insertAfter(other, object);
      case 'swap':
        return game.swap(object, other);
      default:
        return false;
    }
    return true;
  }

  static function pendingEvents(game:PlayState):Array<Dynamic>
  {
    final events:Null<Array<funkin.data.song.SongData.SongEventData>> = @:privateAccess game.songEvents;
    if (events == null) return [];
    final result:Array<Dynamic> = [];
    for (event in events)
    {
      if (event == null || event.activated) continue;
      final value:Dynamic = event.value;
      final psychName:Dynamic = value == null ? null : Reflect.field(value, 'psychName');
      final value1:Dynamic = value == null ? null : Reflect.field(value, 'psychValue1');
      final value2:Dynamic = value == null ? null : Reflect.field(value, 'psychValue2');
      result.push({
        event: psychName != null ? Std.string(psychName) : event.eventKind,
        value1: value1 != null ? Std.string(value1) : '',
        value2: value2 != null ? Std.string(value2) : '',
        strumTime: event.time
      });
    }
    return result;
  }

  static function groupItem(game:PlayState, group:String, index:Int):Dynamic
  {
    final strums:Null<Array<FlxSprite>> = strumGroup(game, group);
    if (strums != null) return index >= 0 && index < strums.length ? strums[index] : null;
    if (group == 'grpNoteSplashes')
    {
      final splashes:Array<Dynamic> = noteSplashes(game);
      return index >= 0 && index < splashes.length ? splashes[index] : null;
    }
    if (group == 'notes')
    {
      if (index >= LOOSE_NOTE_BASE) return looseNotes.get(index);
      final notes:Array<NoteSprite> = activeNotes(game);
      return index >= 0 && index < notes.length ? notes[index] : null;
    }
    if (group == 'unspawnNotes')
    {
      final notes:Array<Dynamic> = pendingNotes(game);
      return index >= 0 && index < notes.length ? notes[index] : null;
    }
    final target:Dynamic = LuaFunctions.getPath(LuaScriptManager.current, group);
    if (Std.isOfType(target, Array))
    {
      final list:Array<Dynamic> = target;
      return index >= 0 && index < list.length ? list[index] : null;
    }
    if (Std.isOfType(target, FlxTypedGroup))
    {
      final members:Array<Dynamic> = (cast target : FlxTypedGroup<FlxBasic>).members;
      return index >= 0 && index < members.length ? members[index] : null;
    }
    return null;
  }

  static function noteDataOf(item:Dynamic):Null<funkin.data.song.SongData.SongNoteData>
  {
    if (item == null) return null;
    if (Std.isOfType(item, NoteSprite)) return (cast item : NoteSprite).noteData;
    if (Reflect.hasField(item, '_note')) return Reflect.field(item, '_note');
    return null;
  }

  static function noteField(note:NoteSprite, field:String):Dynamic
  {
    if (funkin.modding.psych.PsychNoteFlags.handles(field))
    {
      if (funkin.modding.psych.PsychNoteFlags.has(note.noteData, field)) return funkin.modding.psych.PsychNoteFlags.get(note.noteData, field);
      return switch (field)
      {
        case 'gfNote': funkin.modding.psych.PsychNoteFlags.isGfNote(note.noteData);
        case 'noAnimation': funkin.modding.psych.PsychNoteFlags.noAnimation(note.noteData);
        case 'animSuffix': funkin.modding.psych.PsychNoteFlags.suffix(note.noteData) == '' ? '' : '-' + funkin.modding.psych.PsychNoteFlags.suffix(note.noteData);
        case 'multAlpha': 1;
        case 'hitHealth': 0.023;
        case 'multSpeed': 1.0;
        case 'missHealth': 0.0475;
        case 'noteSplashTexture' | 'noteSplashData.texture': '';
        case 'noteSplashData.a': 0.6;
        case 'noteSplashHue' | 'noteSplashSat' | 'noteSplashBrt': 0;
        default: false;
      };
    }
    return switch (field)
    {
      case 'strumTime': note.strumTime;
      case 'noteData': note.noteData?.getDirection() ?? 0;
      case 'mustPress': note.noteData?.getMustHitNote() ?? false;
      case 'noteType': note.kind ?? '';
      case 'isSustainNote': false;
      case 'sustainLength': note.noteData?.length ?? 0;
      case 'wasGoodHit' | 'hitByOpponent': note.hasBeenHit;
      case 'canBeHit': note.mayHit;
      case 'tooLate': note.handledMiss;
      default: LuaFunctions.getChain(note, field);
    };
  }

  public static function register(script:LuaScript, manager:LuaScriptManager):Void
  {
    final game:PlayState = manager.game;
    setGlobals(script, game);

    script.addCallback('getPropertyFromGroup', function(args:Array<Dynamic>):Dynamic
    {
      final item:Dynamic = groupItem(game, Std.string(args[0]), Std.int(LuaFunctions.toFloat(args[1])));
      if (item == null) return null;
      final field:String = Std.string(args[2]);
      if (funkin.modding.psych.PsychNoteFlags.isRgbField(field) && noteDataOf(item) != null) return funkin.modding.psych.PsychNoteFlags.getRgb(noteDataOf(item), field);
      if (Std.isOfType(item, NoteSprite)) return noteField(item, field);
      if (field == 'downScroll' && Std.isOfType(item, funkin.play.notes.StrumlineNote))
        return ((cast item : funkin.play.notes.StrumlineNote).isPlayer ? game.playerStrumline : game.opponentStrumline)?.isDownscroll ?? Preferences.downscroll;
      return LuaFunctions.getChain(item, field);
    });
    script.addCallback('setPropertyFromGroup', function(args:Array<Dynamic>):Dynamic
    {
      final item:Dynamic = groupItem(game, Std.string(args[0]), Std.int(LuaFunctions.toFloat(args[1])));
      if (item == null) return null;
      final field:String = Std.string(args[2]);
      switch (field)
      {
        case 'texture':
          if (Std.isOfType(item, NoteSprite) || Std.isOfType(item, funkin.play.notes.StrumlineNote)) Reflect.setProperty(item, 'texture', args[3] == null ? '' : Std.string(args[3]));
          else
          {
            Reflect.setField(item, 'texture', args[3] == null ? '' : Std.string(args[3]));
            funkin.modding.psych.PsychNoteSkin.apply(item, Reflect.field(item, 'texture'));
          }
        case 'downScroll' if (Std.isOfType(item, funkin.play.notes.StrumlineNote)):
          final strumline:Null<funkin.play.notes.Strumline> = (cast item : funkin.play.notes.StrumlineNote).isPlayer ? game.playerStrumline : game.opponentStrumline;
          strumline?.setDownscroll(args[3] == true);
        case 'noteSplashData.useRGB':
          if (args[3] == false) funkin.modding.psych.PsychNoteSkin.disableColors(game);
        case _ if (funkin.modding.psych.PsychNoteFlags.isRgbField(field)):
          if (Std.isOfType(item, funkin.play.notes.StrumlineNote))
          {
            if (field == 'rgbShader.enabled' && args[3] == false) (cast item : funkin.play.notes.StrumlineNote).shader = null;
          }
          else if (noteDataOf(item) != null)
          {
            final shader = funkin.modding.psych.PsychNoteFlags.setRgb(noteDataOf(item), field, args[3]);
            if (Std.isOfType(item, NoteSprite))
            {
              final note:NoteSprite = cast item;
              note.shader = funkin.modding.psych.PsychNoteFlags.rgbDisabled(note.noteData) ? null : shader ?? note.shader;
              if (note.holdNoteSprite != null) note.holdNoteSprite.shader = funkin.modding.psych.PsychNoteFlags.rgbDisabled(note.noteData) ? funkin.play.notes.Strumline.NO_COLOR_SHADER : shader;
            }
          }
        case _ if (funkin.modding.psych.PsychNoteFlags.handles(field) && noteDataOf(item) != null):
          funkin.modding.psych.PsychNoteFlags.set(noteDataOf(item), field, args[3]);
          if (!Std.isOfType(item, NoteSprite)) Reflect.setField(item, field, args[3]);
          else if (field == 'multAlpha') (cast item : NoteSprite).alpha = LuaFunctions.toFloat(args[3], 1);
          else if (field == 'multSpeed')
          {
            final note:NoteSprite = cast item;
            note.speedMultiplier = funkin.modding.psych.PsychNoteRules.speed(note.noteData);
            if (note.holdNoteSprite != null) note.holdNoteSprite.speedMultiplier = note.speedMultiplier;
          }
        default:
          LuaFunctions.setChain(item, field, args[3]);
      }
      return null;
    });

    script.addCallback('setHealth', function(args:Array<Dynamic>):Dynamic
    {
      game.health = LuaFunctions.toFloat(args[0], game.health);
      return null;
    });
    script.addCallback('getHealth', _ -> game.health);
    script.addCallback('addHealth', function(args:Array<Dynamic>):Dynamic
    {
      game.health += LuaFunctions.toFloat(args[0]);
      return null;
    });
    script.addCallback('addScore', function(args:Array<Dynamic>):Dynamic
    {
      game.songScore += LuaFunctions.toFloat(args[0]);
      return null;
    });
    script.addCallback('setScore', function(args:Array<Dynamic>):Dynamic
    {
      game.songScore = LuaFunctions.toFloat(args[0]);
      return null;
    });
    script.addCallback('getScore', _ -> Std.int(game.songScore));
    script.addCallback('addMisses', function(args:Array<Dynamic>):Dynamic
    {
      Highscore.tallies.missed += Std.int(LuaFunctions.toFloat(args[0]));
      return null;
    });
    script.addCallback('setMisses', function(args:Array<Dynamic>):Dynamic
    {
      Highscore.tallies.missed = Std.int(LuaFunctions.toFloat(args[0]));
      return null;
    });
    script.addCallback('getMisses', _ -> Highscore.tallies.missed);
    script.addCallback('addHits', function(args:Array<Dynamic>):Dynamic
    {
      Highscore.tallies.totalNotesHit += Std.int(LuaFunctions.toFloat(args[0]));
      return null;
    });
    script.addCallback('setHits', function(args:Array<Dynamic>):Dynamic
    {
      Highscore.tallies.totalNotesHit = Std.int(LuaFunctions.toFloat(args[0]));
      return null;
    });
    script.addCallback('getHits', _ -> Highscore.tallies.totalNotesHit);
    script.addCallback('setRatingPercent', function(args:Array<Dynamic>):Dynamic
    {
      manager.setAll('rating', LuaFunctions.toFloat(args[0], 0));
      return null;
    });
    script.addCallback('setRatingName', function(args:Array<Dynamic>):Dynamic
    {
      manager.setAll('ratingName', Std.string(args[0]));
      return null;
    });
    script.addCallback('setRatingFC', function(args:Array<Dynamic>):Dynamic
    {
      manager.setAll('ratingFC', Std.string(args[0]));
      return null;
    });

    script.addCallback('getColorFromHex', args -> (LuaFunctions.parseColor(args[0], FlxColor.WHITE) : Int));
    script.addCallback('getMidpointX', args -> midpoint(LuaFunctions.getObject(manager, Std.string(args[0])), true, false));
    script.addCallback('getMidpointY', args -> midpoint(LuaFunctions.getObject(manager, Std.string(args[0])), false, false));
    script.addCallback('getGraphicMidpointX', args -> midpoint(LuaFunctions.getObject(manager, Std.string(args[0])), true, true));
    script.addCallback('getGraphicMidpointY', args -> midpoint(LuaFunctions.getObject(manager, Std.string(args[0])), false, true));
    script.addCallback('getScreenPositionX', args -> LuaFunctions.getObject(manager, Std.string(args[0]))
      ?.getScreenPosition(null, manager.getCamera(args[1]))?.x ?? 0.0);
    script.addCallback('getScreenPositionY', args -> LuaFunctions.getObject(manager, Std.string(args[0]))
      ?.getScreenPosition(null, manager.getCamera(args[1]))?.y ?? 0.0);
    script.addCallback('setBlendMode', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = LuaFunctions.getObject(manager, Std.string(args[0]));
      if (sprite == null) return false;
      final blendName:String = Std.string(args[1]).toLowerCase();
      sprite.blend = blendName;
      return true;
    });
    script.addCallback('objectsOverlap', function(args:Array<Dynamic>):Dynamic
    {
      final a:Null<FlxSprite> = LuaFunctions.getObject(manager, Std.string(args[0]));
      final b:Null<FlxSprite> = LuaFunctions.getObject(manager, Std.string(args[1]));
      return a != null && b != null && a.overlaps(b);
    });
    script.addCallback('getObjectOrder', function(args:Array<Dynamic>):Dynamic
    {
      final name:String = Std.string(args[0]);
      if (name == 'uiGroup' || name == 'noteGroup')
      {
        final parts:Array<Dynamic> = name == 'uiGroup' ? [game.healthBar, game.iconP1, game.iconP2, Reflect.field(game, 'healthBarBG'), Reflect.field(game, 'scoreText')] : [game.opponentStrumline, game.playerStrumline];
        var lowest:Int = -1;
        for (part in parts)
        {
          if (part == null) continue;
          final index:Int = game.members.indexOf(part);
          if (index >= 0 && (lowest < 0 || index < lowest)) lowest = index;
        }
        return lowest;
      }
      final object:Null<FlxBasic> = LuaFunctions.getBasic(manager, name);
      if (object == null) return -1;
      final stageIndex:Int = game.currentStage?.members.indexOf(cast object) ?? -1;
      return stageIndex >= 0 ? stageIndex : game.members.indexOf(object);
    });
    script.addCallback('setObjectOrder', function(args:Array<Dynamic>):Dynamic
    {
      final object:Null<FlxBasic> = LuaFunctions.getBasic(manager, Std.string(args[0]));
      if (object == null) return false;
      final position:Int = Std.int(LuaFunctions.toFloat(args[1]));
      final stage = game.currentStage;
      if (stage != null && stage.members.contains(cast object) && Std.isOfType(object, FlxSprite))
      {
        (cast object : FunkinSprite).zIndex = position;
        stage.refresh();
        return true;
      }
      final index:Int = Std.int(Math.max(0, Math.min(position, game.members.length)));
      if (game.contains(object)) game.moveMember(object, index);
      else
        game.insert(index, object);
      return true;
    });
    script.addCallback('moveObjectToFront', args -> reorder(manager, args[0], 'front', null));
    script.addCallback('moveObjectToBack', args -> reorder(manager, args[0], 'back', null));
    script.addCallback('moveObjectBefore', args -> reorder(manager, args[0], 'before', args[1]));
    script.addCallback('moveObjectAfter', args -> reorder(manager, args[0], 'after', args[1]));
    script.addCallback('swapObjectOrder', args -> reorder(manager, args[0], 'swap', args[1]));

    script.addCallback('startCountdown', function(_):Dynamic
    {
      game.startCountdown();
      return true;
    });
    script.addCallback('endSong', function(_):Dynamic
    {
      game.endSong(true);
      return true;
    });
    script.addCallback('restartSong', function(_):Dynamic
    {
      game.needsReset = true;
      return true;
    });
    script.addCallback('exitSong', function(_):Dynamic
    {
      exitSong(game);
      return true;
    });

    script.addCallback('addCharacterToList', function(args:Array<Dynamic>):Dynamic
    {
      funkin.play.event.ChangeCharacterSongEvent.preload(Std.string(args[0]));
      return null;
    });
    script.addCallback('precacheImage', function(args:Array<Dynamic>):Dynamic
    {
      if (funkin.graphics.TextureBudget.hasRoom()) funkin.assets.Assets.cacheFlxGraphic(funkin.assets.Paths.image(Std.string(args[0]), false));
      return null;
    });
    script.addCallback('precacheSound', function(args:Array<Dynamic>):Dynamic
    {
      funkin.assets.Assets.cacheSound(funkin.assets.Paths.sound(Std.string(args[0]), false));
      return null;
    });
    script.addCallback('precacheMusic', function(args:Array<Dynamic>):Dynamic
    {
      funkin.assets.Assets.cacheSound(funkin.assets.Paths.file('music/${Std.string(args[0])}', Constants.EXT_SOUND, false));
      return null;
    });

    script.addCallback('luaTextExists', args -> manager.texts.exists(Std.string(args[0])));
    script.addCallback('getTextString', function(args:Array<Dynamic>):Dynamic
    {
      final text:Null<FlxText> = LuaFunctions.textOf(manager, args[0]);
      if (text != null) return text.text;
      final target:Dynamic = LuaFunctions.getPath(manager, Std.string(args[0]));
      return Std.isOfType(target, flixel.text.FlxBitmapText) ? (cast target : flixel.text.FlxBitmapText).text : '';
    });
    script.addCallback('setTextFont', function(args:Array<Dynamic>):Dynamic
    {
      final text:Null<FlxText> = LuaFunctions.textOf(manager, args[0]);
      if (text != null) text.font = funkin.assets.Paths.font('fonts/${Std.string(args[1])}', '', false);
      return null;
    });
    script.addCallback('setTextBorder', function(args:Array<Dynamic>):Dynamic
    {
      final text:Null<FlxText> = LuaFunctions.textOf(manager, args[0]);
      if (text == null) return null;
      final size:Float = LuaFunctions.toFloat(args[1], 1);
      text.setBorderStyle(size > 0 ? OUTLINE : NONE, LuaFunctions.parseColor(args[2], FlxColor.BLACK), size);
      return null;
    });
    script.addCallback('setTextWidth', function(args:Array<Dynamic>):Dynamic
    {
      final text:Null<FlxText> = LuaFunctions.textOf(manager, args[0]);
      if (text != null) text.fieldWidth = LuaFunctions.toFloat(args[1], text.fieldWidth);
      return null;
    });
    script.addCallback('setTextItalic', function(args:Array<Dynamic>):Dynamic
    {
      final text:Null<FlxText> = LuaFunctions.textOf(manager, args[0]);
      if (text != null) text.italic = args[1] == true;
      return null;
    });

    script.addCallback('mouseClicked', args -> mouseState(args[0], 0));
    script.addCallback('mousePressed', args -> mouseState(args[0], 1));
    script.addCallback('mouseReleased', args -> mouseState(args[0], 2));
    script.addCallback('getMouseX', args -> FlxG.mouse.getViewPosition(manager.getCamera(args[0])).x);
    script.addCallback('getMouseY', args -> FlxG.mouse.getViewPosition(manager.getCamera(args[0])).y);

    script.addCallback('addOffset', function(args:Array<Dynamic>):Dynamic
    {
      final target:Dynamic = LuaFunctions.getPath(manager, Std.string(args[0]));
      if (Std.isOfType(target, funkin.play.stage.Bopper))
      {
        (cast target : funkin.play.stage.Bopper).setAnimationOffsets(Std.string(args[1]), LuaFunctions.toFloat(args[2]), LuaFunctions.toFloat(args[3]));
        return true;
      }
      return false;
    });
    script.addCallback('getCharacterX', args -> LuaFunctions.getCharacter(game, Std.string(args[0]))?.x ?? 0.0);
    script.addCallback('getCharacterY', args -> LuaFunctions.getCharacter(game, Std.string(args[0]))?.y ?? 0.0);
    script.addCallback('setCharacterX', function(args:Array<Dynamic>):Dynamic
    {
      final character:Null<BaseCharacter> = LuaFunctions.getCharacter(game, Std.string(args[0]));
      if (character != null) character.x = LuaFunctions.toFloat(args[1], character.x);
      return null;
    });
    script.addCallback('setCharacterY', function(args:Array<Dynamic>):Dynamic
    {
      final character:Null<BaseCharacter> = LuaFunctions.getCharacter(game, Std.string(args[0]));
      if (character != null) character.y = LuaFunctions.toFloat(args[1], character.y);
      return null;
    });
    script.addCallback('objectPlayAnimation', function(args:Array<Dynamic>):Dynamic
    {
      final target:Dynamic = LuaFunctions.getPath(manager, Std.string(args[0]));
      final anim:String = Std.string(args[1]);
      if (Std.isOfType(target, funkin.play.stage.Bopper)) (cast target : funkin.play.stage.Bopper).playAnimation(anim, args[2] == true);
      else if (Std.isOfType(target, FlxSprite))
        (cast target : FlxSprite).animation.playIfExists(anim, args[2] == true, false, Std.int(LuaFunctions.toFloat(args[3], 0)));
      return null;
    });
    script.addCallback('loadGraphic', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = LuaFunctions.getObject(manager, Std.string(args[0]));
      if (sprite == null) return false;
      final path = funkin.assets.Paths.image(LuaFunctions.imageKey(Std.string(args[1]), script.ownerMod));
      final width:Int = Std.int(LuaFunctions.toFloat(args[2], 0));
      final height:Int = Std.int(LuaFunctions.toFloat(args[3], 0));
      sprite.loadGraphic(funkin.assets.Assets.getFlxGraphic(path), width > 0 || height > 0, width, height);
      return true;
    });
    script.addCallback('loadFrames', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = LuaFunctions.getObject(manager, Std.string(args[0]));
      if (sprite == null || !Std.isOfType(sprite, FunkinSprite)) return false;
      (cast sprite : FunkinSprite).loadSparrow(LuaFunctions.imageKey(Std.string(args[1]), script.ownerMod));
      return true;
    });

    script.addCallback('startTween', function(args:Array<Dynamic>):Dynamic
    {
      final target:Dynamic = LuaFunctions.getPath(manager, Std.string(args[1]));
      final options:Dynamic = args[4];
      final ease:Dynamic = options == null ? 'linear' : Reflect.field(options, 'ease') ?? 'linear';
      return LuaFunctions.startTween(manager, Std.string(args[0]), target, args[2], LuaFunctions.toFloat(args[3], 1), ease);
    });
    script.addCallback('setOnLuas', function(args:Array<Dynamic>):Dynamic
    {
      manager.setAll(Std.string(args[0]), args[1]);
      return null;
    });
    script.addCallback('setOnScripts', function(args:Array<Dynamic>):Dynamic
    {
      manager.setAll(Std.string(args[0]), args[1]);
      return null;
    });
    script.addCallback('callOnScripts', args -> manager.callAll(Std.string(args[0]), Std.isOfType(args[1], Array) ? args[1] : []));
    script.addCallback('getModSetting', args -> MultiSlice.getModOption(args[1] == null || Std.string(args[1]) == '' ? (script.ownerMod ?? '') : Std.string(args[1]), Std.string(args[0]), null));
    script.addCallback('setHealthBarColors', function(args:Array<Dynamic>):Dynamic
    {
      game.setHealthBarColors(args[0] == null ? null : LuaFunctions.parseColor(args[0], FlxColor.RED),
        args[1] == null ? null : LuaFunctions.parseColor(args[1], FlxColor.LIME));
      return null;
    });

    script.addCallback('stringStartsWith', args -> Std.string(args[0]).startsWith(Std.string(args[1])));
    script.addCallback('stringEndsWith', args -> Std.string(args[0]).endsWith(Std.string(args[1])));
    script.addCallback('stringSplit', args -> Std.string(args[0]).split(Std.string(args[1])));
    script.addCallback('stringTrim', args -> Std.string(args[0]).trim());
    script.addCallback('checkFileExists', args -> openfl.utils.Assets.exists('assets/' + Std.string(args[0]))
      || openfl.utils.Assets.exists(Std.string(args[0])));
    script.addCallback('getTextFromFile', function(args:Array<Dynamic>):Dynamic
    {
      final path:String = Std.string(args[0]);
      for (candidate in ['assets/$path', path])
      {
        if (openfl.utils.Assets.exists(candidate)) return openfl.utils.Assets.getText(candidate);
      }
      return null;
    });
    var hscript:Null<PsychHScript> = null;
    final getHScript = () ->
    {
      if (hscript == null) hscript = new PsychHScript(manager, script);
      return hscript;
    };
    script.addCallback('runHaxeCode', function(args:Array<Dynamic>):Dynamic
    {
      final code:String = args[0] == null ? '' : Std.string(args[0]);
      if (code.trim().length == 0) return null;
      final funcArgs:Null<Array<Dynamic>> = Std.isOfType(args[3], Array) ? args[3] : null;
      return getHScript().run(code, args[1], args[2] == null ? null : Std.string(args[2]), funcArgs);
    });
    script.addCallback('runHaxeFunction', function(args:Array<Dynamic>):Dynamic
    {
      final funcArgs:Array<Dynamic> = Std.isOfType(args[1], Array) ? args[1] : [];
      return getHScript().call(Std.string(args[0]), funcArgs);
    });
    script.addCallback('addHaxeLibrary', function(args:Array<Dynamic>):Dynamic
    {
      getHScript().addLibrary(Std.string(args[0]), args[1] == null ? null : Std.string(args[1]));
      return null;
    });
    script.addCallback('instanceArg', function(args:Array<Dynamic>):Dynamic
    {
      final name:String = Std.string(args[0]);
      return args[1] == null ? '$INSTANCE_PREFIX::$name' : '$INSTANCE_PREFIX::$name::${Std.string(args[1])}';
    });

    script.addCallback('playSound', function(args:Array<Dynamic>):Dynamic
    {
      final key:String = Std.string(args[0]);
      final volume:Float = LuaFunctions.toFloat(args[1], 1);
      final tag:String = args[2] == null ? '' : Std.string(args[2]);
      final path = funkin.assets.Paths.sound(key);
      if (tag.length == 0)
      {
        FunkinSound.playOnce(path.toString(), volume);
        return null;
      }
      stopSound(manager, tag);
      final sound:Null<FunkinSound> = FunkinSound.load(path.toFlxSoundAsset(), volume, args[3] == true, true, true, false, null, () ->
      {
        manager.sounds.remove(tag);
        manager.callAll('onSoundFinished', [tag]);
      });
      if (sound != null) manager.sounds.set(tag, sound);
      return tag;
    });
    script.addCallback('stopSound', function(args:Array<Dynamic>):Dynamic
    {
      final tag:String = args[0] == null ? '' : Std.string(args[0]);
      if (tag.length == 0) FlxG.sound.music?.stop();
      else
        stopSound(manager, tag);
      return null;
    });
    script.addCallback('pauseSound', function(args:Array<Dynamic>):Dynamic
    {
      soundOf(manager, args[0])?.pause();
      return null;
    });
    script.addCallback('resumeSound', function(args:Array<Dynamic>):Dynamic
    {
      soundOf(manager, args[0])?.resume();
      return null;
    });
    script.addCallback('luaSoundExists', args -> manager.sounds.exists(Std.string(args[0])));
    script.addCallback('setSoundVolume', function(args:Array<Dynamic>):Dynamic
    {
      final sound = soundOf(manager, args[1]);
      if (sound != null) sound.volume = LuaFunctions.toFloat(args[0], 1);
      return null;
    });
    script.addCallback('getSoundVolume', args -> soundOf(manager, args[0])?.volume ?? 0.0);
    script.addCallback('getSoundTime', args -> soundOf(manager, args[0])?.time ?? 0.0);
    script.addCallback('setSoundTime', function(args:Array<Dynamic>):Dynamic
    {
      final sound = soundOf(manager, args[0]);
      if (sound != null) sound.time = LuaFunctions.toFloat(args[1]);
      return null;
    });
    script.addCallback('soundFadeIn', function(args:Array<Dynamic>):Dynamic
    {
      soundOf(manager, args[0])?.fadeIn(LuaFunctions.toFloat(args[1], 1), LuaFunctions.toFloat(args[2], 0), LuaFunctions.toFloat(args[3], 1));
      return null;
    });
    script.addCallback('soundFadeOut', function(args:Array<Dynamic>):Dynamic
    {
      soundOf(manager, args[0])?.fadeOut(LuaFunctions.toFloat(args[1], 1), LuaFunctions.toFloat(args[2], 0));
      return null;
    });
    script.addCallback('musicFadeIn', function(args:Array<Dynamic>):Dynamic
    {
      FlxG.sound.music?.fadeIn(LuaFunctions.toFloat(args[0], 1), LuaFunctions.toFloat(args[1], 0), LuaFunctions.toFloat(args[2], 1));
      return null;
    });
    script.addCallback('musicFadeOut', function(args:Array<Dynamic>):Dynamic
    {
      FlxG.sound.music?.fadeOut(LuaFunctions.toFloat(args[0], 1), LuaFunctions.toFloat(args[1], 0));
      return null;
    });
  }

  static function soundOf(manager:LuaScriptManager, tag:Dynamic):Null<flixel.sound.FlxSound>
  {
    final name:String = tag == null ? '' : Std.string(tag);
    if (name.length == 0) return FlxG.sound.music;
    return manager.sounds.get(name);
  }

  static function stopSound(manager:LuaScriptManager, tag:String):Void
  {
    final sound:Null<FunkinSound> = manager.sounds.get(tag);
    if (sound == null) return;
    sound.stop();
    manager.sounds.remove(tag);
  }

  static function mouseState(button:Dynamic, mode:Int):Bool
  {
    final name:String = button == null ? 'left' : Std.string(button).toLowerCase();
    return switch (name)
    {
      case 'right': mode == 0 ? FlxG.mouse.justPressedRight : (mode == 1 ? FlxG.mouse.pressedRight : FlxG.mouse.justReleasedRight);
      case 'middle': mode == 0 ? FlxG.mouse.justPressedMiddle : (mode == 1 ? FlxG.mouse.pressedMiddle : FlxG.mouse.justReleasedMiddle);
      default: mode == 0 ? FlxG.mouse.justPressed : (mode == 1 ? FlxG.mouse.pressed : FlxG.mouse.justReleased);
    };
  }

  static function exitSong(game:PlayState):Void
  {
    game.deathCounter = 0;
    final wasStoryMode:Bool = PlayStatePlaylist.isStoryMode;
    final targetState:flixel.util.typeLimit.NextState = wasStoryMode ? () -> new funkin.ui.story.StoryMenuState() : () -> funkin.ui.freeplay.FreeplayState.build({
      forceSkipIntro: true
    });
    if (wasStoryMode) PlayStatePlaylist.reset();
    funkin.ui.transition.Transition.switchState(targetState, {
      shouldStopMusic: true,
      shouldPurgeCache: wasStoryMode
    });
  }
}
#end
