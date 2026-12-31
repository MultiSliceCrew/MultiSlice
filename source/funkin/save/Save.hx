package funkin.save;

import funkin.util.tools.ISerializable;
import flixel.util.FlxSave;
import funkin.input.Controls.Device;
import funkin.touch.ui.FunkinHitbox;
import funkin.play.scoring.Scoring.ScoringRank;
import funkin.play.scoring.Scoring;
import funkin.play.scoring.Scoring.ScoringRank;
import funkin.save.migrator.RawSaveData_v1_0_0;
import funkin.save.migrator.SaveDataMigrator;
import funkin.data.character.CharacterRegistry;
import funkin.ui.debug.charting.ChartEditorState.ChartEditorLiveInputStyle;
import funkin.ui.debug.charting.ChartEditorState.ChartEditorWaveformFilter;
import funkin.ui.debug.charting.ChartEditorState.ChartEditorWaveformPos;
import funkin.ui.debug.charting.ChartEditorState.ChartEditorTheme;
import funkin.util.file.FileUtil;
import funkin.util.macro.ConsoleMacro;
import funkin.util.macro.SaveMacro;
import funkin.util.file.SerializerUtil;
import funkin.touch.ui.FunkinHitbox;
import thx.semver.Version;
import flixel.util.FlxSave.SaveFailureType;
import flixel.util.FlxSave.LoadFailureType;
#if FEATURE_NEWGROUNDS
import funkin.api.newgrounds.Medals;
import funkin.api.newgrounds.Leaderboards;
#end

@:nullSafety
@:build(funkin.util.macro.SaveMacro.buildSaveProperties())
class Save implements ConsoleClass implements ISerializable
{
  /**
   * The current version of the save data schema.
   */
  public static final SAVE_DATA_VERSION:thx.semver.Version = '2.1.2';

  /**
   * The versions of the save data schema that are compatible with this version of the game without migration.
   */
  public static final SAVE_DATA_VERSION_RULE:thx.semver.VersionRule = '>=2.1.0 <2.2.0';

  /**
   * The underlying save data system.
   */
  public static var system:SaveSystem = new SaveSystem();

  /**
   * Singleton for our Save class
   */
  public static var instance(get, never):Save;

  /**
   * The save, for scripts made before `Save.instance` existed.
   */
  public static function get():Save
  {
    return instance;
  }

  static var _instance:Null<Save> = null;

  /**
   * The slot the current save was loaded from. Each save profile uses its own slot.
   */
  public static var currentSlot(default, null):Int = Constants.BASE_SAVE_SLOT;

  static function get_instance():Save
  {
    if (_instance == null) return load();
    return _instance;
  }

  var data:RawSaveData;

  /**
   * Load the game's save data from disk.
   *
   * @param force Whether to force a reload from disk, even if the save data is already loaded.
   * @return The resulting Save.
   */
  public static function load(force:Bool = false):Save
  {
    trace(' SAVE '.bold().bg_note_down() + ' Loading save...');

    if (force) _instance = null;
    if (!force && _instance != null) return _instance;

    // Bind save data.
    final loadedSave:Save = loadFromSlot(funkin.save.profile.SaveProfiles.lastUsedSlot());
    _instance ??= loadedSave;

    return loadedSave;
  }

  /**
   * Writes the current save, then loads the save in `slot` and makes it the current one.
   */
  public static function switchSlot(slot:Int):Save
  {
    if (_instance != null) Save.system.flush();
    final loaded:Save = loadFromSlot(slot);
    _instance = loaded;
    return loaded;
  }

  /**
   * Clear the game's save data and write the default values to disk.
   */
  public static function clearData():Void
  {
    _instance = Save.system.clearSlot(currentSlot);
  }

  /**
   * Constructing a new Save will load the default values.
   */
  @:nullSafety(Off)
  public function new(?data:RawSaveData)
  {
    this.data = data ??= Save.getDefaultData();
    repairData(this.data);
    // Build macro will inject SaveProperty initialization here automatically

    // Make sure the version number is up to date before we flush.
    updateVersionToLatest();
  }

  /**
   * @return A Save Data object representing the default values.
   */
  public static function getDefaultData():RawSaveData
  {
    #if mobile
    var refreshRate:Int = 60;
    try
    {
      final window = FlxG.stage?.window;
      if (window != null) refreshRate = Math.round(window.displayMode.refreshRate);
      else
        refreshRate = Math.round(lime.system.System.getDisplay(0)?.currentMode?.refreshRate ?? 60);
    }
    catch (e:Dynamic)
    {
      refreshRate = 60;
    }
    if (refreshRate < 60) refreshRate = 60;
    #end
    return {
      // Version number is an abstract(Array) internally.
      // This means it copies by reference, so merging save data overrides the version number lol.
      version: thx.Dynamics.clone(Save.SAVE_DATA_VERSION),
      volume: 1.0,
      mute: false,
      api: {
        newgrounds: {
          sessionId: null,
        }
      },
      scores: {
        // No saved scores.
        levels: [],
        songs: [],
      },
      favoriteSongs: [],
      options: {
        // Reasonable defaults.
        framerate: #if mobile refreshRate #else 60 #end,
        naughtyness: true,
        downscroll: false,
        middlescroll: false,
        hitsoundVolume: 0,
        opponentNotes: true,
        ghostTapping: false,
        modcharts: true,
        flashingLights: true,
        zoomCamera: true,
        debugDisplay: #if mobile 'Simple' #else 'Off' #end,
        debugDisplayBGOpacity: 50,
        subtitles: true,
        hapticsMode: 'All',
        hapticsIntensityMultiplier: 1,
        controlsScheme: FunkinHitboxControlSchemes.Arrows,
        autoPause: true,
        antiCrash: true,
        practiceMode: false,
        botplayMode: false,
        vsyncMode: 'Off',
        nvReflex: 'Off',
        renderer: 'Auto',
        strumlineBackgroundOpacity: 0,
        autoFullscreen: false,
        globalOffset: 0,
        audioVisualOffset: 0,
        unlockedFramerate: false,
        enabledDiscordRPC: true,
        screenshot: {
          shouldHideMouse: true,
          fancyPreview: true,
          previewOnSave: true,
          showButton: false,
        },
        controls: {
          // Leave controls blank so defaults are loaded.
          p1: {
            keyboard: {
            },
            gamepad: {
            },
          },
          p2: {
            keyboard: {
            },
            gamepad: {
            },
          },
        },
      },
      #if mobile
      mobileOptions: {
        // Reasonable defaults.
        screenTimeout: false,
        noAds: false,
        renderScale: null,
        invisibleHitbox: false,
        hitboxOpacity: 100,
        invisiblePauseButton: false,
        chartEditorInPause: false,
        touchCursor: true,
        screenStyle: 'Original'
      },
      #end
      mods: {
        // No mods enabled.
        enabledMods: [],
        modOptions: [],
      },
      unlocks: {
        // Default to having seen the default character.
        charactersSeen: ['bf'],
        oldChar: false
      },
      optionsChartEditor: {
        // Reasonable defaults.
        previousFiles: [],
        noteQuant: 3,
        zoomLevel: 6,
        chartEditorLiveInputStyle: ChartEditorLiveInputStyle.NumberKeys,
        chartEditorWaveformPos: ChartEditorWaveformPos.Overlay,
        showInstrumentalWaveform: false,
        waveformFilter: ChartEditorWaveformFilter.None,
        waveformFilterStrength: 0.5,
        theme: ChartEditorTheme.Dark,
        playtestStartTime: false,
        playtestAudioSettings: false,
        playtestResultsSettings: false,
        playtestPracticeMode: false,
        playtestBotPlayMode: false,
        playtestSongScripts: true,
        stackedNoteThreshold: 0.0,
        downscroll: false,
        showNoteKinds: true,
        showDifficultyHeatmap: false,
        showPreviewReflections: true,
        showBeatLines: true,
        showBeatShading: false,
        showSnapLines: true,
        showCursorLine: true,
        constantScroll: false,
        constantScrollSpeed: 1.0,
        uiScale: 1.45,
        gridBackingAlpha: 0.92,
        metronomeVolume: 1.0,
        hitsoundVolumePlayer: 1.0,
        hitsoundVolumeOpponent: 1.0,
        instVolume: 1.0,
        playerVoiceVolume: 1.0,
        opponentVoiceVolume: 1.0,
        playbackSpeed: 0.5,
        themeMusic: true
      },
      optionsCameraEditor: {
        previousFiles: [],
        theme: ChartEditorTheme.Light,
        zoomToPlayhead: false,
        fitCameraToViewport: false,
      },
      optionsAssetEditor: {
        previousStageFiles: []
      },
      optionsQuickMenu: {
        firstRun: false
      },
      stats: funkin.save.stats.SaveStats.defaults()
    };
  }

