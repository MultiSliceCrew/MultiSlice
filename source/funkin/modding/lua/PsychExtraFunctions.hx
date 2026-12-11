package funkin.modding.lua;

#if FEATURE_LUA
import flixel.FlxBasic;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.addons.display.FlxRuntimeShader;
import flixel.group.FlxGroup;
import flixel.input.gamepad.FlxGamepad;
import flixel.input.gamepad.FlxGamepadInputID;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.util.FlxSave;
import funkin.graphics.FunkinSprite;
import funkin.play.PlayState;
import funkin.play.character.BaseCharacter;

using StringTools;

@:access(funkin.modding.lua.LuaFunctions)
@:access(funkin.modding.lua.PsychLuaFunctions)
@:access(funkin.play.PlayState)
class PsychExtraFunctions
{
  static final saves:Map<String, FlxSave> = [];

  static function registerBackend(script:LuaScript):Void
  {
    final achievements = funkin.modding.psych.PsychBackend.PsychAchievements;
    function missing(callback:String, name:String):Bool
    {
      if (achievements.exists(name)) return false;
      LuaScriptManager.showMessage('$callback: Couldnt find achievement: $name', FlxColor.RED);
      return true;
    }
    script.addCallback('achievementExists', args -> achievements.exists(Std.string(args[0])));
    script.addCallback('isAchievementUnlocked', function(args:Array<Dynamic>):Dynamic
    {
      final name:String = Std.string(args[0]);
      return missing('isAchievementUnlocked', name) ? null : achievements.isUnlocked(name);
    });
    script.addCallback('unlockAchievement', function(args:Array<Dynamic>):Dynamic
    {
      final name:String = Std.string(args[0]);
      if (missing('unlockAchievement', name)) return null;
      final wasUnlocked:Bool = achievements.isUnlocked(name);
      final result:Null<String> = achievements.unlock(name);
      if (!wasUnlocked && result != null) LuaScriptManager.showMessage('Achievement unlocked: ${achievements.get(name)?.name ?? name}', FlxColor.YELLOW);
      return result;
    });
    script.addCallback('getAchievementScore', function(args:Array<Dynamic>):Dynamic
    {
      final name:String = Std.string(args[0]);
      return missing('getAchievementScore', name) ? -1 : achievements.getScore(name);
    });
    script.addCallback('setAchievementScore', function(args:Array<Dynamic>):Dynamic
    {
      final name:String = Std.string(args[0]);
      return missing('setAchievementScore', name) ? -1 : achievements.setScore(name, LuaFunctions.toFloat(args[1]), args[2] != false);
    });
    script.addCallback('addAchievementScore', function(args:Array<Dynamic>):Dynamic
    {
      final name:String = Std.string(args[0]);
      return missing('addAchievementScore', name) ? -1 : achievements.addScore(name, LuaFunctions.toFloat(args[1], 1), args[2] != false);
    });
    script.addCallback('changeDiscordPresence', function(args:Array<Dynamic>):Dynamic
    {
      funkin.modding.psych.PsychBackend.PsychDiscord.changePresence(args[0] == null ? null : Std.string(args[0]), args[1] == null ? null : Std.string(args[1]),
        args[2] == null ? null : Std.string(args[2]), args[3] == true, args[4] == null ? null : LuaFunctions.toFloat(args[4]),
        args[5] == null ? null : Std.string(args[5]));
      return null;
    });
    script.addCallback('changeDiscordClientID', function(args:Array<Dynamic>):Dynamic
    {
      funkin.modding.psych.PsychBackend.PsychDiscord.clientID = args[0] == null ? null : Std.string(args[0]);
      return null;
    });
    script.addCallback('getTranslationPhrase', function(args:Array<Dynamic>):Dynamic
    {
      final values:Null<Array<Dynamic>> = Std.isOfType(args[2], Array) ? args[2] : null;
      return funkin.modding.psych.PsychBackend.PsychLanguage.getPhrase(Std.string(args[0]), args[1] == null ? null : Std.string(args[1]), values);
    });
    script.addCallback('getFileTranslation', args -> funkin.modding.psych.PsychBackend.PsychLanguage.getFileTranslation(Std.string(args[0])));
  }

