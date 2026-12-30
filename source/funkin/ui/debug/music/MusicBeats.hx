package funkin.ui.debug.music;

#if FEATURE_MINIAUDIO
import miniaudio.MiniAudioTempo;
#end

typedef BeatFit =
{
  var bpm:Float;
  var first:Float;
  var used:Int;
}

class MusicBeats
{
  static inline final MIN_GAP:Float = 70;

  static inline final STRENGTH_WINDOW:Int = 200;

  static inline final BLOCK:Int = 150;

  static final RATIOS:Array<Float> = [1, 0.5, 2 / 3, 0.75, 4 / 3, 1.5, 2];

  public var hits(default, null):Array<Float> = [];

  public var strengths(default, null):Array<Float> = [];

  public function new() {}

  public function clear():Void
  {
    hits = [];
    strengths = [];
  }

  public function read(lows:Array<Float>, highs:Array<Float>, length:Float):Void
  {
    clear();
    #if FEATURE_MINIAUDIO
    final count:Int = Std.int(Math.min(lows.length, highs.length));
    if (count < 16 || length <= 0) return;
    final step:Float = length / count;
    final curve:Array<Float> = MiniAudioTempo.onsetCurve(lows, highs, count, step);
    final loudest:Array<Float> = [for (_ in 0...Std.int(count / BLOCK) + 1) 0.0];
    for (i in 0...count)
    {
      final block:Int = Std.int(i / BLOCK);
      if (curve[i] > loudest[block]) loudest[block] = curve[i];
    }
    var sum:Float = 0;
    for (i in 0...count)
    {
      sum += curve[i];
      if (i >= STRENGTH_WINDOW) sum -= curve[i - STRENGTH_WINDOW];
      if (i < 1 || i >= count - 1) continue;
      final value:Float = curve[i];
      if (value < curve[i - 1] || value <= curve[i + 1]) continue;
      if (value < 0.3 || value < sum / Math.min(i + 1, STRENGTH_WINDOW) * 2.5) continue;
      final block:Int = Std.int(i / BLOCK);
      var near:Float = loudest[block];
      if (block > 0) near = Math.max(near, loudest[block - 1]);
      if (block + 1 < loudest.length) near = Math.max(near, loudest[block + 1]);
      if (value < near * 0.3) continue;
      final time:Float = i * step;
      final last:Int = hits.length - 1;
      if (last >= 0 && time - hits[last] < MIN_GAP)
      {
        if (value > strengths[last] * 1.6)
        {
          hits[last] = time;
          strengths[last] = value;
        }
        continue;
      }
      hits.push(time);
      strengths.push(value);
    }
    #end
  }

  public function indexAfter(time:Float):Int
  {
    var low:Int = 0;
    var high:Int = hits.length;
    while (low < high)
    {
      final middle:Int = (low + high) >> 1;
      if (hits[middle] < time) low = middle + 1;
      else
        high = middle;
    }
    return low;
  }

  public function nearest(time:Float, limit:Float):Null<Float>
  {
    final index:Int = indexAfter(time);
    var best:Null<Float> = null;
    var distance:Float = limit;
    for (i in [index - 1, index])
    {
      if (i < 0 || i >= hits.length) continue;
      final away:Float = Math.abs(hits[i] - time);
      if (away > distance) continue;
      distance = away;
      best = hits[i];
    }
    return best;
  }

  function alignment(from:Int, to:Int, origin:Float, period:Float):Float
  {
    var total:Float = 0;
    for (harmonic in [1, 2, 4])
    {
      final turn:Float = Math.PI * 2 * harmonic / period;
      var x:Float = 0;
      var y:Float = 0;
      for (i in from...to)
      {
        final angle:Float = (hits[i] - origin) * turn;
        x += Math.cos(angle) * strengths[i];
        y += Math.sin(angle) * strengths[i];
      }
      total += Math.sqrt(x * x + y * y);
    }
    return total;
  }

  function search(from:Int, to:Int, origin:Float, center:Float, range:Float, step:Float):Float
  {
    var best:Float = center;
    var bestScore:Float = -1;
    final steps:Int = Std.int(Math.max(1, Math.min(400, Math.ceil(range / step))));
    for (i in -steps...steps + 1)
    {
      final period:Float = center + i * range / steps;
      final score:Float = alignment(from, to, origin, period);
      if (score <= bestScore) continue;
      bestScore = score;
      best = period;
    }
    return best;
  }

