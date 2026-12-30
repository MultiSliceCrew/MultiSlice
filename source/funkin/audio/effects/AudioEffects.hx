package funkin.audio.effects;

import flixel.sound.FlxSound;
#if lime_miniaudio
import lime.media.AudioFilter;
import lime.media.AudioManager;
import lime.media.filters.BandPassFilter;
import lime.media.filters.DelayFilter;
import lime.media.filters.HighPassFilter;
import lime.media.filters.HighShelfFilter;
import lime.media.filters.LowPassFilter;
import lime.media.filters.LowShelfFilter;
import lime.media.filters.NotchFilter;
import lime.media.filters.PeakFilter;
import lime.media.filters.ReverbFilter;
import lime.media.filters.bridge.BridgeFilter;
import lime.media.filters.bridge.BridgeFilterProcessor;
import lime.media.filters.bridge.processors.BitCrushProcessor;
import lime.media.filters.bridge.processors.CompressorProcessor;
import lime.media.filters.bridge.processors.LimiterProcessor;
import lime.media.filters.bridge.processors.NoiseGateProcessor;
import lime.media.filters.bridge.processors.TremoloProcessor;
import lime.media.filters.bridge.processors.DistortionProcessor;
import lime.media.filters.bridge.processors.GainProcessor;
import lime.media.filters.bridge.processors.MeterProcessor;
import lime.media.filters.bridge.processors.PanProcessor;
import lime.media.filters.bridge.processors.StereoWidthProcessor;
#end

class AudioEffectEntry
{
  public var sound:FlxSound;
  #if lime_miniaudio
  public var filter:AudioFilter;
  public var processor:Null<BridgeFilterProcessor>;

  public function new(sound:FlxSound, filter:AudioFilter, processor:Null<BridgeFilterProcessor>)
  {
    this.sound = sound;
    this.filter = filter;
    this.processor = processor;
  }
  #end
}

class AudioEffect
{
  public final tag:String;
  public final type:String;
  public final entries:Array<AudioEffectEntry> = [];
  public final params:Map<String, Dynamic> = [];

  public var enabled(default, null):Bool = true;

  public function new(tag:String, type:String)
  {
    this.tag = tag;
    this.type = type;
  }

  public function set(name:String, value:Dynamic):Bool
  {
    final field:String = AudioEffects.fieldName(type, name);
    params.set(field, value);
    var changed:Bool = false;
    #if lime_miniaudio
    for (entry in entries)
    {
      if (entry.processor is GainProcessor && field == 'decibels')
      {
        cast(entry.processor, GainProcessor).setDecibels(Std.parseFloat(Std.string(value)));
        changed = true;
        continue;
      }
      if (!AudioEffects.hasField(type, field)) continue;
      final target:Dynamic = entry.processor != null ? entry.processor : entry.filter;
      Reflect.setProperty(target, field, AudioEffects.convert(field, value));
      if (AudioEffects.needsReinit(type)) Reflect.callMethod(target, Reflect.field(target, 'reinit'), []);
      changed = true;
    }
    #end
    return changed;
  }

  public function get(name:String):Dynamic
  {
    final field:String = AudioEffects.fieldName(type, name);
    #if lime_miniaudio
    for (entry in entries)
    {
      if (!AudioEffects.hasField(type, field) || field == 'decibels') break;
      final target:Dynamic = entry.processor != null ? entry.processor : entry.filter;
      return Reflect.getProperty(target, field);
    }
    #end
    return params.get(field);
  }

  public function setEnabled(value:Bool):Void
  {
    if (enabled == value) return;
    enabled = value;
    #if lime_miniaudio
    for (entry in entries)
    {
      if (entry.sound == null) continue;
      if (value) entry.sound.addFilter(entry.filter);
      else
        entry.sound.removeFilter(entry.filter);
    }
    #end
  }

  public function getLevel(decibels:Bool = false):Float
  {
    #if lime_miniaudio
    var peak:Float = 0;
    for (entry in entries)
    {
      if (entry.processor is MeterProcessor)
      {
        final meter:MeterProcessor = cast entry.processor;
        if (meter.peak > peak) peak = meter.peak;
      }
    }
    if (decibels) return peak <= 0 ? -100 : Math.max(-100, 20 * Math.log(peak) / Math.log(10));
    return peak;
    #else
    return decibels ? -100 : 0;
    #end
  }

  public function getGainReduction():Float
  {
    #if lime_miniaudio
    var reduction:Float = 0;
    for (entry in entries)
      if (entry.processor is CompressorProcessor) reduction = Math.max(reduction, cast(entry.processor, CompressorProcessor).gainReduction);
    return reduction;
    #else
    return 0;
    #end
  }