  /**
   * NOTE: Modifications will not be saved without calling `Save.flush()`!
   */
  public var stats(get, never):SaveDataStats;

  function get_stats():SaveDataStats
  {
    if (data.stats == null) funkin.save.stats.SaveStats.repair(data);
    @:nullSafety(Off)
    return data.stats;
  }

  /**
   * The name of this save profile, shown in the profile list.
   */
  public var profileName(get, set):String;

  function get_profileName():String
  {
    return data.profileName ?? 'Profile ' + currentSlot;
  }

  function set_profileName(value:String):String
  {
    data.profileName = value;
    return value;
  }

  public var options(get, never):SaveDataOptions;

  function get_options():SaveDataOptions
  {
    return data.options;
  }

  #if mobile
  /**
   * NOTE: Modifications will not be saved without calling `Save.flush()`!
   */
  public var mobileOptions(get, never):SaveDataMobileOptions;

  function get_mobileOptions():SaveDataMobileOptions
  {
    return data.mobileOptions;
  }
  #end

  /**
   * NOTE: Modifications will not be saved without calling `Save.flush()`!
   */
  public var modOptions(get, never):Map<String, Dynamic>;

  function get_modOptions():Map<String, Dynamic>
  {
    return data.mods.modOptions;
  }

  /**
   * The user's current volume setting.
   */
  @:saveProperty(data.volume)
  public var volume:SaveProperty<Float>;

  /**
   * Whether the user's volume is currently muted.
   */
  @:saveProperty(data.mute)
  public var mute:SaveProperty<Bool>;

  ///
  /// API
  ///

  /**
   * The current session ID for the logged-in Newgrounds user, or null if the user is cringe.
   */
  @:saveProperty(data.api.newgrounds.sessionId)
  public var ngSessionId:SaveProperty<Null<String>>;

