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
  @:optional var relative:Null<Bool>;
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

  public static var playtestData:Null<ModchartFileData> = null;

  public static final TARGETS:Array<String> = ['player', 'opponent', 'both'];

  public static final MODIFIERS:Array<String> = [
    'x', 'y', 'angle', 'alpha', 'scale', 'noteScale', 'drunk', 'tipsy', 'tornado', 'bumpy', 'wave', 'zigzag', 'square', 'confusion', 'dizzy', 'beat',
    'invert', 'flip', 'rotate', 'reverse', 'speed', 'stealth', 'hidden', 'sudden', 'z', 'receptorAlpha', 'noteAlpha', 'centered', 'split', 'alternate',
    'cross', 'boost', 'brake', 'drunkSpeed', 'tipsySpeed', 'blink', 'shake'
  ];

  static final CUSTOM_NAME:EReg = ~/^[A-Za-z_][A-Za-z0-9_]*$/;

  public static final customModifiers:Map<String, {defaultValue:Float, description:String}> = [];

  public static final CATEGORIES:Array<{name:String, modifiers:Array<String>}> = [
    {name: 'Move', modifiers: ['x', 'y', 'z', 'centered', 'invert', 'flip', 'rotate']},
    {name: 'Scroll', modifiers: ['reverse', 'split', 'alternate', 'cross', 'speed', 'boost', 'brake']},
    {name: 'Look', modifiers: ['angle', 'alpha', 'receptorAlpha', 'noteAlpha', 'scale', 'noteScale', 'confusion', 'dizzy', 'blink']},
    {name: 'Waves', modifiers: ['drunk', 'drunkSpeed', 'tipsy', 'tipsySpeed', 'tornado', 'bumpy', 'wave', 'zigzag', 'square', 'beat', 'shake']},
    {name: 'Notes', modifiers: ['stealth', 'hidden', 'sudden']},
    {name: 'Custom', modifiers: []}
  ];

  public static function isKnownModifier(modifier:String):Bool
  {
    return MODIFIERS.contains(modifier) || customModifiers.exists(modifier);
  }

  public static function isValidModifierName(modifier:String):Bool
  {
    return CUSTOM_NAME.match(modifier);
  }

  public static function registerCustom(name:String, defaultValue:Float, description:String):Bool
  {
    if (!isValidModifierName(name) || MODIFIERS.contains(name)) return false;
    customModifiers.set(name, {defaultValue: defaultValue, description: description});
    final custom = CATEGORIES[CATEGORIES.length - 1];
    if (!custom.modifiers.contains(name)) custom.modifiers.push(name);
    return true;
  }

  public static function unregisterCustom(name:String):Void
  {
    customModifiers.remove(name);
    CATEGORIES[CATEGORIES.length - 1].modifiers.remove(name);
  }

  public static function getDefaultValue(modifier:String):Float
  {
    return switch (modifier)
    {
      case 'alpha' | 'scale' | 'noteScale' | 'speed' | 'receptorAlpha' | 'noteAlpha' | 'drunkSpeed' | 'tipsySpeed': 1.0;
      default:
        final custom = customModifiers.get(modifier);
        custom != null ? custom.defaultValue : 0.0;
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
      case 'z': 300;
      case 'receptorAlpha' | 'noteAlpha': 0;
      case 'drunkSpeed' | 'tipsySpeed': 2;
      case 'boost' | 'brake': 1;
      case 'shake': 0.5;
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
      case 'z': 'Moves the lane towards the camera (bigger) or away (smaller), in pixels.';
      case 'receptorAlpha': 'Opacity of the receptor only, from 0 to 1.';
      case 'noteAlpha': 'Opacity of the scrolling notes only, from 0 to 1.';
      case 'centered': 'Moves the strumline to the middle of the screen, 1 is fully centered.';
      case 'split': 'Reverses the scroll of the two right lanes.';
      case 'alternate': 'Reverses the scroll of every other lane.';
      case 'cross': 'Reverses the scroll of the two middle lanes.';
      case 'boost': 'Notes speed up as they get close to the receptor.';
      case 'brake': 'Notes slow down as they get close to the receptor.';
      case 'drunkSpeed': 'Speed multiplier of the drunk wave.';
      case 'tipsySpeed': 'Speed multiplier of the tipsy bobbing.';
      case 'blink': 'Receptors and notes flash out on every beat.';
      case 'shake': 'Receptors and notes shake randomly.';
      default:
        final custom = customModifiers.get(modifier);
        custom != null ? custom.description : '';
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
    final result:ModchartEventData = {
      beat: event.beat,
      duration: event.duration,
      target: event.target,
      lane: event.lane,
      modifier: event.modifier,
      value: event.value,
      ease: event.ease
    };
    if (event.relative == true) result.relative = true;
    return result;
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
    if (modifier == null || !isValidModifierName(modifier)) return null;
    final target:String = Std.isOfType(raw.target, String) && TARGETS.contains(raw.target) ? raw.target : 'player';
    final lane:Int = Std.isOfType(raw.lane, Int) || Std.isOfType(raw.lane, Float) ? Std.int(raw.lane) : -1;
    final result:ModchartEventData = {
      beat: toFloat(raw.beat, 0),
      duration: Math.max(0, toFloat(raw.duration, 0)),
      target: target,
      lane: lane < -1 || lane > 3 ? -1 : lane,
      modifier: modifier,
      value: toFloat(raw.value, getDefaultValue(modifier)),
      ease: Std.isOfType(raw.ease, String) ? raw.ease : 'linear'
    };
    if (raw.relative == true || raw.mode == 'add') result.relative = true;
    return result;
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

  public static function makeEvent(beat:Float, modifier:String, value:Float, duration:Float = 0, ease:String = 'linear', target:String = 'player',
      lane:Int = -1, relative:Bool = false):ModchartEventData
  {
    final result:ModchartEventData = {
      beat: Math.max(0, beat),
      duration: Math.max(0, duration),
      target: TARGETS.contains(target) ? target : 'player',
      lane: lane < -1 || lane > 3 ? -1 : lane,
      modifier: modifier,
      value: value,
      ease: ease
    };
    if (relative) result.relative = true;
    return result;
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
