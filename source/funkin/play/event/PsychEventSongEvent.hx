package funkin.play.event;

import funkin.data.event.SongEventSchema;
import funkin.data.song.SongData.SongEventData;
import funkin.play.character.BaseCharacter;
import funkin.play.stage.Stage;

using StringTools;

class PsychEventSongEvent extends SongEvent
{
  public static final EVENT_ID:String = 'PsychEvent';

  public function new()
  {
    super(EVENT_ID, {
      processOldEvents: true
    });
  }

  override public function getTitle():String
  {
    return 'Psych Engine Event';
  }

  override public function handleEvent(data:SongEventData):Void
  {
    final game:Null<PlayState> = PlayState.instance;
    if (game == null || data.value == null) return;
    final name:String = Std.string(Reflect.field(data.value, 'name') ?? '');
    final value1:String = Std.string(Reflect.field(data.value, 'value1') ?? '');
    final value2:String = Std.string(Reflect.field(data.value, 'value2') ?? '');
    final stage:Null<Stage> = game.currentStage;

    switch (name)
    {
      case 'Hey!':
        final target:String = Std.string(Reflect.field(data.value, 'target') ?? 'both');
        final duration:Float = parseFloat(value2, 0.6);
        if (target != 'gf') cheer(stage?.getBoyfriend(), ['hey', 'singUP'], duration);
        if (target != 'bf') cheer(stage?.getGirlfriend(), ['cheer', 'hey'], duration);
      case 'Camera Follow Pos':
        if (value1.trim().length == 0 && value2.trim().length == 0) game.isCameraOnForcedPos = false;
      case 'Set GF Speed':
        final speed:Int = Std.int(Math.max(1, parseFloat(value1, 1)));
        final gf:Null<BaseCharacter> = stage?.getGirlfriend();
        if (gf != null) gf.danceEvery = speed;
      case 'Alt Idle Animation':
        final character:Null<BaseCharacter> = stage?.getCharacter(ChangeCharacterSongEvent.normalizeTarget(value1));
        if (character != null) character.idleSuffix = value2.trim();
      case 'Screen Shake':
        shake(game.camGame, value1);
        shake(game.camHUD, value2);
      case 'Play Sound':
        final key:String = value1.trim();
        if (key.length > 0) funkin.audio.FunkinSound.playOnce(funkin.assets.Paths.sound(key).toString(), parseFloat(value2, 1));
      case 'Camera Zoom':
        final zoom:Float = parseFloat(value1, 1);
        final timing:Array<String> = value2.split(',');
        final duration:Float = parseFloat(timing[0], 0);
        game.tweenCameraZoom(zoom, duration, false, flixel.tweens.FlxEase.circOut);
      case 'Set Cam Zoom':
        final zoom:Float = parseFloat(value1, Math.NaN);
        if (!Math.isNaN(zoom)) game.tweenCameraZoom(zoom, 0, true);
      case 'HUD Fade':
        fade(game.camHUD, value1, value2);
      case 'Camera Fade':
        fade(game.camGame, value1, value2);
      case 'Set Property':
        #if FEATURE_LUA
        funkin.modding.lua.LuaFunctions.setPropertyPath(value1.trim(), parseValue(value2));
        #end
      default:
    }
  }

  static function cheer(character:Null<BaseCharacter>, animations:Array<String>, duration:Float):Void
  {
    if (character == null) return;
    for (anim in animations)
    {
      if (!character.hasAnimation(anim)) continue;
      character.playAnimation(anim, true, true);
      character.holdTimer = 0;
      if (duration > 0)
      {
        flixel.util.FlxTimer.wait(duration, () ->
        {
          if (character.getCurrentAnimation() == anim) character.dance(true);
        });
      }
      return;
    }
  }

  static function fade(camera:Null<flixel.FlxCamera>, alphaValue:String, durationValue:String):Void
  {
    if (camera == null) return;
    flixel.tweens.FlxTween.cancelTweensOf(camera, ['alpha']);
    final alpha:Float = parseFloat(alphaValue, 1);
    final duration:Float = parseFloat(durationValue, 1);
    if (duration > 0) flixel.tweens.FlxTween.tween(camera, {alpha: alpha}, duration);
    else
      camera.alpha = alpha;
  }

  static function shake(camera:Null<flixel.FlxCamera>, value:String):Void
  {
    if (camera == null || value.trim().length == 0) return;
    final parts:Array<String> = value.split(',');
    final duration:Float = parseFloat(parts[0], 0);
    final intensity:Float = parts.length > 1 ? parseFloat(parts[1], 0) : 0;
    if (duration > 0 && intensity != 0) camera.shake(intensity, duration);
  }

  static function parseFloat(value:Null<String>, fallback:Float):Float
  {
    if (value == null) return fallback;
    final parsed:Float = Std.parseFloat(value.trim());
    return Math.isNaN(parsed) ? fallback : parsed;
  }

  static function parseValue(value:String):Dynamic
  {
    final trimmed:String = value.trim();
    if (trimmed == 'true') return true;
    if (trimmed == 'false') return false;
    final number:Float = Std.parseFloat(trimmed);
    return Math.isNaN(number) ? trimmed : number;
  }

  override public function getEventSchema():SongEventSchema
  {
    return new SongEventSchema([
      {
        name: 'name',
        title: 'Event Name',
        defaultValue: '',
        type: SongEventFieldType.STRING
      },
      {
        name: 'value1',
        title: 'Value 1',
        defaultValue: '',
        type: SongEventFieldType.STRING
      },
      {
        name: 'value2',
        title: 'Value 2',
        defaultValue: '',
        type: SongEventFieldType.STRING
      }
    ]);
  }
}
