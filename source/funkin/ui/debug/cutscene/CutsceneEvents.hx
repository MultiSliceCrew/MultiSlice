package funkin.ui.debug.cutscene;

#if FEATURE_HAXEUI
import flixel.util.FlxColor;
import funkin.play.cutscene.custom.CutsceneData;
import funkin.play.cutscene.custom.CutsceneData.CutsceneEventData;

typedef CutsceneTypeView =
{
  id:String,
  name:String,

  track:String,

  hint:String,

  ?labels:Map<String, String>,

  ?min:Float,
  ?max:Float,
  ?step:Float
}

class CutsceneEvents
{
  public static inline final CAMERA:String = 'Camera';
  public static inline final SCREEN:String = 'Screen';
  public static inline final SOUND:String = 'Sound';
  public static inline final SCRIPTS:String = 'Scripts';

  public static final GROUPS:Array<{name:String, types:Array<String>}> = [
    {name: 'Camera', types: ['camera_focus', 'camera_zoom', 'camera_shake']},
    {name: 'Characters and Props', types: ['play_anim', 'move', 'scale', 'angle', 'alpha', 'visible']},
    {name: 'Screen', types: ['fade', 'flash', 'bars', 'image', 'text']},
    {name: 'Sound', types: ['sound', 'music', 'stop_music']},
    {name: 'Scripts', types: ['script']}
  ];

  static final VIEWS:Array<CutsceneTypeView> = [
    {
      id: 'camera_focus',
      name: 'Look At',
      track: CAMERA,
      hint: 'Moves the camera to someone, or to a point when Who is empty. Drag the target in the preview.',
      labels: ['x' => 'Move X', 'y' => 'Move Y']
    },
    {id: 'camera_zoom', name: 'Zoom', track: CAMERA, hint: 'Changes how close the camera is.', labels: ['value' => 'Zoom'], min: 0.05, max: 10, step: 0.05},
    {id: 'camera_shake', name: 'Shake', track: CAMERA, hint: 'Shakes the camera.', labels: ['value' => 'Strength'], min: 0, max: 1, step: 0.005},
    {id: 'play_anim', name: 'Animation', track: '', hint: 'Plays an animation of a character or a prop.', labels: ['flag' => 'Restart it if it is playing']},
    {
      id: 'move',
      name: 'Move',
      track: '',
      hint: 'Moves a character or a prop. Drag the end of the line in the preview.',
      labels: ['flag' => 'From where it is']
    },
    {id: 'scale', name: 'Size', track: '', hint: 'Changes the size, where 1 is the normal one.', labels: ['value' => 'Size'], min: 0, max: 20, step: 0.05},
    {id: 'angle', name: 'Turn', track: '', hint: 'Turns it to some degrees.', labels: ['value' => 'Degrees'], min: -3600, max: 3600, step: 5},
    {id: 'alpha', name: 'Fade', track: '', hint: 'Makes it see-through: 0 is invisible, 1 is solid.', labels: ['value' => 'Opacity'], min: 0, max: 1, step: 0.05},
    {id: 'visible', name: 'Show or Hide', track: '', hint: 'Shows it or hides it at once.', labels: ['flag' => 'Show it']},
    {id: 'fade', name: 'Fade Screen', track: SCREEN, hint: 'Covers the screen with a color. 0 uncovers it.', labels: ['value' => 'Cover'], min: 0, max: 1, step: 0.05},
    {id: 'flash', name: 'Flash', track: SCREEN, hint: 'Flashes the screen with a color.'},
    {id: 'bars', name: 'Cinema Bars', track: SCREEN, hint: 'Bars above and below. 0 takes them away.', labels: ['value' => 'Cover'], min: 0, max: 1, step: 0.02},
    {
      id: 'image',
      name: 'Picture',
      track: SCREEN,
      hint: 'Shows a picture over the scene. Drag it in the preview.',
      labels: ['path' => 'Picture', 'value' => 'Size', 'flag' => 'In the middle of the screen'],
      min: 0.01,
      max: 20,
      step: 0.05
    },
    {id: 'text', name: 'Subtitle', track: SCREEN, hint: 'Shows a text at the bottom.'},
    {id: 'sound', name: 'Sound', track: SOUND, hint: 'Plays a sound once.', labels: ['path' => 'Sound', 'value' => 'Volume'], min: 0, max: 1, step: 0.05},
    {id: 'music', name: 'Music', track: SOUND, hint: 'Plays music until it stops or changes.', labels: ['path' => 'Music', 'value' => 'Volume'], min: 0, max: 1, step: 0.05},
    {id: 'stop_music', name: 'Stop Music', track: SOUND, hint: 'Stops the music, fading it out.'},
    {id: 'script', name: 'Call Script', track: SCRIPTS, hint: 'Calls a function of a script.', labels: ['target' => 'Class', 'anim' => 'Function']}
  ];

