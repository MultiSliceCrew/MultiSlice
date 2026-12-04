package funkin.audio;

class CalibratedAudio
{
  public static final HITSOUND_PATH:String = 'ui/editors/chart-editor/charting-sounds/hitsound-player';

  static final PERIOD_MS:Int = 10;

  static final MAX_HITSOUND_VOICES:Int = 8;

  public static var ready(default, null):Bool = false;

  #if FEATURE_MINIAUDIO
  static var hitsound:Null<miniaudio.MiniAudioSound> = null;

  static var hitsoundFailed:Bool = false;
  #end

  public static function init():Void
  {
    #if FEATURE_MINIAUDIO
    if (ready) return;
    try
    {
      ready = miniaudio.MiniAudio.init(0, PERIOD_MS, true);
    }
    catch (e:Dynamic)
    {
      ready = false;
    }
    #end
  }

  public static function getLatency():Float
  {
    #if FEATURE_MINIAUDIO
    if (ready) return miniaudio.MiniAudio.latency;
    #end
    return 0;
  }

  public static function getDeviceInfo():String
  {
    final route:String = getOutputRoute();
    final suffix:String = route.length > 0 ? ' | Output: $route' : '';
    #if FEATURE_MINIAUDIO
    if (ready)
    {
      return '${miniaudio.MiniAudio.device} (${miniaudio.MiniAudio.backend}, ${miniaudio.MiniAudio.sampleRate()} Hz, ${Math.round(getLatency())} ms)$suffix';
    }
    #end
    return 'Default audio output$suffix';
  }

  public static function getOutputRoute():String
  {
    #if android
    return androidmanager.media.AudioLatency.describe();
    #elseif ios
    return extension.macro.apple.AudioSession.describe();
    #else
    return '';
    #end
  }

  public static function getOutputLatency():Float
  {
    #if android
    return androidmanager.media.AudioLatency.estimatedMs;
    #elseif ios
    final latency:Float = extension.macro.apple.AudioSession.outputLatency() + extension.macro.apple.AudioSession.bufferDuration();
    return latency > 0 ? latency : getLatency();
    #else
    return getLatency();
    #end
  }

  public static function watchOutputRoute(callback:Void->Void):Void
  {
    #if android
    androidmanager.media.AudioLatency.startWatching();
    androidmanager.media.AudioLatency.onRouteChange.add(_ -> callback());
    #elseif ios
    extension.macro.apple.AudioSession.watch();
    extension.macro.Events.off('audio.route');
    extension.macro.Events.on('audio.route', _ -> callback());
    #end
  }

  public static function stopWatchingOutputRoute():Void
  {
    #if android
    androidmanager.media.AudioLatency.onRouteChange.removeAll();
    androidmanager.media.AudioLatency.stopWatching();
    #elseif ios
    extension.macro.Events.off('audio.route');
    #end
  }

  public static function playHitsound(?volume:Float):Void
  {
    final finalVolume:Float = volume ?? (Preferences.hitsoundVolume / 100);
    if (finalVolume <= 0) return;

    #if FEATURE_MINIAUDIO
    if (ready && loadHitsound())
    {
      hitsound.playOneShot(finalVolume);
      return;
    }
    #end

    FunkinSound.playOnce(Paths.sound(HITSOUND_PATH), finalVolume);
  }

  #if FEATURE_MINIAUDIO
  static function loadHitsound():Bool
  {
    if (hitsound != null && hitsound.valid) return true;
    if (hitsoundFailed) return false;
    try
    {
      hitsound = miniaudio.MiniAudioSound.decodedAsset(Paths.sound(HITSOUND_PATH).toString());
      if (hitsound != null) hitsound.maxVoices = MAX_HITSOUND_VOICES;
    }
    catch (e:Dynamic)
    {
      hitsound = null;
    }
    hitsoundFailed = hitsound == null;
    return hitsound != null;
  }
  #end
}
