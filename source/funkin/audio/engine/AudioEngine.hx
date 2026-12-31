package funkin.audio.engine;

import flixel.tweens.FlxTween;

using StringTools;

enum abstract AudioBus(String) from String to String
{
  var MUSIC = 'music';
  var SFX = 'sfx';
  var VOICES = 'voices';
  var UI = 'ui';
}

typedef AudioPlayOptions =
{
  @:optional var volume:Float;
  @:optional var pitch:Float;
  @:optional var pan:Float;
  @:optional var loop:Bool;
  @:optional var bus:AudioBus;
  @:optional var maxInstances:Int;
  @:optional var cooldownMs:Float;
  @:optional var priority:Bool;
  @:optional var onComplete:Void->Void;
}

typedef AudioMusicOptions =
{
  @:optional var volume:Float;
  @:optional var loop:Bool;
  @:optional var restart:Bool;
  @:optional var fadeInSeconds:Float;
}

class ActiveAudio
{
  public var sound:FunkinSound;
  public var key:String;
  public var bus:AudioBus;
  public var baseVolume:Float;
  public var priority:Bool;
  public var started:Float;

  public function new(sound:FunkinSound, key:String, bus:AudioBus, baseVolume:Float, priority:Bool, started:Float)
  {
    this.sound = sound;
    this.key = key;
    this.bus = bus;
    this.baseVolume = baseVolume;
    this.priority = priority;
    this.started = started;
  }
}

@:nullSafety
class AudioEngine
{
  public static var maxVoices:Int = 48;

  public static var defaultMaxInstances:Int = 4;

  public static var defaultCooldownMs:Float = 12;

  public static var headroom:Float = 2.5;

  public static var protectFromClipping:Bool = true;

  public static var recoverFromFailures:Bool = true;

  public static var failures(default, null):Int = 0;

  public static var lastError(default, null):String = '';

  public static var recoveries(default, null):Int = 0;

  public static var mixGain(default, null):Float = 1.0;

  static var initialized:Bool = false;
  static var active:Array<ActiveAudio> = [];
  static var lastPlayed:Map<String, Float> = [];
  static var busVolumes:Map<String, Float> = [];
  static var busTweens:Map<String, FlxTween> = [];
  static var stalledTime:Float = 0;
  static var lastMusicTime:Float = -1;
  static var recoverCooldown:Float = 0;

  public static function init():Void
  {
    if (initialized) return;
    initialized = true;
    AudioBuffering.init();
    FlxG.signals.postUpdate.add(update);
    FlxG.signals.preStateSwitch.add(onStateSwitch);
  }

  public static function play(key:String, ?options:AudioPlayOptions):Null<FunkinSound>
  {
    init();

    final bus:AudioBus = options?.bus ?? SFX;
    final now:Float = haxe.Timer.stamp() * 1000;
    final cooldown:Float = options?.cooldownMs ?? defaultCooldownMs;
    final last:Null<Float> = lastPlayed.get(key);
    if (cooldown > 0 && last != null && now - last < cooldown) return null;

    final path:Null<String> = resolve(key);
    if (path == null)
    {
      fail('Sound not found: $key');
      return null;
    }

    try
    {
      limitInstances(key, options?.maxInstances ?? defaultMaxInstances);
      limitVoices();

      final asset:Null<openfl.media.Sound> = funkin.Assets.getSound(path);
      if (asset == null)
      {
        fail('Could not load sound: $path');
        return null;
      }

      final looped:Bool = options?.loop ?? false;
      final sound:Null<FunkinSound> = FunkinSound.load(asset, 0, looped, !looped, false, false, options?.onComplete);
      if (sound == null)
      {
        fail('Could not create sound: $path');
        return null;
      }

      final entry:ActiveAudio = new ActiveAudio(sound, key, bus, safe(options?.volume ?? 1.0, 0, 1), options?.priority ?? false, now);
      active.push(entry);
      lastPlayed.set(key, now);

      sound.pitch = safe(options?.pitch ?? 1.0, 0.05, 8);
      if (options?.pan != null) sound.pan = safe(options?.pan ?? 0, -1, 1);
      sound.volume = mixVolume(entry);
      sound.play();
      return sound;
    }
    catch (e:Dynamic)
    {
      fail('Failed to play $key: $e');
      return null;
    }
  }

