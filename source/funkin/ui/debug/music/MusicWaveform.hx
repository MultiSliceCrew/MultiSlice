package funkin.ui.debug.music;

import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.util.FlxColor;
import openfl.display.BitmapData;
import openfl.geom.Rectangle;

private class WaveTile extends FlxSprite
{
  public var index:Int = -1;

  public var paintedStamp:Int = -1;

  public var used:Bool = false;
}

class MusicWaveform extends FlxTypedGroup<FlxSprite>
{
  static inline final TILE:Int = 512;

  static inline final MAX_TILES_PER_FRAME:Int = 4;

  public var x:Float = 0;

  public var y:Float = 0;

  public var height(default, set):Int = 100;

  public var timeOffset:Float = 0;

  public var waveColor:FlxColor;

  public var gain(default, set):Float = 1;

  public var alpha:Float = 1;

  var lows:Array<Float> = [];

  var highs:Array<Float> = [];

  var duration:Float = 0;

  var perPixel:Float = 0;

  var stamp:Int = 0;

  final tiles:Array<WaveTile> = [];

  final rect:Rectangle = new Rectangle();

  public function new(color:FlxColor)
  {
    super();
    waveColor = color;
  }

  public function setData(lows:Array<Float>, highs:Array<Float>, duration:Float):Void
  {
    this.lows = lows;
    this.highs = highs;
    this.duration = duration;
    stamp++;
  }

  function set_height(value:Int):Int
  {
    final tall:Int = value < 4 ? 4 : value;
    if (tall == height) return tall;
    height = tall;
    stamp++;
    for (tile in tiles)
    {
      remove(tile, true);
      tile.destroy();
    }
    tiles.resize(0);
    return tall;
  }

  function set_gain(value:Float):Float
  {
    if (value != gain) stamp++;
    return gain = value;
  }

  function take(index:Int):WaveTile
  {
    var free:Null<WaveTile> = null;
    for (tile in tiles)
    {
      if (tile.index == index) return tile;
      if (!tile.used && free == null) free = tile;
    }
    if (free != null) return free;
    final made:WaveTile = new WaveTile();
    made.makeGraphic(TILE, height, FlxColor.TRANSPARENT, true);
    made.scrollFactor.set();
    made.antialiasing = false;
    made.active = false;
    tiles.push(made);
    add(made);
    return made;
  }

  public function render(viewStart:Float, millisecondsPerPixel:Float, width:Float):Void
  {
    if (perPixel != millisecondsPerPixel)
    {
      perPixel = millisecondsPerPixel;
      stamp++;
    }
    if (duration <= 0 || perPixel <= 0 || !visible)
    {
      for (tile in tiles) tile.visible = false;
      return;
    }
    final left:Float = viewStart - timeOffset;
    final size:Float = TILE * perPixel;
    final first:Int = Std.int(Math.max(0, Math.floor(left / size)));
    final last:Int = Std.int(Math.min(Math.floor(duration / size), Math.floor((left + width * perPixel) / size)));
    for (tile in tiles)
      tile.used = tile.index >= first && tile.index <= last;
    var painted:Int = 0;
    for (index in first...last + 1)
    {
      final tile:WaveTile = take(index);
      tile.used = true;
      if (tile.index != index || tile.paintedStamp != stamp)
      {
        if (painted >= MAX_TILES_PER_FRAME && tile.index == index) continue;
        tile.index = index;
        tile.paintedStamp = stamp;
        paint(tile.pixels, index * size);
        tile.dirty = true;
        painted++;
      }
      tile.setPosition(x + Math.round((index * size - left) / perPixel), y);
    }
    for (tile in tiles)
    {
      tile.visible = tile.used;
      tile.alpha = alpha;
      if (!tile.used) tile.index = -1;
    }
  }

  function paint(bitmap:BitmapData, from:Float):Void
  {
    bitmap.lock();
    rect.setTo(0, 0, TILE, height);
    bitmap.fillRect(rect, FlxColor.TRANSPARENT);
    final middle:Float = height / 2;
    final count:Int = Std.int(Math.min(lows.length, highs.length));
    if (count > 0)
    {
      final perPoint:Float = duration / count;
      final bright:FlxColor = waveColor;
      final dim:FlxColor = FlxColor.fromRGBFloat(waveColor.redFloat * 0.55, waveColor.greenFloat * 0.55, waveColor.blueFloat * 0.55, 1);
      for (column in 0...TILE)
      {
        final start:Float = from + column * perPixel;
        if (start > duration) break;
        final first:Int = Std.int(Math.max(0, Math.floor(start / perPoint)));
        final last:Int = Std.int(Math.max(first, Math.min(count - 1, Math.ceil((start + perPixel) / perPoint))));
        if (first >= count) break;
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
        rect.setTo(column, Math.floor(top), 1, Math.max(1, Math.ceil((high - low) * middle)));
        bitmap.fillRect(rect, dim);
        final core:Float = Math.min(1, energy * gain) * middle;
        rect.setTo(column, Math.floor(middle - core), 1, Math.max(1, Math.ceil(core * 2)));
        bitmap.fillRect(rect, bright);
      }
    }
    bitmap.unlock();
  }

  override public function destroy():Void
  {
    super.destroy();
    tiles.resize(0);
  }
}
