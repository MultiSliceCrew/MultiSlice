package funkin.modding.tools;

import animate.FlxAnimateInspector;
import flixel.graphics.frames.FlxAtlasParser;
import haxe.io.Bytes;
import haxe.io.Path;
import polymod.format.JsonTolerant;
import polymod.hscript.ScriptLinter;
import polymod.util.ImageInfo;

using StringTools;

typedef ContentIssue =
{
  var file:String;
  var message:String;
  var serious:Bool;
}

@:nullSafety(Off)
class ContentCheck
{
  static final CHARACTERS:String = 'gameplay/characters/';

  static final STAGES:String = 'gameplay/stages/';

  static final SONGS:String = 'gameplay/songs/';

  static final NOTE_STYLES:String = 'gameplay/notestyles/';

  static final LEVELS:String = 'ui/story-mode/levels/';

  static final OPTIONAL_CHARACTERS:Array<String> = ['', 'none'];

  static final DEFAULT_CHARACTERS:Array<String> = ['bf', 'gf', 'dad'];

  public final issues:Array<ContentIssue> = [];

  public var total(default, null):Int = 0;

  public var done(get, never):Int;

  final list:Array<String>;

  final files:Map<String, Bool> = [];

  final lower:Map<String, String> = [];

  final read:String->Null<Bytes>;

  final game:String->Bool;

  final frames:Map<String, Null<Array<String>>> = [];

  final jobs:Array<{file:String, run:Void->Void}> = [];

  public function new(list:Array<String>, read:String->Null<Bytes>, game:String->Bool)
  {
    this.list = list;
    this.read = read;
    this.game = game;
    for (file in list)
    {
      files.set(file, true);
      lower.set(file.toLowerCase(), file);
    }
    for (file in list) plan(file);
    total = jobs.length;
  }

  function get_done():Int
  {
    return total - jobs.length;
  }

  public function run():Array<ContentIssue>
  {
    while (jobs.length > 0) next();
    return issues;
  }

  public function step(milliseconds:Float):Bool
  {
    final start:Float = haxe.Timer.stamp();
    while (jobs.length > 0 && (haxe.Timer.stamp() - start) * 1000 < milliseconds) next();
    return jobs.length == 0;
  }

  function next():Void
  {
    final job = jobs.pop();
    try
    {
      job.run();
    }
    catch (e:Dynamic)
    {
      issue(job.file, 'Could not be checked: $e');
    }
  }

  function issue(file:String, message:String, serious:Bool = false):Void
  {
    for (entry in issues)
      if (entry.file == file && entry.message == message) return;
    issues.push({file: file, message: message, serious: serious});
  }

  function plan(file:String):Void
  {
    final name:String = Path.withoutDirectory(file);
    switch (Path.extension(file).toLowerCase())
    {
      case 'json':
        if (name == 'Animation.json') jobs.push({file: file, run: () -> symbolsOf(file)});
        else if (!name.startsWith('spritemap') && !name.startsWith('_polymod_')) jobs.push({file: file, run: () -> checkJson(file)});
      case 'xml' | 'txt' | 'plist' | 'atlas':
        jobs.push({file: file, run: () -> checkAtlas(file)});
      case 'png':
        jobs.push({file: file, run: () -> checkPicture(file)});
      case 'hxc':
        jobs.push({file: file, run: () -> checkScript(file)});
      default:
    }
  }

  function text(file:String):String
  {
    final bytes:Null<Bytes> = read(file);
    if (bytes == null) return '';
    final content:String = bytes.toString();
    return content.charCodeAt(0) == 0xFEFF ? content.substr(1) : content;
  }

  function json(file:String):Dynamic
  {
    return files.exists(file) ? JsonTolerant.tryParse(text(file)) : null;
  }

  function has(path:String, from:String):Bool
  {
    if (files.exists(path)) return true;
    final other:Null<String> = lower.get(path.toLowerCase());
    if (other != null)
    {
      issue(from, 'Uses $path, but the file is called $other. It works on Windows and not on phones.');
      return true;
    }
    return game(path);
  }

  static function parts(file:String, folder:String):Null<Array<String>>
  {
    if (!file.startsWith(folder)) return null;
    final rest:Array<String> = file.substr(folder.length).split('/');
    return rest.length == 2 && Path.withoutExtension(rest[1]) == rest[0] ? rest : null;
  }

