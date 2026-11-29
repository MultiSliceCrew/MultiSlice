package funkin.modding.psych;

#if sys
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
      final dir:String = Path.join([modRoot, entry]);
      if (!FileSystem.isDirectory(dir) || !isPsychMod(dir)) continue;
      try
      {
        convertMod(entry, dir);
      }
      catch (e:Dynamic)
      {
        lime.utils.Log.warn('Could not convert the Psych Engine mod $entry: $e');
      }
    }
  }

  public static function isPsychMod(dir:String):Bool
  {
    if (FileSystem.exists(Path.join([dir, MARKER_FILE]))) return true;
    if (FileSystem.exists(Path.join([dir, 'pack.json']))) return true;
    if (FileSystem.exists(Path.join([dir, polymod.PolymodConfig.modMetadataFile]))) return false;
    for (folder in ['weeks', 'characters', 'stages', 'custom_events', 'custom_notetypes'])
    {
      if (FileSystem.exists(Path.join([dir, folder])) && FileSystem.isDirectory(Path.join([dir, folder]))) return true;
    }
    return false;
  }

  static function readJson(path:String):Dynamic
  {
    try
    {
      return Json.parse(JsonUtil.clean(File.getContent(path)));
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  static function listFiles(dir:String, extension:String):Array<String>
  {
    if (!FileSystem.exists(dir) || !FileSystem.isDirectory(dir)) return [];
    final result:Array<String> = [for (file in FileSystem.readDirectory(dir)) if (file.toLowerCase().endsWith(extension)) file];
    result.sort(Reflect.compare);
    return result;
  }

  static function signatureOf(dir:String):String
  {
    final parts:Array<String> = ['v$MARKER_VERSION'];
    final add = (path:String) ->
    {
      if (!FileSystem.exists(path)) return;
      final stat = FileSystem.stat(path);
      parts.push('$path:${stat.size}:${stat.mtime.getTime()}');
    };
    add(Path.join([dir, 'pack.json']));
    for (folder in ['characters', 'stages', 'weeks'])
    {
      for (file in listFiles(Path.join([dir, folder]), '.json')) add(Path.join([dir, folder, file]));
    }
    final dataDir:String = Path.join([dir, 'data']);
    if (FileSystem.exists(dataDir) && FileSystem.isDirectory(dataDir))
    {
      for (song in FileSystem.readDirectory(dataDir))
      {
        final songDir:String = Path.join([dataDir, song]);
        if (!FileSystem.isDirectory(songDir) || song == 'songs' || song == 'characters' || song == 'stages' || song == 'levels') continue;
        for (file in listFiles(songDir, '.json')) add(Path.join([songDir, file]));
      }
    }
    final songsDir:String = Path.join([dir, 'songs']);
    if (FileSystem.exists(songsDir) && FileSystem.isDirectory(songsDir))
    {
      for (song in FileSystem.readDirectory(songsDir)) add(Path.join([songsDir, song]));
    }
    return haxe.crypto.Md5.encode(parts.join('|'));
  }

  static function convertMod(id:String, dir:String):Void
  {
    final markerPath:String = Path.join([dir, MARKER_FILE]);
    final marker:Dynamic = FileSystem.exists(markerPath) ? readJson(markerPath) : null;
    final signature:String = signatureOf(dir);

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
      final path:String = Path.join([dir, relative]);
      FileSystem.createDirectory(Path.directory(path));
      if (!FileSystem.exists(path) || File.getContent(path) != content) File.saveContent(path, content);
      written.push(relative);
    };

    final metaPath:String = Path.join([dir, polymod.PolymodConfig.modMetadataFile]);
    final ownsMeta:Bool = !FileSystem.exists(metaPath) || (marker != null && marker.ownsMeta == true);
    if (ownsMeta) write(polymod.PolymodConfig.modMetadataFile, buildMeta(id, dir));

    final hasAtlas = (relative:String) -> FileSystem.exists(Path.join([dir, relative]));

    for (file in listFiles(Path.join([dir, 'characters']), '.json'))
    {
      final charId:String = Path.withoutExtension(file);
      write('gameplay/characters/$charId/$charId.json', PsychDataConverter.character(charId, readJson(Path.join([dir, 'characters', file])), hasAtlas));
    }

    final customStages:Array<String> = [];
    for (file in listFiles(Path.join([dir, 'stages']), '.json'))
    {
      final stageId:String = Path.withoutExtension(file);
      customStages.push(stageId);
      write('gameplay/stages/$stageId/$stageId.json', PsychDataConverter.stage(stageId, readJson(Path.join([dir, 'stages', file]))));
    }

    final weekSongs:Array<String> = [];
    final weekDifficulties:Map<String, Array<String>> = [];
    for (file in listFiles(Path.join([dir, 'weeks']), '.json'))
    {
      final weekId:String = Path.withoutExtension(file);
      final week:Dynamic = readJson(Path.join([dir, 'weeks', file]));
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
    final dataDir:String = Path.join([dir, 'data']);
    if (FileSystem.exists(dataDir) && FileSystem.isDirectory(dataDir))
    {
      for (folder in FileSystem.readDirectory(dataDir))
      {
        final songDir:String = Path.join([dataDir, folder]);
        if (!FileSystem.isDirectory(songDir) || ['songs', 'characters', 'stages', 'levels'].contains(folder)) continue;
        final converted = convertSong(folder, songDir, dir, customStages, weekDifficulties.get(PsychDataConverter.formatSongPath(folder)) ?? []);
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
      if (written.contains(relative)) continue;
      final path:String = Path.join([dir, relative]);
      if (FileSystem.exists(path) && !FileSystem.isDirectory(path)) FileSystem.deleteFile(path);
    }

    final info:PsychModInfo = {
      id: id,
      songs: songs,
      events: events,
      noteTypes: noteTypes
    };
    mods.set(id, info);

    File.saveContent(markerPath, Json.stringify({
      version: MARKER_VERSION,
      signature: signatureOf(dir),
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

  static function buildMeta(id:String, dir:String):String
  {
    final pack:Dynamic = readJson(Path.join([dir, 'pack.json']));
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

  static function convertSong(folder:String, songDir:String, modDir:String, customStages:Array<String>, weekOrder:Array<String>)
  {
    final charts:Array<PsychChartFile> = [];
    for (file in listFiles(songDir, '.json'))
    {
      final name:String = Path.withoutExtension(file);
      if (name == 'events') continue;
      var difficulty:Null<String> = null;
      if (name == folder) difficulty = 'normal';
      else if (name.startsWith('$folder-')) difficulty = name.substr(folder.length + 1).toLowerCase();
      if (difficulty == null) continue;
      final data:Dynamic = readJson(Path.join([songDir, file]));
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
    final eventsPath:String = Path.join([songDir, 'events.json']);
    if (FileSystem.exists(eventsPath))
    {
      final body:Dynamic = PsychChartConverter.songBody(readJson(eventsPath));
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

    final audioDir:String = Path.join([modDir, 'songs', folder]);
    final split:Bool = FileSystem.exists(Path.join([audioDir, 'Voices-Player.ogg']));
    final vocals = {
      player: FileSystem.exists(Path.join([audioDir, 'Voices-Opponent.ogg'])),
      split: split,
      single: FileSystem.exists(Path.join([audioDir, 'Voices.ogg']))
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
