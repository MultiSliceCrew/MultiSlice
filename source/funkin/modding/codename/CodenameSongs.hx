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

  public static final originalSongs:Map<String, String> = [];

  public static final originalCharacters:Map<String, String> = [];

  public static function originalFolder(songId:String):String
  {
    return originalSongs.get(songId.toLowerCase()) ?? songId;
  }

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

  public static function register(songId:String, audioDir:String):Void
  {
    folders.set(songId.toLowerCase(), audioDir);
  }

  static function variants(file:String):Array<String>
  {
    final dot:Int = file.lastIndexOf('.');
    final base:String = dot < 0 ? file : file.substr(0, dot);
    final ext:String = dot < 0 ? '' : file.substr(dot);
    final result:Array<String> = [file, file.toLowerCase(), base.toLowerCase() + ext, base.charAt(0).toUpperCase() + base.substr(1).toLowerCase() + ext];
    if (base.indexOf('-') > 0)
    {
      final split:Int = base.indexOf('-');
      result.push(base.substr(0, split).toLowerCase() + base.substr(split) + ext);
    }
    return result;
  }

  public static function redirect(filePath:String):Null<String>
  {
    final matcher:Null<EReg> = SONG_AUDIO.match(filePath) ? SONG_AUDIO : (LEGACY_SONG_AUDIO.match(filePath) ? LEGACY_SONG_AUDIO : null);
    if (matcher != null)
    {
      final songId:String = matcher.matched(1);
      final file:String = matcher.matched(2);
      final dirs:Array<String> = [];
      final registered:Null<String> = folders.get(songId.toLowerCase());
      if (registered != null) dirs.push(registered);
      dirs.push('songs/$songId');
      if (songId.toLowerCase() != songId) dirs.push('songs/${songId.toLowerCase()}');
      for (dir in dirs)
      {
        for (name in variants(file))
        {
          final candidate:String = 'assets/$dir/$name';
          if (candidate != filePath && funkin.assets.Assets.exists(candidate)) return candidate;
        }
      }
      return null;
    }
    if (HEALTH_ICON.match(filePath))
    {
      final candidate:String = 'assets/images/icons/${HEALTH_ICON.matched(1)}.${HEALTH_ICON.matched(2)}';
      return funkin.assets.Assets.exists(candidate) ? candidate : null;
    }
    return null;
  }
}