  public static function register(script:LuaScript, manager:LuaScriptManager):Void
  {
    final game:PlayState = manager.game;

    registerBackend(script);

    script.addCallback('addAnimation', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = LuaFunctions.getObject(manager, Std.string(args[0]));
      if (sprite == null) return false;
      final frames:Array<Int> = LuaFunctions.parseIndices(args[2]);
      sprite.animation.add(Std.string(args[1]), frames, LuaFunctions.toFloat(args[3], 24), args[4] != false);
      sprite.animation.playFirstIfIdle(Std.string(args[1]));
      return true;
    });

    script.addCallback('changePresence', args -> null);
    script.addCallback('setNoteStyle', args -> game.setNoteStyle(Std.string(args[0]), args[1] == null ? 'both' : Std.string(args[1])));
    script.addCallback('getNoteStyle', args -> game.getNoteStyle(args[0] == null ? 'player' : Std.string(args[0])));
    script.addCallback('getNoteStyles', args -> game.listNoteStyles());
    script.addCallback('setNoteSplashAlpha', args -> game.setNoteSplashAlpha(LuaFunctions.toFloat(args[0], 1), args[1] == null ? 'both' : Std.string(args[1])));
    script.addCallback('getNoteSplashAlpha', args -> game.getNoteSplashAlpha(args[0] == null ? 'player' : Std.string(args[0])));
    script.addCallback('noteStyleExists', args -> funkin.data.notestyle.NoteStyleRegistry.instance.hasEntry(Std.string(args[0])));
    script.addCallback('getGlobals', args -> null);
    script.addCallback('getGlobalFromScript', function(args:Array<Dynamic>):Dynamic
    {
      final target:Null<LuaScript> = manager.findScript(Std.string(args[0]));
      return target == null ? null : target.get(Std.string(args[1]));
    });
    script.addCallback('setGlobalFromScript', function(args:Array<Dynamic>):Dynamic
    {
      final target:Null<LuaScript> = manager.findScript(Std.string(args[0]));
      if (target != null) target.set(Std.string(args[1]), args[2]);
      return null;
    });
    script.addCallback('getPropertyAdvanced', function(args:Array<Dynamic>):Dynamic
    {
      final path:String = Std.string(args[0]);
      final dot:Int = path.indexOf('.');
      if (dot < 0) return LuaFunctions.getPath(manager, path);
      final cls:Null<Class<Dynamic>> = LuaFunctions.resolveClass(path.substr(0, dot));
      if (cls == null) return LuaFunctions.getPath(manager, path);
      final emulated:Dynamic = PsychLuaFunctions.emulatedClassProperty(manager, path.substr(0, dot), path.substr(dot + 1));
      if (emulated != PsychLuaFunctions.NOT_FOUND) return emulated;
      return LuaFunctions.getChain(cls, path.substr(dot + 1));
    });
    script.addCallback('setPropertyAdvanced', function(args:Array<Dynamic>):Dynamic
    {
      final path:String = Std.string(args[0]);
      final dot:Int = path.indexOf('.');
      final cls:Null<Class<Dynamic>> = dot < 0 ? null : LuaFunctions.resolveClass(path.substr(0, dot));
      if (cls == null) LuaFunctions.setPath(manager, path, args[1]);
      else
        LuaFunctions.setChain(cls, path.substr(dot + 1), args[1]);
      return null;
    });

    script.addCallback('addCameraScroll', function(args:Array<Dynamic>):Dynamic
    {
      FlxG.camera.scroll.add(LuaFunctions.toFloat(args[0]), LuaFunctions.toFloat(args[1]));
      return null;
    });
    script.addCallback('setCameraScroll', function(args:Array<Dynamic>):Dynamic
    {
      FlxG.camera.scroll.set(LuaFunctions.toFloat(args[0]) - FlxG.width / 2, LuaFunctions.toFloat(args[1]) - FlxG.height / 2);
      return null;
    });
    script.addCallback('getCameraScrollX', _ -> FlxG.camera.scroll.x + FlxG.width / 2);
    script.addCallback('getCameraScrollY', _ -> FlxG.camera.scroll.y + FlxG.height / 2);
    script.addCallback('addCameraFollowPoint', function(args:Array<Dynamic>):Dynamic
    {
      final follow:FlxObject = game.cameraFollowPoint;
      follow.x += LuaFunctions.toFloat(args[0]);
      follow.y += LuaFunctions.toFloat(args[1]);
      return null;
    });
    script.addCallback('setCameraFollowPoint', function(args:Array<Dynamic>):Dynamic
    {
      game.cameraFollowPoint.setPosition(LuaFunctions.toFloat(args[0]), LuaFunctions.toFloat(args[1]));
      return null;
    });
    script.addCallback('getCameraFollowX', _ -> game.cameraFollowPoint.x);
    script.addCallback('getCameraFollowY', _ -> game.cameraFollowPoint.y);

