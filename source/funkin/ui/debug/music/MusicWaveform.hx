package funkin.ui.debug.music;

import flixel.FlxSprite;
import flixel.util.FlxColor;
import openfl.geom.Rectangle;

class MusicWaveform extends FlxSprite
{
  public var lows:Array<Float> = [];

  public var highs:Array<Float> = [];

  public var length:Float = 0;

  public var timeOffset:Float = 0;

  public var waveColor:FlxColor;

  public var gain:Float = 1;

  final pixelWidth:Int;

  final pixelHeight:Int;

  final rect:Rectangle = new Rectangle();

  var drawnStart:Float = -1;

  var drawnLength:Float = -1;

  var drawnOffset:Float = 0;

  var drawnGain:Float = -1;

  var drawnData:Null<Array<Float>> = null;

  public function new(x:Float, y:Float, width:Int, height:Int, color:FlxColor)
  {
    super(x, y);
    pixelWidth = width < 1 ? 1 : width;
    pixelHeight = height < 2 ? 2 : height;
    waveColor = color;
    makeGraphic(pixelWidth, pixelHeight, FlxColor.TRANSPARENT, true);
  }

  public function setData(lows:Array<Float>, highs:Array<Float>, length:Float):Void
  {
    this.lows = lows;
    this.highs = highs;
    this.length = length;
    drawnData = null;
  }

  public function render(viewStart:Float, viewLength:Float):Void
  {
    if (drawnData == highs && drawnStart == viewStart && drawnLength == viewLength && drawnOffset == timeOffset && drawnGain == gain) return;
    drawnData = highs;
    drawnStart = viewStart;
    drawnLength = viewLength;
    drawnOffset = timeOffset;
    drawnGain = gain;

    final bitmap = pixels;
    bitmap.lock();
    rect.setTo(0, 0, pixelWidth, pixelHeight);
    bitmap.fillRect(rect, FlxColor.TRANSPARENT);
    final middle:Float = pixelHeight / 2;
    rect.setTo(0, Math.floor(middle), pixelWidth, 1);
    bitmap.fillRect(rect, FlxColor.fromRGBFloat(waveColor.redFloat, waveColor.greenFloat, waveColor.blueFloat, 0.25));

    final count:Int = Std.int(Math.min(lows.length, highs.length));
    if (count > 0 && length > 0 && viewLength > 0)
    {
      final perPixel:Float = viewLength / pixelWidth;
      final perPoint:Float = length / count;
      final bright:FlxColor = waveColor;
      final dim:FlxColor = FlxColor.fromRGBFloat(waveColor.redFloat * 0.55, waveColor.greenFloat * 0.55, waveColor.blueFloat * 0.55, 1);
      for (column in 0...pixelWidth)
      {
        final start:Float = viewStart + column * perPixel - timeOffset;
        final end:Float = start + perPixel;
        if (end < 0 || start > length) continue;
        var first:Int = Std.int(Math.max(0, Math.floor(start / perPoint)));
        var last:Int = Std.int(Math.min(count - 1, Math.ceil(end / perPoint)));
        if (last < first) last = first;
        var low:Float = 0;
        var high:Float = 0;
        var energy:Float = 0;
        for (i in first...last + 1)
        {
          final a:Float = lows[i];
          final b:Float = highs[i];
          if (a < low) low = a;
          if (b > high) high = b;
          energy += b - a;
        }
        energy /= (last - first + 1) * 2;
        low = Math.max(-1, low * gain);
        high = Math.min(1, high * gain);
        final top:Float = middle - high * middle;
        final bottom:Float = middle - low * middle;
        rect.setTo(column, Math.floor(top), 1, Math.max(1, Math.ceil(bottom - top)));
        bitmap.fillRect(rect, dim);
        final core:Float = Math.min(1, energy * gain) * middle;
        rect.setTo(column, Math.floor(middle - core), 1, Math.max(1, Math.ceil(core * 2)));
        bitmap.fillRect(rect, bright);
      }
    }
    bitmap.unlock();
    dirty = true;
  }
}
