package funkin.ui.debug.music;

import flixel.util.FlxColor;
#if FEATURE_MINIAUDIO
import miniaudio.MiniAudio;
import miniaudio.MiniAudioAnalysis;
import miniaudio.MiniAudioGroup;
import miniaudio.MiniAudioMeter;
import miniaudio.MiniAudioSound;
import miniaudio.MiniAudioTempo;
#end

class MusicLane
{
  public final name:String;

  public final color:FlxColor;

  public var offset:Float = 0;

  public var volume(default, set):Float = 1;

  public var muted(default, set):Bool = false;

  public var solo(default, set):Bool = false;

  public var pan(default, set):Float = 0;

  public var length(default, null):Float = 0;

  public var files(default, null):Int = 0;

  @:allow(funkin.ui.debug.music.MusicEditorAudio)
  function addFile():Void
  {
    files++;
  }

  public var lows(default, null):Array<Float> = [];

  public var highs(default, null):Array<Float> = [];

  public var stats(default, null):String = '';

  public var peakDb(default, null):Float = -120;

  public var loudnessDb(default, null):Float = -120;

  public var clipping(default, null):Bool = false;

  public var level(get, never):Float;

  public var peakLevel(get, never):Float;

  public var clipped(get, never):Bool;

  public var loaded(get, never):Bool;

  @:allow(funkin.ui.debug.music.MusicEditorAudio)
  var owner:Null<MusicEditorAudio> = null;

  #if FEATURE_MINIAUDIO
  @:allow(funkin.ui.debug.music.MusicEditorAudio)
  var sounds:Array<MiniAudioSound> = [];

  @:allow(funkin.ui.debug.music.MusicEditorAudio)
  var group:Null<MiniAudioGroup> = null;

  @:allow(funkin.ui.debug.music.MusicEditorAudio)
  final meter:MiniAudioMeter = new MiniAudioMeter();
  #end

  public function new(name:String, color:FlxColor)
  {
    this.name = name;
    this.color = color;
  }

  @:allow(funkin.ui.debug.music.MusicEditorAudio)
  function setAnalysis(lows:Array<Float>, highs:Array<Float>, length:Float, peakDb:Float, loudnessDb:Float, clipping:Bool, stats:String):Void
  {
    this.lows = lows;
    this.highs = highs;
    this.length = length;
    this.peakDb = peakDb;
    this.loudnessDb = loudnessDb;
    this.clipping = clipping;
    this.stats = stats;
  }

  public function clear():Void
  {
    reset();
  }

  @:allow(funkin.ui.debug.music.MusicEditorAudio)
  function reset():Void
  {
    lows = [];
    highs = [];
    length = 0;
    files = 0;
    stats = '';
    peakDb = -120;
    loudnessDb = -120;
    clipping = false;
    #if FEATURE_MINIAUDIO
    for (sound in sounds)
      sound.destroy();
    sounds = [];
    meter.reset();
    #end
  }

  function set_volume(value:Float):Float
  {
    volume = Math.max(0, value);
    owner?.applyMix();
    return volume;
  }

  function set_muted(value:Bool):Bool
  {
    muted = value;
    owner?.applyMix();
    return muted;
  }

  function set_solo(value:Bool):Bool
  {
    solo = value;
    owner?.applyMix();
    return solo;
  }

  function set_pan(value:Float):Float
  {
    pan = Math.max(-1, Math.min(1, value));
    owner?.applyMix();
    return pan;
  }

  function get_level():Float
  {
    #if FEATURE_MINIAUDIO
    return meter.normalized;
    #else
    return 0;
    #end
  }

  function get_peakLevel():Float
  {
    #if FEATURE_MINIAUDIO
    return meter.normalizedPeak;
    #else
    return 0;
    #end
  }

  function get_clipped():Bool
  {
    #if FEATURE_MINIAUDIO
    return meter.clipped;
    #else
    return false;
    #end
  }

  function get_loaded():Bool
  {
    return files > 0;
  }
}

class MusicEditorAudio
{
  static final START_DELAY:Float = 40;

  static final POINT_MILLISECONDS:Float = 4;

  public final inst:MusicLane = new MusicLane('Instrumental', 0xFF7FD3FF);

  public final player:MusicLane = new MusicLane('Player Vocals', 0xFF7FFFA0);

  public final opponent:MusicLane = new MusicLane('Opponent Vocals', 0xFFFF9F7F);

  public final lanes:Array<MusicLane>;

  public var available(get, never):Bool;

  public var playing(default, null):Bool = false;

  public var rate(default, set):Float = 1;

  public var masterVolume(default, set):Float = 1;