    script.addCallback('addToGroup', function(args:Array<Dynamic>):Dynamic
    {
      final group:Dynamic = LuaFunctions.getPath(manager, Std.string(args[0]));
      final object:Null<FlxBasic> = LuaFunctions.getBasic(manager, Std.string(args[1]));
      if (group == null || object == null || !Reflect.hasField(group, 'members') && !Std.isOfType(group, FlxTypedGroup)) return false;
      final index:Int = Std.int(LuaFunctions.toFloat(args[2], -1));
      try
      {
        if (index < 0) group.add(object);
        else
          group.insert(index, object);
        return true;
      }
      catch (e:Dynamic)
      {
        return false;
      }
    });
    script.addCallback('removeFromGroup', function(args:Array<Dynamic>):Dynamic
    {
      final group:Dynamic = LuaFunctions.getPath(manager, Std.string(args[0]));
      if (group == null) return false;
      final index:Int = Std.int(LuaFunctions.toFloat(args[1], -1));
      var object:Dynamic = args[2] != null ? LuaFunctions.getBasic(manager, Std.string(args[2])) : null;
      try
      {
        if (object == null && index >= 0) object = (group.members : Array<Dynamic>)[index];
        if (object == null) return false;
        group.remove(object, true);
        if (args[3] != false) (object : FlxBasic).destroy();
        return true;
      }
      catch (e:Dynamic)
      {
        return false;
      }
    });
    script.addCallback('updateHitboxFromGroup', function(args:Array<Dynamic>):Dynamic
    {
      final group:Dynamic = LuaFunctions.getPath(manager, Std.string(args[0]));
      try
      {
        final member:Dynamic = (group.members : Array<Dynamic>)[Std.int(LuaFunctions.toFloat(args[1]))];
        if (Std.isOfType(member, FlxSprite)) (member : FlxSprite).updateHitbox();
      }
      catch (e:Dynamic) {}
      return null;
    });

    script.addCallback('noteTweenDirection', function(args:Array<Dynamic>):Dynamic
    {
      manager.callAll('onTweenCompleted', [Std.string(args[0]), '']);
      return false;
    });

    script.addCallback('characterDance', function(args:Array<Dynamic>):Dynamic
    {
      final character:Null<BaseCharacter> = LuaFunctions.getCharacter(game, Std.string(args[0]));
      if (character != null) character.dance(true);
      return null;
    });

    script.addCallback('callScript', function(args:Array<Dynamic>):Dynamic
    {
      final callArgs:Array<Dynamic> = Std.isOfType(args[2], Array) ? args[2] : [];
      final target:Null<LuaScript> = manager.findScript(Std.string(args[0]));
      if (target != null) return target.call(Std.string(args[1]), callArgs);
      final hscript:Null<PsychHScript> = manager.findHScript(Std.string(args[0]));
      return hscript == null ? null : hscript.call(Std.string(args[1]), callArgs);
    });
    script.addCallback('callOnHScript', function(args:Array<Dynamic>):Dynamic
    {
      return manager.callHScriptOnly(Std.string(args[0]), Std.isOfType(args[1], Array) ? args[1] : []);
    });
    script.addCallback('setOnHScript', function(args:Array<Dynamic>):Dynamic
    {
      for (hscript in manager.hscripts) hscript.set(Std.string(args[0]), args[1]);
      return null;
    });
    script.addCallback('addHScript', args -> manager.addHScriptFile(Std.string(args[0])));
    script.addCallback('removeHScript', args -> manager.removeHScriptFile(Std.string(args[0])));