  public function syncToBpm(bpm:Float, beatsPerCycle:Float = 1):Void
  {
    #if lime_miniaudio
    for (entry in entries)
      if (entry.processor is TremoloProcessor) cast(entry.processor, TremoloProcessor).sync(bpm, beatsPerCycle);
    #end
  }

  public function dispose():Void
  {
    #if lime_miniaudio
    for (entry in entries)
    {
      if (entry.sound != null) entry.sound.removeFilter(entry.filter);
      entry.filter.dispose();
      #if (FEATURE_MINIAUDIO && cpp)
      if (entry.processor is ProfileProcessor) cast(entry.processor, ProfileProcessor).dispose();
      #end
    }
    #end
    entries.resize(0);
  }
}

@:keep
class AudioEffects
{
  public static final TYPES:Array<String> = [
    'lowpass', 'highpass', 'bandpass', 'notch', 'peak', 'lowshelf', 'highshelf', 'delay', 'echo', 'reverb', 'gain', 'pan', 'width', 'bitcrush',
    'distortion', 'meter', 'compressor', 'limiter', 'tremolo', 'gate', 'profile'
  ];

  static final effects:Map<String, AudioEffect> = [];
  static var hooked:Bool = false;

  public static var supported(get, never):Bool;

  static function get_supported():Bool
  {
    #if lime_miniaudio
    return AudioManager.engine != null;
    #else
    return false;
    #end
  }

  public static function resolve(target:Dynamic, ?named:Map<String, FunkinSound>):Array<FlxSound>
  {
    final result:Array<FlxSound> = [];
    if (target == null) return result;
    if (target is FlxSound)
    {
      result.push(cast target);
      return result;
    }
    if (target is flixel.group.FlxGroup.FlxTypedGroup)
    {
      final group:flixel.group.FlxGroup.FlxTypedGroup<Dynamic> = cast target;
      for (member in group.members)
        if (member is FlxSound) result.push(cast member);
      return result;
    }
    final name:String = Std.string(target).toLowerCase();
    final vocals:Null<VoicesGroup> = funkin.play.PlayState.instance?.vocals;
    switch (name)
    {
      case 'music' | 'inst' | 'instrumental':
        if (FlxG.sound.music != null) result.push(FlxG.sound.music);
      case 'vocals' | 'voices':
        if (vocals != null) for (sound in vocals.members)
          if (sound != null) result.push(sound);
      case 'player' | 'bf' | 'boyfriend' | 'playervocals':
        pushVoices(vocals, true, result);
      case 'opponent' | 'dad' | 'opponentvocals':
        pushVoices(vocals, false, result);
      case 'song' | 'all':
        if (FlxG.sound.music != null) result.push(FlxG.sound.music);
        if (vocals != null) for (sound in vocals.members)
          if (sound != null) result.push(sound);
      default:
        final sound:Null<FunkinSound> = named?.get(Std.string(target));
        if (sound != null) result.push(sound);
    }
    return result;
  }

  static function pushVoices(vocals:Null<VoicesGroup>, player:Bool, result:Array<FlxSound>):Void
  {
    if (vocals == null) return;
    var index:Int = 0;
    while (true)
    {
      final voice:Null<FunkinSound> = player ? vocals.getPlayerVoice(index) : vocals.getOpponentVoice(index);
      if (voice == null) break;
      result.push(voice);
      index++;
    }
  }

  public static function add(tag:String, target:Dynamic, type:String, ?params:Dynamic, ?named:Map<String, FunkinSound>):Bool
  {
    hook();
    remove(tag);
    final kind:String = type.toLowerCase();
    if (!TYPES.contains(kind) || !supported) return false;
    final effect:AudioEffect = new AudioEffect(tag, kind);
    if (params != null) for (field in Reflect.fields(params))
      effect.params.set(fieldName(kind, field), Reflect.field(params, field));
    #if lime_miniaudio
    for (sound in resolve(target, named))
    {
      final processor:Null<BridgeFilterProcessor> = createProcessor(kind, effect.params);
      final filter:Null<AudioFilter> = processor != null ? new BridgeFilter(processor, Std.int(num(effect.params, 'buffer', kind == 'profile' ? 1024 : 512)),
        effect.params.get('bypass') == true) : createFilter(kind, effect.params);
      if (filter == null) continue;
      if (!sound.addFilter(filter))
      {
        filter.dispose();
        continue;
      }
      effect.entries.push(new AudioEffectEntry(sound, filter, processor));
    }
    #end
    if (effect.entries.length == 0) return false;
    effects.set(tag, effect);
    return true;
  }

