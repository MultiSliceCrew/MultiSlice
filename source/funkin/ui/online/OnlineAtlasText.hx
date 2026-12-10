package funkin.ui.online;

import flixel.util.FlxColor;
import funkin.ui.AtlasText;
import funkin.ui.AtlasText.AtlasChar;
import funkin.ui.AtlasText.AtlasFont;

using StringTools;

class OnlineAtlasText extends AtlasText
{
  public var textScale(default, set):Float = 1;

  public var tint(default, set):FlxColor = FlxColor.WHITE;

  public var maxWidth(default, set):Float = 0;

  public var fullText(default, null):String = '';

  final dark:Bool;

  var applied:Float = 1;

  public function new(x:Float, y:Float, text:String, font:AtlasFont, scale:Float = 1, maxWidth:Float = 0)
  {
    dark = font == AtlasFont.DEFAULT;
    super(x, y, '', font);
    scrollFactor.set();
    @:bypassAccessor this.textScale = scale;
    @:bypassAccessor this.maxWidth = maxWidth;
    this.text = text;
  }

  override function set_text(value:String):String
  {
    value ??= '';
    if (value == fullText && group != null && group.countLiving() > 0) return text;
    fullText = value;
    unscale();
    super.set_text(value);
    if (maxWidth > 0 && textScale > 0)
    {
      var cut:String = value;
      while (cut.length > 1 && width * textScale > maxWidth)
      {
        cut = cut.substr(0, cut.length - 1).rtrim();
        super.set_text(cut + '..');
      }
    }
    restyle();
    return text;
  }

  function unscale():Void
  {
    if (applied == 1) return;
    for (member in group.members)
    {
      if (member == null || !member.exists) continue;
      member.x = x + (member.x - x) / applied;
      member.y = y + (member.y - y) / applied;
      member.scale.set(1, 1);
      member.updateHitbox();
    }
    applied = 1;
  }

  function restyle():Void
  {
    for (member in group.members)
    {
      if (member == null || !member.exists) continue;
      if (textScale != 1)
      {
        member.x = x + (member.x - x) * textScale;
        member.y = y + (member.y - y) * textScale;
        member.scale.set(textScale, textScale);
        member.updateHitbox();
      }
      paint(member);
    }
    applied = textScale;
  }

  function paint(member:AtlasChar):Void
  {
    if (dark) member.setColorTransform(0, 0, 0, member.alpha, tint.red, tint.green, tint.blue, 0);
    else
      member.color = tint;
  }

  function set_textScale(value:Float):Float
  {
    if (value <= 0 || value == textScale) return textScale;
    unscale();
    textScale = value;
    final current:String = fullText;
    fullText = '';
    this.text = current;
    return textScale;
  }

  function set_tint(value:FlxColor):FlxColor
  {
    tint = value;
    for (member in group.members)
      if (member != null && member.exists) paint(member);
    return tint;
  }

  function set_maxWidth(value:Float):Float
  {
    if (value == maxWidth) return maxWidth;
    maxWidth = value;
    final current:String = fullText;
    fullText = '';
    this.text = current;
    return maxWidth;
  }
}
