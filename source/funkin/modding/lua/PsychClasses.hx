package funkin.modding.lua;

#if FEATURE_LUA
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.util.FlxColor;
import funkin.modding.psych.PsychBackend;
import funkin.modding.psych.PsychClass;
import funkin.modding.psych.PsychDataConverter;
import funkin.modding.psych.PsychFiles;
import funkin.save.Save;

using StringTools;

@:access(funkin.modding.lua.LuaFunctions)
@:access(funkin.modding.lua.PsychLuaFunctions)
@:access(funkin.modding.lua.PsychApi)
class PsychClasses
{
  public static final NAMES:Array<String> = PsychLibrary.NAMES.concat([
    'CoolUtil', 'Paths', 'Conductor', 'Mods', 'Difficulty', 'WeekData', 'Highscore', 'Song', 'Achievements', 'Language', 'Controls', 'ClientPrefs', 'Note',
    'File', 'FileSystem', 'Sys', 'Main', 'LoadingState', 'MusicBeatState', 'GameOverSubstate', 'PauseSubState', 'CustomFadeTransition'
  ]);

  static final PACKAGES:Array<String> = ['backend.', 'states.', 'objects.', 'substates.', 'psychlua.', 'cutscenes.', 'options.', 'debug.', 'shaders.', 'sys.io.', 'sys.',
    'tjson.'];

  static var owner:Null<LuaScriptManager> = null;

  static final loaded:Map<String, PsychClasses> = [];

  final manager:LuaScriptManager;

  final mod:Null<String>;

  final classes:Map<String, Null<PsychClass>> = [];

  final library:PsychLibrary;

  public static function of(manager:LuaScriptManager, ?mod:String):PsychClasses
  {
    if (owner != manager)
    {
      owner = manager;
      loaded.clear();
    }
    final key:String = mod ?? '';
    final existing:Null<PsychClasses> = loaded.get(key);
    if (existing != null) return existing;
    final created:PsychClasses = new PsychClasses(manager, mod);
    loaded.set(key, created);
    return created;
  }

  public static function simpleName(name:String):String
  {
    for (pack in PACKAGES) if (name.startsWith(pack)) return name.substr(pack.length);
    return name;
  }

  function new(manager:LuaScriptManager, ?mod:String)
  {
    this.manager = manager;
    this.mod = mod;
    library = new PsychLibrary(manager);
  }

  public function find(name:String):Null<PsychClass>
  {
    final key:String = simpleName(name);
    if (!NAMES.contains(key)) return null;
    if (!classes.exists(key)) classes.set(key, create(key));
    return classes.get(key);
  }

  function create(name:String):Null<PsychClass>
  {
    return switch (name)
    {
      case 'CoolUtil': coolUtil();
      case 'Paths': paths();
      case 'Conductor': conductor();
      case 'Mods': mods();
      case 'Difficulty': difficulty();
      case 'WeekData': weekData();
      case 'Highscore': highscore();
      case 'Song': song();
      case 'Achievements': achievements();
      case 'Language': language();
      case 'Controls': new PsychClass(name).value('instance', controlsInstance());
      case 'ClientPrefs': clientPrefs();
      case 'Note': note();
      case 'File': file();
      case 'FileSystem': fileSystem();
      case 'Sys': system();
      case 'Main': new PsychClass(name, Type.resolveClass('Main')).value('fpsVar', fpsCounter()).getter('game', () -> FlxG.game);
      case 'LoadingState' | 'MusicBeatState': states(name);
      case 'GameOverSubstate': gameOver();
      case 'PauseSubState': new PsychClass(name, funkin.play.PauseSubState).value('songName', null).value('restartSong', (?noTransition:Bool) ->
        {
          manager.game.needsReset = true;
          return null;
        });
      case 'CustomFadeTransition': new PsychClass(name).value('nextCamera', null).value('finishCallback', null);
      default: library.create(name);
    };
  }

  /**
   * A package of Psych Engine, for scripts that write the whole path of a class, like `backend.ClientPrefs.data`.
   */
  public function packageOf(name:String):Null<PsychClass>
  {
    if (!PACKAGES.contains('$name.') || name == 'sys') return null;
    return new PsychClass(name).otherwise(field -> find(field) ?? (LuaFunctions.resolveClass('$name.$field') : Dynamic));
  }

  static function displayObject():Null<openfl.display.DisplayObject>
  {
    return #if FEATURE_DEBUG_DISPLAY Main.debugDisplay #else null #end;
  }

  static var displayBefore:Null<{visible:Bool, alpha:Float}> = null;

  /**
   * Shows the FPS counter again when a script hid it.
   */
  public static function restoreDisplay():Void
  {
    final display:Null<openfl.display.DisplayObject> = displayObject();
    if (display == null || displayBefore == null) return;
    display.visible = displayBefore.visible;
    display.alpha = displayBefore.alpha;
    displayBefore = null;
  }

  static function changeDisplay(change:openfl.display.DisplayObject->Void):Void
  {
    final display:Null<openfl.display.DisplayObject> = displayObject();
    if (display == null) return;
    if (displayBefore == null) displayBefore = {visible: display.visible, alpha: display.alpha};
    change(display);
  }

