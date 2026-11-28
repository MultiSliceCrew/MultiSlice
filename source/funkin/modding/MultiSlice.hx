package funkin.modding;

import funkin.play.PlayState;
import funkin.play.modchart.ModchartData;
import funkin.play.modchart.ModchartData.ModchartEventData;
import funkin.play.modchart.ModchartManager;
import funkin.play.notes.Strumline;
import funkin.play.stage.Stage3D;

class MultiSlice
{
  public static final ENGINE_NAME:String = 'MultiSlice';

  public static function getVersion():String
  {
    return Constants.VERSION;
  }

  public static function getPlatform():String
  {
    #if android
    return 'android';
    #elseif ios
    return 'ios';
    #elseif windows
    return 'windows';
    #elseif mac
    return 'mac';
    #elseif linux
    return 'linux';
    #elseif web
    return 'web';
    #else
    return 'unknown';
    #end
  }

  public static function isMobile():Bool
  {
    #if mobile
    return true;
    #else
    return false;
    #end
  }

  public static function isDesktop():Bool
  {
    #if desktop
    return true;
    #else
    return false;
    #end
  }

  public static function has3D():Bool
  {
    return Stage3D.isSupported();
  }

  public static function getPlayState():Null<PlayState>
  {
    return PlayState.instance;
  }

  public static function getStrumline(player:Bool = true):Null<Strumline>
  {
    final state:Null<PlayState> = PlayState.instance;
    if (state == null) return null;
    return player ? state.playerStrumline : state.opponentStrumline;
  }

  public static function setScrollSpeed(speed:Float, player:Bool = true):Void
  {
    final strumline:Null<Strumline> = getStrumline(player);
    if (strumline != null) strumline.scrollSpeed = speed;
  }

  public static function getModchart():Null<ModchartManager>
  {
    final state:Null<PlayState> = PlayState.instance;
    if (state == null || !Preferences.modcharts) return null;
    if (state.modchart == null) state.modchart = new ModchartManager(ModchartData.createEmpty(), state.opponentStrumline, state.playerStrumline);
    return state.modchart;
  }

  public static function addModchartEvent(beat:Float, target:String, lane:Int, modifier:String, value:Float, duration:Float = 0,
      ease:String = 'linear', relative:Bool = false):Bool
  {
    final manager:Null<ModchartManager> = getModchart();
    if (manager == null || !ModchartData.isKnownModifier(modifier)) return false;
    manager.addEvent(ModchartData.makeEvent(beat, modifier, value, duration, ease, target, lane, relative));
    return true;
  }

  public static function changeCharacter(target:String, id:String, keepAnimation:Bool = true):Bool
  {
    return funkin.play.event.ChangeCharacterSongEvent.changeCharacter(target, id, keepAnimation);
  }

  public static function precacheCharacter(id:String):Void
  {
    funkin.play.event.ChangeCharacterSongEvent.preload(id);
  }

  public static function setModifier(modifier:String, value:Float, target:String = 'player', lane:Int = -1):Bool
  {
    final manager:Null<ModchartManager> = getModchart();
    if (manager == null || !ModchartData.isKnownModifier(modifier)) return false;
    manager.setModifier(modifier, value, Conductor.instance.currentBeatTime, target, lane);
    return true;
  }

  public static function tweenModifier(modifier:String, value:Float, beats:Float, ease:String = 'linear', target:String = 'player', lane:Int = -1,
      relative:Bool = false):Bool
  {
    final manager:Null<ModchartManager> = getModchart();
    if (manager == null || !ModchartData.isKnownModifier(modifier)) return false;
    manager.tweenModifier(modifier, value, Conductor.instance.currentBeatTime, beats, ease, target, lane, relative);
    return true;
  }

  public static function registerModifier(name:String, callback:Dynamic, defaultValue:Float = 0, description:String = ''):Bool
  {
    if (callback == null || !Reflect.isFunction(callback)) return false;
    return ModchartManager.registerModifier(name, (strumline, lane, value, beat) -> Reflect.callMethod(null, callback, [strumline, lane, value, beat]),
      defaultValue, description);
  }

  public static function unregisterModifier(name:String):Void
  {
    ModchartManager.unregisterModifier(name);
  }

  public static function listModifiers():Array<String>
  {
    return ModchartData.MODIFIERS.concat(ModchartManager.listCustomModifiers());
  }

  public static function clearModchart():Void
  {
    final manager:Null<ModchartManager> = getModchart();
    if (manager == null) return;
    manager.reset();
    manager.setData(ModchartData.createEmpty());
  }

  public static function getModchartValue(modifier:String, player:Bool = true, lane:Int = 0):Float
  {
    final manager:Null<ModchartManager> = getModchart();
    if (manager == null) return ModchartData.getDefaultValue(modifier);
    return manager.timeline.getValue(player ? 1 : 0, lane, modifier, Conductor.instance.currentBeatTime);
  }

