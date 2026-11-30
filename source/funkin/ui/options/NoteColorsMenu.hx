package funkin.ui.options;

import flixel.FlxSprite;
import flixel.math.FlxMath;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.audio.FunkinSound;
import funkin.data.notestyle.NoteStyleRegistry;
import funkin.graphics.FunkinCamera;
import funkin.play.notes.NoteColors;
import funkin.play.notes.NoteSprite;
import funkin.play.notes.StrumlineNote;
import funkin.play.notes.notestyle.NoteStyle;
import funkin.ui.Page;
import funkin.util.TouchUtil;
import openfl.display.BitmapData;
#if FEATURE_TOUCH_CONTROLS
import funkin.touch.ui.FunkinBackButton;
#end

class NoteColorsMenu extends Page<OptionsState.OptionsMenuPageName>
{
  static final WHEEL_RADIUS:Int = 170;

  static final WHEEL_X:Float = 880;

  static final WHEEL_Y:Float = 330;

  static final BAR_X:Float = 1090;

  static final BAR_WIDTH:Int = 36;

  static final COLUMN_X:Float = 90;

  static final COLUMN_SPACING:Float = 135;

  static final STRUM_Y:Float = 200;

  static final NOTE_Y:Float = 380;

  var menuCamera:FunkinCamera;

  var strums:Array<Null<StrumlineNote>> = [];

  var notes:Array<Null<NoteSprite>> = [];

  var swatches:Array<FlxSprite> = [];

  var selector:FlxSprite;

  var wheel:FlxSprite;

  var wheelCursor:FlxSprite;

  var bar:FlxSprite;

  var barBitmap:BitmapData;

  var barCursor:FlxSprite;

  var hexText:FlxText;

  var hintText:FlxText;

  var resetButton:FlxSprite;

  var resetAllButton:FlxSprite;

  var presetButton:FlxSprite;

  var paletteSwatches:Array<FlxSprite> = [];

  var presetIndex:Int = -1;

  static final PALETTE:Array<FlxColor> = [
    0xFFF9393F, 0xFFFF8A1E, 0xFFFFE135, 0xFF9BFF3B, 0xFF12FA05, 0xFF1EE8C8, 0xFF00FFFF, 0xFF3BA7FF, 0xFF2E4BFF, 0xFFC24B99, 0xFF8A3BFF,
    0xFFFF5CCB, 0xFFEDEDED, 0xFF8C8C8C, 0xFF2A2A2A, 0xFF8B5A2B
  ];

  static final PRESETS:Array<{name:String, colors:Array<FlxColor>}> = [
    {name: 'Default', colors: [0xFFC24B99, 0xFF00FFFF, 0xFF12FA05, 0xFFF9393F]},
    {name: 'Pastel', colors: [0xFFE6A0FF, 0xFFA0E8FF, 0xFFA8FFA0, 0xFFFFA0A8]},
    {name: 'Neon', colors: [0xFFFF00FF, 0xFF00E5FF, 0xFF39FF14, 0xFFFF073A]},
    {name: 'Ocean', colors: [0xFF3B5BFF, 0xFF1EC8E8, 0xFF2EE8A0, 0xFF6B8BFF]},
    {name: 'Sunset', colors: [0xFFFF5C8A, 0xFFFF8A1E, 0xFFFFD23B, 0xFFFF3B3B]},
    {name: 'Forest', colors: [0xFF6B8E23, 0xFF2E8B57, 0xFF9ACD32, 0xFF8B5A2B]},
    {name: 'Candy', colors: [0xFFFF5CCB, 0xFF8AE3FF, 0xFFFFF27A, 0xFFFF8AA8]},
    {name: 'Mono', colors: [0xFFBBBBBB, 0xFFDDDDDD, 0xFF999999, 0xFFFFFFFF]},
    {name: 'Inverted', colors: [0xFF3DB466, 0xFFFF0000, 0xFFED05FA, 0xFF06C6C0]}
  ];

  var selected:Int = 0;

  var hue:Float = 0;

  var saturation:Float = 1;

  var brightness:Float = 1;

  var dragging:String = '';

  var confirmTimer:Float = 0;

  var dirty:Bool = false;