  ///
  /// MODS
  ///
  @:saveProperty(data.mods.enabledMods)
  public var enabledModIds:SaveProperty<Array<String>>;
  ///
  /// CHART EDITOR OPTIONS
  ///
  @:saveProperty(data.optionsChartEditor.previousFiles, [])
  public var chartEditorPreviousFiles:SaveProperty<Array<String>>;
  @:saveProperty(data.optionsChartEditor.hasBackup, false)
  public var chartEditorHasBackup:SaveProperty<Bool>;
  @:saveProperty(data.optionsChartEditor.noteQuant, 3)
  public var chartEditorNoteQuant:SaveProperty<Int>;
  @:saveProperty(data.optionsChartEditor.zoomLevel, 6)
  public var chartEditorZoomLevel:SaveProperty<Int>;
  @:saveProperty(data.optionsChartEditor.chartEditorLiveInputStyle, ChartEditorLiveInputStyle.NumberKeys)
  public var chartEditorLiveInputStyle:SaveProperty<ChartEditorLiveInputStyle>;
  @:saveProperty(data.optionsChartEditor.chartEditorWaveformPos, ChartEditorWaveformPos.Overlay)
  public var chartEditorWaveformPos:SaveProperty<ChartEditorWaveformPos>;
  @:saveProperty(data.optionsChartEditor.showInstrumentalWaveform, false)
  public var chartEditorShowInstrumentalWaveform:SaveProperty<Bool>;
  @:saveProperty(data.optionsChartEditor.waveformFilter, ChartEditorWaveformFilter.None)
  public var chartEditorWaveformFilter:SaveProperty<ChartEditorWaveformFilter>;
  @:saveProperty(data.optionsChartEditor.waveformFilterStrength, 0.5)
  public var chartEditorWaveformFilterStrength:SaveProperty<Float>;
  @:saveProperty(data.optionsChartEditor.downscroll, false)
  public var chartEditorDownscroll:SaveProperty<Bool>;
  @:saveProperty(data.optionsChartEditor.showNoteKinds, true)
  public var chartEditorShowNoteKinds:SaveProperty<Bool>;
  @:saveProperty(data.optionsChartEditor.showDifficultyHeatmap, false)
  public var chartEditorShowDifficultyHeatmap:SaveProperty<Bool>;
  @:saveProperty(data.optionsChartEditor.showPreviewReflections, true)
  public var chartEditorShowPreviewReflections:SaveProperty<Bool>;
  @:saveProperty(data.optionsChartEditor.showBeatLines, true)
  public var chartEditorShowBeatLines:SaveProperty<Bool>;
  @:saveProperty(data.optionsChartEditor.showBeatShading, false)
  public var chartEditorShowBeatShading:SaveProperty<Bool>;
  @:saveProperty(data.optionsChartEditor.showSnapLines, true)
  public var chartEditorShowSnapLines:SaveProperty<Bool>;
  @:saveProperty(data.optionsChartEditor.showCursorLine, true)
  public var chartEditorShowCursorLine:SaveProperty<Bool>;
  @:saveProperty(data.optionsChartEditor.constantScroll, false)
  public var chartEditorConstantScroll:SaveProperty<Bool>;
  @:saveProperty(data.optionsChartEditor.constantScrollSpeed, 1.0)
  public var chartEditorConstantScrollSpeed:SaveProperty<Float>;
  @:saveProperty(data.optionsChartEditor.uiScale, 1.45)
  public var chartEditorUIScale:SaveProperty<Float>;
  @:saveProperty(data.optionsChartEditor.gridBackingAlpha, 0.92)
  public var chartEditorGridBackingAlpha:SaveProperty<Float>;
  @:saveProperty(data.optionsChartEditor.showSubtitles, true)
  public var chartEditorShowSubtitles:SaveProperty<Bool>;
  @:saveProperty(data.optionsChartEditor.playtestStartTime, false)
  public var chartEditorPlaytestStartTime:SaveProperty<Bool>;
  @:saveProperty(data.optionsChartEditor.playtestAudioSettings, false)
  public var chartEditorPlaytestAudioSettings:SaveProperty<Bool>;
  @:saveProperty(data.optionsChartEditor.playtestResultsSettings, false)
  public var chartEditorPlaytestResultsSettings:SaveProperty<Bool>;
  @:saveProperty(data.optionsChartEditor.playtestPracticeMode, false)
  public var chartEditorPlaytestPracticeMode:SaveProperty<Bool>;
  @:saveProperty(data.optionsChartEditor.playtestBotPlayMode, false)
  public var chartEditorPlaytestBotPlayMode:SaveProperty<Bool>;
  @:saveProperty(data.optionsChartEditor.playtestSongScripts, true)
  public var chartEditorPlaytestSongScripts:SaveProperty<Bool>;
  @:saveProperty(data.optionsChartEditor.stackedNoteThreshold, 0.0)
  public var chartEditorStackedNoteThreshold:SaveProperty<Float>;
  @:saveProperty(data.optionsChartEditor.theme, ChartEditorTheme.Dark)
  public var chartEditorTheme:SaveProperty<ChartEditorTheme>;
  @:saveProperty(data.optionsChartEditor.metronomeVolume, 1.0)
  public var chartEditorMetronomeVolume:SaveProperty<Float>;
  @:saveProperty(data.optionsChartEditor.hitsoundVolumePlayer, 1.0)
  public var chartEditorHitsoundVolumePlayer:SaveProperty<Float>;
  @:saveProperty(data.optionsChartEditor.hitsoundVolumeOpponent, 1.0)
  public var chartEditorHitsoundVolumeOpponent:SaveProperty<Float>;
  @:saveProperty(data.optionsChartEditor.instVolume, 1.0)
  public var chartEditorInstVolume:SaveProperty<Float>;
  @:saveProperty(data.optionsChartEditor.playerVoiceVolume, 1.0)
  public var chartEditorPlayerVoiceVolume:SaveProperty<Float>;
  @:saveProperty(data.optionsChartEditor.opponentVoiceVolume, 1.0)
  public var chartEditorOpponentVoiceVolume:SaveProperty<Float>;
  @:saveProperty(data.optionsChartEditor.themeMusic, true)
  public var chartEditorThemeMusic:SaveProperty<Bool>;
  @:saveProperty(data.optionsChartEditor.playbackSpeed, 0.5)
  public var chartEditorPlaybackSpeed:SaveProperty<Float>;
  @:saveProperty(data.optionsChartEditor.hiddenPlaybarItems, [])
  public var chartEditorHiddenPlaybarItems:SaveProperty<Array<String>>;
  @:saveProperty(data.optionsChartEditor.showPlaybarMixer, false)
  public var chartEditorShowPlaybarMixer:SaveProperty<Bool>;

  /**
   * Marks whether a character has been introduced in the Character Select screen.
   */
  @:saveProperty(data.unlocks.charactersSeen, ["bf"])
  public var charactersSeen:SaveProperty<Array<String>>;

  /**
   * Marks whether the player has seen the spotlight animation, which should only display once per save file ever.
   */
  @:saveProperty(data.unlocks.oldChar)
  public var oldChar:SaveProperty<Bool>;

  @:saveProperty(data.optionsQuickMenu.firstRun, false)
  public var quickMenuFirstRun:SaveProperty<Bool>;
  ///
  /// CAMERA EDITOR OPTIONS
  ///
  @:saveProperty(data.optionsCameraEditor.previousFiles, [])
  public var cameraEditorPreviousFiles:SaveProperty<Array<String>>;
  @:saveProperty(data.optionsCameraEditor.hasBackup, false)
  public var cameraEditorHasBackup:SaveProperty<Bool>;
  @:saveProperty(data.optionsCameraEditor.zoomToPlayhead, false)
  public var cameraEditorZoomToPlayhead:SaveProperty<Bool>;
  @:saveProperty(data.optionsCameraEditor.fitCameraToViewport, false)
  public var cameraEditorFitCameraToViewport:SaveProperty<Bool>;

  ///
  /// ASSET EDITOR OPTIONS
  ///
  @:saveProperty(data.optionsAssetEditor.previousStageFiles, [])
  public var assetEditorPreviousStageFiles:SaveProperty<Array<String>>;

  @:saveProperty(data.optionsAssetEditor.gridSize, 32)
  public var stageEditorGridSize:SaveProperty<Int>;

  @:saveProperty(data.optionsAssetEditor.snapToGrid, false)
  public var stageEditorSnapToGrid:SaveProperty<Bool>;

  @:saveProperty(data.optionsAssetEditor.showGrid, false)
  public var stageEditorShowGrid:SaveProperty<Bool>;

  @:saveProperty(data.optionsAssetEditor.galaxyBackground, true)
  public var stageEditorGalaxyBackground:SaveProperty<Bool>;

  /// UTIL FUNCTIONS

  /**
   * Call this to make sure the save data is written to disk.
   */
  public function flush():Void
  {
    Save.system.flush();
  }

