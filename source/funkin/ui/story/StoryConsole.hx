package funkin.ui.story;

import flixel.math.FlxPoint;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.util.FlxSpriteUtil;
import funkin.assets.Assets;
import funkin.assets.Paths;
import funkin.assets.Paths.AssetPath;
import funkin.data.menu.MenuData;
import funkin.graphics.FunkinSprite;

@:nullSafety
class StoryConsole
{
  public static inline final TOP_HEIGHT:Int = 46;
  public static inline final NOTCH_DEPTH:Int = 96;
  public static inline final NOTCH_HALF:Int = 300;
  public static inline final CONSOLE_TOP:Int = 470;
  public static inline final SCREEN_HALF:Int = 280;

  final add:FunkinSprite->Void;
  final galaxy:Bool;
  final consoleAlpha:Float;
  final consoleColor:FlxColor;
  final edgeColor:FlxColor;
  final plateColor:FlxColor;
  final screenColor:FlxColor;
  final glowColor:FlxColor;
  final neonSprites:Array<FunkinSprite> = [];

  public function new(menu:Dynamic, add:FunkinSprite->Void)
  {
    this.add = add;
    galaxy = MenuData.galaxy(menu);
    consoleAlpha = galaxy ? MenuData.float(menu, 'consoleAlpha', 0.78) : 1;
    consoleColor = MenuData.color(menu, 'consoleColor', 0xFF2A2840);
    edgeColor = MenuData.color(menu, 'edgeColor', 0xFF4B4870);
    plateColor = MenuData.color(menu, 'plateColor', 0xFF3D3A5C);
    screenColor = MenuData.color(menu, 'screenColor', 0xFF15141F);
    glowColor = MenuData.color(menu, 'glowColor', 0xFFC77DFF);
  }

  public static function makeDifficulty(id:String):FunkinSprite
  {
    final sprite:FunkinSprite = new FunkinSprite();
    final storyPath:AssetPath = Paths.image('ui/story-mode/difficulties/$id', false);
    final found:Null<AssetPath> = storyPath.exists() ? storyPath : funkin.ui.freeplay.components.DifficultySprite.findAsset(id);
    if (found != null && found.withAssetType(XML).exists())
    {
      sprite.frames = Assets.getSparrowAtlas(found);
      sprite.animation.addByPrefix('idle', 'idle0', 24, true);
      if (Preferences.flashingLights && sprite.animation.getByName('idle') != null) sprite.animation.play('idle');
    }
    else if (found != null)
    {
      sprite.loadGraphic(found.toFlxGraphicAsset());
    }
    else
    {
      final label:FlxText = new FlxText(0, 0, 0, id.toUpperCase(), 64);
      label.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), 64, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
      label.borderSize = 4;
      label.drawFrame(true);
      sprite.loadGraphic(label.pixels.clone());
      label.destroy();
    }

