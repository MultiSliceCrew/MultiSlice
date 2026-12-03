package funkin.modding;

#if sys
import haxe.io.Path;
import sys.FileSystem;

using StringTools;

typedef ModTreeDir =
{
  var mtime:Float;
  var dirs:Array<String>;
  var files:Array<String>;
}

class ModTree
{
  public final root:String;
  public var dirs:Map<String, ModTreeDir> = [];
  public var lower:Map<String, String> = [];
  public var verified:Bool = false;

  public function new(root:String)
  {
    this.root = root;
  }

  public function index():Void
  {
    lower = [];
    for (rel => dir in dirs)
    {
      if (rel.length > 0) lower.set(rel.toLowerCase(), rel);
      for (name in dir.dirs)
        lower.set(ModTreeCache.joinRel(rel, name).toLowerCase(), ModTreeCache.joinRel(rel, name));
      for (name in dir.files)
        lower.set(ModTreeCache.joinRel(rel, name).toLowerCase(), ModTreeCache.joinRel(rel, name));
    }
  }

  public function actual(rel:String, exact:Bool = false):Null<String>
  {
    if (rel.length == 0) return '';
    if (dirs.exists(rel)) return rel;
    final parent:ModTreeDir = dirs.get(ModTreeCache.parentOf(rel));
    if (parent != null && parent.files.contains(ModTreeCache.nameOf(rel))) return rel;
    return exact ? null : lower.get(rel.toLowerCase());
  }

  public function addPath(rel:String, isDir:Bool):Void
  {
    if (rel.length == 0) return;
    final parentRel:String = ModTreeCache.parentOf(rel);
    final name:String = ModTreeCache.nameOf(rel);
    addPath(parentRel, true);
    final parent:ModTreeDir = dirs.get(parentRel);
    if (isDir)
    {
      if (!parent.dirs.contains(name)) parent.dirs.push(name);
      if (!dirs.exists(rel)) dirs.set(rel, {mtime: 0, dirs: [], files: []});
    }
    else if (!parent.files.contains(name)) parent.files.push(name);
    lower.set(rel.toLowerCase(), rel);
  }

  public function removeFile(rel:String):Void
  {
    final parent:Null<ModTreeDir> = dirs.get(ModTreeCache.parentOf(rel));
    if (parent != null) parent.files.remove(ModTreeCache.nameOf(rel));
    if (lower.get(rel.toLowerCase()) == rel) lower.remove(rel.toLowerCase());
  }

  public function files():Array<String>
  {
    final result:Array<String> = [];
    for (rel => dir in dirs)
      for (name in dir.files)
        result.push(ModTreeCache.joinRel(rel, name));
    return result;
  }

  public function stamp():String
  {
    var total:Float = 0;
    var count:Int = 0;
    for (dir in dirs)
    {
      total += dir.mtime;
      count += dir.files.length + dir.dirs.length;
    }
    return '${Lambda.count(dirs)}:$count:$total';
  }
}

class ModTreeCache
{
  public static var enabled:Bool = true;

  static final FORMAT:Int = 1;

  static var trees:Map<String, ModTree> = [];
  static var missing:Map<String, Bool> = [];
  static var extra:Map<String, Dynamic> = [];
  static var loaded:Bool = false;
  static var dirty:Bool = false;
  static var rootRel:String = '';
  static var rootAbs:String = '';

  public static function setRoot(modRoot:String):Void
  {
    final rel:String = clean(modRoot);
    var abs:String = rel;
    try
    {
      abs = clean(FileSystem.absolutePath(modRoot));
    }
    catch (_:Dynamic) {}
    if (rel == rootRel && abs == rootAbs) return;
    rootRel = rel;
    rootAbs = abs;
    trees = [];
    missing = [];
    loaded = false;
  }

  public static function cachePath():String
  {
    var base:String = '';
    try
    {
      base = lime.system.System.applicationStorageDirectory ?? '';
    }
    catch (_:Dynamic) {}
    return Path.join([base.length > 0 ? base : rootRel, base.length > 0 ? 'cache' : '.cache', 'mods.dat']);
  }

