package funkin.play.cutscene.custom;

import funkin.util.file.JsonUtil;

typedef CutsceneEventData =
{
  var time:Float;
  var type:String;
  @:optional var target:String;
  @:optional var anim:String;
  @:optional var x:Float;
  @:optional var y:Float;
  @:optional var value:Float;
  @:optional var duration:Float;
  @:optional var ease:String;
  @:optional var text:String;
  @:optional var path:String;
  @:optional var color:String;
  @:optional var flag:Bool;
}

typedef CutsceneCharacters =
{
  var player:String;
  var opponent:String;
  var girlfriend:String;
}

typedef CutsceneFileData =
{
  var version:String;
  var name:String;
  var song:String;
  var variation:String;
  var trigger:String;
  var storyOnly:Bool;
  var skippable:Bool;
  var hideHUD:Bool;
  var length:Float;
  var stage:String;
  var characters:CutsceneCharacters;
  var events:Array<CutsceneEventData>;
}

class CutsceneData
{
  public static final VERSION:String = '1.0.0';

  public static final TRIGGERS:Array<String> = ['start', 'end'];

  public static final TYPES:Array<String> = [
    'camera_focus', 'camera_zoom', 'camera_shake', 'play_anim', 'move', 'scale', 'angle', 'alpha', 'visible', 'fade', 'flash', 'bars', 'image', 'text', 'sound',
    'music', 'stop_music', 'script'
  ];

  public static final TARGETS:Array<String> = ['bf', 'dad', 'gf'];

  static final FIELDS:Map<String, Array<String>> = [
    'camera_focus' => ['target', 'x', 'y', 'duration', 'ease'],
    'camera_zoom' => ['value', 'duration', 'ease'],
    'camera_shake' => ['value', 'duration'],
    'play_anim' => ['target', 'anim', 'flag'],
    'move' => ['target', 'x', 'y', 'flag', 'duration', 'ease'],
    'scale' => ['target', 'value', 'duration', 'ease'],
    'angle' => ['target', 'value', 'duration', 'ease'],
    'alpha' => ['target', 'value', 'duration', 'ease'],
    'visible' => ['target', 'flag'],
    'fade' => ['value', 'color', 'duration', 'ease'],
    'flash' => ['color', 'duration'],
    'bars' => ['value', 'color', 'duration', 'ease'],
    'image' => ['path', 'x', 'y', 'value', 'flag', 'duration'],
    'text' => ['text', 'color', 'duration'],
    'sound' => ['path', 'value'],
    'music' => ['path', 'value'],
    'stop_music' => ['duration'],
    'script' => ['target', 'anim']
  ];

  public static function fieldsOf(type:String):Array<String>
  {
    return FIELDS.get(type) ?? [
      'target', 'anim', 'x', 'y', 'value', 'duration', 'ease', 'text', 'path', 'color', 'flag'
    ];
  }

  public static function durationOf(event:CutsceneEventData):Float
  {
    return fieldsOf(event.type).contains('duration') ? Math.max(0, event.duration ?? 0) : 0;
  }

  public static function describeType(type:String):String
  {
    return switch (type)
    {
      case 'camera_focus': 'Moves the camera to Target (or X/Y) over Duration with Ease.';
      case 'camera_zoom': 'Zooms the camera to Value over Duration with Ease.';
      case 'camera_shake': 'Shakes the camera with intensity Value for Duration.';
      case 'play_anim': 'Plays animation Anim on Target. Flag forces a restart.';
      case 'move': 'Moves Target to X/Y over Duration. Flag makes X/Y relative.';
      case 'scale': 'Resizes Target to Value times its size over Duration.';
      case 'angle': 'Turns Target to Value degrees over Duration.';
      case 'alpha': 'Fades Target to alpha Value over Duration.';
      case 'visible': 'Shows Target when Flag is on, hides it when off.';
      case 'fade': 'Fades a Color overlay to alpha Value over Duration.';
      case 'flash': 'Flashes the screen with Color for Duration.';
      case 'bars': 'Covers Value of the screen, from 0 to 1, with bars above and below.';
      case 'image': 'Shows the image Path over the scene for Duration, at X/Y and Value times its size. Flag centers it.';
      case 'text': 'Shows Text as a subtitle for Duration seconds.';
      case 'sound': 'Plays sound Path with volume Value.';
      case 'music': 'Plays music Path with volume Value.';
      case 'stop_music': 'Stops the music, fading it out for Duration.';
      case 'script': 'Calls function Anim on scripted class Target.';
      default: '';
    };
  }

  public static function createEmpty(?song:String):CutsceneFileData
  {
    return {
      version: VERSION,
      name: 'New Cutscene',
      song: song ?? '',
      variation: Constants.DEFAULT_VARIATION,
      trigger: 'start',
      storyOnly: false,
      skippable: true,
      hideHUD: true,
      length: 4,
      stage: 'mainStage',
      characters: {player: 'bf', opponent: 'dad', girlfriend: 'gf'},
      events: []
    };
  }

