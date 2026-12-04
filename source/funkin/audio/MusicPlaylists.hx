package funkin.audio;

#if FEATURE_MINIAUDIO
import miniaudio.MiniAudioPlaylist;
import miniaudio.MiniAudioRepeat;
#end

typedef MusicPlaylistOptions =
{
  @:optional var crossfade:Float;
  @:optional var shuffle:Bool;
  @:optional var repeat:String;
  @:optional var volume:Float;
  @:optional var pauseMusic:Bool;
}

@:keep
class MusicPlaylists
{
  #if FEATURE_MINIAUDIO
  static final playlists:Map<String, MiniAudioPlaylist> = [];
  #end
  static var hooked:Bool = false;

  public static var onTrackChange:Null<(tag:String, index:Int, track:String) -> Void> = null;
  public static var onFinish:Null<(tag:String) -> Void> = null;

  public static var supported(get, never):Bool;

  static function get_supported():Bool
  {
    #if FEATURE_MINIAUDIO
    CalibratedAudio.init();
    return CalibratedAudio.ready;
    #else
    return false;
    #end
  }

  public static function resolve(key:String):String
  {
    if (key.indexOf('.') >= 0) return key;
    return funkin.assets.Paths.music(key).audio().toString();
  }

  public static function play(tag:String, tracks:Array<String>, ?options:MusicPlaylistOptions, ?trackChanged:(index:Int, track:String) -> Void,
      ?finished:Void->Void):Bool
  {
    stop(tag);
    if (!supported || tracks == null || tracks.length == 0) return false;
    #if FEATURE_MINIAUDIO
    hook();
    final playlist:MiniAudioPlaylist = new MiniAudioPlaylist([for (track in tracks) resolve(track)]);
    playlist.crossfade = options?.crossfade ?? 0;
    playlist.repeat = switch ((options?.repeat ?? 'all').toLowerCase())
    {
      case 'none' | 'off': MiniAudioRepeat.NONE;
      case 'one' | 'single': MiniAudioRepeat.ONE;
      default: MiniAudioRepeat.ALL;
    }
    playlist.shuffle = options?.shuffle ?? false;
    playlist.volume = options?.volume ?? 1;
    playlist.onTrackChange = (index, track) -> {
      if (trackChanged != null) trackChanged(index, track);
      if (onTrackChange != null) onTrackChange(tag, index, track);
    };
    playlist.onFinish = () -> {
      if (finished != null) finished();
      if (onFinish != null) onFinish(tag);
    };
    if (options?.pauseMusic == true) FlxG.sound.music?.pause();
    if (!playlist.play())
    {
      playlist.destroy();
      return false;
    }
    playlists.set(tag, playlist);
    return true;
    #else
    return false;
    #end
  }

  public static function next(tag:String):Bool
  {
    #if FEATURE_MINIAUDIO
    return playlists.get(tag)?.next() ?? false;
    #else
    return false;
    #end
  }

  public static function previous(tag:String):Bool
  {
    #if FEATURE_MINIAUDIO
    return playlists.get(tag)?.previous() ?? false;
    #else
    return false;
    #end
  }

  public static function pause(tag:String):Void
  {
    #if FEATURE_MINIAUDIO
    playlists.get(tag)?.pause();
    #end
  }

  public static function resume(tag:String):Void
  {
    #if FEATURE_MINIAUDIO
    playlists.get(tag)?.resume();
    #end
  }

  public static function setVolume(tag:String, volume:Float):Void
  {
    #if FEATURE_MINIAUDIO
    final playlist:Null<MiniAudioPlaylist> = playlists.get(tag);
    if (playlist != null) playlist.volume = volume;
    #end
  }

  public static function getTrack(tag:String):Null<String>
  {
    #if FEATURE_MINIAUDIO
    return playlists.get(tag)?.currentTrack;
    #else
    return null;
    #end
  }

  public static function getTime(tag:String):Float
  {
    #if FEATURE_MINIAUDIO
    return playlists.get(tag)?.current?.time ?? 0;
    #else
    return 0;
    #end
  }

  public static function isPlaying(tag:String):Bool
  {
    #if FEATURE_MINIAUDIO
    return playlists.get(tag)?.playing ?? false;
    #else
    return false;
    #end
  }

  public static function stop(tag:String, fadeMilliseconds:Float = 0):Bool
  {
    #if FEATURE_MINIAUDIO
    final playlist:Null<MiniAudioPlaylist> = playlists.get(tag);
    if (playlist == null) return false;
    playlists.remove(tag);
    playlist.onFinish = null;
    playlist.stop(fadeMilliseconds);
    playlist.destroy();
    return true;
    #else
    return false;
    #end
  }

  public static function stopAll(fadeMilliseconds:Float = 0):Void
  {
    #if FEATURE_MINIAUDIO
    for (tag in [for (key in playlists.keys()) key])
      stop(tag, fadeMilliseconds);
    #end
  }

  static function hook():Void
  {
    if (hooked) return;
    hooked = true;
    FlxG.signals.preStateSwitch.add(() -> stopAll());
  }
}