  static function fpsCounter():PsychClass
  {
    return new PsychClass('fpsVar').getter('visible', () -> displayObject()?.visible ?? false, value -> changeDisplay(display -> display.visible = value == true))
      .getter('alpha', () -> displayObject()?.alpha ?? 1.0, value -> changeDisplay(display -> display.alpha = LuaFunctions.toFloat(value, 1)))
      .getter('x', () -> displayObject()?.x ?? 10.0, _ -> {})
      .getter('y', () -> displayObject()?.y ?? 3.0, _ -> {})
      .getter('currentFPS', () -> Std.int(Math.min(FlxG.updateFramerate, Math.fround(1 / Math.max(0.001, FlxG.elapsed / Math.max(0.01, FlxG.timeScale))))))
      .getter('memoryMegas', () -> funkin.util.system.MemoryUtil.getGCMemory());
  }

  function controlsInstance():PsychClass
  {
    final native = funkin.PlayerSettings.player1.controls;
    return new PsychClass('Controls.instance').otherwise(name -> Reflect.getProperty(native, name) ?? PsychClass.NOT_FOUND)
      .getter('controllerMode', () -> funkin.input.gamepad.GamepadSupport.usingGamepad, _ -> {})
      .getter('keyboardBinds', () -> keyBinds())
      .value('gamepadBinds', new Map<String, Dynamic>())
      .value('justPressed', (key:String) -> LuaFunctions.checkControl(manager.game, key, 'justPressed'))
      .value('pressed', (key:String) -> LuaFunctions.checkControl(manager.game, key, 'pressed'))
      .value('justReleased', (key:String) -> LuaFunctions.checkControl(manager.game, key, 'justReleased'));
  }

  function coolUtil():PsychClass
  {
    return new PsychClass('CoolUtil').getter('difficulties', difficultyNames)
      .value('defaultDifficulties', DEFAULT_DIFFICULTIES)
      .value('defaultDifficulty', 'Normal')
      .value('difficultyString', () -> (difficultyNames()[Std.int(Math.max(0, difficultyIds().indexOf(manager.game.currentDifficulty)))] ?? 'Normal').toUpperCase()).value('capitalize', (text:String) -> text.charAt(0).toUpperCase() + text.substr(1).toLowerCase())
      .value('coolTextFile', (path:String) -> lines(PsychFiles.read(path)))
      .value('listFromString', (text:String) -> lines(text))
      .value('colorFromString', (color:String) -> LuaFunctions.parseColor(color, FlxColor.WHITE))
      .value('floorDecimal', (value:Float, decimals:Int) ->
      {
        final factor:Float = Math.pow(10, Math.max(0, decimals));
        return Math.floor(value * factor) / factor;
      })
      .value('quantize', (value:Float, snap:Float) -> Math.fround(value * snap) / snap)
      .value('boundTo', (value:Float, min:Float, max:Float) -> Math.max(min, Math.min(max, value)))
      .value('dominantColor', (sprite:FlxSprite) -> dominantColor(sprite))
      .value('numberArray', (max:Int, ?min:Int) -> [for (i in (min ?? 0)...max) i])
      .value('browserLoad', (site:String) -> site.startsWith('https://') || site.startsWith('http://') ? FlxG.openURL(site) : null)
      .value('openFolder', (?folder:String, ?absolute:Bool) -> null)
      .value('checkForUpdates', (?url:String) -> '')
      .value('getSavePath', () -> 'psychenginemods')
      .value('setTextBorderFromString', (text:flixel.text.FlxText, border:String) ->
      {
        text.borderStyle = switch (border.toLowerCase().trim())
        {
          case 'shadow': SHADOW;
          case 'outline': OUTLINE;
          case 'outline_fast' | 'outlinefast': OUTLINE_FAST;
          default: NONE;
        };
        return null;
      });
  }

  static function lines(text:Null<String>):Array<String>
  {
    return text == null ? [] : [for (line in text.trim().split('\n')) line.trim()];
  }

  static function dominantColor(sprite:FlxSprite):Int
  {
    final pixels = PsychExtraFunctions.readablePixels(sprite);
    if (pixels == null || pixels.image == null) return FlxColor.BLACK;
    final counts:Map<Int, Int> = [];
    var best:Int = 0;
    var color:Int = FlxColor.BLACK;
    for (x in 0...sprite.frameWidth)
    {
      for (y in 0...sprite.frameHeight)
      {
        final pixel:FlxColor = pixels.getPixel32(x, y);
        if (pixel.alpha < 13) continue;
        final solid:Int = FlxColor.fromRGB(pixel.red, pixel.green, pixel.blue);
        if (solid == FlxColor.BLACK) continue;
        final count:Int = (counts.get(solid) ?? 0) + 1;
        counts.set(solid, count);
        if (count < best) continue;
        best = count;
        color = solid;
      }
    }
    return color;
  }

  function graphic(key:String):Null<flixel.graphics.FlxGraphic>
  {
    final path = funkin.assets.Paths.image(funkin.modding.psych.PsychImages.key(key, mod), false);
    if (path.exists()) return funkin.assets.Assets.getFlxGraphic(path);
    LuaScriptManager.showMessage('Image not found: $key', FlxColor.RED);
    return null;
  }

