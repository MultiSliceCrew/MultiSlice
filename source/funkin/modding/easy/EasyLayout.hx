package funkin.modding.easy;

#if sys
import funkin.data.song.importer.MoonchartImporter;
import funkin.modding.psych.PsychChartConverter;
import haxe.io.Bytes;
import haxe.io.Path;
import lime.vfs.ZipLayer;
import polymod.format.JsonTolerant;
import polymod.mods.ModLayer;
import polymod.mods.ModLayerSource;

using StringTools;

@:nullSafety
class EasyLayout
{
  public static final FOLDER:String = 'easy';

  static final IMAGES:Array<String> = ['png', 'jpg', 'jpeg', 'webp', 'astc'];

  static final AUDIO:Array<String> = ['ogg', 'mp3', 'wav', 'opus', 'flac'];

  static final DIFFICULTY_ORDER:Array<String> = ['normal', 'hard', 'easy'];

  public static inline final LAYER:String = 'easy';

  public final layer:ModLayer = new ModLayer(LAYER);

  public final songs:Array<String> = [];

  public final characters:Array<String> = [];

  public final stages:Array<String> = [];

  final modName:String;
  final source:ModLayerSource;
  final files:Array<String>;
  final existing:Map<String, Bool> = [];

  public static function isCandidate(file:String):Bool
  {
    final lower:String = file.toLowerCase();
    if (lower.startsWith(FOLDER + '/')) return true;
    if (!lower.endsWith('.fnfc')) return false;
    final folder:String = Path.directory(lower);
    return folder == '' || folder == 'songs';
  }

  public static function layerOf(source:ModLayerSource):Null<ModLayer>
  {
    if (!hasContent(source)) return null;
    final title:String = source.dir == funkin.modding.core.RootMod.DIR ? funkin.modding.core.RootMod.TITLE : source.dir;
    return new EasyLayout(title, source).layer;
  }

  static function hasContent(source:ModLayerSource):Bool
  {
    if (source.isFolder(FOLDER)) return true;
    for (folder in ['', 'songs'])
      for (name in source.list(folder))
        if (name.toLowerCase().endsWith('.fnfc')) return true;
    return false;
  }

  public function new(modName:String, source:ModLayerSource)
  {
    this.modName = modName;
    this.source = source;
    files = source.files().filter(isCandidate);
    if (files.length == 0) return;
    for (file in source.files()) existing.set(file.toLowerCase(), true);

    addSongs();
    addCharacters();
    addStages();
    addLevel();
  }

  function openZip(file:String):Null<ZipLayer>
  {
    final path:Null<String> = source.fileSystem.diskPath(source.full(file));
    if (path != null) return ZipLayer.fromFile(path);
    final bytes:Null<Bytes> = source.read(file);
    return bytes == null ? null : ZipLayer.fromBytes(bytes);
  }

  static function problem(text:String):Void
  {
    lime.utils.Log.warn('[Easy mods] $text');
  }

  function add(entry:ModLayerEntry):Void
  {
    if (!existing.exists(entry.path.toLowerCase())) layer.add(entry);
  }

  function addText(path:String, make:Void->Null<String>):Void
  {
    add({
      path: path,
      make: () ->
      {
        final text:Null<String> = make();
        return text == null ? null : Bytes.ofString(text);
      }
    });
  }

  function readText(file:String):Null<String>
  {
    final bytes:Null<Bytes> = source.read(file);
    if (bytes == null) return null;
    final text:String = bytes.toString();
    return text.charCodeAt(0) == 0xFEFF ? text.substr(1) : text;
  }

  function readOptions(file:Null<String>):Dynamic
  {
    if (file == null) return null;
    final text:Null<String> = readText(file);
    if (text == null) return null;
    final data:Dynamic = JsonTolerant.tryParse(text);
    if (data == null) problem('$modName/$file is not valid JSON, so it was ignored');
    return data;
  }

  function inFolder(folder:String):Array<String>
  {
    final prefix:String = '$FOLDER/$folder/'.toLowerCase();
    final result:Array<String> = files.filter(file -> file.toLowerCase().startsWith(prefix));
    result.sort(compareNatural);
    return result;
  }

  static function find(list:Array<String>, test:String->Bool):Null<String>
  {
    for (item in list)
      if (test(item)) return item;
    return null;
  }

