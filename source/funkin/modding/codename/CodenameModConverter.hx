package funkin.modding.codename;

#if sys
import funkin.modding.archive.ArchiveMods;
import funkin.modding.archive.DirectoryStorage;
import funkin.modding.archive.ModStorage;
import funkin.modding.codename.CodenameChartConverter.CodenameChartFile;
import funkin.modding.psych.ModIdClaims;
import funkin.modding.psych.ModIdClaims.ModIdRenames;
import funkin.modding.psych.PsychDataConverter;
import funkin.util.file.JsonUtil;
import haxe.Json;
import haxe.io.Path;
import sys.FileSystem;

using StringTools;

class CodenameModConverter
{
  public static final MARKER_FILE:String = '_multislice_codename.json';

  static final MARKER_VERSION:Int = 3;

  static final DIFFICULTY_ORDER:Array<String> = ['easy', 'normal', 'hard', 'erect', 'nightmare'];

  static final FREEPLAY_LIST:String = 'data/freeplaySonglist.txt';

  static final AUDIO_EXTENSIONS:Array<String> = ['.ogg', '.mp3', '.wav'];

  public static function registerClaims(modRoot:String):Void
  {
    if (!FileSystem.exists(modRoot) || !FileSystem.isDirectory(modRoot)) return;
    for (entry in FileSystem.readDirectory(modRoot))
    {
      if (entry.startsWith('.')) continue;
      final dir:String = Path.join([modRoot, entry]);
      if (!FileSystem.isDirectory(dir)) continue;
      final storage:DirectoryStorage = new DirectoryStorage(dir);
      if (storage.isFile(MARKER_FILE)) ModIdClaims.registerMarker(entry, storage.getContent(MARKER_FILE));
    }
    for (mount in ArchiveMods.mounts)
    {
      if (mount.isFile(MARKER_FILE)) ModIdClaims.registerMarker(mount.id, mount.getContent(MARKER_FILE));
    }
  }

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
    if (!isCodenameStorage(storage)) return;
    try
    {
      convertMod(id, storage);
    }
    catch (e:Dynamic)
    {
      lime.utils.Log.warn('Could not convert the Codename Engine mod $id: $e');
    }
  }

  public static function isCodenameMod(dir:String):Bool
  {
    return isCodenameStorage(new DirectoryStorage(dir));
  }

  public static function isCodenameStorage(storage:ModStorage):Bool
  {
    if (storage.exists(polymod.mods.ModManifest.file)) return false;
    if (funkin.modding.nightmarevision.NightmareVisionMod.isStorage(storage)) return false;
    if (storage.exists(MARKER_FILE)) return true;
    if (storage.exists(polymod.PolymodConfig.modMetadataFile)) return false;
    if (listFiles(storage, 'data/characters', '.xml').length > 0) return true;
    if (listFiles(storage, 'data/stages', '.xml').length > 0) return true;
    if (storage.isDirectory('data/weeks/weeks')) return true;
    if (storage.isFile('data/global.hx')) return true;
    if (storage.isDirectory('songs'))
    {
      for (song in storage.readDirectory('songs'))
      {
        if (storage.isDirectory(join(['songs', song, 'charts']))) return true;
      }
    }
    return false;
  }

  static function join(parts:Array<String>):String
  {
    return [for (part in parts) if (part.length > 0) part].join('/');
  }

  static function listFiles(storage:ModStorage, dir:String, extension:String):Array<String>
  {
    if (!storage.isDirectory(dir)) return [];
    final result:Array<String> = [
      for (file in storage.readDirectory(dir))
        if (file.toLowerCase().endsWith(extension) && storage.isFile(join([dir, file]))) file
    ];
    result.sort(Reflect.compare);
    return result;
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

  static function signatureOf(storage:ModStorage):String
  {
    final parts:Array<String> = ['v$MARKER_VERSION'];
    final add = (path:String) -> if (storage.exists(path)) parts.push('$path:${storage.stamp(path)}');
    for (folder in ['data/characters', 'data/stages', 'data/weeks/weeks'])
    {
      for (file in listFiles(storage, folder, '.xml')) add(join([folder, file]));
    }
    add('data/weeks/weeks.txt');
    add(FREEPLAY_LIST);
    if (storage.isDirectory('songs'))
    {
      for (song in storage.readDirectory('songs'))
      {
        final songDir:String = join(['songs', song]);
        if (!storage.isDirectory(songDir)) continue;
        add(join([songDir, 'meta.json']));
        add(join([songDir, 'events.json']));
        for (file in listFiles(storage, join([songDir, 'charts']), '.json')) add(join([songDir, 'charts', file]));
        final audioDir:String = join([songDir, 'song']);
        if (storage.isDirectory(audioDir)) for (file in storage.readDirectory(audioDir)) add(join([audioDir, file]));
      }
    }
    return haxe.crypto.Md5.encode(parts.join('|'));
  }

  static function freeplayList(storage:ModStorage):Array<String>
  {
    if (!storage.isFile(FREEPLAY_LIST)) return [];
    final result:Array<String> = [];
    for (line in storage.getContent(FREEPLAY_LIST).split('\n'))
    {
      var name:String = line.trim();
      final comment:Int = name.indexOf('//');
      if (comment >= 0) name = name.substr(0, comment).trim();
      if (name.length == 0 || name.startsWith('#')) continue;
      final colon:Int = name.indexOf(':');
      if (colon > 0) name = name.substr(0, colon).trim();
      result.push(name);
    }
    return result;
  }

  static function stringList(value:Dynamic):Array<String>
  {
    if (!Std.isOfType(value, Array)) return [];
    return [for (item in (value : Array<Dynamic>)) Std.string(item)];
  }

  static function restore(marker:Dynamic):Void
  {
    final songs:Dynamic = Reflect.field(marker, 'songInfo');
    if (songs == null) return;
    for (songId in Reflect.fields(songs))
    {
      final info:Dynamic = Reflect.field(songs, songId);
      CodenameSongs.register(songId, 'songs/' + Std.string(Reflect.field(info, 'folder')) + '/song');
      CodenameSongs.setInfo(songId, {
        folder: Std.string(Reflect.field(info, 'folder')),
        stage: Std.string(Reflect.field(info, 'stage') ?? ''),
        noteTypes: stringList(Reflect.field(info, 'noteTypes')),
        events: stringList(Reflect.field(info, 'events'))
      });
    }
    final characters:Dynamic = Reflect.field(marker, 'renamedCharacters');
    if (Std.isOfType(characters, Array))
    {
      for (entry in (characters : Array<Dynamic>))
        CodenameSongs.originalCharacters.set(Std.string(Reflect.field(entry, 'id')), Std.string(Reflect.field(entry, 'original')));
    }
    final stages:Dynamic = Reflect.field(marker, 'stageScripts');
    if (stages != null)
    {
      for (stageId in Reflect.fields(stages)) CodenameSongs.stageScripts.set(stageId, stringList(Reflect.field(stages, stageId)));
    }
  }

  static function convertMod(id:String, storage:ModStorage):Void
  {
    final marker:Dynamic = storage.isFile(MARKER_FILE) ? readJson(storage, MARKER_FILE) : null;
    final signature:String = signatureOf(storage);

    if (marker != null && marker.signature == signature && marker.version == MARKER_VERSION)
    {
      restore(marker);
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

    final hasAsset = (relative:String) -> storage.exists(relative);
    final renames:ModIdRenames = ModIdClaims.emptyRenames();

    for (file in listFiles(storage, 'data/characters', '.xml'))
    {
      final charId:String = Path.withoutExtension(file);
      final claimed:String = ModIdClaims.claim(CHARACTER, charId, id, previous);
      if (claimed != charId) renames.characters.set(charId, claimed);
      write('gameplay/characters/$claimed/$claimed.json', CodenameDataConverter.character(claimed, storage.getContent(join(['data/characters', file])), hasAsset));
    }

    final customStages:Array<String> = [];
    final pixelStages:Array<String> = [];
    final stageScripts:Dynamic = {};
    for (file in listFiles(storage, 'data/stages', '.xml'))
    {
      final stageId:String = Path.withoutExtension(file);
      final converted = CodenameDataConverter.stage(stageId, storage.getContent(join(['data/stages', file])), hasAsset);
      if (converted == null) continue;
      customStages.push(stageId);
      if (converted.pixel) pixelStages.push(stageId);
      if (converted.scripts.length > 0)
      {
        Reflect.setField(stageScripts, stageId, converted.scripts);
        CodenameSongs.stageScripts.set(stageId, converted.scripts);
      }
      final claimed:String = ModIdClaims.claim(STAGE, stageId, id, previous);
      if (claimed != stageId) renames.stages.set(stageId, claimed);
      write('gameplay/stages/$claimed/$claimed.json', converted.json);
    }

    final weekOrder:Array<String> = [];
    final orderText:Null<String> = storage.isFile('data/weeks/weeks.txt') ? storage.getContent('data/weeks/weeks.txt') : null;
    if (orderText != null)
    {
      for (line in orderText.split('\n'))
      {
        final name:String = line.trim();
        if (name.length > 0 && !name.startsWith('#')) weekOrder.push(name);
      }
    }
    final weekFiles:Array<String> = [for (file in listFiles(storage, 'data/weeks/weeks', '.xml')) Path.withoutExtension(file)];
    weekFiles.sort((a, b) ->
    {
      final ia:Int = weekOrder.indexOf(a);
      final ib:Int = weekOrder.indexOf(b);
      if (ia >= 0 && ib >= 0) return ia - ib;
      if (ia >= 0) return -1;
      if (ib >= 0) return 1;
      return Reflect.compare(a, b);
    });

    final weekSongs:Array<String> = [];
    final levelFiles:Array<{path:String, content:String}> = [];
    final weekDifficulties:Map<String, Array<String>> = [];
    var weekIndex:Int = 0;
    for (weekId in weekFiles)
    {
      final level = CodenameDataConverter.level(weekId, storage.getContent(join(['data/weeks/weeks', '$weekId.xml'])), PsychDataConverter.formatSongPath);
      if (level == null) continue;
      final levelId:String = ModIdClaims.claim(LEVEL, '${PsychDataConverter.formatSongPath(id)}-${StringTools.lpad(Std.string(weekIndex++), '0', 2)}-$weekId', id, previous);
      levelFiles.push({path: 'ui/story-mode/levels/$levelId.json', content: level.json});
      for (song in level.songs)
      {
        weekSongs.push(song);
        if (level.difficulties.length > 0) weekDifficulties.set(song, level.difficulties);
      }
    }

    final songs:Array<String> = [];
    final convertedIds:Array<String> = [];
    final songInfo:Dynamic = {};
    if (storage.isDirectory('songs'))
    {
      final folders:Array<String> = storage.readDirectory('songs');
      folders.sort(Reflect.compare);
      for (folder in folders)
      {
        final songDir:String = join(['songs', folder]);
        if (!storage.isDirectory(join([songDir, 'charts']))) continue;
        final baseId:String = PsychDataConverter.formatSongPath(folder);
        final converted = convertSong(storage, baseId, folder, songDir, customStages, pixelStages, weekDifficulties.get(baseId) ?? []);
        if (converted == null) continue;
        final songId:String = ModIdClaims.claim(SONG, baseId, id, previous);
        if (songId != baseId) renames.songs.set(baseId, songId);
        final remapped = ModIdClaims.remapSong(converted.song.metadata, converted.song.chart, renames);
        write('gameplay/songs/$songId/$songId-metadata.json', remapped.metadata);
        write('gameplay/songs/$songId/$songId-chart.json', remapped.chart);
        songs.push(songId);
        convertedIds.push(baseId);
        CodenameSongs.register(songId, 'songs/$folder/song');
        final info = {
          folder: folder,
          stage: converted.stage,
          noteTypes: converted.rawNoteTypes,
          events: converted.song.events
        };
        CodenameSongs.setInfo(songId, info);
        Reflect.setField(songInfo, songId, info);
      }
    }

    for (original => claimed in renames.characters) CodenameSongs.originalCharacters.set(claimed, original);
    for (level in levelFiles) write(level.path, ModIdClaims.remapLevel(level.content, renames.songs));

    final loose:Array<String> = [for (song in convertedIds) if (!weekSongs.contains(song)) renames.songs.get(song) ?? song];
    final listed:Array<String> = freeplayList(storage);
    if (listed.length > 0)
    {
      final ordered:Array<String> = [];
      for (name in listed)
      {
        final base:String = PsychDataConverter.formatSongPath(name);
        if (!convertedIds.contains(base) || weekSongs.contains(base)) continue;
        final claimed:String = renames.songs.get(base) ?? base;
        if (!ordered.contains(claimed)) ordered.push(claimed);
      }
      for (song in loose)
        if (!ordered.contains(song)) ordered.push(song);
      loose.resize(0);
      for (song in ordered) loose.push(song);
    }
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

    storage.write(MARKER_FILE, Json.stringify({
      version: MARKER_VERSION,
      signature: signatureOf(storage),
      ownsMeta: ownsMeta,
      files: written,
      songs: songs,
      songInfo: songInfo,
      renamedCharacters: [for (original => claimed in renames.characters) {id: claimed, original: original}],
      stageScripts: stageScripts
    }, null, '  '));
  }

  static function buildMeta(id:String, storage:ModStorage):String
  {
    var title:String = id;
    var description:String = 'Codename Engine mod';
    final config:Null<String> = storage.isFile('data/config/modpack.ini') ? storage.getContent('data/config/modpack.ini') : null;
    if (config != null)
    {
      for (line in config.split('\n'))
      {
        final split:Int = line.indexOf('=');
        if (split <= 0) continue;
        final key:String = line.substr(0, split).trim().toLowerCase();
        final value:String = line.substr(split + 1).trim();
        if (key == 'title' || key == 'name') title = value;
        if (key == 'description') description = value;
      }
    }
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

  static function convertSong(storage:ModStorage, songId:String, folder:String, songDir:String, customStages:Array<String>, pixelStages:Array<String>,
      weekOrder:Array<String>)
  {
    final meta:Dynamic = readJson(storage, join([songDir, 'meta.json'])) ?? {};
    final charts:Array<CodenameChartFile> = [];
    for (file in listFiles(storage, join([songDir, 'charts']), '.json'))
    {
      final data:Dynamic = readJson(storage, join([songDir, 'charts', file]));
      if (data == null || !Std.isOfType(Reflect.field(data, 'strumLines'), Array)) continue;
      charts.push({difficulty: Path.withoutExtension(file).toLowerCase(), data: data});
    }
    if (charts.length == 0) return null;

    final metaOrder:Array<String> = [for (item in stringList(Reflect.field(meta, 'difficulties'))) item.toLowerCase()];
    final order:Array<String> = weekOrder.length > 0 ? weekOrder : metaOrder;
    charts.sort((a, b) ->
    {
      final wa:Int = order.indexOf(a.difficulty);
      final wb:Int = order.indexOf(b.difficulty);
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

    final globalEvents:Array<Dynamic> = [];
    final eventsFile:Dynamic = readJson(storage, join([songDir, 'events.json']));
    final eventList:Dynamic = eventsFile == null ? null : Reflect.field(eventsFile, 'events');
    if (Std.isOfType(eventList, Array)) for (event in (eventList : Array<Dynamic>)) globalEvents.push(event);

    final audioDir:String = join([songDir, 'song']);
    var single:Bool = false;
    final suffixes:Array<String> = [];
    if (storage.isDirectory(audioDir))
    {
      for (file in storage.readDirectory(audioDir))
      {
        final lower:String = file.toLowerCase();
        if (!AUDIO_EXTENSIONS.exists(ext -> lower.endsWith(ext))) continue;
        final name:String = Path.withoutExtension(file);
        if (name == 'Voices') single = true;
        else if (name.startsWith('Voices-'))
        {
          final suffix:String = name.substr(7);
          if (!suffixes.contains(suffix)) suffixes.push(suffix);
        }
      }
    }

    final converted = CodenameChartConverter.convert(songId, meta, charts, globalEvents, {single: single, suffixes: suffixes}, customStages, pixelStages);
    if (converted == null) return null;
    final rawNoteTypes:Array<String> = [];
    for (chart in charts)
    {
      for (name in stringList(Reflect.field(chart.data, 'noteTypes')))
        if (!rawNoteTypes.contains(name)) rawNoteTypes.push(name);
    }
    return {
      song: converted,
      stage: Std.string(Reflect.field(CodenameChartConverter.mainChart(charts).data, 'stage') ?? 'stage'),
      rawNoteTypes: rawNoteTypes
    };
  }
}
#end