  function checkJson(file:String):Void
  {
    final content:String = text(file);
    final data:Dynamic = JsonTolerant.tryParse(content);
    if (data == null)
    {
      issue(file, 'Is not valid JSON, ${JsonTolerant.problem(content) ?? 'it is empty'}.', true);
      return;
    }
    if (file.startsWith('_')) return;
    if (parts(file, CHARACTERS) != null) checkCharacter(file, data);
    else if (parts(file, STAGES) != null) checkStage(file, data);
    else if (parts(file, NOTE_STYLES) != null) checkNoteStyle(file, data);
    else if (file.startsWith(LEVELS)) checkLevel(file, data);
    else if (file.startsWith(SONGS)) checkSong(file, data);
  }

  function checkAtlas(file:String):Void
  {
    final names:Null<Array<String>> = framesOf(file);
    if (names == null) return;
    final base:String = Path.withoutExtension(file);
    if (!lower.exists('$base.png'.toLowerCase()) && !lower.exists('$base.astc'.toLowerCase())) issue(file, 'Has no picture with the same name.', true);
  }

  function framesOf(file:String):Null<Array<String>>
  {
    if (frames.exists(file)) return frames.get(file);
    frames.set(file, null);
    final content:String = text(file);
    if (FlxAtlasParser.detect(content) == UNKNOWN) return null;
    final size:Null<{width:Int, height:Int}> = sizeOf(Path.withoutExtension(file) + '.png');
    try
    {
      final info = FlxAtlasParser.inspect(content, size?.width ?? 0, size?.height ?? 0);
      if (info.outside.length > 0) issue(file, '${info.outside.length} of its ${info.names.length} frames are outside the picture, which is ${size.width}x${size.height}.');
      frames.set(file, info.names);
    }
    catch (e:Dynamic)
    {
      issue(file, 'Can\'t be read: $e', true);
    }
    return frames.get(file);
  }

  function symbolsOf(file:String):Null<Array<String>>
  {
    if (frames.exists(file)) return frames.get(file);
    final library:String = Path.directory(file) + '/LIBRARY/';
    final info = FlxAnimateInspector.inspect(text(file), name -> files.exists('$library$name.json') ? text('$library$name.json') : null);
    if (info == null) issue(file, 'Is not an Adobe Animate atlas.', true);
    else if (info.missing.length > 0) issue(file, 'Uses ${info.missing.length} symbols that are not in the atlas, such as "${info.missing[0]}".');
    frames.set(file, info == null ? null : info.labels.concat(info.symbols));
    return frames.get(file);
  }

  function sizeOf(file:String):Null<{width:Int, height:Int}>
  {
    final bytes:Null<Bytes> = files.exists(file) ? read(file) : null;
    final info = bytes == null ? null : ImageInfo.read(bytes);
    return info == null ? null : {width: info.width, height: info.height};
  }

  function checkPicture(file:String):Void
  {
    final bytes:Null<Bytes> = read(file);
    if (bytes == null) return;
    final problem:Null<String> = ImageInfo.problem(bytes, 16384);
    if (problem != null) issue(file, 'Can\'t be used: $problem.', true);
    else if (ImageInfo.problem(bytes, 8192) != null) issue(file, 'Is bigger than 8192 pixels, many phones can\'t show it.');
  }

  function checkScript(file:String):Void
  {
    final content:String = text(file);
    if (content.trim().length == 0) return;
    for (entry in ScriptLinter.lintModule(content, file))
      if (entry.severity == ERROR) issue(file, 'Line ${entry.line}: ${entry.message}${entry.hint == null ? '' : ' ${entry.hint}'}', true);
  }

  static function field(data:Dynamic, name:String):Dynamic
  {
    return data == null ? null : Reflect.field(data, name);
  }

  static function texts(value:Dynamic):Array<String>
  {
    return Std.isOfType(value, Array) ? [for (item in (value : Array<Dynamic>)) Std.string(item)] : [];
  }

  function pathsOf(path:String):Array<String>
  {
    final plain:String = path.indexOf(':') >= 0 ? path.substr(path.indexOf(':') + 1) : path;
    if (plain.startsWith('gameplay/') || plain.startsWith('ui/')) return [plain];
    return [plain, 'images/$plain', 'shared/images/$plain'];
  }