  static function extensionOf(file:String):String
  {
    return Path.extension(file).toLowerCase();
  }

  static function nameOf(file:String):String
  {
    return Path.withoutExtension(Path.withoutDirectory(file));
  }

  public static function compareNatural(a:String, b:String):Int
  {
    final left:Array<String> = splitNumbers(a.toLowerCase()), right:Array<String> = splitNumbers(b.toLowerCase());
    for (i in 0...Std.int(Math.min(left.length, right.length)))
    {
      if (left[i] == right[i]) continue;
      final x:Null<Int> = Std.parseInt(left[i]), y:Null<Int> = Std.parseInt(right[i]);
      if (x != null && y != null && x != y) return x - y;
      return left[i] < right[i] ? -1 : 1;
    }
    return left.length - right.length;
  }

  static function splitNumbers(text:String):Array<String>
  {
    final result:Array<String> = [];
    final finder:EReg = ~/^([0-9]+|[^0-9]+)/;
    var rest:String = text;
    while (rest.length > 0 && finder.match(rest))
    {
      result.push(finder.matched(1));
      rest = finder.matchedRight();
    }
    return result;
  }

  function addSongs():Void
  {
    for (file in files)
      if (extensionOf(file) == 'fnfc') addPackedSong(file);

    final songFolders:Array<String> = [];
    for (file in inFolder('songs'))
    {
      final parts:Array<String> = file.split('/');
      if (parts.length > 3 && !songFolders.contains(parts[2])) songFolders.push(parts[2]);
    }
    for (folder in songFolders)
    {
      final prefix:String = '$FOLDER/songs/$folder/'.toLowerCase();
      addSongFolder(folder, inFolder('songs').filter(file -> file.toLowerCase().startsWith(prefix)));
    }
  }

  function addPackedSong(file:String):Void
  {
    try
    {
      final zip:Null<ZipLayer> = openZip(file);
      if (zip == null) return;
      final names:Array<String> = zip.files();
      final manifest:Null<String> = find(names, name -> name.toLowerCase() == 'manifest.json');
      var id:Null<String> = null;
      if (manifest != null)
      {
        final bytes:Null<Bytes> = zip.getBytes(manifest);
        id = bytes == null ? null : Reflect.field(JsonTolerant.tryParse(bytes.toString()), 'songId');
      }
      if (id == null)
      {
        final metadata:Null<String> = find(names, name -> name.toLowerCase().endsWith('-metadata.json'));
        if (metadata != null) id = Path.withoutDirectory(metadata).substr(0, Path.withoutDirectory(metadata).length - '-metadata.json'.length);
      }
      zip.close();
      if (id == null)
      {
        problem('$modName/$file has no song in it');
        return;
      }

      for (name in names)
      {
        if (name == manifest) continue;
        final entryName:String = name;
        add({
          path: 'gameplay/songs/$id/${Path.withoutDirectory(name)}',
          make: () ->
          {
            final layer:Null<ZipLayer> = openZip(file);
            final bytes:Null<Bytes> = layer == null ? null : layer.getBytes(entryName);
            if (layer != null) layer.close();
            return bytes;
          }
        });
      }
      if (!songs.contains(id)) songs.push(id);
    }
    catch (e:Dynamic)
    {
      problem('Could not open $modName/$file: $e');
    }
  }

  function addSongFolder(folder:String, list:Array<String>):Void
  {
    final id:String = EasyContent.formatId(folder);
    final audio:Array<String> = list.filter(file -> AUDIO.contains(extensionOf(file)));
    final voices:Array<String> = audio.filter(file -> nameOf(file).toLowerCase().startsWith('voice') || nameOf(file).toLowerCase().startsWith('vocal'));
    final inst:Null<String> = find(audio, file -> nameOf(file).toLowerCase().startsWith('inst')) ?? find(audio, file -> !voices.contains(file));
    if (inst == null)
    {
      problem('$modName/$FOLDER/songs/$folder has no music, it needs an Inst.ogg');
      return;
    }

    final optionsFile:Null<String> = find(list, file -> Path.withoutDirectory(file).toLowerCase() == 'song.json');
    final charts:Array<String> = list.filter(file -> file != optionsFile && !AUDIO.contains(extensionOf(file)) && !IMAGES.contains(extensionOf(file)));
    if (!addCharts(id, folder, charts, voices, optionsFile))
    {
      problem('$modName/$FOLDER/songs/$folder has no chart that can be read');
      return;
    }

    final track = (file:String, name:String) -> add({path: 'gameplay/songs/$id/$name.${Constants.EXT_SOUND}', source: file});
    track(inst, 'Inst');
    for (file in audio)
    {
      if (file == inst) continue;
      final name:String = nameOf(file);
      final dash:Int = name.indexOf('-');
      final rest:String = dash == -1 ? '' : name.substr(dash);
      if (voices.contains(file)) track(file, 'Voices$rest');
      else if (name.toLowerCase().startsWith('inst')) track(file, 'Inst$rest');
    }
    songs.push(id);
  }

