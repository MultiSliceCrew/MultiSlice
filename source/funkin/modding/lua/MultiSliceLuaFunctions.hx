package funkin.modding.lua;

#if FEATURE_LUA
import extension.language.Language;
import extension.language.Text;
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import funkin.modding.core.CppiaScripts;
import funkin.play.PlayState;
import funkin.modding.lua.LuaScript.LuaCallback;

@:access(funkin.modding.lua.LuaFunctions)
class MultiSliceLuaFunctions
{
  static function registerAnalog(script:LuaScript):Void
  {
    final pad = (value:Dynamic) -> value == null ? null : FlxG.gamepads.getByID(Std.int(LuaFunctions.toFloat(value)));
    script.addCallback('getStick', function(args:Array<Dynamic>):Dynamic
    {
      final value = funkin.input.gamepad.GamepadAnalog.stick(args[0] != false && args[0] != 'right', pad(args[1]));
      return [value.x, value.y];
    });
    script.addCallback('getStickStrength', args -> funkin.input.gamepad.GamepadAnalog.strength(args[0] != false && args[0] != 'right', pad(args[1])));
    script.addCallback('getStickAngle', function(args:Array<Dynamic>):Dynamic
    {
      final value:Float = funkin.input.gamepad.GamepadAnalog.angle(args[0] != false && args[0] != 'right', pad(args[1]));
      return Math.isNaN(value) ? -1 : value;
    });
    script.addCallback('getTrigger', args -> funkin.input.gamepad.GamepadAnalog.trigger(args[0] != false && args[0] != 'right', pad(args[1])));
  }

  static function tween(script:LuaScript, manager:LuaScriptManager, args:Array<Dynamic>, target:Dynamic, values:Dynamic, duration:Float, ease:Dynamic):Bool
  {
    final path:String = Std.string(args[1]);
    return PsychApi.startTween(script, manager, args[0], path, target, values, duration,
      PsychApi.easeSettings(ease, () -> manager.callAll('onTweenCompleted', [Std.string(args[0]), path]))) != null;
  }

  public static function register(script:LuaScript, manager:LuaScriptManager):Void
  {
    final game:PlayState = manager.game;

    registerLanguage(script);
    registerAnalog(script);
    registerMath(script);
    registerStrings(script);
    registerData(script);
    registerCompiled(script);
    registerDevice(script);
    registerAudioEffects(script, manager);
    registerModData(script);
    registerQuality(script, manager);
    registerEffects(script, manager, game);
    registerGame(script, manager, game);
    registerCallbacks(script, manager);
  }

