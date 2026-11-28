package funkin.play.modchart;

typedef ModchartEventData =
{
  var beat:Float;
  var duration:Float;
  var target:String;
  var lane:Int;
  var modifier:String;
  var value:Float;
  var ease:String;
}

typedef ModchartFileData =
{
  var version:String;
  var events:Array<ModchartEventData>;
}

class ModchartData
{
  public static final VERSION:String = '1.0.0';

  public static final FILE_SUFFIX:String = '-modchart';

  public static final TARGETS:Array<String> = ['player', 'opponent', 'both'];

  public static final MODIFIERS:Array<String> = [
    'x', 'y', 'angle', 'alpha', 'scale', 'noteScale', 'drunk', 'tipsy', 'tornado', 'bumpy', 'wave', 'zigzag', 'square', 'confusion', 'dizzy', 'beat',
    'invert', 'flip', 'rotate', 'reverse', 'speed', 'stealth', 'hidden', 'sudden'
  ];

  public static final CATEGORIES:Array<{name:String, modifiers:Array<String>}> = [
    {name: 'Move', modifiers: ['x', 'y', 'invert', 'flip', 'rotate', 'reverse']},
    {name: 'Look', modifiers: ['angle', 'alpha', 'scale', 'noteScale', 'confusion', 'dizzy']},
    {name: 'Waves', modifiers: ['drunk', 'tipsy', 'tornado', 'bumpy', 'wave', 'zigzag', 'square', 'beat']},
    {name: 'Notes', modifiers: ['speed', 'stealth', 'hidden', 'sudden']}
  ];

  public static function getDefaultValue(modifier:String):Float
  {
    return switch (modifier)
    {
      case 'alpha' | 'scale' | 'noteScale' | 'speed': 1.0;
      default: 0.0;
    }
  }

  public static function getSuggestedValue(modifier:String):Float
  {
    return switch (modifier)
    {
      case 'x' | 'y': 100;
      case 'angle' | 'confusion' | 'rotate': 360;
      case 'alpha': 0.5;
      case 'scale' | 'noteScale': 1.5;
      case 'speed': 1.5;
      case 'dizzy': 1;
      default: 1;
    }
  }

  public static function getModifierDescription(modifier:String):String
  {
    return switch (modifier)
    {
      case 'x': 'Moves the lane horizontally, in pixels.';
      case 'y': 'Moves the lane vertically, in pixels.';
      case 'angle': 'Rotates the receptor and its notes, in degrees.';
      case 'alpha': 'Opacity of the receptor and its notes, from 0 to 1.';
      case 'scale': 'Size multiplier of the receptor.';
      case 'noteScale': 'Size multiplier of the scrolling notes.';
      case 'drunk': 'Notes wave left and right while scrolling.';
      case 'tipsy': 'Receptors and notes bob up and down.';
      case 'tornado': 'Notes swirl sideways across the lanes as they scroll.';
      case 'bumpy': 'Notes bump up and down along their path.';
      case 'wave': 'Notes ride a vertical wave over time.';
      case 'zigzag': 'Notes move in a sharp zig zag while scrolling.';
      case 'square': 'Notes jump between two sides while scrolling.';
      case 'confusion': 'Rotates the notes only, in degrees.';
      case 'dizzy': 'Notes keep spinning, 1 is one turn per beat.';
      case 'beat': 'Lanes bounce sideways on every beat.';
      case 'invert': 'Swaps neighbour lanes, 1 is fully swapped.';
      case 'flip': 'Mirrors the lanes, 1 is fully mirrored.';
      case 'rotate': 'Rotates the whole strumline around its center, in degrees.';
      case 'reverse': 'Flips the scroll direction, 1 is fully reversed.';
      case 'speed': 'Visual scroll speed multiplier of the notes.';
      case 'stealth': 'Fades the notes out, 1 is invisible.';
      case 'hidden': 'Notes fade out before reaching the receptor.';
      case 'sudden': 'Notes only appear close to the receptor.';
      default: '';
    }
  }

