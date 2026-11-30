package funkin.modding.codename;

using StringTools;

typedef CodenameSongInfo =
{
  var folder:String;
  var stage:String;
  var noteTypes:Array<String>;
  var events:Array<String>;
}

class CodenameSongs
{
  public static final folders:Map<String, String> = [];

  public static final infos:Map<String, CodenameSongInfo> = [];

  public static final stageScripts:Map<String, Array<String>> = [];

  public static function setInfo(songId:String, info:CodenameSongInfo):Void
  {
    infos.set(songId.toLowerCase(), info);
  }

  public static function getInfo(songId:Null<String>):Null<CodenameSongInfo>
  {
    return songId == null ? null : infos.get(songId.toLowerCase());
  }

  static final SONG_AUDIO:EReg = ~/^assets\/gameplay\/songs\/([^\/]+)\/([^\/]+\.(ogg|mp3|wav))$/i;

  static final LEGACY_SONG_AUDIO:EReg = ~/^assets\/songs\/([^\/]+)\/([^\/]+\.(ogg|mp3|wav))$/i;

  static final HEALTH_ICON:EReg = ~/^assets\/images\/icons\/icon-([^\/]+)\.(png|xml)$/;

  public static function register(songId:String, folder:String):Void
  {
    folders.set(songId.toLowerCase(), folder);
  }

  public static function redirect(filePath:String):Null<String>
  {
    if (SONG_AUDIO.match(filePath) || LEGACY_SONG_AUDIO.match(filePath))
    {
      final matcher:EReg = SONG_AUDIO.match(filePath) ? SONG_AUDIO : LEGACY_SONG_AUDIO;
      final folder:Null<String> = folders.get(matcher.matched(1).toLowerCase());
      if (folder == null) return null;
      final candidate:String = 'assets/songs/$folder/song/${matcher.matched(2)}';
      return funkin.assets.Assets.exists(candidate) ? candidate : null;
    }
    if (HEALTH_ICON.match(filePath))
    {
      final candidate:String = 'assets/images/icons/${HEALTH_ICON.matched(1)}.${HEALTH_ICON.matched(2)}';
      return funkin.assets.Assets.exists(candidate) ? candidate : null;
    }
    return null;
  }
}