  public function new()
  {
    super();

    menuCamera = new FunkinCamera('noteColorsMenu');
    menuCamera.bgColor = 0x0;
    FlxG.cameras.add(menuCamera, false);
    camera = menuCamera;

    final title:FlxText = makeText(0, 40, FlxG.width, 'NOTE COLORS', 44);
    title.alignment = CENTER;
    add(title);

    final panel:FlxSprite = new FlxSprite(40, 110).makeGraphic(600, 470, 0x99000000);
    add(panel);
    final wheelPanel:FlxSprite = new FlxSprite(670, 110).makeGraphic(570, 470, 0x99000000);
    add(wheelPanel);

    selector = new FlxSprite().makeGraphic(120, 380, FlxColor.WHITE);
    selector.alpha = 0.18;
    add(selector);

    buildPreview();

    wheel = new FlxSprite(WHEEL_X - WHEEL_RADIUS, WHEEL_Y - WHEEL_RADIUS).loadGraphic(buildWheel());
    wheel.antialiasing = true;
    add(wheel);

    wheelCursor = new FlxSprite().loadGraphic(buildRing(22));
    wheelCursor.antialiasing = true;
    add(wheelCursor);

    barBitmap = new BitmapData(BAR_WIDTH, WHEEL_RADIUS * 2, true, 0);
    bar = new FlxSprite(BAR_X, WHEEL_Y - WHEEL_RADIUS).loadGraphic(barBitmap, false, 0, 0, true, 'noteColorsBar');
    add(bar);

    barCursor = new FlxSprite().makeGraphic(BAR_WIDTH + 12, 6, FlxColor.WHITE);
    add(barCursor);

    hexText = makeText(670, WHEEL_Y + WHEEL_RADIUS + 18, 570, '', 30);
    hexText.alignment = CENTER;
    add(hexText);

    resetButton = makeButton(60, 520, 170, 'RESET');
    resetAllButton = makeButton(255, 520, 170, 'RESET ALL');
    presetButton = makeButton(450, 520, 170, 'PRESETS');

    final paletteWidth:Float = PALETTE.length * 34 - 4;
    final paletteX:Float = 670 + (570 - paletteWidth) / 2;
    for (i in 0...PALETTE.length)
    {
      final swatch:FlxSprite = new FlxSprite(paletteX + i * 34, 596).makeGraphic(30, 30, FlxColor.WHITE);
      swatch.color = PALETTE[i];
      add(swatch);
      paletteSwatches.push(swatch);
    }

    hintText = makeText(0, 650, FlxG.width, '', 20);
    hintText.alignment = CENTER;
    #if FEATURE_TOUCH_CONTROLS
    hintText.text = 'Tap an arrow, then drag the circle and bar or tap a color below.';
    #else
    hintText.text = 'LEFT/RIGHT pick an arrow, UP/DOWN brightness, C next color, P next preset, R resets.';
    #end
    add(hintText);

    #if FEATURE_TOUCH_CONTROLS
    final backButton:FunkinBackButton = new FunkinBackButton(FlxG.width - 230, FlxG.height - 200, FlxColor.WHITE, exit, 1.0);
    add(backButton);
    #end

    select(0);
  }

