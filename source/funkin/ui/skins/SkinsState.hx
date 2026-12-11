package funkin.ui.skins;

import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import funkin.assets.Assets.AssetType;
import funkin.assets.Paths;
import funkin.audio.FunkinSound;
import funkin.data.character.CharacterRegistry;
import funkin.graphics.FunkinCamera;
import funkin.graphics.FunkinSprite;
import funkin.play.character.BaseCharacter;
import funkin.play.character.skins.CharacterSkins;
import funkin.ui.AtlasText;
import funkin.ui.MusicBeatState;
import funkin.ui.transition.Transition;
import funkin.util.TouchUtil;
import funkin.util.SwipeUtil;

using StringTools;

/**
 * Pick the character skin used in place of the player in every song.
 */
class SkinsState extends MusicBeatState
{
  static final PREVIEW_HEIGHT:Float = 430;
  static final DEFAULT_CHARACTER:String = 'bf';
  static final GAMEBANANA_SKINS:String = 'https://gamebanana.com/mods/cats/43788';

  var entries:Array<Null<CharacterSkin>> = [];
  var index:Int = 0;
  var showOpponent:Bool = false;
  var leaving:Bool = false;

  var camGame:FunkinCamera;
  var camHUD:FunkinCamera;
  var preview:Null<BaseCharacter> = null;
  var previewSpot:FlxObject;
  var title:AtlasText;
  var arrowLeft:AtlasText;
  var arrowRight:AtlasText;
  var details:FlxText;
  var hints:FlxText;
  var equipped:FlxText;
  var counter:FlxText;

  public static function queryAssets(type:AssetType):Array<AssetPath>
  {
    return switch (type)
    {
      case IMAGE: [Paths.image('ui/main-menu/menu-desat')];
      default: [];
    };
  }

  override function create():Void
  {
    super.create();

    camGame = new FunkinCamera('skinsGame');
    camHUD = new FunkinCamera('skinsHUD');
    camHUD.bgColor = FlxColor.TRANSPARENT;
    FlxG.cameras.reset(camGame);
    FlxG.cameras.add(camHUD, false);

    final background:FunkinSprite = FunkinSprite.create(0, 0, 'ui/main-menu/menu-desat');
    background.setGraphicSize(Std.int(FlxG.width * 1.1));
    background.updateHitbox();
    background.screenCenter();
    background.color = 0xFF6B3BB0;
    background.scrollFactor.set();
    add(background);

    final floor:FlxSprite = new FlxSprite(0, FlxG.height * 0.78).makeGraphic(FlxG.width, Std.int(FlxG.height * 0.22), 0xFF1A0D33);
    floor.scrollFactor.set();
    floor.alpha = 0.75;
    add(floor);

    previewSpot = new FlxObject(FlxG.width / 2, FlxG.height * 0.8, 1, 1);

    final barTop:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, 96, FlxColor.BLACK);
    barTop.cameras = [camHUD];
    add(barTop);
    final barBottom:FlxSprite = new FlxSprite(0, FlxG.height - 96).makeGraphic(FlxG.width, 96, FlxColor.BLACK);
    barBottom.cameras = [camHUD];
    add(barBottom);

    title = new AtlasText(0, 0, 'SKINS', AtlasFont.BOLD);
    title.cameras = [camHUD];
    add(title);

    arrowLeft = new AtlasText(80, 0, '<', AtlasFont.BOLD);
    arrowLeft.cameras = [camHUD];
    arrowLeft.screenCenter(Y);
    add(arrowLeft);

    arrowRight = new AtlasText(0, 0, '>', AtlasFont.BOLD);
    arrowRight.x = FlxG.width - arrowRight.width - 80;
    arrowRight.cameras = [camHUD];
    arrowRight.screenCenter(Y);
    add(arrowRight);

    details = makeText(0, 104, 22);
    counter = makeText(0, 104, 18);
    counter.alignment = RIGHT;
    counter.fieldWidth = FlxG.width - 24;
    counter.x = 0;
    equipped = makeText(0, FlxG.height - 140, 24);
    equipped.color = 0xFF7CF07C;

    hints = makeText(0, FlxG.height - 70, 18);
    hints.text = #if FEATURE_TOUCH_CONTROLS TouchUtil.touch != null ? 'Swipe or tap the arrows to browse · Tap the character to pick · Tap the top to flip' : #end
      'LEFT / RIGHT to browse · ENTER to pick · TAB to flip · G for more skins · ESC to go back';

    entries = [null].concat(CharacterSkins.reload());
    final current:Null<CharacterSkin> = CharacterSkins.selected;
    index = current == null ? 0 : Std.int(Math.max(0, entries.indexOf(current)));

    #if FEATURE_TOUCH_CONTROLS
    addBackButton(FlxG.width - 230, FlxG.height - 200, FlxColor.WHITE, leave);
    #end

