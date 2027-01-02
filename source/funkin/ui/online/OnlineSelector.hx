package funkin.ui.online;

#if sys
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxPoint;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import funkin.assets.Paths;
import funkin.graphics.shaders.PureColor;
import funkin.ui.freeplay.FreeplayStyle;
import funkin.ui.freeplay.components.DifficultySprite;
import funkin.ui.text.AtlasText.AtlasFont;

class OnlineSelector extends FlxSpriteGroup
{
  static inline final CENTER:Float = 195;

  static inline final MIDDLE:Float = 116;

  static inline final WORD_WIDTH:Float = 232;

  static inline final DOTS_Y:Float = 170;

  static inline final DOT_SPACING:Float = 30;

  static inline final MAX_DOTS:Int = 8;

  final left:FlxSprite;

  final right:FlxSprite;

  final word:OnlineAtlasText;

  final white:PureColor = new PureColor(FlxColor.WHITE);

  final dots:Array<FlxSprite> = [];

  final difficulties:Map<String, DifficultySprite> = [];

  var shown:Null<DifficultySprite> = null;

  var current:String = '';

  public var enabled(default, null):Bool = false;

  public function new(x:Float, ?style:FreeplayStyle)
  {
    super();
    white.colorSet = true;
    left = arrow(20, false, style);
    right = arrow(325, true, style);
    word = new OnlineAtlasText(0, 0, '', AtlasFont.BOLD, 1);
    add(word);
    this.x = x;
  }

  function arrow(x:Float, flip:Bool, style:Null<FreeplayStyle>):FlxSprite
  {
    final sprite:FlxSprite = new FlxSprite(x, 70);
    sprite.frames = Paths.getSparrowAtlas(style?.getSelectorAssetKey() ?? 'ui/freeplay/interface/difficulty-selector');
    sprite.animation.addByPrefix('shine', 'arrow pointer loop', 24);
    sprite.animation.play('shine');
    sprite.flipX = flip;
    sprite.visible = false;
    add(sprite);
    return sprite;
  }

  public function showWord(text:String, color:FlxColor):Void
  {
    if (shown != null) shown.visible = false;
    shown = null;
    word.visible = true;
    word.tint = color;
    if (current == text) return;
    current = text;
    word.textScale = 1;
    word.text = text;
    final ratio:Float = word.width > WORD_WIDTH ? WORD_WIDTH / word.width : 1;
    if (ratio < 1) word.textScale = ratio;
    word.x = x + CENTER - word.width / 2;
    word.y = y + MIDDLE - word.height / 2;
  }

  public function showDifficulty(id:String):Void
  {
    if (shown != null && shown.difficultyId == id) return;
    word.visible = false;
    current = '';
    if (shown != null) shown.visible = false;
    var sprite:Null<DifficultySprite> = difficulties.get(id);
    if (sprite == null)
    {
      sprite = new DifficultySprite(id);
      difficulties.set(id, sprite);
      add(sprite);
    }
    sprite.visible = true;
    final ratio:Float = sprite.width > WORD_WIDTH ? WORD_WIDTH / sprite.width : 1;
    if (ratio < 1)
    {
      sprite.scale.scale(ratio);
      sprite.updateHitbox();
    }
    sprite.x = x + CENTER - sprite.width / 2;
    sprite.y = y + MIDDLE - sprite.height / 2;
    shown = sprite;
  }

  public function setChoices(count:Int, index:Int, arrows:Bool):Void
  {
    enabled = arrows && count > 1;
    left.visible = right.visible = enabled;
    final visibleDots:Int = count > 1 ? Std.int(Math.min(count, MAX_DOTS)) : 0;
    while (dots.length < visibleDots)
    {
      final dot:FlxSprite = new FlxSprite().loadGraphic(Paths.image('ui/freeplay/interface/separator').toFlxGraphicAsset());
      dots.push(dot);
      add(dot);
    }
    for (i in 0...dots.length)
    {
      final dot:FlxSprite = dots[i];
      dot.visible = i < visibleDots;
      if (!dot.visible) continue;
      dot.x = x + CENTER - (visibleDots - 1) * DOT_SPACING / 2 + i * DOT_SPACING - dot.width / 2;
      dot.y = y + DOTS_Y;
      dot.color = i == index % MAX_DOTS ? 0xFFFAFAFA : 0xFF484848;
    }
  }

  public function press(direction:Int):Void
  {
    final sprite:FlxSprite = direction < 0 ? left : right;
    sprite.offset.y = -5;
    sprite.scale.set(0.5, 0.5);
    sprite.shader = white;
    new FlxTimer().start(2 / 24, _ ->
    {
      if (sprite.scale == null) return;
      sprite.scale.set(1, 1);
      sprite.offset.y = 0;
      sprite.shader = null;
    });
  }

  public function arrowAt(point:FlxPoint):Int
  {
    if (!enabled || point.y < y + 64 || point.y > y + 164) return 0;
    final atX:Float = point.x - x;
    if (atX >= 0 && atX < 100) return -1;
    if (atX >= 310 && atX < 400) return 1;
    return 0;
  }
}
#end