    script.addCallback('getColorFromName', args -> colorFrom(args[0]));
    script.addCallback('getColorFromString', args -> colorFrom(args[0]));
    script.addCallback('FlxColor', args -> colorFrom(args[0]));
    script.addCallback('getPixelColor', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = LuaFunctions.getObject(manager, Std.string(args[0]));
      if (sprite == null) return 0;
      try
      {
        sprite.updateFramePixels();
        return sprite.framePixels.getPixel32(Std.int(LuaFunctions.toFloat(args[1])), Std.int(LuaFunctions.toFloat(args[2])));
      }
      catch (e:Dynamic)
      {
        return 0;
      }
    });

    script.addCallback('getTextFont', args -> textOf(manager, args[0])?.font ?? '');
    script.addCallback('getTextSize', args -> textOf(manager, args[0])?.size ?? 0);
    script.addCallback('getTextWidth', args -> textOf(manager, args[0])?.fieldWidth ?? 0.0);
    script.addCallback('setTextAutoSize', function(args:Array<Dynamic>):Dynamic
    {
      final text:Null<FlxText> = textOf(manager, args[0]);
      if (text != null) text.autoSize = args[1] == true;
      return text != null;
    });
    script.addCallback('setTextHeight', function(args:Array<Dynamic>):Dynamic
    {
      final text:Null<FlxText> = textOf(manager, args[0]);
      if (text != null) text.fieldHeight = LuaFunctions.toFloat(args[1]);
      return text != null;
    });

    script.addCallback('getSoundPitch', args -> PsychLuaFunctions.soundOf(manager, args[0])?.pitch ?? 1.0);
    script.addCallback('setSoundPitch', function(args:Array<Dynamic>):Dynamic
    {
      final sound = PsychLuaFunctions.soundOf(manager, args[0]);
      if (sound != null) sound.pitch = LuaFunctions.toFloat(args[1], 1);
      return null;
    });
    script.addCallback('soundFadeCancel', function(args:Array<Dynamic>):Dynamic
    {
      final sound = PsychLuaFunctions.soundOf(manager, args[0]);
      if (sound != null && sound.fadeTween != null) sound.fadeTween.cancel();
      return null;
    });

    script.addCallback('setTimeBarColors', function(args:Array<Dynamic>):Dynamic
    {
      final bar = manager.psychHud?.timeBar;
      if (bar == null) return false;
      bar.setColors(args[0] == null || args[0] == '' ? null : LuaFunctions.parseColor(args[0], FlxColor.WHITE),
        args[1] == null || args[1] == '' ? null : LuaFunctions.parseColor(args[1], FlxColor.BLACK));
      return true;
    });
    script.addCallback('updateScoreText', function(_):Dynamic
    {
      game.updateScoreText();
      return null;
    });

    script.addCallback('startVideo', function(args:Array<Dynamic>):Dynamic
    {
      final name:String = Std.string(args[0]);
      final path = funkin.assets.Paths.videos(name);
      #if FEATURE_VIDEO_PLAYBACK
      if (path.exists())
      {
        funkin.modding.compat.VideoCutscene.play(path, args[2] == true ? MIDSONG : STARTING);
        return true;
      }
      #end
      LuaScriptManager.showMessage('Video not found: $name', FlxColor.RED);
      if (args[2] != true && game.startingSong && !game.isInCountdown) game.startCountdown();
      return false;
    });
    script.addCallback('setVideoVolume', function(args:Array<Dynamic>):Dynamic
    {
      funkin.modding.compat.VideoCutscene.setVolume(LuaFunctions.toFloat(args[0], 1));
      return null;
    });
    script.addCallback('getVideoVolume', _ -> funkin.modding.compat.VideoCutscene.getVolume());
    script.addCallback('fadeVideoVolume', function(args:Array<Dynamic>):Dynamic
    {
      funkin.modding.compat.VideoCutscene.fadeVolume(LuaFunctions.toFloat(args[0], 0), LuaFunctions.toFloat(args[1], 1));
      return null;
    });
    script.addCallback('setVideoMuted', function(args:Array<Dynamic>):Dynamic
    {
      funkin.modding.compat.VideoCutscene.setMuted(args[0] != false);
      return null;
    });
    script.addCallback('getVideoTime', _ -> funkin.modding.compat.VideoCutscene.getTime());
    script.addCallback('getVideoLength', _ -> funkin.modding.compat.VideoCutscene.getLength());
    script.addCallback('getVideoRemaining', _ -> funkin.modding.compat.VideoCutscene.getRemaining());
    script.addCallback('getVideoTimeString', args -> funkin.modding.compat.VideoCutscene.getTimeString(args[0] == true));
    script.addCallback('isVideoPlaying', _ -> funkin.modding.compat.VideoCutscene.isPlaying());
    script.addCallback('startDialogue', function(args:Array<Dynamic>):Dynamic
    {
      LuaScriptManager.showMessage('Psych dialogue files are not supported yet, skipping ${Std.string(args[0])}.', FlxColor.YELLOW);
      if (game.startingSong && !game.isInCountdown) game.startCountdown();
      else
        manager.callAll('onNextDialogue', [0]);
      return null;
    });
    script.addCallback('loadSong', function(args:Array<Dynamic>):Dynamic
    {
      final name:Null<String> = args[0] == null ? null : Std.string(args[0]);
      if (name == null || name.length == 0 || name == game.currentSong?.id)
      {
        game.needsReset = true;
        return null;
      }
      final song = funkin.data.song.SongRegistry.instance.fetchEntry(funkin.modding.psych.PsychDataConverter.formatSongPath(name));
      if (song == null)
      {
        LuaScriptManager.showMessage('Song not found: $name', FlxColor.RED);
        return null;
      }
      final difficulties:Array<String> = song.listDifficulties(null, song.variations);
      final index:Int = Std.int(LuaFunctions.toFloat(args[1], -1));
      final difficulty:String = index >= 0 && index < difficulties.length ? difficulties[index] : game.currentDifficulty;
      funkin.ui.transition.Transition.openPlayState({
        targetSong: song,
        targetDifficulty: difficulty,
        targetVariation: song.getFirstValidVariation(difficulty, null, song.variations)
      }, {transition: LoadingScreen(None, Fade(South)), shouldStopMusic: true}, false);
      return null;
    });

    script.addCallback('initSaveData', function(args:Array<Dynamic>):Dynamic
    {
      final name:String = Std.string(args[0]);
      if (saves.exists(name)) return null;
      final save:FlxSave = new FlxSave();
      save.bind(name, args[1] == null ? 'psychenginemods' : Std.string(args[1]));
      saves.set(name, save);
      return null;
    });
    script.addCallback('flushSaveData', function(args:Array<Dynamic>):Dynamic
    {
      saves.get(Std.string(args[0]))?.flush();
      return null;
    });
    script.addCallback('getDataFromSave', function(args:Array<Dynamic>):Dynamic
    {
      final save:Null<FlxSave> = saves.get(Std.string(args[0]));
      if (save == null || save.data == null) return args[2];
      final field:String = Std.string(args[1]);
      return Reflect.hasField(save.data, field) ? Reflect.field(save.data, field) : args[2];
    });
    script.addCallback('setDataFromSave', function(args:Array<Dynamic>):Dynamic
    {
      final save:Null<FlxSave> = saves.get(Std.string(args[0]));
      if (save != null && save.data != null) Reflect.setField(save.data, Std.string(args[1]), args[2]);
      return null;
    });
    script.addCallback('eraseSaveData', function(args:Array<Dynamic>):Dynamic
    {
      final save:Null<FlxSave> = saves.get(Std.string(args[0]));
      if (save != null) save.erase();
      saves.remove(Std.string(args[0]));
      return null;
    });

    script.addCallback('directoryFileList', function(args:Array<Dynamic>):Dynamic
    {
      var folder:String = Std.string(args[0]).replace('\\', '/');
      while (folder.endsWith('/')) folder = folder.substr(0, folder.length - 1);
      final prefix:String = 'assets/' + (folder.startsWith('assets/') ? folder.substr(7) : folder) + '/';
      final result:Array<String> = [];
      for (path in openfl.utils.Assets.list())
      {
        if (!path.startsWith(prefix)) continue;
        final rest:String = path.substr(prefix.length);
        final name:String = rest.indexOf('/') >= 0 ? rest.substr(0, rest.indexOf('/')) : rest;
        if (name.length > 0 && !result.contains(name)) result.push(name);
      }
      result.sort(Reflect.compare);
      return result;
    });
    script.addCallback('saveFile', function(args:Array<Dynamic>):Dynamic
    {
      #if sys
      final target:Null<String> = sandboxPath(Std.string(args[0]), args[2] == true);
      if (target == null) return false;
      try
      {
        sys.FileSystem.createDirectory(haxe.io.Path.directory(target));
        sys.io.File.saveContent(target, Std.string(args[1]));
        return true;
      }
      catch (e:Dynamic) {}
      #end
      return false;
    });
    script.addCallback('deleteFile', function(args:Array<Dynamic>):Dynamic
    {
      #if sys
      final target:Null<String> = sandboxPath(Std.string(args[0]), args[2] == true);
      if (target == null) return false;
      try
      {
        if (sys.FileSystem.exists(target) && !sys.FileSystem.isDirectory(target))
        {
          sys.FileSystem.deleteFile(target);
          return true;
        }
      }
      catch (e:Dynamic) {}
      #end
      return false;
    });

    script.addCallback('createInstance', function(args:Array<Dynamic>):Dynamic
    {
      final name:String = Std.string(args[0]);
      final cls:Null<Class<Dynamic>> = LuaFunctions.resolveClass(Std.string(args[1]));
      if (cls == null)
      {
        LuaScriptManager.showMessage('createInstance: class ${args[1]} not found.', FlxColor.RED);
        return false;
      }
      try
      {
        final callArgs:Array<Dynamic> = Std.isOfType(args[2], Array) ? PsychLuaFunctions.resolveInstances(manager, args[2]) : [];
        final instance:Dynamic = Type.createInstance(cls, callArgs);
        MultiSlice.setGlobal('lua:$name', instance);
        if (Std.isOfType(instance, FunkinSprite)) manager.sprites.set(name, instance);
        return true;
      }
      catch (e:Dynamic)
      {
        LuaScriptManager.showMessage('createInstance: $e', FlxColor.RED);
        return false;
      }
    });
    script.addCallback('addInstance', function(args:Array<Dynamic>):Dynamic
    {
      final object:Dynamic = MultiSlice.getGlobal('lua:${Std.string(args[0])}', null) ?? LuaFunctions.getPath(manager, Std.string(args[0]));
      if (!Std.isOfType(object, FlxBasic)) return false;
      if (Std.isOfType(object, FunkinSprite)) LuaFunctions.addToGame(game, object, args[1] == true);
      else
        game.add(object);
      return true;
    });

    script.addCallback('gamepadPressed', args -> gamepadCheck(args[0], args[1], PRESSED));
    script.addCallback('gamepadJustPressed', args -> gamepadCheck(args[0], args[1], JUST_PRESSED));
    script.addCallback('gamepadReleased', args -> gamepadCheck(args[0], args[1], JUST_RELEASED));
    script.addCallback('anyGamepadPressed', args -> FlxG.gamepads.anyPressed(FlxGamepadInputID.fromString(Std.string(args[0]))));
    script.addCallback('anyGamepadJustPressed', args -> FlxG.gamepads.anyJustPressed(FlxGamepadInputID.fromString(Std.string(args[0]))));
    script.addCallback('anyGamepadReleased', args -> FlxG.gamepads.anyJustReleased(FlxGamepadInputID.fromString(Std.string(args[0]))));
    script.addCallback('gamepadAnalogX', function(args:Array<Dynamic>):Dynamic
    {
      final pad:Null<FlxGamepad> = FlxG.gamepads.getByID(Std.int(LuaFunctions.toFloat(args[0])));
      if (pad == null) return 0.0;
      return pad.getXAxis(args[1] == false ? RIGHT_ANALOG_STICK : LEFT_ANALOG_STICK);
    });
    script.addCallback('gamepadAnalogY', function(args:Array<Dynamic>):Dynamic
    {
      final pad:Null<FlxGamepad> = FlxG.gamepads.getByID(Std.int(LuaFunctions.toFloat(args[0])));
      if (pad == null) return 0.0;
      return pad.getYAxis(args[1] == false ? RIGHT_ANALOG_STICK : LEFT_ANALOG_STICK);
    });

    script.addCallback('loadMultipleFrames', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = LuaFunctions.getObject(manager, Std.string(args[0]));
      final images:Array<Dynamic> = Std.isOfType(args[1], Array) ? args[1] : [];
      if (sprite == null || images.length == 0) return false;
      try
      {
        final frames = funkin.Paths.getSparrowAtlas(Std.string(images[0]));
        for (i in 1...images.length)
        {
          final extra = funkin.Paths.getSparrowAtlas(Std.string(images[i]));
          if (extra != null) for (frame in extra.frames) frames.pushFrame(frame);
        }
        sprite.frames = frames;
        return true;
      }
      catch (e:Dynamic)
      {
        return false;
      }
    });

    script.addCallback('getShaderInt', args -> shaderCall(manager, args[0], shader -> shader.getInt(Std.string(args[1]))));
    script.addCallback('getShaderBool', args -> shaderCall(manager, args[0], shader -> shader.getBool(Std.string(args[1]))));
    script.addCallback('getShaderFloatArray', args -> shaderCall(manager, args[0], shader -> shader.getFloatArray(Std.string(args[1]))));
    script.addCallback('getShaderIntArray', args -> shaderCall(manager, args[0], shader -> shader.getIntArray(Std.string(args[1]))));
    script.addCallback('getShaderBoolArray', args -> shaderCall(manager, args[0], shader -> shader.getBoolArray(Std.string(args[1]))));
    script.addCallback('setShaderIntArray', args -> shaderCall(manager, args[0], shader ->
    {
      shader.setIntArray(Std.string(args[1]), [for (value in (args[2] : Array<Dynamic>)) Std.int(LuaFunctions.toFloat(value))]);
      return true;
    }));
    script.addCallback('setShaderBoolArray', args -> shaderCall(manager, args[0], shader ->
    {
      shader.setBoolArray(Std.string(args[1]), [for (value in (args[2] : Array<Dynamic>)) value == true]);
      return true;
    }));
    script.addCallback('setShaderSampler2D', args -> shaderCall(manager, args[0], shader ->
    {
      final path:String = 'assets/images/${Std.string(args[2])}.png';
      if (!openfl.utils.Assets.exists(path)) return false;
      shader.setBitmapData(Std.string(args[1]), openfl.utils.Assets.getBitmapData(path));
      return true;
    }));

    script.addCallback('openCustomSubstate', function(args:Array<Dynamic>):Dynamic
    {
      PsychCustomSubstate.open(manager, Std.string(args[0]), args[1] == true);
      return null;
    });
    script.addCallback('closeCustomSubstate', _ -> PsychCustomSubstate.closeCurrent());
    script.addCallback('insertToCustomSubstate', function(args:Array<Dynamic>):Dynamic
    {
      final object:Null<FlxBasic> = LuaFunctions.getBasic(manager, Std.string(args[0]));
      return object != null && PsychCustomSubstate.insertObject(Std.int(LuaFunctions.toFloat(args[1], -1)), object);
    });

    script.addCallback('makeFlxAnimateSprite', function(args:Array<Dynamic>):Dynamic
    {
      final tag:String = Std.string(args[0]);
      final sprite:FunkinSprite = new FunkinSprite(LuaFunctions.toFloat(args[1]), LuaFunctions.toFloat(args[2]));
      if (args[3] != null) loadAtlas(sprite, Std.string(args[3]));
      LuaFunctions.replaceSprite(manager, tag, sprite);
      return true;
    });
    script.addCallback('loadAnimateAtlas', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = LuaFunctions.getObject(manager, Std.string(args[0]));
      if (!Std.isOfType(sprite, FunkinSprite)) return false;
      return loadAtlas(cast sprite, Std.string(args[1]));
    });
    script.addCallback('addAnimationBySymbol', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = LuaFunctions.getObject(manager, Std.string(args[0]));
      if (sprite == null) return false;
      try
      {
        final anim:Dynamic = Reflect.getProperty(sprite, 'anim');
        anim.addBySymbol(Std.string(args[1]), Std.string(args[2]), LuaFunctions.toFloat(args[3], 24), args[4] == true);
        return true;
      }
      catch (e:Dynamic)
      {
        return false;
      }
    });
    script.addCallback('addAnimationBySymbolIndices', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = LuaFunctions.getObject(manager, Std.string(args[0]));
      if (sprite == null) return false;
      try
      {
        final anim:Dynamic = Reflect.getProperty(sprite, 'anim');
        anim.addBySymbolIndices(Std.string(args[1]), Std.string(args[2]), LuaFunctions.parseIndices(args[3]), LuaFunctions.toFloat(args[4], 24),
          args[5] == true);
        return true;
      }
      catch (e:Dynamic)
      {
        return false;
      }
    });
  }

  static function loadAtlas(sprite:FunkinSprite, folder:String):Bool
  {
    try
    {
      sprite.loadTextureAtlas(folder);
      return true;
    }
    catch (e:Dynamic)
    {
      LuaScriptManager.showMessage('Could not load the atlas $folder: $e', FlxColor.RED);
      return false;
    }
  }

  static function colorFrom(value:Dynamic):Int
  {
    if (value == null) return FlxColor.WHITE;
    if (Std.isOfType(value, Int)) return value;
    var text:String = Std.string(value).trim();
    if (text.startsWith('0x') && text.length == 8) text = '0xFF' + text.substr(2);
    final parsed:Null<FlxColor> = FlxColor.fromString(text);
    if (parsed != null) return parsed;
    final hex:Null<FlxColor> = FlxColor.fromString('#' + text);
    return hex ?? FlxColor.WHITE;
  }

  static function textOf(manager:LuaScriptManager, tag:Dynamic):Null<FlxText>
  {
    final name:String = Std.string(tag);
    final text:Null<FlxText> = manager.texts.get(name);
    if (text != null) return text;
    final found:Dynamic = LuaFunctions.getPath(manager, name);
    return Std.isOfType(found, FlxText) ? found : null;
  }

  static function gamepadCheck(id:Dynamic, name:Dynamic, status:flixel.input.FlxInput.FlxInputState):Bool
  {
    final pad:Null<FlxGamepad> = FlxG.gamepads.getByID(Std.int(LuaFunctions.toFloat(id)));
    if (pad == null) return false;
    return pad.checkStatus(FlxGamepadInputID.fromString(Std.string(name)), status);
  }

  static function shaderCall(manager:LuaScriptManager, target:Dynamic, action:FlxRuntimeShader->Dynamic):Dynamic
  {
    final shader:Null<FlxRuntimeShader> = LuaFunctions.findShader(manager, target);
    if (shader == null) return null;
    try
    {
      return action(shader);
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  #if sys
  static function sandboxPath(path:String, absolute:Bool):Null<String>
  {
    if (absolute) return null;
    final parts:Array<String> = [];
    for (part in path.replace('\\', '/').split('/'))
    {
      if (part.length == 0 || part == '.') continue;
      if (part == '..' || part.indexOf(':') >= 0) return null;
      parts.push(part);
    }
    if (parts.length == 0) return null;
    if (parts[0] == 'mods') parts.shift();
    if (parts.length == 0 || parts[0].startsWith('.')) return null;
    final full:String = haxe.io.Path.join([funkin.modding.PolymodHandler.MOD_FOLDER].concat(parts));
    if (funkin.modding.archive.ArchiveMods.resolve(full) != null) return null;
    return full;
  }
  #end
}

@:access(funkin.play.PlayState)
class PsychCustomSubstate extends funkin.ui.MusicBeatSubState
{
  public static var instance(default, null):Null<PsychCustomSubstate> = null;

  public static function open(manager:LuaScriptManager, name:String, pauseGame:Bool):Void
  {
    final game:PlayState = manager.game;
    if (instance != null) closeCurrent();
    if (pauseGame)
    {
      game.persistentUpdate = false;
      game.persistentDraw = true;
      FlxG.sound.music?.pause();
      game.vocals?.pause();
    }
    final substate:PsychCustomSubstate = new PsychCustomSubstate(manager, name, pauseGame);
    instance = substate;
    game.openSubState(substate);
  }

  public static function closeCurrent():Bool
  {
    final current:Null<PsychCustomSubstate> = instance;
    if (current == null) return false;
    current.close();
    return true;
  }

  public static function insertObject(position:Int, object:FlxBasic):Bool
  {
    final current:Null<PsychCustomSubstate> = instance;
    if (current == null) return false;
    if (position < 0) current.add(object);
    else
      current.insert(position, object);
    return true;
  }

  final manager:LuaScriptManager;

  final name:String;

  final pauseGame:Bool;

  public function new(manager:LuaScriptManager, name:String, pauseGame:Bool)
  {
    super();
    this.manager = manager;
    this.name = name;
    this.pauseGame = pauseGame;
  }

  override public function create():Void
  {
    super.create();
    cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];
    manager.callAll('onCustomSubstateCreate', [name]);
    manager.callAll('onCustomSubstateCreatePost', [name]);
  }

  override public function update(elapsed:Float):Void
  {
    manager.callAll('onCustomSubstateUpdate', [name, elapsed]);
    super.update(elapsed);
    manager.callAll('onCustomSubstateUpdatePost', [name, elapsed]);
  }

  override public function destroy():Void
  {
    manager.callAll('onCustomSubstateDestroy', [name]);
    if (instance == this) instance = null;
    if (pauseGame)
    {
      final game:PlayState = manager.game;
      game.persistentUpdate = true;
      if (!game.startingSong)
      {
        FlxG.sound.music?.resume();
        game.vocals?.resume();
      }
    }
    super.destroy();
  }
}
#end
