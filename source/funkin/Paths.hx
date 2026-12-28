package funkin;

import animate.FlxAnimateFrames;
import flixel.graphics.frames.FlxAtlasFrames;
import funkin.graphics.FunkinSprite.AtlasSpriteSettings;
import funkin.util.macro.ConsoleMacro;
import haxe.io.Path;
import openfl.display.BitmapData;
import openfl.utils.AssetType;
import polymod.Polymod;

using StringTools;

/**
 * A utility class which handles determining asset paths.
 */
@:nullSafety
@:access(polymod.Polymod)
class Paths implements ConsoleClass
{
  @:deprecated("You don't need to call this function anymore.")
  public static function setCurrentLevel(level:String):Void
  {
    trace('Paths.setCurrentLevel($level) is deprecated, this does nothing!');
  }

  /**
   * Remove a library from an asset path string.
   * @param path The asset path string to remove the library from.
   * @return The asset path string without the library prefix.
   */
  @:allow(funkin.memory.FunkinMemory)
  public static function stripLibrary(key:String):String
  {
    var parts:Array<String> = key.split(':');
    if (parts.length < 2) return key;
    return parts[1];
  }

  /**
   * Fetch a library from an asset path string.
   * @param path The asset path string to get the library from.
   * @return The library name, or 'default' if no library is specified.
   */
  public static function getLibrary(key:String):String
  {
    var parts:Array<String> = key.split(':');
    if (parts.length < 2) return 'default';
    return parts[0];
  }

  public static final IMAGE_EXTENSIONS:Array<String> = ['png', 'astc', 'ktx2', 'ktx', 'dds', 'jpg', 'jpeg', 'bmp', 'tga', 'qoi'];
  public static final SOUND_EXTENSIONS:Array<String> = ['ogg', 'wav', 'mp3'];
  public static final VIDEO_EXTENSIONS:Array<String> = ['mp4', 'webm', 'mov'];
  public static final FONT_EXTENSIONS:Array<String> = ['ttf', 'otf'];
  public static final SCRIPT_EXTENSIONS:Array<String> = ['hxc', 'hx', 'hxs', 'hscript', 'lua', 'luau', 'luaj', 'luajx', 'luajxx', 'luajg', 'luajgx'];

