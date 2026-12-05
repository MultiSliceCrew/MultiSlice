package funkin.ui.freeplay.components;

import flixel.FlxSprite;
//
// ~PATHS~
//
import funkin.assets.Assets;
import funkin.assets.Paths;

/**
 * The sprite for the difficulty
 */
@:nullSafety
class DifficultySprite extends FlxSprite
{
  public var difficultyId:String;

  /**
   * Query the assets required to display each difficulty in the Freeplay menu.
   *
   * @param type The type of asset to query
   * @param difficultyList The list of difficulties to query for assets.
   * @return An array of asset paths, or empty if no assets of that type are required.
   */
  public static function queryAssets(type:AssetType, difficultyList:Array<String>):Array<AssetPath>
  {
    var results:Array<Null<AssetPath>> = [];

    switch (type)
    {
      case IMAGE:
        results.append(difficultyList.map(diffId -> findAsset(diffId)));
      case XML:
        results.append(difficultyList.map(diffId -> findAsset(diffId)?.withAssetType(XML)).filter(path -> path != null && path.exists()));
      default:
        // Nothing
    }

    return results.filterNull();
  }

  public function new(diffId:String)
  {
    super();

    this.difficultyId = diffId;

    var assetPath:Null<AssetPath> = findAsset(diffId);
    if (assetPath == null)
    {
      loadTextFallback(diffId);
      return;
    }

    var xmlAssetPath:AssetPath = assetPath.withAssetType(XML);
    if (xmlAssetPath.exists())
    {
      this.frames = Assets.getSparrowAtlas(assetPath);
      this.animation.addByPrefix('idle', 'idle0', 24, true);
      if (this.animation.getByName('idle') == null && this.frames != null && this.frames.frames.length > 0)
      {
        final prefix:String = this.frames.frames[0].name ?? '';
        final cut:Int = prefix.length > 4 ? prefix.length - 4 : prefix.length;
        this.animation.addByPrefix('idle', prefix.substr(0, cut), 24, true);
      }
      if (Preferences.flashingLights && this.animation.getByName('idle') != null) this.animation.play('idle');
    }
    else
    {
      this.loadGraphic(assetPath.toFlxGraphicAsset());
    }
    fitInside(MAX_WIDTH, MAX_HEIGHT);
  }

  public static inline final MAX_WIDTH:Float = 330;
  public static inline final MAX_HEIGHT:Float = 110;

  public static function findAsset(diffId:String):Null<AssetPath>
  {
    var current:String = diffId;
    while (current.length > 0)
    {
      for (candidate in candidates(current))
      {
        final path:AssetPath = Paths.image(candidate, false);
        if (path.exists()) return path;
      }
      final parts:Array<String> = current.split('-');
      parts.pop();
      current = parts.join('-');
    }
    return null;
  }

  static function candidates(id:String):Array<String>
  {
    final names:Array<String> = [id];
    if (id.toLowerCase() != id) names.push(id.toLowerCase());
    final capitalized:String = id.charAt(0).toUpperCase() + id.substr(1);
    if (!names.contains(capitalized)) names.push(capitalized);
    final result:Array<String> = [];
    for (name in names)
    {
      for (path in [
        'ui/freeplay/difficulty/$name',
        'ui/story-mode/difficulties/$name',
        'images/menudifficulties/$name',
        'menudifficulties/$name'
      ])
        if (!result.contains(path)) result.push(path);
    }
    return result;
  }

  function fitInside(maxWidth:Float, maxHeight:Float):Void
  {
    if (this.frameWidth <= 0 || this.frameHeight <= 0) return;
    final ratio:Float = Math.min(maxWidth / this.frameWidth, maxHeight / this.frameHeight);
    if (ratio >= 1) return;
    this.scale.set(ratio, ratio);
    this.updateHitbox();
  }

  function loadTextFallback(diffId:String):Void
  {
    final label:flixel.text.FlxText = new flixel.text.FlxText(0, 0, 0, diffId.toUpperCase().split('-').join(' '), 64);
    label.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), 64, flixel.util.FlxColor.WHITE, CENTER, OUTLINE, flixel.util.FlxColor.BLACK);
    label.borderSize = 4;
    label.drawFrame(true);
    this.loadGraphic(label.pixels.clone());
    label.destroy();
    fitInside(MAX_WIDTH, MAX_HEIGHT);
  }
}