  function frames(key:String, type:String):Null<FlxAtlasFrames>
  {
    final sprite:funkin.graphics.FunkinSprite = new funkin.graphics.FunkinSprite();
    final done:Bool = PsychApi.loadFramesOf(mod, message -> LuaScriptManager.showMessage(message, FlxColor.RED), manager, sprite, key, type);
    return done ? Std.downcast(sprite.frames, FlxAtlasFrames) : null;
  }

  function multiFrames(keys:Array<String>):Null<FlxAtlasFrames>
  {
    if (keys.length == 1) return frames(keys[0].trim(), 'auto');
    return PsychApi.mergeFrames(mod, message -> LuaScriptManager.showMessage(message, FlxColor.RED), manager, keys);
  }

  function inMods(key:String):String
  {
    #if sys
    final order:Array<String> = [for (entry in MultiSlice.getEnabledMods()) entry.id];
    if (mod != null)
    {
      order.remove(mod);
      order.unshift(mod);
    }
    for (id in order)
    {
      final path:String = 'mods/$id/$key';
      final real:Null<String> = PsychFiles.real(path);
      if (real != null && sys.FileSystem.exists(real)) return path;
    }
    #end
    return 'mods/$key';
  }

  function locate(file:String, ?folder:String):String
  {
    final key:String = folder == null ? file : '$folder/$file';
    final modded:String = inMods(key);
    return modded != 'mods/$key' ? modded : 'assets/$key';
  }

  static function audio(folder:String, key:String):Null<String>
  {
    final base:String = PsychLanguage.getFileTranslation('$folder/$key');
    for (candidate in ['assets/$base.ogg', 'assets/$base.mp3', 'assets/$base.wav', 'assets/shared/$base.ogg']) if (openfl.utils.Assets.exists(candidate)) return candidate;
    final found:String = (folder == 'music' ? funkin.assets.Paths.music(key, null, false).audio() : funkin.assets.Paths.sound(key)).toString();
    if (openfl.utils.Assets.exists(found)) return found;
    LuaScriptManager.showMessage('Sound not found: $folder/$key', FlxColor.RED);
    return null;
  }

  static function songAudio(name:String, file:Bool, ?suffix:String):Null<String>
  {
    final id:String = PsychDataConverter.formatSongPath(name);
    final path = file ? funkin.assets.Paths.inst(id, '', false) : funkin.assets.Paths.voices(id, suffix == null ? '' : '-$suffix', false);
    return path.exists() ? path.toString() : null;
  }