  /**
   * When we've seen a character unlock in Character Select, add it to the list of characters seen.
   * @param character The playable character ID to add.
   */
  public function addCharacterSeen(character:String):Void
  {
    if (!data.unlocks.charactersSeen.contains(character))
    {
      trace(' SAVE '.bold().bg_note_down() + 'Seen character "$character" in Character Select!');
      data.unlocks.charactersSeen.push(character);
      trace(' SAVE '.bold().bg_note_down() + 'New list of characters seen: ${data.unlocks.charactersSeen}');
      Save.system.flush();
    }
  }

  /**
   * Return the score the user achieved for a given level on a given difficulty.
   *
   * @param levelId The ID of the level/week.
   * @param difficultyId The difficulty to check.
   * @return A data structure containing score, judgement counts, and accuracy. Returns `null` if no score is saved.
   */
  public function getLevelScore(levelId:String, ?difficultyId:String):Null<SaveScoreData>
  {
    difficultyId ??= Constants.DEFAULT_DIFFICULTY;

    if (data.scores?.levels == null)
    {
      if (data.scores == null)
      {
        data.scores = {
          songs: [],
          levels: []
        };
      }
      else
      {
        data.scores.levels = [];
      }
    }
    var level = data.scores.levels.get(levelId);
    if (level == null)
    {
      level = [];
      data.scores.levels.set(levelId, level);
    }
    return level.get(difficultyId);
  }

  /**
   * Apply the score the user achieved for a given level on a given difficulty.
   * @param levelId The level ID to check.
   * @param difficultyId The difficulty to check.
   * @param score The new score to apply.
   */
  public function setLevelScore(levelId:String, difficultyId:String, score:SaveScoreData):Void
  {
    var level = data.scores.levels.get(levelId);
    if (level == null)
    {
      level = [];
      data.scores.levels.set(levelId, level);
    }
    level.set(difficultyId, score);
    Save.system.flush();
  }

  /**
   * Compare the provided score to the current high score for the given level, and return `true` if the new score is better.
   * @param levelId The level ID to check.
   * @param difficultyId The difficulty to check.
   * @param score The new score to compare with.
   * @return `true` if the new score is better than the current high score.
   */
  public function isLevelHighScore(levelId:String, ?difficultyId:String, score:SaveScoreData):Bool
  {
    difficultyId ??= Constants.DEFAULT_DIFFICULTY;

    var level = data.scores.levels.get(levelId);
    if (level == null)
    {
      level = [];
      data.scores.levels.set(levelId, level);
    }
    var currentScore = level.get(difficultyId);
    if (currentScore == null)
    {
      return true;
    }
    return score.score > currentScore.score;
  }

  /**
   * Returns `true` if the level has been beaten on any of the listed difficulties.
   *
   * NOTE: If the compile flag `-DUNLOCK_EVERYTHING` is enabled, `hasBeatenLevel()` will always return `true`.
   *
   * @param levelId The song ID to check.
   * @param difficultyList The difficulties to check. Defaults to `easy`, `normal`, and `hard`.
   * @return Whether the level has been beaten on any of the listed difficulties.
   */
  public function hasBeatenLevel(levelId:String, ?difficultyList:Array<String>):Bool
  {
    #if UNLOCK_EVERYTHING
    return true;
    #else
    return hasLevelScore(levelId, difficultyList);
    #end
  }

  public function hasLevelScore(levelId:String, ?difficultyList:Array<String>):Bool
  {
    difficultyList ??= Constants.DEFAULT_DIFFICULTY_LIST;
    for (difficulty in difficultyList)
    {
      var score:Null<SaveScoreData> = getLevelScore(levelId, difficulty);
      if (score != null)
      {
        if (score.score > 0)
        {
          // Level has score data, which means we cleared it!
          return true;
        }
        else
        {
          // Level has score data, but the score is 0.
          continue;
        }
      }
    }
    return false;
  }

  /**
   * Return the score the user achieved for a given song on a given difficulty.
   *
   * @param songId The ID of the song.
   * @param difficultyId The difficulty to check.
   * @param variation The variation to check. Defaults to empty string. Appended to difficulty with `-`, e.g. `easy-pico`.
   * @return A data structure containing score, judgement counts, and accuracy. Returns `null` if no score is saved.
   */
  public function getSongScore(songId:String, ?difficultyId:String, ?variation:String):Null<SaveScoreData>
  {
    difficultyId ??= Constants.DEFAULT_DIFFICULTY;

    var song:SaveScoreDifficultiesData = data.scores.songs.get(songId) ?? [];
    if (song.size() == 0)
    {
      // trace(' SAVE '.bold().bg_note_down() + ' WARNING '.warning() + 'No save data for $songId $difficultyId $variation')
      data.scores.songs.set(songId, song);
    }

    // 'default' variations are left with no suffix ('easy', 'normal', 'hard'),
    // 'erect' variations are left with no suffix too ('erect', 'nightmare') due to backwards compatibility
    // otherwise, we want to add a suffix of our current variation to get the save data.
    if (variation != null && variation != '' && variation != Constants.DEFAULT_VARIATION && variation != 'erect')
    {
      difficultyId = '${difficultyId}-${variation}';
    }
    return song.get(difficultyId);
  }

  /**
   * Get the rank the user achieved for a given song on a given difficulty.
   * @param songId The ID of the song.
   * @param difficultyId The difficulty to check.
   * @param variation The variation to check.
   * @return The rank the user achieved for the song, or `null` if no score is saved.
   */
  public function getSongRank(songId:String, ?difficultyId:String, ?variation:String):Null<ScoringRank>
  {
    difficultyId ??= Constants.DEFAULT_DIFFICULTY;

    return Scoring.calculateRank(getSongScore(songId, difficultyId, variation));
  }

  /**
   * Directly set the score the user achieved for a given song on a given difficulty.
   *
   * @param songId The ID of the song.
   * @param difficultyId The difficulty to check.
   * @param score The new score to apply.
   */
  public function setSongScore(songId:String, difficultyId:String, score:SaveScoreData):Void
  {
    var song = data.scores.songs.get(songId);
    if (song == null)
    {
      song = [];
      data.scores.songs.set(songId, song);
    }
    song.set(difficultyId, score);
    Save.system.flush();
  }

