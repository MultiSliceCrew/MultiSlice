package funkin.ui.options;

import flixel.FlxSprite;
import flixel.math.FlxMath;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import funkin.audio.FunkinSound;
import funkin.data.notestyle.NoteStyleRegistry;
import funkin.graphics.FunkinCamera;
import funkin.play.notes.NoteColors;
import funkin.play.notes.NoteColors.NoteColorStyle;
import funkin.play.notes.NoteSprite;
import funkin.play.notes.StrumlineNote;
import funkin.play.notes.notestyle.NoteStyle;
import funkin.ui.Page;
import funkin.util.TouchUtil;
import openfl.display.BitmapData;
#if FEATURE_TOUCH_CONTROLS
import funkin.touch.ui.FunkinBackButton;
#end

using StringTools;

typedef NoteColorPreset =
{
  name:String,
  colors:Array<FlxColor>,
  ?seconds:Array<FlxColor>,
  ?style:NoteColorStyle
}

class NoteColorsMenu extends Page<OptionsState.OptionsMenuPageName>
{
  static final WHEEL_RADIUS:Int = 155;

  static final WHEEL_X:Float = 885;

  static final WHEEL_Y:Float = 290;

  static final BAR_X:Float = 1090;

  static final BAR_WIDTH:Int = 36;

  static final COLUMN_X:Float = 90;

  static final COLUMN_SPACING:Float = 135;

  static final STRUM_Y:Float = 190;

  static final NOTE_START_Y:Float = 390;

  static final NOTE_TRAVEL:Float = 1.3;

  static final PALETTE:Array<FlxColor> = [
    0xFFF9393F, 0xFFFF5C5C, 0xFFFF8A1E, 0xFFFFB347, 0xFFFFE135, 0xFFFFF27A, 0xFFC6FF3B, 0xFF9BFF3B, 0xFF12FA05, 0xFF2EE8A0, 0xFF1EE8C8, 0xFF00FFFF,
    0xFF8AE3FF, 0xFF3BA7FF, 0xFF2E4BFF, 0xFF1542B7, 0xFF5B2DFF, 0xFF8A3BFF, 0xFFB86BFF, 0xFFC24B99, 0xFFFF5CCB, 0xFFFF8AA8, 0xFFFF2E88, 0xFF8B1E3F,
    0xFFFFFFFF, 0xFFD8D8D8, 0xFFA8A8A8, 0xFF7A7A7A, 0xFF4A4A4A, 0xFF1E1E1E, 0xFF8B5A2B, 0xFFD2A26B
  ];