  public static function getStage3D():Null<Stage3D>
  {
    return Stage3D.current;
  }

  public static function tweenCamera3D(values:Dynamic, duration:Float = 0, ?ease:Float->Float):Void
  {
    Stage3D.current?.tweenCamera(values, duration, ease);
  }

  public static function resetCamera3D():Void
  {
    Stage3D.current?.resetCamera();
  }

  public static function addModel(name:String, assetPath:String, x:Float = 0, y:Float = 0, depth:Float = 0, zIndex:Int = 0, scale:Float = 1):Dynamic
  {
    #if FEATURE_FOXLITE
    final target:Null<Stage3D> = Stage3D.current;
    if (target == null) return null;
    return target.addModel({
      name: name,
      assetPath: assetPath,
      position: [x, y],
      depth: depth,
      rotation: [0, 0, 0],
      scale: [scale, scale, scale],
      zIndex: zIndex,
      visible: true
    });
    #else
    return null;
    #end
  }

  public static function getModel(name:String):Dynamic
  {
    #if FEATURE_FOXLITE
    return Stage3D.current?.getModel(name);
    #else
    return null;
    #end
  }

  public static function setPropPerspective(prop:flixel.FlxSprite, rotationX:Float, rotationY:Float, rotationZ:Float, depth:Float = 0):Void
  {
    #if FEATURE_FOXLITE
    final target:Null<Stage3D> = Stage3D.current;
    if (target == null || prop == null) return;
    if (target.hasPerspectiveSprite(prop))
    {
      target.setPropRotation(prop, rotationX, rotationY, rotationZ);
      target.setPropDepth(prop, depth);
    }
    else
    {
      target.addPerspectiveSprite(prop, [rotationX, rotationY, rotationZ], depth, prop.zIndex, true);
    }
    #end
  }

  public static function hasGifSupport():Bool
  {
    #if FEATURE_GIFS
    return true;
    #else
    return false;
    #end
  }

  public static function createGif(x:Float, y:Float, path:String, ?frameRate:Float, ?looped:Bool):funkin.graphics.FunkinSprite
  {
    final sprite:funkin.graphics.FunkinSprite = new funkin.graphics.FunkinSprite(x, y);
    sprite.loadGif(path, null, 'gif', frameRate, looped);
    return sprite;
  }

  public static function loadShader(key:String):Null<flixel.addons.display.FlxRuntimeShader>
  {
    final pair = funkin.assets.Paths.shaderPair(key);
    final fragment:Null<String> = pair.fragment != null ? openfl.utils.Assets.getText(pair.fragment.toString()) : null;
    final vertex:Null<String> = pair.vertex != null ? openfl.utils.Assets.getText(pair.vertex.toString()) : null;
    if (fragment == null && vertex == null) return null;
    return new flixel.addons.display.FlxRuntimeShader(fragment, vertex);
  }

  public static function applyShaderToCamera(camera:flixel.FlxCamera, shader:Null<openfl.display.Shader>):Void
  {
    if (camera == null) return;
    camera.filters = shader == null ? [] : [new openfl.filters.ShaderFilter(shader)];
  }

  public static function callScript(className:String, functionName:String, ?args:Array<Dynamic>):Dynamic
  {
    return CppiaScripts.call(className, functionName, args);
  }

  static var globals:Map<String, Dynamic> = [];

  static var listeners:Map<String, Array<Dynamic>> = [];

  public static function getEnabledMods():Array<{id:String, title:String, version:String, folder:String}>
  {
    return [
      for (mod in PolymodHandler.getEnabledMods())
        {
          id: mod.id,
          title: mod.title,
          version: mod.modVersion != null ? mod.modVersion.toString() : '0.0.0',
          folder: mod.dirName
        }
    ];
  }

  public static function isModLoaded(modId:String):Bool
  {
    for (mod in PolymodHandler.getEnabledMods())
    {
      if (mod.id == modId) return true;
    }
    return false;
  }

  public static function getModVersion(modId:String):Null<String>
  {
    final mod = PolymodHandler.getMetadataByModId(modId);
    return mod?.modVersion?.toString();
  }

  public static function getModTitle(modId:String):Null<String>
  {
    return PolymodHandler.getMetadataByModId(modId)?.title;
  }

  public static function getModOption(modId:String, optionId:String, ?fallback:Dynamic):Dynamic
  {
    return ModOptions.get(modId, optionId, fallback);
  }

  public static function setModOption(modId:String, optionId:String, value:Dynamic):Void
  {
    ModOptions.set(modId, optionId, value);
  }

  public static function getModSave(modId:String, key:String, ?fallback:Dynamic):Dynamic
  {
    final options:Dynamic = funkin.save.Save.instance.getModOptions(modId);
    if (options != null && Reflect.hasField(options, '_save_' + key)) return Reflect.field(options, '_save_' + key);
    return fallback;
  }

