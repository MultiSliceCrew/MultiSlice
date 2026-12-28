package funkin.modding.legacy;

using StringTools;

/**
 * Presents the files of a mod made for older versions of V-Slice at the paths the game uses now,
 * so they replace the base game assets and data like they did before the assets were reorganized.
 */
class LegacyLayout
{
  static final LEGACY_FOLDERS:Array<String> = [
    'images', 'data', 'sounds', 'music', 'songs', 'shaders', 'fonts', 'videos', 'shared', 'preload', 'tutorial', 'week1', 'week2', 'week3', 'week4',
    'week5', 'week6', 'week7', 'weekend1'
  ];

  static final MODERN_FOLDERS:Array<String> = ['gameplay', 'ui'];

  static final DATA_FOLDERS:Array<{from:String, to:String, nested:Bool}> = [
    {from: 'data/characters/', to: 'gameplay/characters/', nested: true},
    {from: 'data/stages/', to: 'gameplay/stages/', nested: true},
    {from: 'data/notestyles/', to: 'gameplay/notestyles/', nested: true},
    {from: 'data/players/', to: 'gameplay/playable-characters/', nested: true},
    {from: 'data/dialogue/boxes/', to: 'gameplay/dialogue/boxes/', nested: true},
    {from: 'data/dialogue/conversations/', to: 'gameplay/dialogue/conversations/', nested: true},
    {from: 'data/dialogue/speakers/', to: 'gameplay/dialogue/speakers/', nested: true},
    {from: 'data/ui/freeplay/albums/', to: 'ui/freeplay/albums/', nested: false},
    {from: 'data/ui/freeplay/styles/', to: 'ui/freeplay/styles/', nested: true},
    {from: 'data/stickerpacks/', to: 'ui/loading/stickers/stickerpacks/', nested: false},
    {from: 'data/levels/', to: 'ui/story-mode/levels/', nested: false},
    {from: 'data/songs/', to: 'gameplay/songs/', nested: false}
  ];

  /**
   * Maps each current path to the legacy file of the mod that provides it.
   */
  public final files:Map<String, String> = [];

  final lowerFiles:Map<String, String> = [];
  final folders:Map<String, Array<String>> = [];
  final lowerFolders:Map<String, String> = [];

  public var isLegacy(default, null):Bool = false;

  public function new(realFiles:Array<String>)
  {
    isLegacy = detect(realFiles);
    if (!isLegacy) return;

    final existing:Map<String, Bool> = [];
    for (file in realFiles)
      existing.set(file.toLowerCase(), true);

    for (file in realFiles)
    {
      final target:Null<String> = mapFile(file);
      if (target == null || target == file || existing.exists(target.toLowerCase()) || lowerFiles.exists(target.toLowerCase())) continue;
      files.set(target, file);
      lowerFiles.set(target.toLowerCase(), file);
      addFolders(target);
    }
  }

  public static function detect(realFiles:Array<String>):Bool
  {
    var legacy:Bool = false;
    for (file in realFiles)
    {
      final slash:Int = file.indexOf('/');
      if (slash < 0) continue;
      final top:String = file.substr(0, slash).toLowerCase();
      if (MODERN_FOLDERS.contains(top)) return false;
      if (LEGACY_FOLDERS.contains(top)) legacy = true;
    }
    return legacy;
  }

  public function resolve(relative:String):Null<String>
  {
    return files.get(relative) ?? lowerFiles.get(relative.toLowerCase());
  }

  public function isFolder(relative:String):Bool
  {
    return folders.exists(relative) || lowerFolders.exists(relative.toLowerCase());
  }

  public function children(relative:String):Array<String>
  {
    final key:Null<String> = folders.exists(relative) ? relative : lowerFolders.get(relative.toLowerCase());
    return key == null ? [] : folders.get(key) ?? [];
  }

  function addFolders(path:String):Void
  {
    final parts:Array<String> = path.split('/');
    var parent:String = '';
    for (i in 0...parts.length)
    {
      final name:String = parts[i];
      final list:Array<String> = folders.get(parent) ?? [];
      if (!list.contains(name)) list.push(name);
      folders.set(parent, list);
      lowerFolders.set(parent.toLowerCase(), parent);
      if (i < parts.length - 1) parent = parent == '' ? name : '$parent/$name';
    }
  }

  /**
   * @param file A file of the mod, relative to the mod folder.
   * @return Where the game looks for that file now, or `null` if it did not move.
   */
  public static function mapFile(file:String):Null<String>
  {
    final lower:String = file.toLowerCase();
    if (lower.endsWith('.hxc') || lower.endsWith('.hscript') || lower.endsWith('.lua') || haxe.io.Path.extension(lower).startsWith('luaj') || lower.startsWith('_')) return null;

    var target:Null<String> = known(file);
    target ??= mapSong(file);

    var stripped:String = file;
    final slash:Int = file.indexOf('/');
    if (slash > 0 && funkin.modding.compat.Paths.isLegacyLibrary(file.substr(0, slash)))
    {
      stripped = file.substr(slash + 1);
      target ??= known(stripped);
    }

    target ??= mapData(stripped);
    target ??= mapSong(stripped);
    target ??= mapIcon(stripped);

    return target;
  }

  static function known(path:String):Null<String>
  {
    final moved:Null<String> = funkin.modding.compat.Paths.findMovedPath('assets/$path');
    if (moved == null || !moved.startsWith('assets/')) return null;
    return moved.substr('assets/'.length);
  }

  static function mapData(path:String):Null<String>
  {
    if (!path.toLowerCase().endsWith('.json')) return null;

    for (folder in DATA_FOLDERS)
    {
      if (!path.startsWith(folder.from)) continue;
      final rest:String = path.substr(folder.from.length);
      if (!folder.nested || rest.contains('/')) return folder.to + rest;
      final id:String = haxe.io.Path.withoutExtension(rest);
      return '${folder.to}$id/$rest';
    }

    return null;
  }

  static function mapSong(path:String):Null<String>
  {
    if (!path.startsWith('songs/')) return null;
    final rest:String = path.substr('songs/'.length);
    final slash:Int = rest.indexOf('/');
    if (slash <= 0) return null;
    return 'gameplay/songs/' + rest.substr(0, slash).toLowerCase() + rest.substr(slash);
  }

  static function mapIcon(path:String):Null<String>
  {
    if (!path.startsWith('images/icons/')) return null;
    final name:String = path.substr('images/icons/'.length);
    if (name.contains('/')) return null;
    final extension:String = haxe.io.Path.extension(name).toLowerCase();
    if (extension != 'png' && extension != 'xml') return null;
    final base:String = haxe.io.Path.withoutExtension(name);
    final id:String = base.startsWith('icon-') ? base.substr('icon-'.length) : base;
    if (id.length == 0) return null;
    return 'gameplay/characters/$id/icon-$id.$extension';
  }
}
