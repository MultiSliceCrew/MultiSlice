package funkin.ui.debug.stats;

#if FEATURE_MINIAUDIO
import miniaudio.MiniAudio;
import miniaudio.MiniAudioCalibrator;
import miniaudio.MiniAudioMeter;
import openfl.display.Shape;
import openfl.display.Sprite;
import openfl.text.TextField;
import openfl.text.TextFormat;

class FunkinAudioGraph extends Sprite
{
  static final BANDS:Int = 24;
  static final SPECTRUM_HEIGHT:Int = 34;
  static final DRIFT_HEIGHT:Int = 52;
  static final METER_HEIGHT:Int = 5;
  static final GAP:Int = 6;
  static final GOOD:Int = 0x5CE07A;
  static final WARN:Int = 0xF2C94C;
  static final BAD:Int = 0xEB5757;
  static final ACCENT:Int = 0x56CCF2;

  public static final HEIGHT:Int = 14 + GAP + SPECTRUM_HEIGHT + GAP + METER_HEIGHT + GAP + DRIFT_HEIGHT + GAP + 28;

  public final calibrator:MiniAudioCalibrator = new MiniAudioCalibrator(120);

  final graphWidth:Int;
  final color:Int;
  final meter:MiniAudioMeter = new MiniAudioMeter();
  final header:TextField;
  final status:TextField;
  final spectrumShape:Shape = new Shape();
  final meterShape:Shape = new Shape();
  final driftShape:Shape = new Shape();
  final pulseShape:Shape = new Shape();

  var raw:Array<Float> = [];
  var bars:Array<Float> = [];
  var caps:Array<Float> = [];
  var range:Float = 20;
  var shownOffset:Float = 0;
  var shownConfidence:Float = 0;
  var pulse:Float = 0;
  var intro:Float = 0;
  var phase:Float = 0;
  var lastMusic:Null<flixel.sound.FlxSound> = null;
  var lastMusicTime:Float = 0;
  var textTimer:Float = 0;

  public function new(x:Float, y:Float, width:Int, color:Int)
  {
    super();
    this.x = x;
    this.y = y;
    this.graphWidth = width;
    this.color = color;
    for (_ in 0...BANDS)
    {
      bars.push(0);
      caps.push(0);
    }
    header = makeText(0, 10);
    status = makeText(HEIGHT - 28, 10);
    status.height = 30;
    addChild(spectrumShape);
    addChild(meterShape);
    addChild(driftShape);
    addChild(pulseShape);
    addChild(header);
    addChild(status);
    spectrumShape.y = 14 + GAP;
    meterShape.y = spectrumShape.y + SPECTRUM_HEIGHT + GAP;
    driftShape.y = meterShape.y + METER_HEIGHT + GAP;
    pulseShape.y = driftShape.y;
    calibrator.tolerance = 5;
    calibrator.onCalibrated = _ -> pulse = 1;
    alpha = 0;
  }

  function makeText(y:Float, size:Int):TextField
  {
    final field:TextField = new TextField();
    field.y = y;
    field.width = graphWidth;
    field.height = 16;
    field.selectable = false;
    field.mouseEnabled = false;
    field.multiline = true;
    field.defaultTextFormat = new TextFormat('Monsterrat', size, color);
    return field;
  }

  override function __enterFrame(deltaTime:Float):Void
  {
    super.__enterFrame(deltaTime);
    if (!visible || stage == null) return;
    final elapsed:Float = Math.min(0.1, deltaTime / 1000);
    phase += elapsed;
    intro = Math.min(1, intro + elapsed * 3);
    alpha = 1 - Math.pow(1 - intro, 3);
    sampleDrift();
    updateSpectrum(elapsed);
    updateMeter(elapsed);
    updateDrift(elapsed);
    textTimer -= elapsed;
    if (textTimer <= 0)
    {
      textTimer = 0.25;
      updateTexts();
    }
  }