  public static function playRandom(key:String, min:Int, max:Int, ?options:AudioPlayOptions):Null<FunkinSound>
  {
    return play(key + FlxG.random.int(min, max), options);
  }

  public static function playUI(key:String, volume:Float = 1.0):Null<FunkinSound>
  {
    return play(key, {volume: volume, bus: UI, maxInstances: 2});
  }

  public static function playMusic(key:String, ?options:AudioMusicOptions):Bool
  {
    init();
    try
    {
      final started:Bool = FunkinSound.playMusic(key,
        {
          startingVolume: safe(options?.volume ?? 1.0, 0, 1) * getBusVolume(MUSIC),
          loop: options?.loop ?? true,
          overrideExisting: options?.restart ?? false
        });
      final fade:Float = options?.fadeInSeconds ?? 0;
      if (started && fade > 0 && FlxG.sound.music != null) FlxG.sound.music.fadeIn(fade, 0, safe(options?.volume ?? 1.0, 0, 1) * getBusVolume(MUSIC));
      stalledTime = 0;
      lastMusicTime = -1;
      return started;
    }
    catch (e:Dynamic)
    {
      fail('Failed to play music $key: $e');
      return false;
    }
  }

  public static function exists(key:String):Bool
  {
    return resolve(key) != null;
  }

  public static function setBusVolume(bus:AudioBus, volume:Float):Void
  {
    final tween:Null<FlxTween> = busTweens.get(bus);
    if (tween != null)
    {
      tween.cancel();
      busTweens.remove(bus);
    }
    busVolumes.set(bus, safe(volume, 0, 1));
    applyVolumes();
  }

  public static function getBusVolume(bus:AudioBus):Float
  {
    final volume:Null<Float> = busVolumes.get(bus);
    return volume == null ? 1.0 : volume;
  }

  public static function fadeBus(bus:AudioBus, to:Float, duration:Float):Void
  {
    final previous:Null<FlxTween> = busTweens.get(bus);
    if (previous != null) previous.cancel();
    final target:Float = safe(to, 0, 1);
    final holder:{value:Float} = {value: getBusVolume(bus)};
    busTweens.set(bus, FlxTween.tween(holder, {value: target}, Math.max(0.01, duration),
      {
        onUpdate: (_) -> {
          busVolumes.set(bus, holder.value);
          applyVolumes();
        },
        onComplete: (_) -> busTweens.remove(bus)
      }));
  }

  public static function stopAll(?bus:AudioBus):Void
  {
    for (entry in active.copy())
    {
      if (bus != null && entry.bus != bus) continue;
      stopEntry(entry);
    }
  }

  public static function pauseAll(?bus:AudioBus):Void
  {
    for (entry in active)
      if (bus == null || entry.bus == bus) entry.sound.pause();
  }

  public static function resumeAll(?bus:AudioBus):Void
  {
    for (entry in active)
      if (bus == null || entry.bus == bus) entry.sound.resume();
  }

  public static function playingCount():Int
  {
    return active.length;
  }

  public static function recover():Void
  {
    try
    {
      lime.media.AudioManager.suspend();
      lime.media.AudioManager.resume();
      recoveries++;
    }
    catch (e:Dynamic)
    {
      fail('Could not restart the audio device: $e');
    }
    stalledTime = 0;
    lastMusicTime = -1;
    recoverCooldown = 5;
  }