  static function likely(bpm:Float):Float
  {
    if (bpm < 85) return 0.6;
    if (bpm <= 192) return 1;
    return Math.max(0.2, 0.6 - (bpm - 192) / 100);
  }

  public function detect(start:Float):Null<{bpm:Float, offset:Float, confidence:Float}>
  {
    if (hits.length < 16) return null;
    var total:Float = 0;
    for (strength in strengths) total += strength;
    final beats:Float = (hits[hits.length - 1] - hits[0]) / (60000 / start);
    var best:Float = 0;
    var bestScore:Float = -1;
    var sure:Float = 0;
    for (ratio in RATIOS)
    {
      final bpm:Float = start * ratio;
      if (bpm < 65 || bpm > 240) continue;
      final guess:Float = 60000 / bpm;
      final step:Float = guess / Math.max(8, beats * ratio) / 10;
      final period:Float = search(0, hits.length, 0, guess, guess * 0.006, step);
      final score:Float = alignment(0, hits.length, 0, period) / total;
      if (score * likely(60000 / period) <= bestScore) continue;
      bestScore = score * likely(60000 / period);
      sure = score;
      best = search(0, hits.length, 0, period, step, step / 12);
    }
    if (best <= 0) return null;

    var x:Float = 0;
    var y:Float = 0;
    final turn:Float = Math.PI * 8 / best;
    for (i => time in hits)
    {
      x += Math.cos(time * turn) * strengths[i];
      y += Math.sin(time * turn) * strengths[i];
    }
    final quarter:Float = Math.atan2(y, x) / turn;
    var offset:Float = 0;
    var loudest:Float = -1;
    for (i in 0...4)
    {
      final phase:Float = quarter + best / 4 * i;
      var sum:Float = 0;
      for (j => time in hits)
      {
        final beat:Float = (time - phase) / best;
        if (Math.abs(beat - Math.round(beat)) * best < 25) sum += strengths[j];
      }
      if (Math.abs(phase - Math.round(phase / best) * best) < 30) sum *= 1.7;
      if (sum <= loudest) continue;
      loudest = sum;
      offset = phase;
    }
    final fitted:Null<BeatFit> = fit(0, hits[hits.length - 1], offset, 60000 / best);
    var bpm:Float = 60000 / best;
    if (fitted != null)
    {
      bpm = fitted.bpm;
      offset = fitted.first;
    }
    final beat:Float = 60000 / bpm;
    offset -= Math.floor(offset / beat) * beat;
    if (beat - offset < 12 || offset < 4) offset = 0;
    return {bpm: neat(bpm), offset: offset, confidence: Math.max(0, Math.min(1, sure * 1.3))};
  }

  public static function neat(bpm:Float):Float
  {
    final half:Float = Math.round(bpm * 2) / 2;
    return Math.abs(half - bpm) < 0.04 ? half : Math.round(bpm * 1000) / 1000;
  }

  public function fit(from:Float, to:Float, first:Float, bpm:Float):Null<BeatFit>
  {
    final start:Int = indexAfter(from);
    final end:Int = indexAfter(to);
    if (end - start < 12) return null;
    final guess:Float = 60000 / bpm;
    final beats:Float = (hits[end - 1] - hits[start]) / guess;
    if (beats < 8) return null;
    final step:Float = guess / beats / 10;
    var period:Float = search(start, end, first, guess, guess * 0.012, step);
    period = search(start, end, first, period, step, step / 12);

    var origin:Float = first;
    var used:Int = 0;
    for (limit in [0.125, 0.06])
    {
      final away:Array<Float> = [];
      for (i in start...end)
      {
        final beat:Float = Math.round((hits[i] - origin) / period);
        final distance:Float = hits[i] - origin - beat * period;
        if (Math.abs(distance) <= period * limit) away.push(distance);
      }
      used = away.length;
      if (used < 6) return null;
      away.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
      origin += away[Std.int(used / 2)];
    }
    return {bpm: 60000 / period, first: origin, used: used};
  }
}
