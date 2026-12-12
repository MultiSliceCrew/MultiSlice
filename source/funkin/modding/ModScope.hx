package funkin.modding;

import haxe.Json;
import polymod.Polymod;

using StringTools;

class ModScope
{
  static final GLOBAL_FILES:Array<String> = ['_polymod_meta.json', 'polymod.json', 'pack.json'];

  static var globalCache:Map<String, Bool> = [];

  static var vsliceCache:Map<String, Bool> = [];

  public static function clearCache():Void
  {
    globalCache.clear();
    vsliceCache.clear();
  }

  /**
   * Whether a mod was made for V-Slice, and not converted from Psych Engine or Codename Engine.
   * A mod can say it was made for MultiSlice's own HUD with `"metadata": {"hud": "multislice"}` in its `_polymod_meta.json`.
   */
  public static function isVSliceMod(modId:Null<String>):Bool
  {
    if (modId == null || modId.length == 0) return false;
    final cached:Null<Bool> = vsliceCache.get(modId);
    if (cached != null) return cached;
    var result:Bool = false;
    final meta:Null<polymod.Polymod.ModMetadata> = Polymod.getModMetadata(modId);
    if (meta != null)
    {
      final hud:Null<String> = meta.metadata?.get('hud');
      result = hud == null || hud.toLowerCase() != 'multislice';
      if (result && funkin.modding.psych.PsychModConverter.mods.exists(modId)) result = false;
      #if sys
      if (result && meta.modPath != null && sys.FileSystem.exists(meta.modPath) && sys.FileSystem.isDirectory(meta.modPath))
      {
        for (marker in [funkin.modding.psych.PsychModConverter.MARKER_FILE, funkin.modding.codename.CodenameModConverter.MARKER_FILE])
        {
          if (sys.FileSystem.exists(haxe.io.Path.join([meta.modPath, marker]))) result = false;
        }
      }
      #end
    }
    vsliceCache.set(modId, result);
    return result;
  }

  public static function isGlobal(modId:Null<String>):Bool
  {
    if (modId == null || modId.length == 0) return true;
    if (globalCache.exists(modId)) return globalCache.get(modId);
    var result:Bool = Polymod.isModGlobal(modId);
    if (!result) result = readGlobalFlag(modId);
    globalCache.set(modId, result);
    return result;
  }

  public static function ownerOf(assetPath:Null<String>):Null<String>
  {
    if (assetPath == null) return null;
    try
    {
      return Polymod.getModIdOf(assetPath);
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  public static var isolateAssets:Bool = true;

  public static function scopeImage(key:String, owner:Null<String>):String
  {
    if (!isolateAssets || key == null || key.length == 0 || owner == null || owner.length == 0) return key;
    if (key.indexOf(polymod.backends.PolymodAssetLibrary.SCOPE_MARK) >= 0) return key;
    final base:String = funkin.assets.Paths.image(key, false).toString();
    final scopedPath:String = polymod.backends.PolymodAssetLibrary.scoped(base, owner);
    if (ownerOf(scopedPath) != owner) return key;
    if (ownerOf(base) == owner) return key;
    return polymod.backends.PolymodAssetLibrary.SCOPE_MARK + owner + '/' + key;
  }

  public static function scopeAsset(path:String, owner:Null<String>):String
  {
    if (!isolateAssets || path == null || owner == null || owner.length == 0) return path;
    if (path.indexOf(polymod.backends.PolymodAssetLibrary.SCOPE_MARK) >= 0) return path;
    final scopedPath:String = polymod.backends.PolymodAssetLibrary.scoped(path, owner);
    if (ownerOf(scopedPath) != owner) return path;
    if (ownerOf(path) == owner) return path;
    return scopedPath;
  }

  public static function songOwner(songId:Null<String>):Null<String>
  {
    if (songId == null || songId.length == 0) return null;
    final path:Null<String> = funkin.modding.compat.RegistryData.findEntryPath(songId, '-metadata', 'gameplay/songs/', true);
    return ownerOf(path);
  }

  public static function isGlobalFolderScript(path:String):Bool
  {
    for (prefix in ['assets/scripts/', 'assets/data/scripts/'])
    {
      if (!path.startsWith(prefix)) continue;
      return path.substr(prefix.length).indexOf('/') < 0;
    }
    return false;
  }

  public static function filterGlobalScripts(paths:Array<String>, songId:Null<String>):Array<String>
  {
    return [for (path in paths) if (!isGlobalFolderScript(path) || canRunGlobalScript(path, songId)) path];
  }

  public static function canRunGlobalScript(scriptPath:String, songId:Null<String>):Bool
  {
    final owner:Null<String> = ownerOf(scriptPath);
    if (owner == null || isGlobal(owner)) return true;
    return owner == songOwner(songId);
  }

  static function readGlobalFlag(modId:String):Bool
  {
    @:privateAccess
    final library = Polymod.assetLibrary;
    if (library == null) return false;
    final dir:Null<String> = library.getModDirectory(modId);
    if (dir == null) return false;
    for (file in GLOBAL_FILES)
    {
      try
      {
        final path:String = haxe.io.Path.join([dir, file]);
        if (!library.fileSystem.exists(path)) continue;
        final text:Null<String> = library.fileSystem.getFileContent(path);
        if (text == null) continue;
        final data:Dynamic = Json.parse(funkin.util.JsonUtil.clean(text));
        if (data == null) continue;
        if (Reflect.field(data, 'isGlobal') == true) return true;
      }
      catch (e:Dynamic) {}
    }
    return false;
  }
}
