package funkin.modding.psych;

#if sys
import funkin.modding.archive.ArchiveMods;
import funkin.modding.archive.DirectoryStorage;
import funkin.modding.archive.ModStorage;
import funkin.modding.psych.PsychChartConverter.PsychChartFile;
import funkin.util.JsonUtil;
import haxe.Json;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;

using StringTools;

typedef PsychModInfo =
{
  var id:String;
  var songs:Array<String>;
  var events:Array<String>;
  var noteTypes:Array<String>;
}

class PsychModConverter
{
  public static final MARKER_FILE:String = '_multislice_psych.json';

  static final MARKER_VERSION:Int = 3;

  static final DIFFICULTY_ORDER:Array<String> = ['easy', 'normal', 'hard', 'erect', 'nightmare'];

  public static var mods(default, null):Map<String, PsychModInfo> = [];

  public static function convertAll(modRoot:String):Void
  {
    if (!FileSystem.exists(modRoot) || !FileSystem.isDirectory(modRoot)) return;
    for (entry in FileSystem.readDirectory(modRoot))
    {
      if (entry.startsWith('.')) continue;
      final dir:String = Path.join([modRoot, entry]);
      if (!FileSystem.isDirectory(dir)) continue;
      convertSafely(entry, new DirectoryStorage(dir));
    }
    for (mount in ArchiveMods.mounts) convertSafely(mount.id, mount);
  }

  static function convertSafely(id:String, storage:ModStorage):Void
  {
    if (!isPsychStorage(storage)) return;
    try
    {
      convertMod(id, storage);
    }
    catch (e:Dynamic)
    {
      lime.utils.Log.warn('Could not convert the Psych Engine mod $id: $e');
    }
  }

  public static function isPsychMod(dir:String):Bool
  {
    return isPsychStorage(new DirectoryStorage(dir));
  }

  public static function isPsychStorage(storage:ModStorage):Bool
  {
    if (storage.exists(MARKER_FILE)) return true;
    if (storage.exists('pack.json')) return true;
    if (storage.exists(polymod.PolymodConfig.modMetadataFile)) return false;
    for (folder in ['weeks', 'characters', 'stages', 'custom_events', 'custom_notetypes'])
    {
      if (storage.isDirectory(folder)) return true;
    }
    return false;
  }

