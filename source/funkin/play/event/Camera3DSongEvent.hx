package funkin.play.event;

import flixel.tweens.FlxEase;
import funkin.data.event.SongEventSchema;
import funkin.data.event.SongEventSchema.SongEventFieldType;
import funkin.data.song.SongData.SongEventData;
import funkin.play.stage.Stage3D;

class Camera3DSongEvent extends SongEvent
{
  public static final KIND:String = 'Camera3D';

  public static final DEFAULT_DURATION:Float = 4.0;

  public static final FIELDS:Array<String> = ['x', 'y', 'z', 'pitch', 'yaw', 'roll', 'fov'];

  public function new()
  {
    super(KIND, {
      processOldEvents: true
    });
  }

  override public function handleEvent(data:SongEventData):Void
  {
    applyEvent(data, false);
  }

  public static function applyEvent(data:SongEventData, instant:Bool):Void
  {
    final target:Null<Stage3D> = Stage3D.current;
    if (target == null) return;

    if (data.getString('mode') == 'reset')
    {
      target.resetCamera();
      target.setDiorama(false);
      return;
    }

    target.setDiorama(data.getBool('diorama') ?? false);

    final values:Dynamic = {};
    for (field in FIELDS)
    {
      final fallback:Float = field == 'fov' ? Stage3D.DEFAULT_FOV : 0;
      Reflect.setField(values, field, data.getFloat(field) ?? fallback);
    }

    final ease:String = data.getString('ease') ?? SongEvent.DEFAULT_EASE;
    var easeDir:String = data.getString('easeDir') ?? SongEvent.DEFAULT_EASE_DIR;
    if (SongEvent.EASE_TYPE_DIR_REGEX.match(ease) || ease == 'linear') easeDir = '';

    final steps:Float = data.getFloat('duration') ?? DEFAULT_DURATION;
    if (instant || ease == 'INSTANT' || steps <= 0)
    {
      target.tweenCamera(values, 0);
      return;
    }

    final easeFunction:Null<Float->Float> = Reflect.field(FlxEase, '$ease$easeDir');
    final seconds:Float = Conductor.instance.stepLengthMs * steps / Constants.MS_PER_SEC;
    target.tweenCamera(values, seconds, easeFunction ?? FlxEase.linear);
  }

  override public function getTitle():String
  {
    return '3D Camera';
  }

  override public function getEventSchema():SongEventSchema
  {
    return new SongEventSchema([
      {
        name: 'mode',
        title: 'Mode',
        defaultValue: 'set',
        type: SongEventFieldType.ENUM,
        keys: ['Set' => 'set', 'Reset' => 'reset']
      },
      {
        name: 'diorama',
        title: 'Diorama (Whole Stage)',
        defaultValue: false,
        type: SongEventFieldType.BOOL
      },
      {
        name: 'x',
        title: 'Offset X',
        defaultValue: 0.0,
        step: 10,
        type: SongEventFieldType.FLOAT,
        units: 'px'
      },
      {
        name: 'y',
        title: 'Offset Y',
        defaultValue: 0.0,
        step: 10,
        type: SongEventFieldType.FLOAT,
        units: 'px'
      },
      {
        name: 'z',
        title: 'Offset Z',
        defaultValue: 0.0,
        step: 10,
        type: SongEventFieldType.FLOAT,
        units: 'px'
      },
      {
        name: 'pitch',
        title: 'Pitch',
        defaultValue: 0.0,
        step: 1,
        type: SongEventFieldType.FLOAT,
        units: 'deg'
      },
      {
        name: 'yaw',
        title: 'Yaw',
        defaultValue: 0.0,
        step: 1,
        type: SongEventFieldType.FLOAT,
        units: 'deg'
      },
      {
        name: 'roll',
        title: 'Roll',
        defaultValue: 0.0,
        step: 1,
        type: SongEventFieldType.FLOAT,
        units: 'deg'
      },
      {
        name: 'fov',
        title: 'Field of View',
        defaultValue: Stage3D.DEFAULT_FOV,
        min: 1,
        max: 170,
        step: 1,
        type: SongEventFieldType.FLOAT,
        units: 'deg'
      },
      {
        name: 'duration',
        title: 'Duration',
        defaultValue: DEFAULT_DURATION,
        min: 0,
        step: 0.5,
        type: SongEventFieldType.FLOAT,
        units: 'steps'
      },
      {
        name: 'ease',
        title: 'Easing Type',
        defaultValue: SongEvent.DEFAULT_EASE,
        type: SongEventFieldType.ENUM,
        keys: [
          'Linear' => 'linear',
          'Instant' => 'INSTANT',
          'Sine' => 'sine',
          'Quad' => 'quad',
          'Cube' => 'cube',
          'Quart' => 'quart',
          'Quint' => 'quint',
          'Expo' => 'expo',
          'Smooth Step' => 'smoothStep',
          'Smoother Step' => 'smootherStep',
          'Elastic' => 'elastic',
          'Back' => 'back',
          'Bounce' => 'bounce',
          'Circ' => 'circ'
        ]
      },
      {
        name: 'easeDir',
        title: 'Easing Direction',
        defaultValue: SongEvent.DEFAULT_EASE_DIR,
        type: SongEventFieldType.ENUM,
        keys: ['In' => 'In', 'Out' => 'Out', 'In/Out' => 'InOut']
      }
    ]);
  }
}