  function checkAsset(file:String, path:Dynamic, renderType:Null<String>, animations:Dynamic, what:String):Void
  {
    if (!Std.isOfType(path, String) || path == '' || (path : String).startsWith('#')) return;
    final folder:Bool = renderType != null && renderType.indexOf('atlas') >= 0;
    final options:Array<String> = pathsOf(path);
    var found:Null<String> = null;
    for (option in options)
    {
      final candidates:Array<String> = folder ? ['$option/Animation.json', '$option.png'] : ['$option.png', '$option/Animation.json'];
      for (candidate in candidates)
        if (found == null && has(candidate, file)) found = candidate;
    }
    if (found == null)
    {
      if (Lambda.exists(options, option -> funkin.modding.compat.Paths.findMovedPath('assets/$option.png') != null)) return;
      issue(file, '$what uses the picture ${options[0]}, and it doesn\'t exist.', true);
      return;
    }
    if (Std.isOfType(animations, Array)) checkAnimations(file, found, animations, what);
  }

  function checkAnimations(file:String, picture:String, animations:Array<Dynamic>, what:String):Void
  {
    final names:Map<String, Bool> = [];
    final atlas:Bool = picture.endsWith('/Animation.json');
    final source:Null<String> = atlas ? lower.get(picture.toLowerCase()) : null;
    final symbols:Null<Array<String>> = source == null ? null : symbolsOf(source);
    for (animation in animations)
    {
      final name:Null<String> = field(animation, 'name');
      final prefix:Null<String> = field(animation, 'prefix');
      if (name != null && names.exists(name)) issue(file, '$what has the animation "$name" twice.');
      if (name != null) names.set(name, true);
      if (prefix == null || prefix == '') continue;
      final own:Null<String> = field(animation, 'assetPath');
      if (own != null)
      {
        checkAsset(file, own, field(animation, 'renderType'), null, '$what, in the animation "$name",');
        continue;
      }
      if (atlas)
      {
        if (symbols != null && !Lambda.exists(symbols, item -> item.contains(prefix))) issue(file, '$what has the animation "$name", but its atlas has nothing called "$prefix".');
        continue;
      }
      final base:String = Path.withoutExtension(picture).toLowerCase();
      final description:Null<String> = lower.get('$base.xml') ?? lower.get('$base.txt') ?? lower.get('$base.json');
      final list:Null<Array<String>> = description == null ? null : framesOf(description);
      if (list != null && !Lambda.exists(list, item -> item.startsWith(prefix))) issue(file,
        '$what has the animation "$name", but no frame of its picture starts with "$prefix".', true);
    }
  }

  function checkCharacter(file:String, data:Dynamic):Void
  {
    final animations:Dynamic = field(data, 'animations');
    if (!Std.isOfType(animations, Array)) issue(file, 'Has no list of animations.', true);
    checkAsset(file, field(data, 'assetPath'), field(data, 'renderType'), animations, 'The character');
    final start:Null<String> = field(data, 'startingAnimation');
    if (start != null && Std.isOfType(animations, Array) && !Lambda.exists((animations : Array<Dynamic>), item -> field(item, 'name') == start))
    {
      issue(file, 'Starts with the animation "$start", and it doesn\'t have it.');
    }
    final icon:Null<String> = field(field(data, 'healthIcon'), 'id');
    final id:String = icon ?? Path.withoutExtension(Path.withoutDirectory(file));
    if (!hasIcon(id, file)) issue(file, 'Has no health icon, it looks for ${CHARACTERS}$id/icon-$id.png.');
  }

  function hasIcon(id:String, from:String):Bool
  {
    for (path in ['$CHARACTERS$id/icon-$id.png', 'images/icons/icon-$id.png', 'images/icons/$id.png'])
      if (has(path, from)) return true;
    final suffix:String = '/icon-$id.png';
    return Lambda.exists(list, file -> file.endsWith(suffix));
  }

  function checkStage(file:String, data:Dynamic):Void
  {
    final props:Dynamic = field(data, 'props');
    if (Std.isOfType(props, Array)) for (prop in (props : Array<Dynamic>))
    {
      final name:String = field(prop, 'name') ?? Std.string(field(prop, 'assetPath'));
      checkAsset(file, field(prop, 'assetPath'), field(prop, 'animType'), field(prop, 'animations'), 'The prop "$name"');
    }
    final characters:Dynamic = field(data, 'characters');
    if (characters == null) return;
    for (id in DEFAULT_CHARACTERS)
      if (field(characters, id) == null) issue(file, 'Doesn\'t say where "$id" stands.');
  }