  function makeText(x:Float, y:Float, width:Float, text:String, size:Int):FlxText
  {
    final result:FlxText = new FlxText(x, y, width, text, size);
    result.setFormat(funkin.assets.Paths.font('ui/fonts/VCR OSD Mono'), size, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
    result.borderSize = 2;
    return result;
  }

  function makeButton(x:Float, y:Float, width:Int, label:String):FlxSprite
  {
    final button:FlxSprite = new FlxSprite(x, y).makeGraphic(width, 46, 0xFF2B2B40);
    add(button);
    final text:FlxText = makeText(x, y + 8, width, label, 28);
    text.alignment = CENTER;
    add(text);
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
          note.scale.set(style.getNoteScale(), style.getNoteScale());
          note.updateHitbox();
          note.x = centerX - note.width / 2;
          note.y = NOTE_Y - note.height / 2;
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

      final swatch:FlxSprite = new FlxSprite(centerX - 40, 455).makeGraphic(80, 30, FlxColor.WHITE);
      add(swatch);
      swatches.push(swatch);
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
        final edge:Float = Math.min(1, WHEEL_RADIUS - distance);
        color.alphaFloat = Math.max(0, edge);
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

  function redrawBar():Void
  {
    final height:Int = WHEEL_RADIUS * 2;
    barBitmap.lock();
    for (py in 0...height)
    {
      final color:FlxColor = FlxColor.fromHSB(hue, saturation, 1 - py / (height - 1));
      for (px in 0...BAR_WIDTH)
        barBitmap.setPixel32(px, py, color);
    }
    barBitmap.unlock();
    bar.dirty = true;
  }

  function select(index:Int):Void
  {
    selected = (index + 4) % 4;
    selector.x = columnCenter(selected) - selector.width / 2;
    selector.y = 120;
    final color:FlxColor = NoteColors.get(selected);
    hue = color.hue;
    saturation = color.saturation;
    brightness = color.brightness;
    confirmTimer = 0;
    for (i in 0...4)
    {
      if (strums[i] == null) continue;
      if (i == selected) strums[i].playConfirm();
      else strums[i].playStatic();
    }
    refreshView();
  }

  function applyColor():Void
  {
    NoteColors.set(selected, FlxColor.fromHSB(hue, saturation, brightness));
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
    final color:FlxColor = NoteColors.get(selected);
    hexText.text = '#' + color.toHexString(false, false) + (NoteColors.isCustom(selected) ? '' : '  (DEFAULT)');
    for (i in 0...4)
    {
      swatches[i].color = NoteColors.get(i);
      if (strums[i] != null) strums[i].shader = NoteColors.shaderFor(i);
      if (notes[i] != null) notes[i].shader = NoteColors.shaderFor(i);
    }
  }

  function save():Void
  {
    if (!dirty) return;
    dirty = false;
    NoteColors.flush();
  }

  override function exit():Void
  {
    save();
    super.exit();
  }

  override function updateEnabled(elapsed:Float):Void
  {
    super.updateEnabled(elapsed);
    if (!enabled) return;

    confirmTimer += elapsed;
    if (confirmTimer > 1.1 && strums[selected] != null)
    {
      confirmTimer = 0;
      strums[selected].playConfirm();
    }

    if (controls.UI_LEFT_P) changeSelection(-1);
    if (controls.UI_RIGHT_P) changeSelection(1);
    if (controls.UI_UP || controls.UI_DOWN)
    {
      brightness = FlxMath.bound(brightness + (controls.UI_UP ? 1 : -1) * elapsed * 0.8, 0, 1);
      applyColor();
    }
    if (controls.UI_UP_R || controls.UI_DOWN_R) save();
    #if FLX_KEYBOARD
    if (FlxG.keys.justPressed.R) resetSelected();
    if (FlxG.keys.justPressed.P) applyNextPreset();
    if (FlxG.keys.justPressed.C) applyPaletteStep();
    #end

    handlePointer();
  }

  function changeSelection(change:Int):Void
  {
    save();
    FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu'), 0.4);
    select(selected + change);
  }

  function resetSelected():Void
  {
    NoteColors.reset(selected);
    FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu'), 0.6);
    select(selected);
  }

  function applyPaletteColor(color:FlxColor):Void
  {
    NoteColors.set(selected, color, true);
    FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu'), 0.4);
    select(selected);
  }

  function applyPaletteStep():Void
  {
    final current:FlxColor = NoteColors.get(selected);
    var index:Int = -1;
    for (i in 0...PALETTE.length)
      if ((PALETTE[i] & 0xFFFFFF) == (current & 0xFFFFFF)) index = i;
    applyPaletteColor(PALETTE[(index + 1) % PALETTE.length]);
  }

  function applyNextPreset():Void
  {
    presetIndex = (presetIndex + 1) % PRESETS.length;
    final preset = PRESETS[presetIndex];
    for (i in 0...4) NoteColors.set(i, preset.colors[i]);
    NoteColors.flush();
    FunkinSound.playOnce(Paths.sound('ui/main-menu/confirm-menu'), 0.5);
    select(selected);
    hexText.text = 'PRESET: ' + preset.name.toUpperCase();
  }

  function resetAll():Void
  {
    NoteColors.resetAll();
    FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu'), 0.6);
    select(selected);
  }

  function handlePointer():Void
  {
    final pointer = TouchUtil.touch;
    if (pointer == null) return;
    final px:Float = pointer.gameX;
    final py:Float = pointer.gameY;

    if (TouchUtil.justPressed)
    {
      if (inside(resetButton, px, py))
      {
        resetSelected();
        return;
      }
      if (inside(resetAllButton, px, py))
      {
        resetAll();
        return;
      }
      if (inside(presetButton, px, py))
      {
        applyNextPreset();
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
        if (Math.abs(px - columnCenter(i)) < 60 && py > 120 && py < 500)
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