  function paths():PsychClass
  {
    final text = (folder:String, extension:String) -> ((key:String, ?parent:String) -> locate('$folder$key.$extension', parent));
    final result:PsychClass = new PsychClass('Paths', funkin.assets.Paths);
    result.getter('currentModDirectory', () -> mod ?? '', _ -> {})
      .value('SOUND_EXT', 'ogg')
      .value('VIDEO_EXT', 'mp4')
      .value('currentLevel', 'shared')
      .value('currentTrackedAssets', new Map<String, Dynamic>())
      .value('currentTrackedSounds', new Map<String, Dynamic>())
      .value('localTrackedAssets', ([] : Array<Dynamic>))
      .value('dumpExclusions', ([] : Array<Dynamic>))
      .value('image', (key:String, ?parent:String, ?gpu:Bool) -> graphic(key))
      .value('cacheBitmap', (key:String, ?parent:String, ?bitmap:Dynamic, ?gpu:Bool) -> graphic(haxe.io.Path.withoutExtension(key.startsWith('images/') ? key.substr(7) : key)))
      .value('getSparrowAtlas', (key:String, ?parent:String, ?gpu:Bool) -> frames(key, 'sparrow'))
      .value('getPackerAtlas', (key:String, ?parent:String, ?gpu:Bool) -> frames(key, 'packer'))
      .value('getAsepriteAtlas', (key:String, ?parent:String, ?gpu:Bool) -> frames(key, 'aseprite'))
      .value('getAtlas', (key:String, ?parent:String, ?gpu:Bool) -> frames(key, 'auto'))
      .value('getMultiAtlas', (keys:Array<String>, ?parent:String, ?gpu:Bool) -> multiFrames(keys))
      .value('loadAnimateAtlas', (sprite:FlxSprite, folder:Dynamic, ?atlasJson:Dynamic, ?animation:Dynamic) ->
      {
        final loader:funkin.graphics.FunkinSprite = Std.downcast(sprite, funkin.graphics.FunkinSprite) ?? new funkin.graphics.FunkinSprite();
        loader.loadTextureAtlas(funkin.modding.psych.PsychImages.key(Std.string(folder), mod));
        if (loader != sprite) sprite.frames = loader.frames;
        return null;
      })
      .value('sound', (key:String, ?modsAllowed:Bool) -> audio('sounds', key))
      .value('music', (key:String, ?modsAllowed:Bool) -> audio('music', key))
      .value('soundRandom', (key:String, min:Int, max:Int, ?modsAllowed:Bool) -> audio('sounds', key + FlxG.random.int(min, max)))
      .value('inst', (name:String, ?modsAllowed:Bool) -> songAudio(name, true))
      .value('voices', (name:String, ?postfix:String, ?modsAllowed:Bool) -> songAudio(name, false, postfix))
      .value('returnSound', (key:String, ?path:String, ?modsAllowed:Bool, ?beep:Bool) -> audio(path ?? haxe.io.Path.directory(key),
        path == null ? haxe.io.Path.withoutDirectory(key) : key))
      .value('font', (key:String) -> PsychApi.fontPath(key))
      .value('formatToSongPath', (name:String) -> PsychDataConverter.formatSongPath(name))
      .value('fileExists', (key:String, ?type:Dynamic, ?ignoreMods:Bool, ?parent:String) -> PsychFiles.exists(parent == null ? key : '$parent/$key'))
      .value('getTextFromFile', (key:String, ?ignoreMods:Bool) -> PsychFiles.read(locate(key)))
      .value('getPath', (key:String, ?type:Dynamic, ?parent:String, ?modsAllowed:Bool) -> locate(key, parent))
      .value('getSharedPath', (?key:String) -> 'assets/${key ?? ''}')
      .value('getPreloadPath', (?key:String) -> 'assets/${key ?? ''}')
      .value('getFolderPath', (key:String, ?folder:String) -> folder == null || folder == 'shared' ? 'assets/$key' : 'assets/$folder/$key')
      .value('txt', text('data/', 'txt'))
      .value('xml', text('data/', 'xml'))
      .value('json', text('data/', 'json'))
      .value('lua', text('', 'lua'))
      .value('shaderFragment', text('shaders/', 'frag'))
      .value('shaderVertex', text('shaders/', 'vert'))
      .value('video', (key:String) -> locate('videos/$key.mp4'))
      .value('mods', (?key:String) -> 'mods/${key ?? ''}')
      .value('modFolders', (key:String) -> inMods(key))
      .value('modsJson', (key:String) -> inMods('data/$key.json'))
      .value('modsVideo', (key:String) -> inMods('videos/$key.mp4'))
      .value('modsSounds', (folder:String, key:String) -> inMods('$folder/$key.ogg'))
      .value('modsImages', (key:String) -> inMods('images/$key.png'))
      .value('modsXml', (key:String) -> inMods('images/$key.xml'))
      .value('modsTxt', (key:String) -> inMods('images/$key.txt'))
      .value('modsImagesJson', (key:String) -> inMods('images/$key.json'));
    for (name in ['clearStoredMemory', 'clearUnusedMemory', 'freeGraphicsFromMemory']) result.value(name, () -> null);
    for (name in ['excludeAsset', 'setCurrentLevel']) result.value(name, (?key:String) -> null);
    return result;
  }

  static function tempoAt(time:Float):{time:Float, beat:Float, bpm:Float}
  {
    var found:{time:Float, beat:Float, bpm:Float} = {time: 0, beat: 0, bpm: Conductor.instance.startingBPM};
    for (change in tempos())
    {
      if (change.timeStamp > time) break;
      found = {time: change.timeStamp, beat: change.beatTime ?? 0, bpm: change.bpm};
    }
    return found;
  }

  static function tempos():Array<funkin.data.song.SongData.SongTimeChange>
  {
    return @:privateAccess Conductor.instance.timeChanges ?? [];
  }

  static function changeEvent(change:funkin.data.song.SongData.SongTimeChange):Dynamic
  {
    return {
      stepTime: Math.round((change.beatTime ?? 0) * 4),
      songTime: change.timeStamp,
      bpm: change.bpm,
      stepCrochet: 15000 / change.bpm
    };
  }

  function conductor():PsychClass
  {
    final c:Conductor = Conductor.instance;
    final stepAt = (time:Float) ->
    {
      final tempo = tempoAt(time);
      return tempo.beat * 4 + (time - tempo.time) / (15000 / tempo.bpm);
    };
    final eventAt = (time:Float) ->
    {
      final tempo = tempoAt(time);
      return {stepTime: Math.round(tempo.beat * 4), songTime: tempo.time, bpm: tempo.bpm, stepCrochet: 15000 / tempo.bpm};
    };
    return new PsychClass('Conductor', Conductor).getter('bpm', () -> Conductor.instance.bpm, value -> Conductor.instance.forceBPM(LuaFunctions.toFloat(value, 100)))
      .value('set_bpm', (value:Float) ->
      {
        Conductor.instance.forceBPM(value);
        return value;
      })
      .getter('crochet', () -> Conductor.instance.beatLengthMs)
      .getter('stepCrochet', () -> Conductor.instance.stepLengthMs)
      .getter('songPosition', () -> Conductor.instance.songPosition, value -> Conductor.instance.update(LuaFunctions.toFloat(value), false))
      .getter('offset', () -> Conductor.instance.instrumentalOffset, _ -> {})
      .value('safeFrames', 10)
      .getter('safeZoneOffset', () -> funkin.play.scoring.Scoring.PBOT1_MISS_THRESHOLD, _ -> {})
      .getter('bpmChangeMap', () -> [for (change in tempos()) changeEvent(change)])
      .value('mapBPMChanges', (?song:Dynamic) -> null)
      .value('calculateCrochet', (bpm:Float) -> 60000 / bpm)
      .value('getCrotchetAtTime', (time:Float) -> 60000 / tempoAt(time).bpm)
      .value('getBPMFromSeconds', eventAt)
      .value('getBPMFromStep', (step:Float) ->
      {
        var found:Dynamic = eventAt(0);
        for (change in tempos()) if ((change.beatTime ?? 0) * 4 <= step) found = changeEvent(change);
        return found;
      })
      .value('beatToSeconds', (beat:Float) ->
      {
        var found:Dynamic = eventAt(0);
        for (change in tempos()) if ((change.beatTime ?? 0) <= beat) found = changeEvent(change);
        return found.songTime + (beat * 4 - found.stepTime) * found.stepCrochet;
      })
      .value('getStep', stepAt)
      .value('getStepRounded', (time:Float) -> Math.floor(stepAt(time)))
      .value('getBeat', (time:Float) -> stepAt(time) / 4)
      .value('getBeatRounded', (time:Float) -> Math.floor(stepAt(time) / 4))
      .value('judgeNote', (ratings:Array<Dynamic>, ?difference:Float) ->
      {
        for (rating in ratings.slice(0, ratings.length - 1)) if ((difference ?? 0) <= rating.hitWindow) return rating;
        return ratings[ratings.length - 1];
      });
  }

