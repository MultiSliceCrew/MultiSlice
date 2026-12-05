package funkin.ui.modmenu;

import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.math.FlxPoint;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxSpriteUtil;
import funkin.audio.FunkinSound;
import funkin.input.Controls;
#if FEATURE_TOUCH_CONTROLS
import funkin.util.TouchUtil;
#end

typedef ModMenuSheetOption =
{
  var label:String;
  @:optional var detail:String;
  @:optional var destructive:Bool;
  @:optional var disabled:Bool;
  @:optional var action:Void->Void;
}

private typedef SheetButton =
{
  var option:ModMenuSheetOption;
  var background:FlxSprite;
  var highlight:FlxSprite;
  var label:FlxText;
  var detail:Null<FlxText>;
  var y:Float;
  var height:Float;
}

/**
 * A menu that slides up over the mod menu with large buttons, made for touch screens but usable with keys and mouse too.
 */
class ModMenuActionSheet extends FlxTypedGroup<FlxSprite>
{
  static final PANEL_COLOR:FlxColor = 0xF2141418;
  static final BORDER_COLOR:FlxColor = 0xFF5B5B6E;
  static final BUTTON_COLOR:FlxColor = 0xFF26262E;
  static final HIGHLIGHT_COLOR:FlxColor = 0xFF3E3E4E;
  static final DESTRUCTIVE_COLOR:FlxColor = 0xFFFF6B6B;
  static final MUTED_COLOR:FlxColor = 0xFFB4B4C4;

  static final PADDING:Float = 26;
  static final GAP:Float = 12;
  static final BUTTON_HEIGHT:Float = 70;
  static final DETAIL_HEIGHT:Float = 26;

  public var isOpen(default, null):Bool = false;

  var closing:Bool = false;
  var sheetCamera:FlxCamera;
  var dim:FlxSprite;
  var panel:Null<FlxSprite> = null;
  var buttons:Array<SheetButton> = [];
  var cancelButton:Null<SheetButton> = null;
  var elements:Array<{sprite:FlxSprite, x:Float, y:Float}> = [];
  var panelX:Float = 0;
  var panelY:Float = 0;
  var panelWidth:Float = 0;
  var panelHeight:Float = 0;
  var slide:Float = 1;
  var tween:Null<FlxTween> = null;
  var focused:Int = -1;
  var pressedIndex:Int = -2;
  var fontPath:String;

  public function new(camera:FlxCamera)
  {
    super();
    sheetCamera = camera;
    fontPath = funkin.assets.Paths.font('ui/fonts/FunkinLingLong', 'otf');
    dim = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
    dim.scale.set(FlxG.width * 2, FlxG.height * 2);
    dim.updateHitbox();
    dim.screenCenter();
    dim.scrollFactor.set();
    dim.camera = sheetCamera;
    dim.alpha = 0;
    add(dim);
    visible = false;
  }

  public function open(title:String, options:Array<ModMenuSheetOption>, ?message:String, cancelLabel:String = 'Cancel'):Void
  {
    clearPanel();
    isOpen = true;
    closing = false;
    visible = true;
    focused = -1;
    pressedIndex = -2;

    panelWidth = Math.min(FlxG.width * 0.56, 780);
    final innerWidth:Float = panelWidth - PADDING * 2;
    var cursor:Float = PADDING;

    final titleText:FlxText = makeText(title, 40, FlxColor.WHITE, innerWidth);
    addElement(titleText, PADDING, cursor);
    cursor += titleText.height + GAP;

    if (message != null && message.length > 0)
    {
      final messageText:FlxText = makeText(message, 24, MUTED_COLOR, innerWidth, LEFT);
      final maxHeight:Float = FlxG.height * 0.42;
      if (messageText.height > maxHeight)
      {
        messageText.clipRect = new flixel.math.FlxRect(0, 0, messageText.frameWidth, maxHeight);
        messageText.height = maxHeight;
      }
      addElement(messageText, PADDING, cursor);
      cursor += Math.min(messageText.textField.textHeight + 8, maxHeight) + GAP;
    }

    for (option in options)
    {
      final button:SheetButton = makeButton(option, innerWidth, cursor);
      buttons.push(button);
      cursor += button.height + GAP;
    }

    if (cancelLabel != null && cancelLabel.length > 0)
    {
      cursor += 4;
      cancelButton = makeButton({label: cancelLabel}, innerWidth, cursor, true);
      cursor += cancelButton.height + GAP;
    }

    panelHeight = cursor - GAP + PADDING;
    panelX = (FlxG.width - panelWidth) / 2;
    panelY = panelHeight > FlxG.height - 48 ? Math.max(12, (FlxG.height - panelHeight) / 2) : FlxG.height - panelHeight - 24;

    panel = new FlxSprite().makeGraphic(Std.int(panelWidth), Std.int(panelHeight), FlxColor.TRANSPARENT, true);
    FlxSpriteUtil.drawRoundRect(panel, 1.5, 1.5, panelWidth - 3, panelHeight - 3, 34, 34, PANEL_COLOR, {thickness: 3, color: BORDER_COLOR});
    panel.scrollFactor.set();
    panel.camera = sheetCamera;
    insert(1, panel);
    elements.unshift({sprite: panel, x: 0, y: 0});

    tween?.cancel();
    slide = 1;
    tween = FlxTween.num(1, 0, 0.24, {ease: FlxEase.quartOut}, value -> slide = value);
    layout();
  }

