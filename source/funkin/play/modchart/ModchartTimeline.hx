package funkin.play.modchart;

import funkin.play.modchart.ModchartData.ModchartEventData;
import funkin.play.modchart.ModchartData.ModchartFileData;

class ModchartTimeline
{
  public static final OPPONENT:Int = 0;

  public static final PLAYER:Int = 1;

  public static final LANE_COUNT:Int = 4;

  var tracks:Map<String, Array<ModchartEventData>> = [];

  public var eventCount(default, null):Int = 0;

  public function new(?data:ModchartFileData)
  {
    if (data != null) rebuild(data);
  }

  public function rebuild(data:ModchartFileData):Void
  {
    tracks.clear();
    eventCount = 0;
    ModchartData.sortEvents(data.events);
    for (event in data.events)
    {
      for (strum in getStrumIndices(event.target))
      {
        for (lane in getLanes(event.lane))
        {
          final key:String = makeKey(strum, lane, event.modifier);
          var track:Null<Array<ModchartEventData>> = tracks.get(key);
          if (track == null)
          {
            track = [];
            tracks.set(key, track);
          }
          track.push(event);
        }
      }
      eventCount++;
    }
  }

  public function hasAnyTrack(modifier:String):Bool
  {
    for (key in tracks.keys())
    {
      if (key.endsWith(':$modifier')) return true;
    }
    return false;
  }

  public function hasTrack(strum:Int, lane:Int, modifier:String):Bool
  {
    return tracks.exists(makeKey(strum, lane, modifier));
  }

  public function getValue(strum:Int, lane:Int, modifier:String, beat:Float):Float
  {
    final defaultValue:Float = ModchartData.getDefaultValue(modifier);
    final track:Null<Array<ModchartEventData>> = tracks.get(makeKey(strum, lane, modifier));
    if (track == null) return defaultValue;

    var value:Float = defaultValue;
    for (event in track)
    {
      if (event.beat > beat) break;
      final start:Float = value;
      final target:Float = event.relative == true ? start + event.value : event.value;
      if (event.duration <= 0)
      {
        value = target;
        continue;
      }
      var progress:Float = (beat - event.beat) / event.duration;
      if (progress > 1) progress = 1;
      if (progress < 0) progress = 0;
      value = start + (target - start) * ModchartEase.get(event.ease)(progress);
    }
    return value;
  }

  static function makeKey(strum:Int, lane:Int, modifier:String):String
  {
    return '$strum:$lane:$modifier';
  }

  public static function getStrumIndices(target:String):Array<Int>
  {
    return switch (target)
    {
      case 'opponent': [OPPONENT];
      case 'both': [OPPONENT, PLAYER];
      default: [PLAYER];
    }
  }

  public static function getLanes(lane:Int):Array<Int>
  {
    if (lane < 0 || lane >= LANE_COUNT) return [for (i in 0...LANE_COUNT) i];
    return [lane];
  }
}