  static function ensureLoaded():Void
  {
    if (loaded) return;
    loaded = true;
    try
    {
      final path:String = cachePath();
      if (!FileSystem.exists(path)) return;
      final data:Dynamic = haxe.Unserializer.run(sys.io.File.getContent(path));
      if (data == null || data.format != FORMAT || data.root != rootAbs) return;
      final stored:Map<String, Map<String, ModTreeDir>> = data.trees;
      for (top => dirs in stored)
      {
        final tree:ModTree = new ModTree(top);
        tree.dirs = dirs;
        tree.index();
        trees.set(top, tree);
      }
      if (data.extra != null) extra = data.extra;
    }
    catch (_:Dynamic)
    {
      trees = [];
      extra = [];
    }
  }

  public static function save():Void
  {
    if (!dirty || !enabled) return;
    dirty = false;
    try
    {
      final stored:Map<String, Map<String, ModTreeDir>> = [];
      for (top => tree in trees)
        if (tree.verified) stored.set(top, tree.dirs);
      final path:String = cachePath();
      FileSystem.createDirectory(Path.directory(path));
      final serializer:haxe.Serializer = new haxe.Serializer();
      serializer.useCache = false;
      serializer.serialize({format: FORMAT, root: rootAbs, trees: stored, extra: extra});
      final temp:String = path + '.tmp';
      sys.io.File.saveContent(temp, serializer.toString());
      if (FileSystem.exists(path)) FileSystem.deleteFile(path);
      FileSystem.rename(temp, path);
    }
    catch (_:Dynamic) {}
  }

  public static function revalidate():Void
  {
    for (tree in trees)
      tree.verified = false;
    missing = [];
  }

  public static function clear():Void
  {
    trees = [];
    missing = [];
    extra = [];
    dirty = true;
    try
    {
      final path:String = cachePath();
      if (FileSystem.exists(path)) FileSystem.deleteFile(path);
    }
    catch (_:Dynamic) {}
  }

  public static function getExtra(key:String):Dynamic
  {
    ensureLoaded();
    return extra.get(key);
  }

  public static function setExtra(key:String, value:Dynamic):Void
  {
    ensureLoaded();
    extra.set(key, value);
    dirty = true;
  }

  public static function notifyChanged(path:String):Void
  {
    final found = locate(path, false);
    if (found == null || found.rel.length == 0) return;
    final tree:ModTree = found.tree;
    final full:String = tree.root + '/' + found.rel;
    if (FileSystem.exists(full)) tree.addPath(found.rel, FileSystem.isDirectory(full));
    else
      tree.removeFile(found.rel);
    var rel:String = parentOf(found.rel);
    while (true)
    {
      final dir:Null<ModTreeDir> = tree.dirs.get(rel);
      if (dir != null)
      {
        try
        {
          dir.mtime = FileSystem.stat(rel.length == 0 ? tree.root : tree.root + '/' + rel).mtime.getTime();
        }
        catch (_:Dynamic) {}
      }
      if (rel.length == 0) break;
      rel = parentOf(rel);
    }
    dirty = true;
  }

  public static function exists(path:String, exact:Bool = false):Null<Bool>
  {
    final found = locate(path);
    if (found == null) return null;
    return found.tree.actual(found.rel, exact) != null;
  }

  public static function isDirectory(path:String, exact:Bool = false):Null<Bool>
  {
    final found = locate(path);
    if (found == null) return null;
    final rel:Null<String> = found.tree.actual(found.rel, exact);
    return rel != null && found.tree.dirs.exists(rel);
  }

  public static function readDirectory(path:String, exact:Bool = false):Null<Array<String>>
  {
    final found = locate(path);
    if (found == null) return null;
    final rel:Null<String> = found.tree.actual(found.rel, exact);
    final dir:Null<ModTreeDir> = rel == null ? null : found.tree.dirs.get(rel);
    return dir == null ? [] : dir.dirs.concat(dir.files);
  }

  public static function resolve(path:String):Null<String>
  {
    final found = locate(path);
    if (found == null) return path;
    final rel:Null<String> = found.tree.actual(found.rel);
    if (rel == null) return null;
    return rel.length == 0 ? found.tree.root : found.tree.root + '/' + rel;
  }