  static function registerAudioEffects(script:LuaScript, manager:LuaScriptManager):Void
  {
    script.addCallback('addAudioEffect', function(args:Array<Dynamic>):Dynamic
    {
      return funkin.audio.effects.AudioEffects.add(Std.string(args[0]), args[1] ?? 'music', Std.string(args[2] ?? 'lowpass'), args[3], manager.sounds);
    });
    script.addCallback('setAudioEffect', args -> funkin.audio.effects.AudioEffects.set(Std.string(args[0]), Std.string(args[1]), args[2]));
    script.addCallback('getAudioEffect', args -> funkin.audio.effects.AudioEffects.getValue(Std.string(args[0]), Std.string(args[1])));
    script.addCallback('tweenAudioEffect', function(args:Array<Dynamic>):Dynamic
    {
      final tag:String = Std.string(args[0]);
      final name:String = Std.string(args[1]);
      final current:Dynamic = funkin.audio.effects.AudioEffects.getValue(tag, name);
      final from:Float = current == null ? 0 : LuaFunctions.toFloat(current, 0);
      final to:Float = LuaFunctions.toFloat(args[2], from);
      final ease:Float->Float = LuaFunctions.getEase(args[4]);
      FlxTween.num(from, to, LuaFunctions.toFloat(args[3], 1), {ease: ease}, value -> funkin.audio.effects.AudioEffects.set(tag, name, value));
      return null;
    });
    script.addCallback('setAudioEffectEnabled', args -> funkin.audio.effects.AudioEffects.setEnabled(Std.string(args[0]), args[1] != false));
    script.addCallback('removeAudioEffect', args -> funkin.audio.effects.AudioEffects.remove(Std.string(args[0])));
    script.addCallback('clearAudioEffects', function(args:Array<Dynamic>):Dynamic
    {
      funkin.audio.effects.AudioEffects.clear(args[0], manager.sounds);
      return null;
    });
    script.addCallback('playGameplayVideo', function(args:Array<Dynamic>):Dynamic
    {
      final path:String = Std.string(args[1]);
      final ext:Null<String> = new haxe.io.Path(path).ext;
      final options:Dynamic = args[2] ?? {};
      final chroma:Null<Dynamic> = Reflect.field(options, 'chromaKey');
      final video = funkin.graphics.video.VideoManager.play(Std.string(args[0]),
        funkin.assets.Paths.video(ext == null ? path : haxe.io.Path.withoutExtension(path), ext ?? Constants.EXT_VIDEO, false), {
          layer: Reflect.field(options, 'layer') ?? 'stage',
          x: Reflect.field(options, 'x'),
          y: Reflect.field(options, 'y'),
          scale: Reflect.field(options, 'scale'),
          alpha: Reflect.field(options, 'alpha'),
          zIndex: Reflect.field(options, 'zIndex'),
          loop: Reflect.field(options, 'loop') == true,
          muted: Reflect.field(options, 'muted') == true,
          syncToSong: Reflect.field(options, 'syncToSong') == true,
          chromaKey: chroma == null ? null : flixel.util.FlxColor.fromString(Std.string(chroma))
        });
      return video != null;
    });
    script.addCallback('stopGameplayVideo', function(args:Array<Dynamic>):Dynamic
    {
      funkin.graphics.video.VideoManager.stop(Std.string(args[0]));
      return null;
    });
    script.addCallback('pauseGameplayVideo', function(args:Array<Dynamic>):Dynamic
    {
      funkin.graphics.video.VideoManager.get(Std.string(args[0]))?.pausePlayback();
      return null;
    });
    script.addCallback('resumeGameplayVideo', function(args:Array<Dynamic>):Dynamic
    {
      funkin.graphics.video.VideoManager.get(Std.string(args[0]))?.resumePlayback();
      return null;
    });
    script.addCallback('seekGameplayVideo', function(args:Array<Dynamic>):Dynamic
    {
      funkin.graphics.video.VideoManager.get(Std.string(args[0]))?.seekVideo(LuaFunctions.toFloat(args[1], 0));
      return null;
    });
    script.addCallback('setGameplayVideoVolume', function(args:Array<Dynamic>):Dynamic
    {
      funkin.graphics.video.VideoManager.get(Std.string(args[0]))?.setVideoVolume(LuaFunctions.toFloat(args[1], 1));
      return null;
    });
    script.addCallback('gameplayVideoPlaying', args -> funkin.graphics.video.VideoManager.get(Std.string(args[0]))?.isVideoPlaying() ?? false);
    script.addCallback('gameplayVideoLength', args -> funkin.graphics.video.VideoManager.get(Std.string(args[0]))?.getVideoLength() ?? 0);
    script.addCallback('gamepadRumble', args -> funkin.input.gamepad.GamepadSupport.rumble(Std.string(args[0] ?? 'tap'), args[1] == null ? 1 : Std.parseFloat(Std.string(args[1])), args[2] == true));
    script.addCallback('gamepadRumbleBeats', args -> funkin.input.gamepad.GamepadSupport.beats(Std.parseFloat(Std.string(args[0] ?? 120)), Std.parseInt(Std.string(args[1] ?? 4)) ?? 4));
    script.addCallback('gamepadStopRumble', args -> {
      funkin.input.gamepad.GamepadSupport.stopRumble();
      return null;
    });
    script.addCallback('gamepadConnected', args -> funkin.input.gamepad.GamepadSupport.current != null);
    script.addCallback('usingGamepad', args -> funkin.input.gamepad.GamepadSupport.usingGamepad);
    script.addCallback('gamepadStyle', args -> funkin.input.gamepad.GamepadSupport.promptStyle());
    script.addCallback('gamepadButtonName', function(args:Array<Dynamic>):Dynamic
    {
      final control:Null<funkin.input.Controls.Control> = try Type.createEnum(funkin.input.Controls.Control, Std.string(args[0]).toUpperCase()) catch (_:Dynamic) null;
      return control == null ? '' : funkin.input.gamepad.GamepadSupport.buttonName(control);
    });
    script.addCallback('videoExists', function(args:Array<Dynamic>):Dynamic
    {
      final path:String = Std.string(args[0]);
      final ext:Null<String> = new haxe.io.Path(path).ext;
      return funkin.graphics.video.Videos.resolve(funkin.assets.Paths.video(ext == null ? path : haxe.io.Path.withoutExtension(path), ext ?? Constants.EXT_VIDEO, false)) != null;
    });
    script.addCallback('gameplayVideoTime', args -> funkin.graphics.video.VideoManager.get(Std.string(args[0]))?.getVideoTime() ?? 0);
    script.addCallback('videoOnSprite', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<flixel.FlxSprite> = @:privateAccess LuaFunctions.getObject(manager, Std.string(args[0]));
      if (sprite == null) return false;
      final path:String = Std.string(args[1]);
      final ext:Null<String> = new haxe.io.Path(path).ext;
      final options:Dynamic = args[2] ?? {};
      return funkin.graphics.video.VideoTexture.attach(sprite,
        funkin.assets.Paths.video(ext == null ? path : haxe.io.Path.withoutExtension(path), ext ?? Constants.EXT_VIDEO, false), {
          loop: Reflect.field(options, 'loop') != false,
          muted: Reflect.field(options, 'muted') == true,
          keepSize: Reflect.field(options, 'keepSize') == true,
          syncToSong: Reflect.field(options, 'syncToSong') == true
        }) != null;
    });
    script.addCallback('audioEffectExists', args -> funkin.audio.effects.AudioEffects.exists(Std.string(args[0])));
    script.addCallback('getAudioEffectTypes', _ -> funkin.audio.effects.AudioEffects.TYPES.copy());
    script.addCallback('getAudioEffectFields', args -> funkin.audio.effects.AudioEffects.fields(Std.string(args[0])));
    script.addCallback('playPlaylist', function(args:Array<Dynamic>):Dynamic
    {
      final tag:String = Std.string(args[0]);
      final tracks:Array<String> = [];
      if (args[1] is Array) for (track in (args[1] : Array<Dynamic>))
        tracks.push(Std.string(track));
      else if (args[1] != null) tracks.push(Std.string(args[1]));
      final options:Dynamic = args[2] ?? {};
      return funkin.audio.music.MusicPlaylists.play(tag, tracks, {
        crossfade: LuaFunctions.toFloat(Reflect.field(options, 'crossfade'), 0) * 1000,
        shuffle: Reflect.field(options, 'shuffle') == true,
        repeat: Reflect.field(options, 'loop') == false ? 'none' : Std.string(Reflect.field(options, 'repeat') ?? 'all'),
        volume: LuaFunctions.toFloat(Reflect.field(options, 'volume'), 1),
        pauseMusic: Reflect.field(options, 'pauseMusic') == true
      }, (index, track) -> manager.callAll('onPlaylistTrack', [tag, index + 1, track]), () -> manager.callAll('onPlaylistFinished', [tag]));
    });
    script.addCallback('playlistNext', args -> funkin.audio.music.MusicPlaylists.next(Std.string(args[0])));
    script.addCallback('playlistPrevious', args -> funkin.audio.music.MusicPlaylists.previous(Std.string(args[0])));
    script.addCallback('pausePlaylist', function(args:Array<Dynamic>):Dynamic
    {
      funkin.audio.music.MusicPlaylists.pause(Std.string(args[0]));
      return null;
    });
    script.addCallback('resumePlaylist', function(args:Array<Dynamic>):Dynamic
    {
      funkin.audio.music.MusicPlaylists.resume(Std.string(args[0]));
      return null;
    });
    script.addCallback('setPlaylistVolume', function(args:Array<Dynamic>):Dynamic
    {
      funkin.audio.music.MusicPlaylists.setVolume(Std.string(args[0]), LuaFunctions.toFloat(args[1], 1));
      return null;
    });
    script.addCallback('stopPlaylist', args -> funkin.audio.music.MusicPlaylists.stop(Std.string(args[0]), LuaFunctions.toFloat(args[1], 0) * 1000));
    script.addCallback('getPlaylistTrack', args -> funkin.audio.music.MusicPlaylists.getTrack(Std.string(args[0])));
    script.addCallback('getPlaylistTime', args -> funkin.audio.music.MusicPlaylists.getTime(Std.string(args[0])));
    script.addCallback('isPlaylistPlaying', args -> funkin.audio.music.MusicPlaylists.isPlaying(Std.string(args[0])));
    script.addCallback('getAudioLevel', args -> funkin.audio.effects.AudioEffects.getLevel(Std.string(args[0]), args[1] == true));
    script.addCallback('getAudioGainReduction', args -> funkin.audio.effects.AudioEffects.getGainReduction(Std.string(args[0])));
    script.addCallback('syncAudioEffect', args -> {
      final bpm:Float = args[1] == null ? funkin.Conductor.instance.bpm : Std.parseFloat(Std.string(args[1]));
      return funkin.audio.effects.AudioEffects.syncToBpm(Std.string(args[0]), bpm, args[2] == null ? 1 : Std.parseFloat(Std.string(args[2])));
    });
  }

  static function registerLanguage(script:LuaScript):Void
  {
    script.addCallback('getLanguage', args -> (Language.current : String));
    script.addCallback('getLanguageName', args -> Language.nativeName());
    script.addCallback('getLanguages', args -> [for (option in Translations.LANGUAGES) option.code]);
    script.addCallback('setLanguage', function(args:Array<Dynamic>):Dynamic
    {
      final code:String = Std.string(args[0]);
      if (!Language.supports(code)) return false;
      Preferences.language = code;
      return true;
    });
    script.addCallback('translate', function(args:Array<Dynamic>):Dynamic
    {
      return Language.get(Std.string(args[0]), args[1], args[2] == null ? null : Std.string(args[2]));
    });
    script.addCallback('translatePlural', function(args:Array<Dynamic>):Dynamic
    {
      return Language.plural(Std.string(args[0]), LuaFunctions.toFloat(args[1]), args[2], args[3] == null ? null : Std.string(args[3]));
    });
    script.addCallback('hasTranslation', args -> Language.has(Std.string(args[0])));
    script.addCallback('addTranslations', function(args:Array<Dynamic>):Dynamic
    {
      final locale:String = args[0] == null ? (Language.current : String) : Std.string(args[0]);
      final values:Dynamic = args[1];
      if (values == null) return false;
      final dictionary = Language.dictionary(locale, true);
      for (field in Reflect.fields(values))
        dictionary.set(field, Std.string(Reflect.field(values, field)));
      Language.set(Language.current);
      return true;
    });
    script.addCallback('formatNumber', function(args:Array<Dynamic>):Dynamic
    {
      return Language.formatNumber(LuaFunctions.toFloat(args[0]), args[1] == null ? -1 : Std.int(LuaFunctions.toFloat(args[1])));
    });
    script.addCallback('formatPercent', function(args:Array<Dynamic>):Dynamic
    {
      return Language.formatPercent(LuaFunctions.toFloat(args[0]), args[1] == null ? 0 : Std.int(LuaFunctions.toFloat(args[1])));
    });
    script.addCallback('removeAccents', args -> Text.fold(args[0] == null ? '' : Std.string(args[0])));
  }

  static var qualityHooked:Bool = false;

  static function registerQuality(script:LuaScript, manager:LuaScriptManager):Void
  {
    script.addCallback('startAdaptiveQuality', function(args:Array<Dynamic>):Dynamic
    {
      if (!qualityHooked)
      {
        qualityHooked = true;
        FlxG.signals.preStateSwitch.add(() ->
        {
          lime.addons.AdaptiveQuality.stop();
          lime.addons.AdaptiveQuality.onChange = null;
        });
      }
      lime.addons.AdaptiveQuality.onChange = (level, previous) -> manager.callAll('onQualityChange', [level, previous]);
      lime.addons.AdaptiveQuality.start(Std.int(LuaFunctions.toFloat(args[0], 3)), LuaFunctions.toFloat(args[1], FlxG.drawFramerate),
        args[2] == null ? null : Std.int(LuaFunctions.toFloat(args[2], 0)));
      return lime.addons.AdaptiveQuality.level;
    });
    script.addCallback('stopAdaptiveQuality', function(_):Dynamic
    {
      lime.addons.AdaptiveQuality.stop();
      lime.addons.AdaptiveQuality.onChange = null;
      return null;
    });
    script.addCallback('getQualityLevel', _ -> lime.addons.AdaptiveQuality.level);
    script.addCallback('setQualityLevel', function(args:Array<Dynamic>):Dynamic
    {
      lime.addons.AdaptiveQuality.setLevel(Std.int(LuaFunctions.toFloat(args[0], 0)));
      return lime.addons.AdaptiveQuality.level;
    });
    script.addCallback('getAverageFPS', _ -> lime.addons.AdaptiveQuality.running ? lime.addons.AdaptiveQuality.averageFps : (FlxG.elapsed > 0 ? 1 / FlxG.elapsed : 0));
  }

  static function registerModData(script:LuaScript):Void
  {
    final owner:() -> String = () -> funkin.modding.core.ModScope.ownerOf(script.path) ?? 'global';
    script.addCallback('getModData', args -> polymod.mods.ModStorage.get(args[2] != null ? Std.string(args[2]) : owner(), Std.string(args[0]), args[1]));
    script.addCallback('setModData', function(args:Array<Dynamic>):Dynamic
    {
      polymod.mods.ModStorage.set(args[2] != null ? Std.string(args[2]) : owner(), Std.string(args[0]), args[1]);
      return null;
    });
    script.addCallback('removeModData', args -> polymod.mods.ModStorage.remove(args[1] != null ? Std.string(args[1]) : owner(), Std.string(args[0])));
    script.addCallback('incrementModData', args -> polymod.mods.ModStorage.increment(args[2] != null ? Std.string(args[2]) : owner(), Std.string(args[0]), LuaFunctions.toFloat(args[1], 1)));
    script.addCallback('getModDataKeys', args -> polymod.mods.ModStorage.keys(args[0] != null ? Std.string(args[0]) : owner()));
    script.addCallback('getModId', _ -> owner());
    script.addCallback('isModLoaded', args -> polymod.Polymod.isModLoaded(Std.string(args[0])));
    script.addCallback('getLoadedMods', _ -> [for (mod in polymod.Polymod.getLoadedMods()) mod.id]);
    script.addCallback('getModFileOwner', args -> polymod.mods.ModConflicts.ownerOf(Std.string(args[0])));
  }

  static function registerMath(script:LuaScript):Void
  {
    script.addCallback('lerp', function(args:Array<Dynamic>):Dynamic
    {
      final a:Float = LuaFunctions.toFloat(args[0]);
      return a + (LuaFunctions.toFloat(args[1]) - a) * LuaFunctions.toFloat(args[2]);
    });
    script.addCallback('clamp', function(args:Array<Dynamic>):Dynamic
    {
      final value:Float = LuaFunctions.toFloat(args[0]);
      final min:Float = LuaFunctions.toFloat(args[1]);
      final max:Float = LuaFunctions.toFloat(args[2], 1);
      return value < min ? min : (value > max ? max : value);
    });
    script.addCallback('remap', function(args:Array<Dynamic>):Dynamic
    {
      final value:Float = LuaFunctions.toFloat(args[0]);
      final start1:Float = LuaFunctions.toFloat(args[1]);
      final stop1:Float = LuaFunctions.toFloat(args[2], 1);
      final start2:Float = LuaFunctions.toFloat(args[3]);
      final stop2:Float = LuaFunctions.toFloat(args[4], 1);
      if (stop1 == start1) return start2;
      return start2 + (stop2 - start2) * ((value - start1) / (stop1 - start1));
    });
    script.addCallback('roundDecimal', function(args:Array<Dynamic>):Dynamic
    {
      final power:Float = Math.pow(10, Std.int(LuaFunctions.toFloat(args[1])));
      return Math.round(LuaFunctions.toFloat(args[0]) * power) / power;
    });
    script.addCallback('snapTo', function(args:Array<Dynamic>):Dynamic
    {
      final step:Float = LuaFunctions.toFloat(args[1], 1);
      final value:Float = LuaFunctions.toFloat(args[0]);
      return step == 0 ? value : Math.round(value / step) * step;
    });
    script.addCallback('pingPong', function(args:Array<Dynamic>):Dynamic
    {
      final length:Float = LuaFunctions.toFloat(args[1], 1);
      if (length <= 0) return 0;
      final value:Float = Math.abs(LuaFunctions.toFloat(args[0])) % (length * 2);
      return value > length ? length * 2 - value : value;
    });
    script.addCallback('smoothStep', function(args:Array<Dynamic>):Dynamic
    {
      final edge0:Float = LuaFunctions.toFloat(args[0]);
      final edge1:Float = LuaFunctions.toFloat(args[1], 1);
      if (edge1 == edge0) return 0;
      var t:Float = (LuaFunctions.toFloat(args[2]) - edge0) / (edge1 - edge0);
      t = t < 0 ? 0 : (t > 1 ? 1 : t);
      return t * t * (3 - 2 * t);
    });
    script.addCallback('distance', function(args:Array<Dynamic>):Dynamic
    {
      final dx:Float = LuaFunctions.toFloat(args[2]) - LuaFunctions.toFloat(args[0]);
      final dy:Float = LuaFunctions.toFloat(args[3]) - LuaFunctions.toFloat(args[1]);
      return Math.sqrt(dx * dx + dy * dy);
    });
    script.addCallback('angleBetween', function(args:Array<Dynamic>):Dynamic
    {
      final dx:Float = LuaFunctions.toFloat(args[2]) - LuaFunctions.toFloat(args[0]);
      final dy:Float = LuaFunctions.toFloat(args[3]) - LuaFunctions.toFloat(args[1]);
      return Math.atan2(dy, dx) * 180 / Math.PI;
    });
  }

  static function registerStrings(script:LuaScript):Void
  {
    script.addCallback('stringReplace', function(args:Array<Dynamic>):Dynamic
    {
      return StringTools.replace(Std.string(args[0] ?? ''), Std.string(args[1] ?? ''), Std.string(args[2] ?? ''));
    });
    script.addCallback('stringContains', args -> Std.string(args[0] ?? '').indexOf(Std.string(args[1] ?? '')) >= 0);
    script.addCallback('stringUpper', args -> Text.upper(Std.string(args[0] ?? ''), Language.current));
    script.addCallback('stringLower', args -> Text.lower(Std.string(args[0] ?? ''), Language.current));
    script.addCallback('stringCapitalize', args -> Text.capitalize(Std.string(args[0] ?? ''), Language.current));
    script.addCallback('stringLength', args -> Text.length(Std.string(args[0] ?? '')));
    script.addCallback('stringFormat', args -> Language.format(Std.string(args[0] ?? ''), args[1]));
    script.addCallback('stringPad', function(args:Array<Dynamic>):Dynamic
    {
      final text:String = Std.string(args[0] ?? '');
      final length:Int = Std.int(LuaFunctions.toFloat(args[1]));
      final fill:String = args[2] == null || Std.string(args[2]) == '' ? ' ' : Std.string(args[2]);
      return args[3] == true ? StringTools.rpad(text, fill, length) : StringTools.lpad(text, fill, length);
    });
  }

  static function registerCompiled(script:LuaScript):Void
  {
    script.addCallback('compiledClassExists', args -> CppiaScripts.exists(Std.string(args[0])));
    script.addCallback('callCompiled', function(args:Array<Dynamic>):Dynamic
    {
      final values:Dynamic = args[2];
      return CppiaScripts.call(Std.string(args[0]), Std.string(args[1]), Std.isOfType(values, Array) ? values : (values == null ? [] : [values]));
    });
    script.addCallback('getCompiledField', args -> CppiaScripts.getField(Std.string(args[0]), Std.string(args[1])));
    script.addCallback('setCompiledField', args -> CppiaScripts.setField(Std.string(args[0]), Std.string(args[1]), args[2]));
  }

  static function registerData(script:LuaScript):Void
  {
    script.addCallback('jsonEncode', function(args:Array<Dynamic>):Dynamic
    {
      try
      {
        return haxe.Json.stringify(args[0], null, args[1] == true ? '  ' : null);
      }
      catch (_:Dynamic)
      {
        return null;
      }
    });
    script.addCallback('jsonDecode', function(args:Array<Dynamic>):Dynamic
    {
      try
      {
        return haxe.Json.parse(Std.string(args[0] ?? ''));
      }
      catch (_:Dynamic)
      {
        return null;
      }
    });
    script.addCallback('getClipboard', function(args:Array<Dynamic>):Dynamic
    {
      try
      {
        return lime.system.Clipboard.text ?? '';
      }
      catch (_:Dynamic)
      {
        return '';
      }
    });
    script.addCallback('setClipboard', function(args:Array<Dynamic>):Dynamic
    {
      try
      {
        lime.system.Clipboard.text = Std.string(args[0] ?? '');
        return true;
      }
      catch (_:Dynamic)
      {
        return false;
      }
    });
  }

  static function registerDevice(script:LuaScript):Void
  {
    script.addCallback('hasSystemColors', function(_):Dynamic
    {
      #if android
      return androidmanager.os.SystemTheme.dynamicColors;
      #else
      return false;
      #end
    });
    script.addCallback('getSystemColor', function(args:Array<Dynamic>):Dynamic
    {
      final fallback:Int = args[2] == null ? 0xFFFFFFFF : Std.int(LuaFunctions.toFloat(args[2], 0xFFFFFFFF));
      #if android
      final palette:String = args[0] == null ? 'accent1' : Std.string(args[0]);
      return androidmanager.os.SystemTheme.color(palette, Std.int(LuaFunctions.toFloat(args[1], 500)), fallback);
      #else
      return fallback;
      #end
    });
    script.addCallback('getSystemAccentColor', function(args:Array<Dynamic>):Dynamic
    {
      final fallback:Int = args[0] == null ? 0xFFFFFFFF : Std.int(LuaFunctions.toFloat(args[0], 0xFFFFFFFF));
      #if android
      final accent:Int = androidmanager.os.SystemTheme.accent;
      return accent == 0 ? fallback : accent;
      #else
      return fallback;
      #end
    });
    script.addCallback('shareText', function(args:Array<Dynamic>):Dynamic
    {
      #if (ios || mac)
      extension.macro.apple.Share.text(Std.string(args[0] ?? ''), args[1] == null ? null : Std.string(args[1]));
      return true;
      #else
      return false;
      #end
    });
    script.addCallback('shareFile', function(args:Array<Dynamic>):Dynamic
    {
      #if (ios || mac)
      extension.macro.apple.Share.file(Std.string(args[0] ?? ''), args[1] == null ? null : Std.string(args[1]));
      return true;
      #else
      return false;
      #end
    });
    script.addCallback('getControllerNames', function(_):Dynamic
    {
      #if (ios || mac)
      return extension.macro.apple.Controllers.names() ?? [];
      #else
      return [for (gamepad in FlxG.gamepads.getConnectedGamepads()) gamepad.name ?? 'Controller'];
      #end
    });
    script.addCallback('getControllerBattery', function(args:Array<Dynamic>):Dynamic
    {
      #if (ios || mac)
      return extension.macro.apple.Controllers.batteryLevel(Std.int(LuaFunctions.toFloat(args[0], 0)));
      #else
      return -1;
      #end
    });
    script.addCallback('setControllerLight', function(args:Array<Dynamic>):Dynamic
    {
      #if (ios || mac)
      return extension.macro.apple.Controllers.setLight(Std.int(LuaFunctions.toFloat(args[0], 0)), LuaFunctions.parseColor(args[1], FlxColor.WHITE));
      #else
      return false;
      #end
    });
    script.addCallback('isSystemDarkMode', function(_):Dynamic
    {
      #if android
      return androidmanager.os.SystemTheme.darkMode;
      #else
      return false;
      #end
    });
    script.addCallback('getFPS', args -> FlxG.elapsed > 0 ? Math.round(1 / FlxG.elapsed) : 0);
    script.addCallback('getFramerateCap', args -> FlxG.drawFramerate);
    script.addCallback('getMemoryMB', function(args:Array<Dynamic>):Dynamic
    {
      #if cpp
      return Math.round(funkin.util.system.MemoryUtil.getGCMemory() / 1048576 * 10) / 10;
      #else
      return 0;
      #end
    });
    script.addCallback('getBatteryLevel', function(args:Array<Dynamic>):Dynamic
    {
      try
      {
        return lime.system.Battery.hasBattery ? lime.system.Battery.percent : -1;
      }
      catch (_:Dynamic)
      {
        return -1;
      }
    });
    script.addCallback('isCharging', function(args:Array<Dynamic>):Dynamic
    {
      try
      {
        return lime.system.Battery.charging;
      }
      catch (_:Dynamic)
      {
        return false;
      }
    });
    script.addCallback('isInBackground', args -> lime.system.Lifecycle.inBackground);
    script.addCallback('getMemoryUsed', args -> funkin.memory.MemoryManager.used);
    script.addCallback('getMemoryBudget', args -> funkin.memory.MemoryManager.budget);
    script.addCallback('getMemoryPressure', args -> (funkin.memory.MemoryManager.pressure : Int));
    script.addCallback('getTextureMemory', args -> funkin.memory.MemoryManager.textures.bytes);
    script.addCallback('trimMemory', args -> funkin.memory.MemoryManager.trim(args[0] == true));
    script.addCallback('vibrate', function(args:Array<Dynamic>):Dynamic
    {
      final duration:Float = LuaFunctions.toFloat(args[0], 0.1);
      final amplitude:Float = LuaFunctions.toFloat(args[1], 0.5);
      funkin.util.system.HapticUtil.gameplay(duration, amplitude);
      return null;
    });
    script.addCallback('vibratePattern', function(args:Array<Dynamic>):Dynamic
    {
      #if FEATURE_HAPTICS
      if (Std.isOfType(args[0], String)) return funkin.util.system.HapticUtil.playPattern(funkin.util.system.HapticUtil.presetPattern(args[0]));
      final steps:Null<Array<Dynamic>> = Std.isOfType(args[0], Array) ? args[0] : null;
      if (steps == null) return false;
      final pattern:extension.haptics.HapticPattern = new extension.haptics.HapticPattern();
      for (step in steps)
      {
        final values:Array<Dynamic> = Std.isOfType(step, Array) ? step : [step];
        final strength:Float = LuaFunctions.toFloat(values[1], 0.7);
        if (strength <= 0) pattern.pause(LuaFunctions.toFloat(values[0], 0.1));
        else
          pattern.buzz(LuaFunctions.toFloat(values[0], 0.1), strength, LuaFunctions.toFloat(values[2], 0.5));
      }
      return funkin.util.system.HapticUtil.playPattern(pattern);
      #else
      return false;
      #end
    });
    script.addCallback('vibrateBeats', args -> funkin.util.system.HapticUtil.beats(Std.int(LuaFunctions.toFloat(args[0], 4)),
      args[1] == null ? funkin.Conductor.instance.bpm : LuaFunctions.toFloat(args[1], 120)));
    script.addCallback('vibratePrimitive', args -> funkin.util.system.HapticUtil.primitive(Std.string(args[0] ?? 'click'), LuaFunctions.toFloat(args[1], 1)));
    script.addCallback('playHapticFile', function(args:Array<Dynamic>):Dynamic
    {
      final path:String = Std.string(args[0]);
      for (candidate in ['assets/$path', path, Paths.file(path)])
        if (openfl.utils.Assets.exists(candidate)) return funkin.util.system.HapticUtil.playAhap(openfl.utils.Assets.getText(candidate));
      return false;
    });
    script.addCallback('startRumble', args -> funkin.util.system.HapticUtil.startRumble(LuaFunctions.toFloat(args[0], 0.5), LuaFunctions.toFloat(args[1], 0.3),
      LuaFunctions.toFloat(args[2], 0)));
    script.addCallback('stopRumble', function(args:Array<Dynamic>):Dynamic
    {
      funkin.util.system.HapticUtil.stopRumble();
      return null;
    });
    script.addCallback('getWindowTitle', function(args:Array<Dynamic>):Dynamic
    {
      return FlxG.stage?.window?.title ?? '';
    });
    script.addCallback('setWindowTitle', function(args:Array<Dynamic>):Dynamic
    {
      #if desktop
      if (FlxG.stage?.window != null) FlxG.stage.window.title = Std.string(args[0] ?? '');
      #end
      return null;
    });
    script.addCallback('getTimestamp', args -> Date.now().getTime() / 1000);
  }

  static function registerEffects(script:LuaScript, manager:LuaScriptManager, game:PlayState):Void
  {
    script.addCallback('doTweenScale', function(args:Array<Dynamic>):Dynamic
    {
      final target:Dynamic = LuaFunctions.getPath(manager, Std.string(args[1]));
      if (!Std.isOfType(target, FlxSprite)) return false;
      final sprite:FlxSprite = target;
      final value:Float = LuaFunctions.toFloat(args[2], 1);
      final valueY:Float = args[5] == null ? value : LuaFunctions.toFloat(args[5], 1);
      return tween(script, manager, args, sprite.scale, {x: value, y: valueY}, LuaFunctions.toFloat(args[3], 1), args[4]);
    });
    script.addCallback('doTweenCameraScroll', function(args:Array<Dynamic>):Dynamic
    {
      final camera:FlxCamera = manager.getCamera(args[1]);
      if (camera == null) return false;
      return tween(script, manager, args, camera.scroll, {x: LuaFunctions.toFloat(args[2]), y: LuaFunctions.toFloat(args[3])},
        LuaFunctions.toFloat(args[4], 1), args[5]);
    });
    script.addCallback('doTweenCameraAngle', function(args:Array<Dynamic>):Dynamic
    {
      final camera:FlxCamera = manager.getCamera(args[1]);
      if (camera == null) return false;
      return tween(script, manager, args, camera, {angle: LuaFunctions.toFloat(args[2])}, LuaFunctions.toFloat(args[3], 1), args[4]);
    });
    script.addCallback('doTweenCameraAlpha', function(args:Array<Dynamic>):Dynamic
    {
      final camera:FlxCamera = manager.getCamera(args[1]);
      if (camera == null) return false;
      return tween(script, manager, args, camera, {alpha: LuaFunctions.toFloat(args[2], 1)}, LuaFunctions.toFloat(args[3], 1), args[4]);
    });
    script.addCallback('objectShake', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = LuaFunctions.getObject(manager, Std.string(args[0]));
      if (sprite == null) return false;
      FlxTween.shake(sprite, LuaFunctions.toFloat(args[1], 0.05), LuaFunctions.toFloat(args[2], 0.3));
      return true;
    });
    script.addCallback('objectFlash', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = LuaFunctions.getObject(manager, Std.string(args[0]));
      if (sprite == null) return false;
      final original:FlxColor = sprite.color;
      FlxTween.color(sprite, LuaFunctions.toFloat(args[2], 0.3), LuaFunctions.parseColor(args[1], FlxColor.WHITE), original);
      return true;
    });
    script.addCallback('objectPop', function(args:Array<Dynamic>):Dynamic
    {
      final sprite:Null<FlxSprite> = LuaFunctions.getObject(manager, Std.string(args[0]));
      if (sprite == null) return false;
      final baseX:Float = sprite.scale.x;
      final baseY:Float = sprite.scale.y;
      final amount:Float = LuaFunctions.toFloat(args[1], 1.1);
      final duration:Float = LuaFunctions.toFloat(args[2], 0.2);
      sprite.scale.set(baseX * amount, baseY * amount);
      FlxTween.tween(sprite.scale, {x: baseX, y: baseY}, duration, {ease: LuaFunctions.getEase(args[3] ?? 'quadOut')});
      return true;
    });
    script.addCallback('objectExists', args -> LuaFunctions.getBasic(manager, Std.string(args[0])) != null);
    script.addCallback('setObjectVisible', function(args:Array<Dynamic>):Dynamic
    {
      final object = LuaFunctions.getBasic(manager, Std.string(args[0]));
      if (object == null) return false;
      object.visible = args[1] != false;
      return true;
    });
  }

  static function registerGame(script:LuaScript, manager:LuaScriptManager, game:PlayState):Void
  {
    script.addCallback('getAccuracy', function(args:Array<Dynamic>):Dynamic
    {
      final tallies = funkin.Highscore.tallies;
      final total:Int = tallies.totalNotesHit + tallies.missed;
      return total == 0 ? 0 : (tallies.sick + tallies.good * 0.67 + tallies.bad * 0.34) / total;
    });
    script.addCallback('getSongProgress', function(args:Array<Dynamic>):Dynamic
    {
      final length:Float = FlxG.sound.music?.length ?? 0;
      return length <= 0 ? 0 : (funkin.Conductor.instance.songPosition / length);
    });
    script.addCallback('isBotPlay', args -> game.isBotPlayMode);
    script.addCallback('isPracticeMode', args -> game.isPracticeMode);
    script.addCallback('isStoryMode', args -> funkin.play.PlayStatePlaylist.isStoryMode);
    script.addCallback('getCurrentDifficulty', args -> game.currentDifficulty);
    script.addCallback('getCurrentVariation', args -> game.currentVariation);
    script.addCallback('getObject', function(args:Array<Dynamic>):Dynamic
    {
      final target:Dynamic = args[0] == null ? null : LuaFunctions.getPath(manager, Std.string(args[0]));
      return hxluajit.wrapper.LuaObject.shouldProxy(target) ? hxluajit.wrapper.LuaObject.wrap(target) : target;
    });
    script.addCallback('getGame', args -> hxluajit.wrapper.LuaObject.wrap(game));
    script.addCallback('getCurrentState', args -> FlxG.state == null ? null : hxluajit.wrapper.LuaObject.wrap(FlxG.state));
    script.addCallback('getConductor', args -> hxluajit.wrapper.LuaObject.wrap(funkin.Conductor.instance));
    script.addCallback('isObject', args -> hxluajit.wrapper.LuaObject.shouldProxy(args[0]));
    script.addCallback('getLiveObjects', args -> hxluajit.wrapper.LuaObject.live);
  }

  static var nextHandle:Int = 1;

  static final timers:Map<Int, flixel.util.FlxTimer> = [];

  static final objectTweens:Map<Int, FlxTween> = [];

  static function callbackArg(script:LuaScript, value:Dynamic):Null<LuaCallback>
  {
    return LuaCallback.from(script, value);
  }

  static function startTimer(script:LuaScript, seconds:Float, loops:Int, callback:LuaCallback, label:String):Int
  {
    callback.retain();
    final handle:Int = nextHandle++;
    final timer:flixel.util.FlxTimer = new flixel.util.FlxTimer();
    timers.set(handle, timer);
    script.trackTimer(timer);
    timer.start(Math.max(0, seconds), function(t:flixel.util.FlxTimer)
    {
      if (!callback.alive)
      {
        t.cancel();
        timers.remove(handle);
        return;
      }
      callback.call([t.elapsedLoops], label);
      if (t.finished)
      {
        timers.remove(handle);
        script.untrackTimer(t);
        callback.release();
      }
    }, loops);
    return handle;
  }

  static function registerCallbacks(script:LuaScript, manager:LuaScriptManager):Void
  {
    script.addCallback('setTimeout', function(args:Array<Dynamic>):Dynamic
    {
      final callback:Null<LuaCallback> = callbackArg(script, args[1]);
      if (callback == null) return null;
      return startTimer(script, LuaFunctions.toFloat(args[0], 0), 1, callback, 'setTimeout');
    });
    script.addCallback('setInterval', function(args:Array<Dynamic>):Dynamic
    {
      final callback:Null<LuaCallback> = callbackArg(script, args[1]);
      if (callback == null) return null;
      return startTimer(script, Math.max(0.001, LuaFunctions.toFloat(args[0], 1)), Std.int(LuaFunctions.toFloat(args[2], 0)), callback, 'setInterval');
    });
    script.addCallback('callLater', function(args:Array<Dynamic>):Dynamic
    {
      final callback:Null<LuaCallback> = callbackArg(script, args[0]);
      if (callback == null) return null;
      return startTimer(script, 0, 1, callback, 'callLater');
    });
    script.addCallback('clearTimer', function(args:Array<Dynamic>):Dynamic
    {
      final handle:Int = Std.int(LuaFunctions.toFloat(args[0], -1));
      final timer:Null<flixel.util.FlxTimer> = timers.get(handle);
      if (timer == null) return false;
      timer.cancel();
      timers.remove(handle);
      script.untrackTimer(timer);
      return true;
    });
    script.addCallback('on', function(args:Array<Dynamic>):Dynamic
    {
      final callback:Null<LuaCallback> = callbackArg(script, args[1]);
      if (callback == null || args[0] == null) return false;
      script.on(Std.string(args[0]), callback);
      return true;
    });
    script.addCallback('off', function(args:Array<Dynamic>):Dynamic
    {
      if (args[0] == null) return 0;
      return script.off(Std.string(args[0]), callbackArg(script, args[1]));
    });
    script.addCallback('tweenObject', function(args:Array<Dynamic>):Dynamic
    {
      final target:Dynamic = Std.isOfType(args[0], String) ? LuaFunctions.getPath(manager, Std.string(args[0])) : null;
      final values:Dynamic = args[1];
      if (target == null || values == null || !Reflect.isObject(values)) return null;
      final onComplete:Null<LuaCallback> = callbackArg(script, args[4]);
      if (onComplete != null) onComplete.retain();
      final handle:Int = nextHandle++;
      final tween:FlxTween = FlxTween.tween(target, values, LuaFunctions.toFloat(args[2], 1), {
        ease: LuaFunctions.getEase(args[3]),
        onComplete: _ ->
        {
          objectTweens.remove(handle);
          if (onComplete != null)
          {
            onComplete.call([], 'tweenObject');
            onComplete.release();
          }
        }
      });
      objectTweens.set(handle, tween);
      return handle;
    });
    script.addCallback('cancelTweenObject', function(args:Array<Dynamic>):Dynamic
    {
      final handle:Int = Std.int(LuaFunctions.toFloat(args[0], -1));
      final tween:Null<FlxTween> = objectTweens.get(handle);
      if (tween == null) return false;
      tween.cancel();
      objectTweens.remove(handle);
      return true;
    });
  }
}
#end
