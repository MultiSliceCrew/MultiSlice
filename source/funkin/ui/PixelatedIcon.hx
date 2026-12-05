package funkin.ui;

import funkin.graphics.FunkinSprite;
import funkin.assets.Paths;
import funkin.assets.Assets;

/**
 * The icon that gets used for Freeplay capsules and char select
 * NOT to be confused with the HealthIcon class, which is for the in-game icons
 */
@:nullSafety
class PixelatedIcon extends FunkinSprite
{
  public var char:String;

  public static function queryAssets(type:funkin.assets.Assets.AssetType):Array<funkin.assets.Paths.AssetPath>
  {
    var results:Array<funkin.assets.Paths.AssetPath> = [];

    switch (type)
    {
      case IMAGE:
        results.append(Assets.listInPath('ui/freeplay/characters/', IMAGE));
      case XML:
        results.append(Assets.listInPath('ui/freeplay/characters/', XML));
      default:
        // Nothing
    }

    return results;
  }

  public function new(x:Float, y:Float)
  {
    super(x, y);

    this.char = '';

    this.makeGraphic(32, 32, 0x00000000);
    this.antialiasing = false;
    this.active = false;
  }

  static final FALLBACK_SIZE:Float = 72;

  function loadHealthIcon(char:String):Bool
  {
    if (char == null || char == '') return false;
    var iconId:String = char;
    var pixel:Bool = false;
    try
    {
      final registry = funkin.data.character.CharacterRegistry.instance;
      final data:Null<funkin.data.character.CharacterData> = registry.parseEntryDataWithMigration(char, registry.fetchEntryVersion(char));
      iconId = data?.healthIcon?.id ?? char;
      pixel = data?.healthIcon?.isPixel ?? false;
    }
    catch (e:Dynamic) {}
    return loadIconFile(iconId, pixel);
  }

  public function setHealthIcon(iconId:String):Bool
  {
    final key:String = 'icon:$iconId';
    if (this.char == key) return this.visible;
    this.visible = iconId != null && iconId.length > 0 && loadIconFile(iconId, iconId.endsWith('-pixel'));
    if (this.visible) this.char = key;
    return this.visible;
  }

  function loadIconFile(iconId:String, pixel:Bool):Bool
  {

    final resolved:Null<String> = funkin.play.components.IconPaths.resolve(iconId);
    if (resolved == null) return false;
    final basePath:String = resolved;

    this.animation.destroyAnimations();
    if (Paths.xml(basePath, false).exists())
    {
      this.frames = Paths.getSparrowAtlas(basePath);
      this.animation.frameIndex = 0;
    }
    else
    {
      final size:Int = pixel ? 32 : funkin.play.components.HealthIcon.HEALTH_ICON_SIZE;
      this.loadGraphic(Paths.image(basePath).toFlxGraphicAsset(), true, size, size);
      this.animation.frameIndex = 0;
    }

    final frameSize:Float = Math.max(this.frameWidth, this.frameHeight);
    final iconScale:Float = frameSize <= 0 ? 1 : FALLBACK_SIZE / frameSize;
    this.scale.set(iconScale, iconScale);
    this.origin.set(0, 0);
    this.offset.set(160 - (92 - this.frameWidth * iconScale / 2), 35 - (51 - this.frameHeight * iconScale / 2));
    this.antialiasing = !pixel;
    this.active = false;
    return true;
  }

  public function setCharacter(char:String):Void
  {
    if (this.char == char) return;

    var charPath:String = 'ui/freeplay/characters/';

    var charIDParts:Array<String> = char.split('-');
    var iconName:String = '';
    var lastValidIconName:String = '';
    for (i in 0...charIDParts.length)
    {
      iconName += charIDParts[i];

      if (Paths.image(charPath + '${iconName}', false).exists())
      {
        lastValidIconName = iconName;
      }

      if (i < charIDParts.length - 1) iconName += '-';
    }

    charPath += '${lastValidIconName}';

    if (lastValidIconName == '' || !Assets.exists(Paths.image(charPath).toString()))
    {
      this.visible = loadHealthIcon(char);
      if (this.visible) this.char = char;
      return;
    }

    this.visible = true;
    this.offset.set(0, 0);
    this.origin.y = 16;
    this.antialiasing = false;
    this.char = char; // if we went past this its safe to assume the icon exists so we can assign it

    var isAnimated = Assets.exists(Paths.xml(charPath).toString());

    if (isAnimated)
    {
      this.frames = Paths.getSparrowAtlas(charPath);
    }
    else
    {
      this.loadGraphic(Paths.image(charPath).toFlxGraphicAsset());
    }

    this.scale.x = this.scale.y = 2;

    // TODO: Move this to JSON later!! (This code pisses me off) - Abnormal
    switch (char)
    {
      case 'parents-christmas':
        this.origin.x = 140;
      case 'sserafim-kazuha':
        this.origin.x = 195;
      default:
        this.origin.x = 100;
    }

    if (isAnimated)
    {
      this.active = true;
      this.animation.addByPrefix('idle', 'idle0', 10, true);
      this.animation.addByPrefix('confirm', 'confirm0', 10, false);
      this.animation.addByPrefix('confirm-hold', 'confirm-hold0', 10, true);

      this.animation.onFinish.add(function(name:String):Void
      {
        if (name == 'confirm') this.animation.play('confirm-hold');
      });

      this.animation.play('idle');
    }
  }
}