  function mods():PsychClass
  {
    final enabled = () -> [for (entry in MultiSlice.getEnabledMods()) entry.id];
    final result:PsychClass = new PsychClass('Mods');
    result.value('currentModDirectory', mod ?? '')
      .value('updatedOnState', true)
      .value('ignoreModFolders', [
        'characters', 'custom_events', 'custom_notetypes', 'data', 'songs', 'music', 'sounds', 'shaders', 'videos', 'images', 'stages', 'weeks', 'fonts',
        'scripts', 'achievements'
      ])
      .value('getGlobalMods', () -> [for (id in enabled()) if (PsychDataConverter.runsGlobally(id)) id])
      .value('pushGlobalMods', () -> [for (id in enabled()) if (PsychDataConverter.runsGlobally(id)) id])
      .value('getModDirectories', enabled)
      .value('parseList', () -> {enabled: enabled(), disabled: ([] : Array<String>), all: enabled()})
      .value('getPack', (?folder:String) ->
      {
        final content:Null<String> = MultiSlice.readModFile(folder ?? mod ?? '', 'pack.json');
        return content == null ? null : funkin.util.file.JsonUtil.parseLenient(content);
      })
      .value('directoriesWithFile', (path:String, file:String, ?useMods:Bool) -> withFile(path, file))
      .value('mergeAllTextsNamed', (file:String, ?folder:String, ?duplicates:Bool) ->
      {
        final merged:Array<String> = [];
        for (path in withFile(folder ?? 'assets/', file))
          for (line in lines(PsychFiles.read(path))) if (line.length > 0 && (duplicates == true || !merged.contains(line))) merged.push(line);
        return merged;
      })
      .value('loadTopMod', () -> null);
    return result;
  }

  function withFile(folder:String, file:String):Array<String>
  {
    final result:Array<String> = [];
    if (PsychFiles.exists(folder + file)) result.push(folder + file);
    for (entry in MultiSlice.getEnabledMods())
    {
      final path:String = 'mods/${entry.id}/$file';
      if (PsychFiles.exists(path)) result.push(path);
    }
    return result;
  }

  static final DEFAULT_DIFFICULTIES:Array<String> = ['Easy', 'Normal', 'Hard'];

  function difficultyIds():Array<String>
  {
    final game = manager.game;
    final ids:Array<String> = game.currentSong?.listDifficulties(game.currentVariation) ?? [];
    return ids.length == 0 ? [game.currentDifficulty] : ids;
  }

  function difficultyNames():Array<String>
  {
    return [
      for (id in difficultyIds()) funkin.modding.psych.PsychSong.difficultyName(manager.game, id) ?? PsychLuaFunctions.difficultyLabel(id)
    ];
  }

  function difficulty():PsychClass
  {
    final names = difficultyNames;
    final current = () -> Std.int(Math.max(0, difficultyIds().indexOf(manager.game.currentDifficulty)));
    return new PsychClass('Difficulty').value('defaultList', DEFAULT_DIFFICULTIES)
      .getter('list', names)
      .value('getDefault', () -> 'Normal')
      .value('getString', (?index:Int, ?translate:Bool) ->
      {
        final name:String = names()[index ?? current()] ?? 'Normal';
        return translate == false ? name : PsychLanguage.getPhrase('difficulty_$name', name);
      })
      .value('getFilePath', (?index:Int) ->
      {
        final name:String = names()[index ?? current()] ?? 'Normal';
        return name == 'Normal' ? '' : PsychDataConverter.formatSongPath('-$name');
      })
      .value('loadFromWeek', (?week:Dynamic) -> null)
      .value('copyFrom', (?list:Array<String>) -> null)
      .value('resetList', () -> null);
  }

  static function levels():Array<String>
  {
    return funkin.data.story.level.LevelRegistry.instance.listSortedLevelIds();
  }