  static function readJson(storage:ModStorage, path:String):Dynamic
  {
    try
    {
      final content:Null<String> = storage.getContent(path);
      return content == null ? null : Json.parse(JsonUtil.clean(content));
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  static function join(parts:Array<String>):String
  {
    return [for (part in parts) if (part.length > 0) part].join('/');
  }

  static function listFiles(storage:ModStorage, dir:String, extension:String):Array<String>
  {
    if (!storage.isDirectory(dir)) return [];
    final result:Array<String> = [for (file in storage.readDirectory(dir)) if (file.toLowerCase().endsWith(extension) && storage.isFile(join([dir, file]))) file];
    result.sort(Reflect.compare);
    return result;
  }

  static function signatureOf(storage:ModStorage):String
  {
    final parts:Array<String> = ['v$MARKER_VERSION'];
    final add = (path:String) ->
    {
      if (!storage.exists(path)) return;
      parts.push('$path:${storage.stamp(path)}');
    };
    add('pack.json');
    for (folder in ['characters', 'stages', 'weeks'])
    {
      for (file in listFiles(storage, folder, '.json')) add(join([folder, file]));
    }
    if (storage.isDirectory('data'))
    {
      for (song in storage.readDirectory('data'))
      {
        final songDir:String = join(['data', song]);
        if (!storage.isDirectory(songDir) || song == 'songs' || song == 'characters' || song == 'stages' || song == 'levels') continue;
        for (file in listFiles(storage, songDir, '.json')) add(join([songDir, file]));
      }
    }
    if (storage.isDirectory('songs'))
    {
      for (song in storage.readDirectory('songs'))
      {
        final songDir:String = join(['songs', song]);
        if (storage.isDirectory(songDir)) for (file in storage.readDirectory(songDir)) add(join([songDir, file]));
        else
          add(songDir);
      }
    }
    return haxe.crypto.Md5.encode(parts.join('|'));
  }

  static function convertMod(id:String, storage:ModStorage):Void
  {
    final marker:Dynamic = storage.isFile(MARKER_FILE) ? readJson(storage, MARKER_FILE) : null;
    final signature:String = signatureOf(storage);

    if (marker != null && marker.signature == signature && marker.version == MARKER_VERSION)
    {
      mods.set(id, {
        id: id,
        songs: stringList(marker.songs),
        events: stringList(marker.events),
        noteTypes: stringList(marker.noteTypes)
      });
      return;
    }

    final previous:Array<String> = marker != null && Std.isOfType(marker.files, Array) ? marker.files : [];
    final written:Array<String> = [];
    final write = (relative:String, content:Null<String>) ->
    {
      if (content == null) return;
      storage.write(relative, content);
      written.push(relative);
    };

    final metaPath:String = polymod.PolymodConfig.modMetadataFile;
    final ownsMeta:Bool = !storage.exists(metaPath) || (marker != null && marker.ownsMeta == true);
    if (ownsMeta) write(metaPath, buildMeta(id, storage));

    final hasAtlas = (relative:String) -> storage.exists(relative);

    for (file in listFiles(storage, 'characters', '.json'))
    {
      final charId:String = Path.withoutExtension(file);
      write('gameplay/characters/$charId/$charId.json', PsychDataConverter.character(charId, readJson(storage, join(['characters', file])), hasAtlas));
    }

    final customStages:Array<String> = [];
    for (file in listFiles(storage, 'stages', '.json'))
    {
      final stageId:String = Path.withoutExtension(file);
      customStages.push(stageId);
      write('gameplay/stages/$stageId/$stageId.json', PsychDataConverter.stage(stageId, readJson(storage, join(['stages', file]))));
    }

    final weekSongs:Array<String> = [];
    final weekDifficulties:Map<String, Array<String>> = [];
    for (file in listFiles(storage, 'weeks', '.json'))
    {
      final weekId:String = Path.withoutExtension(file);
      final week:Dynamic = readJson(storage, join(['weeks', file]));
      final difficulties:Array<String> = parseDifficulties(week == null ? null : Reflect.field(week, 'difficulties'));
      if (difficulties.length > 0)
      {
        final rawSongs:Dynamic = Reflect.field(week, 'songs');
        if (Std.isOfType(rawSongs, Array))
        {
          for (entry in (rawSongs : Array<Dynamic>))
          {
            final name:String = Std.isOfType(entry, Array) ? Std.string((entry : Array<Dynamic>)[0]) : Std.string(entry);
            weekDifficulties.set(PsychDataConverter.formatSongPath(name), difficulties);
          }
        }
      }
      final level:Null<String> = PsychDataConverter.level(weekId, week);
      write('ui/story-mode/levels/$weekId.json', level);
      if (level != null)
      {
        final parsed:Dynamic = Json.parse(level);
        for (song in stringList(parsed.songs)) weekSongs.push(song);
      }
    }

    final songs:Array<String> = [];
    final events:Array<String> = [];
    final noteTypes:Array<String> = [];
    if (storage.isDirectory('data'))
    {
      for (folder in storage.readDirectory('data'))
      {
        final songDir:String = join(['data', folder]);
        if (!storage.isDirectory(songDir) || ['songs', 'characters', 'stages', 'levels'].contains(folder)) continue;
        final converted = convertSong(storage, folder, songDir, customStages, weekDifficulties.get(PsychDataConverter.formatSongPath(folder)) ?? []);
        if (converted == null) continue;
        write('gameplay/songs/$folder/$folder-metadata.json', converted.metadata);
        write('gameplay/songs/$folder/$folder-chart.json', converted.chart);
        songs.push(folder);
        for (name in converted.events) if (!events.contains(name)) events.push(name);
        for (name in converted.noteTypes) if (!noteTypes.contains(name)) noteTypes.push(name);
      }
    }

    final loose:Array<String> = [for (song in songs) if (!weekSongs.contains(song)) song];
    if (loose.length > 0)
    {
      final levelId:String = PsychDataConverter.formatSongPath(id) + '-freeplay';
      write('ui/story-mode/levels/$levelId.json', Json.stringify({
        version: '1.0.3',
        name: id,
        titleAsset: 'storymenu/$levelId',
        props: [],
        visible: false,
        songs: loose,
        background: '#F9CF51'
      }, null, '  '));
    }

    for (relative in previous)
    {
      if (!written.contains(relative)) storage.delete(relative);
    }

    final info:PsychModInfo = {
      id: id,
      songs: songs,
      events: events,
      noteTypes: noteTypes
    };
    mods.set(id, info);

    storage.write(MARKER_FILE, Json.stringify({
      version: MARKER_VERSION,
      signature: signatureOf(storage),
      ownsMeta: ownsMeta,
      files: written,
      songs: songs,
      events: events,
      noteTypes: noteTypes
    }, null, '  '));
  }

  static function stringList(value:Dynamic):Array<String>
  {
    if (!Std.isOfType(value, Array)) return [];
    return [for (item in (value : Array<Dynamic>)) Std.string(item)];
  }

  static function buildMeta(id:String, storage:ModStorage):String
  {
    final pack:Dynamic = readJson(storage, 'pack.json');
    final title:String = PsychChartConverter.stringField(pack, 'name', id);
    final description:String = PsychChartConverter.stringField(pack, 'description', 'Psych Engine mod');
    return Json.stringify({
      title: title,
      description: description,
      api_version: PolymodHandler.API_VERSION,
      mod_version: '1.0.0',
      license: '',
      homepage: '',
      contributors: []
    }, null, '  ');
  }

  static function parseDifficulties(value:Dynamic):Array<String>
  {
    if (value == null) return [];
    final parts:Array<String> = Std.isOfType(value, Array) ? [for (item in (value : Array<Dynamic>)) Std.string(item)] : Std.string(value).split(',');
    final result:Array<String> = [];
    for (part in parts)
    {
      final name:String = part.trim().toLowerCase();
      if (name.length > 0 && !result.contains(name)) result.push(name);
    }
    return result;
  }

  static function convertSong(storage:ModStorage, folder:String, songDir:String, customStages:Array<String>, weekOrder:Array<String>)
  {
    final charts:Array<PsychChartFile> = [];
    for (file in listFiles(storage, songDir, '.json'))
    {
      final name:String = Path.withoutExtension(file);
      if (name == 'events') continue;
      var difficulty:Null<String> = null;
      if (name == folder) difficulty = 'normal';
      else if (name.startsWith('$folder-')) difficulty = name.substr(folder.length + 1).toLowerCase();
      if (difficulty == null) continue;
      final data:Dynamic = readJson(storage, join([songDir, file]));
      if (data == null || PsychChartConverter.songBody(data) == null) continue;
      if (Reflect.field(PsychChartConverter.songBody(data), 'notes') == null) continue;
      charts.push({difficulty: difficulty, data: data});
    }
    if (charts.length == 0) return null;
    charts.sort((a, b) ->
    {
      final wa:Int = weekOrder.indexOf(a.difficulty);
      final wb:Int = weekOrder.indexOf(b.difficulty);
      if (wa >= 0 && wb >= 0) return wa - wb;
      if (wa >= 0) return -1;
      if (wb >= 0) return 1;
      final ia:Int = DIFFICULTY_ORDER.indexOf(a.difficulty);
      final ib:Int = DIFFICULTY_ORDER.indexOf(b.difficulty);
      if (ia >= 0 && ib >= 0) return ia - ib;
      if (ia >= 0) return -1;
      if (ib >= 0) return 1;
      return Reflect.compare(a.difficulty, b.difficulty);
    });
    final normalIndex:Int = [for (chart in charts) chart.difficulty].indexOf('normal');
    if (normalIndex > 0 && weekOrder.length == 0) charts.unshift(charts.splice(normalIndex, 1)[0]);

    final extraEvents:Array<Dynamic> = [];
    final eventsPath:String = join([songDir, 'events.json']);
    if (storage.isFile(eventsPath))
    {
      final body:Dynamic = PsychChartConverter.songBody(readJson(storage, eventsPath));
      final list:Dynamic = body == null ? null : Reflect.field(body, 'events');
      if (Std.isOfType(list, Array)) for (entry in (list : Array<Dynamic>)) extraEvents.push(entry);
      final sections:Dynamic = body == null ? null : Reflect.field(body, 'notes');
      if (Std.isOfType(sections, Array))
      {
        for (section in (sections : Array<Dynamic>))
        {
          final notes:Dynamic = section == null ? null : Reflect.field(section, 'sectionNotes');
          if (!Std.isOfType(notes, Array)) continue;
          for (note in (notes : Array<Dynamic>))
          {
            if (Std.isOfType(note, Array) && (note : Array<Dynamic>).length > 2 && PsychChartConverter.toFloat((note : Array<Dynamic>)[1], 0) < 0)
            {
              final entry:Array<Dynamic> = note;
              extraEvents.push([entry[0], [[entry[2], entry[3], entry[4]]]]);
            }
          }
        }
      }
    }

    final audioDir:String = join(['songs', folder]);
    final split:Bool = storage.isFile(join([audioDir, 'Voices-Player.ogg']));
    final vocals = {
      player: storage.isFile(join([audioDir, 'Voices-Opponent.ogg'])),
      split: split,
      single: storage.isFile(join([audioDir, 'Voices.ogg']))
    };
    return PsychChartConverter.convert(folder, charts, extraEvents, vocals, customStages);
  }

  public static function allEventNames():Array<String>
  {
    final result:Array<String> = [];
    for (mod in mods) for (name in mod.events) if (!result.contains(name)) result.push(name);
    return result;
  }
}
#end
