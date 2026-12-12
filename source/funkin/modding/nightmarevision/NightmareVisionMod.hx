package funkin.modding.nightmarevision;

#if sys
import funkin.modding.archive.ArchiveMount;
import funkin.modding.archive.ModStorage;
import haxe.io.Bytes;
import haxe.io.Path;

using StringTools;

/**
 * Support for mods made for NightmareVision (https://github.com/NMVTeam/NightmareVision).
 *
 * NightmareVision is built on Psych Engine, so its data files use the Psych formats, but it keeps them in other folders:
 * `meta.json`, `data/characters`, `data/stages/<stage>/data.json`, `data/weeks`, `data/events`, `data/notetypes`, `data/scripts`
 * and `songs/<song>/charts/<difficulty>.json` with the audio in `songs/<song>/audio`.
 * `NightmareVisionStorage` shows those files at the paths a Psych mod uses, so the Psych converter can read them.
 */
class NightmareVisionMod
{
  public static final META_FILE:String = 'meta.json';

  public static final MARKER_KEY:String = 'nightmarevision';

  public static final EVENT_FOLDER:String = 'data/events';

  public static final NOTETYPE_FOLDER:String = 'data/notetypes';

  public static final CHARACTER_FOLDER:String = 'data/characters';

  static final mods:Map<String, Bool> = [];

  /**
   * Whether the files look like a NightmareVision mod.
   */
  public static function isStorage(storage:ModStorage):Bool
  {
    if (!storage.isFile(META_FILE) || storage.isFile('pack.json')) return false;
    if (hasJson(storage, CHARACTER_FOLDER) || hasJson(storage, 'data/weeks')) return true;
    if (storage.isDirectory('data/stages'))
    {
      for (stage in storage.readDirectory('data/stages')) if (storage.isFile('data/stages/$stage/data.json')) return true;
    }
    for (song in songFolders(storage)) if (chartFiles(storage, song, true).length > 0) return true;
    return false;
  }

  public static function remember(id:String, isNightmareVision:Bool):Void
  {
    if (isNightmareVision) mods.set(id, true);
    else mods.remove(id);
  }

  public static function isMod(id:Null<String>):Bool
  {
    return id != null && mods.exists(id);
  }

  public static function anyLoaded():Bool
  {
    return mods.keys().hasNext();
  }

  static function hasJson(storage:ModStorage, folder:String):Bool
  {
    if (!storage.isDirectory(folder)) return false;
    for (file in storage.readDirectory(folder)) if (file.toLowerCase().endsWith('.json')) return true;
    return false;
  }

  public static function songFolders(storage:ModStorage):Array<String>
  {
    if (!storage.isDirectory('songs')) return [];
    return [for (song in storage.readDirectory('songs')) if (storage.isDirectory('songs/$song/charts')) song];
  }

  /**
   * The difficulties listed in a song's `meta.json`, lower case.
   */
  public static function difficulties(storage:ModStorage, song:String):Array<String>
  {
    final content:Null<String> = storage.getContent('songs/$song/meta.json');
    if (content == null) return [];
    try
    {
      final list:Dynamic = Reflect.field(funkin.util.JsonUtil.parseLenient(content), 'difficulties');
      if (!Std.isOfType(list, Array)) return [];
      return [for (entry in (list : Array<Dynamic>)) Std.string(entry).trim().toLowerCase()];
    }
    catch (e:Dynamic)
    {
      return [];
    }
  }

  /**
   * The chart files of a song, without the events file.
   */
  public static function chartFiles(storage:ModStorage, song:String, checkContent:Bool = false):Array<String>
  {
    final folder:String = 'songs/$song/charts';
    if (!storage.isDirectory(folder)) return [];
    final files:Array<String> = [];
    for (file in storage.readDirectory(folder))
    {
      final name:String = Path.withoutExtension(file).toLowerCase();
      if (!file.toLowerCase().endsWith('.json') || name == 'events' || name == 'picospeaker') continue;
      if (!checkContent)
      {
        files.push(file);
        continue;
      }
      final content:Null<String> = storage.getContent('$folder/$file');
      if (content != null && content.indexOf('"song"') >= 0) files.push(file);
    }
    return files;
  }
}

/**
 * Shows a NightmareVision mod at the paths of a Psych Engine mod. Writes go to the real mod.
 */
class NightmareVisionStorage implements ModStorage
{
  public final inner:ModStorage;

  final songs:Map<String, Array<String>> = [];

  final songList:Array<String> = [];

  public function new(inner:ModStorage)
  {
    this.inner = inner;
    for (song in NightmareVisionMod.songFolders(inner))
    {
      final charts:Array<String> = NightmareVisionMod.chartFiles(inner, song);
      final difficulties:Array<String> = NightmareVisionMod.difficulties(inner, song);
      if (difficulties.length > 0)
      {
        final listed:Array<String> = [for (chart in charts) if (difficulties.contains(Path.withoutExtension(chart).toLowerCase())) chart];
        if (listed.length > 0)
        {
          charts.resize(0);
          for (chart in listed) charts.push(chart);
        }
      }
      if (charts.length == 0) continue;
      songs.set(song, charts);
      songList.push(song);
    }
  }

  function songOf(folder:String):Null<String>
  {
    return songs.exists(folder) ? folder : null;
  }

