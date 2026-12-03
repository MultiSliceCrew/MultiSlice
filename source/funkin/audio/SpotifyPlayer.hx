package funkin.audio;

#if FEATURE_SPOTIFY
import flixel.FlxG;
import flixel.util.FlxSave;
import spotify.Spotify;

class SpotifyPlayer
{
  public static final CLIENT_ID:String = 'af9d91c75f7345fa9f15947e899ee452';
  public static final REDIRECT_PORT:Int = 8898;
  public static final REDIRECT_PATH:String = '/callback';

  public static var instance(get, never):Spotify;

  static var _instance:Null<Spotify> = null;
  static var hooked:Bool = false;

  static function get_instance():Spotify
  {
    if (_instance == null) create();
    return _instance;
  }

  static function create():Void
  {
    final spotify:Spotify = new Spotify(CLIENT_ID, REDIRECT_PORT, REDIRECT_PATH);
    spotify.restore(load());
    spotify.onTokensChanged = _ -> save(spotify.serialize());
    _instance = spotify;
    if (!hooked)
    {
      hooked = true;
      FlxG.signals.preUpdate.add(update);
    }
  }

  static function update():Void
  {
    if (_instance != null && _instance.loggingIn) _instance.update();
  }

  static function saveFile():FlxSave
  {
    final file:FlxSave = new FlxSave();
    file.bind('spotify', 'MultiSlice');
    return file;
  }

  static function load():Null<String>
  {
    try
    {
      final file:FlxSave = saveFile();
      final value:Dynamic = file.data.tokens;
      file.destroy();
      return value == null ? null : Std.string(value);
    }
    catch (_:Dynamic) {}
    return null;
  }

  static function save(value:Null<String>):Void
  {
    try
    {
      final file:FlxSave = saveFile();
      file.data.tokens = value;
      file.flush();
      file.destroy();
    }
    catch (_:Dynamic) {}
  }
}
#end
