package funkin.ui.gamebanana;

#if (FEATURE_ONE_CLICK_INSTALL && sys)
import flixel.FlxSprite;
import flixel.system.FlxAssets.FlxGraphicAsset;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.assets.Paths;
import funkin.audio.FunkinSound;
import funkin.util.mobile.DeviceSupport;

class GameBananaTheme
{
  public static final PANEL:FlxColor = 0xF0161A26;

  public static final RAISED:FlxColor = 0xFF232A3B;

  public static final HOVER:FlxColor = 0xFF2F3850;

  public static final LINE:FlxColor = 0xFF39435E;

  public static final TEXT:FlxColor = 0xFFF3F5FB;

  public static final MUTED:FlxColor = 0xFFA0AAC2;

  public static final YELLOW:FlxColor = 0xFFFFD232;

  public static final GREEN:FlxColor = 0xFF5BE08F;

  public static final BLUE:FlxColor = 0xFF5CC8FF;

  public static final RED:FlxColor = 0xFFFF6B6B;

  public static final ORANGE:FlxColor = 0xFFFFA04A;

  static final FONT:String = 'ui/fonts/Quantico';

  static final FONT_BOLD:String = 'ui/fonts/quantico-bold';

  public static function text(x:Float, y:Float, width:Float, size:Int, color:FlxColor = FlxColor.WHITE, bold:Bool = false, align:FlxTextAlign = LEFT):FlxText
  {
    final label:FlxText = new FlxText(x, y, width, '', size);
    label.setFormat(Paths.font(bold ? FONT_BOLD : FONT), size, color, align);
    label.scrollFactor.set();
    return label;
  }

  public static function iconAsset(name:String):FlxGraphicAsset
  {
    return Paths.file('ui/icons/$name', 'png').toFlxGraphicAsset();
  }

  public static function icon(name:String, x:Float, y:Float, size:Int, color:FlxColor = FlxColor.WHITE):FlxSprite
  {
    final sprite:FlxSprite = new FlxSprite(x, y);
    setIcon(sprite, name, size);
    sprite.color = color;
    return sprite;
  }

  public static function setIcon(sprite:FlxSprite, name:String, size:Int):Void
  {
    final x:Float = sprite.x;
    final y:Float = sprite.y;
    sprite.loadGraphic(iconAsset(name));
    sprite.setGraphicSize(size, size);
    sprite.updateHitbox();
    sprite.setPosition(x, y);
    sprite.antialiasing = true;
    sprite.scrollFactor.set();
  }

  public static function image(name:String):FlxGraphicAsset
  {
    return Paths.file('ui/gamebanana/$name', 'png').toFlxGraphicAsset();
  }

  public static function playMove():Void
  {
    FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), 0.4);
    DeviceSupport.haptic(TICK);
  }

  public static function playConfirm(volume:Float = 0.6):Void
  {
    FunkinSound.playOnce(Paths.sound('ui/main-menu/confirm-menu').toFlxSoundAsset(), volume);
    DeviceSupport.haptic(TAP);
  }

  public static function playCancel(volume:Float = 0.6):Void
  {
    FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu').toFlxSoundAsset(), volume);
  }

  public static function ago(time:Float):String
  {
    if (time <= 0) return '';
    final seconds:Float = Math.max(0, Date.now().getTime() / 1000 - time);
    final steps:Array<{size:Float, name:String}> = [
      {size: 31536000, name: 'year'},
      {size: 2592000, name: 'month'},
      {size: 604800, name: 'week'},
      {size: 86400, name: 'day'},
      {size: 3600, name: 'hour'},
      {size: 60, name: 'minute'}
    ];
    for (step in steps)
    {
      final count:Int = Std.int(seconds / step.size);
      if (count >= 1) return '$count ${step.name}${count == 1 ? '' : 's'} ago';
    }
    return 'just now';
  }

  public static function shorten(text:String, length:Int):String
  {
    return text.length > length ? text.substr(0, length - 1) + '…' : text;
  }
}
#end