  function sampleDrift():Void
  {
    final music:Null<flixel.sound.FlxSound> = FlxG.sound.music;
    if (music == null || !music.playing) return;
    if (music != lastMusic || music.time < lastMusicTime - 500)
    {
      calibrator.reset();
      lastMusic = music;
    }
    lastMusicTime = music.time;
    final conductor = Conductor.instance;
    calibrator.add((conductor.songPosition - conductor.combinedOffset) - music.time);
  }

  function updateSpectrum(elapsed:Float):Void
  {
    if (MiniAudio.ready) raw = MiniAudio.spectrum(BANDS, 40, 16000, raw);
    final g = spectrumShape.graphics;
    g.clear();
    g.beginFill(0xFFFFFF, 0.06);
    g.drawRect(0, 0, graphWidth, SPECTRUM_HEIGHT);
    g.endFill();
    final slot:Float = graphWidth / BANDS;
    final factor:Float = 1 - Math.exp(-elapsed / 0.06);
    for (i in 0...BANDS)
    {
      var target:Float = i < raw.length ? raw[i] : 0;
      target = Math.isNaN(target) ? 0 : Math.max(0, Math.min(1, Math.sqrt(target)));
      bars[i] += (target - bars[i]) * (target > bars[i] ? Math.min(1, factor * 3) : factor);
      caps[i] = Math.max(bars[i], caps[i] - elapsed * 0.6);
      final grow:Float = Math.max(0, Math.min(1, intro * 1.4 - i / BANDS * 0.4));
      final h:Float = Math.max(1, bars[i] * SPECTRUM_HEIGHT * grow);
      final mix:Float = i / (BANDS - 1);
      g.beginFill(blend(ACCENT, 0xBB6BD9, mix), 0.85);
      g.drawRect(i * slot + 1, SPECTRUM_HEIGHT - h, slot - 2, h);
      g.endFill();
      g.beginFill(0xFFFFFF, 0.8);
      g.drawRect(i * slot + 1, SPECTRUM_HEIGHT - caps[i] * SPECTRUM_HEIGHT * grow - 1, slot - 2, 1);
      g.endFill();
    }
  }

  function updateMeter(elapsed:Float):Void
  {
    meter.update(MiniAudio.ready ? MiniAudio.peak : 0, elapsed);
    final g = meterShape.graphics;
    g.clear();
    g.beginFill(0xFFFFFF, 0.08);
    g.drawRect(0, 0, graphWidth, METER_HEIGHT);
    g.endFill();
    final level:Float = meter.normalized * graphWidth * intro;
    final tint:Int = meter.clipped ? BAD : (meter.levelDb > -6 ? WARN : GOOD);
    g.beginFill(tint, 0.9);
    g.drawRect(0, 0, level, METER_HEIGHT);
    g.endFill();
    g.beginFill(0xFFFFFF, 0.9);
    g.drawRect(Math.min(graphWidth - 2, meter.normalizedPeak * graphWidth * intro), 0, 2, METER_HEIGHT);
    g.endFill();
  }

