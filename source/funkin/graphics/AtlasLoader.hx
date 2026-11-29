package funkin.graphics;

import animate.FlxAnimateFrames.FilterQuality;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.graphics.frames.FlxFramesCollection;
import flixel.math.FlxPoint;
import openfl.display.BitmapData;

using StringTools;

enum abstract AtlasFormat(String) from String to String
{
  var SPARROW = 'sparrow';
  var TEXTURE_PACKER_XML = 'texturepacker-xml';
  var TEXTURE_PACKER_JSON = 'texturepacker-json';
  var ASEPRITE = 'aseprite';
  var PACKER = 'packer';
  var LIBGDX = 'libgdx';
  var ANIMATE = 'animateatlas';
  var IMAGE = 'image';
  var NONE = 'none';
}

class AtlasQuality
{
  public static var animateFilterQuality:FilterQuality = #if mobile MEDIUM #else HIGH #end;

  public static var smoothing:Bool = true;

  public static var frameInset:Float = 0;

  public static var keepPixelData:Bool = false;
}

@:nullSafety
class AtlasLoader
{
  public static function detect(key:String):AtlasFormat
  {
    if (funkin.Paths.exists('$key/Animation.json')) return ANIMATE;

    final xml:Null<String> = funkin.Paths.getText('$key.xml');
    if (xml != null) return xml.indexOf('<sprite ') != -1 && xml.indexOf('<SubTexture') == -1 ? TEXTURE_PACKER_XML : SPARROW;

    final json:Null<String> = funkin.Paths.getText('$key.json');
    if (json != null && json.indexOf('"frames"') != -1) return json.indexOf('"aseprite"') != -1 ? ASEPRITE : TEXTURE_PACKER_JSON;

    if (funkin.Paths.exists('$key.atlas')) return LIBGDX;
    if (funkin.Paths.exists('$key.txt')) return PACKER;
    if (funkin.Paths.imageExists(key)) return IMAGE;
    return NONE;
  }

  public static function load(key:String, ?format:AtlasFormat):Null<FlxFramesCollection>
  {
    final kind:AtlasFormat = format ?? detect(key);
    if (kind == NONE || kind == ANIMATE) return null;

    final graphic:Null<FlxGraphic> = loadGraphic(key);
    if (graphic == null) return null;

    var frames:Null<FlxFramesCollection> = null;
    try
    {
      frames = switch (kind)
      {
        case SPARROW:
          FlxAtlasFrames.fromSparrow(graphic, clean(funkin.Paths.getText('$key.xml')));
        case TEXTURE_PACKER_XML:
          FlxAtlasFrames.fromTexturePackerXml(graphic, clean(funkin.Paths.getText('$key.xml')));
        case TEXTURE_PACKER_JSON:
          FlxAtlasFrames.fromTexturePackerJson(graphic, clean(funkin.Paths.getText('$key.json')), true);
        case ASEPRITE:
          FlxAtlasFrames.fromAseprite(graphic, clean(funkin.Paths.getText('$key.json')));
        case LIBGDX:
          FlxAtlasFrames.fromLibGdx(graphic, clean(funkin.Paths.getText('$key.atlas')));
        case PACKER:
          FlxAtlasFrames.fromSpriteSheetPacker(graphic, clean(funkin.Paths.getText('$key.txt')));
        case IMAGE:
          graphic.imageFrame;
        default:
          null;
      }
    }
    catch (e:Dynamic)
    {
      frames = null;
    }

    if (frames == null) return null;
    return applyInset(frames);
  }

  public static function loadGraphic(key:String):Null<FlxGraphic>
  {
    final path:Null<String> = funkin.Paths.findFirst(key, funkin.Paths.IMAGE_EXTENSIONS);
    if (path == null) return null;

    final existing:Null<FlxGraphic> = FlxG.bitmap.get(path);
    if (existing != null) return existing;

    try
    {
      final bitmap:Null<BitmapData> = funkin.Assets.getBitmapData(path);
      if (bitmap == null) return null;
      final graphic:Null<FlxGraphic> = FlxG.bitmap.add(bitmap, false, path);
      if (graphic == null) return null;
      graphic.persist = false;
      return graphic;
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  public static function clean(text:Null<String>):String
  {
    if (text == null) return '';
    return text.replace(String.fromCharCode(0xFEFF), '').trim();
  }

  static function applyInset(frames:FlxFramesCollection):FlxFramesCollection
  {
    if (AtlasQuality.frameInset <= 0) return frames;
    final border:FlxPoint = FlxPoint.get(AtlasQuality.frameInset, AtlasQuality.frameInset);
    final result:FlxFramesCollection = frames.addBorder(border);
    border.put();
    return result;
  }
}