  public static function createEmpty():ModchartFileData
  {
    return {
      version: VERSION,
      events: []
    };
  }

  public static function createEvent(beat:Float = 0):ModchartEventData
  {
    return {
      beat: beat,
      duration: 1,
      target: 'player',
      lane: -1,
      modifier: 'x',
      value: 0,
      ease: 'linear'
    };
  }

  public static function copyEvent(event:ModchartEventData):ModchartEventData
  {
    return {
      beat: event.beat,
      duration: event.duration,
      target: event.target,
      lane: event.lane,
      modifier: event.modifier,
      value: event.value,
      ease: event.ease
    };
  }

  public static function parse(content:Null<String>):Null<ModchartFileData>
  {
    if (content == null) return null;
    content = content.trim();
    if (content.length == 0) return null;
    try
    {
      final raw:Dynamic = haxe.Json.parse(content);
      if (raw == null) return null;
      final rawEvents:Null<Array<Dynamic>> = raw.events;
      final result:ModchartFileData = createEmpty();
      if (rawEvents == null) return result;
      for (rawEvent in rawEvents)
      {
        final event:Null<ModchartEventData> = sanitizeEvent(rawEvent);
        if (event != null) result.events.push(event);
      }
      sortEvents(result.events);
      return result;
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  public static function serialize(data:ModchartFileData, pretty:Bool = true):String
  {
    sortEvents(data.events);
    return haxe.Json.stringify({
      version: VERSION,
      events: [for (event in data.events) copyEvent(event)]
    }, null, pretty ? '  ' : null);
  }

  public static function sortEvents(events:Array<ModchartEventData>):Void
  {
    events.sort((a, b) -> a.beat < b.beat ? -1 : (a.beat > b.beat ? 1 : 0));
  }

  static function sanitizeEvent(raw:Dynamic):Null<ModchartEventData>
  {
    if (raw == null) return null;
    final modifier:Null<String> = Std.isOfType(raw.modifier, String) ? raw.modifier : null;
    if (modifier == null || !MODIFIERS.contains(modifier)) return null;
    final target:String = Std.isOfType(raw.target, String) && TARGETS.contains(raw.target) ? raw.target : 'player';
    final lane:Int = Std.isOfType(raw.lane, Int) || Std.isOfType(raw.lane, Float) ? Std.int(raw.lane) : -1;
    return {
      beat: toFloat(raw.beat, 0),
      duration: Math.max(0, toFloat(raw.duration, 0)),
      target: target,
      lane: lane < -1 || lane > 3 ? -1 : lane,
      modifier: modifier,
      value: toFloat(raw.value, getDefaultValue(modifier)),
      ease: Std.isOfType(raw.ease, String) ? raw.ease : 'linear'
    };
  }

  static function toFloat(value:Dynamic, fallback:Float):Float
  {
    if (value == null) return fallback;
    if (Std.isOfType(value, Float) || Std.isOfType(value, Int)) return value;
    if (Std.isOfType(value, String))
    {
      final parsed:Float = Std.parseFloat(value);
      return Math.isNaN(parsed) ? fallback : parsed;
    }
    return fallback;
  }

  public static function load(songId:String, ?variation:String):Null<ModchartFileData>
  {
    final suffixes:Array<String> = [];
    if (variation != null && variation != Constants.DEFAULT_VARIATION) suffixes.push('$FILE_SUFFIX-$variation');
    suffixes.push(FILE_SUFFIX);
    for (suffix in suffixes)
    {
      try
      {
        final file = funkin.modding.compat.RegistryData.loadEntryData(songId, suffix, 'gameplay/songs/', true);
        final data:Null<ModchartFileData> = parse(file?.contents);
        if (data != null) return data;
      }
      catch (e:Dynamic) {}
    }
    return null;
  }
}
