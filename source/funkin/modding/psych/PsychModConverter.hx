package funkin.modding.psych;

#if sys
import funkin.modding.archive.ArchiveMods;
import funkin.modding.archive.DirectoryStorage;
import funkin.modding.archive.ModStorage;
import funkin.modding.psych.ModIdClaims.ModIdRenames;
import funkin.modding.psych.PsychChartConverter.PsychChartFile;
import funkin.util.file.JsonUtil;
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
  @:optional var noteSkins:Map<String, String>;
}

class PsychModConverter
{
  public static final MARKER_FILE:String = '_multislice_psych.json';

  static final MARKER_VERSION:Int = 20;

  static final DIFFICULTY_ORDER:Array<String> = ['easy', 'normal', 'hard', 'erect', 'nightmare'];

  public static var mods(default, null):Map<String, PsychModInfo> = [];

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
    final rootStorage:DirectoryStorage = new DirectoryStorage(modRoot);
    if (rootStorage.isFile(MARKER_FILE)) ModIdClaims.registerMarker(funkin.modding.core.RootMod.DIR, rootStorage.getContent(MARKER_FILE));
  }

  public static function convertAll(modRoot:String):Void
  {
    if (!FileSystem.exists(modRoot) || !FileSystem.isDirectory(modRoot)) return;
    for (entry in FileSystem.readDirectory(modRoot))
    {
      if (entry.startsWith('.') || entry.toLowerCase() == 'easy') continue;
      final dir:String = Path.join([modRoot, entry]);
      if (!FileSystem.isDirectory(dir)) continue;
      convertSafely(entry, new DirectoryStorage(dir));
    }
    for (mount in ArchiveMods.mounts) convertSafely(mount.id, mount);
    if (funkin.modding.core.RootMod.hasContent(modRoot)) convertSafely(funkin.modding.core.RootMod.DIR, new DirectoryStorage(modRoot));
  }

  static function convertSafely(id:String, storage:ModStorage):Void
  {
    final nightmareVision:Bool = funkin.modding.nightmarevision.NightmareVisionMod.isStorage(storage);
    funkin.modding.nightmarevision.NightmareVisionMod.remember(id, nightmareVision);
    if (nightmareVision) storage = new funkin.modding.nightmarevision.NightmareVisionMod.NightmareVisionStorage(storage);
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
    if (storage.exists(polymod.mods.ModManifest.file)) return false;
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
      return content == null ? null : JsonUtil.parseLenient(content);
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
    add('weeks/weekList.txt');
    for (file in listFiles(storage, 'images/menucharacters', '.json')) add(join(['images/menucharacters', file]));
    for (file in listFiles(storage, 'images/noteSplashes', '.json')) add(join(['images/noteSplashes', file]));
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
      restoreSongs(marker);
      mods.set(id, {
        id: id,
        songs: stringList(marker.songs),
        events: stringList(marker.events),
        noteTypes: stringList(marker.noteTypes),
        noteSkins: skinMap(marker.noteSkins)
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
    final readText = (relative:String) -> storage.isFile(relative) ? storage.getContent(relative) : null;
    final scopeImage = (path:String) ->
    {
      if (!funkin.modding.core.ModScope.isolateAssets || path == null || path.length == 0) return path;
      final own:Bool = storage.exists('images/$path.png') || storage.exists('images/$path/Animation.json') || storage.exists('images/$path/spritemap1.png');
      return own ? polymod.backends.PolymodAssetLibrary.SCOPE_MARK + id + '/' + path : path;
    };
    PsychDataConverter.clearCache();
    final renames:ModIdRenames = ModIdClaims.emptyRenames();

    for (file in listFiles(storage, 'characters', '.json'))
    {
      final charId:String = Path.withoutExtension(file);
      final claimed:String = ModIdClaims.claim(CHARACTER, charId, id, previous);
      if (claimed != charId) renames.characters.set(charId, claimed);
      write('gameplay/characters/$claimed/$claimed.json', PsychDataConverter.character(claimed, readJson(storage, join(['characters', file])), hasAtlas, readText, scopeImage));
    }

    final characterNames:Array<String> = [for (file in listFiles(storage, 'characters', '.json')) Path.withoutExtension(file)];
    final skins = funkin.play.character.skins.CharacterSkins.detect(characterNames);
    if (skins.length > 0)
    {
      write('${funkin.play.character.skins.CharacterSkins.DATA_PATH}${ModIdClaims.slug(id)}.json',
        funkin.play.character.skins.CharacterSkins.serialize(id, skins, name -> renames.characters.get(name) ?? name));
    }

    final customStages:Array<String> = [];
    final pixelStages:Array<String> = ['school', 'schoolEvil'];
    for (file in listFiles(storage, 'stages', '.json'))
    {
      final stageId:String = Path.withoutExtension(file);
      customStages.push(stageId);
      final stageRaw:Dynamic = readJson(storage, join(['stages', file]));
      if (PsychDataConverter.isPixelStage(stageRaw)) pixelStages.push(stageId);
      else pixelStages.remove(stageId);
      final claimed:String = ModIdClaims.claim(STAGE, stageId, id, previous);
      if (claimed != stageId) renames.stages.set(stageId, claimed);
      write('gameplay/stages/$claimed/$claimed.json', PsychDataConverter.stage(claimed, stageRaw));
    }

    final noteStyles:Map<String, Null<String>> = [];
    final noteSkins:Map<String, String> = [];
    final noteStyleFor = (skin:String, keepColors:Bool) ->
    {
      final key:String = skin + (keepColors ? '' : '|fixed');
      if (noteStyles.exists(key)) return noteStyles.get(key);
      final built:Null<String> = buildNoteStyle(storage, id, skin, keepColors);
      var styleId:Null<String> = null;
      if (built != null)
      {
        final base:String = 'psych-${ModIdClaims.slug(id)}' + (Path.withoutDirectory(skin) == 'NOTE_assets' ? '' : '-${ModIdClaims.slug(Path.withoutDirectory(skin))}')
          + (keepColors ? '' : '-fixed');
        styleId = ModIdClaims.claim(NOTE_STYLE, base, id, previous);
        write('gameplay/notestyles/$styleId/$styleId.json', built);
        if (keepColors || !noteSkins.exists(skin)) noteSkins.set(skin, styleId);
      }
      noteStyles.set(key, styleId);
      return styleId;
    };
    final defaultSkin:Null<String> = findDefaultSkin(storage);

    final weekSongs:Array<String> = [];
    final levelFiles:Array<{path:String, content:Null<String>}> = [];
    final weekDifficulties:Map<String, Array<String>> = [];
    final weekIcons:Map<String, String> = [];
    final levelIds:Map<String, String> = [];
    final weekOrder:Array<String> = weekList(storage);
    for (file in listFiles(storage, 'weeks', '.json'))
    {
      final weekId:String = Path.withoutExtension(file);
      final week:Dynamic = readJson(storage, join(['weeks', file]));
      final weekSongList:Dynamic = week == null ? null : Reflect.field(week, 'songs');
      if (Std.isOfType(weekSongList, Array))
      {
        for (entry in (weekSongList : Array<Dynamic>))
        {
          if (!Std.isOfType(entry, Array) || (entry : Array<Dynamic>).length < 2) continue;
          final icon:String = Std.string((entry : Array<Dynamic>)[1]).trim();
          final songKey:String = PsychDataConverter.formatSongPath(Std.string((entry : Array<Dynamic>)[0]));
          if (icon.length > 0 && icon != 'null' && !weekIcons.exists(songKey)) weekIcons.set(songKey, icon);
        }
      }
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
      final level:Null<String> = PsychDataConverter.level(weekId, week, name -> readMenuCharacter(storage, name));
      final levelId:String = ModIdClaims.claim(LEVEL, weekId, id, previous);
      levelIds.set(weekId, levelId);
      levelFiles.push({path: 'ui/story-mode/levels/$levelId.json', content: withSortKey(level, id, weekOrder.indexOf(weekId))});
      if (level != null)
      {
        final parsed:Dynamic = Json.parse(level);
        for (song in stringList(parsed.songs)) weekSongs.push(song);
      }
    }

    final songs:Array<String> = [];
    final songFolders:Array<{id:String, folder:String, audio:String}> = [];
    final convertedFolders:Array<String> = [];
    final events:Array<String> = [];
    final noteTypes:Array<String> = [];
    if (storage.isDirectory('data'))
    {
      for (folder in storage.readDirectory('data'))
      {
        final songDir:String = join(['data', folder]);
        if (!storage.isDirectory(songDir) || ['songs', 'characters', 'stages', 'levels'].contains(folder)) continue;
        final converted = convertSong(storage, folder, songDir, customStages, pixelStages, weekDifficulties.get(PsychDataConverter.formatSongPath(folder)) ?? []);
        if (converted == null) continue;
        final songKey:String = PsychDataConverter.formatSongPath(folder);
        final songId:String = ModIdClaims.claim(SONG, songKey, id, previous);
        if (songId != songKey) renames.songs.set(songKey, songId);
        if (songId != folder || converted.audioFolder != folder)
        {
          songFolders.push({id: songId, folder: folder, audio: converted.audioFolder});
          funkin.modding.codename.CodenameSongs.register(songId, 'songs/${converted.audioFolder}');
          funkin.modding.codename.CodenameSongs.originalSongs.set(songId.toLowerCase(), folder);
        }
        final remapped = ModIdClaims.remapSong(converted.metadata, converted.chart, renames);
        var metadata:Null<String> = remapped.metadata;
        final skin:String = converted.arrowSkin;
        if (!skin.toLowerCase().contains('pixel'))
        {
          final chosen:Null<String> = skin.length > 0 && hasAtlas('images/$skin.png') && hasAtlas('images/$skin.xml') ? skin : defaultSkin;
          final styleId:Null<String> = chosen == null ? null : noteStyleFor(chosen, !converted.disableNoteRGB);
          if (styleId != null) metadata = setNoteStyle(metadata, styleId);
        }
        final weekIcon:Null<String> = weekIcons.get(PsychDataConverter.formatSongPath(folder));
        if (weekIcon != null) metadata = setPlayDataField(metadata, 'freeplayIcon', weekIcon);
        write('gameplay/songs/$songId/$songId-metadata.json', metadata);
        write('gameplay/songs/$songId/$songId-chart.json', remapped.chart);
        write('gameplay/songs/$songId/$songId${PsychSong.SUFFIX}.json', converted.info);
        songs.push(songId);
        convertedFolders.push(songKey);
        for (name in converted.events) if (!events.contains(name)) events.push(name);
        for (name in converted.noteTypes) if (!noteTypes.contains(name)) noteTypes.push(name);
      }
    }

    for (level in levelFiles) write(level.path, remapUnlock(ModIdClaims.remapLevel(level.content, renames.songs), levelIds));

    for (skin in findNoteSkins(storage))
    {
      if (!noteSkins.exists(skin)) noteStyleFor(skin, true);
    }

    final loose:Array<String> = [for (folder in convertedFolders) if (!weekSongs.contains(folder)) renames.songs.get(folder) ?? folder];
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
      noteTypes: noteTypes,
      noteSkins: noteSkins
    };
    mods.set(id, info);

    storage.write(MARKER_FILE, Json.stringify({
      version: MARKER_VERSION,
      signature: signatureOf(storage),
      ownsMeta: ownsMeta,
      files: written,
      renamedSongs: songFolders,
      songs: songs,
      events: events,
      noteTypes: noteTypes,
      noteSkins: [for (skin => style in noteSkins) {skin: skin, style: style}]
    }, null, '  '));
  }

  static function weekList(storage:ModStorage):Array<String>
  {
    final path:String = 'weeks/weekList.txt';
    final content:Null<String> = storage.isFile(path) ? storage.getContent(path) : null;
    return content == null ? [] : [for (line in content.split('\n')) if (line.trim().length > 0) line.trim()];
  }

  static function withSortKey(level:Null<String>, modId:String, index:Int):Null<String>
  {
    if (level == null || index < 0) return level;
    final data:Dynamic = Json.parse(level);
    Reflect.setField(data, 'sortKey', '$modId ' + StringTools.lpad(Std.string(index), '0', 4));
    return Json.stringify(data, null, '  ');
  }

  static function readMenuCharacter(storage:ModStorage, name:String):Dynamic
  {
    final path:String = 'images/menucharacters/$name.json';
    final raw:Dynamic = storage.isFile(path) ? readJson(storage, path) : null;
    if (raw == null) return null;
    return storage.isFile('images/menucharacters/${PsychChartConverter.stringField(raw, 'image', name)}.png') ? raw : null;
  }

  static function remapUnlock(content:Null<String>, levelIds:Map<String, String>):Null<String>
  {
    if (content == null) return null;
    final data:Dynamic = Json.parse(content);
    final before:Null<String> = Reflect.field(data, 'unlockAfter');
    if (before == null || (levelIds.get(before) ?? before) == before) return content;
    Reflect.setField(data, 'unlockAfter', levelIds.get(before));
    return Json.stringify(data, null, '  ');
  }

  static function skinMap(value:Dynamic):Map<String, String>
  {
    final result:Map<String, String> = [];
    if (!Std.isOfType(value, Array)) return result;
    for (entry in (value : Array<Dynamic>))
    {
      final skin:Dynamic = Reflect.field(entry, 'skin');
      final style:Dynamic = Reflect.field(entry, 'style');
      if (skin != null && style != null) result.set(Std.string(skin), Std.string(style));
    }
    return result;
  }

  public static function styleForSkin(skin:Null<String>):Null<String>
  {
    if (skin == null) return null;
    var wanted:String = StringTools.trim(skin);
    if (wanted.startsWith('images/')) wanted = wanted.substr(7);
    if (wanted.endsWith('.png')) wanted = wanted.substr(0, wanted.length - 4);
    final lower:String = wanted.toLowerCase();
    for (mod in mods)
    {
      if (mod.noteSkins == null) continue;
      for (name => style in mod.noteSkins)
      {
        final key:String = name.toLowerCase();
        if (key == lower || key == 'noteskins/$lower' || Path.withoutDirectory(key) == lower) return style;
      }
    }
    if (lower == '' || lower == 'note_assets' || lower == 'noteskins/note_assets') return Constants.DEFAULT_NOTE_STYLE;
    if (lower.contains('pixel')) return 'pixel';
    return null;
  }

  static function findNoteSkins(storage:ModStorage):Array<String>
  {
    final result:Array<String> = [];
    for (dir in ['images', 'images/noteSkins'])
    {
      for (file in listFiles(storage, dir, '.xml'))
      {
        final skin:String = (dir == 'images' ? '' : 'noteSkins/') + Path.withoutExtension(file);
        if (!storage.isFile('images/$skin.png')) continue;
        final names:Array<String> = frameNames(storage, 'images/$skin.xml');
        if (hasNoteFrames(names)) result.push(skin);
      }
    }
    return result;
  }

  static function hasNoteFrames(names:Array<String>):Bool
  {
    for (color in ['purple', 'blue', 'green', 'red'])
    {
      if (firstPrefix(names, ['${color}0', '${color} instance', '${color}']) == null) return false;
    }
    return true;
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
      contributors: [],
      isGlobal: PsychDataConverter.runsGlobally(pack)
    }, null, '  ');
  }

  static function parseDifficulties(value:Dynamic):Array<String>
  {
    if (value == null) return [];
    final parts:Array<String> = Std.isOfType(value, Array) ? [for (item in (value : Array<Dynamic>)) Std.string(item)] : Std.string(value).split(',');
    final result:Array<String> = [];
    for (part in parts)
    {
      final name:String = part.trim();
      if (name.length > 0 && !result.contains(name)) result.push(name);
    }
    return result;
  }

  static function convertSong(storage:ModStorage, folder:String, songDir:String, customStages:Array<String>, pixelStages:Array<String>, weekNames:Array<String>)
  {
    final weekOrder:Array<String> = [for (name in weekNames) PsychDataConverter.formatSongPath(name)];
    final songKey:String = PsychDataConverter.formatSongPath(folder);
    final charts:Array<PsychChartFile> = [];
    for (file in listFiles(storage, songDir, '.json'))
    {
      final name:String = Path.withoutExtension(file);
      if (name == 'events') continue;
      final key:String = PsychDataConverter.formatSongPath(name);
      var difficulty:Null<String> = null;
      if (key == songKey) difficulty = 'normal';
      else if (key.startsWith('$songKey-')) difficulty = key.substr(songKey.length + 1);
      if (difficulty == null) continue;
      final data:Dynamic = readJson(storage, join([songDir, file]));
      if (data == null || PsychChartConverter.songBody(data) == null) continue;
      if (Reflect.field(PsychChartConverter.songBody(data), 'notes') == null) continue;
      charts.push({difficulty: difficulty, data: data, label: weekNames[weekOrder.indexOf(difficulty)]});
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

    final audioDir:String = join(['songs', songAudioFolder(storage, folder)]);
    final mainBody:Dynamic = PsychChartConverter.songBody(charts[0].data);
    final playerName:String = vocalsFile(storage, PsychChartConverter.stringField(mainBody, 'player1', 'bf'), 'Player', audioDir);
    final opponentName:String = vocalsFile(storage, PsychChartConverter.stringField(mainBody, 'player2', 'dad'), 'Opponent', audioDir);
    final split:Bool = storage.isFile(join([audioDir, 'Voices-$playerName.ogg']));
    final vocals = {
      player: storage.isFile(join([audioDir, 'Voices-$opponentName.ogg'])),
      split: split,
      single: storage.isFile(join([audioDir, 'Voices.ogg'])),
      playerName: playerName,
      opponentName: opponentName
    };
    final converted = PsychChartConverter.convert(folder, charts, extraEvents, vocals, customStages, pixelStages);
    if (converted == null) return null;
    final body:Dynamic = PsychChartConverter.songBody(charts[0].data);
    return {
      audioFolder: songAudioFolder(storage, folder),
      metadata: converted.metadata,
      chart: converted.chart,
      info: converted.info,
      events: converted.events,
      noteTypes: converted.noteTypes,
      arrowSkin: PsychChartConverter.stringField(body, 'arrowSkin', '').trim(),
      disableNoteRGB: Reflect.field(body, 'disableNoteRGB') == true
    };
  }

  static function songAudioFolder(storage:ModStorage, folder:String):String
  {
    if (storage.isDirectory(join(['songs', folder, 'audio'])) && !storage.isFile(join(['songs', folder, 'Inst.ogg']))) return '$folder/audio';
    if (storage.isDirectory(join(['songs', folder])) || !storage.isDirectory('songs')) return folder;
    final key:String = PsychDataConverter.formatSongPath(folder);
    for (entry in storage.readDirectory('songs'))
    {
      if (PsychDataConverter.formatSongPath(entry) == key && storage.isDirectory(join(['songs', entry]))) return entry;
    }
    return folder;
  }

  static function vocalsFile(storage:ModStorage, character:String, fallback:String, audioDir:String):String
  {
    final path:String = join(['characters', '$character.json']);
    final raw:Dynamic = storage.isFile(path) ? readJson(storage, path) : null;
    final file:String = raw == null ? '' : PsychChartConverter.stringField(raw, 'vocals_file', '').trim();
    if (file.length > 0 && storage.isFile(join([audioDir, 'Voices-$file.ogg']))) return file;
    final shortName:String = fallback == 'Opponent' ? 'opp' : fallback.toLowerCase();
    for (candidate in [fallback, fallback.toLowerCase(), shortName])
    {
      if (storage.isFile(join([audioDir, 'Voices-$candidate.ogg']))) return candidate;
    }
    return fallback;
  }

  static function restoreSongs(marker:Dynamic):Void
  {
    final list:Dynamic = Reflect.field(marker, 'renamedSongs');
    if (!Std.isOfType(list, Array)) return;
    for (entry in (list : Array<Dynamic>))
    {
      final songId:String = Std.string(Reflect.field(entry, 'id'));
      final folder:String = Std.string(Reflect.field(entry, 'folder'));
      final audio:Dynamic = Reflect.field(entry, 'audio');
      funkin.modding.codename.CodenameSongs.register(songId, 'songs/${audio == null ? folder : Std.string(audio)}');
      funkin.modding.codename.CodenameSongs.originalSongs.set(songId.toLowerCase(), folder);
    }
  }

  static function setPlayDataField(metadata:Null<String>, field:String, value:Dynamic):Null<String>
  {
    if (metadata == null) return null;
    final data:Dynamic = try Json.parse(metadata) catch (e:Dynamic) null;
    final playData:Dynamic = data == null ? null : Reflect.field(data, 'playData');
    if (playData == null) return metadata;
    Reflect.setField(playData, field, value);
    return Json.stringify(data, null, '  ');
  }

  static function setNoteStyle(metadata:Null<String>, styleId:String):Null<String>
  {
    if (metadata == null) return null;
    final data:Dynamic = try Json.parse(metadata) catch (e:Dynamic) null;
    final playData:Dynamic = data == null ? null : Reflect.field(data, 'playData');
    if (playData == null) return metadata;
    Reflect.setField(playData, 'noteStyle', styleId);
    return Json.stringify(data, null, '  ');
  }

  static function findDefaultSkin(storage:ModStorage):Null<String>
  {
    for (skin in ['noteSkins/NOTE_assets', 'NOTE_assets'])
    {
      if (storage.isFile('images/$skin.png') && storage.isFile('images/$skin.xml')) return skin;
    }
    return null;
  }

  static function frameNames(storage:ModStorage, path:String):Array<String>
  {
    final content:Null<String> = storage.isFile(path) ? storage.getContent(path) : null;
    if (content == null) return [];
    final result:Array<String> = [];
    final pattern:EReg = ~/name="([^"]*)"/g;
    var position:Int = 0;
    while (pattern.matchSub(content, position))
    {
      result.push(pattern.matched(1));
      final matched = pattern.matchedPos();
      position = matched.pos + matched.len;
    }
    return result;
  }

  static function frameSize(xml:Null<String>, prefix:Null<String>):Null<{width:Float, height:Float}>
  {
    if (xml == null || prefix == null) return null;
    final pattern:EReg = ~/<SubTexture\b[^>]*>/g;
    var position:Int = 0;
    while (pattern.matchSub(xml, position))
    {
      final tag:String = pattern.matched(0);
      final matched = pattern.matchedPos();
      position = matched.pos + matched.len;
      final name:Null<String> = attribute(tag, 'name');
      if (name == null || !name.toLowerCase().startsWith(prefix.toLowerCase())) continue;
      final width:Float = Std.parseFloat(attribute(tag, 'frameWidth') ?? attribute(tag, 'width') ?? '');
      final height:Float = Std.parseFloat(attribute(tag, 'frameHeight') ?? attribute(tag, 'height') ?? '');
      if (Math.isNaN(width) || Math.isNaN(height)) return null;
      return {width: width, height: height};
    }
    return null;
  }

  static function strumOffsets(storage:ModStorage, xmlPath:String, notePrefix:Null<String>, strumPrefix:Null<String>):Array<Float>
  {
    final xml:Null<String> = storage.isFile(xmlPath) ? storage.getContent(xmlPath) : null;
    final note = frameSize(xml, notePrefix);
    final strum = frameSize(xml, strumPrefix);
    if (note == null || strum == null) return [0, 0];
    final size:Float = funkin.play.notes.Strumline.STRUMLINE_SIZE;
    final initial:Float = -0.275 * size;
    final noteCenterX:Float = size / 2 - 2;
    final x:Float = noteCenterX - initial - strum.width * 0.7 / 2;
    final y:Float = -initial + (note.height - strum.height) * 0.7 / 2;
    return [Math.round(x * 100) / 100, Math.round(y * 100) / 100];
  }

  static function firstPrefix(names:Array<String>, candidates:Array<String>):Null<String>
  {
    for (candidate in candidates)
    {
      final lower:String = candidate.toLowerCase();
      for (name in names)
      {
        if (name.toLowerCase().startsWith(lower)) return name.substr(0, candidate.length);
      }
    }
    return null;
  }

  static function buildNoteStyle(storage:ModStorage, modId:String, skin:String, keepColors:Bool):Null<String>
  {
    final names:Array<String> = frameNames(storage, 'images/$skin.xml');
    if (names.length == 0) return null;
    final directions:Array<String> = ['left', 'down', 'up', 'right'];
    final colors:Array<String> = ['purple', 'blue', 'green', 'red'];
    final noteData:Dynamic = {};
    final strumData:Dynamic = {};
    var hasStrums:Bool = true;
    for (i in 0...4)
    {
      final color:String = colors[i];
      final direction:String = directions[i];
      final upper:String = direction.toUpperCase();
      final note:Null<String> = firstPrefix(names, ['${color}0', '${color} instance', 'note$upper', color]);
      final idle:Null<String> = firstPrefix(names, ['arrow$upper', 'static$upper', '$direction static']);
      if (note == null) return null;
      Reflect.setField(noteData, direction, {prefix: note});
      if (idle == null)
      {
        hasStrums = false;
        continue;
      }
      final press:String = firstPrefix(names, ['$direction press', 'press$upper']) ?? idle;
      final confirm:String = firstPrefix(names, ['$direction confirm', 'confirm$upper']) ?? press;
      Reflect.setField(strumData, '${direction}Static', {prefix: idle});
      Reflect.setField(strumData, '${direction}Press', {prefix: press});
      Reflect.setField(strumData, '${direction}Confirm', {prefix: confirm});
      Reflect.setField(strumData, '${direction}ConfirmHold', {prefix: confirm});
    }

    final assets:Dynamic = {
      note: {assetPath: 'images/$skin', scale: 0.7, data: noteData}
    };
    if (hasStrums)
    {
      Reflect.setField(assets, 'noteStrumline', {
        assetPath: 'images/$skin',
        scale: 0.7,
        offsets: strumOffsets(storage, 'images/$skin.xml', firstPrefix(names, ['${colors[0]}0', '${colors[0]} instance', 'noteLEFT', colors[0]]),
          firstPrefix(names, ['arrowLEFT', 'staticLEFT', 'left static'])),
        data: strumData
      });
    }

    final holdData:Dynamic = {};
    var holdsFound:Bool = true;
    for (i in 0...4)
    {
      final color:String = colors[i];
      final piece:Null<String> = firstPrefix(names, ['$color hold piece', '${color}hold0', '${color} hold']);
      final end:Null<String> = firstPrefix(names, ['$color hold end', '$color end hold', i == 0 ? 'pruple end hold' : '$color tail', '${color}holdend']);
      if (piece == null || end == null)
      {
        holdsFound = false;
        break;
      }
      Reflect.setField(holdData, directions[i], {piece: piece, end: end});
    }
    if (holdsFound)
    {
      Reflect.setField(holdData, 'alpha', 0.6);
      Reflect.setField(assets, 'holdNote', {assetPath: 'images/$skin', scale: 0.7, data: holdData});
    }

    final rgbTemplate:Bool = isRgbTemplate(storage, 'images/$skin', [
      for (i in 0...4)
        Reflect.field(Reflect.field(noteData, directions[i]), 'prefix')
    ]);
    var splashTemplate:Bool = false;

    for (splashPath in ['noteSplashes/noteSplashes', 'noteSplashes'])
    {
      if (!storage.isFile('images/$splashPath.png')) continue;
      splashTemplate = !Lambda.exists(frameNames(storage, 'images/$splashPath.xml'), name ->
      {
        final lower:String = name.toLowerCase();
        return lower.indexOf('purple') >= 0 || lower.indexOf('green') >= 0 || lower.indexOf('blue') >= 0 || lower.indexOf(' red') >= 0;
      });
      final splashData:Null<Dynamic> = psychSplashData(storage, splashPath);
      if (splashData == null) continue;
      Reflect.setField(assets, 'noteSplash', {
        assetPath: 'images/$splashPath',
        alpha: 0.6,
        offsets: [0, 0],
        scale: splashScale(storage, splashPath),
        data: splashData
      });
      break;
    }

    final ownColors:Bool = !keepColors || (!rgbTemplate && Path.withoutDirectory(skin) != 'NOTE_assets');
    if (ownColors) Reflect.setField(assets, 'holdNoteCover', {assetPath: '', data: {enabled: false}});

    return Json.stringify({
      version: '1.1.0',
      name: '$modId Notes',
      author: modId,
      fallback: Constants.DEFAULT_NOTE_STYLE,
      disableNoteColors: ownColors,
      psychRGB: keepColors && rgbTemplate,
      psychSplashRGB: keepColors && rgbTemplate && splashTemplate,
      assets: assets
    }, null, '  ');
  }

  static function isRgbTemplate(storage:ModStorage, base:String, prefixes:Array<String>):Bool
  {
    final xml:Null<String> = storage.isFile('$base.xml') ? storage.getContent('$base.xml') : null;
    final bytes:Null<haxe.io.Bytes> = storage.isFile('$base.png') ? storage.getBytes('$base.png') : null;
    if (xml == null || bytes == null) return false;
    try
    {
      final image:Null<lime.graphics.Image> = flixel.graphics.FlxImageDecoder.decodeImage(bytes, '$base.png');
      if (image == null) return false;
      final averages:Array<Array<Float>> = [];
      for (prefix in prefixes)
      {
        final rect:Null<Array<Int>> = subTextureRect(xml, prefix);
        if (rect == null) return false;
        var red:Float = 0;
        var green:Float = 0;
        var blue:Float = 0;
        var count:Int = 0;
        final step:Int = Std.int(Math.max(1, Math.min(rect[2], rect[3]) / 24));
        var y:Int = rect[1];
        while (y < rect[1] + rect[3] && y < image.height)
        {
          var x:Int = rect[0];
          while (x < rect[0] + rect[2] && x < image.width)
          {
            final pixel:Int = image.getPixel32(x, y, lime.graphics.PixelFormat.ARGB32);
            if ((pixel >>> 24) > 200)
            {
              red += (pixel >> 16) & 0xFF;
              green += (pixel >> 8) & 0xFF;
              blue += pixel & 0xFF;
              count++;
            }
            x += step;
          }
          y += step;
        }
        if (count == 0) return false;
        averages.push([red / count, green / count, blue / count]);
      }
      var spread:Float = 0;
      for (average in averages)
        for (channel in 0...3)
          spread = Math.max(spread, Math.abs(average[channel] - averages[0][channel]));
      return spread < 24;
    }
    catch (e:Dynamic)
    {
      return false;
    }
  }

  static function subTextureRect(xml:String, prefix:String):Null<Array<Int>>
  {
    final pattern:EReg = ~/<SubTexture([^>]*)>/g;
    var position:Int = 0;
    while (pattern.matchSub(xml, position))
    {
      final attributes:String = pattern.matched(1);
      final matched = pattern.matchedPos();
      position = matched.pos + matched.len;
      final name:Null<String> = attribute(attributes, 'name');
      if (name == null || !name.startsWith(prefix)) continue;
      final values:Array<Null<String>> = [for (key in ['x', 'y', 'width', 'height']) attribute(attributes, key)];
      if (values.contains(null)) return null;
      return [for (value in values) Std.parseInt(value) ?? 0];
    }
    return null;
  }

  static function attribute(attributes:String, key:String):Null<String>
  {
    final pattern:EReg = new EReg('(?:^|\\s)' + key + '="([^"]*)"', '');
    return pattern.match(attributes) ? pattern.matched(1) : null;
  }

  static function splashConfig(storage:ModStorage, splashPath:String):Null<PsychSplash.SplashConfig>
  {
    final path:String = 'images/$splashPath.json';
    return storage.isFile(path) ? PsychSplash.readJson(readJson(storage, path)) : null;
  }

  static function splashScale(storage:ModStorage, splashPath:String):Float
  {
    return splashConfig(storage, splashPath)?.scale ?? 1;
  }

  static function psychSplashData(storage:ModStorage, splashPath:String):Null<Dynamic>
  {
    final names:Array<String> = frameNames(storage, 'images/$splashPath.xml');
    if (names.length == 0) return null;
    final config = splashConfig(storage, splashPath);
    if (config != null && config.variants != null)
    {
      final sample = Lambda.find(config.variants, group -> group.length > 0)[0];
      final result:Dynamic = {
        enabled: true,
        placement: 'psych',
        framerateDefault: Std.int(Math.round((sample.minFps + sample.maxFps) / 2)),
        framerateVariance: Std.int(Math.ceil((sample.maxFps - sample.minFps) / 2))
      };
      for (i => name in ['left', 'down', 'up', 'right'])
      {
        Reflect.setField(result, '${name}Splashes', [
          for (variant in config.variants[i])
          {
            final entry:Dynamic = {prefix: variant.prefix, offsets: variant.offsets};
            if (variant.indices.length > 0) Reflect.setField(entry, 'frameIndices', variant.indices);
            entry;
          }
        ]);
      }
      return result;
    }
    var anim:String = 'note splash';
    var minFps:Int = 22;
    var maxFps:Int = 26;
    final offsets:Array<Array<Float>> = [];
    final configPath:String = 'images/$splashPath.txt';
    if (storage.isFile(configPath))
    {
      final lines:Array<String> = [for (line in storage.getContent(configPath).split('\n')) line.trim()];
      if (lines.length > 0 && lines[0].length > 0) anim = lines[0];
      if (lines.length > 1)
      {
        final fps:Array<String> = lines[1].split(' ');
        final low:Null<Int> = Std.parseInt(fps[0]);
        final high:Null<Int> = fps.length > 1 ? Std.parseInt(fps[1]) : null;
        if (low != null) minFps = low;
        if (high != null) maxFps = high;
      }
      for (i in 2...lines.length)
      {
        if (lines[i].length == 0) continue;
        final parts:Array<String> = lines[i].split(' ');
        final x:Float = Std.parseFloat(parts[0]);
        final y:Float = parts.length > 1 ? Std.parseFloat(parts[1]) : 0;
        offsets.push([Math.isNaN(x) ? 0 : x, Math.isNaN(y) ? 0 : y]);
      }
    }
    if (offsets.length == 0) offsets.push([0, 0]);
    final colors:Array<String> = ['purple', 'blue', 'green', 'red'];
    final directions:Array<String> = ['left', 'down', 'up', 'right'];
    final hasPrefix = (prefix:String) -> Lambda.exists(names, name -> name.startsWith(prefix));
    var variants:Int = 0;
    while (variants < 9 && Lambda.foreach(colors, color -> hasPrefix('$anim $color ${variants + 1}'))) variants++;
    final numbered:Bool = variants > 0;
    if (!numbered)
    {
      if (!Lambda.foreach(colors, color -> hasPrefix('$anim $color'))) return null;
      variants = 1;
    }
    final splashData:Dynamic = {
      enabled: true,
      placement: 'psych',
      framerateDefault: Std.int(Math.round((minFps + maxFps) / 2)),
      framerateVariance: Std.int(Math.ceil(Math.abs(maxFps - minFps) / 2))
    };
    for (i in 0...4)
    {
      final list:Array<Dynamic> = [];
      for (variant in 0...variants)
      {
        final data:Int = i + variant * 4;
        final offset:Array<Float> = offsets[data % offsets.length];
        list.push({prefix: numbered ? '$anim ${colors[i]} ${variant + 1}' : '$anim ${colors[i]}', offsets: offset});
      }
      Reflect.setField(splashData, '${directions[i]}Splashes', list);
    }
    return splashData;
  }

  public static function allEventNames():Array<String>
  {
    final result:Array<String> = [];
    for (mod in mods) for (name in mod.events) if (!result.contains(name)) result.push(name);
    return result;
  }
}
#end
