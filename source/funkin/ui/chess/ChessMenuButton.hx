package funkin.ui.chess;

import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.graphics.frames.FlxAtlasFrames;
import funkin.assets.Assets;
import funkin.assets.Assets.AssetType;
import funkin.assets.Paths;
import funkin.assets.Paths.AssetPath;
import funkin.util.input.TouchUtil;

class ChessMenuButton extends FlxSprite
{
  public static final ATLAS:String = 'ui/freeplay/chess-button';

  static final ART_X:Float = 110;

  static final ART_Y:Float = 109;

  static final ART_WIDTH:Float = 490;

  static final ART_HEIGHT:Float = 514;

  public var chosen(default, null):Bool = false;

  var held:Bool = false;

  public static function queryAssets(type:AssetType):Array<AssetPath>
  {
    if (!hasArt()) return [];
    return switch (type)
    {
      case IMAGE: [Paths.image(ATLAS)];
      case XML: [Paths.xml(ATLAS)];
      default: [];
    };
  }

  static function hasArt():Bool
  {
    return Assets.exists(Paths.xml(ATLAS, false).toString());
  }

  public static function build(size:Float):Null<ChessMenuButton>
  {
    final atlas:Null<FlxAtlasFrames> = try
    {
      hasArt() ? Assets.getSparrowAtlas(Paths.image(ATLAS)) : null;
    }
    catch (_:Dynamic) null;
    return atlas == null ? null : new ChessMenuButton(atlas, size);
  }

  function new(atlas:FlxAtlasFrames, size:Float)
  {
    super();
    frames = atlas;
    animation.addByIndices('idle', 'mods', [0], '', 24, false);
    animation.addByIndices('hold', 'mods', [2], '', 24, false);
    animation.addByIndices('confirm', 'mods', [1, 1, 2, 2, 1, 1, 2, 2, 1, 1, 2, 2, 2], '', 24, false);
    animation.play('idle');
    antialiasing = true;
    scrollFactor.set();
    final amount:Float = size / ART_WIDTH;
    scale.set(amount, amount);
    updateHitbox();
    offset.x += ART_X * amount;
    offset.y += ART_Y * amount;
    width = ART_WIDTH * amount;
    height = ART_HEIGHT * amount;
  }

  public function poll(camera:FlxCamera):Bool
  {
    if (chosen || !visible || !exists) return false;
    final over:Bool = TouchUtil.overlapsComplex(this, camera);
    final next:Bool = over && #if mobile TouchUtil.pressed #else true #end;
    if (next != held)
    {
      held = next;
      animation.play(next ? 'hold' : 'idle', true);
    }
    return over && TouchUtil.pressAction(this, camera);
  }

  public function confirm():Void
  {
    chosen = true;
    animation.play('confirm', true);
  }
}
