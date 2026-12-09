package funkin.modding.codename;

import flixel.math.FlxPoint;
import funkin.ui.AtlasText;

class CodenameAlphabet extends AtlasText
{
  public var isMenuItem:Bool = false;

  public var targetY:Float = 0;

  public var itemHeight:Float = 120;

  public var itemSlide:Float = 20;

  public var menuOffset:FlxPoint = FlxPoint.get();

  public var bold(default, null):Bool;

  public function new(x:Float = 0, y:Float = 0, text:String = '', ?font:Dynamic)
  {
    bold = font == null || font == true || font == 'bold';
    super(x, y, text, bold ? AtlasFont.BOLD : AtlasFont.DEFAULT);
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (!isMenuItem) return;
    final scaledY:Float = targetY * 1.3;
    y = CodenameCoolUtil.fpsLerp(y, (scaledY * itemHeight) + (FlxG.height - height) * 0.5 + menuOffset.y, 0.16);
    x = CodenameCoolUtil.fpsLerp(x, (targetY * itemSlide) + 90 + menuOffset.x, 0.16);
  }

  override public function destroy():Void
  {
    menuOffset.put();
    super.destroy();
  }
}
