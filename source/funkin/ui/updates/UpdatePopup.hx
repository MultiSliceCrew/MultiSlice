package funkin.ui.updates;

import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxMath;
import flixel.math.FlxRect;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxSpriteUtil;
import funkin.assets.Paths;
import funkin.audio.FunkinSound;
import funkin.ui.MusicBeatSubState;
import funkin.util.TouchUtil;
import funkin.util.updates.UpdateManager;

/**
 * Tells the player a new MultiSlice version is out, shows its notes and installs it.
 */
class UpdatePopup extends MusicBeatSubState
{
  static final FONT:String = 'ui/fonts/VCR OSD Mono';

  static final WIDTH:Float = 760;

  static final HEIGHT:Float = 520;

  static final ACCENT:FlxColor = 0xFF3FBF8A;

  var release:GameRelease;

  var overlay:FlxSprite;

  var panel:FlxSpriteGroup;

  var notes:FlxText;

  var notesTop:Float = 0;

  var notesHeight:Float = 0;

  var notesScroll:Float = 0;

  var progressBack:FlxSprite;

  var progressFill:FlxSprite;

  var progressText:FlxText;

  var buttons:Array<{back:FlxSprite, text:FlxText, action:Void->Void}> = [];

  var selected:Int = 0;

  var closing:Bool = false;

  var dragY:Float = -1;

  public var onClosed:Null<Void->Void> = null;

  public function new(release:GameRelease)
  {
    super();
    this.release = release;
  }

