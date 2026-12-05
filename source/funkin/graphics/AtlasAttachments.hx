package funkin.graphics;

import animate.FlxAnimate;
import flixel.FlxG;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.math.FlxPoint;

typedef AtlasAttachment =
{
  var atlas:FlxAnimate;
  var symbol:String;
  var offsetX:Float;
  var offsetY:Float;
  var followAngle:Bool;
  var baseAngle:Float;
}

class AtlasAttachments
{
  static final attachments:Map<FlxObject, AtlasAttachment> = [];
  static var hooked:Bool = false;
  static final point:FlxPoint = new FlxPoint();

  public static function attach(object:FlxObject, atlas:FlxAnimate, symbol:String, offsetX:Float = 0, offsetY:Float = 0, followAngle:Bool = false):Void
  {
    if (object == null || atlas == null) return;
    atlas.trackSymbol(symbol);
    attachments.set(object, {
      atlas: atlas,
      symbol: symbol,
      offsetX: offsetX,
      offsetY: offsetY,
      followAngle: followAngle,
      baseAngle: Std.isOfType(object, FlxSprite) ? cast(object, FlxSprite).angle : 0
    });
    if (!hooked)
    {
      hooked = true;
      FlxG.signals.postUpdate.add(update);
      FlxG.signals.preStateSwitch.add(clear);
    }
  }

  public static function detach(object:FlxObject):Bool
  {
    return attachments.remove(object);
  }

  public static function clear():Void
  {
    attachments.clear();
  }

  static function update():Void
  {
    for (object => attachment in attachments)
    {
      if (object == null || !object.exists || attachment.atlas == null || !attachment.atlas.exists)
      {
        attachments.remove(object);
        continue;
      }
      if (attachment.atlas.getSymbolPosition(attachment.symbol, point) == null) continue;
      object.x = point.x + attachment.offsetX;
      object.y = point.y + attachment.offsetY;
      if (attachment.followAngle && Std.isOfType(object, FlxSprite))
        cast(object, FlxSprite).angle = attachment.baseAngle + attachment.atlas.getSymbolAngle(attachment.symbol);
    }
  }
}