  function addCharts(id:String, folder:String, charts:Array<String>, voices:Array<String>, optionsFile:Null<String>):Bool
  {
    final metadata:Null<String> = find(charts, file -> file.toLowerCase().endsWith('-metadata.json'));
    if (metadata != null)
    {
      final prefix:Int = nameOf(metadata).length - '-metadata'.length;
      for (file in charts)
      {
        if (extensionOf(file) != 'json' || nameOf(file).length < prefix) continue;
        final target:String = 'gameplay/songs/$id/$id${nameOf(file).substr(prefix)}.json';
        if (file == metadata && optionsFile != null) addText(target, () -> EasyContent.songMetadata(readText(file) ?? '{}', readOptions(optionsFile)));
        else
          add({path: target, source: file});
      }
      return true;
    }

    final json:Array<{difficulty:String, file:String}> = [];
    final others:Array<String> = [];
    for (file in charts)
    {
      if (extensionOf(file) != 'json')
      {
        if (MoonchartImporter.supports(extensionOf(file))) others.push(file);
        continue;
      }
      final name:String = nameOf(file).toLowerCase();
      if (name == 'events') continue;
      final dash:Int = name.lastIndexOf('-');
      final ending:String = dash == -1 ? name : name.substr(dash + 1);
      final known:Bool = ['easy', 'normal', 'hard', 'erect', 'nightmare', 'insane', 'expert'].contains(ending);
      json.push({difficulty: known ? ending : (charts.length == 1 || EasyContent.formatId(name) == id || dash == -1 ? 'normal' : ending), file: file});
    }
    if (json.length == 0 && others.length == 0) return false;

    var converted:Null<{metadata:String, chart:String}> = null;
    var tried:Bool = false;
    final convert = () ->
    {
      if (!tried)
      {
        tried = true;
        converted = json.length > 0 ? convertJson(id, folder, json, voices) : convertOther(id, folder, others[0], voices);
      }
      return converted;
    };
    addText('gameplay/songs/$id/$id-metadata.json', () ->
    {
      final result = convert();
      return result == null ? null : EasyContent.songMetadata(result.metadata, readOptions(optionsFile));
    });
    addText('gameplay/songs/$id/$id-chart.json', () -> convert()?.chart);
    return true;
  }

  function convertJson(id:String, folder:String, list:Array<{difficulty:String, file:String}>, voices:Array<String>):Null<{metadata:String, chart:String}>
  {
    final charts:Array<PsychChartFile> = [];
    for (item in list)
    {
      final data:Dynamic = JsonTolerant.tryParse(readText(item.file) ?? '');
      final body:Dynamic = data == null ? null : PsychChartConverter.songBody(data);
      if (body == null || Reflect.field(body, 'notes') == null) continue;
      charts.push({difficulty: item.difficulty, data: data});
    }
    if (charts.length == 0) return convertOther(id, folder, list[0].file, voices);
    charts.sort((a, b) ->
    {
      final x:Int = DIFFICULTY_ORDER.indexOf(a.difficulty), y:Int = DIFFICULTY_ORDER.indexOf(b.difficulty);
      return (x == -1 ? 99 : x) - (y == -1 ? 99 : y);
    });

    final names:Array<String> = [for (file in voices) nameOf(file)];
    final split:Array<String> = [for (name in names) if (name.indexOf('-') != -1) name.substr(name.indexOf('-') + 1)];
    final body:Dynamic = PsychChartConverter.songBody(charts[0].data);
    final player:Null<String> = pickVoice(split, ['player', PsychChartConverter.stringField(body, 'player1', 'bf'), 'bf']);
    final opponent:Null<String> = pickVoice(split, ['opponent', PsychChartConverter.stringField(body, 'player2', 'dad'), 'dad']);
    return PsychChartConverter.convert(id, charts, [], {
      player: opponent != null,
      split: player != null,
      single: names.length > split.length,
      playerName: player,
      opponentName: opponent
    }, []);
  }

