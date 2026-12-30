package funkin.modding.psych;

import flixel.FlxSprite;
import flixel.ui.FlxBar;
import flixel.util.FlxColor;
import funkin.play.PlayState;

@:keep
class PsychHealthBarSide
{
  public var color(get, set):Int;
  public var alpha(get, set):Float;
  public var visible(get, set):Bool;

  final left:Bool;

  public function new(left:Bool)
  {
    this.left = left;
  }

  function get_color():Int
  {
    final game:Null<PlayState> = PlayState.instance;
    return game == null ? FlxColor.WHITE : game.healthBarColors[left ? 0 : 1];
  }

  function set_color(value:Int):Int
  {
    final game:Null<PlayState> = PlayState.instance;
    if (game != null)
    {
      if (left) game.setHealthBarColors(value, null);
      else
        game.setHealthBarColors(null, value);
    }
    return value;
  }

  function get_alpha():Float
  {
    return PlayState.instance?.healthBar?.alpha ?? 1;
  }

  function set_alpha(value:Float):Float
  {
    final bar:Null<FlxBar> = PlayState.instance?.healthBar;
    if (bar != null) bar.alpha = value;
    return value;
  }

  function get_visible():Bool
  {
    return PlayState.instance?.healthBar?.visible ?? false;
  }

  function set_visible(value:Bool):Bool
  {
    final bar:Null<FlxBar> = PlayState.instance?.healthBar;
    if (bar != null) bar.visible = value;
    return value;
  }
}

class PsychHealthBar
{
  public static final NOT_FOUND:Dynamic = {};

  static final leftSide:PsychHealthBarSide = new PsychHealthBarSide(true);
  static final rightSide:PsychHealthBarSide = new PsychHealthBarSide(false);

  public static function isHealthBar(target:Dynamic):Bool
  {
    final game:Null<PlayState> = PlayState.instance;
    return game != null && target != null && target == game.healthBar;
  }

  public static function getField(bar:FlxBar, key:String):Dynamic
  {
    final game:Null<PlayState> = PlayState.instance;
    if (game == null) return NOT_FOUND;
    return switch (key)
    {
      case 'bg': game.healthBarBG;
      case 'leftBar': leftSide;
      case 'rightBar': rightSide;
      case 'leftToRight': bar.fillDirection == LEFT_TO_RIGHT;
      case 'barCenter': center(bar);
      case 'bounds': {min: bar.min, max: bar.max};
      case 'enabled': true;
      case 'valueFunction': () -> bar.value;
      case 'setBounds': (min:Float, max:Float) -> bar.setRange(min, max);
      case 'barOffset': flixel.math.FlxPoint.weak(3, 3);
      case 'setColors': (left:Dynamic, right:Dynamic) -> game.setHealthBarColors(left == null ? null : FlxColor.parse(left,
          FlxColor.RED),
          right == null ? null : FlxColor.parse(right, FlxColor.LIME));
      case 'updateBar': () -> bar.updateBar();
      default: NOT_FOUND;
    };
  }

  public static function setField(bar:FlxBar, key:String, value:Dynamic):Bool
  {
    switch (key)
    {
      case 'leftToRight':
        final wanted:FlxBarFillDirection = value == true ? LEFT_TO_RIGHT : RIGHT_TO_LEFT;
        if (bar.fillDirection != wanted)
        {
          bar.fillDirection = wanted;
          final game:Null<PlayState> = PlayState.instance;
          if (game != null) game.setHealthBarColors();
        }
        return true;
      default:
        return false;
    }
  }

  public static function center(bar:FlxBar):Float
  {
    final filled:Float = bar.percent / 100;
    final split:Float = bar.fillDirection == LEFT_TO_RIGHT ? filled : 1 - filled;
    return bar.x + bar.width * split;
  }

  public static function attach(bar:Null<FlxBar>, bg:Null<FlxSprite>, ?owned:Map<String, Bool>):Void
  {
    if (bar == null || bg == null) return;
    final free = (key:String) -> owned == null || !owned.exists(key);
    if (free('x')) bg.x = bar.x + (bar.width - bg.width) / 2;
    if (free('y')) bg.y = bar.y + (bar.height - bg.height) / 2;
    if (free('angle')) bg.angle = bar.angle;
    if (free('alpha')) bg.alpha = bar.alpha;
    if (free('visible')) bg.visible = bar.visible;
    if (free('scrollFactor')) bg.scrollFactor.copyFrom(bar.scrollFactor);
    if (free('cameras') && bg.cameras != bar.cameras) bg.cameras = bar.cameras;
  }
}