  public static function get(tag:String):Null<AudioEffect>
  {
    return effects.get(tag);
  }

  public static function exists(tag:String):Bool
  {
    return effects.exists(tag);
  }

  public static function list():Array<String>
  {
    return [for (tag in effects.keys()) tag];
  }

  public static function set(tag:String, name:String, value:Dynamic):Bool
  {
    final effect:Null<AudioEffect> = effects.get(tag);
    return effect != null && effect.set(name, value);
  }

  public static function getValue(tag:String, name:String):Dynamic
  {
    return effects.get(tag)?.get(name);
  }

  public static function setEnabled(tag:String, value:Bool):Bool
  {
    final effect:Null<AudioEffect> = effects.get(tag);
    if (effect == null) return false;
    effect.setEnabled(value);
    return true;
  }

  public static function getLevel(tag:String, decibels:Bool = false):Float
  {
    final effect:Null<AudioEffect> = effects.get(tag);
    return effect == null ? (decibels ? -100 : 0) : effect.getLevel(decibels);
  }

  public static function getGainReduction(tag:String):Float
  {
    return effects.get(tag)?.getGainReduction() ?? 0;
  }

  public static function syncToBpm(tag:String, bpm:Float, beatsPerCycle:Float = 1):Bool
  {
    final effect:Null<AudioEffect> = effects.get(tag);
    if (effect == null) return false;
    effect.syncToBpm(bpm, beatsPerCycle);
    return true;
  }

  public static function remove(tag:String):Bool
  {
    final effect:Null<AudioEffect> = effects.get(tag);
    if (effect == null) return false;
    effect.dispose();
    effects.remove(tag);
    return true;
  }

  public static function clear(?target:Dynamic, ?named:Map<String, FunkinSound>):Void
  {
    if (target == null)
    {
      for (effect in effects)
        effect.dispose();
      effects.clear();
      return;
    }
    final sounds:Array<FlxSound> = resolve(target, named);
    for (tag in list())
    {
      final effect:AudioEffect = effects.get(tag);
      if (Lambda.exists(effect.entries, entry -> sounds.contains(entry.sound))) remove(tag);
    }
  }

  public static function fieldName(type:String, name:String):String
  {
    return switch (name.toLowerCase())
    {
      case 'cutoff' | 'cutofffrequency' | 'freq' | 'frequency':
        switch (type)
        {
          case 'lowpass' | 'highpass' | 'bandpass': 'cutoffFrequency';
          default: 'frequency';
        }
      case 'gaindb' | 'db': type == 'gain' ? 'decibels' : 'gainDB';
      case 'slope' | 'shelfslope': 'shelfSlope';
      case 'room' | 'roomsize': 'roomSize';
      case 'wet' | 'wetvolume': 'wetVolume';
      case 'dry' | 'dryvolume': 'dryVolume';
      case 'volume': 'gain';
      default: name;
    }
  }

  static final FIELDS:Map<String, Array<String>> = [
    'lowpass' => ['cutoffFrequency'],
    'highpass' => ['cutoffFrequency'],
    'bandpass' => ['cutoffFrequency'],
    'notch' => ['frequency', 'q'],
    'peak' => ['frequency', 'gainDB', 'q'],
    'lowshelf' => ['frequency', 'gainDB', 'shelfSlope'],
    'highshelf' => ['frequency', 'gainDB', 'shelfSlope'],
    'delay' => ['decay'],
    'echo' => ['decay'],
    'reverb' => ['roomSize', 'damping', 'width', 'wetVolume', 'dryVolume', 'mode'],
    'gain' => ['gain', 'muted', 'smoothing', 'decibels'],
    'pan' => ['pan'],
    'width' => ['width'],
    'bitcrush' => ['bits', 'downsample', 'mix'],
    'distortion' => ['drive', 'mix', 'output'],
    'meter' => ['decay'],
    'compressor' => ['threshold', 'ratio', 'attack', 'release', 'makeup'],
    'limiter' => ['ceiling', 'release'],
    'tremolo' => ['rate', 'depth', 'stereoPhase'],
    'gate' => ['threshold', 'attack', 'release', 'hold'],
    'profile' => ['profile', 'amount', 'mix']
  ];

  public static function hasField(type:String, field:String):Bool
  {
    return FIELDS.get(type)?.contains(field) ?? false;
  }

  public static function fields(type:String):Array<String>
  {
    return FIELDS.get(type.toLowerCase())?.copy() ?? [];
  }

  public static function convert(field:String, value:Dynamic):Dynamic
  {
    return switch (field)
    {
      case 'bits' | 'downsample': Std.int(Std.parseFloat(Std.string(value)));
      case 'muted': value == true || Std.string(value) == 'true';
      case 'profile': value;
      default:
        final parsed:Float = Std.parseFloat(Std.string(value));
        Math.isNaN(parsed) ? value : parsed;
    }
  }