  static function pickVoice(voices:Array<String>, options:Array<String>):Null<String>
  {
    for (option in options)
      for (voice in voices)
        if (voice.toLowerCase() == option.toLowerCase()) return voice;
    return null;
  }

  function convertOther(id:String, folder:String, file:String, voices:Array<String>):Null<{metadata:String, chart:String}>
  {
    final result:Null<MoonchartImportResult> = MoonchartImporter.importChart(readText(file) ?? '', extensionOf(file));
    if (result == null)
    {
      problem('$modName/$file is not a chart that can be read');
      return null;
    }
    final metadata:Dynamic = haxe.Json.parse(result.metadata.serialize(false));
    final play:Dynamic = Reflect.field(metadata, 'playData') ?? {};
    final split:Array<String> = [for (voice in voices) if (nameOf(voice).indexOf('-') != -1) nameOf(voice).substr(nameOf(voice).indexOf('-') + 1)];
    final single:Bool = voices.length > split.length;
    final player:Null<String> = pickVoice(split, ['player', 'bf']);
    final opponent:Null<String> = pickVoice(split, ['opponent', 'dad']);
    final characters:Dynamic = Reflect.field(play, 'characters') ?? {};
    if (Reflect.field(characters, 'player') == null) Reflect.setField(characters, 'player', 'bf');
    if (Reflect.field(characters, 'opponent') == null) Reflect.setField(characters, 'opponent', 'dad');
    if (Reflect.field(characters, 'girlfriend') == null) Reflect.setField(characters, 'girlfriend', 'gf');
    Reflect.setField(characters, 'playerVocals', player != null ? [player] : (single ? [''] : []));
    Reflect.setField(characters, 'opponentVocals', opponent != null ? [opponent] : []);
    Reflect.setField(play, 'characters', characters);
    if (Reflect.field(play, 'stage') == null) Reflect.setField(play, 'stage', 'mainStage');
    Reflect.setField(metadata, 'playData', play);
    final title:Null<String> = Reflect.field(metadata, 'songName');
    if (title == null || title.length == 0 || title == 'Unknown') Reflect.setField(metadata, 'songName', EasyContent.formatTitle(folder));
    return {metadata: haxe.Json.stringify(metadata), chart: result.chartData.serialize(false)};
  }

  static function iconOwner(name:String):Null<String>
  {
    final lower:String = name.toLowerCase();
    if (lower.startsWith('icon-')) return EasyContent.formatId(name.substr(5));
    if (lower.endsWith('-icon')) return EasyContent.formatId(name.substr(0, name.length - 5));
    return null;
  }

  function addCharacters():Void
  {
    final list:Array<String> = inFolder('characters');
    for (file in list)
    {
      if (!IMAGES.contains(extensionOf(file)) || file.split('/').length != 3) continue;
      final owner:Null<String> = iconOwner(nameOf(file));
      if (owner != null)
      {
        add({path: 'gameplay/characters/$owner/icon-$owner.${extensionOf(file)}', source: file});
        continue;
      }
      addSparrowCharacter(file, list);
    }
    for (file in list)
      if (Path.withoutDirectory(file) == 'Animation.json' && file.split('/').length == 4) addAnimateCharacter(file, list);
  }

  function sibling(list:Array<String>, file:String, extension:String):Null<String>
  {
    final wanted:String = (Path.withoutExtension(file) + '.' + extension).toLowerCase();
    return find(list, other -> other.toLowerCase() == wanted);
  }