  public function cancel():Void
  {
    if (!isOpen || closing) return;
    FunkinSound.playOnce(funkin.Paths.sound('ui/main-menu/cancel-menu'), 0.4);
    close();
  }

  public function close(?then:Void->Void):Void
  {
    if (!isOpen) return;
    closing = true;
    tween?.cancel();
    tween = FlxTween.num(slide, 1, 0.16, {
      ease: FlxEase.quartIn,
      onComplete: _ ->
      {
        tween = null;
        isOpen = false;
        closing = false;
        visible = false;
        clearPanel();
        if (then != null) then();
      }
    }, value -> slide = value);
  }

  public function handleInput(controls:Controls):Void
  {
    if (!isOpen || closing) return;
    final selectable:Array<SheetButton> = allButtons().filter(button -> button.option.disabled != true);

    if (controls.UI_DOWN_P || controls.UI_UP_P)
    {
      if (selectable.length > 0)
      {
        var index:Int = selectable.indexOf(allButtons()[focused] ?? selectable[0]);
        index = focused < 0 ? 0 : (index + (controls.UI_DOWN_P ? 1 : -1) + selectable.length) % selectable.length;
        focused = allButtons().indexOf(selectable[index]);
        FunkinSound.playOnce(funkin.Paths.sound('ui/main-menu/scroll-menu'), 0.4);
      }
    }
    else if (controls.ACCEPT_P && focused >= 0)
    {
      choose(allButtons()[focused]);
      return;
    }
    else if (controls.BACK_P)
    {
      cancel();
      return;
    }

    #if FLX_MOUSE
    if (FlxG.mouse.justMoved || FlxG.mouse.justPressed || FlxG.mouse.justReleased)
      handlePointer(FlxG.mouse.getWorldPosition(sheetCamera), FlxG.mouse.justPressed, FlxG.mouse.justReleased, true);
    #end

    #if FEATURE_TOUCH_CONTROLS
    if (TouchUtil.touch != null && (TouchUtil.justPressed || TouchUtil.pressed || TouchUtil.justReleased))
      handlePointer(TouchUtil.touch.getWorldPosition(sheetCamera), TouchUtil.justPressed, TouchUtil.justReleased, false);
    #end
  }

  function handlePointer(point:FlxPoint, justPressed:Bool, justReleased:Bool, hover:Bool):Void
  {
    final hit:Int = buttonAt(point.x, point.y);
    final insidePanel:Bool = point.x >= panelX && point.x <= panelX + panelWidth && point.y >= panelY && point.y <= panelY + panelHeight;
    point.put();

    if (justPressed) pressedIndex = insidePanel ? hit : -1;

    if (hover || pressedIndex >= 0) focused = pressedIndex >= 0 ? (hit == pressedIndex ? hit : -1) : hit;

    if (!justReleased) return;
    final started:Int = pressedIndex;
    pressedIndex = -2;
    if (started == -1 && !insidePanel)
    {
      cancel();
      return;
    }
    if (started >= 0 && started == hit) choose(allButtons()[hit]);
  }