  function weekFile(id:Null<String>):Dynamic
  {
    if (id == null || id == '') return null;
    final raw:Dynamic = PsychLuaFunctions.readAssetJson(['assets/weeks/$id.json']);
    final result:Dynamic = raw ?? {};
    final level = funkin.data.story.level.LevelRegistry.instance.fetchEntry(id);
    if (raw == null && level == null) return null;
    if (result.songs == null) result.songs = [for (song in level.getSongs()) ([song, 'dad', [146, 113, 253]] : Array<Dynamic>)];
    if (result.storyName == null) result.storyName = level?.getTitle() ?? id;
    if (result.weekName == null) result.weekName = id;
    if (result.folder == null) result.folder = mod ?? '';
    result.fileName = id;
    return result;
  }

  function weekData():PsychClass
  {
    final current = () -> PsychLuaFunctions.weekOf(manager.game.currentSong?.id).id;
    final result:PsychClass = new PsychClass('WeekData');
    final weeks:Dynamic = {
      get: (id:String) -> weekFile(id),
      exists: (id:String) -> levels().contains(id),
      keys: () -> levels().iterator()
    };
    return result.getter('weeksList', levels)
      .value('weeksLoaded', weeks)
      .value('getWeekFileName', current)
      .value('getCurrentWeek', () -> weekFile(current()))
      .value('reloadWeekFiles', (?story:Bool) -> null)
      .value('setDirectoryFromWeek', (?week:Dynamic) -> null)
      .value('createWeekFile', () -> {songs: ([] : Array<Dynamic>), weekName: '', storyName: ''});
  }

  function highscore():PsychClass
  {
    final difficultyOf = (song:String, index:Int) ->
    {
      final entry = funkin.data.song.SongRegistry.instance.fetchEntry(song);
      final ids:Array<String> = entry == null ? difficultyIds() : entry.listDifficulties(null, entry.variations);
      return ids[index] ?? ids[0] ?? 'normal';
    };
    final scoreOf = (song:String, ?index:Int) ->
    {
      final id:String = PsychDataConverter.formatSongPath(song);
      return Save.instance.getSongScore(id, difficultyOf(id, index ?? 0));
    };
    final result:PsychClass = new PsychClass('Highscore');
    result.value('formatSong', (song:String, ?index:Int) ->
    {
      final name:String = difficultyNames()[index ?? 0] ?? 'Normal';
      return PsychDataConverter.formatSongPath(song) + (name == 'Normal' ? '' : PsychDataConverter.formatSongPath('-$name'));
    })
      .value('getScore', (song:String, ?index:Int) -> Std.int(Math.max(0, scoreOf(song, index)?.score ?? 0)))
      .value('getRating', (song:String, ?index:Int) ->
      {
        final tallies = scoreOf(song, index)?.tallies;
        if (tallies == null || tallies.totalNotes == 0) return 0.0;
        return (tallies.sick + tallies.good * 0.67 + tallies.bad * 0.34) / tallies.totalNotes;
      })
      .value('getWeekScore', (week:String, ?index:Int) -> Save.instance.getLevelScore(week, ['easy', 'normal', 'hard'][index ?? 1] ?? 'normal')?.score ?? 0);
    for (name in ['weekScores', 'songScores', 'songRating']) result.value(name, new Map<String, Dynamic>());
    for (name in ['load', 'resetSong', 'resetWeek', 'saveScore', 'saveWeekScore']) result.value(name, (?song:String, ?a:Dynamic, ?b:Dynamic, ?c:Dynamic) -> null);
    return result;
  }

  static function readChart(name:String, ?folder:String):Dynamic
  {
    final directory:String = PsychDataConverter.formatSongPath(folder ?? name);
    final file:String = PsychDataConverter.formatSongPath(name);
    final content:Null<String> = PsychFiles.read('data/$directory/$file.json');
    if (content == null) return null;
    final raw:Dynamic = funkin.util.file.JsonUtil.parseLenient(content);
    return raw != null && raw.song != null && Reflect.isObject(raw.song) && !Std.isOfType(raw.song, String) ? raw.song : raw;
  }

  function song():PsychClass
  {
    return new PsychClass('Song').getter('loadedSongName', () -> PsychDataConverter.formatSongPath(manager.game.currentSong?.songName ?? ''))
      .getter('chartPath', () ->
      {
        final id:String = PsychDataConverter.formatSongPath(manager.game.currentSong?.songName ?? '');
        return locate('data/$id/$id.json');
      })
      .value('getChart', (name:String, ?folder:String) -> readChart(name, folder))
      .value('loadFromJson', (name:String, ?folder:String) ->
      {
        final chart:Dynamic = readChart(name, folder);
        if (chart != null) SONGS.set(chart, {song: folder ?? name, file: name});
        return chart;
      })
      .value('parseJSON', (content:String, ?name:String, ?convert:String) -> funkin.util.file.JsonUtil.parseLenient(content))
      .value('convert', (?chart:Dynamic) -> null);
  }

  static final SONGS:haxe.ds.ObjectMap<Dynamic, {song:String, file:String}> = new haxe.ds.ObjectMap();

  public static var nextSong:Null<{song:String, file:String}> = null;