  function addSparrowCharacter(file:String, list:Array<String>):Void
  {
    final name:String = nameOf(file);
    final id:String = EasyContent.formatId(name);
    if (id.length == 0) return;
    final base:String = 'gameplay/characters/$id/$id';
    final xml:Null<String> = sibling(list, file, 'xml');
    final options:Null<String> = sibling(list, file, 'json');

    add({path: '$base.${extensionOf(file)}', source: file});
    if (xml != null) add({path: '$base.xml', source: xml});
    else
      addText('$base.xml', () ->
      {
        final size = sizeOf(file);
        return EasyContent.staticAtlas('$id.${extensionOf(file)}', size.width, size.height);
      });
    addText('$base.json', () ->
    {
      final text:String = xml == null ? '' : (readText(xml) ?? '');
      final prefixes:Array<String> = xml == null ? ['idle'] : EasyContent.prefixesOf(EasyContent.framesOfSparrow(text));
      if (prefixes.length == 0) throw 'there are no frames in $xml';
      return EasyContent.character(id, EasyContent.formatTitle(name), EasyContent.detectAnimations(prefixes), false, readOptions(options));
    });
    characters.push(id);
  }

  function addAnimateCharacter(file:String, list:Array<String>):Void
  {
    final folder:String = Path.directory(file);
    final name:String = Path.withoutDirectory(folder);
    final id:String = EasyContent.formatId(name);
    if (id.length == 0) return;
    final options:Null<String> = find(list, other -> other.toLowerCase() == '$folder.json'.toLowerCase());
    final prefix:String = '$folder/'.toLowerCase();
    for (other in list)
      if (other.toLowerCase().startsWith(prefix)) add({path: 'gameplay/characters/$id/$id/${other.substr(prefix.length)}', source: other});
    addText('gameplay/characters/$id/$id.json', () ->
    {
      final labels:Array<String> = EasyContent.labelsOfAnimate(readText(file) ?? '');
      if (labels.length == 0) throw 'the animations of $file have no frame labels';
      return EasyContent.character(id, EasyContent.formatTitle(name), EasyContent.detectAnimations(labels, true), true, readOptions(options));
    });
    characters.push(id);
  }

  function sizeOf(file:String):{width:Int, height:Int}
  {
    final bytes:Null<Bytes> = source.read(file);
    final header = bytes == null ? null : polymod.mods.ModAssets.parseHeader(bytes);
    return header == null ? {width: 0, height: 0} : {width: header.width, height: header.height};
  }

  function addStages():Void
  {
    final list:Array<String> = inFolder('stages');
    final groups:Map<String, Array<String>> = [];
    final order:Array<String> = [];
    for (file in list)
    {
      if (!IMAGES.contains(extensionOf(file))) continue;
      final parts:Array<String> = file.split('/');
      final name:String = parts.length == 3 ? nameOf(file) : parts[2];
      final group:Array<String> = groups.get(name) ?? [];
      if (group.length == 0) order.push(name);
      group.push(file);
      groups.set(name, group);
    }

    for (name in order)
    {
      final id:String = EasyContent.formatId(name);
      final images:Array<String> = groups.get(name) ?? [];
      if (id.length == 0) continue;
      final options:Null<String> = find(list, file -> file.toLowerCase() == '$FOLDER/stages/$name.json'.toLowerCase());
      for (file in images)
      {
        final layer:String = EasyContent.formatId(nameOf(file));
        add({path: 'gameplay/stages/$id/$layer.${extensionOf(file)}', source: file});
        final xml:Null<String> = sibling(list, file, 'xml');
        if (xml != null) add({path: 'gameplay/stages/$id/$layer.xml', source: xml});
      }
      addText('gameplay/stages/$id/$id.json', () -> EasyContent.stage(EasyContent.formatTitle(name), [
        for (file in images)
        {
          final xml:Null<String> = sibling(list, file, 'xml');
          final frames:Array<String> = xml == null ? [] : EasyContent.prefixesOf(EasyContent.framesOfSparrow(readText(xml) ?? ''));
          final size = frames.length > 0 ? EasyContent.sizeOfSparrow(readText(xml ?? '') ?? '') : sizeOf(file);
          {
            name: EasyContent.formatId(nameOf(file)),
            path: 'gameplay/stages/$id/${EasyContent.formatId(nameOf(file))}',
            width: size.width,
            height: size.height,
            prefix: frames.length > 0 ? frames[0] : null
          };
        }
      ], readOptions(options)));
      stages.push(id);
    }
  }

  function addLevel():Void
  {
    if (songs.length == 0) return;
    final id:String = EasyContent.formatId(modName) + '-easy';
    addText('ui/story-mode/levels/$id.json', () -> EasyContent.level(id, EasyContent.formatTitle(modName), songs));
  }
}
#end