  override public function create():Void
  {
    super.create();

    overlay = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
    overlay.scale.set(FlxG.width, FlxG.height);
    overlay.updateHitbox();
    overlay.scrollFactor.set();
    overlay.alpha = 0;
    add(overlay);
    FlxTween.tween(overlay, {alpha: 0.7}, 0.25);

    panel = new FlxSpriteGroup();
    panel.scrollFactor.set();
    add(panel);

    final x:Float = (FlxG.width - WIDTH) / 2;
    final y:Float = (FlxG.height - HEIGHT) / 2;
    panel.add(rounded(WIDTH, HEIGHT, 22, 0xF0151522, x, y));
    panel.add(rounded(WIDTH, 8, 4, ACCENT, x, y));

    final title:FlxText = text(x + 32, y + 30, WIDTH - 64, 34);
    title.text = 'UPDATE AVAILABLE';
    panel.add(title);

    final sizeText:String = release.assetSize > 0 ? '  •  ${Math.round(release.assetSize / 104857.6) / 10} MB' : '';
    final betaText:String = release.prerelease ? '  •  BETA' : '';
    final version:FlxText = text(x + 32, y + 76, WIDTH - 64, 20);
    version.text = '${UpdateManager.currentVersion}  →  ${release.version}$sizeText$betaText';
    version.color = 0xFFFFE08A;
    panel.add(version);

    if (release.name != release.version)
    {
      final name:FlxText = text(x + 32, y + 104, WIDTH - 64, 18);
      name.text = release.name;
      name.color = 0xFFB4B4C8;
      panel.add(name);
    }

    notesTop = y + 140;
    notesHeight = HEIGHT - 140 - 150;
    panel.add(rounded(WIDTH - 48, notesHeight + 16, 14, 0xFF1F1F30, x + 24, notesTop - 8));
    notes = text(x + 40, notesTop, WIDTH - 80, 18);
    notes.text = UpdateManager.plainNotes(release.notes);
    notes.color = 0xFFE6E6F0;
    panel.add(notes);
    applyScroll();

    final barY:Float = y + HEIGHT - 128;
    progressBack = rounded(WIDTH - 64, 14, 7, 0xFF2A2A40, x + 32, barY);
    progressFill = rounded(WIDTH - 64, 14, 7, ACCENT, x + 32, barY);
    progressFill.origin.set(0, 0);
    progressFill.scale.x = 0;
    progressText = text(x + 32, barY + 20, WIDTH - 64, 16, CENTER);
    progressText.color = 0xFFB4B4C8;
    panel.add(progressBack);
    panel.add(progressFill);
    panel.add(progressText);
    showProgress(false);

    final labels:Array<String> = [UpdateManager.canInstallInApp ? 'UPDATE' : 'DOWNLOAD', 'LATER', 'SKIP'];
    final actions:Array<Void->Void> = [startUpdate, () -> dismiss(false), () -> dismiss(true)];
    final gap:Float = 16;
    final buttonWidth:Float = (WIDTH - 64 - gap * 2) / 3;
    for (i in 0...labels.length)
    {
      final bx:Float = x + 32 + i * (buttonWidth + gap);
      final back:FlxSprite = rounded(buttonWidth, 56, 16, FlxColor.WHITE, bx, y + HEIGHT - 80);
      final label:FlxText = text(bx, y + HEIGHT - 80 + 16, buttonWidth, 22, CENTER);
      label.text = labels[i];
      panel.add(back);
      panel.add(label);
      buttons.push({back: back, text: label, action: actions[i]});
    }
    refreshButtons();

    panel.y = 40;
    panel.alpha = 0;
    FlxTween.tween(panel, {y: 0, alpha: 1}, 0.35, {ease: FlxEase.backOut});
    FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), 0.6);

    UpdateManager.onChange.add(onState);
  }

  function rounded(width:Float, height:Float, radius:Float, color:FlxColor, x:Float, y:Float):FlxSprite
  {
    final sprite:FlxSprite = new FlxSprite(x, y);
    sprite.makeGraphic(Std.int(width), Std.int(height), FlxColor.TRANSPARENT, true);
    FlxSpriteUtil.drawRoundRect(sprite, 0, 0, sprite.width, sprite.height, radius * 2, radius * 2, color);
    sprite.antialiasing = true;
    sprite.scrollFactor.set();
    return sprite;
  }

  function text(x:Float, y:Float, width:Float, size:Int, align:FlxTextAlign = LEFT):FlxText
  {
    final field:FlxText = new FlxText(x, y, width, '', size);
    field.setFormat(Paths.font(FONT), size, FlxColor.WHITE, align);
    field.scrollFactor.set();
    return field;
  }

  function applyScroll():Void
  {
    final max:Float = Math.max(0, notes.height - notesHeight);
    notesScroll = FlxMath.bound(notesScroll, 0, max);
    notes.y = notesTop - notesScroll + panel.y;
    notes.clipRect = FlxRect.get(0, notesScroll, notes.width, notesHeight);
  }

  function refreshButtons():Void
  {
    for (i in 0...buttons.length)
    {
      final button = buttons[i];
      final active:Bool = i == selected;
      button.back.color = i == 0 ? (active ? ACCENT : 0xFF2C6E55) : (active ? 0xFF4A4A6A : 0xFF2A2A40);
      button.text.color = active ? FlxColor.WHITE : 0xFFC8C8DC;
    }
  }

  function showProgress(visible:Bool):Void
  {
    progressBack.visible = visible;
    progressFill.visible = visible;
    progressText.visible = visible;
  }

  function startUpdate():Void
  {
    FunkinSound.playOnce(Paths.sound('ui/main-menu/confirm-menu').toFlxSoundAsset());
    if (!UpdateManager.canInstallInApp)
    {
      UpdateManager.install(release);
      dismiss(false);
      return;
    }
    showProgress(true);
    progressText.text = 'Starting the download...';
    buttons[0].text.text = 'CANCEL';
    buttons[0].action = () ->
    {
      UpdateManager.cancel();
      showProgress(false);
      buttons[0].text.text = 'UPDATE';
      buttons[0].action = startUpdate;
    };
    UpdateManager.install(release, message -> progressText.text = 'Update failed: $message');
  }

  function onState(state:UpdateState):Void
  {
    switch (state)
    {
      case Downloading(progress):
        showProgress(true);
        progressFill.scale.x = FlxMath.bound(progress, 0, 1);
        progressText.text = 'Downloading ${Math.round(progress * 100)}%';
      case Installing:
        progressFill.scale.x = 1;
        progressText.text = 'Opening the installer...';
        buttons[0].text.text = 'UPDATE';
        buttons[0].action = startUpdate;
      case Failed(message):
        progressText.text = 'Update failed: $message';
        buttons[0].text.text = 'RETRY';
        buttons[0].action = startUpdate;
      default:
    }
  }

  function dismiss(skip:Bool):Void
  {
    if (closing) return;
    closing = true;
    if (skip) UpdateManager.skip(release.version);
    FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu').toFlxSoundAsset(), 0.6);
    FlxTween.tween(overlay, {alpha: 0}, 0.2);
    FlxTween.tween(panel, {y: 30, alpha: 0}, 0.2, {
      ease: FlxEase.quadIn,
      onComplete: _ ->
      {
        if (onClosed != null) onClosed();
        close();
      }
    });
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (closing) return;

    applyScroll();

    if (controls.UI_LEFT_P)
    {
      selected = FlxMath.wrap(selected - 1, 0, buttons.length - 1);
      refreshButtons();
      FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), 0.4);
    }
    if (controls.UI_RIGHT_P)
    {
      selected = FlxMath.wrap(selected + 1, 0, buttons.length - 1);
      refreshButtons();
      FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), 0.4);
    }
    if (controls.UI_UP) notesScroll -= 400 * elapsed;
    if (controls.UI_DOWN) notesScroll += 400 * elapsed;
    if (FlxG.mouse.wheel != 0) notesScroll -= FlxG.mouse.wheel * 40;
    if (controls.ACCEPT) buttons[selected].action();
    else if (controls.BACK) dismiss(false);

    if (TouchUtil.pressed)
    {
      final y:Float = TouchUtil.touch?.viewY ?? 0;
      if (dragY >= 0) notesScroll -= y - dragY;
      dragY = y;
    }
    else
      dragY = -1;

    if (TouchUtil.justReleased && TouchUtil.pressAction())
    {
      for (i in 0...buttons.length)
      {
        if (TouchUtil.overlaps(buttons[i].back))
        {
          selected = i;
          refreshButtons();
          buttons[i].action();
          break;
        }
      }
    }
  }

  override public function destroy():Void
  {
    UpdateManager.onChange.remove(onState);
    super.destroy();
  }
}