  public static function chooseSong(chart:Dynamic):Bool
  {
    final found:Null<{song:String, file:String}> = chart == null ? null : SONGS.get(chart);
    if (found == null) return false;
    nextSong = found;
    return true;
  }

  public static function openSong(manager:LuaScriptManager):Void
  {
    final next:Null<{song:String, file:String}> = nextSong;
    nextSong = null;
    if (next == null)
    {
      manager.game.needsReset = true;
      return;
    }
    final id:String = PsychDataConverter.formatSongPath(next.song);
    final suffix:String = PsychDataConverter.formatSongPath(next.file).substr(id.length);
    PsychExtraFunctions.loadSong(manager.game, next.song, suffix.startsWith('-') ? suffix.substr(1) : 'normal');
  }

  function achievements():PsychClass
  {
    return new PsychClass('Achievements', PsychAchievements).getter('achievementsUnlocked', () -> [for (id in PsychAchievements.achievements.keys()) if (PsychAchievements.isUnlocked(id)) id])
      .value('showingPopups', false)
      .value('get_showingPopups', () -> false)
      .value('variables', new Map<String, Dynamic>())
      .value('load', () -> null)
      .value('init', () -> null)
      .value('reloadList', () -> PsychAchievements.reload())
      .value('startPopup', (?name:String, ?end:Dynamic) -> null)
      .value('createAchievement', (name:String, data:Dynamic, ?owner:String) ->
      {
        PsychAchievements.achievements.set(name, data);
        return null;
      })
      .value('addLuaCallbacks', (?lua:Dynamic) -> null);
  }

  function language():PsychClass
  {
    return new PsychClass('Language', PsychLanguage).value('defaultLangName', 'English (US)')
      .value('reloadPhrases', () -> null)
      .value('addLuaCallbacks', (?lua:Dynamic) -> null);
  }

  function clientPrefs():PsychClass
  {
    final read = (field:String) -> PsychLuaFunctions.emulatedClassProperty(manager, 'ClientPrefs', field);
    final write = (field:String, value:Dynamic) -> PsychLuaFunctions.setEmulatedClassProperty(manager, 'ClientPrefs', field, value);
    final data:PsychClass = new PsychClass('ClientPrefs.data').otherwise(read, write);
    final result:PsychClass = new PsychClass('ClientPrefs').otherwise(read, write);
    result.value('data', data)
      .value('defaultData', data)
      .getter('keyBinds', () -> keyBinds())
      .value('copyKey', (?keys:Array<Dynamic>) -> keys == null ? [] : keys.copy())
      .getter('defaultKeys', () -> keyBinds())
      .value('gamepadBinds', new Map<String, Dynamic>())
      .value('defaultButtons', new Map<String, Dynamic>())
      .value('getGameplaySetting', (name:String, ?fallback:Dynamic, ?custom:Bool) ->
      {
        final setting:Dynamic = switch (name)
        {
          case 'botplay': (manager.game.isBotPlayMode : Dynamic);
          case 'practice': (manager.game.isPracticeMode : Dynamic);
          case 'songspeed': (manager.game.playbackRate : Dynamic);
          default: fallback ?? Reflect.field(read('gameplaySettings'), name);
        };
        return setting;
      });
    for (name in ['saveSettings', 'loadPrefs', 'loadDefaultKeys', 'reloadVolumeKeys']) result.value(name, () -> null);
    for (name in ['toggleVolumeKeys', 'resetKeys', 'clearInvalidKeys']) result.value(name, (?value:Dynamic) -> null);
    return result;
  }

  static function keyBinds():Map<String, Dynamic>
  {
    final controls = funkin.PlayerSettings.player1.controls;
    final result:Map<String, Dynamic> = [];
    for (name => control in [
      'note_left' => funkin.input.Controls.Control.NOTE_LEFT,
      'note_down' => funkin.input.Controls.Control.NOTE_DOWN,
      'note_up' => funkin.input.Controls.Control.NOTE_UP,
      'note_right' => funkin.input.Controls.Control.NOTE_RIGHT,
      'ui_left' => funkin.input.Controls.Control.UI_LEFT,
      'ui_down' => funkin.input.Controls.Control.UI_DOWN,
      'ui_up' => funkin.input.Controls.Control.UI_UP,
      'ui_right' => funkin.input.Controls.Control.UI_RIGHT,
      'accept' => funkin.input.Controls.Control.ACCEPT,
      'back' => funkin.input.Controls.Control.BACK,
      'pause' => funkin.input.Controls.Control.PAUSE,
      'reset' => funkin.input.Controls.Control.RESET
    ]) result.set(name, controls.getInputsFor(control, funkin.input.Controls.Device.Keys));
    return result;
  }

  function note():PsychClass
  {
    return new PsychClass('Note', funkin.play.notes.NoteSprite).creates(args -> makeNote(args)).value('SUSTAIN_SIZE', 44)
      .value('swagWidth', 160 * 0.7)
      .value('colArray', ['purple', 'blue', 'green', 'red'])
      .value('defaultNoteSkin', 'noteSkins/NOTE_assets')
      .value('defaultNoteTypes', ['', 'Alt Animation', 'Hey!', 'Hurt Note', 'GF Sing', 'No Animation'])
      .value('globalRgbShaders', ([] : Array<Dynamic>))
      .value('getNoteSkinPostfix', () -> '')
      .value('initializeGlobalRGBShader', (direction:Int) -> funkin.play.notes.NoteColors.customPsychShader(direction));
  }