  public static function setModSave(modId:String, key:String, value:Dynamic):Void
  {
    ModOptions.set(modId, '_save_' + key, value);
  }

  public static function setGlobal(key:String, value:Dynamic):Void
  {
    globals.set(key, value);
  }

  public static function getGlobal(key:String, ?fallback:Dynamic):Dynamic
  {
    return globals.exists(key) ? globals.get(key) : fallback;
  }

  public static function hasGlobal(key:String):Bool
  {
    return globals.exists(key);
  }

  public static function removeGlobal(key:String):Void
  {
    globals.remove(key);
  }

  public static function on(event:String, callback:Dynamic):Void
  {
    if (callback == null || !Reflect.isFunction(callback)) return;
    var list:Null<Array<Dynamic>> = listeners.get(event);
    if (list == null) listeners.set(event, list = []);
    if (!list.contains(callback)) list.push(callback);
    listenerCount++;
  }

  static var listenerCount:Int = 0;

  public static function off(event:String, ?callback:Dynamic):Void
  {
    if (callback == null)
    {
      listeners.remove(event);
      return;
    }
    listeners.get(event)?.remove(callback);
  }

  public static function emit(event:String, ?args:Array<Dynamic>):Int
  {
    final list:Null<Array<Dynamic>> = listeners.get(event);
    if (list == null) return 0;
    var called:Int = 0;
    for (callback in list.copy())
    {
      try
      {
        Reflect.callMethod(null, callback, args ?? []);
        called++;
      }
      catch (e:Dynamic)
      {
        lime.utils.Log.warn('MultiSlice.emit("$event") listener failed: $e');
      }
    }
    return called;
  }

  static var engineEventsReady:Bool = false;

  public static function initEngineEvents():Void
  {
    if (engineEventsReady) return;
    engineEventsReady = true;
    FlxG.signals.postStateSwitch.add(() -> emit('game.stateSwitch', [Type.getClassName(Type.getClass(FlxG.state))]));
    FlxG.signals.focusGained.add(() -> emit('game.focusGained'));
    FlxG.signals.focusLost.add(() -> emit('game.focusLost'));
  }

  public static function emitScriptEvent(event:funkin.modding.events.ScriptEvent):Void
  {
    if (listenerCount <= 0) return;
    final name:Null<String> = switch (event.type)
    {
      case UPDATE: 'game.update';
      case SONG_BEAT_HIT: 'game.beatHit';
      case SONG_STEP_HIT: 'game.stepHit';
      case NOTE_HIT: 'game.noteHit';
      case NOTE_MISS: 'game.noteMiss';
      case NOTE_GHOST_MISS: 'game.ghostMiss';
      case SONG_EVENT: 'game.songEvent';
      case SONG_START: 'game.songStart';
      case SONG_END: 'game.songEnd';
      case SONG_RETRY: 'game.songRetry';
      case COUNTDOWN_START: 'game.countdownStart';
      case COUNTDOWN_STEP: 'game.countdownStep';
      case PAUSE: 'game.pause';
      case RESUME: 'game.resume';
      case GAME_OVER: 'game.gameOver';
      default: null;
    };
    if (name == null || !listeners.exists(name)) return;
    final args:Array<Dynamic> = switch (event.type)
    {
      case UPDATE: [(cast event : funkin.modding.events.ScriptEvent.UpdateScriptEvent).elapsed];
      case SONG_BEAT_HIT: [(cast event : funkin.modding.events.ScriptEvent.SongTimeScriptEvent).beat];
      case SONG_STEP_HIT: [(cast event : funkin.modding.events.ScriptEvent.SongTimeScriptEvent).step];
      case NOTE_HIT | NOTE_MISS:
        final noteEvent:funkin.modding.events.ScriptEvent.NoteScriptEvent = cast event;
        final noteData = noteEvent.note?.noteData;
        noteData == null ? [event] : [noteData.getDirection(), noteData.getMustHitNote(), noteData.kind ?? '', event];
      case SONG_EVENT:
        final songEvent:funkin.modding.events.ScriptEvent.SongEventScriptEvent = cast event;
        [songEvent.eventData.eventKind, songEvent.eventData.value, event];
      default: [event];
    };
    emit(name, args);
  }

  public static function resetScriptState():Void
  {
    globals.clear();
    listeners.clear();
    listenerCount = 0;
  }

  public static function readModFile(modId:String, path:String):Null<String>
  {
    #if sys
    final mod = PolymodHandler.getMetadataByModId(modId);
    if (mod == null) return null;
    final fullPath:String = haxe.io.Path.join([mod.modPath ?? haxe.io.Path.join([PolymodHandler.MOD_FOLDER, mod.dirName]), path]);
    try
    {
      if (sys.FileSystem.exists(fullPath) && !sys.FileSystem.isDirectory(fullPath)) return sys.io.File.getContent(fullPath);
    }
    catch (e:Dynamic) {}
    #end
    return null;
  }
}
