package funkin.play.stage;

#if FEATURE_FOXLITE
import flixel.FlxBasic;
import flixel.FlxSprite;
import flixel.addons.display.FlxCaptureSprite;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;
import flixel.math.FlxPoint;
import foxlite.sprite.FoxBillboard;
import foxlite.sprite.FoxSprite;
import funkin.graphics.FunkinBackdrop;
import funkin.graphics.FunkinGroup;
import funkin.graphics.FunkinSkewedSprite;
import funkin.graphics.FunkinSliceSprite;
import funkin.graphics.FunkinSprite;
import funkin.graphics.FunkinTiledSprite;

/**
 * A sprite of the stage in 3D. The editors move the whole stage with a camera point of their own, which must not move it here.
 */
class StageSprite3D extends FoxSprite
{
  static final held:Array<FlxBasic> = [];

  static final points:Array<FlxPoint> = [];

  public function new(target:FlxSprite, pixelSize:Float)
  {
    super(target, FoxBillboard.NONE, pixelSize);
  }

  override public function refresh():Void
  {
    withoutPoint(target, refreshNow);
  }

  function refreshNow():Void
  {
    super.refresh();
  }

  /**
   * Copies a sprite that uses a shader, from where it is on the stage.
   */
  public static function capture(sprite:FlxCaptureSprite):Void
  {
    withoutPoint(sprite.target, () -> sprite.capture());
  }

  static function withoutPoint(target:Null<FlxBasic>, run:Void->Void):Void
  {
    final from:Int = held.length;
    hold(target);
    try
    {
      run();
    }
    catch (e:haxe.Exception)
    {
      giveBack(from);
      throw e;
    }
    giveBack(from);
  }

  static function hold(item:Null<FlxBasic>):Void
  {
    if (item == null) return;
    final point:Null<FlxPoint> = pointOf(item);
    if (point != null)
    {
      held.push(item);
      points.push(point);
      setPoint(item, null);
    }
    if (Std.isOfType(item, FunkinGroup)) for (member in (cast item : FunkinGroup<FlxSprite>).children) hold(member);
    else if (Std.isOfType(item, FlxTypedSpriteGroup)) for (member in (cast item : FlxTypedSpriteGroup<FlxSprite>).members) hold(member);
  }

  static function giveBack(from:Int):Void
  {
    while (held.length > from) setPoint(held.pop(), points.pop());
  }

  static function pointOf(item:FlxBasic):Null<FlxPoint>
  {
    if (Std.isOfType(item, FunkinSprite)) return (cast item : FunkinSprite).vcamPoint;
    if (Std.isOfType(item, FunkinGroup)) return (cast item : FunkinGroup<FlxSprite>).vcamPoint;
    if (Std.isOfType(item, FunkinTiledSprite)) return (cast item : FunkinTiledSprite).vcamPoint;
    if (Std.isOfType(item, FunkinBackdrop)) return (cast item : FunkinBackdrop).vcamPoint;
    if (Std.isOfType(item, FunkinSkewedSprite)) return (cast item : FunkinSkewedSprite).vcamPoint;
    if (Std.isOfType(item, FunkinSliceSprite)) return (cast item : FunkinSliceSprite).vcamPoint;
    return null;
  }

  static function setPoint(item:FlxBasic, point:Null<FlxPoint>):Void
  {
    if (Std.isOfType(item, FunkinSprite)) (cast item : FunkinSprite).vcamPoint = point;
    else if (Std.isOfType(item, FunkinGroup)) (cast item : FunkinGroup<FlxSprite>).vcamPoint = point;
    else if (Std.isOfType(item, FunkinTiledSprite)) (cast item : FunkinTiledSprite).vcamPoint = point;
    else if (Std.isOfType(item, FunkinBackdrop)) (cast item : FunkinBackdrop).vcamPoint = point;
    else if (Std.isOfType(item, FunkinSkewedSprite)) (cast item : FunkinSkewedSprite).vcamPoint = point;
    else if (Std.isOfType(item, FunkinSliceSprite)) (cast item : FunkinSliceSprite).vcamPoint = point;
  }
}
#end