    final fit:Float = Math.min(1, Math.min(190 / Math.max(1, sprite.frameWidth), 76 / Math.max(1, sprite.frameHeight)));
    sprite.scale.set(fit, fit);
    sprite.updateHitbox();
    return sprite;
  }

  function panel(x:Float, y:Float, width:Float, height:Float, fill:FlxColor, edge:FlxColor, radius:Float, zIndex:Int):FunkinSprite
  {
    final sprite:FunkinSprite = new FunkinSprite(x - 4, y - 4);
    sprite.makeGraphic(Std.int(width + 8), Std.int(height + 8), FlxColor.TRANSPARENT, true);
    var body:FlxColor = fill;
    if (galaxy) body.alphaFloat = Math.min(1, consoleAlpha + 0.1);
    FlxSpriteUtil.drawRoundRect(sprite, 4, 4, width, height, radius, radius, body, {thickness: 6, color: edge});
    sprite.zIndex = zIndex;
    add(sprite);
    if (galaxy) neonRoundRect(x, y, width, height, radius, zIndex + 1);
    return sprite;
  }

  public function build(width:Float, height:Float, edge:Float):Array<FunkinSprite>
  {
    final centerX:Float = width / 2;

    final top:FunkinSprite = new FunkinSprite();
    top.makeGraphic(Std.int(width), NOTCH_DEPTH + 8, FlxColor.TRANSPARENT, true);
    FlxSpriteUtil.drawPolygon(top, [
      FlxPoint.get(0, 0),
      FlxPoint.get(width, 0),
      FlxPoint.get(width, TOP_HEIGHT),
      FlxPoint.get(centerX + NOTCH_HALF, TOP_HEIGHT),
      FlxPoint.get(centerX + NOTCH_HALF - 48, NOTCH_DEPTH),
      FlxPoint.get(centerX - NOTCH_HALF + 48, NOTCH_DEPTH),
      FlxPoint.get(centerX - NOTCH_HALF, TOP_HEIGHT),
      FlxPoint.get(0, TOP_HEIGHT)
    ], galaxy ? FlxColor.fromRGBFloat(0.04, 0.015, 0.09, Math.min(1, consoleAlpha + 0.12)) : FlxColor.BLACK);
    top.zIndex = 1250;
    add(top);
    if (galaxy)
    {
      neonPolyline([
        FlxPoint.get(0, TOP_HEIGHT),
        FlxPoint.get(centerX - NOTCH_HALF, TOP_HEIGHT),
        FlxPoint.get(centerX - NOTCH_HALF + 48, NOTCH_DEPTH),
        FlxPoint.get(centerX + NOTCH_HALF - 48, NOTCH_DEPTH),
        FlxPoint.get(centerX + NOTCH_HALF, TOP_HEIGHT),
        FlxPoint.get(width, TOP_HEIGHT)
      ], 0, 0, Std.int(width), NOTCH_DEPTH + 12, 1260);
    }

    final console:FunkinSprite = new FunkinSprite(0, CONSOLE_TOP - 40);
    console.makeGraphic(Std.int(width), Std.int(height - CONSOLE_TOP + 40), FlxColor.TRANSPARENT, true);
    final rise:Float = 40;
    FlxSpriteUtil.drawPolygon(console, [
      FlxPoint.get(0, rise + 40),
      FlxPoint.get(centerX - SCREEN_HALF - 80, rise + 20),
      FlxPoint.get(centerX - SCREEN_HALF - 20, 6),
      FlxPoint.get(centerX + SCREEN_HALF + 20, 6),
      FlxPoint.get(centerX + SCREEN_HALF + 80, rise + 20),
      FlxPoint.get(width, rise + 40),
      FlxPoint.get(width, height),
      FlxPoint.get(0, height)
    ], consoleFill(), {thickness: 8, color: edgeColor});
    console.zIndex = 1100;
    add(console);
    if (galaxy)
    {
      neonPolyline([
        FlxPoint.get(0, rise + 40),
        FlxPoint.get(centerX - SCREEN_HALF - 80, rise + 20),
        FlxPoint.get(centerX - SCREEN_HALF - 20, 6),
        FlxPoint.get(centerX + SCREEN_HALF + 20, 6),
        FlxPoint.get(centerX + SCREEN_HALF + 80, rise + 20),
        FlxPoint.get(width, rise + 40)
      ], 0, CONSOLE_TOP - 40, Std.int(width), Std.int(rise + 60), 1101);
    }

    panel(edge + 14, 534, 310, 168, plateColor, edgeColor, 26, 1150);
    panel(centerX - SCREEN_HALF, 500, SCREEN_HALF * 2, 206, screenColor, edgeColor, 34, 1150);
    panel(width - edge - 340, 488, 340, 98, screenColor, edgeColor, 22, 1150);
    panel(width - edge - 340, 606, 340, 104, plateColor, edgeColor, 26, 1150);
    return neonSprites;
  }

  function consoleFill():FlxColor
  {
    var fill:FlxColor = consoleColor;
    if (galaxy) fill.alphaFloat = consoleAlpha;
    return fill;
  }

  function neonPolyline(points:Array<FlxPoint>, x:Float, y:Float, width:Int, height:Int, zIndex:Int):Void
  {
    final glow:FunkinSprite = new FunkinSprite(x, y);
    glow.makeGraphic(width, height, FlxColor.TRANSPARENT, true);
    final local:Array<FlxPoint> = [for (p in points) FlxPoint.get(p.x - x, p.y - y)];
    for (layer in [{t: 18.0, a: 0.12}, {t: 10.0, a: 0.25}, {t: 4.0, a: 0.9}])
    {
      var color:FlxColor = layer.t < 5 ? FlxColor.interpolate(glowColor, FlxColor.WHITE, 0.35) : glowColor;
      color.alphaFloat = layer.a;
      for (i in 0...local.length - 1)
        FlxSpriteUtil.drawLine(glow, local[i].x, local[i].y, local[i + 1].x, local[i + 1].y, {thickness: layer.t, color: color});
    }
    for (p in points) p.put();
    for (p in local) p.put();
    glow.zIndex = zIndex;
    glow.blend = openfl.display.BlendMode.ADD;
    neonSprites.push(glow);
    add(glow);
  }

  function neonRoundRect(x:Float, y:Float, width:Float, height:Float, radius:Float, zIndex:Int):Void
  {
    final pad:Int = 12;
    final glow:FunkinSprite = new FunkinSprite(x - pad, y - pad);
    glow.makeGraphic(Std.int(width + pad * 2), Std.int(height + pad * 2), FlxColor.TRANSPARENT, true);
    for (layer in [{t: 14.0, a: 0.12}, {t: 8.0, a: 0.22}, {t: 3.0, a: 0.85}])
    {
      var color:FlxColor = layer.t < 5 ? FlxColor.interpolate(glowColor, FlxColor.WHITE, 0.35) : glowColor;
      color.alphaFloat = layer.a;
      FlxSpriteUtil.drawRoundRect(glow, pad, pad, width, height, radius, radius, FlxColor.TRANSPARENT, {thickness: layer.t, color: color});
    }
    glow.zIndex = zIndex;
    glow.blend = openfl.display.BlendMode.ADD;
    neonSprites.push(glow);
    add(glow);
  }
}
