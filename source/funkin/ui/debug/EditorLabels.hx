package funkin.ui.debug;

#if FEATURE_HAXEUI
import flixel.FlxObject;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import haxe.ui.backend.flixel.HiResFlxText;

private typedef PlacedLabel =
{
  text:FlxText,
  x:Float,
  y:Float,
  alpha:Float
}

/**
 * Draws short texts over an editor view. Every text is made once and used again wherever it is needed, so moving labels cost
 * almost nothing. What is put stays until `begin` is called, which is meant to happen once per frame.
 */
class EditorLabels extends FlxObject
{
  static inline final MAX_CACHED:Int = 400;

  final cache:Map<String, FlxText> = [];
  final lastUse:Map<String, Int> = [];
  final placed:Array<PlacedLabel> = [];
  var count:Int = 0;
  var cached:Int = 0;
  var stamp:Int = 0;

  public function new()
  {
    super();
    scrollFactor.set();
  }

  public function begin():Void
  {
    count = 0;
    stamp++;
    if (cached > MAX_CACHED) clean();
  }

  /**
   * How wide a text is.
   */
  public function measure(text:String, size:Int = 12):Float
  {
    return get(text, size, FlxColor.WHITE.rgb).width;
  }

  /**
   * Puts a text at a point.
   * @param anchor `0` when the point is its left side, `0.5` for the middle and `1` for the right side.
   */
  public function put(text:String, x:Float, y:Float, color:FlxColor, size:Int = 12, anchor:Float = 0):Void
  {
    if (text.length == 0) return;
    final label:FlxText = get(text, size, color.rgb);
    final left:Float = Math.round(x - label.width * anchor);
    if (count < placed.length)
    {
      final spot:PlacedLabel = placed[count];
      spot.text = label;
      spot.x = left;
      spot.y = y;
      spot.alpha = color.alphaFloat;
    }
    else
      placed.push({text: label, x: left, y: y, alpha: color.alphaFloat});
    count++;
  }

  /**
   * Puts a text cut with dots when it doesn't fit in a width.
   */
  public function putFitted(text:String, x:Float, y:Float, width:Float, color:FlxColor, size:Int = 12):Void
  {
    var shown:String = text;
    while (shown.length > 1 && measure(shown, size) > width)
      shown = shown.substr(0, shown.length - (StringTools.endsWith(shown, '…') ? 2 : 1)) + '…';
    if (measure(shown, size) <= width) put(shown, x, y, color, size);
  }

  function get(text:String, size:Int, rgb:Int):FlxText
  {
    final key:String = '$size|$rgb|$text';
    var label:Null<FlxText> = cache.get(key);
    if (label == null)
    {
      label = new HiResFlxText(0, 0, 0, text, size);
      label.font = Paths.font('ui/fonts/Inconsolata Bold');
      label.color = 0xFF000000 | rgb;
      label.scrollFactor.set();
      cache.set(key, label);
      cached++;
    }
    lastUse.set(key, stamp);
    return label;
  }

  function clean():Void
  {
    for (key in [for (key => use in lastUse) if (stamp - use > 120) key])
    {
      cache.get(key)?.destroy();
      cache.remove(key);
      lastUse.remove(key);
      cached--;
    }
  }

  override public function draw():Void
  {
    for (index in 0...count)
    {
      final spot:PlacedLabel = placed[index];
      final text:FlxText = spot.text;
      text.cameras = cameras;
      text.setPosition(spot.x + x, spot.y + y);
      text.alpha = spot.alpha;
      text.draw();
    }
  }

  override public function destroy():Void
  {
    super.destroy();
    for (text in cache) text.destroy();
    cache.clear();
    lastUse.clear();
    placed.resize(0);
    count = 0;
    cached = 0;
  }
}
#end
