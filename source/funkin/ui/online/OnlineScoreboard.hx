package funkin.ui.online;

#if sys
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.ui.freeplay.FreeplayScore;
import funkin.ui.freeplay.FreeplayStyle;
import funkin.ui.text.AtlasText.AtlasFont;

class OnlineScoreboard extends FlxSpriteGroup
{
  static inline final DIGITS:Int = 7;

  final title:OnlineAtlasText;

  final number:FreeplayScore;

  final pingLabel:FlxText;

  final ping:FlxText;

  var target:Float = 0;

  var current:Float = 0;

  public function new(right:Float, ?style:FreeplayStyle)
  {
    super();
    title = new OnlineAtlasText(right - 412, 68, '', AtlasFont.BOLD, 0.62, 292);
    title.tint = 0xFFFFB347;
    add(title);
    number = new FreeplayScore(right - 353, 60, DIGITS, 0, style);
    add(number);
    add(OnlineShapes.box(right - 115, 65, 103, 50, FlxColor.BLACK));
    pingLabel = OnlineShapes.text(right - 115, 68, 103, 15, CENTER);
    pingLabel.text = 'PING';
    add(pingLabel);
    ping = OnlineShapes.text(right - 115, 84, 103, 26, CENTER);
    add(ping);
  }

  public function show(label:String, value:Float, latency:Int):Void
  {
    title.text = label;
    target = Math.max(0, value);
    ping.text = latency < 0 ? '--' : Std.string(Math.min(latency, 9999));
    ping.color = latency < 0 ? 0xFF7A7A86 : (latency < 90 ? OnlineState.GOOD : (latency < 200 ? OnlineState.WARN : OnlineState.BAD));
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (current == target) return;
    current = funkin.util.math.MathUtil.smoothLerpPrecision(current, target, elapsed, 0.3);
    if (Math.abs(current - target) < 0.6) current = target;
    number.updateScore(Std.int(current));
  }
}
#end