  static final LABELS:Map<String, String> = [
    'target' => 'Who',
    'anim' => 'Animation',
    'x' => 'X',
    'y' => 'Y',
    'value' => 'Value',
    'duration' => 'Length',
    'ease' => 'Movement',
    'text' => 'Text',
    'path' => 'File',
    'color' => 'Color',
    'flag' => 'On'
  ];

  static final COLORS:Map<String, FlxColor> = [
    CAMERA => 0xFF5C9DFF, SCREEN => 0xFFC58BFF, SOUND => 0xFF3FD0B4, SCRIPTS => 0xFFA7B0C2, 'bf' => 0xFF4FC3F7, 'dad' => 0xFFFF6B8A, 'gf' => 0xFFFF9D5C
  ];

  static final PROP_COLOR:FlxColor = 0xFFE3C95A;

  static final NAMES:Map<String, String> = ['bf' => 'Player', 'dad' => 'Opponent', 'gf' => 'Girlfriend'];

  public static function view(type:String):CutsceneTypeView
  {
    for (view in VIEWS)
      if (view.id == type) return view;
    return {id: type, name: type, track: SCRIPTS, hint: 'This event comes from a mod.'};
  }

  public static function label(type:String, field:String):String
  {
    return view(type).labels?.get(field) ?? LABELS.get(field) ?? field;
  }

  public static function targetId(target:Null<String>):String
  {
    return switch (target ?? '')
    {
      case 'boyfriend' | 'player': 'bf';
      case 'opponent': 'dad';
      case 'girlfriend': 'gf';
      case other: other;
    }
  }

  public static function targetName(target:Null<String>):String
  {
    final id:String = targetId(target);
    return NAMES.get(id) ?? id;
  }

  public static function trackOf(event:CutsceneEventData):String
  {
    final track:String = view(event.type).track;
    return track.length > 0 ? track : targetId(event.target);
  }

  public static function trackName(track:String):String
  {
    return NAMES.get(track) ?? track;
  }

  public static function trackColor(track:String):FlxColor
  {
    return COLORS.get(track) ?? PROP_COLOR;
  }

  public static function detail(event:CutsceneEventData):String
  {
    return switch (event.type)
    {
      case 'camera_focus': event.target != null && event.target != '' ? targetName(event.target) : '${number(event.x)}, ${number(event.y)}';
      case 'camera_zoom' | 'camera_shake' | 'scale' | 'alpha' | 'fade' | 'bars': number(event.value);
      case 'angle': '${number(event.value)}°';
      case 'play_anim': event.anim ?? '';
      case 'move': '${number(event.x)}, ${number(event.y)}';
      case 'visible': event.flag == true ? 'show' : 'hide';
      case 'text': event.text ?? '';
      case 'sound' | 'music' | 'image': haxe.io.Path.withoutDirectory(event.path ?? '');
      case 'script': '${event.target}.${event.anim}';
      default: '';
    }
  }

  public static function title(event:CutsceneEventData):String
  {
    final more:String = detail(event);
    return more.length > 0 ? '${view(event.type).name}: $more' : view(event.type).name;
  }

  static function number(value:Null<Float>):String
  {
    return EditorUI.formatNumber(value ?? 0, 3);
  }

  public static function durationOf(event:CutsceneEventData):Float
  {
    return CutsceneData.durationOf(event);
  }
}
#end