  static final PRESETS:Array<NoteColorPreset> = [
    {name: 'Default', colors: [0xFFC24B99, 0xFF00FFFF, 0xFF12FA05, 0xFFF9393F]},
    {name: 'Pastel', colors: [0xFFE6A0FF, 0xFFA0E8FF, 0xFFA8FFA0, 0xFFFFA0A8]},
    {name: 'Neon', colors: [0xFFFF00FF, 0xFF00E5FF, 0xFF39FF14, 0xFFFF073A]},
    {name: 'Ocean', colors: [0xFF3B5BFF, 0xFF1EC8E8, 0xFF2EE8A0, 0xFF6B8BFF]},
    {name: 'Sunset', colors: [0xFFFF5C8A, 0xFFFF8A1E, 0xFFFFD23B, 0xFFFF3B3B]},
    {name: 'Forest', colors: [0xFF6B8E23, 0xFF2E8B57, 0xFF9ACD32, 0xFF8B5A2B]},
    {name: 'Candy', colors: [0xFFFF5CCB, 0xFF8AE3FF, 0xFFFFF27A, 0xFFFF8AA8]},
    {name: 'Mono', colors: [0xFFBBBBBB, 0xFFDDDDDD, 0xFF999999, 0xFFFFFFFF]},
    {name: 'Inverted', colors: [0xFF3DB466, 0xFFFF0000, 0xFFED05FA, 0xFF06C6C0]},
    {name: 'Gold', colors: [0xFFFFC83B, 0xFFFFE135, 0xFFFFB347, 0xFFFFD86B]},
    {name: 'Vaporwave', colors: [0xFFFF71CE, 0xFF01CDFE, 0xFF05FFA1, 0xFFB967FF], seconds: [0xFF01CDFE, 0xFFB967FF, 0xFFFF71CE, 0xFF05FFA1], style: MIX},
    {name: 'Fire', colors: [0xFFFF3B3B, 0xFFFF5C1E, 0xFFFF8A1E, 0xFFFFB347], seconds: [0xFFFFE135, 0xFFFFE135, 0xFFFFF27A, 0xFFFF3B3B], style: MIX},
    {name: 'Ice', colors: [0xFF8AE3FF, 0xFFD8F6FF, 0xFF3BA7FF, 0xFF1EE8C8], seconds: [0xFF2E4BFF, 0xFF3BA7FF, 0xFFFFFFFF, 0xFF8AE3FF], style: MIX},
    {name: 'Toxic', colors: [0xFF9BFF3B, 0xFF12FA05, 0xFFC6FF3B, 0xFF2EE8A0], seconds: [0xFF8A3BFF, 0xFF5B2DFF, 0xFF12FA05, 0xFFB86BFF], style: PULSE},
    {name: 'Heartbeat', colors: [0xFFFF2E88, 0xFFFF5C8A, 0xFFF9393F, 0xFFFF8AA8], seconds: [0xFF8B1E3F, 0xFFFFFFFF, 0xFF8B1E3F, 0xFFFFFFFF], style: PULSE},
    {name: 'Aurora', colors: [0xFF2EE8A0, 0xFF1EE8C8, 0xFF8A3BFF, 0xFF3BA7FF], seconds: [0xFF8A3BFF, 0xFF2EE8A0, 0xFF3BA7FF, 0xFFFF5CCB], style: SHIFT},
    {name: 'Rainbow', colors: [0xFFF9393F, 0xFFFFE135, 0xFF12FA05, 0xFF2E4BFF], style: RAINBOW},
    {name: 'Balanced', colors: evenHues(0.72, 0.17)},
    {name: 'Soft', colors: evenHues(0.86, 0.09)},
    {name: 'Deep', colors: evenHues(0.52, 0.19)},
    {name: 'Glow', colors: evenHues(0.8, 0.2), seconds: evenHues(0.97, 0.05), style: MIX},
    {name: 'Sunrise', colors: FlxColor.gradientPerceptual(0xFF8A3BFF, 0xFFFFB347, 4)},
    {name: 'Lagoon', colors: FlxColor.gradientPerceptual(0xFF1542B7, 0xFF2EE8A0, 4)}
  ];

  static function evenHues(lightness:Float, chroma:Float):Array<FlxColor>
  {
    return [for (hue in [340.0, 205.0, 145.0, 25.0]) FlxColor.fromOKLCH(lightness, chroma, hue)];
  }

  var menuCamera:FunkinCamera;

  var strums:Array<Null<StrumlineNote>> = [];

  var notes:Array<Null<NoteSprite>> = [];

  var noteTimers:Array<Float> = [];

  var swatchesA:Array<FlxSprite> = [];

  var swatchesB:Array<FlxSprite> = [];

  var styleLabels:Array<FlxText> = [];

  var selector:FlxSprite;

  var wheel:FlxSprite;

  var wheelCursor:FlxSprite;

  var bar:FlxSprite;

  var barBitmap:BitmapData;

  var barCursor:FlxSprite;

  var hexText:FlxText;

  var infoText:FlxText;

  var hintText:FlxText;

  var styleButton:FlxSprite;

  var styleButtonText:FlxText;

  var slotButton:FlxSprite;

  var slotButtonText:FlxText;

  var applyAllButton:FlxSprite;

  var resetButton:FlxSprite;

  var resetAllButton:FlxSprite;

  var presetButton:FlxSprite;

  var paletteSwatches:Array<FlxSprite> = [];

  var paletteCursor:FlxSprite;

  var presetIndex:Int = -1;

