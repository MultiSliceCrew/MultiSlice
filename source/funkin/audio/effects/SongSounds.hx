package funkin.audio.effects;

import flixel.sound.FlxSound;
import funkin.assets.Assets;
import funkin.assets.Paths;
import funkin.play.song.Song.SongDifficulty;
#if (lime_miniaudio && FEATURE_MINIAUDIO && cpp)
import miniaudio.MiniAudioProfile;
import miniaudio.MiniAudioTone;
#end

@:keep
@:nullSafety(Off)
class SongSounds
{
  public static inline final TAG:String = 'freeplay-song-sound';

  static inline final DATA:String = 'ui/freeplay/song-sounds';
  static inline final TAILOR:Float = 0.7;
  static inline final BUFFER:Int = 2048;

  public static var enabled:Bool = true;

  static final chosen:Map<String, Dynamic> = [];
  static var songs:Dynamic = {};
  static var stages:Dynamic = {};

  public static function reload():Void
  {
    songs = {};
    stages = {};
    #if (lime_miniaudio && FEATURE_MINIAUDIO && cpp)
    final path:funkin.assets.AssetPath = Paths.json(DATA, false);
    if (!path.exists()) return;
    try
    {
      final data:Dynamic = haxe.Json.parse(Assets.getText(path));
      songs = data.songs ?? {};
      stages = data.stages ?? {};
      final profiles:Dynamic = data.profiles ?? {};
      for (id in Reflect.fields(profiles))
      {
        final profile:Null<MiniAudioProfile> = MiniAudioProfile.parse(Reflect.field(profiles, id), id);
        if (profile != null) MiniAudioProfile.register(profile.id == id ? profile : profile.copy(id));
      }
    }
    catch (e)
    {
      FlxG.log.warn('Could not read $path: ${e.message}');
    }
    #end
  }

  public static function set(songId:String, profile:Dynamic):Void
  {
    if (profile == null) chosen.remove(songId);
    else
      chosen.set(songId, profile);
  }

  public static function apply(sound:FlxSound, songId:String, ?difficulty:SongDifficulty):Bool
  {
    clear();
    #if (lime_miniaudio && FEATURE_MINIAUDIO && cpp)
    if (!enabled || sound == null) return false;
    final profile:Null<MiniAudioProfile> = profileFor(songId, difficulty, toneOf(sound));
    if (profile == null || profile.silent) return false;
    return AudioEffects.add(TAG, sound, 'profile', {profile: profile, buffer: BUFFER, bypass: true});
    #else
    return false;
    #end
  }

  public static function clear():Void
  {
    AudioEffects.remove(TAG);
  }

  #if (lime_miniaudio && FEATURE_MINIAUDIO && cpp)
  public static function profileFor(songId:String, ?difficulty:SongDifficulty, ?tone:MiniAudioTone):Null<MiniAudioProfile>
  {
    final variation:Null<String> = difficulty?.variation;
    var value:Dynamic = chosen.get('$songId-$variation') ?? chosen.get(songId) ?? difficulty?.freeplaySound;
    if (value == null) value = Reflect.field(songs, '$songId-$variation') ?? Reflect.field(songs, songId);
    var profile:Null<MiniAudioProfile> = MiniAudioProfile.parse(value, songId);
    if (profile == null)
    {
      final place:Null<MiniAudioProfile> = MiniAudioProfile.parse(Reflect.field(stages, difficulty?.stage ?? ''), songId);
      final suited:Null<MiniAudioProfile> = tone != null ? MiniAudioProfile.match(tone) : null;
      profile = place != null && suited != null ? place.blend(suited, 0.4, songId) : (place ?? suited);
    }
    if (profile == null) return null;
    return tone != null ? profile.tailor(tone, TAILOR) : profile;
  }

  @:access(flixel.sound.FlxSound)
  @:access(openfl.media.Sound)
  static function toneOf(sound:FlxSound):Null<MiniAudioTone>
  {
    final buffer:Null<lime.media.AudioBuffer> = sound._sound?.__buffer;
    if (buffer == null || buffer.data == null || buffer.data.buffer == null) return null;
    return MiniAudioTone.fromPcm(buffer.data.buffer, buffer.bitsPerSample, buffer.channels, buffer.sampleRate, buffer.format == F32);
  }
  #end
}