  /**
   * Only replace the ranking data for the song, because the old score is still better.
   *
   * @param songId The ID of the song.
   * @param difficultyId The difficulty to check.
   * @param newScoreData The new score to apply.
   */
  public function applySongRank(songId:String, difficultyId:String, newScoreData:SaveScoreData):Void
  {
    var newRank = Scoring.calculateRank(newScoreData);
    if (newScoreData == null || newRank == null) return;

    var song = data.scores.songs.get(songId) ?? [];
    // If the song doesn't have a highscore yet on any difficulty, set the score directly.
    if (song.size() == 0)
    {
      // Directly set the highscore.
      data.scores.songs.set(songId, song);
    }

    var previousScoreData = song.get(difficultyId);
    var previousRank = Scoring.calculateRank(previousScoreData);
    // If the song has no highscore yet on this difficulty, set the score directly.
    if (previousScoreData == null || previousRank == null)
    {
      // Directly set the highscore.
      setSongScore(songId, difficultyId, newScoreData);
      return;
    }

    // Compare the high score and the high rank separately.
    // This prevents an issue where a lower rank could apply when getting a higher score.
    var useOldTallies:Bool = previousRank > newRank || Scoring.tallyCompletion(previousScoreData.tallies) > Scoring.tallyCompletion(newScoreData.tallies);
    var newHighScore:Int = (previousScoreData.score > newScoreData.score) ? previousScoreData.score : newScoreData.score;
    var newHighTallies:SaveScoreTallyData = useOldTallies ? previousScoreData.tallies : newScoreData.tallies;

    song.set(difficultyId, {
      score: newHighScore,
      tallies: newHighTallies
    });
    Save.system.flush();
  }

  /**
   * Is the provided score data better than the current high score for the given song?
   * @param songId The song ID to check.
   * @param difficultyId The difficulty to check.
   * @param score The score to check.
   * @return Whether the score is better than the current high score.
   */
  public function isSongHighScore(songId:String, ?difficultyId:String, score:SaveScoreData):Bool
  {
    difficultyId ??= Constants.DEFAULT_DIFFICULTY;

    var song = data.scores.songs.get(songId);
    if (song == null)
    {
      song = [];
      data.scores.songs.set(songId, song);
    }
    var currentScore = song.get(difficultyId);
    if (currentScore == null)
    {
      return true;
    }
    return score.score > currentScore.score;
  }

  /**
   * Is the provided score data better than the current rank for the given song?
   * @param songId The song ID to check.
   * @param difficultyId The difficulty to check.
   * @param score The score to check the rank for.
   * @return Whether the score's rank is better than the current rank.
   */
  public function isSongHighRank(songId:String, ?difficultyId:String, score:SaveScoreData):Bool
  {
    difficultyId ??= Constants.DEFAULT_DIFFICULTY;

    var newScoreRank = Scoring.calculateRank(score);
    if (newScoreRank == null)
    {
      // The provided score is invalid.
      return false;
    }
    var song = data.scores.songs.get(songId);
    if (song == null)
    {
      song = [];
      data.scores.songs.set(songId, song);
    }
    var currentScore = song.get(difficultyId);
    var currentScoreRank = Scoring.calculateRank(currentScore);
    if (currentScoreRank == null)
    {
      // There is no primary highscore for this song.
      return true;
    }
    return newScoreRank > currentScoreRank;
  }

  /**
   * Returns `true` if the song has been beaten on any of the listed difficulties.
   *
   * NOTE: If the compile flag `-DUNLOCK_EVERYTHING` is enabled, `hasBeatenSong()` will always return `true`,
   * but `hasSongScore()` only returns `true` if there is a score for that difficulty.
   *
   * @param songId The song ID to check.
   * @param difficultyList The difficulties to check. Defaults to `easy`, `normal`, and `hard`.
   *   Note: This function can still take in the 'difficulty-variation' format for the difficultyList parameter
   *   as it is used in the old save data format. However inputting a variation will append it to the difficulty
   *   so you can do `hasBeatenSong('dadbattle', ['easy-pico'])` to check if you've beaten the Pico mix on easy.
   *   or you can do `hasBeatenSong('dadbattle', ['easy'], 'pico')` to check if you've beaten the Pico mix on easy.
   *   however you should not mix the two as it will append '-pico' to the 'easy-pico' if it's inputted into the array.
   * @param variation The variation to check. Defaults to `''` for the default variation.
   *                  Appended to difficulty list with `-`, e.g. `easy-pico`.
   *                  This is our old format for getting difficulty/variation information,
   *                  however we don't want to mess around with save migration just yet.
   * @return Whether the song has been beaten on any of the listed difficulties.
   */
  public function hasBeatenSong(songId:String, ?difficultyList:Array<String>, ?variation:String):Bool
  {
    #if UNLOCK_EVERYTHING
    return true;
    #end

    // isBlank always catches if the value is null but the Haxe compiler's null safety is too stupid to figure that out
    // so we need TWO null checks ugh...
    difficultyList ??= [];
    variation ??= Constants.DEFAULT_VARIATION;
    if (variation.isBlank()) variation = Constants.DEFAULT_VARIATION;

    switch (variation)
    {
      case Constants.DEFAULT_VARIATION:
        if (difficultyList.isEmpty()) difficultyList = Constants.DEFAULT_DIFFICULTY_LIST;
      case 'erect':
        if (difficultyList.isEmpty()) difficultyList = Constants.DEFAULT_DIFFICULTY_LIST_ERECT;
      case 'pico':
        if (difficultyList.isEmpty()) difficultyList = Constants.DEFAULT_DIFFICULTY_LIST;
      default:
        if (difficultyList.isEmpty()) difficultyList = Constants.DEFAULT_DIFFICULTY_LIST;
    }

    // Check each difficulty for a score.
    for (difficulty in difficultyList)
    {
      if (hasSongScore(songId, difficulty, variation))
      {
        return true;
      }
      else
      {
        continue;
      }
    }

    // No difficulty has a score.
    return false;
  }

  /**
   * Determine if the song has a score for the specified difficulty.
   *
   * @param songId The song ID to check.
   * @param difficultyId The difficulty ID to check. Null checks for a score on any difficulty for the variation.
   * @param variation The variation ID to check. Defaults to the default variation.
   * @return Whether the song has a score for the specified difficulty.
   */
  public function hasSongScore(songId:String, ?difficultyId:String, ?variation:String):Bool
  {
    if (variation.isBlank()) variation = Constants.DEFAULT_VARIATION;

    // Check each difficulty for a score.
    if (difficultyId.isBlank())
    {
      var difficultyList = variation == 'erect' ? Constants.DEFAULT_DIFFICULTY_LIST_ERECT : Constants.DEFAULT_DIFFICULTY_LIST;

      for (difficulty in difficultyList)
      {
        if (getSongScore(songId, difficulty, variation) != null)
        {
          return true;
        }
      }
      return false;
    }

    // Check a specific difficulty for a score.
    var scoreData:Null<SaveScoreData> = getSongScore(songId, difficultyId, variation);
    var score = scoreData?.score ?? 0;

    return score > 0;
  }

