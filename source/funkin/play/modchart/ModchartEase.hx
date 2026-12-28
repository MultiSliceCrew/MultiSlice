package funkin.play.modchart;

import flixel.tweens.FlxEase;
import flixel.tweens.FlxEase.EaseFunction;

class ModchartEase
{
  public static final NAMES:Array<String> = [
    'linear', 'instant', 'quadIn', 'quadOut', 'quadInOut', 'cubeIn', 'cubeOut', 'cubeInOut', 'quartIn', 'quartOut', 'quartInOut', 'quintIn', 'quintOut',
    'quintInOut', 'sineIn', 'sineOut', 'sineInOut', 'expoIn', 'expoOut', 'expoInOut', 'circIn', 'circOut', 'circInOut', 'backIn', 'backOut', 'backInOut',
    'elasticIn', 'elasticOut', 'elasticInOut', 'bounceIn', 'bounceOut', 'bounceInOut', 'smoothStepIn', 'smoothStepOut', 'smoothStepInOut'
  ];

  static final custom:Map<String, EaseFunction> = [];

  /**
   * Adds an ease that events can use by its name.
   */
  public static function register(name:String, ease:EaseFunction):Void
  {
    if (!NAMES.contains(name)) custom.set(name, ease);
  }

  /**
   * The names of every ease, with the ones added by scripts at the end.
   */
  public static function list():Array<String>
  {
    final added:Array<String> = [for (name in custom.keys()) name];
    added.sort((a, b) -> a < b ? -1 : 1);
    return NAMES.concat(added);
  }

  public static function get(name:Null<String>):EaseFunction
  {
    return switch (name)
    {
      case 'instant': (t:Float) -> 1.0;
      case 'quadIn': FlxEase.quadIn;
      case 'quadOut': FlxEase.quadOut;
      case 'quadInOut': FlxEase.quadInOut;
      case 'cubeIn': FlxEase.cubeIn;
      case 'cubeOut': FlxEase.cubeOut;
      case 'cubeInOut': FlxEase.cubeInOut;
      case 'quartIn': FlxEase.quartIn;
      case 'quartOut': FlxEase.quartOut;
      case 'quartInOut': FlxEase.quartInOut;
      case 'quintIn': FlxEase.quintIn;
      case 'quintOut': FlxEase.quintOut;
      case 'quintInOut': FlxEase.quintInOut;
      case 'sineIn': FlxEase.sineIn;
      case 'sineOut': FlxEase.sineOut;
      case 'sineInOut': FlxEase.sineInOut;
      case 'expoIn': FlxEase.expoIn;
      case 'expoOut': FlxEase.expoOut;
      case 'expoInOut': FlxEase.expoInOut;
      case 'circIn': FlxEase.circIn;
      case 'circOut': FlxEase.circOut;
      case 'circInOut': FlxEase.circInOut;
      case 'backIn': FlxEase.backIn;
      case 'backOut': FlxEase.backOut;
      case 'backInOut': FlxEase.backInOut;
      case 'elasticIn': FlxEase.elasticIn;
      case 'elasticOut': FlxEase.elasticOut;
      case 'elasticInOut': FlxEase.elasticInOut;
      case 'bounceIn': FlxEase.bounceIn;
      case 'bounceOut': FlxEase.bounceOut;
      case 'bounceInOut': FlxEase.bounceInOut;
      case 'smoothStepIn': FlxEase.smoothStepIn;
      case 'smoothStepOut': FlxEase.smoothStepOut;
      case 'smoothStepInOut': FlxEase.smoothStepInOut;
      default: (name == null ? null : custom.get(name)) ?? FlxEase.linear;
    }
  }
}
