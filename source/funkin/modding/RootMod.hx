package funkin.modding;

#if sys
import sys.FileSystem;

using StringTools;

class RootMod
{
  public static final DIR:String = 'psych-global';

  public static final TITLE:String = 'Global Mod';

  public static final FOLDERS:Array<String> = [
    'scripts', 'images', 'songs', 'data', 'characters', 'stages', 'weeks', 'custom_events', 'custom_notetypes', 'music', 'sounds', 'shaders', 'fonts',
    'videos', 'notetypes', 'events', 'gameplay', 'ui'
  ];

  public static final FILES:Array<String> = [
    '_polymod_meta.json', '_polymod_icon.png', '_multislice_psych.json', '_multislice_codename.json', 'pack.json', 'pack.png'
  ];

  static final CONTENT_FOLDERS:Array<String> = [
    'scripts', 'images', 'songs', 'data', 'characters', 'stages', 'weeks', 'custom_events', 'custom_notetypes', 'music', 'sounds', 'shaders', 'fonts',
    'videos', 'notetypes', 'events'
  ];

  public static function isRootEntry(name:String):Bool
  {
    final lower:String = name.toLowerCase();
    return FOLDERS.contains(lower) || FILES.contains(lower);
  }

  public static function hasContent(modRoot:String):Bool
  {
    try
    {
      if (!FileSystem.exists(modRoot) || !FileSystem.isDirectory(modRoot)) return false;
      for (entry in FileSystem.readDirectory(modRoot))
      {
        if (!CONTENT_FOLDERS.contains(entry.toLowerCase())) continue;
        final path:String = haxe.io.Path.join([modRoot, entry]);
        if (FileSystem.isDirectory(path) && FileSystem.readDirectory(path).length > 0) return true;
      }
    }
    catch (e:Dynamic) {}
    return false;
  }

  public static function entries(modRoot:String):Array<String>
  {
    try
    {
      return [for (entry in FileSystem.readDirectory(modRoot)) if (isRootEntry(entry)) entry];
    }
    catch (e:Dynamic)
    {
      return [];
    }
  }
}
#end