  /**
   * Determine if ANY song has a score on any difficulty, indicating they've completed at least one song.
   *
   * @return `true` if any song has a score on any difficulty.
   */
  public function hasAnySongScore():Bool
  {
    if (data.scores == null) return false;
    if (data.scores.songs == null) return false;
    if (data.scores.songs.size() == 0) return false;

    for (songId => saveScoreDifficultiesData in data.scores.songs)
    {
      if (saveScoreDifficultiesData.size() == 0) continue;

      for (difficultyId => saveScoreData in saveScoreDifficultiesData)
      {
        // Found a song that has a score saved!
        // This player has beaten at least one song.
        var currentScore:Int = saveScoreData?.score ?? 0;
        if (currentScore > 0) return true;
      }
    }

    return false;
  }

  public function isSongFavorited(id:String):Bool
  {
    if (data.favoriteSongs == null)
    {
      data.favoriteSongs = [];
      Save.system.flush();
    };
    return data.favoriteSongs.contains(id);
  }

  /**
   * Add a song to the list of favorited songs.
   * @param id The song ID to add.
   */
  public function favoriteSong(id:String):Void
  {
    if (!isSongFavorited(id))
    {
      data.favoriteSongs.push(id);
      Save.system.flush();
    }
  }

  /**
   * Removes a song from the list of favorited songs.
   * @param id The song ID to remove.
   */
  public function unfavoriteSong(id:String):Void
  {
    if (isSongFavorited(id))
    {
      data.favoriteSongs.remove(id);
      Save.system.flush();
    }
  }

  public function getControls(playerId:Int, inputType:Device):Null<SaveControlsData>
  {
    switch (inputType)
    {
      case Keys:
        return (playerId == 0) ? data?.options?.controls?.p1.keyboard : data?.options?.controls?.p2.keyboard;
      case Gamepad(_):
        return (playerId == 0) ? data?.options?.controls?.p1.gamepad : data?.options?.controls?.p2.gamepad;
    }
  }

  public function hasControls(playerId:Int, inputType:Device):Bool
  {
    var controls = getControls(playerId, inputType);
    if (controls == null) return false;
    var controlsFields = Reflect.fields(controls);
    return controlsFields.length > 0;
  }

  public function setControls(playerId:Int, inputType:Device, controls:SaveControlsData):Void
  {
    final getPlayer:Int->PlayerControlData = function(id) return id == 0 ? data.options.controls.p1 : data.options.controls.p2;
    switch (inputType)
    {
      case Keys:
        getPlayer(playerId).keyboard = controls;
      case Gamepad(_):
        getPlayer(playerId).gamepad = controls;
    }
  }

  /**
   * The bindings saved for one controller model (by GUID), or null.
   */
  public function getGamepadProfile(playerId:Int, guid:String):Null<SaveControlsData>
  {
    if (guid == null || guid.length == 0) return null;
    final player:Null<PlayerControlData> = playerId == 0 ? data?.options?.controls?.p1 : data?.options?.controls?.p2;
    final profiles = player?.gamepadProfiles;
    return profiles == null ? null : profiles.get(guid);
  }

  public function setGamepadProfile(playerId:Int, guid:String, controls:SaveControlsData):Void
  {
    if (guid == null || guid.length == 0) return;
    final player:PlayerControlData = playerId == 0 ? data.options.controls.p1 : data.options.controls.p2;
    if (player.gamepadProfiles == null) player.gamepadProfiles = new Map<String, SaveControlsData>();
    player.gamepadProfiles.set(guid, controls);
  }

  public function isCharacterUnlocked(characterId:String):Bool
  {
    switch (characterId)
    {
      case 'bf':
        return true;
      case 'pico':
        return hasBeatenLevel('weekend1');
      default:
        trace('Unknown character ID: ' + characterId);
        return true;
    }
  }

  /**
   * Retrieve the mod options object for a given mod ID.
   * This is a dynamic object that mods can write any values they like to.
   *
   * @param modId The mod ID to retrieve
   * @return The mod options for the given mod ID.
   */
  public function getModOptions(modId:String):Dynamic
  {
    if (!data.mods.modOptions.exists(modId))
    {
      data.mods.modOptions.set(modId, {
      });
    }

    return data.mods.modOptions.get(modId);
  }

  /**
   * Store the mod options object for a given mod ID.
   * Call this function to ensure your changes get written to the user's save file.
   *
   * @param modId The mod ID to store data for.
   * @param options The mod options object.
   */
  public function getChartEditorSession():Dynamic
  {
    return data.optionsChartEditor?.editorSession;
  }

  public function setChartEditorSession(value:Dynamic):Void
  {
    if (data.optionsChartEditor == null) return;
    data.optionsChartEditor.editorSession = value;
    Save.system.flush();
  }

  public function setModOptions(modId:String, options:Dynamic):Void
  {
    data.mods.modOptions.set(modId, options);
    Save.system.flush();
  }

  /**
   * If you set slot to `2`, it will load an independent save file from slot 2.
   * @param slot The save slot to load.
   */
  @:haxe.warning('-WDeprecated')
  static function loadFromSlot(slot:Int):Save
  {
    trace('[SAVE] Loading save from slot $slot...');

    currentSlot = slot;
    FlxG.save.bind(Constants.SAVE_NAME + slot, Constants.SAVE_PATH);

    switch (FlxG.save.status)
    {
      case EMPTY:
        trace('[SAVE] Save data in slot ${slot} is empty, checking for legacy save data...');

        switch (Save.system.fetchLegacySaveData())
        {
          case None:
            trace('[SAVE] No legacy save data found.');
            var gameSave:Save = new Save();
            FlxG.save.mergeData(gameSave.data, true);
            return gameSave;

          case Some(legacySaveData):
            trace('[SAVE] Found legacy save data. Converting...');

            var gameSave = SaveDataMigrator.migrateFromLegacy(legacySaveData);
            FlxG.save.mergeData(gameSave.data, true);
            return gameSave;
        }

      case BOUND(_, _):
        trace('[SAVE] Loaded existing save data in slot $slot.');

        var gameSave = SaveDataMigrator.migrate(FlxG.save.data);
        FlxG.save.mergeData(gameSave.data, true);
        return gameSave;

      case ERROR(msg):
        trace('[SAVE] Encountered deprecated save error: $msg');
        return handleSaveDataError(slot, 'Legacy save error: $msg');

      case SAVE_ERROR(type):
        var message:String = switch (type)
        {
          case STORAGE:
            'There is not enough storage space to save the data.';

          case ENCODING(exception):
            trace('[SAVE] Parsing stack trace:\n${exception.stack}');
            'Failed to encode the save data: ${exception.message}';
        };

        trace('[SAVE] Save error in slot $slot: $message');
        return handleSaveDataError(slot, message);

      case LOAD_ERROR(type):
        var message:String = switch (type)
        {
          case INVALID_NAME(name, optionalMessage):
            'Invalid save name "$name".' + (optionalMessage != null ? ' $optionalMessage' : '');

          case INVALID_PATH(path, optionalMessage):
            'Invalid save path "$path".' + (optionalMessage != null ? ' $optionalMessage' : '');

          case IO(exception):
            trace('[SAVE] I/O stack trace:\n${exception.stack}');
            'An I/O error occurred while loading the save: ${exception.message}';

          case PARSING(rawData, exception):
            trace('[SAVE] Parsing stack trace:\n${exception.stack}');
            'Failed to parse the save data: ${exception.message}' + '\nSave data length: ${rawData.length} characters.';
        };

        trace('[SAVE] Load error in slot $slot: $message');
        return handleSaveDataError(slot, message);
    }
  }

