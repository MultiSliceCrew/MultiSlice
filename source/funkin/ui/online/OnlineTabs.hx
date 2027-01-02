package funkin.ui.online;

#if sys
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxPoint;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import funkin.assets.Paths;
import funkin.ui.text.AtlasText.AtlasFont;

class OnlineTabs extends FlxSpriteGroup
{
  static inline final WIDTH:Float = 400;

  static inline final MIDDLE:Float = 27;

  static inline final GAP:Float = 17;

  final words:Array<OnlineAtlasText> = [];

  final separators:Array<FlxSprite> = [];

  final left:FlxSprite;

  final right:FlxSprite;

  final caption:FlxText;

  var open:Array<Bool> = [];

  var index:Int = -1;

  public var shown(default, null):Bool = true;

  public function new(x:Float, y:Float, names:Array<String>)
  {
    super();
    left = arrow(-20, true);
    right = arrow(WIDTH + 6, false);
    for (i in 0...names.length)
    {
      final word:OnlineAtlasText = new OnlineAtlasText(0, 0, names[i], AtlasFont.BOLD, 0.4);
      words.push(word);
      add(word);
      if (i == 0) continue;
      final separator:FlxSprite = new FlxSprite().loadGraphic(Paths.image('ui/freeplay/interface/separator').toFlxGraphicAsset());
      separator.setGraphicSize(12);
      separator.updateHitbox();
      separators.push(separator);
      add(separator);
    }
    caption = new FlxText(0, 0, 0, '', 34);
    caption.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), 34, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
    caption.borderSize = 3;
    caption.visible = false;
    add(caption);
    this.x = x;
    this.y = y;
  }

  function arrow(x:Float, flip:Bool):FlxSprite
  {
    final sprite:FlxSprite = new FlxSprite(x, 15).loadGraphic(Paths.image('ui/freeplay/interface/mini-arrow').toFlxGraphicAsset());
    sprite.flipX = flip;
    add(sprite);
    return sprite;
  }

  public function select(next:Int, available:Array<Bool>):Void
  {
    final direction:Int = index < 0 || next == index ? 0 : (next > index ? 1 : -1);
    final changed:Bool = next != index;
    index = next;
    open = available;
    for (i in 0...words.length)
    {
      if (changed) words[i].textScale = i == index ? 0.5 : 0.36;
      words[i].tint = i == index ? FlxColor.WHITE : (available[i] ? 0xFFB0B0B8 : 0xFF5C5C66);
    }
    if (changed) layout();
    if (direction != 0) bump(direction);
  }

  function layout():Void
  {
    var total:Float = GAP * 2 * (words.length - 1);
    for (word in words) total += word.width;
    final ratio:Float = total > WIDTH - 24 ? (WIDTH - 24) / total : 1;
    if (ratio < 1)
    {
      for (word in words) word.textScale *= ratio;
      total *= ratio;
    }
    var at:Float = x + (WIDTH - total) / 2;
    for (i in 0...words.length)
    {
      if (i > 0)
      {
        final separator:FlxSprite = separators[i - 1];
        separator.x = at + GAP * ratio - separator.width / 2;
        separator.y = y + MIDDLE - separator.height / 2;
        at += GAP * 2 * ratio;
      }
      words[i].x = at;
      words[i].y = y + MIDDLE - words[i].height / 2;
      at += words[i].width;
    }
  }

  function bump(direction:Int):Void
  {
    final arrow:FlxSprite = direction < 0 ? left : right;
    arrow.offset.x = -4 * direction;
    for (word in words) word.x -= 8 * direction;
    new FlxTimer().start(2 / 24, _ ->
    {
      if (arrow.offset == null) return;
      arrow.offset.x = 0;
      layout();
    });
  }

  public function setCaption(text:Null<String>):Void
  {
    shown = text == null;
    for (word in words) word.visible = shown;
    for (separator in separators) separator.visible = shown;
    left.visible = right.visible = shown;
    caption.visible = !shown;
    if (text == null) return;
    if (caption.text != text) caption.text = text;
    caption.x = x + (WIDTH - caption.width) / 2;
    caption.y = y + MIDDLE - caption.height / 2;
  }

  public function tabAt(point:FlxPoint):Int
  {
    if (!shown || point.y < y - 8 || point.y > y + 58) return -1;
    for (i in 0...words.length)
    {
      if (open[i] && point.x >= words[i].x - GAP && point.x <= words[i].x + words[i].width + GAP) return i;
    }
    return -1;
  }
}
#end
