package funkin.ui.online;

#if sys
import flixel.FlxSprite;
import flixel.group.FlxGroup;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxSignal;
import funkin.assets.Assets.AssetType;
import funkin.assets.Paths;
import funkin.assets.Paths.AssetPath;
import funkin.data.freeplay.player.PlayerRegistry;
import funkin.data.freeplay.style.FreeplayStyleRegistry;
import funkin.graphics.FunkinSprite;
import funkin.graphics.shaders.AngleMask;
import funkin.modding.events.ScriptEvent;
import funkin.ui.freeplay.FreeplayState;
import funkin.ui.freeplay.FreeplayStyle;
import funkin.ui.freeplay.backcards.BackingCard;
import funkin.ui.freeplay.charselect.PlayableCharacter;
import funkin.ui.freeplay.dj.BaseFreeplayDJ;
import funkin.ui.freeplay.dj.FreeplayDJBuilder;
import funkin.ui.scaling.FullScreenScaleMode;

class OnlineStage extends FlxGroup
{
  static final IMAGE_START:Float = 0.74;

  public static function findCharacter():Null<PlayableCharacter>
  {
    return PlayerRegistry.instance.fetchEntry(FreeplayState.rememberedCharacterId) ?? PlayerRegistry.instance.fetchEntry(Constants.DEFAULT_CHARACTER);
  }

  public static function findStyle(character:Null<PlayableCharacter>):Null<FreeplayStyle>
  {
    return character == null ? null : FreeplayStyleRegistry.instance.fetchEntry(character.getFreeplayStyleID());
  }

  public static function queryAssets(type:AssetType):Array<AssetPath>
  {
    final results:Array<AssetPath> = [];
    final character:Null<PlayableCharacter> = findCharacter();
    if (character == null) return results;
    results.appendUnique(FreeplayStyle.queryAssets(type, findStyle(character)?.id ?? 'bf'));
    results.appendUnique(BackingCard.queryAssetsScripted(type, character.id));
    for (asset in BaseFreeplayDJ.queryAssets(type, character.id))
      if (asset != null) results.pushUnique(asset);
    return results;
  }

  public static function cutout():Float
  {
    return FreeplayState.CUTOUT_WIDTH;
  }

  public final onReady:FlxSignal = new FlxSignal();

  public final style:Null<FreeplayStyle>;

  public var dj(default, null):Null<BaseFreeplayDJ> = null;

  final character:Null<PlayableCharacter>;

  final characterId:String;

  final mask:AngleMask = new AngleMask();

  var card:Null<BackingCard> = null;

  var image:FunkinSprite;

  var cover:FlxSprite;

  var level:Null<String> = null;

  var shownImage:String = '';

  var ready:Bool = false;

  public function new(intro:Bool)
  {
    super();
    FreeplayState.CUTOUT_WIDTH = FullScreenScaleMode.gameCutoutSize.x / 1.5;
    character = findCharacter();
    characterId = character?.id ?? Constants.DEFAULT_CHARACTER;
    style = findStyle(character);

    final back:FlxSprite = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
    back.scale.set(FlxG.width, FlxG.height);
    back.updateHitbox();
    add(back);

    card = buildCard();
    if (card != null)
    {
      add(card);
      guard(() ->
      {
        final event:ScriptEvent = ScriptEvent.get(CREATE);
        card.onCreate(event);
        event.finish();
      });
    }

    dj = FreeplayDJBuilder.build(character, cutout() * FreeplayState.DJ_POS_MULTI + 640, 366);
    if (dj != null) add(dj);

    final start:Float = (card != null ? card.pinkBack.width : 524 + cutout()) * IMAGE_START;
    image = new FunkinSprite();
    shownImage = Paths.image(style == null ? 'ui/freeplay/backgrounds/bf/week1' : style.getBgAssetKey()).toString();
    image.loadTexture(style == null ? 'ui/freeplay/backgrounds/bf/week1' : style.getBgAssetKey());
    image.shader = mask;
    image.x = start;
    fitImage();

    cover = new FlxSprite(FlxG.width).makeGraphic(Std.int(image.width), FlxG.height + 1, FlxColor.BLACK);
    cover.shader = mask;
    add(cover);
    add(image);
    image.visible = false;

    if (intro && dj != null)
    {
      FlxTween.tween(cover, {x: start}, 0.7, {ease: FlxEase.quintOut});
      dj.onIntroDone.addOnce(reveal);
      return;
    }
    if (dj != null) dj.currentState = Idle;
    guard(() -> card?.skipIntroTween());
    cover.x = start;
  }

  public function begin(intro:Bool):Void
  {
    if (!intro || dj == null) reveal();
  }

  function buildCard():Null<BackingCard>
  {
    try
    {
      return BackingCard.build(characterId);
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  function guard(action:Void->Void):Void
  {
    try
    {
      action();
    }
    catch (e:Dynamic) {}
  }

  function fitImage():Void
  {
    image.setGraphicSize(0, FlxG.height + 1);
    image.updateHitbox();
  }

  function reveal():Void
  {
    if (ready) return;
    ready = true;
    guard(() -> card?.introDone());
    image.visible = true;
    paint(FlxColor.BLACK, FlxColor.WHITE, 0.6, () -> cover.visible = false);
    onReady.dispatch();
  }

  function paint(from:FlxColor, to:FlxColor, time:Float, ?done:Void->Void):Void
  {
    FlxTween.cancelTweensOf(image, ['color']);
    FlxTween.color(image, time, from, to, {
      ease: FlxEase.expoOut,
      onUpdate: _ -> mask.extraColor = image.color,
      onComplete: _ -> if (done != null) done()
    });
  }

  public function showLevel(next:Null<String>):Void
  {
    if (next == level) return;
    level = next;
    var path:AssetPath = Paths.image(style == null ? 'ui/freeplay/backgrounds/bf/week1' : style.getBgAssetKey());
    if (next != null)
    {
      for (id in [characterId, 'bf'])
      {
        final candidate:AssetPath = Paths.image('ui/freeplay/backgrounds/$id/$next', false);
        if (!candidate.exists()) continue;
        path = candidate;
        break;
      }
    }
    final key:String = path.toString();
    if (key == shownImage) return;
    shownImage = key;
    image.loadTextureAsync(path).onComplete(_ ->
    {
      if (image.graphic == null) return;
      fitImage();
      if (ready) paint(0xFF707070, FlxColor.WHITE, 0.5);
    });
  }

  public function beat():Void
  {
    if (ready) guard(() -> card?.beatHit());
  }

  public function leave(time:Float):Void
  {
    guard(() -> card?.disappear());
    final moves:Array<FlxSprite> = [];
    if (card != null) moves.push(card);
    if (dj != null) moves.push(dj);
    for (sprite in moves) FlxTween.tween(sprite, {x: sprite.x - 900 - cutout()}, time, {ease: FlxEase.expoIn});
    for (sprite in [cover, image])
    {
      FlxTween.cancelTweensOf(sprite);
      FlxTween.tween(sprite, {x: FlxG.width * 1.5}, time, {ease: FlxEase.expoIn});
    }
  }

  override public function destroy():Void
  {
    dj?.onIntroDone.removeAll();
    onReady.removeAll();
    super.destroy();
  }
}
#end