  /**
   * The real path of a Psych path, or null when the Psych path only exists as a folder made up here.
   */
  function real(path:String):String
  {
    final clean:String = ArchiveMount.normalize(path);
    final parts:Array<String> = clean.split('/');
    if (clean == 'pack.json') return NightmareVisionMod.META_FILE;
    if (parts.length == 2)
    {
      switch (parts[0])
      {
        case 'characters':
          return '${NightmareVisionMod.CHARACTER_FOLDER}/${parts[1]}';
        case 'weeks':
          return 'data/weeks/${parts[1]}';
        case 'stages':
          final stage:String = Path.withoutExtension(parts[1]);
          if (inner.isFile('data/stages/$stage/data.json')) return 'data/stages/$stage/data.json';
          return 'data/stages/${parts[1]}';
        case 'custom_events':
          return '${NightmareVisionMod.EVENT_FOLDER}/${parts[1]}';
        case 'custom_notetypes':
          return '${NightmareVisionMod.NOTETYPE_FOLDER}/${parts[1]}';
        default:
      }
    }
    if (parts.length == 3 && parts[0] == 'data')
    {
      final song:Null<String> = songOf(parts[1]);
      if (song != null)
      {
        final file:String = Path.withoutExtension(parts[2]);
        final charts:String = 'songs/$song/charts';
        if (file.toLowerCase() == 'events') return '$charts/events.json';
        for (chart in songs.get(song))
        {
          if (chartName(song, chart) == parts[2]) return '$charts/$chart';
        }
        return '$charts/${parts[2]}';
      }
    }
    return clean;
  }

  static function chartName(song:String, chart:String):String
  {
    final difficulty:String = Path.withoutExtension(chart).toLowerCase();
    return difficulty == 'normal' ? '$song.json' : '$song-$difficulty.json';
  }

  function virtualDirectory(path:String):Null<Array<String>>
  {
    final clean:String = ArchiveMount.normalize(path);
    switch (clean)
    {
      case 'characters':
        return jsonFiles(NightmareVisionMod.CHARACTER_FOLDER);
      case 'weeks':
        return jsonFiles('data/weeks');
      case 'custom_events':
        return inner.readDirectory(NightmareVisionMod.EVENT_FOLDER);
      case 'custom_notetypes':
        return inner.readDirectory(NightmareVisionMod.NOTETYPE_FOLDER);
      case 'stages':
        final result:Array<String> = [];
        if (inner.isDirectory('data/stages'))
        {
          for (entry in inner.readDirectory('data/stages'))
          {
            if (inner.isFile('data/stages/$entry/data.json')) result.push('$entry.json');
            else if (entry.toLowerCase().endsWith('.json') && inner.isFile('data/stages/$entry')) result.push(entry);
          }
        }
        return result;
      case 'data':
        return songList.copy();
      default:
    }
    final parts:Array<String> = clean.split('/');
    if (parts.length == 2 && parts[0] == 'data')
    {
      final song:Null<String> = songOf(parts[1]);
      if (song == null) return null;
      final result:Array<String> = [for (chart in songs.get(song)) chartName(song, chart)];
      if (inner.isFile('songs/$song/charts/events.json')) result.push('events.json');
      return result;
    }
    return null;
  }

  function jsonFiles(folder:String):Array<String>
  {
    return [for (file in inner.readDirectory(folder)) if (file.toLowerCase().endsWith('.json')) file];
  }

  public function exists(path:String):Bool
  {
    return virtualDirectory(path) != null && isDirectory(path) || inner.exists(real(path));
  }

  public function isFile(path:String):Bool
  {
    if (virtualDirectory(path) != null) return false;
    return inner.isFile(real(path));
  }

  public function isDirectory(path:String):Bool
  {
    final clean:String = ArchiveMount.normalize(path);
    switch (clean)
    {
      case 'characters':
        return inner.isDirectory(NightmareVisionMod.CHARACTER_FOLDER);
      case 'weeks':
        return inner.isDirectory('data/weeks');
      case 'stages':
        return inner.isDirectory('data/stages');
      case 'custom_events':
        return inner.isDirectory(NightmareVisionMod.EVENT_FOLDER);
      case 'custom_notetypes':
        return inner.isDirectory(NightmareVisionMod.NOTETYPE_FOLDER);
      case 'data':
        return songList.length > 0;
      default:
    }
    final parts:Array<String> = clean.split('/');
    if (parts.length == 2 && parts[0] == 'data' && songOf(parts[1]) != null) return true;
    return inner.isDirectory(real(path));
  }

  public function readDirectory(path:String):Array<String>
  {
    return virtualDirectory(path) ?? inner.readDirectory(real(path));
  }

  public function getContent(path:String):Null<String>
  {
    final content:Null<String> = inner.getContent(real(path));
    if (content != null && ArchiveMount.normalize(path) == 'pack.json') return packJson(content);
    return content;
  }

  static function packJson(meta:String):String
  {
    try
    {
      final data:Dynamic = funkin.util.JsonUtil.parseLenient(meta);
      return haxe.Json.stringify({
        name: Reflect.field(data, 'name') ?? 'NightmareVision mod',
        description: Reflect.field(data, 'description') ?? 'NightmareVision mod',
        isGlobal: false,
        engine: NightmareVisionMod.MARKER_KEY
      });
    }
    catch (e:Dynamic)
    {
      return meta;
    }
  }

  public function getBytes(path:String):Null<Bytes>
  {
    return inner.getBytes(real(path));
  }

  public function stamp(path:String):String
  {
    return inner.stamp(real(path));
  }

  public function write(path:String, content:String):Void
  {
    inner.write(path, content);
  }

  public function delete(path:String):Void
  {
    inner.delete(path);
  }

  public function listFiles():Array<String>
  {
    return inner.listFiles();
  }
}
#end