  var selected:Int = 0;

  var editingSecond:Bool = false;

  var hue:Float = 0;

  var saturation:Float = 1;

  var brightness:Float = 1;

  var dragging:String = '';

  var dirty:Bool = false;

  var inputCooldown:Float = 0;

  var flashText:String = '';

  var flashTime:Float = 0;

  public function new()
  {
    super();

    menuCamera = new FunkinCamera('noteColorsMenu');
    menuCamera.bgColor = 0x0;
    FlxG.cameras.add(menuCamera, false);
    camera = menuCamera;

    final title:FlxText = makeText(0, 30, FlxG.width, 'NOTE COLORS', 44);
    title.alignment = CENTER;
    add(title);

    add(new FlxSprite(40, 96).makeGraphic(600, 520, 0x99000000));
    add(new FlxSprite(670, 96).makeGraphic(570, 520, 0x99000000));

    selector = new FlxSprite().makeGraphic(124, 330, FlxColor.WHITE);
    selector.alpha = 0.16;
    add(selector);

    infoText = makeText(40, 104, 600, '', 22);
    infoText.alignment = CENTER;
    infoText.color = 0xFFFFE08A;
    add(infoText);

    buildPreview();

    wheel = new FlxSprite(WHEEL_X - WHEEL_RADIUS, WHEEL_Y - WHEEL_RADIUS).loadGraphic(buildWheel());
    wheel.antialiasing = true;
    add(wheel);

    wheelCursor = new FlxSprite().loadGraphic(buildRing(24));
    wheelCursor.antialiasing = true;
    add(wheelCursor);

    barBitmap = buildBar();
    bar = new FlxSprite(BAR_X, WHEEL_Y - WHEEL_RADIUS).loadGraphic(barBitmap, false, 0, 0, true, 'noteColorsBar');
    add(bar);

    barCursor = new FlxSprite().makeGraphic(BAR_WIDTH + 12, 6, FlxColor.WHITE);
    add(barCursor);

    hexText = makeText(670, WHEEL_Y + WHEEL_RADIUS + 12, 570, '', 30);
    hexText.alignment = CENTER;
    add(hexText);

    final columns:Int = 16;
    final paletteWidth:Float = columns * 34 - 4;
    final paletteX:Float = 670 + (570 - paletteWidth) / 2;
    for (i in 0...PALETTE.length)
    {
      final swatch:FlxSprite = new FlxSprite(paletteX + (i % columns) * 34, 528 + Std.int(i / columns) * 36).makeGraphic(30, 30, FlxColor.WHITE);
      swatch.color = PALETTE[i];
      add(swatch);
      paletteSwatches.push(swatch);
    }
    paletteCursor = new FlxSprite().makeGraphic(36, 36, FlxColor.WHITE);
    paletteCursor.alpha = 0;
    insert(members.indexOf(paletteSwatches[0]), paletteCursor);

    styleButton = makeButton(60, 506, 180, '');
    styleButtonText = lastButtonText;
    slotButton = makeButton(250, 506, 180, '');
    slotButtonText = lastButtonText;
    applyAllButton = makeButton(440, 506, 180, 'APPLY ALL');
    resetButton = makeButton(60, 560, 180, 'RESET');
    resetAllButton = makeButton(250, 560, 180, 'RESET ALL');
    presetButton = makeButton(440, 560, 180, 'PRESETS');

    hintText = makeText(0, 632, FlxG.width, '', 18);
    hintText.alignment = CENTER;
    #if FEATURE_TOUCH_CONTROLS
    hintText.text = 'Tap an arrow, drag the circle and bar, tap a color. Tap the code to type it.';
    #else
    hintText.text = 'LEFT/RIGHT arrow  UP/DOWN brightness  E style  X color A/B  C palette  P preset\nH type code  CTRL+C/CTRL+V copy and paste  F apply to all  R reset';
    #end
    add(hintText);

    #if FEATURE_TOUCH_CONTROLS
    final backButton:FunkinBackButton = new FunkinBackButton(FlxG.width - 150, FlxG.height - 120, FlxColor.WHITE, exit, 0.6);
    add(backButton);
    #end

    select(0);
  }