  function choose(button:Null<SheetButton>):Void
  {
    if (button == null || button.option.disabled == true) return;
    if (button == cancelButton)
    {
      cancel();
      return;
    }
    FunkinSound.playOnce(funkin.Paths.sound('ui/main-menu/confirm-menu'), 0.4);
    funkin.util.mobile.DeviceSupport.haptic(funkin.util.mobile.DeviceSupport.UIHaptic.TAP);
    close(button.option.action);
  }

  function buttonAt(x:Float, y:Float):Int
  {
    final list:Array<SheetButton> = allButtons();
    for (i in 0...list.length)
    {
      final button:SheetButton = list[i];
      final top:Float = panelY + button.y;
      if (x >= panelX + PADDING && x <= panelX + panelWidth - PADDING && y >= top && y <= top + button.height) return i;
    }
    return -1;
  }

  function allButtons():Array<SheetButton>
  {
    return cancelButton == null ? buttons : buttons.concat([cancelButton]);
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (!visible) return;
    layout();
  }

  function layout():Void
  {
    dim.alpha = 0.62 * (1 - slide);
    final offset:Float = slide * (panelHeight + 40);
    for (element in elements)
    {
      element.sprite.x = panelX + element.x;
      element.sprite.y = panelY + element.y + offset;
      element.sprite.alpha = 1 - slide * 0.6;
    }

    final list:Array<SheetButton> = allButtons();
    for (i in 0...list.length)
    {
      final button:SheetButton = list[i];
      final disabled:Bool = button.option.disabled == true;
      button.highlight.visible = i == focused && !disabled;
      button.label.alpha = disabled ? 0.35 : 1;
      if (button.detail != null) button.detail.alpha = disabled ? 0.3 : 0.85;
    }
  }

  function makeButton(option:ModMenuSheetOption, width:Float, y:Float, isCancel:Bool = false):SheetButton
  {
    final hasDetail:Bool = option.detail != null && option.detail.length > 0;
    final height:Float = BUTTON_HEIGHT + (hasDetail ? DETAIL_HEIGHT : 0);

    final background:FlxSprite = roundRect(width, height, isCancel ? 0xFF1C1C22 : BUTTON_COLOR);
    addElement(background, PADDING, y);
    final highlight:FlxSprite = roundRect(width, height, HIGHLIGHT_COLOR);
    highlight.visible = false;
    addElement(highlight, PADDING, y);

    final color:FlxColor = option.destructive == true ? DESTRUCTIVE_COLOR : (isCancel ? MUTED_COLOR : FlxColor.WHITE);
    final label:FlxText = makeText(option.label, 32, color, width - 24);
    addElement(label, PADDING + 12, y + (hasDetail ? 10 : (height - label.height) / 2));

    var detail:Null<FlxText> = null;
    if (hasDetail)
    {
      detail = makeText(option.detail, 20, MUTED_COLOR, width - 24);
      addElement(detail, PADDING + 12, y + 10 + label.height);
    }

    return {
      option: option,
      background: background,
      highlight: highlight,
      label: label,
      detail: detail,
      y: y,
      height: height
    };
  }

  function roundRect(width:Float, height:Float, color:FlxColor):FlxSprite
  {
    final sprite:FlxSprite = new FlxSprite().makeGraphic(Std.int(width), Std.int(height), FlxColor.TRANSPARENT, true);
    FlxSpriteUtil.drawRoundRect(sprite, 0, 0, width, height, 22, 22, color);
    return sprite;
  }

  function makeText(text:String, size:Int, color:FlxColor, width:Float, align:FlxTextAlign = CENTER):FlxText
  {
    final field:FlxText = new FlxText(0, 0, width, text);
    field.setFormat(fontPath, size, color, align);
    field.letterSpacing = 1;
    return field;
  }

  function addElement(sprite:FlxSprite, x:Float, y:Float):Void
  {
    sprite.scrollFactor.set();
    sprite.camera = sheetCamera;
    add(sprite);
    elements.push({sprite: sprite, x: x, y: y});
  }

  function clearPanel():Void
  {
    for (element in elements)
    {
      remove(element.sprite, true);
      element.sprite.destroy();
    }
    elements = [];
    buttons = [];
    cancelButton = null;
    panel = null;
  }
}