  public static function noteStyle(manager:LuaScriptManager):funkin.play.notes.notestyle.NoteStyle
  {
    return manager.game.playerStrumline?.noteStyle ?? funkin.data.notestyle.NoteStyleRegistry.instance.fetchDefault();
  }

  function makeNote(args:Array<Dynamic>):funkin.play.notes.NoteSprite
  {
    final direction:Int = Std.int(LuaFunctions.toFloat(args[1])) % 4;
    final note:funkin.play.notes.NoteSprite = new funkin.play.notes.NoteSprite(noteStyle(manager), direction);
    note.noteData = new funkin.data.song.SongData.SongNoteData(LuaFunctions.toFloat(args[0]), direction, 0, '');
    note.y = 0;
    return note;
  }

  static function file():PsychClass
  {
    return new PsychClass('File').value('getContent', (path:String) ->
    {
      final content:Null<String> = PsychFiles.read(path);
      if (content == null) throw 'Could not read file $path';
      return content;
    })
      .value('saveContent', (path:String, content:String) -> PsychFiles.write(path, content));
  }

  static function fileSystem():PsychClass
  {
    return new PsychClass('FileSystem').value('exists', (path:String) -> PsychFiles.exists(path))
      .value('isDirectory', (path:String) -> PsychFiles.isFolder(path))
      .value('readDirectory', (path:String) -> PsychFiles.list(path));
  }

  static function system():PsychClass
  {
    return new PsychClass('Sys').value('time', () -> haxe.Timer.stamp())
      .value('cpuTime', () -> haxe.Timer.stamp())
      .value('systemName', () -> switch (MultiSlice.getPlatform())
      {
        case 'windows': 'Windows';
        case 'mac' | 'macos': 'Mac';
        case 'ios': 'iOS';
        case 'android': 'Android';
        default: 'Linux';
      })
      .value('getCwd', () -> '')
      .value('getEnv', (?name:String) -> null)
      .value('args', () -> ([] : Array<String>))
      .value('println', (?text:Dynamic) ->
      {
        LuaScriptManager.showMessage(Std.string(text), FlxColor.WHITE);
        return null;
      });
  }

  function open(target:Dynamic):Void
  {
    if (Std.isOfType(target, PsychLibrary.PsychMenuTarget)) PsychLibrary.openMenu(manager, target);
    else if (target == null || target == manager.game || Std.isOfType(target, PsychNextSong)) openSong(manager);
    else if (Reflect.isFunction(target)) FlxG.switchState(target);
    else
      FlxG.switchState(() -> target);
  }

  function states(name:String):PsychClass
  {
    final native:Class<Dynamic> = funkin.ui.MusicBeatState;
    return new PsychClass(name, native).value('switchState', (?target:Dynamic) ->
    {
      open(target);
      return null;
    })
      .value('loadAndSwitchState', (?target:Dynamic, ?stopMusic:Bool, ?intrusive:Bool) ->
      {
        if (stopMusic == true) FlxG.sound.music?.stop();
        open(target);
        return null;
      })
      .value('prepareToSong', () -> null)
      .value('prepare', (?images:Dynamic, ?sounds:Dynamic, ?music:Dynamic) -> null)
      .value('resetState', () ->
      {
        openSong(manager);
        return null;
      })
      .value('getState', () -> manager.game)
      .value('getVariables', () -> scriptVariables())
      .value('startTransition', (?target:Dynamic) ->
      {
        open(target);
        return null;
      })
      .value('timePassedOnState', 0.0);
  }

  /**
   * The variables that scripts share, as a map.
   */
  function scriptVariables():Dynamic
  {
    return {
      get: (name:String) -> manager.variable(name),
      set: (name:String, value:Dynamic) -> MultiSlice.setGlobal('lua:$name', value),
      exists: (name:String) -> manager.hasVariable(name),
      remove: (name:String) -> manager.removeVariable(name)
    };
  }

  function gameOver():PsychClass
  {
    final over = funkin.play.GameOverSubState;
    return new PsychClass('GameOverSubstate', over).getter('characterName', () -> over.characterName ?? 'bf-dead', value -> over.characterName = value)
      .getter('deathSoundName', () -> over.deathSoundName ?? 'fnf_loss_sfx', value -> over.deathSoundName = value)
      .getter('loopSoundName', () -> over.loopSoundName ?? 'gameOver', value -> over.loopSoundName = value)
      .getter('endSoundName', () -> over.endSoundName ?? 'gameOverEnd', value -> over.endSoundName = value).value('deathDelay', 0).value('resetVariables', () ->
    {
      over.characterName = 'bf-dead';
      over.deathSoundName = 'fnf_loss_sfx';
      over.loopSoundName = 'gameOver';
      over.endSoundName = 'gameOverEnd';
      return null;
    });
  }
}

class PsychNextSong
{
  public function new() {}
}
#end