  public static function needsReinit(type:String):Bool
  {
    return switch (type)
    {
      case 'lowpass' | 'highpass' | 'bandpass' | 'notch' | 'peak' | 'lowshelf' | 'highshelf': true;
      default: false;
    }
  }

  static function hook():Void
  {
    if (hooked) return;
    hooked = true;
    FlxG.signals.preStateSwitch.add(() -> clear());
  }

  static function num(params:Map<String, Dynamic>, field:String, fallback:Float):Float
  {
    final value:Dynamic = params.get(field);
    if (value == null) return fallback;
    final parsed:Float = Std.parseFloat(Std.string(value));
    return Math.isNaN(parsed) ? fallback : parsed;
  }

  #if lime_miniaudio
  static function createFilter(type:String, params:Map<String, Dynamic>):Null<AudioFilter>
  {
    final order:Int = Std.int(num(params, 'order', 2));
    final filter:Null<AudioFilter> = switch (type)
    {
      case 'lowpass': new LowPassFilter(num(params, 'cutoffFrequency', 800), order);
      case 'highpass': new HighPassFilter(num(params, 'cutoffFrequency', 800), order);
      case 'bandpass': new BandPassFilter(num(params, 'cutoffFrequency', 1000), order);
      case 'notch': new NotchFilter(num(params, 'frequency', 1000), num(params, 'q', 1));
      case 'peak': new PeakFilter(num(params, 'frequency', 1000), num(params, 'gainDB', 6), num(params, 'q', 1));
      case 'lowshelf': new LowShelfFilter(num(params, 'frequency', 200), num(params, 'gainDB', 6), num(params, 'shelfSlope', 1));
      case 'highshelf': new HighShelfFilter(num(params, 'frequency', 4000), num(params, 'gainDB', 6), num(params, 'shelfSlope', 1));
      case 'delay' | 'echo':
        final rate:Float = AudioManager.engine.get_sample_rate();
        new DelayFilter(Std.int(Math.max(1, num(params, 'delay', 0.25) * rate)), num(params, 'decay', 0.5));
      case 'reverb': new ReverbFilter();
      default: null;
    }
    if (filter != null && type == 'reverb') for (field => value in params)
      if (hasField(type, field)) Reflect.setProperty(filter, field, convert(field, value));
    return filter;
  }

  static function createProcessor(type:String, params:Map<String, Dynamic>):Null<BridgeFilterProcessor>
  {
    final processor:Null<BridgeFilterProcessor> = switch (type)
    {
      case 'gain': new GainProcessor(num(params, 'gain', 1));
      case 'pan': new PanProcessor(num(params, 'pan', 0));
      case 'width': new StereoWidthProcessor(num(params, 'width', 1.5));
      case 'bitcrush': new BitCrushProcessor(Std.int(num(params, 'bits', 8)), Std.int(num(params, 'downsample', 1)), num(params, 'mix', 1));
      case 'distortion': new DistortionProcessor(num(params, 'drive', 4), num(params, 'mix', 1), num(params, 'output', 1));
      case 'meter': new MeterProcessor(num(params, 'decay', 0.9));
      case 'compressor': new CompressorProcessor(num(params, 'threshold', -18), num(params, 'ratio', 4), num(params, 'attack', 0.005), num(params, 'release', 0.12),
          num(params, 'makeup', 0));
      case 'limiter': new LimiterProcessor(num(params, 'ceiling', -1), num(params, 'release', 0.05));
      case 'tremolo': new TremoloProcessor(num(params, 'rate', 5), num(params, 'depth', 0.5), num(params, 'stereoPhase', 0));
      #if (FEATURE_MINIAUDIO && cpp)
      case 'profile': new ProfileProcessor(params.exists('profile') ? params.get('profile') : ('hall' : Dynamic), num(params, 'amount', 1), AudioManager.engine.get_sample_rate(), AudioManager.engine.get_channels());
      #end
      case 'gate': new NoiseGateProcessor(num(params, 'threshold', -45), num(params, 'attack', 0.002), num(params, 'release', 0.08), num(params, 'hold', 0.03));
      default: null;
    }
    if (processor != null) for (field => value in params)
      if (hasField(type, field) && field != 'decibels' && field != 'profile') Reflect.setProperty(processor, field, convert(field, value));
    if (processor is GainProcessor && params.exists('decibels')) cast(processor, GainProcessor).setDecibels(num(params, 'decibels', 0));
    return processor;
  }
  #end
}