  static final INVALID_SONG_CHARS:EReg = ~/[~&\\;:<>#\/|*]/g;
  static final HIDDEN_SONG_CHARS:EReg = ~/[.,'"%?!]/g;

  /**
   * Whether resolved paths are remembered. Shared with `funkin.assets.Paths`.
   */
  public static var cacheEnabled(get, set):Bool;

  static inline function get_cacheEnabled():Bool
    return funkin.assets.Paths.cacheEnabled;

  static inline function set_cacheEnabled(value:Bool):Bool
    return funkin.assets.Paths.cacheEnabled = value;

  public static function clearCache():Void
  {
    funkin.assets.Paths.clearCache();
  }

  public static function cacheSize():Int
  {
    return funkin.assets.Paths.cacheSize();
  }

  static function getPath(key:String, type:AssetType, ?library:String):String
  {
    return funkin.assets.Paths.resolveIdOrGuess(key, library);
  }

  public static function resolve(key:String, ?library:String):Null<String>
  {
    return funkin.assets.Paths.resolveId(key, library);
  }

  public static function exists(key:String, ?library:String):Bool
  {
    return resolve(key, library) != null;
  }

  public static function findFirst(key:String, extensions:Array<String>, ?library:String):Null<String>
  {
    for (ext in extensions)
    {
      var result:Null<String> = resolve('$key.$ext', library);
      if (result != null) return result;
    }
    return null;
  }

  public static function findAll(key:String, extensions:Array<String>, ?library:String):Array<String>
  {
    var results:Array<String> = [];
    for (ext in extensions)
    {
      var result:Null<String> = resolve('$key.$ext', library);
      if (result != null) results.push(result);
    }
    return results;
  }

  public static function imageExists(key:String, ?library:String):Bool
  {
    return findFirst(key, IMAGE_EXTENSIONS, library) != null;
  }

  public static function soundExists(key:String, ?library:String):Bool
  {
    return exists('$key.${Constants.EXT_SOUND}', library);
  }

  public static function jsonExists(key:String, ?library:String):Bool
  {
    return exists('$key.json', library);
  }

  public static function xmlExists(key:String, ?library:String):Bool
  {
    return exists('$key.xml', library);
  }

  public static function videoExists(key:String, ?library:String):Bool
  {
    return findFirst(key, VIDEO_EXTENSIONS, library) != null;
  }

  public static function anyImage(key:String, ?library:String):String
  {
    return findFirst(key, IMAGE_EXTENSIONS, library) ?? image(key, library);
  }

  public static function anySound(key:String, ?library:String):String
  {
    return findFirst(key, SOUND_EXTENSIONS, library) ?? sound(key, library);
  }

  public static function anyVideo(key:String, ?library:String):String
  {
    return findFirst(key, VIDEO_EXTENSIONS, library) ?? videos(key, library);
  }

  public static function script(key:String, ?library:String):Null<String>
  {
    return findFirst(key, SCRIPT_EXTENSIONS, library);
  }

  public static function getText(key:String, ?library:String):Null<String>
  {
    var path:Null<String> = resolve(key, library);
    if (path == null) return null;
    try
    {
      return Assets.getText(path);
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  public static function getLines(key:String, ?library:String):Array<String>
  {
    var text:Null<String> = getText(key, library);
    if (text == null) return [];
    var lines:Array<String> = [];
    for (line in text.split('\n'))
    {
      var trimmed:String = line.trim();
      if (trimmed.length > 0) lines.push(trimmed);
    }
    return lines;
  }

  public static function getJson(key:String, ?library:String):Dynamic
  {
    var text:Null<String> = getText('$key.json', library);
    if (text == null) return null;
    try
    {
      return haxe.Json.parse(text);
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  public static function getXml(key:String, ?library:String):Null<Xml>
  {
    var text:Null<String> = getText('$key.xml', library);
    if (text == null) return null;
    try
    {
      return Xml.parse(text);
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  public static function getBytes(key:String, ?library:String):Null<haxe.io.Bytes>
  {
    var path:Null<String> = resolve(key, library);
    if (path == null) return null;
    try
    {
      return Assets.getBytes(path);
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  public static function listFolder(folder:String, ?extension:String, recursive:Bool = true, ?modId:String):Array<String>
  {
    return funkin.assets.Paths.listFolder(folder, extension, recursive, modId);
  }

  public static function listNames(folder:String, ?extension:String):Array<String>
  {
    return funkin.assets.Paths.listNames(folder, extension);
  }

  public static function listFolders(folder:String):Array<String>
  {
    return funkin.assets.Paths.listFolders(folder);
  }

  public static function search(pattern:String, ?modId:String):Array<String>
  {
    return funkin.assets.Paths.search(pattern, modId);
  }

  public static function findByName(name:String, ?extensions:Array<String>):Array<String>
  {
    return funkin.assets.Paths.findByName(name, extensions);
  }

  public static function listByMod(modId:String, ?folder:String):Array<String>
  {
    return funkin.assets.Paths.listByMod(modId, folder);
  }

  public static function modOf(path:String):Null<String>
  {
    return funkin.assets.Paths.modOf(path);
  }

  public static function alias(from:String, to:String):Void
  {
    funkin.assets.paths.PathRedirects.alias(from, to);
  }

  public static function aliasFolder(from:String, to:String):Void
  {
    funkin.assets.paths.PathRedirects.aliasFolder(from, to);
  }

  public static function missingReport():String
  {
    return funkin.assets.loading.MissingAssets.report();
  }

  public static function formatToSongPath(name:String):String
  {
    var path:String = INVALID_SONG_CHARS.replace(name.trim().replace(' ', '-'), '-');
    return HIDDEN_SONG_CHARS.replace(path, '').toLowerCase();
  }

  static function variationSuffix(?variation:String):String
  {
    return (variation == null || variation == '' || variation == Constants.DEFAULT_VARIATION) ? '' : '-$variation';
  }

  public static function songFolder(song:String):String
  {
    return 'gameplay/songs/${formatToSongPath(song)}';
  }

  public static function chart(song:String, ?variation:String):String
  {
    var id:String = formatToSongPath(song);
    return json('gameplay/songs/$id/$id-chart${variationSuffix(variation)}');
  }

  public static function songMetadata(song:String, ?variation:String):String
  {
    var id:String = formatToSongPath(song);
    return json('gameplay/songs/$id/$id-metadata${variationSuffix(variation)}');
  }

  public static function songExists(song:String, ?variation:String):Bool
  {
    var id:String = formatToSongPath(song);
    return exists('gameplay/songs/$id/$id-metadata${variationSuffix(variation)}.json');
  }

  public static function characterData(id:String):String
  {
    return json('gameplay/characters/$id/$id');
  }

  public static function healthIcon(id:String):String
  {
    return image(funkin.play.components.IconPaths.pathOr(id));
  }

  public static function stageData(id:String):String
  {
    return json('gameplay/stages/$id/$id');
  }

  public static function noteStyle(id:String):String
  {
    return json('gameplay/notestyles/$id/$id');
  }

  public static function getLibraryPath(key:String, library = 'default'):String
  {
    if (library == 'default' || library == 'preload') return 'assets/$key';

    return '$library:assets/$key';
  }

  public static function file(key:String, type:AssetType = TEXT, ?library:String):String
  {
    return getPath(key, type, library);
  }

  public static function animateAtlas(key:String, ?library:String):String
  {
    var animPath:String = Paths.json('$key/Animation', library);
    return haxe.io.Path.directory(animPath);
  }

  public static function txt(key:String, ?library:String):String
  {
    return getPath('$key.txt', TEXT, library);
  }

  public static function frag(key:String, ?library:String):String
  {
    return getPath('$key.frag', TEXT, library);
  }

  public static function vert(key:String, ?library:String):String
  {
    return getPath('$key.vert', TEXT, library);
  }

  public static function xml(key:String, ?library:String):String
  {
    return getPath('$key.xml', TEXT, library);
  }

  public static function json(key:String, ?library:String):String
  {
    return getPath('$key.json', TEXT, library);
  }

  public static function srt(key:String, ?library:String, ?directory:String = ''):String
  {
    return getPath('$directory$key.srt', TEXT, library);
  }

  public static function sound(key:String, ?library:String):String
  {
    return getPath('$key.${Constants.EXT_SOUND}', SOUND, library);
  }

  public static function soundRandom(key:String, min:Int, max:Int, ?library:String):String
  {
    return sound(key + FlxG.random.int(min, max), library);
  }

  public static function music(key:String, ?library:String):String
  {
    return getPath('$key.${Constants.EXT_SOUND}', MUSIC, library);
  }

  public static function videos(key:String, ?library:String):String
  {
    final path:Path = new Path(key);

    if (path.ext != null)
    {
      return getPath(key, BINARY, library);
    }

    return getPath('$key.${Constants.EXT_VIDEO}', BINARY, library);
  }

  public static function voices(song:String, ?suffix:String = ''):String
  {
    if (suffix == null) suffix = ''; // no suffix, for a sorta backwards compatibility with older-ish voice files

    return getPath('gameplay/songs/${song.toLowerCase()}/Voices$suffix.${Constants.EXT_SOUND}', MUSIC);
  }

  /**
   * Gets the path to an `Inst.ogg` song instrumental from songs:assets/songs/`song`/
   * @param song name of the song to get instrumental for
   * @param suffix any suffix to add to end of song name, used for `-erect` variants usually
   * @param withExtension if it should return with the audio file extension `.ogg`.
   * @return String
   */
  public static function inst(song:String, suffix:String = '', withExtension:Bool = true):String
  {
    var ext:String = withExtension ? '.${Constants.EXT_SOUND}' : '';
    return getPath('gameplay/songs/${song.toLowerCase()}/Inst$suffix$ext', MUSIC);
  }

  public static function musicMetadata(key:String, suffix:String = '', ?library:String):String
  {
    return getPath('$key-metadata$suffix.json', TEXT, library);
  }

  public static function image(key:String, ?library:String):String
  {
    return getPath('$key.png', IMAGE, library);
  }

  public static function font(key:String, ext:String = 'ttf', validate:Bool = true):String
  {
    return getPath('$key.$ext', FONT);
  }

  public static function ui(key:String, ?library:String):String
  {
    return xml('ui/$key', library);
  }

  /**
   * Loads an image straight out of a specific mod.
   * @param imagePath The asset path of the image, including its extension.
   * @param modId The mod to load the image from.
   * @return The bitmap, or `null` if the mod has neither version. ASTC is decoded on the CPU when the GPU can't read it.
   */
  public static function getBitmapDataFromMod(imagePath:String, modId:String):Null<BitmapData>
  {
    var bitmap:Null<BitmapData> = Polymod.assetLibrary.getBitmapDataDirectly(imagePath, modId);
    if (bitmap != null) return bitmap;

    var astcBytes:Null<haxe.io.Bytes> = Polymod.assetLibrary.getBytesDirectly(Path.withExtension(imagePath, 'astc'), modId);
    if (astcBytes == null)
    {
      for (ext in funkin.graphics.texture.TextureDecoder.EXTENSIONS)
      {
        final textureBytes:Null<haxe.io.Bytes> = Polymod.assetLibrary.getBytesDirectly(Path.withExtension(imagePath, ext), modId);
        if (textureBytes == null) continue;
        final image:Null<lime.graphics.Image> = funkin.graphics.texture.TextureDecoder.decode(textureBytes);
        if (image != null) return BitmapData.fromImage(image);
      }
      return null;
    }

    var context = FlxG.stage.context3D;
    if (context == null || !context.isASTCSupported())
    {
      final image:Null<lime.graphics.Image> = funkin.graphics.texture.AstcDecoder.decode(astcBytes);
      return image == null ? null : BitmapData.fromImage(image);
    }

    return BitmapData.fromTexture(context.createASTCTexture(openfl.utils.ByteArray.fromBytes(astcBytes)), false);
  }

  // deprecated("Use funkin.assets.Assets.getSparrowAtlas() instead")

  public static function getAtlas(key:String, ?library:String, modId:String = ''):Null<FlxAtlasFrames>
  {
    if (modId == '')
    {
      if (xmlExists(key, library)) return getSparrowAtlas(key, library);
      if (exists('$key.txt', library)) return getPackerAtlas(key, library);
      final loaded:Null<flixel.graphics.frames.FlxFramesCollection> = funkin.graphics.animation.AtlasLoader.load(key);
      return Std.isOfType(loaded, FlxAtlasFrames) ? cast loaded : null;
    }

    if (Polymod.assetLibrary.getTextDirectly(xml(key, library), modId) != null) return getSparrowAtlas(key, library, modId);
    if (Polymod.assetLibrary.getTextDirectly(txt(key, library), modId) != null) return getPackerAtlas(key, library, modId);
    return null;
  }

  public static function getSparrowAtlas(key:String, ?library:String, modId:String = ''):FlxAtlasFrames
  {
    var imagePath:String = image(key, library);
    var xmlPath:String = xml(key, library);

    if (modId != '')
    {
      var bitmap:Null<BitmapData> = getBitmapDataFromMod(imagePath, modId);
      var xml:Null<String> = Polymod.assetLibrary.getTextDirectly(xmlPath, modId);

      if (bitmap == null || xml == null)
      {
        throw 'Could not load FlxAtlasFrames from path "$key" with mod "$modId"';
      }

      return FlxAtlasFrames.fromSparrow(bitmap, xml);
    }
    else
    {
      return FlxAtlasFrames.fromSparrow(imagePath, xmlPath);
    }
  }

  // deprecated("Use funkin.assets.Assets.getAnimateAtlas() instead")

  public static function getAnimateAtlas(key:String, ?library:String, settings:AtlasSpriteSettings):FlxAnimateFrames
  {
    var assetLibrary:String = library ?? '';
    var graphicKey:String = '';

    if (assetLibrary != '')
    {
      graphicKey = animateAtlas(key, assetLibrary);
    }
    else
    {
      graphicKey = animateAtlas(key);
    }

    var validatedSettings:AtlasSpriteSettings = {
      swfMode: settings?.swfMode ?? false,
      cacheOnLoad: settings?.cacheOnLoad ?? false,
      filterQuality: settings?.filterQuality ?? MEDIUM,
      spritemaps: settings?.spritemaps ?? null,
      metadataJson: settings?.metadataJson ?? null,
      cacheKey: settings?.cacheKey ?? null,
      uniqueInCache: settings?.uniqueInCache ?? false,
      onSymbolCreate: settings?.onSymbolCreate ?? null,
      applyStageMatrix: settings?.applyStageMatrix ?? false,
      postStageMatrixApply: settings?.postStageMatrixApply ?? false,
      useRenderTexture: settings?.useRenderTexture ?? false,
    };

    // Validate asset path.
    if (!Assets.exists('${graphicKey}/Animation.json'))
    {
      throw 'No Animation.json file exists at the specified path (${graphicKey})';
    }

    return FlxAnimateFrames.fromAnimate(
      graphicKey,
      validatedSettings.spritemaps,
      validatedSettings.metadataJson,
      validatedSettings.cacheKey,
      validatedSettings.uniqueInCache,
      {
        swfMode: validatedSettings.swfMode,
        cacheOnLoad: validatedSettings.cacheOnLoad,
        filterQuality: validatedSettings.filterQuality,
        onSymbolCreate: validatedSettings.onSymbolCreate
      }
    );
  }

  // deprecated("Use funkin.assets.Assets.getPackerAtlas() instead")

  public static function getPackerAtlas(key:String, ?library:String, modId:String = ''):FlxAtlasFrames
  {
    var imagePath:String = image(key, library);
    var txtPath:String = txt(key, library);

    if (modId != '')
    {
      var bitmap:Null<BitmapData> = getBitmapDataFromMod(imagePath, modId);
      var txt:Null<String> = Polymod.assetLibrary.getTextDirectly(txtPath, modId);

      if (bitmap == null || txt == null)
      {
        throw 'Could not load FlxAtlasFrames from path "$key" with mod "$modId"';
      }

      return FlxAtlasFrames.fromSpriteSheetPacker(bitmap, txt);
    }
    else
    {
      return FlxAtlasFrames.fromSpriteSheetPacker(imagePath, txtPath);
    }
  }
}

enum abstract PathsFunction(String)
{
  public var MUSIC;
  public var INST;
  public var VOICES;
  public var SOUND;
}
