package funkin.modding.psych;

#if sys
import haxe.Json;

using StringTools;

enum abstract ModIdKind(String) to String
{
  var CHARACTER = 'character';
  var STAGE = 'stage';
  var SONG = 'song';
  var LEVEL = 'level';
  var NOTE_STYLE = 'notestyle';
}

typedef ModIdRenames =
{
  var characters:Map<String, String>;
  var stages:Map<String, String>;
  var songs:Map<String, String>;
}

class ModIdClaims
{
  static final claims:Map<String, String> = [];

  static final PATTERNS:Array<{kind:ModIdKind, regex:EReg}> = [
    {kind: CHARACTER, regex: ~/^gameplay\/characters\/([^\/]+)\/[^\/]+\.json$/},
    {kind: STAGE, regex: ~/^gameplay\/stages\/([^\/]+)\/[^\/]+\.json$/},
    {kind: SONG, regex: ~/^gameplay\/songs\/([^\/]+)\/[^\/]+-metadata\.json$/},
    {kind: LEVEL, regex: ~/^ui\/story-mode\/levels\/([^\/]+)\.json$/},
    {kind: NOTE_STYLE, regex: ~/^gameplay\/notestyles\/([^\/]+)\/[^\/]+\.json$/}
  ];

  public static function reset():Void
  {
    claims.clear();
  }

  public static function emptyRenames():ModIdRenames
  {
    return {characters: [], stages: [], songs: []};
  }

  static inline function key(kind:ModIdKind, id:String):String
  {
    return '$kind:${id.toLowerCase()}';
  }

  public static function registerFiles(modId:String, files:Array<String>):Void
  {
    for (file in files)
    {
      for (pattern in PATTERNS)
      {
        if (!pattern.regex.match(file)) continue;
        final id:String = pattern.regex.matched(1);
        if (!claims.exists(key(pattern.kind, id))) claims.set(key(pattern.kind, id), modId);
      }
    }
  }

  public static function registerMarker(modId:String, markerText:Null<String>):Void
  {
    if (markerText == null) return;
    final marker:Dynamic = try Json.parse(markerText) catch (e:Dynamic) null;
    if (marker == null || !Std.isOfType(marker.files, Array)) return;
    registerFiles(modId, [for (file in (marker.files : Array<Dynamic>)) Std.string(file)]);
  }

  public static function pathFor(kind:ModIdKind, id:String):String
  {
    return switch (kind)
    {
      case CHARACTER: 'gameplay/characters/$id/$id.json';
      case STAGE: 'gameplay/stages/$id/$id.json';
      case SONG: 'gameplay/songs/$id/$id-metadata.json';
      case LEVEL: 'ui/story-mode/levels/$id.json';
      case NOTE_STYLE: 'gameplay/notestyles/$id/$id.json';
    };
  }

  static function existsElsewhere(kind:ModIdKind, id:String):Bool
  {
    final candidates:Array<String> = switch (kind)
    {
      case CHARACTER: ['gameplay/characters/$id/$id.json', 'data/characters/$id.json'];
      case STAGE: ['gameplay/stages/$id/$id.json', 'data/stages/$id.json'];
      case SONG: ['gameplay/songs/$id/$id-metadata.json', 'data/songs/$id/$id-metadata.json'];
      case LEVEL: ['ui/story-mode/levels/$id.json', 'data/levels/$id.json'];
      case NOTE_STYLE: ['gameplay/notestyles/$id/$id.json', 'data/notestyles/$id.json'];
    };
    for (candidate in candidates)
    {
      try
      {
        if (openfl.utils.Assets.exists('assets/$candidate')) return true;
      }
      catch (e:Dynamic) {}
    }
    return false;
  }

  public static function slug(text:String):String
  {
    final cleaned:String = ~/[^a-z0-9]+/g.replace(text.toLowerCase(), '-');
    final trimmed:String = ~/^-+|-+$/g.replace(cleaned, '');
    return trimmed.length == 0 ? 'mod' : trimmed;
  }

  public static function claim(kind:ModIdKind, id:String, modId:String, ownFiles:Array<String>):String
  {
    var candidate:String = id;
    var attempt:Int = 0;
    while (true)
    {
      final owner:Null<String> = claims.get(key(kind, candidate));
      final ownedByMe:Bool = owner == modId || ownFiles.contains(pathFor(kind, candidate));
      final taken:Bool = (owner != null && owner != modId) || (!ownedByMe && existsElsewhere(kind, candidate));
      if (!taken)
      {
        claims.set(key(kind, candidate), modId);
        return candidate;
      }
      attempt++;
      candidate = attempt == 1 ? '$id-${slug(modId)}' : '$id-${slug(modId)}-$attempt';
    }
  }

  public static function remapSong(metadata:Null<String>, chart:Null<String>, renames:ModIdRenames):{metadata:Null<String>, chart:Null<String>}
  {
    var newMetadata:Null<String> = metadata;
    var newChart:Null<String> = chart;
    if (metadata != null)
    {
      final data:Dynamic = try Json.parse(metadata) catch (e:Dynamic) null;
      final playData:Dynamic = data == null ? null : Reflect.field(data, 'playData');
      if (playData != null)
      {
        final characters:Dynamic = Reflect.field(playData, 'characters');
        if (characters != null)
        {
          for (field in ['player', 'girlfriend', 'opponent'])
          {
            final value:Dynamic = Reflect.field(characters, field);
            if (value != null && renames.characters.exists(Std.string(value))) Reflect.setField(characters, field, renames.characters.get(Std.string(value)));
          }
        }
        final stage:Dynamic = Reflect.field(playData, 'stage');
        if (stage != null && renames.stages.exists(Std.string(stage))) Reflect.setField(playData, 'stage', renames.stages.get(Std.string(stage)));
        newMetadata = Json.stringify(data, null, '  ');
      }
    }
    if (chart != null && Lambda.count(renames.characters) > 0)
    {
      final data:Dynamic = try Json.parse(chart) catch (e:Dynamic) null;
      final events:Dynamic = data == null ? null : Reflect.field(data, 'events');
      if (Std.isOfType(events, Array))
      {
        var changed:Bool = false;
        for (event in (events : Array<Dynamic>))
        {
          if (Reflect.field(event, 'e') != 'ChangeCharacter') continue;
          final value:Dynamic = Reflect.field(event, 'v');
          final id:Dynamic = value == null ? null : Reflect.field(value, 'char');
          if (id != null && renames.characters.exists(Std.string(id)))
          {
            Reflect.setField(value, 'char', renames.characters.get(Std.string(id)));
            changed = true;
          }
        }
        if (changed) newChart = Json.stringify(data, null, '  ');
      }
    }
    return {metadata: newMetadata, chart: newChart};
  }

  public static function remapLevel(level:Null<String>, songs:Map<String, String>):Null<String>
  {
    if (level == null || Lambda.count(songs) == 0) return level;
    final data:Dynamic = try Json.parse(level) catch (e:Dynamic) null;
    if (data == null || !Std.isOfType(data.songs, Array)) return level;
    data.songs = [for (song in (data.songs : Array<Dynamic>)) songs.get(Std.string(song)) ?? Std.string(song)];
    return Json.stringify(data, null, '  ');
  }
}
#end