  public static function listFiles(root:String):Null<Array<String>>
  {
    final found = locate(root);
    if (found == null || found.rel.length > 0) return null;
    return found.tree.files();
  }

  public static function stamp(root:String):Null<String>
  {
    final found = locate(root);
    if (found == null || found.rel.length > 0) return null;
    return found.tree.stamp();
  }

  static function locate(path:String, verify:Bool = true):Null<{tree:ModTree, rel:String}>
  {
    if (!enabled || rootRel.length == 0 || path == null) return null;
    final full:String = clean(path);
    var rest:Null<String> = null;
    if (full.startsWith(rootRel + '/')) rest = full.substr(rootRel.length + 1);
    else if (rootAbs != rootRel && full.startsWith(rootAbs + '/')) rest = full.substr(rootAbs.length + 1);
    if (rest == null || rest.length == 0) return null;
    final slash:Int = rest.indexOf('/');
    final top:String = slash < 0 ? rest : rest.substr(0, slash);
    if (top.startsWith('.') || top == '..') return null;
    final tree:Null<ModTree> = treeFor(top, verify);
    if (tree == null) return null;
    return {tree: tree, rel: slash < 0 ? '' : rest.substr(slash + 1)};
  }

  static function treeFor(top:String, verify:Bool):Null<ModTree>
  {
    ensureLoaded();
    if (missing.exists(top)) return null;
    var tree:Null<ModTree> = trees.get(top);
    if (tree != null && (tree.verified || !verify)) return tree;
    final root:String = rootRel + '/' + top;
    if (tree != null && isValid(tree, root))
    {
      tree.verified = true;
      return tree;
    }
    if (!FileSystem.exists(root) || !FileSystem.isDirectory(root))
    {
      missing.set(top, true);
      if (trees.remove(top)) dirty = true;
      return null;
    }
    tree = build(root);
    trees.set(top, tree);
    dirty = true;
    return tree;
  }

  static function isValid(tree:ModTree, root:String):Bool
  {
    for (rel => dir in tree.dirs)
    {
      try
      {
        final target:String = rel.length == 0 ? root : root + '/' + rel;
        if (FileSystem.stat(target).mtime.getTime() != dir.mtime) return false;
      }
      catch (_:Dynamic)
      {
        return false;
      }
    }
    return true;
  }

  static function build(root:String):ModTree
  {
    final tree:ModTree = new ModTree(root);
    walk(root, '', tree);
    tree.index();
    tree.verified = true;
    return tree;
  }

  static function walk(root:String, rel:String, tree:ModTree):Void
  {
    final target:String = rel.length == 0 ? root : root + '/' + rel;
    final entry:ModTreeDir = {mtime: 0, dirs: [], files: []};
    try
    {
      entry.mtime = FileSystem.stat(target).mtime.getTime();
      for (name in FileSystem.readDirectory(target))
      {
        if (FileSystem.isDirectory(target + '/' + name)) entry.dirs.push(name);
        else
          entry.files.push(name);
      }
    }
    catch (_:Dynamic) {}
    tree.dirs.set(rel, entry);
    for (name in entry.dirs)
      walk(root, joinRel(rel, name), tree);
  }

  public static inline function joinRel(rel:String, name:String):String
  {
    return rel.length == 0 ? name : rel + '/' + name;
  }

  public static function parentOf(rel:String):String
  {
    final slash:Int = rel.lastIndexOf('/');
    return slash < 0 ? '' : rel.substr(0, slash);
  }

  public static function nameOf(rel:String):String
  {
    final slash:Int = rel.lastIndexOf('/');
    return slash < 0 ? rel : rel.substr(slash + 1);
  }

  static function clean(path:String):String
  {
    var result:String = StringTools.replace(path, '\\', '/');
    if (result.indexOf('/./') >= 0 || result.indexOf('/../') >= 0 || result.startsWith('./') || result.endsWith('/.') || result.endsWith('/..')) result = Path.normalize(result);
    while (result.length > 1 && result.endsWith('/'))
      result = result.substr(0, result.length - 1);
    while (result.indexOf('//') >= 0)
      result = StringTools.replace(result, '//', '/');
    return result;
  }
}
#end