  function updateDrift(elapsed:Float):Void
  {
    final history:Array<Float> = calibrator.history();
    var wanted:Float = 20;
    for (value in history)
      wanted = Math.max(wanted, Math.abs(value) * 1.25);
    final ease:Float = 1 - Math.exp(-elapsed / 0.35);
    range += (Math.min(400, wanted) - range) * ease;
    shownOffset += (calibrator.offset - shownOffset) * ease;
    shownConfidence += (calibrator.confidence - shownConfidence) * ease;
    final g = driftShape.graphics;
    g.clear();
    g.beginFill(0xFFFFFF, 0.06);
    g.drawRect(0, 0, graphWidth, DRIFT_HEIGHT);
    g.endFill();
    final mid:Float = DRIFT_HEIGHT / 2;
    final toY = (value:Float) -> mid - Math.max(-1, Math.min(1, value / range)) * mid;
    final band:Float = Math.abs(toY(calibrator.tolerance) - mid);
    g.beginFill(GOOD, 0.12);
    g.drawRect(0, mid - band, graphWidth, band * 2);
    g.endFill();
    g.lineStyle(1, 0xFFFFFF, 0.25);
    g.moveTo(0, mid);
    g.lineTo(graphWidth, mid);
    final tint:Int = stateColor();
    if (history.length > 1)
    {
      final step:Float = graphWidth / (calibrator.capacity - 1);
      final start:Float = graphWidth - (history.length - 1) * step;
      final shown:Int = Std.int(Math.max(2, history.length * intro));
      g.lineStyle(1.5, tint, 0.95);
      for (i in 0...shown)
      {
        final px:Float = start + i * step;
        final py:Float = toY(history[i]);
        if (i == 0) g.moveTo(px, py);
        else
          g.lineTo(px, py);
      }
      final offsetY:Float = toY(shownOffset);
      g.lineStyle(1, tint, 0.5 + 0.3 * Math.sin(phase * 4));
      var dash:Float = (phase * 30) % 8;
      while (dash < graphWidth)
      {
        g.moveTo(dash, offsetY);
        g.lineTo(Math.min(graphWidth, dash + 4), offsetY);
        dash += 8;
      }
      g.lineStyle();
      g.beginFill(tint, 1);
      g.drawCircle(graphWidth - 2, toY(calibrator.last), 2.5 + Math.sin(phase * 8) * 0.5);
      g.endFill();
    }
    g.lineStyle();
    g.beginFill(tint, 0.9);
    g.drawRect(0, DRIFT_HEIGHT - 2, graphWidth * shownConfidence, 2);
    g.endFill();
    final p = pulseShape.graphics;
    p.clear();
    if (pulse > 0)
    {
      pulse = Math.max(0, pulse - elapsed * 1.5);
      p.lineStyle(2, GOOD, pulse);
      final grow:Float = (1 - pulse) * 6;
      p.drawRect(-grow, -grow, graphWidth + grow * 2, DRIFT_HEIGHT + grow * 2);
    }
  }

  function stateColor():Int
  {
    if (calibrator.count == 0) return 0x9E9E9E;
    if (calibrator.calibrated) return GOOD;
    return calibrator.jitter > calibrator.tolerance * 4 ? BAD : WARN;
  }

  function updateTexts():Void
  {
    var device:String = MiniAudio.ready ? MiniAudio.device : 'default output';
    if (device.length > 22) device = device.substr(0, 19) + '...';
    header.text = MiniAudio.ready ? '$device | ${MiniAudio.sampleRate()} Hz | ${Math.round(MiniAudio.latency)} ms' : device;
    final conductor = Conductor.instance;
    final music = FlxG.sound.music;
    final state:String = if (music == null || !music.playing) 'NO MUSIC' else if (calibrator.calibrated)
      'CALIBRATED ${sign(calibrator.offset)} ms ±${Math.round(calibrator.jitter)}'
    else
      'CALIBRATING ${Math.round(calibrator.confidence * 100)}% | jitter ${Math.round(calibrator.jitter)} ms';
    final probe:String = funkin.ui.debug.FunkinDebugDisplay.lastProbe ?? '-';
    status.text = '$state | ${meter.clipped ? 'CLIP' : '${Math.round(Math.max(-60, meter.levelDb))} dB'}\n'
      + 'OUT ${Math.round(funkin.audio.CalibratedAudio.getOutputLatency())} | OFS ${conductor.globalOffset} | AV ${conductor.audioVisualOffset} | MIC $probe';
  }

  static function sign(value:Float):String
  {
    final rounded:Int = Math.round(value);
    return rounded >= 0 ? '+$rounded' : '$rounded';
  }

  static function blend(a:Int, b:Int, t:Float):Int
  {
    final r:Int = Std.int(((a >> 16) & 0xFF) + ((((b >> 16) & 0xFF) - ((a >> 16) & 0xFF)) * t));
    final gr:Int = Std.int(((a >> 8) & 0xFF) + ((((b >> 8) & 0xFF) - ((a >> 8) & 0xFF)) * t));
    final bl:Int = Std.int((a & 0xFF) + (((b & 0xFF) - (a & 0xFF)) * t));
    return (r << 16) | (gr << 8) | bl;
  }

  public function restart():Void
  {
    intro = 0;
    alpha = 0;
  }
}
#end