  /**
   * Handles save-loading failures by notifying the user and attempting
   * to load the next available slot.
   *
   * @param slot The slot that failed.
   * @param message A description of the failure.
   */
  static function handleSaveDataError(slot:Int, message:String):Save
  {
    final restored:Null<Save> = funkin.save.backup.AutoSave.recoverSlot(slot);
    if (restored != null)
    {
      funkin.util.system.WindowUtil.showError('Save Data Restored',
        'Your save data in slot ${slot} could not be read, so it was restored from the newest backup.\n\nReason: $message');
      return restored;
    }

    var msg = 'There was an error loading your save data in slot ${slot}.';
    msg += '\nPlease report this issue to the developers.';
    msg += '\n\nReason: $message';

    funkin.util.system.WindowUtil.showError('Save Data Failure', msg);

    var nextSlot:Int = slot + 1;

    // Don't touch that slot anymore.
    // Instead, load the next available slot.
    if (nextSlot > 1000) throw "End of save data slots. Can't load any more.";

    return loadFromSlot(nextSlot);
  }

  /**
   * A debug function.
   * Search for, and print the contents of, bad save data in need of recovery.
   */
  public static function debug_queryBadSaveData():Void
  {
    final RECOVERY_SLOT_START = 1000;
    final RECOVERY_SLOT_END = 1100;
    var firstBadSaveData = querySlotRange(RECOVERY_SLOT_START, RECOVERY_SLOT_END);
    if (firstBadSaveData > 0)
    {
      trace('[SAVE] Found bad save data in slot ${firstBadSaveData}!');
      trace('We should look into recovery...');
      trace(haxe.Json.stringify(fetchFromSlotRaw(firstBadSaveData)));
    }
  }

  static function fetchFromSlotRaw(slot:Int):Null<Dynamic>
  {
    var targetSaveData = new FlxSave();
    targetSaveData.bind(Constants.SAVE_NAME + slot, Constants.SAVE_PATH);
    if (targetSaveData.isEmpty()) return null;
    return targetSaveData.data;
  }

  /**
   * Return true if the given save slot is not empty.
   * @param slot The slot number to check.
   * @return Whether the slot is not empty.
   */
  @:haxe.warning('-WDeprecated')
  static function querySlot(slot:Int):Bool
  {
    var targetSaveData:FlxSave = new FlxSave();
    targetSaveData.bind(Constants.SAVE_NAME + slot, Constants.SAVE_PATH);
    switch (targetSaveData.status)
    {
      case EMPTY:
        return false;
      case ERROR(_): // This value is deprecated.
        return false;
      case LOAD_ERROR(_):
        return false;
      case SAVE_ERROR(_):
        return false;
      case BOUND(_, _):
        return true;
    }
  }

  /**
   * Return true if any of the slots in the given range is not empty.
   * @param start The starting slot number to check.
   * @param end The ending slot number to check.
   * @return The first slot in the range that is not empty, or `-1` if none are.
   */
  static function querySlotRange(start:Int, end:Int):Int
  {
    for (i in start...end)
    {
      if (querySlot(i)) return i;
    }
    return -1;
  }

  /**
   * Serialize this Save object into a JSON string.
   * @param pretty Whether the JSON should be big ol string (false),
   *        or pretty printed formatted with tabs (true)
   * @return The JSON string.
   */
  public function serialize(pretty:Bool = true,
    ?params:json2object.JsonWriterParams):String
  {
    var writer = new json2object.JsonWriter<RawSaveData>(params ?? {
      ignoreNullOptionals: true,
      ignoreDefaults: true
    });
    return writer.write(data, pretty ? ' ' : null);
  }

  /**
   * Set the version of the save data to the latest version.
   */
  public function updateVersionToLatest():Void
  {
    this.data.version = Save.SAVE_DATA_VERSION;
  }

  /**
   * A debug function.
   * Dump the current save data to a JSON file.
   */
  public function debug_dumpSaveJsonSave():Void
  {
    FileUtil.saveFile('Write save data as JSON...', haxe.io.Bytes.ofString(this.serialize()), [FileUtil.FILE_FILTER_JSON], null, null, './save.json');
  }

  /**
   * A debug function.
   * Print the current save data as JSON to the console.
   */
  public function debug_dumpSaveJsonPrint():Void
  {
    trace(this.serialize());
  }

  public static final MULTISLICE_SAVE_FILE:String = 'multislice.save';

  public static function repairData(data:Dynamic):Void
  {
    if (data == null) return;
    try
    {
      if (data.scores == null) data.scores = {levels: new Map<String, Dynamic>(), songs: new Map<String, Dynamic>()};
      data.scores.levels = toScoreMap(data.scores.levels);
      data.scores.songs = toScoreMap(data.scores.songs);
      if (data.mods != null) data.mods.modOptions = toStringMap(data.mods.modOptions);
      funkin.save.stats.SaveStats.repair(data);
      final controls:Dynamic = data.options != null ? data.options.controls : null;
      if (controls != null)
      {
        for (player in [controls.p1, controls.p2])
          if (player != null && player.gamepadProfiles != null) player.gamepadProfiles = toStringMap(player.gamepadProfiles);
      }
    }
    catch (e:Dynamic) {}
  }