  public var focusVocals(default, set):Bool = false;

  public var length(get, never):Float;

  public var position(get, never):Float;

  public var loopStart:Float = -1;

  public var loopEnd:Float = -1;

  public var loopEnabled:Bool = false;

  public var spectrum(default, null):Array<Float> = [];

  var pausedPosition:Float = 0;

  var anchorPosition:Float = 0;

  var anchorEngine:Float = 0;

  #if FEATURE_MINIAUDIO
  var master:Null<MiniAudioGroup> = null;

  var clickGroup:Null<MiniAudioGroup> = null;

  var measureClick:Null<MiniAudioSound> = null;

  var beatClick:Null<MiniAudioSound> = null;
  #end

  public function new()
  {
    lanes = [inst, player, opponent];
    for (lane in lanes)
      lane.owner = this;
    #if FEATURE_MINIAUDIO
    MiniAudio.compactMemory = true;
    if (!MiniAudio.init()) return;
    master = MiniAudioGroup.create();
    for (lane in lanes)
      lane.group = MiniAudioGroup.create(master);
    clickGroup = MiniAudioGroup.create();
    measureClick = MiniAudioSound.tone(1760, SINE, 0.45, clickGroup);
    beatClick = MiniAudioSound.tone(1175, SINE, 0.35, clickGroup);
    #end
  }

  public function loadBytes(lane:MusicLane, bytes:haxe.io.Bytes):Bool
  {
    stop();
    lane.reset();
    #if FEATURE_MINIAUDIO
    if (!available || !addSound(lane, bytes)) return false;
    applyMix();
    return true;
    #else
    return false;
    #end
  }

  #if FEATURE_MINIAUDIO
  function addSound(lane:MusicLane, bytes:haxe.io.Bytes):Bool
  {
    final sound:Null<MiniAudioSound> = MiniAudioSound.decoded(bytes, lane.group);
    if (sound == null || !sound.valid) return false;
    lane.sounds.push(sound);
    lane.addFile();
    if (lane.files > 1) return true;
    final duration:Float = sound.length;
    final points:Int = Std.int(Math.max(2048, Math.min(400000, duration / POINT_MILLISECONDS)));
    final analysis:Null<MiniAudioAnalysis> = MiniAudioAnalysis.encoded(bytes, points);
    if (analysis == null)
    {
      lane.setAnalysis([], [], duration, -120, -120, false, '');
      return true;
    }
    lane.setAnalysis(analysis.min.copy(), analysis.max.copy(), duration, analysis.peakDb, analysis.loudnessDb, analysis.clipping,
      'Peak ${format(analysis.peakDb)} dB, loudness ${format(analysis.loudnessDb)} dB, RMS ${format(analysis.rmsDb)} dB, crest ${format(analysis.crestDb)} dB.'
      + (analysis.clipping ? ' It clips.' : '')
      + ' ${format(analysis.gainTo(-14))} dB to reach -14.');
    return true;
  }
  #end

  public function load(lane:MusicLane, paths:Array<String>):Int
  {
    stop();
    lane.reset();
    #if FEATURE_MINIAUDIO
    if (!available) return 0;
    for (path in paths)
    {
      final bytes:Null<haxe.io.Bytes> = readBytes(path);
      if (bytes == null) continue;
      addSound(lane, bytes);
    }
    applyMix();
    return lane.files;
    #else
    return 0;
    #end
  }

  static function format(value:Float):String
  {
    if (value <= -119) return '-inf';
    return Std.string(Math.round(value * 10) / 10);
  }

  #if FEATURE_MINIAUDIO
  static function readBytes(path:String):Null<haxe.io.Bytes>
  {
    try
    {
      #if sys
      if (sys.FileSystem.exists(path)) return sys.io.File.getBytes(path);
      #end
      if (openfl.utils.Assets.exists(path)) return openfl.utils.Assets.getBytes(path);
      final plain:String = path.indexOf(':') >= 0 ? path.substr(path.indexOf(':') + 1) : path;
      if (openfl.utils.Assets.exists(plain)) return openfl.utils.Assets.getBytes(plain);
    }
    catch (e:Dynamic) {}
    return null;
  }
  #end

  public function detectTempo():Null<{bpm:Float, offset:Float, confidence:Float}>
  {
    #if FEATURE_MINIAUDIO
    if (inst.lows.length == 0) return null;
    return MiniAudioTempo.detect(inst.lows, inst.highs, inst.length);
    #else
    return null;
    #end
  }

