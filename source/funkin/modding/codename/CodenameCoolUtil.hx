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
    final func:Dynamic = FlxEase.find(mainEase + (suffix ?? ''));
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

  public static function isNaN(value:Dynamic):Bool
  {
    return (Std.isOfType(value, Float) || Std.isOfType(value, Int)) && Math.isNaN(value);
  }

  public static function isNotNull(value:Dynamic):Bool
  {
    return value != null && !isNaN(value);
  }

  public static function positiveModulo(dividend:Float, divisor:Float):Float
  {
    return ((dividend % divisor) + divisor) % divisor;
  }

  public static function positiveModuloInt(dividend:Int, divisor:Int):Int
  {
    return ((dividend % divisor) + divisor) % divisor;
  }

  public static function first(array:Array<Dynamic>):Dynamic
  {
    return array == null || array.length == 0 ? null : array[0];
  }

  public static function last(array:Array<Dynamic>):Dynamic
  {
    return array == null || array.length == 0 ? null : array[array.length - 1];
  }

  public static function setFieldDefault(object:Dynamic, name:String, defaultValue:Dynamic):Dynamic
  {
    final current:Dynamic = Reflect.field(object, name);
    if (current != null) return current;
    Reflect.setField(object, name, defaultValue);
    return defaultValue;
  }

  public static function addZeros(text:String, length:Int):String
  {
    while (text.length < length)
      text = '0$text';
    return text;
  }

  public static function addEndZeros(text:String, length:Int):String
  {
    while (text.length < length)
      text = '${text}0';
    return text;
  }

  public static function getSizeString(size:Float):String
  {
    final labels:Array<String> = ['B', 'KB', 'MB', 'GB', 'TB'];
    var value:Float = size;
    var label:Int = 0;
    while (value >= 1024 && label < labels.length - 1)
    {
      label++;
      value /= 1024;
    }
    return Std.int(value) + (label <= 1 ? '' : '.' + addZeros(Std.string(Std.int((value % 1) * 100)), 2)) + labels[label];
  }

  public static function getFPSRatio(ratio:Float, ?delta:Float):Float
  {
    return 1.0 - Math.pow(1.0 - ratio, (delta ?? FlxG.elapsed) * 60);
  }

  public static function lerpColor(from:FlxColor, to:FlxColor, ratio:Float, fpsSensitive:Bool = false):FlxColor
  {
    return FlxColor.interpolate(from, to, fpsSensitive ? ratio : getFPSRatio(ratio));
  }

  public static function numberArray(max:Int, min:Int = 0):Array<Int>
  {
    return [for (i in min...max) i];
  }

  public static function switchAnimFrames(first:flixel.animation.FlxAnimation, second:flixel.animation.FlxAnimation):Void
  {
    if (first == null || second == null) return;
    final frames:Array<Int> = first.frames;
    first.frames = second.frames;
    second.frames = frames;
  }

  public static function swapAnims(animation:flixel.animation.FlxAnimationController, first:String, second:String):Void
  @:privateAccess {
    final firstAnim:Null<flixel.animation.FlxAnimation> = animation.getByName(first);
    final secondAnim:Null<flixel.animation.FlxAnimation> = animation.getByName(second);
    animation._animations.remove(first);
    animation._animations.remove(second);
    if (firstAnim != null)
    {
      firstAnim.name = second;
      animation._animations.set(second, firstAnim);
    }
    if (secondAnim != null)
    {
      secondAnim.name = first;
      animation._animations.set(first, secondAnim);
    }
  }

  public static function setUnstretchedGraphicSize(sprite:FlxSprite, width:Int, height:Int, fill:Bool = true, maxScale:Float = 0):Void
  {
    sprite.setGraphicSize(width, height);
    sprite.updateHitbox();
    var scale:Float = fill ? Math.max(sprite.scale.x, sprite.scale.y) : Math.min(sprite.scale.x, sprite.scale.y);
    if (maxScale > 0 && scale > maxScale) scale = maxScale;
    sprite.scale.set(scale, scale);
  }

  public static function setSpriteSize(sprite:FlxSprite, width:Float, height:Float):Void
  {
    sprite.scale.set(width / sprite.frameWidth, height / sprite.frameHeight);
    sprite.updateHitbox();
  }

  public static function cameraCenter(object:flixel.FlxObject, camera:flixel.FlxCamera, ?axes:flixel.util.FlxAxes):Void
  {
    final mode:flixel.util.FlxAxes = axes ?? XY;
    if (mode.x) object.x = (camera.width - object.width) / 2;
    if (mode.y) object.y = (camera.height - object.height) / 2;
  }

  public static function resetSprite(sprite:FlxSprite, x:Float, y:Float):Void
  {
    sprite.reset(x, y);
    sprite.alpha = 1;
    sprite.visible = true;
    sprite.active = true;
    sprite.acceleration.set();
    sprite.velocity.set();
    sprite.drag.set();
    sprite.antialiasing = FlxSprite.defaultAntialiasing;
    flixel.tweens.FlxTween.cancelTweensOf(sprite);
  }

  public static function keyToString(key:Null<flixel.input.keyboard.FlxKey>):String
  {
    if (key == null || (key : Int) <= 0) return '---';
    return switch (key)
    {
      case LEFT: '\u2190';
      case DOWN: '\u2193';
      case UP: '\u2191';
      case RIGHT: '\u2192';
      case ESCAPE: 'ESC';
      case BACKSPACE: '[\u2190]';
      default: key.toString();
    };
  }

  public static function indexOfFromLast(array:Array<Dynamic>, element:Dynamic):Int
  {
    return array.lastIndexOf(element);
  }

  public static function pushGroup(array:Array<Dynamic>, items:Array<Dynamic>):Array<Dynamic>
  {
    for (item in items)
      array.push(item);
    return array;
  }

  public static function pushOnce(array:Array<Dynamic>, element:Dynamic):Void
  {
    if (!array.contains(element)) array.push(element);
  }

  public static function contains(array:Array<Dynamic>, element:Dynamic):Bool
  {
    return array.contains(element);
  }

  public static function clear(array:Array<Dynamic>):Array<Dynamic>
  {
    array.resize(0);
    return array;
  }

  public static function timeToStr(time:Float):String
  {
    return '${addZeros(Std.string(Std.int(time / 60000)), 2)}:${addZeros(Std.string(Std.int(time / 1000) % 60), 2)}.${addZeros(Std.string(Std.int(time % 1000)), 3)}';
  }

  public static function replay(sound:flixel.sound.FlxSound):Void
  {
    sound.play(true, 0);
  }

  public static function floorInt(value:Float):Int
  {
    var result:Int = Std.int(value);
    if (value < 0 && result != value) result--;
    return result;
  }

  public static function quantize(value:Float, quant:Float):Float
  {
    return Math.fround(value * quant) / quant;
  }

  public static function getFilename(file:String):String
  {
    return new haxe.io.Path(file).file;
  }

  public static function getClosestAngle(angle:Float, targetAngle:Float):Float
  {
    var diff:Float = angle - targetAngle;
    if (diff < -180) diff += 360;
    else if (diff > 180) diff -= 360;
    return angle - diff;
  }

  public static function sortAlphabetically(array:Array<String>, lowercase:Bool = false):Array<String>
  {
    array.sort((a, b) ->
    {
      final left:String = lowercase ? a.toLowerCase() : a;
      final right:String = lowercase ? b.toLowerCase() : b;
      return left < right ? -1 : (left > right ? 1 : 0);
    });
    return array;
  }

  public static function repeat(text:String, times:Int):String
  {
    final buffer:StringBuf = new StringBuf();
    for (_ in 0...times)
      buffer.add(text);
    return buffer.toString();
  }

  public static function bound(value:Float, min:Float, max:Float):Float
  {
    return value < min ? min : (value > max ? max : value);
  }

  public static function boundInt(value:Int, min:Int, max:Int):Int
  {
    return value < min ? min : (value > max ? max : value);
  }

  public static function boolToInt(value:Bool):Int
  {
    return value ? 1 : 0;
  }

  public static function formatNumberRange(numbers:Array<Int>, separator:String = ','):String
  {
    final parts:Array<String> = [];
    var i:Int = 0;
    while (i < numbers.length)
    {
      final start:Int = numbers[i];
      var end:Int = start;
      var direction:Int = 0;
      if (i + 1 < numbers.length)
      {
        if (numbers[i + 1] == end + 1) direction = 1;
        else if (numbers[i + 1] == end - 1) direction = -1;
      }
      if (direction != 0)
        while (i + 1 < numbers.length && numbers[i + 1] == end + direction)
        {
          end = numbers[i + 1];
          i++;
        }
      if (start == end) parts.push('$start');
      else if (start + direction == end) parts.push('$start,$end');
      else
        parts.push('$start..$end');
      i++;
    }
    return parts.join(separator);
  }

  public static function removeBOM(text:String):String
  {
    return text.replace(String.fromCharCode(0xFEFF), '');
  }

  public static function openURL(url:String):Void
  {
    FlxG.openURL(url);
  }

  public static function preloadCharacter(name:String, ?spriteName:String):Void {}

  public static function deepEqual(a:Dynamic, b:Dynamic):Bool
  {
    if (a == b) return true;
    if (a == null || b == null) return false;
    if (Std.isOfType(a, Array) && Std.isOfType(b, Array))
    {
      final left:Array<Dynamic> = a;
      final right:Array<Dynamic> = b;
      if (left.length != right.length) return false;
      for (i in 0...left.length)
        if (!deepEqual(left[i], right[i])) return false;
      return true;
    }
    if (Reflect.isObject(a) && Reflect.isObject(b) && Type.getClass(a) == null && Type.getClass(b) == null)
    {
      final fields:Array<String> = Reflect.fields(a);
      if (fields.length != Reflect.fields(b).length) return false;
      for (field in fields)
        if (!deepEqual(Reflect.field(a, field), Reflect.field(b, field))) return false;
      return true;
    }
    return false;
  }
}