  function checkNoteStyle(file:String, data:Dynamic):Void
  {
    final assets:Dynamic = field(data, 'assets');
    if (assets == null)
    {
      issue(file, 'Has no "assets".', true);
      return;
    }
    for (name in Reflect.fields(assets))
    {
      final asset:Dynamic = field(assets, name);
      final path:Dynamic = field(asset, 'assetPath');
      if (Std.isOfType(path, String) && !name.toLowerCase().contains('sound') && !name.toLowerCase().startsWith('countdown')) checkAsset(file, path, field(asset, 'renderType'), null, '"$name"');
    }
    final fallback:Null<String> = field(data, 'fallback');
    if (fallback != null && !has('$NOTE_STYLES$fallback/$fallback.json', file)) issue(file, 'Starts from the note style "$fallback", and it doesn\'t exist.', true);
  }

  function checkLevel(file:String, data:Dynamic):Void
  {
    final songs:Array<String> = texts(field(data, 'songs'));
    if (songs.length == 0) issue(file, 'Has no songs.', true);
    for (song in songs)
      if (!has('$SONGS$song/$song-metadata.json', file)) issue(file, 'Has the song "$song", and it doesn\'t exist.', true);
    checkAsset(file, field(data, 'titleAsset'), null, null, 'The title');
  }

  function checkSong(file:String, data:Dynamic):Void
  {
    final rest:Array<String> = file.substr(SONGS.length).split('/');
    if (rest.length != 2) return;
    final id:String = rest[0];
    final name:String = Path.withoutExtension(rest[1]);
    final start:String = '$id-metadata';
    if (!name.startsWith(start)) return;
    final variation:String = name.length > start.length ? name.substr(start.length + 1) : '';
    final ending:String = variation == '' ? '' : '-$variation';
    final folder:String = '$SONGS$id/';
    final play:Dynamic = field(data, 'playData');
    if (play == null)
    {
      issue(file, 'Has no "playData".', true);
      return;
    }

    final chartFile:String = '$folder$id-chart$ending.json';
    final difficulties:Array<String> = texts(field(play, 'difficulties'));
    if (difficulties.length == 0 && variation == '') issue(file, 'Has no difficulties.');
    if (!files.exists(chartFile)) issue(file, 'Has no chart, it looks for $chartFile.', true);
    else
    {
      final notes:Dynamic = field(json(chartFile), 'notes');
      if (notes != null) for (difficulty in difficulties)
        if (field(notes, difficulty) == null) issue(file, 'Has the difficulty "$difficulty", and the chart has no notes for it.', true);
    }

    final characters:Dynamic = field(play, 'characters');
    final instrumental:Null<String> = field(characters, 'instrumental');
    final track:String = instrumental == null || instrumental == '' ? ending : '-$instrumental';
    if (!hasSound('${folder}Inst$track', file) && !hasSound('${folder}Inst', file)) issue(file, 'Has no music, it looks for ${folder}Inst$track.${Constants.EXT_SOUND}.', true);

    for (role in ['player', 'girlfriend', 'opponent'])
    {
      final character:Null<String> = field(characters, role);
      if (character == null || OPTIONAL_CHARACTERS.contains(character)) continue;
      if (!has('$CHARACTERS$character/$character.json', file) && !has('data/characters/$character.json', file)) issue(file, 'Uses the character "$character", and it doesn\'t exist.', true);
    }
    final stage:Null<String> = field(play, 'stage');
    if (stage != null && stage != '' && !has('$STAGES$stage/$stage.json', file) && !has('data/stages/$stage.json', file)) issue(file, 'Uses the stage "$stage", and it doesn\'t exist.', true);
    final noteStyle:Null<String> = field(play, 'noteStyle');
    if (noteStyle != null && noteStyle != '' && !has('$NOTE_STYLES$noteStyle/$noteStyle.json', file) && !has('data/notestyles/$noteStyle.json', file)) issue(file, 'Uses the note style "$noteStyle", and it doesn\'t exist.', true);
    for (other in texts(field(play, 'songVariations')))
      if (!has('$folder$id-metadata-$other.json', file)) issue(file, 'Has the variation "$other", and there is no $id-metadata-$other.json.', true);
    final times:Dynamic = field(data, 'timeChanges');
    if (!Std.isOfType(times, Array) || (times : Array<Dynamic>).length == 0) issue(file, 'Doesn\'t say the BPM, in "timeChanges".', true);
  }

  function hasSound(path:String, from:String):Bool
  {
    for (extension in ['ogg', 'mp3', 'wav', 'opus', 'flac'])
      if (has('$path.$extension', from)) return true;
    return false;
  }
}