  public function play(?from:Float):Void
  {
    #if FEATURE_MINIAUDIO
    if (!available || !inst.loaded) return;
    final start:Float = Math.max(0, Math.min(length, from ?? position));
    stopSounds();
    final at:Float = MiniAudio.time + START_DELAY;
    for (lane in lanes)
    {
      for (sound in lane.sounds)
      {
        final local:Float = start - lane.offset;
        if (local >= sound.length) continue;
        sound.pitch = rate;
        sound.time = Math.max(0, local);
        sound.playAt(at + Math.max(0, -local) / rate);
      }
    }
    anchorPosition = start;
    anchorEngine = at;
    pausedPosition = start;
    playing = true;
    #end
  }

  public function pause():Void
  {
    if (!playing) return;
    pausedPosition = position;
    playing = false;
    stopSounds();
  }

  public function stop():Void
  {
    pause();
  }

  public function seek(time:Float):Void
  {
    final target:Float = Math.max(0, Math.min(length, time));
    if (playing) play(target);
    else
      pausedPosition = target;
  }

  public function update(elapsed:Float):Bool
  {
    var ended:Bool = false;
    #if FEATURE_MINIAUDIO
    if (playing)
    {
      final current:Float = position;
      if (loopEnabled && loopEnd > loopStart + 50 && current >= loopEnd) play(loopStart);
      else if (current >= length)
      {
        pausedPosition = length;
        playing = false;
        stopSounds();
        ended = true;
      }
    }
    for (lane in lanes)
    {
      var peak:Float = 0;
      for (sound in lane.sounds)
        peak = Math.max(peak, sound.peak);
      lane.meter.update(peak, elapsed);
    }
    if (available) spectrum = MiniAudio.spectrum(32, 30, 16000, spectrum);
    #end
    return ended;
  }

  public function click(measure:Bool, atPosition:Float):Void
  {
    #if FEATURE_MINIAUDIO
    if (!playing) return;
    final sound:Null<MiniAudioSound> = measure ? measureClick : beatClick;
    if (sound == null) return;
    final delay:Float = Math.max(0, (atPosition - position) / rate);
    sound.beep(28, delay);
    #end
  }

  public function applyMix():Void
  {
    #if FEATURE_MINIAUDIO
    var anySolo:Bool = false;
    for (lane in lanes)
      if (lane.solo && lane.loaded) anySolo = true;
    for (lane in lanes)
    {
      final group:Null<MiniAudioGroup> = lane.group;
      if (group == null) continue;
      group.volume = lane.muted || (anySolo && !lane.solo) ? 0 : lane.volume;
      group.pan = lane.pan;
    }
    if (master != null) master.volume = masterVolume;
    #end
  }

  public function destroy():Void
  {
    stop();
    for (lane in lanes)
    {
      lane.reset();
      lane.owner = null;
    }
    #if FEATURE_MINIAUDIO
    measureClick?.destroy();
    beatClick?.destroy();
    measureClick = null;
    beatClick = null;
    for (lane in lanes)
    {
      lane.group?.destroy();
      lane.group = null;
    }
    clickGroup?.destroy();
    clickGroup = null;
    master?.destroy();
    master = null;
    #end
  }

  function stopSounds():Void
  {
    #if FEATURE_MINIAUDIO
    for (lane in lanes)
      for (sound in lane.sounds)
        sound.stop();
    #end
  }

  function get_available():Bool
  {
    #if FEATURE_MINIAUDIO
    return master != null && master.valid;
    #else
    return false;
    #end
  }

  function get_length():Float
  {
    return inst.length;
  }

  function get_position():Float
  {
    #if FEATURE_MINIAUDIO
    if (!playing) return pausedPosition;
    final now:Float = MiniAudio.time;
    if (now <= anchorEngine) return anchorPosition;
    return Math.min(length, anchorPosition + (now - anchorEngine) * rate);
    #else
    return pausedPosition;
    #end
  }

  function set_rate(value:Float):Float
  {
    final clamped:Float = Math.max(0.1, Math.min(4, value));
    if (clamped == rate) return rate;
    final resume:Bool = playing;
    final current:Float = position;
    rate = clamped;
    if (resume) play(current);
    return rate;
  }

  function set_masterVolume(value:Float):Float
  {
    masterVolume = Math.max(0, value);
    applyMix();
    return masterVolume;
  }

  function set_focusVocals(value:Bool):Bool
  {
    focusVocals = value;
    #if FEATURE_MINIAUDIO
    final effects = inst.group?.effects;
    if (effects != null)
    {
      effects.lowPass = value ? 650 : 0;
      effects.gain = value ? 0.6 : 1;
    }
    #end
    return focusVocals;
  }
}