  public static function createEvent(time:Float, type:String):CutsceneEventData
  {
    return {
      time: time,
      type: type,
      target: 'bf',
      anim: 'idle',
      x: 0,
      y: 0,
      value: switch (type)
      {
        case 'camera_zoom': 1.0;
        case 'camera_shake': 0.01;
        case 'angle': 0;
        case 'bars': 0.2;
        default: 1.0;
      },
      duration: 1,
      ease: 'linear',
      text: '',
      path: '',
      color: type == 'flash' ? '#FFFFFF' : '#000000',
      flag: type == 'visible' || type == 'image'
    };
  }

  public static function parse(text:Null<String>):Null<CutsceneFileData>
  {
    if (text == null) return null;
    final raw:Dynamic = JsonUtil.parse(text);
    if (raw == null || !Reflect.isObject(raw)) return null;
    return normalize(raw);
  }

  public static function normalize(raw:Dynamic):CutsceneFileData
  {
    final result:CutsceneFileData = createEmpty();
    result.name = Std.string(JsonUtil.getPath(raw, 'name', result.name));
    result.song = Std.string(JsonUtil.getPath(raw, 'song', ''));
    result.variation = Std.string(JsonUtil.getPath(raw, 'variation', Constants.DEFAULT_VARIATION));
    result.trigger = Std.string(JsonUtil.getPath(raw, 'trigger', 'start'));
    result.storyOnly = JsonUtil.getPath(raw, 'storyOnly', false) == true;
    result.skippable = JsonUtil.getPath(raw, 'skippable', true) != false;
    result.hideHUD = JsonUtil.getPath(raw, 'hideHUD', true) != false;
    result.length = toFloat(JsonUtil.getPath(raw, 'length'), 4);
    result.stage = Std.string(JsonUtil.getPath(raw, 'stage', 'mainStage'));
    result.characters = {
      player: Std.string(JsonUtil.getPath(raw, 'characters.player', 'bf')),
      opponent: Std.string(JsonUtil.getPath(raw, 'characters.opponent', 'dad')),
      girlfriend: Std.string(JsonUtil.getPath(raw, 'characters.girlfriend', 'gf'))
    };
    final events:Dynamic = JsonUtil.getPath(raw, 'events');
    if (Std.isOfType(events, Array))
    {
      for (item in (cast events : Array<Dynamic>))
      {
        if (item == null) continue;
        final type:String = Std.string(JsonUtil.getPath(item, 'type', 'camera_focus'));
        final event:CutsceneEventData = createEvent(toFloat(JsonUtil.getPath(item, 'time'), 0), type);
        event.target = Std.string(JsonUtil.getPath(item, 'target', event.target));
        event.anim = Std.string(JsonUtil.getPath(item, 'anim', event.anim));
        event.x = toFloat(JsonUtil.getPath(item, 'x'), 0);
        event.y = toFloat(JsonUtil.getPath(item, 'y'), 0);
        event.value = toFloat(JsonUtil.getPath(item, 'value'), event.value);
        event.duration = toFloat(JsonUtil.getPath(item, 'duration'), event.duration);
        event.ease = Std.string(JsonUtil.getPath(item, 'ease', 'linear'));
        event.text = Std.string(JsonUtil.getPath(item, 'text', ''));
        event.path = Std.string(JsonUtil.getPath(item, 'path', ''));
        event.color = Std.string(JsonUtil.getPath(item, 'color', event.color));
        event.flag = JsonUtil.getPath(item, 'flag', event.flag) == true;
        result.events.push(event);
      }
    }
    sortEvents(result);
    return result;
  }

  static function toFloat(value:Dynamic, fallback:Float):Float
  {
    if (value == null) return fallback;
    if (Std.isOfType(value, Float) || Std.isOfType(value, Int)) return value;
    final parsed:Float = Std.parseFloat(Std.string(value));
    return Math.isNaN(parsed) ? fallback : parsed;
  }

  public static function sortEvents(data:CutsceneFileData):Void
  {
    haxe.ds.ArraySort.sort(data.events, (a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));
  }

  public static function serialize(data:CutsceneFileData):String
  {
    sortEvents(data);
    final result:Dynamic = Reflect.copy(data);
    result.events = [for (event in data.events) withoutUnused(event)];
    return JsonUtil.stringify(result, true);
  }

  static function withoutUnused(event:CutsceneEventData):Dynamic
  {
    final result:Dynamic = {time: event.time, type: event.type};
    for (field in fieldsOf(event.type))
    {
      final value:Dynamic = Reflect.field(event, field);
      if (value != null) Reflect.setField(result, field, value);
    }
    return result;
  }

  public static function getAssetKey(song:String, trigger:String, ?variation:String):String
  {
    final suffix:String = (variation == null || variation == '' || variation == Constants.DEFAULT_VARIATION) ? '' : '-$variation';
    return 'cutscenes/$song$suffix-$trigger';
  }

  public static function load(song:String, trigger:String, ?variation:String):Null<CutsceneFileData>
  {
    var raw:Dynamic = JsonUtil.load(getAssetKey(song, trigger, variation));
    if (raw == null && variation != null && variation != Constants.DEFAULT_VARIATION) raw = JsonUtil.load(getAssetKey(song, trigger));
    if (raw == null) return null;
    return normalize(raw);
  }
}
