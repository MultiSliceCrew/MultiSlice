package funkin.ui.online;

import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.util.FlxSpriteUtil;
import funkin.assets.Paths;

class OnlineShapes
{
  public static function roundRect(width:Float, height:Float, radius:Float, color:FlxColor, x:Float = 0, y:Float = 0):FlxSprite
  {
    final sprite:FlxSprite = new FlxSprite(x, y);
    sprite.makeGraphic(Std.int(Math.max(2, width)), Std.int(Math.max(2, height)), FlxColor.TRANSPARENT, true);
    FlxSpriteUtil.drawRoundRect(sprite, 0, 0, sprite.width, sprite.height, radius * 2, radius * 2, color);
    sprite.antialiasing = true;
    return sprite;
  }

  public static function box(x:Float, y:Float, width:Float, height:Float, color:FlxColor):FlxSprite
  {
    final sprite:FlxSprite = new FlxSprite(x, y).makeGraphic(1, 1, color);
    sprite.scale.set(width, height);
    sprite.updateHitbox();
    return sprite;
  }

  public static function text(x:Float, y:Float, width:Float, size:Int, align:FlxTextAlign = LEFT, color:FlxColor = FlxColor.WHITE):FlxText
  {
    final result:FlxText = new FlxText(x, y, width, '', size);
    result.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), size, color, align);
    return result;
  }
}
