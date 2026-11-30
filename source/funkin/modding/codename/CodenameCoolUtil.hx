package funkin.modding.codename;

import flixel.FlxSprite;
import flixel.tweens.FlxEase;
import flixel.util.FlxColor;

using StringTools;

class CodenameCoolUtil
{
  public static function fpsLerp(v1:Float, v2:Float, ratio:Float):Float
  {
    return flixel.math.FlxMath.lerp(v1, v2, Math.min(1, ratio * 60 * FlxG.elapsed));
  }

  public static function getDefault(value:Dynamic, fallback:Dynamic):Dynamic
  {
    return value == null ? fallback : value;
  }

  public static function getDefaultFloat(value:Float, fallback:Float):Float
  {
    return Math.isNaN(value) ? fallback : value;
  }

  public static function maxInt(a:Int, b:Int):Int
  {
    return a > b ? a : b;
  }

  public static function minInt(a:Int, b:Int):Int
  {
    return a < b ? a : b;
  }

  public static function boundTo(value:Float, min:Float, max:Float):Float
  {
    return Math.max(min, Math.min(max, value));
  }

  public static function playMenuSFX(menuSFX:Int = 0, volume:Float = 1):Dynamic
  {
    final key:String = switch (menuSFX)
    {
      case 1: 'confirmMenu';
      case 2: 'cancelMenu';
      default: 'scrollMenu';
    };
    return FlxG.sound.play(funkin.Paths.sound(key), volume);
  }

  public static function playMenuSong(fadeIn:Bool = false):Void
  {
    funkin.audio.FunkinSound.playMusic('freakyMenu', {overrideExisting: false, restartTrack: false});
  }

  public static function playMusic(path:String, persist:Bool = false, volume:Float = 1, looped:Bool = true, bpm:Float = 102):Void
  {
    FlxG.sound.playMusic(path, volume, looped);
    if (FlxG.sound.music != null) FlxG.sound.music.persist = persist;
  }

  public static function coolTextFile(path:String):Array<String>
  {
    final full:String = path.startsWith('assets/') ? path : 'assets/$path';
    if (!openfl.utils.Assets.exists(full)) return [];
    return [for (line in openfl.utils.Assets.getText(full).split('\n')) if (StringTools.trim(line).length > 0) StringTools.trim(line)];
  }

  public static function parseJson(path:String):Dynamic
  {
    final full:String = path.startsWith('assets/') ? path : 'assets/$path';
    if (!openfl.utils.Assets.exists(full)) return null;
    return haxe.Json.parse(openfl.utils.Assets.getText(full));
  }

  public static function getColorFromDynamic(value:Dynamic):Null<FlxColor>
  {
    if (value == null) return null;
    if (Std.isOfType(value, Int)) return FlxColor.fromInt(value);
    if (Std.isOfType(value, Array))
    {
      final list:Array<Dynamic> = value;
      return FlxColor.fromRGB(Std.int(list[0] ?? 0), Std.int(list[1] ?? 0), Std.int(list[2] ?? 0), Std.int(list[3] ?? 255));
    }
    return FlxColor.fromString(Std.string(value));
  }

  public static function flxeaseFromString(mainEase:String, ?suffix:String):Float->Float
  {
    if (mainEase == null || mainEase == 'linear' || mainEase == 'CLASSIC') return FlxEase.linear;
    final func:Dynamic = Reflect.field(FlxEase, mainEase + (suffix ?? ''));
    return func != null && Reflect.isFunction(func) ? cast func : FlxEase.linear;
  }

  public static function setGraphicSizeFloat(sprite:FlxSprite, width:Float = 0, height:Float = 0):Void
  {
    if (width <= 0 && height <= 0) return;
    final scaleX:Float = width / sprite.frameWidth;
    final scaleY:Float = height / sprite.frameHeight;
    sprite.scale.x = width <= 0 ? scaleY : scaleX;
    sprite.scale.y = height <= 0 ? scaleX : scaleY;
  }

  public static function parseNumberRange(input:String):Array<Int>
  {
    return CodenameDataConverter.parseRange(input);
  }

  public static function loadAnimatedGraphic(sprite:FlxSprite, path:String, fps:Float = 24):FlxSprite
  {
    final xml:String = haxe.io.Path.withoutExtension(path) + '.xml';
    if (openfl.utils.Assets.exists(xml))
    {
      sprite.frames = flixel.graphics.frames.FlxAtlasFrames.fromSparrow(path, openfl.utils.Assets.getText(xml));
      sprite.animation.addByPrefix('idle', '', fps, true);
      sprite.animation.play('idle');
    }
    else
      sprite.loadGraphic(path);
    return sprite;
  }

  public static function getLuminance(color:FlxColor):Float
  {
    return (0.2126 * color.redFloat + 0.7152 * color.greenFloat + 0.0722 * color.blueFloat);
  }
}
