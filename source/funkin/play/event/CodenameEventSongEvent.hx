package funkin.play.event;

import flixel.util.FlxColor;
import funkin.data.song.SongData.SongEventData;

class CodenameEventSongEvent extends SongEvent
{
  public static final EVENT_ID:String = 'CodenameEvent';

  public function new()
  {
    super(EVENT_ID, {
      processOldEvents: true
    });
  }

  override public function getTitle():String
  {
    return 'Codename Engine Event';
  }

  override public function handleEvent(data:SongEventData):Void
  {
    final game:Null<PlayState> = PlayState.instance;
    if (game == null || data.value == null) return;
    final name:String = Std.string(Reflect.field(data.value, 'name') ?? '');
    final raw:Dynamic = Reflect.field(data.value, 'params');
    final params:Array<Dynamic> = Std.isOfType(raw, Array) ? raw : [];
    final param:Int->Dynamic = (index:Int) -> index < params.length ? params[index] : null;
    final stepSeconds:Float = Conductor.instance.stepLengthMs / 1000;

    switch (name)
    {
      case 'Camera Flash':
        final camera = param(3) == 'camHUD' ? game.camHUD : game.camGame;
        final color:FlxColor = colorOf(param(1));
        final duration:Float = stepSeconds * number(param(2), 4);
        if (param(0) == true) camera.fade(color, duration, false, null, true);
        else
          camera.flash(color, duration, null, true);
      case 'Camera Zoom':
        final zoom:Float = number(param(1), 1);
        if (param(2) == 'camHUD')
        {
          if (param(0) == false) game.camHUD.zoom = zoom;
          else
            flixel.tweens.FlxTween.tween(game.camHUD, {zoom: zoom}, stepSeconds * number(param(3), 4));
        }
      case 'Alt Animation Toggle':
        final stage = game.currentStage;
        final slot:Int = Std.int(number(param(2), 1));
        final character = stage?.getCharacter(slot == 0 ? 'bf' : (slot == 1 ? 'dad' : 'gf'));
        if (character != null) character.idleSuffix = param(1) == true ? '-alt' : '';
      default:
    }
  }

  static function number(value:Dynamic, fallback:Float):Float
  {
    if (value == null) return fallback;
    if (Std.isOfType(value, Float) || Std.isOfType(value, Int)) return value;
    final parsed:Float = Std.parseFloat(Std.string(value));
    return Math.isNaN(parsed) ? fallback : parsed;
  }

  static function colorOf(value:Dynamic):FlxColor
  {
    if (value == null) return FlxColor.WHITE;
    if (Std.isOfType(value, Int)) return FlxColor.fromInt(value);
    final parsed:Null<FlxColor> = FlxColor.fromString(Std.string(value));
    return parsed ?? FlxColor.WHITE;
  }
}