    showEntry(false);
  }

  function makeText(x:Float, y:Float, size:Int):FlxText
  {
    final text:FlxText = new FlxText(x, y, FlxG.width, '');
    text.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), size, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
    text.borderSize = 2;
    text.cameras = [camHUD];
    add(text);
    return text;
  }

  function characterFor(skin:Null<CharacterSkin>):String
  {
    if (skin == null) return DEFAULT_CHARACTER;
    return showOpponent ? skin.opponent : skin.player;
  }

  function showEntry(animate:Bool):Void
  {
    final skin:Null<CharacterSkin> = entries[index];

    remove(title);
    title.destroy();
    title = new AtlasText(0, 0, skin == null ? 'DEFAULT' : skin.name.toUpperCase(), AtlasFont.BOLD);
    final scale:Float = Math.min(1, (FlxG.width - 80) / Math.max(1, title.width));
    title.scale.set(scale, scale);
    title.updateHitbox();
    title.screenCenter(X);
    title.y = 48 - title.height / 2;
    title.cameras = [camHUD];
    add(title);

    details.text = skin == null ? 'The song\'s own character' : 'From ${skin.mod}' + (Lambda.count(skin.variants) > 0 ? ' · ${[for (key in skin.variants.keys()) key].join(', ')} versions' : '');
    counter.text = '${index + 1}/${entries.length}';
    equipped.text = isEquipped(skin) ? 'EQUIPPED' : '';
    if (entries.length == 1) details.text = 'No skins installed. Psych Online skins from GameBanana work here!';

    loadPreview(characterFor(skin), animate);
  }

  function isEquipped(skin:Null<CharacterSkin>):Bool
  {
    final current:String = Preferences.characterSkin;
    return skin == null ? current == '' : current == skin.id;
  }

  function loadPreview(characterId:String, animate:Bool):Void
  {
    if (preview != null)
    {
      remove(preview);
      preview.destroy();
      preview = null;
    }

    final character:Null<BaseCharacter> = CharacterRegistry.instance.fetchEntry(characterId);
    if (character == null) return;

    character.scrollFactor.set();
    final height:Float = Math.max(1, character.height);
    final fit:Float = Math.min(1.2, PREVIEW_HEIGHT / height);
    character.scale.set(character.scale.x * fit, character.scale.y * fit);
    character.updateHitbox();
    character.x = previewSpot.x - character.width / 2;
    character.y = previewSpot.y - character.height;
    character.dance(true);
    add(character);
    preview = character;

    if (animate)
    {
      character.alpha = 0;
      final targetY:Float = character.y;
      character.y += 30;
      FlxTween.tween(character, {alpha: 1, y: targetY}, 0.25, {ease: FlxEase.quartOut});
    }
  }

  function change(direction:Int):Void
  {
    if (entries.length <= 1) return;
    index = (index + direction + entries.length) % entries.length;
    FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/scroll-menu'), {volume: 0.4});
    final arrow:AtlasText = direction < 0 ? arrowLeft : arrowRight;
    FlxTween.cancelTweensOf(arrow.scale);
    arrow.scale.set(1.3, 1.3);
    FlxTween.tween(arrow.scale, {x: 1, y: 1}, 0.2, {ease: FlxEase.quadOut});
    showEntry(true);
  }

  function pick():Void
  {
    final skin:Null<CharacterSkin> = entries[index];
    Preferences.characterSkin = skin == null ? '' : skin.id;
    FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/confirm-menu'), {volume: 0.7});
    equipped.text = 'EQUIPPED';
    equipped.scale.set(1.2, 1.2);
    FlxTween.tween(equipped.scale, {x: 1, y: 1}, 0.25, {ease: FlxEase.backOut});
    if (preview != null && preview.hasAnimation('hey')) preview.playAnimation('hey', true);
    else if (preview != null && preview.hasAnimation('singUP')) preview.playAnimation('singUP', true);
  }

  function flip():Void
  {
    showOpponent = !showOpponent;
    FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/scroll-menu'), {volume: 0.4});
    showEntry(true);
  }

  function leave():Void
  {
    if (leaving) return;
    leaving = true;
    FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/cancel-menu'), {volume: 0.6});
    Transition.switchState(() -> new funkin.ui.options.OptionsState(), {
      assetQuery: funkin.ui.options.OptionsState.queryAssets,
      transition: None,
      shouldPurgeCache: false
    });
  }

  override public function beatHit():Bool
  {
    if (!super.beatHit()) return false;
    final current:String = preview?.getCurrentAnimation() ?? '';
    if (preview != null && (current == '' || current.startsWith('idle') || current.startsWith('dance') || preview.isAnimationFinished())) preview.dance(false);
    return true;
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (leaving) return;

    if (controls.UI_LEFT_P) change(-1);
    else if (controls.UI_RIGHT_P) change(1);
    else if (controls.ACCEPT) pick();
    else if (controls.BACK) leave();
    else if (FlxG.keys.justPressed.TAB) flip();
    else if (FlxG.keys.justPressed.G) funkin.util.WindowUtil.openURL(GAMEBANANA_SKINS);

    #if FEATURE_TOUCH_CONTROLS
    if (SwipeUtil.justSwipedLeft) change(1);
    else if (SwipeUtil.justSwipedRight) change(-1);
    else if (TouchUtil.justReleased && TouchUtil.isTap())
    {
      final touch = TouchUtil.touch;
      if (touch != null)
      {
        if (touch.viewX < FlxG.width * 0.2) change(-1);
        else if (touch.viewX > FlxG.width * 0.8) change(1);
        else if (touch.viewY < 110) flip();
        else if (preview != null)
        {
          final point = touch.getWorldPosition(camGame);
          if (preview.overlapsPoint(point, true, camGame)) pick();
          point.put();
        }
      }
    }
    #end
  }
}
