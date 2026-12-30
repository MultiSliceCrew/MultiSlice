package funkin.modding.lua;

#if FEATURE_LUA
import funkin.modding.psych.ModIdClaims;
import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.audio.FunkinSound;
import funkin.graphics.FunkinSprite;
import funkin.modding.psych.PsychNoteAccess;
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
    script.set('Function_StopLua', LuaScript.FUNCTION_STOP_LUA);
    script.set('Function_StopAll', LuaScript.FUNCTION_STOP_ALL);
    script.set('Function_StopHScript', LuaScript.FUNCTION_STOP_HSCRIPT);
    script.set('luaDebugMode', false);
    script.set('luaDeprecatedWarnings', true);
    script.set('inChartEditor', false);
    script.set('cameraX', 0.0);
    script.set('cameraY', 0.0);
    script.set('psychVersion', PSYCH_VERSION);
    script.set('buildTarget', MultiSlice.getPlatform() == 'web' ? 'browser' : MultiSlice.getPlatform());
    script.set('currentModDirectory', script.ownerMod ?? '');
    script.set('modFolder', script.ownerMod);

    final chart = game.currentChart;
    final difficulties:Array<String> = game.currentSong?.listDifficulties(game.currentVariation) ?? [];
    script.set('songPath', funkin.modding.codename.CodenameSongs.originalFolder(game.currentSong?.id ?? ''));
    script.set('curStage', stageName(game.currentStageId));
    script.set('difficultyName', game.currentDifficulty);
    script.set('difficulty', Std.int(Math.max(0, difficulties.indexOf(game.currentDifficulty))));
    script.set('difficultyPath', game.currentDifficulty);
    script.set('difficultyNameTranslation', funkin.modding.psych.PsychBackend.PsychLanguage.getPhrase('difficulty_${game.currentDifficulty}', game.currentDifficulty));
    script.set('loadedSongName', game.currentSong?.songName ?? '');
    script.set('loadedSongPath', game.currentSong?.id ?? '');
    script.set('chartPath', 'data/${game.currentSong?.id ?? ''}/${game.currentSong?.id ?? ''}.json');
    script.set('deaths', game.deathCounter);
    script.set('noteSkin', 'Default');
    script.set('splashSkin', 'Psych');
    script.set('splashAlpha', Preferences.splashOpacity / 100);
    script.set('noteSkinPostfix', '');
    script.set('splashSkinPostfix', '');
    final week = weekOf(game.currentSong?.id);
    script.set('weekRaw', week.index);
    script.set('week', week.id);
    if (script.isPsych)
    {
      final label:String = Reflect.field(funkin.modding.psych.PsychSong.of(game), 'difficultyName') ?? difficultyLabel(game.currentDifficulty);
      final path:String = funkin.modding.psych.PsychDataConverter.formatSongPath(game.currentSong?.songName ?? '');
      script.set('difficultyName', label);
      script.set('difficultyNameTranslation', funkin.modding.psych.PsychBackend.PsychLanguage.getPhrase('difficulty_$label', label));
      script.set('songPath', path);
      script.set('loadedSongPath', path);
    }
    script.set('seenCutscene', LuaScriptManager.seenCutscene);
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

  static final keySettings:Map<String, Dynamic> = [];

  public static function modSetting(modId:String, id:String):Dynamic
  {
    final value:Dynamic = MultiSlice.getModOption(modId, id, null);
    var keys:Dynamic = keySettings.get(modId);
    if (keys == null)
    {
      keys = {};
      final raw:Dynamic = funkin.util.file.JsonUtil.parseLenient(MultiSlice.readModFile(modId, 'data/settings.json') ?? '[]');
      if (Std.isOfType(raw, Array)) for (entry in (raw : Array<Dynamic>))
      {
        if (entry != null && (entry.type == 'keybind' || entry.type == 'key') && entry.save != null) Reflect.setField(keys, Std.string(entry.save), entry);
      }
      keySettings.set(modId, keys);
    }
    final key:Dynamic = Reflect.field(keys, id);
    if (key == null || (value != null && !Std.isOfType(value, String))) return value;
    return {keyboard: value ?? key.keyboard ?? 'NONE', gamepad: key.gamepad ?? 'NONE'};
  }

  static function difficultyLabel(id:String):String
  {
    return [for (word in id.split(' ')) word.length == 0 ? word : word.charAt(0).toUpperCase() + word.substr(1)].join(' ');
  }

  static function weekOf(songId:Null<String>):{id:String, index:Int}
  {
    if (songId == null) return {id: '', index: 0};
    final levels = funkin.data.story.level.LevelRegistry.instance;
    final ids:Array<String> = levels.listSortedLevelIds();
    final campaign:Null<String> = PlayStatePlaylist.isStoryMode ? PlayStatePlaylist.campaignId : null;
    if (campaign != null) return {id: campaign, index: Std.int(Math.max(0, ids.indexOf(campaign)))};
    for (index => id in ids)
    {
      final level = levels.fetchEntry(id);
      if (level != null && level.getSongs().contains(songId)) return {id: id, index: index};
    }
    return {id: '', index: 0};
  }

  public static function startVideo(manager:LuaScriptManager, name:String, midSong:Bool):Bool
  {
    final game:PlayState = manager.game;
    final path = funkin.assets.Paths.videos(name);
    #if FEATURE_VIDEO_PLAYBACK
    if (path.exists())
    {
      funkin.modding.compat.VideoCutscene.play(path, midSong ? MIDSONG : (manager.ending ? ENDING : STARTING));
      return true;
    }
    #end
    LuaScriptManager.showMessage('Video not found: $name', FlxColor.RED);
    if (midSong) return false;
    if (manager.ending) game.endSong(true);
    else if (game.startingSong && !game.isInCountdown) game.startCountdown();
    return false;
  }

  public static function characterName(game:PlayState, slot:String):String
  {
    final character:Null<funkin.play.character.BaseCharacter> = switch (slot)
    {
      case 'player': game.currentStage?.getBoyfriend();
      case 'opponent': game.currentStage?.getDad();
      default: game.currentStage?.getGirlfriend();
    };
    if (character != null) return ModIdClaims.originalId(CHARACTER, character.characterId);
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
    for (name => value in scoreValues(LuaScriptManager.current)) script.set(name, value);
  }

  public static function scoreValues(manager:Null<LuaScriptManager>):Map<String, Dynamic>
  {
    final tallies = Highscore.tallies;
    final game:Null<PlayState> = PlayState.instance;
    return [
      'score' => (game == null ? 0 : Std.int(game.songScore) : Dynamic),
      'misses' => tallies.missed,
      'hits' => tallies.totalNotesHit,
      'combo' => tallies.combo,
      'rating' => ratingValue(manager, 'ratingPercent'),
      'ratingName' => ratingValue(manager, 'ratingName'),
      'ratingFC' => ratingValue(manager, 'ratingFC'),
      'totalPlayed' => tallies.totalNotesHit + tallies.missed,
      'totalNotesHit' => tallies.sick + tallies.good * 0.67 + tallies.bad * 0.34
    ];
  }

  public static function ratingValue(manager:Null<LuaScriptManager>, name:String):Dynamic
  {
    if (manager != null && manager.ratings.exists(name)) return manager.ratings.get(name);
    return switch (name)
    {
      case 'ratingPercent': currentRating();
      case 'ratingName':
        final tallies = Highscore.tallies;
        ratingName(manager, LuaFunctions.toFloat(ratingValue(manager, 'ratingPercent')), tallies.totalNotesHit + tallies.missed);
      default: ratingFC(Highscore.tallies);
    };
  }

  static function setRating(manager:LuaScriptManager, name:String, value:Dynamic):Void
  {
    manager.ratings.set(name, value);
    manager.pushScore();
  }

  public static function currentRating():Float
  {
    final tallies = Highscore.tallies;
    final total:Int = tallies.totalNotesHit + tallies.missed;
    return total == 0 ? 0 : (tallies.sick + tallies.good * 0.67 + tallies.bad * 0.34) / total;
  }

  static function ratingName(manager:Null<LuaScriptManager>, rating:Float, total:Int):String
  {
    if (total == 0) return '?';
    final names:Array<Dynamic> = manager?.psychState.ratingStuff ?? PsychGameState.DEFAULT_RATINGS;
    if (names.length == 0) return '?';
    if (rating < 1) for (i in 0...names.length - 1) if (rating < LuaFunctions.toFloat(names[i][1])) return Std.string(names[i][0]);
    return Std.string(names[names.length - 1][0]);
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
      if (character.psychShift != null && character.hasSymbolOrigin()) return horizontal ? psychX(character) : psychY(character);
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
    final character:Null<BaseCharacter> = funkin.modding.compat.CharacterDataParser.fetchCharacter(ModIdClaims.resolveFor(CHARACTER, id, LuaScriptManager.current?.songOwner()));
    if (character == null) return null;
    character.characterType = OTHER;
    final scale:Float = character.getBaseScale();
    character.setScale(scale);
    character.flipX = isPlayer ? !character.getDataFlipX() : character.getDataFlipX();
    final growX:Float = character.psychGrowth(scale, true);
    final growY:Float = character.psychGrowth(scale, false);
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
    'flixel.system.FlxSound' => 'flixel.sound.FlxSound',
    'flixel.system.FlxSoundGroup' => 'flixel.sound.FlxSoundGroup',
    'flixel.util.FlxPath' => 'flixel.path.FlxPath',
    'AudioEffects' => 'funkin.audio.effects.AudioEffects',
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
    'flxanimate.FlxAnimate' => 'animate.FlxAnimate',
    'flxanimate.PsychFlxAnimate' => 'animate.FlxAnimate',
    'CustomFlxColor' => 'flixel.util.FlxColor',
    'psychlua.HScript.CustomFlxColor' => 'flixel.util.FlxColor',
    'ErrorHandledRuntimeShader' => 'flixel.addons.display.FlxRuntimeShader',
    'shaders.ErrorHandledShader.ErrorHandledRuntimeShader' => 'flixel.addons.display.FlxRuntimeShader',
    'ModchartSprite' => 'funkin.graphics.FunkinSprite',
    'psychlua.ModchartSprite' => 'funkin.graphics.FunkinSprite',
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
        return haxe.Json.parse(funkin.util.file.JsonUtil.clean(openfl.utils.Assets.getText(path)));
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

  public static function stageName(id:Null<String>):String
  {
    return ModIdClaims.originalId(STAGE, id);
  }

  public static function stageFile(manager:LuaScriptManager, ?stageId:String):Dynamic
  {
    checkCache(manager);
    final game:PlayState = manager.game;
    final current:String = stageName(game.currentStageId);
    final id:String = stageId == null || stageId.length == 0 ? current : stageId;
    final cached:Dynamic = stageCache.get(id);
    if (cached != null) return cached;
    final result:Dynamic = {
      directory: '',
      defaultZoom: id == current ? (game.currentStage?.camZoom ?? 1.05) : 1.05,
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
    final own:String = id == current ? ModIdClaims.ownFile(STAGE, game.currentStageId, 'assets/stages/$id.json') : 'assets/stages/$id.json';
    final raw:Dynamic = readAssetJson([own, 'assets/data/stages/$id.json']);
    if (raw != null && Reflect.isObject(raw))
    {
      for (field in Reflect.fields(raw)) Reflect.setField(result, field, Reflect.field(raw, field));
    }
    stageCache.set(id, result);
    return result;
  }

  static function characterJson(character:BaseCharacter):Dynamic
  {
    final manager:Null<LuaScriptManager> = LuaScriptManager.current;
    if (manager != null) checkCache(manager);
    final id:String = character.characterId;
    if (characterCache.exists(id)) return characterCache.get(id);
    final name:String = ModIdClaims.originalId(CHARACTER, id);
    final raw:Dynamic = readAssetJson([ModIdClaims.ownFile(CHARACTER, id, 'assets/characters/$name.json'), 'assets/data/characters/$name.json']);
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
        | 'imageFile' | 'originalFlipX' | 'noAntialiasing' | 'hasMissAnimations' | 'vocalsFile':
      default:
        return NOT_FOUND;
    }
    final raw:Dynamic = characterJson(character);
    final rawField:String->Dynamic = (name:String) -> raw == null ? null : Reflect.field(raw, name);
    final result:Dynamic = switch (field)
    {
      case 'healthColorArray': ([for (value in floatArray(rawField('healthbar_colors'), [161, 161, 161])) Std.int(value)] : Dynamic);
      case 'cameraPosition': floatArray(rawField('camera_position'), [character._data.cameraOffsets[0], character._data.cameraOffsets[1]]);
      case 'positionArray': raw != null || character.psychShift == null || character.psychGroupShift == null ? floatArray(rawField('position'),
          [0, 0]) : [character.psychShift.x - character.psychGroupShift.x, character.psychShift.y - character.psychGroupShift.y];
      case 'singDuration': LuaFunctions.toFloat(rawField('sing_duration'), 4);
      case 'healthIcon': rawField('healthicon') ?? character._data.healthIcon?.id ?? character.characterId;
      case 'curCharacter': ModIdClaims.originalId(CHARACTER, character.characterId);
      case 'isPlayer': Std.string(character.characterType) == 'BF';
      case 'jsonScale': LuaFunctions.toFloat(rawField('scale'), character._data.scale ?? 1);
      case 'imageFile': rawField('image') ?? character._data.assetPath;
      case 'originalFlipX': rawField('flip_x') == true;
      case 'noAntialiasing': rawField('no_antialiasing') == true;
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
    ['objectPlayAnim', 'objectPlayAnimation']
  ];

  public static function registerDeprecated(script:LuaScript):Void
  {
    for (pair in DEPRECATED_ALIASES) script.aliasCallback(pair[0], pair[1]);
    final setProperty:Null<Array<Dynamic>->Dynamic> = script.getCallback('setProperty');
    final getProperty:Null<Array<Dynamic>->Dynamic> = script.getCallback('getProperty');
    final byIndices:Null<Array<Dynamic>->Dynamic> = script.getCallback('addAnimationByIndices');
    if (byIndices != null) script.addCallback('addAnimationByIndicesLoop', args -> byIndices([args[0], args[1], args[2], args[3], args[4], true]));
    if (setProperty != null) script.addCallback('setPropertyLuaSprite', args -> setProperty([Std.string(args[0]) + '.' + Std.string(args[1]), args[2]]));
    if (getProperty != null) script.addCallback('getPropertyLuaSprite', args -> getProperty([Std.string(args[0]) + '.' + Std.string(args[1])]));
  }

  public static function setEmulatedClassProperty(manager:LuaScriptManager, className:String, field:String, value:Dynamic):Bool
  {
    switch (className)
    {
      case 'ClientPrefs' | 'backend.ClientPrefs':
        final name:String = StringTools.startsWith(field, 'data.') ? field.substr(5) : field;
        final inner:Int = innerField(name);
        if (inner > 0)
        {
          final owner:String = name.substr(0, inner);
          final stored:Dynamic = emulatedClassProperty(manager, className, owner);
          if (stored == null) return false;
          LuaFunctions.setChain(stored, name.substr(inner), value);
          overridesFor(manager).set(owner, stored);
          return true;
        }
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
      case 'PlayState' | 'states.PlayState':
        if (field == 'seenCutscene')
        {
          LuaScriptManager.seenCutscene = value == true;
          return true;
        }
        if (StringTools.startsWith(field, 'instance.'))
        {
          LuaFunctions.setPath(manager, field.substr(9), value);
          return true;
        }
        if (field == 'SONG' && PsychClasses.chooseSong(value)) return true;
        if (field == 'ratingStuff' && Std.isOfType(value, Array))
        {
          manager.psychState.ratingStuff = value;
          return true;
        }
        if (!StringTools.startsWith(field, 'SONG.')) return false;
        LuaFunctions.setChain(funkin.modding.psych.PsychSong.of(manager.game), field.substr(5), value);
        if (field == 'SONG.disableNoteRGB' && value == true) funkin.modding.psych.PsychNoteSkin.disableColors(manager.game);
        if (field == 'SONG.arrowSkin' && value != null) funkin.modding.psych.PsychNoteSkin.apply(null, Std.string(value));
        return true;
      default:
        return false;
    }
  }

  /**
   * Where the path inside of a field starts, like in `comboOffset[0]` and `gameplaySettings.healthgain`.
   */
  static function innerField(name:String):Int
  {
    final dot:Int = name.indexOf('.');
    final bracket:Int = name.indexOf('[');
    if (dot < 0) return bracket;
    return bracket < 0 || dot < bracket ? dot : bracket;
  }

  public static function emulatedClassProperty(manager:LuaScriptManager, className:String, field:String):Dynamic
  {
    final game:PlayState = manager.game;
    switch (className)
    {
      case 'ClientPrefs' | 'backend.ClientPrefs':
        final name:String = StringTools.startsWith(field, 'data.') ? field.substr(5) : field;
        final inner:Int = innerField(name);
        if (inner > 0) return LuaFunctions.getChain(emulatedClassProperty(manager, className, name.substr(0, inner)), name.substr(inner));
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
          case 'fixedTimestep' | 'controllerMode' | 'imagesPersist' | 'comboCamera': false;
          case 'showFPS': #if FEATURE_DEBUG_DISPLAY Preferences.debugDisplay != funkin.ui.debug.FunkinDebugDisplay.DebugDisplayMode.Off #else false #end;
          case 'opponentStrums': Preferences.opponentNotes;
          case 'autoPause': Preferences.autoPause;
          case 'comboOffset': [0, 0, 0, 0];
          case 'loadingScreen': true;
          case 'arrowHSV': [for (i in 0...4) [0, 0, 0]];
          case 'arrowRGB' | 'arrowRGBPixel': [for (i in 0...4) [for (color in funkin.play.notes.NoteColors.psychPalette(i)) (color : Int)]];
          case 'language': (extension.language.Language.current : String);
          case 'gameplaySettings': {scrollspeed: 1, scrolltype: 'multiplicative', songspeed: 1, healthgain: 1, healthloss: 1, instakill: false, practice: false, botplay: false, opponentplay: false};
          default: null;
        }
      case 'PlayState' | 'states.PlayState':
        return switch (field)
        {
          case 'curStage': stageName(game.currentStageId);
          case 'isStoryMode': funkin.play.PlayStatePlaylist.isStoryMode;
          case 'chartingMode': game.isChartingMode;
          case 'storyDifficulty': game.currentDifficulty;
          case 'SONG.song': game.currentSong?.songName;
          case 'SONG.arrowSkin': funkin.modding.psych.PsychNoteSkin.skinOfStyle(game.getNoteStyle('player'));
          case 'SONG.splashSkin': '';
          case 'SONG.disableNoteRGB': !funkin.play.notes.NoteColors.enabled || !funkin.play.notes.NoteColors.psychRGB;
          case 'SONG.speed': game.playerStrumline?.scrollSpeed ?? 1.0;
          case 'instance': game;
          case _ if (StringTools.startsWith(field, 'instance.')): LuaFunctions.getPath(manager, field.substr(9));
          case 'deathCounter': game.deathCounter;
          case 'seenCutscene': LuaScriptManager.seenCutscene;
          case 'storyWeek': weekOf(game.currentSong?.id).index;
          case 'campaignScore': PlayStatePlaylist.campaignScore;
          case 'campaignMisses': 0;
          case 'STRUM_X': 42;
          case 'STRUM_X_MIDDLESCROLL': -278;
          case 'daPixelZoom': 6;
          case 'ratingStuff': manager.psychState.ratingStuff;
          case 'uiPrefix' | 'uiPostfix':
            final ui:Dynamic = emulatedClassProperty(manager, className, 'stageUI');
            final part:String = ui == null || ui == 'normal' ? '' : Std.string(ui).split('-pixel')[0].trim();
            field == 'uiPrefix' ? part : (part == 'pixel' || emulatedClassProperty(manager, className, 'isPixelStage') == true ? '-pixel' : '');
          case 'isPixelStage' | 'stageUI':
            final stage:Dynamic = stageFile(manager);
            final pixel:Bool = funkin.modding.psych.PsychDataConverter.isPixelStage(stage) || game.getNoteStyle('player') == 'pixel';
            field == 'isPixelStage' ? pixel : (Reflect.field(stage, 'stageUI') ?? (pixel ? 'pixel' : 'normal'));
          case _ if (StringTools.startsWith(field, 'SONG')): LuaFunctions.getChain(funkin.modding.psych.PsychSong.of(game), field.substr(4));
          default:
            final value:Dynamic = resolveAlias(manager, field);
            value != NOT_FOUND ? value : LuaFunctions.getPath(manager, field);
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
      case 'ratingPercent' | 'ratingName' | 'ratingFC': ratingValue(manager, name);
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
      case 'SONG': funkin.modding.psych.PsychSong.of(game);
      case 'curSection': Std.int(Math.max(0, @:privateAccess manager.currentSection));
      case 'curDecStep': Conductor.instance.currentStepTime;
      case 'curDecBeat': Conductor.instance.currentBeatTime;
      case 'seenCutscene': LuaScriptManager.seenCutscene;
      case 'endingSong': manager.ending;
      case 'dialogueCount': manager.dialogueCount;
      default: manager.psychState.get(name);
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
        manager.psychState.set(name, value != false);
      case 'showComboNum' | 'showCombo':
        if (game.comboPopUps != null) game.comboPopUps.showComboNum = value != false;
        manager.psychState.set(name, value != false);
      case 'ratingPercent' | 'ratingName' | 'ratingFC':
        setRating(manager, name, value);
      case 'songSpeed':
        final speed:Float = LuaFunctions.toFloat(value, 1);
        if (game.playerStrumline != null) game.playerStrumline.scrollSpeed = speed;
        if (game.opponentStrumline != null) game.opponentStrumline.scrollSpeed = speed;
      default:
        return manager.psychState.set(name, value);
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

  static function noteField(note:Dynamic, field:String):Dynamic
  {
    final value:Dynamic = PsychNoteAccess.get(note, field);
    return value == PsychNoteAccess.NOT_FOUND ? LuaFunctions.getChain(note, field) : value;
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
      if (PsychNoteAccess.isNote(item)) return noteField(item, field);
      if (field == 'downScroll' && Std.isOfType(item, funkin.play.notes.StrumlineNote))
        return (funkin.modding.psych.PsychNoteSkin.isPlayerStrum(cast item) ? game.playerStrumline : game.opponentStrumline)?.isDownscroll ?? Preferences.downscroll;
      return LuaFunctions.getChain(item, field);
    });
    script.addCallback('setPropertyFromGroup', function(args:Array<Dynamic>):Dynamic
    {
      final item:Dynamic = groupItem(game, Std.string(args[0]), Std.int(LuaFunctions.toFloat(args[1])));
      final value:Dynamic = args[5] == true || Std.isOfType(args[3], String) ? resolveInstances(manager, args[3]) : args[3];
      if (item == null) return value;
      final field:String = Std.string(args[2]);
      if (field == 'noteSplashData.useRGB' && value == false) funkin.modding.psych.PsychNoteSkin.disableColors(game);
      if (PsychNoteAccess.isNote(item))
      {
        if (!PsychNoteAccess.set(item, field, value)) LuaFunctions.setChain(item, field, value);
        return value;
      }
      if (Std.isOfType(item, funkin.play.notes.StrumlineNote))
      {
        final strum:funkin.play.notes.StrumlineNote = cast item;
        switch (field)
        {
          case 'texture':
            Reflect.setProperty(strum, 'texture', value == null ? '' : Std.string(value));
            return value;
          case 'downScroll':
            (funkin.modding.psych.PsychNoteSkin.isPlayerStrum(strum) ? game.playerStrumline : game.opponentStrumline)?.setDownscroll(value == true);
            return value;
          case 'useRGBShader' | 'rgbShader.enabled':
            if (value == false) strum.shader = null;
            return value;
          default:
            if (funkin.modding.psych.PsychNoteFlags.isRgbField(field)) return value;
        }
      }
      LuaFunctions.setChain(item, field, value);
      return value;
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
    script.addCallback('setRatingName', function(args:Array<Dynamic>):Dynamic
    {
      setRating(manager, 'ratingName', Std.string(args[0]));
      return null;
    });
    script.addCallback('setRatingFC', function(args:Array<Dynamic>):Dynamic
    {
      setRating(manager, 'ratingFC', Std.string(args[0]));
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
      PsychGameMethods.find(manager, 'addCharacterToList')(Std.string(args[0]));
      return null;
    });
    script.addCallback('precacheImage', function(args:Array<Dynamic>):Dynamic
    {
      if (funkin.graphics.texture.TextureBudget.hasRoom()) funkin.assets.Assets.cacheFlxGraphic(funkin.assets.Paths.image(Std.string(args[0]), false));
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

    script.addCallback('mouseClicked', args -> mouseState(args[0], 0));
    script.addCallback('mousePressed', args -> mouseState(args[0], 1));
    script.addCallback('mouseReleased', args -> mouseState(args[0], 2));
    script.addCallback('getMouseX', args -> FlxG.mouse.getViewPosition(manager.getCamera(args[0])).x);
    script.addCallback('getMouseY', args -> FlxG.mouse.getViewPosition(manager.getCamera(args[0])).y);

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
    script.addCallback('loadGraphic', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = LuaFunctions.getObject(manager, Std.string(args[0]));
      if (sprite == null) return false;
      final path = funkin.assets.Paths.image(funkin.modding.psych.PsychImages.key(Std.string(args[1]), script.ownerMod));
      final width:Int = Std.int(LuaFunctions.toFloat(args[2], 0));
      final height:Int = Std.int(LuaFunctions.toFloat(args[3], 0));
      sprite.loadGraphic(funkin.assets.Assets.getFlxGraphic(path), width > 0 || height > 0, width, height);
      return true;
    });

    script.addCallback('getModSetting', function(args:Array<Dynamic>):Dynamic
    {
      final modId:String = args[1] == null || Std.string(args[1]) == '' ? (script.ownerMod ?? '') : Std.string(args[1]);
      final value:Dynamic = modSetting(modId, Std.string(args[0]));
      if (value == null) script.reportError('getModSetting: "${args[0]}" could not be found inside $modId\'s settings!');
      return value;
    });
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
    return manager.sounds.get(LuaScriptManager.tagKey(name, 'sound_'));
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