  static function toScoreMap(value:Dynamic):Map<String, Dynamic>
  {
    final result:Map<String, Dynamic> = toStringMap(value);
    for (key in result.keys()) result.set(key, toStringMap(result.get(key)));
    return result;
  }

  static function toStringMap(value:Dynamic):Map<String, Dynamic>
  {
    if (value != null && Std.isOfType(value, haxe.ds.StringMap)) return cast value;
    final result:Map<String, Dynamic> = new Map<String, Dynamic>();
    if (value == null || Std.isOfType(value, String) || Std.isOfType(value, Float) || Std.isOfType(value, Bool)) return result;
    for (field in Reflect.fields(value)) result.set(field, Reflect.field(value, field));
    return result;
  }

  public function exportMultiSliceSave():String
  {
    return funkin.save.io.SaveFile.export(data);
  }

  public static function parseMultiSliceSave(content:Null<String>):Null<Dynamic>
  {
    return funkin.save.io.SaveFile.parse(content);
  }

  public static function saveGameToFile(?onSave:String->Void, ?onCancel:Void->Void, chooseFolder:Bool = false):Void
  {
    funkin.save.io.SaveFile.saveToFile(onSave, onCancel, chooseFolder);
  }

  public static function loadGameFromFile(onLoad:Void->Void, onError:String->Void, ?onCancel:Void->Void):Void
  {
    funkin.save.io.SaveFile.loadFromFile(onLoad, onError, onCancel);
  }

  public static function exportSaveString():Null<String>
  {
    return _instance == null ? null : _instance.exportMultiSliceSave();
  }

  public static function importSaveString(content:Null<String>):Bool
  {
    final data:Null<Dynamic> = parseMultiSliceSave(content);
    if (data == null) return false;
    applyLoadedData(data);
    return true;
  }

  static function applyLoadedData(data:Dynamic):Void
  {
    FlxG.save.bind(Constants.SAVE_NAME + currentSlot, Constants.SAVE_PATH);
    if (FlxG.save.status != EMPTY) Save.system.archiveBadSaveData(FlxG.save.data);
    FlxG.save.erase();
    FlxG.save.bind(Constants.SAVE_NAME + currentSlot, Constants.SAVE_PATH);
    final gameSave:Save = SaveDataMigrator.migrate(data);
    FlxG.save.mergeData(gameSave.data, true);
    _instance = gameSave;
    Save.system.flush();
  }

  #if FEATURE_NEWGROUNDS
  /**
   * Save the current save data to the cloud on Newgrounds.
   */
  public static function saveToNewgrounds():Void
  {
    if (_instance == null) return;
    trace('[SAVE] Saving Save Data to Newgrounds...');
    funkin.api.newgrounds.NGSaveSlot.instance.save(_instance.data);
  }

  /**
   * Load the save data from the cloud on Newgrounds.
   * @param onFinish The function to call when the save data has been loaded.
   */
  public static function loadFromNewgrounds(onFinish:Void->Void):Void
  {
    trace('[SAVE] Loading Save Data from Newgrounds...');

    funkin.api.newgrounds.NGSaveSlot.instance.load((data:Dynamic) ->
    {
      FlxG.save.bind(Constants.SAVE_NAME + currentSlot, Constants.SAVE_PATH);

      if (FlxG.save.status != EMPTY)
      {
        // best i can do in case the NG file is corrupted or something along those lines
        var backupSlot:Int = Save.system.archiveBadSaveData(FlxG.save.data);
        trace('[SAVE] Backed up current save data in case of emergency to $backupSlot!');
      }

      FlxG.save.erase();
      FlxG.save.bind(Constants.SAVE_NAME + currentSlot, Constants.SAVE_PATH); // forces regeneration of the file as erase deletes it

      var gameSave = SaveDataMigrator.migrate(data);
      FlxG.save.mergeData(gameSave.data, true);
      _instance = gameSave;
      onFinish();
    }, (error:io.newgrounds.Call.CallError) ->
      {
        var errorMsg:String = io.newgrounds.Call.CallErrorTools.toString(error);

        var msg = 'There was an error loading your save data from Newgrounds.';
        msg += '\n${errorMsg}';
        msg += '\nAre you sure you are connected to the internet?';
        funkin.util.system.WindowUtil.showError("Newgrounds Save Slot Failure", msg);
      });
  }
  #end
}

typedef RawSaveData = funkin.save.data.RawSaveData.RawSaveData;
typedef SaveApiData = funkin.save.data.RawSaveData.SaveApiData;
typedef SaveApiNewgroundsData = funkin.save.data.RawSaveData.SaveApiNewgroundsData;
typedef SaveDataUnlocks = funkin.save.data.RawSaveData.SaveDataUnlocks;
typedef SaveDataMods = funkin.save.data.RawSaveData.SaveDataMods;
typedef SaveHighScoresData = funkin.save.data.SaveScoreData.SaveHighScoresData;
typedef SaveScoreLevelsData = funkin.save.data.SaveScoreData.SaveScoreLevelsData;
typedef SaveScoreSongsData = funkin.save.data.SaveScoreData.SaveScoreSongsData;
typedef SaveScoreDifficultiesData = funkin.save.data.SaveScoreData.SaveScoreDifficultiesData;
typedef SaveScoreData = funkin.save.data.SaveScoreData.SaveScoreData;
typedef SaveScoreTallyData = funkin.save.data.SaveScoreData.SaveScoreTallyData;
typedef SaveDataOptions = funkin.save.data.SaveDataOptions.SaveDataOptions;
typedef PlayerControlData = funkin.save.data.SaveDataOptions.PlayerControlData;
#if mobile
typedef SaveDataMobileOptions = funkin.save.data.SaveDataOptions.SaveDataMobileOptions;
#end
typedef SaveControlsData = funkin.save.data.SaveDataOptions.SaveControlsData;
typedef SaveDataChartEditorOptions = funkin.save.data.SaveEditorData.SaveDataChartEditorOptions;
typedef SaveDataStageEditorOptions = funkin.save.data.SaveEditorData.SaveDataStageEditorOptions;
typedef SaveDataAssetEditorOptions = funkin.save.data.SaveEditorData.SaveDataAssetEditorOptions;
typedef SaveDataCameraEditorOptions = funkin.save.data.SaveEditorData.SaveDataCameraEditorOptions;
typedef SaveDataQuickMenuOptions = funkin.save.data.SaveEditorData.SaveDataQuickMenuOptions;
typedef SaveDataStats = funkin.save.data.SaveDataStats;