  var lastButtonText:FlxText;

  function makeText(x:Float, y:Float, width:Float, text:String, size:Int):FlxText
  {
    final result:FlxText = new FlxText(x, y, width, text, size);
    result.setFormat(funkin.assets.Paths.font('ui/fonts/VCR OSD Mono'), size, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
    result.borderSize = 2;
    return result;
  }

  function makeButton(x:Float, y:Float, width:Int, label:String):FlxSprite
  {
    final button:FlxSprite = new FlxSprite(x, y).makeGraphic(width, 44, 0xFF2B2B40);
    add(button);
    final text:FlxText = makeText(x, y + 9, width, label, 24);
    text.alignment = CENTER;
    add(text);
    lastButtonText = text;
    return button;
  }

  function buildPreview():Void
  {
    var style:Null<NoteStyle> = null;
    try
    {
      style = NoteStyleRegistry.instance.fetchDefault();
    }
    catch (_:Dynamic)
    {
      style = null;
    }

    for (i in 0...4)
    {
      final centerX:Float = columnCenter(i);

      var strum:Null<StrumlineNote> = null;
      var note:Null<NoteSprite> = null;
      if (style != null)
      {
        try
        {
          strum = new StrumlineNote(style, true, i);
          strum.x = centerX - strum.width / 2;
          strum.y = STRUM_Y - strum.height / 2;
          add(strum);
        }
        catch (_:Dynamic)
        {
          strum = null;
        }
        try
        {
          note = new NoteSprite(style, i);
          note.direction = i;
          note.scale.set(style.getNoteScale(), style.getNoteScale());
          note.updateHitbox();
          note.x = centerX - note.width / 2;
          note.y = NOTE_START_Y - note.height / 2;
          note.active = true;
          add(note);
        }
        catch (_:Dynamic)
        {
          note = null;
        }
      }
      strums.push(strum);
      notes.push(note);
      noteTimers.push(i * NOTE_TRAVEL / 4);

      final swatchA:FlxSprite = new FlxSprite(centerX - 44, 460).makeGraphic(44, 28, FlxColor.WHITE);
      add(swatchA);
      swatchesA.push(swatchA);
      final swatchB:FlxSprite = new FlxSprite(centerX, 460).makeGraphic(44, 28, FlxColor.WHITE);
      add(swatchB);
      swatchesB.push(swatchB);
      final label:FlxText = makeText(centerX - 62, 434, 124, '', 16);
      label.alignment = CENTER;
      add(label);
      styleLabels.push(label);
    }
  }

  function columnCenter(index:Int):Float
  {
    return COLUMN_X + 60 + index * COLUMN_SPACING;
  }

  function buildWheel():BitmapData
  {
    final size:Int = WHEEL_RADIUS * 2;
    final bitmap:BitmapData = new BitmapData(size, size, true, 0);
    bitmap.lock();
    for (py in 0...size)
    {
      for (px in 0...size)
      {
        final dx:Float = px + 0.5 - WHEEL_RADIUS;
        final dy:Float = py + 0.5 - WHEEL_RADIUS;
        final distance:Float = Math.sqrt(dx * dx + dy * dy);
        if (distance > WHEEL_RADIUS) continue;
        final angle:Float = (Math.atan2(dy, dx) * 180 / Math.PI + 360) % 360;
        var color:FlxColor = FlxColor.fromHSB(angle, Math.min(1, distance / WHEEL_RADIUS), 1);
        color.alphaFloat = Math.max(0, Math.min(1, WHEEL_RADIUS - distance));
        bitmap.setPixel32(px, py, color);
      }
    }
    bitmap.unlock();
    return bitmap;
  }

  function buildRing(size:Int):BitmapData
  {
    final bitmap:BitmapData = new BitmapData(size, size, true, 0);
    final radius:Float = size / 2;
    for (py in 0...size)
    {
      for (px in 0...size)
      {
        final dx:Float = px + 0.5 - radius;
        final dy:Float = py + 0.5 - radius;
        final distance:Float = Math.sqrt(dx * dx + dy * dy);
        if (distance <= radius && distance >= radius - 3) bitmap.setPixel32(px, py, FlxColor.WHITE);
        else if (distance < radius - 3 && distance >= radius - 5) bitmap.setPixel32(px, py, FlxColor.BLACK);
      }
    }
    return bitmap;
  }

  function buildBar():BitmapData
  {
    final height:Int = WHEEL_RADIUS * 2;
    final bitmap:BitmapData = new BitmapData(BAR_WIDTH, height, true, 0);
    bitmap.lock();
    for (py in 0...height)
    {
      final level:Int = Math.round(255 * (1 - py / (height - 1)));
      final color:FlxColor = FlxColor.fromRGB(level, level, level);
      for (px in 0...BAR_WIDTH)
        bitmap.setPixel32(px, py, color);
    }
    bitmap.unlock();
    return bitmap;
  }

  function redrawBar():Void
  {
    bar.color = FlxColor.fromHSB(hue, saturation, 1);
  }

  function editedColor():FlxColor
  {
    return editingSecond ? NoteColors.getSecond(selected) : NoteColors.get(selected);
  }

  function setEditedColor(color:FlxColor, flush:Bool = false):Void
  {
    if (editingSecond) NoteColors.setSecond(selected, color, flush);
    else
      NoteColors.set(selected, color, flush);
  }

  function select(index:Int):Void
  {
    selected = (index + 4) % 4;
    if (!NoteColors.getStyle(selected).usesSecond) editingSecond = false;
    selector.x = columnCenter(selected) - selector.width / 2;
    selector.y = 132;
    loadEditedColor();
    for (i in 0...4)
      if (strums[i] != null && i != selected) strums[i].playStatic();
    refreshView();
  }

  function loadEditedColor():Void
  {
    final color:FlxColor = editedColor();
    hue = color.hue;
    saturation = color.saturation;
    brightness = color.brightness;
  }

  function applyColor():Void
  {
    setEditedColor(FlxColor.fromHSB(hue, saturation, brightness));
    dirty = true;
    refreshView();
  }

  function refreshView():Void
  {
    redrawBar();
    final angle:Float = hue * Math.PI / 180;
    wheelCursor.x = WHEEL_X + Math.cos(angle) * saturation * WHEEL_RADIUS - wheelCursor.width / 2;
    wheelCursor.y = WHEEL_Y + Math.sin(angle) * saturation * WHEEL_RADIUS - wheelCursor.height / 2;
    barCursor.x = BAR_X - 6;
    barCursor.y = bar.y + (1 - brightness) * (WHEEL_RADIUS * 2 - 1) - barCursor.height / 2;

    final style:NoteColorStyle = NoteColors.getStyle(selected);
    final color:FlxColor = editedColor();
    final custom:Bool = NoteColors.isCustom(selected);
    hexText.text = (style.usesSecond ? (editingSecond ? 'B  ' : 'A  ') : '') + '#' + color.toHexString(false, false) + (custom ? '' : '  (DEFAULT)');

    styleButtonText.text = 'STYLE: ' + style.toString();
    slotButtonText.text = style.usesSecond ? (editingSecond ? 'EDIT: B' : 'EDIT: A') : 'EDIT: A';
    slotButton.alpha = style.usesSecond ? 1 : 0.4;
    slotButtonText.alpha = slotButton.alpha;

    final names:Array<String> = ['LEFT', 'DOWN', 'UP', 'RIGHT'];
    infoText.text = '${names[selected]} - ${describeStyle(style)}';

    var paletteIndex:Int = -1;
    for (i in 0...PALETTE.length)
      if ((PALETTE[i] & 0xFFFFFF) == (color & 0xFFFFFF)) paletteIndex = i;
    if (paletteIndex >= 0)
    {
      paletteCursor.alpha = 1;
      paletteCursor.x = paletteSwatches[paletteIndex].x - 3;
      paletteCursor.y = paletteSwatches[paletteIndex].y - 3;
    }
    else
      paletteCursor.alpha = 0;

    for (i in 0...4)
    {
      final columnStyle:NoteColorStyle = NoteColors.getStyle(i);
      swatchesA[i].color = NoteColors.get(i);
      swatchesB[i].color = columnStyle.usesSecond ? NoteColors.getSecond(i) : NoteColors.get(i);
      swatchesA[i].alpha = swatchesB[i].alpha = (i == selected) ? 1 : 0.75;
      styleLabels[i].text = columnStyle.toString();
      styleLabels[i].color = i == selected ? 0xFFFFE08A : FlxColor.WHITE;
      if (strums[i] != null) strums[i].shader = NoteColors.shaderFor(i);
      if (notes[i] != null) notes[i].shader = NoteColors.shaderFor(i);
    }
  }

  function describeStyle(style:NoteColorStyle):String
  {
    return switch (style)
    {
      case MIX: 'MIX: A in the shade, B in the light';
      case PULSE: 'PULSE: beats between A and B';
      case RAINBOW: 'RAINBOW: cycles every color';
      case SHIFT: 'SHIFT: slides from A to B and back';
      default: 'SOLID: one color';
    }
  }

  function save():Void
  {
    if (!dirty) return;
    dirty = false;
    NoteColors.flush();
  }

  function flash(text:String):Void
  {
    flashText = text;
    flashTime = 1.6;
    hexText.text = text;
  }

  override function exit():Void
  {
    save();
    super.exit();
  }

  override function updateEnabled(elapsed:Float):Void
  {
    NoteColors.update(elapsed);
    animatePreview(elapsed);

    if (flashTime > 0)
    {
      flashTime -= elapsed;
      if (flashTime <= 0) refreshView();
    }

    if (inputCooldown > 0)
    {
      inputCooldown -= elapsed;
      return;
    }

    super.updateEnabled(elapsed);
    if (!enabled) return;

    if (controls.UI_LEFT_P) changeSelection(-1);
    if (controls.UI_RIGHT_P) changeSelection(1);
    if (controls.UI_UP || controls.UI_DOWN)
    {
      brightness = FlxMath.bound(brightness + (controls.UI_UP ? 1 : -1) * elapsed * 0.8, 0, 1);
      applyColor();
    }
    if (controls.UI_UP_R || controls.UI_DOWN_R) save();
    #if FLX_KEYBOARD
    final ctrl:Bool = FlxG.keys.pressed.CONTROL;
    if (ctrl && FlxG.keys.justPressed.C) copyHex();
    else if (ctrl && FlxG.keys.justPressed.V) pasteHex();
    else
    {
      if (FlxG.keys.justPressed.R) resetSelected();
      if (FlxG.keys.justPressed.P) applyNextPreset();
      if (FlxG.keys.justPressed.C) applyPaletteStep();
      if (FlxG.keys.justPressed.E) cycleStyle(FlxG.keys.pressed.SHIFT ? -1 : 1);
      if (FlxG.keys.justPressed.X || FlxG.keys.justPressed.TAB) toggleSlot();
      if (FlxG.keys.justPressed.F) applyToAll();
      if (FlxG.keys.justPressed.H) typeHex();
    }
    #end

    handlePointer();
  }

  function animatePreview(elapsed:Float):Void
  {
    for (i in 0...4)
    {
      final note:Null<NoteSprite> = notes[i];
      if (note == null) continue;
      noteTimers[i] += elapsed;
      if (noteTimers[i] >= NOTE_TRAVEL)
      {
        noteTimers[i] -= NOTE_TRAVEL;
        if (strums[i] != null)
        {
          strums[i].playConfirm();
          final strum:StrumlineNote = strums[i];
          FlxTween.num(0, 1, 0.18, {onComplete: _ -> if (strum.exists) strum.playStatic()});
        }
      }
      final progress:Float = noteTimers[i] / NOTE_TRAVEL;
      final y:Float = FlxMath.lerp(NOTE_START_Y, STRUM_Y, progress);
      note.y = y - note.height / 2;
      note.alpha = Math.min(1, progress * 5) * (progress > 0.97 ? 0 : 1);
    }
  }

  function changeSelection(change:Int):Void
  {
    save();
    FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu'), 0.4);
    select(selected + change);
  }

  function cycleStyle(change:Int):Void
  {
    final all:Array<NoteColorStyle> = NoteColorStyle.ALL;
    final current:Int = all.indexOf(NoteColors.getStyle(selected));
    final next:NoteColorStyle = all[(current + change + all.length) % all.length];
    NoteColors.setStyle(selected, next, true);
    if (!next.usesSecond) editingSecond = false;
    loadEditedColor();
    FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu'), 0.5);
    refreshView();
  }

  function toggleSlot():Void
  {
    if (!NoteColors.getStyle(selected).usesSecond)
    {
      FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu'), 0.4);
      return;
    }
    save();
    editingSecond = !editingSecond;
    loadEditedColor();
    FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu'), 0.4);
    refreshView();
  }

  function applyToAll():Void
  {
    for (i in 0...4)
      if (i != selected) NoteColors.copyTo(selected, i);
    NoteColors.flush();
    FunkinSound.playOnce(Paths.sound('ui/main-menu/confirm-menu'), 0.5);
    refreshView();
    flash('APPLIED TO ALL ARROWS');
  }

  function resetSelected():Void
  {
    NoteColors.reset(selected);
    editingSecond = false;
    FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu'), 0.6);
    select(selected);
  }

  function applyPaletteColor(color:FlxColor):Void
  {
    setEditedColor(color, true);
    FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu'), 0.4);
    loadEditedColor();
    refreshView();
  }

  function applyPaletteStep():Void
  {
    final current:FlxColor = editedColor();
    var index:Int = -1;
    for (i in 0...PALETTE.length)
      if ((PALETTE[i] & 0xFFFFFF) == (current & 0xFFFFFF)) index = i;
    applyPaletteColor(PALETTE[(index + 1) % PALETTE.length]);
  }

  function applyNextPreset():Void
  {
    presetIndex = (presetIndex + 1) % PRESETS.length;
    final preset:NoteColorPreset = PRESETS[presetIndex];
    for (i in 0...4)
    {
      NoteColors.set(i, preset.colors[i]);
      if (preset.seconds != null) NoteColors.setSecond(i, preset.seconds[i]);
      NoteColors.setStyle(i, preset.style ?? SOLID);
    }
    NoteColors.flush();
    editingSecond = false;
    FunkinSound.playOnce(Paths.sound('ui/main-menu/confirm-menu'), 0.5);
    select(selected);
    flash('PRESET: ' + preset.name.toUpperCase() + '  (${presetIndex + 1}/${PRESETS.length})');
  }

  function resetAll():Void
  {
    NoteColors.resetAll();
    editingSecond = false;
    FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu'), 0.6);
    select(selected);
  }

  function copyHex():Void
  {
    lime.system.Clipboard.text = '#' + editedColor().toHexString(false, false);
    FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu'), 0.5);
    flash('COPIED #' + editedColor().toHexString(false, false));
  }

  function pasteHex():Void
  {
    final text:Null<String> = lime.system.Clipboard.text;
    if (!applyHex(text)) flash('NOT A COLOR CODE');
  }

  function applyHex(text:Null<String>):Bool
  {
    if (text == null) return false;
    var clean:String = text.trim().replace('#', '').replace('0x', '').toUpperCase();
    if (clean.length == 3) clean = [for (i in 0...3) clean.charAt(i) + clean.charAt(i)].join('');
    if (clean.length == 8) clean = clean.substr(2);
    if (clean.length == 6 && ~/^[0-9A-F]{6}$/.match(clean))
    {
      final value:Null<Int> = Std.parseInt('0x' + clean);
      if (value == null) return false;
      applyPaletteColor(FlxColor.fromInt(value | 0xFF000000));
      return true;
    }
    final parsed:Null<FlxColor> = flixel.util.FlxColorSpace.parseCSS(text);
    if (parsed == null) return false;
    applyPaletteColor(FlxColor.fromInt(parsed | 0xFF000000));
    return true;
  }

  function typeHex():Void
  {
    #if sys
    enabled = false;
    FlxG.state.openSubState(new funkin.ui.online.OnlineTextInput('Color code, name, rgb(), hsl() or oklch()', editedColor().toHexString(false, false), result ->
    {
      enabled = true;
      inputCooldown = 0.15;
      if (result != null && !applyHex(result)) flash('NOT A COLOR CODE');
    }, 40, false, ~/[0-9A-Za-z#(),.%\/ -]/));
    #end
  }

  function handlePointer():Void
  {
    final pointer = TouchUtil.touch;
    if (pointer == null) return;
    final px:Float = pointer.gameX;
    final py:Float = pointer.gameY;

    if (TouchUtil.justPressed)
    {
      final buttons:Array<{sprite:FlxSprite, action:Void->Void}> = [
        {sprite: resetButton, action: resetSelected},
        {sprite: resetAllButton, action: resetAll},
        {sprite: presetButton, action: applyNextPreset},
        {sprite: styleButton, action: () -> cycleStyle(1)},
        {sprite: slotButton, action: toggleSlot},
        {sprite: applyAllButton, action: applyToAll}
      ];
      for (button in buttons)
      {
        if (inside(button.sprite, px, py))
        {
          FlxTween.cancelTweensOf(button.sprite);
          button.sprite.scale.set(0.92, 0.92);
          FlxTween.tween(button.sprite.scale, {x: 1, y: 1}, 0.2, {ease: FlxEase.backOut});
          button.action();
          return;
        }
      }
      if (inside(hexText, px, py))
      {
        typeHex();
        return;
      }
      for (i in 0...paletteSwatches.length)
      {
        if (inside(paletteSwatches[i], px, py))
        {
          applyPaletteColor(PALETTE[i]);
          return;
        }
      }
      for (i in 0...4)
      {
        if (inside(swatchesB[i], px, py) && i == selected && NoteColors.getStyle(i).usesSecond)
        {
          if (!editingSecond) toggleSlot();
          return;
        }
        if (inside(swatchesA[i], px, py) && i == selected)
        {
          if (editingSecond) toggleSlot();
          return;
        }
        if (Math.abs(px - columnCenter(i)) < 62 && py > 130 && py < 500)
        {
          if (i != selected) changeSelection(i - selected);
          return;
        }
      }
      final dx:Float = px - WHEEL_X;
      final dy:Float = py - WHEEL_Y;
      if (Math.sqrt(dx * dx + dy * dy) <= WHEEL_RADIUS + 12) dragging = 'wheel';
      else if (px >= BAR_X - 16 && px <= BAR_X + BAR_WIDTH + 16 && py >= bar.y - 12 && py <= bar.y + bar.height + 12) dragging = 'bar';
    }

    if (dragging != '' && TouchUtil.pressed)
    {
      if (dragging == 'wheel')
      {
        final dx:Float = px - WHEEL_X;
        final dy:Float = py - WHEEL_Y;
        hue = (Math.atan2(dy, dx) * 180 / Math.PI + 360) % 360;
        saturation = Math.min(1, Math.sqrt(dx * dx + dy * dy) / WHEEL_RADIUS);
        if (brightness < 0.05) brightness = 1;
      }
      else
      {
        brightness = FlxMath.bound(1 - (py - bar.y) / bar.height, 0, 1);
      }
      applyColor();
    }

    if (dragging != '' && (TouchUtil.justReleased || !TouchUtil.pressed))
    {
      dragging = '';
      save();
    }
  }

  function inside(sprite:FlxSprite, px:Float, py:Float):Bool
  {
    return px >= sprite.x && px <= sprite.x + sprite.width && py >= sprite.y && py <= sprite.y + sprite.height;
  }

  override function destroy():Void
  {
    save();
    super.destroy();
    if (FlxG.cameras.list.contains(menuCamera)) FlxG.cameras.remove(menuCamera);
  }
}