  static function resolve(key:String):Null<String>
  {
    if (key == null || key.length == 0) return null;
    if (haxe.io.Path.extension(key) != '')
    {
      if (funkin.Assets.exists(key)) return key;
      return funkin.Paths.resolve(key.startsWith('assets/') ? key.substr(7) : key);
    }
    return funkin.Paths.findFirst(key, funkin.Paths.SOUND_EXTENSIONS) ?? funkin.Paths.findFirst('sounds/$key', funkin.Paths.SOUND_EXTENSIONS);
  }

  static function limitInstances(key:String, max:Int):Void
  {
    if (max <= 0) return;
    var count:Int = 0;
    for (entry in active)
      if (entry.key == key) count++;
    var index:Int = 0;
    while (count >= max && index < active.length)
    {
      final entry:ActiveAudio = active[index];
      if (entry.key == key)
      {
        stopEntry(entry);
        count--;
      }
      else
      {
        index++;
      }
    }
  }

  static function limitVoices():Void
  {
    if (active.length < maxVoices) return;
    for (entry in active.copy())
    {
      if (active.length < maxVoices) return;
      if (!entry.priority) stopEntry(entry);
    }
    if (active.length >= maxVoices && active.length > 0) stopEntry(active[0]);
  }

  static function stopEntry(entry:ActiveAudio):Void
  {
    active.remove(entry);
    try
    {
      entry.sound.stop();
      if (entry.sound.autoDestroy) entry.sound.destroy();
    }
    catch (e:Dynamic) {}
  }

  static function mixVolume(entry:ActiveAudio):Float
  {
    final gain:Float = (entry.bus == SFX || entry.bus == UI) ? mixGain : 1.0;
    return safe(entry.baseVolume * getBusVolume(entry.bus) * gain, 0, 1);
  }

  static function applyVolumes():Void
  {
    for (entry in active)
      entry.sound.volume = mixVolume(entry);
  }

  static function update():Void
  {
    final elapsed:Float = FlxG.elapsed;

    var sum:Float = 0;
    var index:Int = active.length;
    while (index-- > 0)
    {
      final entry:ActiveAudio = active[index];
      final sound:FunkinSound = entry.sound;
      if (!sound.exists || (!sound.playing && !sound.paused && sound.time <= 0 && !sound.looped && haxe.Timer.stamp() * 1000 - entry.started > 100))
      {
        active.splice(index, 1);
        continue;
      }
      if (sound.playing && (entry.bus == SFX || entry.bus == UI)) sum += entry.baseVolume * getBusVolume(entry.bus);
    }

    final target:Float = (!protectFromClipping || sum <= headroom) ? 1.0 : headroom / sum;
    if (target < mixGain) mixGain = target;
    else
      mixGain = Math.min(target, mixGain + elapsed * 0.8);
    if (!Math.isFinite(mixGain)) mixGain = 1.0;
    applyVolumes();

    AudioBuffering.update(elapsed);
    if (recoverFromFailures) watchMusic(elapsed);
  }

  static function watchMusic(elapsed:Float):Void
  {
    if (recoverCooldown > 0)
    {
      recoverCooldown -= elapsed;
      return;
    }

    final music:Null<flixel.sound.FlxSound> = FlxG.sound.music;
    if (music == null || !music.playing || music.length <= 0)
    {
      stalledTime = 0;
      lastMusicTime = -1;
      return;
    }

    final time:Float = music.time;
    if (time == lastMusicTime && time > 0 && time < music.length - 100) stalledTime += elapsed;
    else
      stalledTime = 0;
    lastMusicTime = time;

    if (stalledTime > 1.5)
    {
      fail('The music stopped moving, restarting the audio device');
      recover();
    }
  }

  static function onStateSwitch():Void
  {
    for (entry in active.copy())
      if (!entry.sound.persist) active.remove(entry);
    lastPlayed.clear();
    AudioBuffering.apply();
  }

  static function fail(message:String):Void
  {
    failures++;
    lastError = message;
  }

  static inline function safe(value:Float, min:Float, max:Float):Float
  {
    if (Math.isNaN(value)) return min;
    return value < min ? min : (value > max ? max : value);
  }
}
