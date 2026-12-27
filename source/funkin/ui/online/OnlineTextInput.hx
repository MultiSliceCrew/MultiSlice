package funkin.ui.online;

#if sys
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxSubState;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import funkin.assets.Paths;
import funkin.audio.FunkinSound;
import funkin.input.gamepad.GamepadSupport;
import funkin.ui.text.AtlasText;
import funkin.util.input.TouchUtil;
import lime.ui.KeyCode;
import lime.ui.KeyModifier;

using StringTools;

class OnlineTextInput extends FlxSubState
{
  final title:String;

  final maxLength:Int;

  final hidden:Bool;

  final charFilter:Null<EReg>;

  final onDone:Null<String>->Void;

  var value:String;

  var titleText:AtlasText;

  var field:FlxText;

  var hint:FlxText;

  var okButton:AtlasText;

  var cancelButton:AtlasText;

  var box:FlxSprite;

  var blink:Float = 0;

  var finished:Bool = false;

  var padReady:Bool = false;

  var padHint:Bool = false;

  static final KEYBOARD_HINT:String = #if mobile 'Tap OK when you are done' #else 'ENTER to confirm, ESC to cancel, CTRL+V to paste' #end;

  public function new(title:String, value:String, onDone:Null<String>->Void, maxLength:Int = 32, hidden:Bool = false, ?charFilter:EReg)
  {
    super(0x00000000);
    this.title = title;
    this.value = value ?? '';
    this.onDone = onDone;
    this.maxLength = maxLength;
    this.hidden = hidden;
    this.charFilter = charFilter;
  }

  override public function create():Void
  {
    super.create();

    final shade:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
    shade.scrollFactor.set();
    shade.alpha = 0;
    add(shade);
    FlxTween.tween(shade, {alpha: 0.7}, 0.2);

    titleText = new AtlasText(0, 150, title.toUpperCase(), AtlasFont.BOLD);
    titleText.scrollFactor.set();
    titleText.screenCenter(X);
    add(titleText);

    box = new FlxSprite(140, 290).makeGraphic(FlxG.width - 280, 110, 0xCC000000);
    box.scrollFactor.set();
    add(box);

    field = new FlxText(box.x + 24, box.y + 28, box.width - 48, '', 48);
    field.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), 48, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
    field.borderSize = 3;
    field.scrollFactor.set();
    add(field);

    hint = new FlxText(0, box.y + box.height + 18, FlxG.width, KEYBOARD_HINT, 20);
    hint.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), 20, 0xFFCCCCCC, CENTER, OUTLINE, FlxColor.BLACK);
    hint.scrollFactor.set();
    add(hint);

    okButton = new AtlasText(0, 520, 'OK', AtlasFont.BOLD);
    okButton.scrollFactor.set();
    okButton.x = FlxG.width * 0.5 - okButton.width - 80;
    add(okButton);

    cancelButton = new AtlasText(0, 520, 'CANCEL', AtlasFont.BOLD);
    cancelButton.scrollFactor.set();
    cancelButton.x = FlxG.width * 0.5 + 60;
    cancelButton.alpha = 0.6;
    add(cancelButton);

    for (item in [titleText, okButton, cancelButton])
    {
      final targetY:Float = item.y;
      item.y += 30;
      item.alpha *= 0;
      FlxTween.tween(item, {y: targetY, alpha: item == cancelButton ? 0.6 : 1}, 0.25, {ease: FlxEase.quartOut});
    }

    redraw();

    final top = FlxG.cameras.list[FlxG.cameras.list.length - 1];
    forEach(member -> member.camera = top, true);

    final window = FlxG.stage.window;
    window.onTextInput.add(onText);
    window.onKeyDown.add(onKey);
    window.textInputEnabled = true;
  }

  function onText(text:String):Void
  {
    if (finished || text == null) return;
    var added:String = '';
    for (i in 0...text.length)
    {
      final char:String = text.charAt(i);
      if (char.charCodeAt(0) < 32) continue;
      if (charFilter != null && !charFilter.match(char)) continue;
      added += char;
    }
    if (added.length == 0) return;
    value = (value + added).substr(0, maxLength);
    blink = 0;
    redraw();
  }

  function onKey(key:KeyCode, modifier:KeyModifier):Void
  {
    if (finished) return;
    switch (key)
    {
      case BACKSPACE:
        if (value.length > 0)
        {
          value = modifier.ctrlKey ? '' : value.substr(0, value.length - 1);
          blink = 0;
          redraw();
        }
      case RETURN | NUMPAD_ENTER | RETURN2:
        finish(true);
      case ESCAPE | APP_CONTROL_BACK:
        finish(false);
      case V if (modifier.ctrlKey || modifier.metaKey):
        final pasted:Null<String> = lime.system.Clipboard.text;
        if (pasted != null) onText(pasted.replace('\n', ' ').trim());
      default:
    }
  }

  function redraw():Void
  {
    final shown:String = hidden ? [for (_ in 0...value.length) '*'].join('') : value;
    field.text = shown + (blink % 1 < 0.5 ? '_' : ' ');
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    blink += elapsed;
    redraw();

    if (finished || updateGamepad()) return;
    if (TouchUtil.pressAction(okButton, null, false)) finish(true);
    else if (TouchUtil.pressAction(cancelButton, null, false)) finish(false);
    else if (TouchUtil.pressAction(box, null, false)) FlxG.stage.window.textInputEnabled = true;
  }

  function updateGamepad():Bool
  {
    final controls = PlayerSettings.player1.controls;
    final onGamepad:Bool = GamepadSupport.usingGamepad;
    if (onGamepad != padHint)
    {
      padHint = onGamepad;
      hint.text = onGamepad ? '${GamepadSupport.buttonName(ACCEPT, 'A')} to confirm, ${GamepadSupport.buttonName(BACK, 'B')} to cancel' : KEYBOARD_HINT;
    }
    if (!padReady)
    {
      padReady = !controls.check(ACCEPT, PRESSED, true) && !controls.check(BACK, PRESSED, true);
      return false;
    }
    if (controls.check(ACCEPT, JUST_PRESSED, true)) finish(true);
    else if (controls.check(BACK, JUST_PRESSED, true)) finish(false);
    return finished;
  }

  function finish(confirmed:Bool):Void
  {
    if (finished) return;
    finished = true;
    detach();
    FunkinSound.playOnce(Paths.sound(confirmed ? 'ui/main-menu/confirm-menu' : 'ui/main-menu/cancel-menu').toFlxSoundAsset());
    final result:Null<String> = confirmed ? value.trim() : null;
    close();
    onDone(result);
  }

  function detach():Void
  {
    final window = FlxG.stage.window;
    window.onTextInput.remove(onText);
    window.onKeyDown.remove(onKey);
    window.textInputEnabled = false;
  }

  override public function destroy():Void
  {
    if (!finished) detach();
    super.destroy();
  }
}
#end
