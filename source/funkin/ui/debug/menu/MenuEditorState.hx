package funkin.ui.debug.menu;

#if FEATURE_HAXEUI
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.math.FlxPoint;
import flixel.text.FlxText;
import flixel.text.FlxText.FlxTextFormat;
import flixel.util.FlxColor;
import flixel.util.FlxSpriteUtil;
import funkin.data.menu.MenuData;
import funkin.graphics.FunkinCamera;
import funkin.graphics.FunkinSprite;
import funkin.input.Cursor;
import funkin.ui.debug.EditorUI;
import funkin.util.FileUtil;
import haxe.Json;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.components.TextField;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.VBox;
import haxe.ui.focus.FocusManager;
import haxe.ui.util.UndoStack;

class MenuEditorState extends UIState
{
  static final PANEL_WIDTH:Int = 440;

  static final GAME_WIDTH:Float = 1280;

  static final GAME_HEIGHT:Float = 720;

  static final GRID_SIZE:Int = 10;

  var menuId:String = 'title';

  var datas:Map<String, Dynamic> = [];

  var data(get, never):Dynamic;

  var camPreview:FunkinCamera;

  var camUI:FunkinCamera;

  var previewGroup:FlxTypedGroup<FlxSprite>;

  var draggables:Array<{sprite:FlxSprite, target:Dynamic, x:String, y:String}> = [];

  var dragging:Null<{sprite:FlxSprite, target:Dynamic, x:String, y:String}> = null;

  var dragStart:FlxPoint = FlxPoint.get();

  var dragOrigin:FlxPoint = FlxPoint.get();

  var selectedItem:Int = 0;

  var syncing:Bool = false;

  var refreshTimer:Float = -1;

  var menuDropDown:DropDown;

  var fields:VBox;

  var statusLabel:Label;

  var positionFields:Map<String, NumberStepper> = [];

  var histories:Map<String, UndoStack> = [];

  var snapshot:String = '';

  var historyTimer:Float = 0;

  public function new(?initialMenu:String)
  {
    super();
    if (initialMenu != null && MenuData.MENUS.contains(initialMenu)) menuId = initialMenu;
  }

  function get_data():Dynamic
  {
    var result:Null<Dynamic> = datas.get(menuId);
    if (result == null)
    {
      result = MenuData.fromFile(menuId);
      datas.set(menuId, result);
    }
    if (!savedSnapshots.exists(menuId)) savedSnapshots.set(menuId, MenuData.serialize(result));
    return result;
  }

  override public function create():Void
  {
    FlxG.sound.music?.stop();

    final camBackground:FunkinCamera = new FunkinCamera('menuEditorBackground');
    camBackground.bgColor = 0xFF101018;
    final previewWidth:Int = FlxG.width - PANEL_WIDTH;
    final zoom:Float = Math.min(previewWidth / GAME_WIDTH, FlxG.height / GAME_HEIGHT);
    camPreview = new FunkinCamera('menuEditorPreview', PANEL_WIDTH, Std.int((FlxG.height - GAME_HEIGHT * zoom) / 2), previewWidth,
      Std.int(GAME_HEIGHT * zoom));
    camPreview.bgColor = 0xFF000000;
    camPreview.zoom = zoom;
    camPreview.focusOn(FlxPoint.weak(GAME_WIDTH / 2, GAME_HEIGHT / 2));
    camUI = new FunkinCamera('menuEditorUI');
    camUI.bgColor.alpha = 0;

    FlxG.cameras.reset(camBackground);
    FlxG.cameras.add(camPreview, true);
    FlxG.cameras.add(camUI, false);
    FlxG.cameras.setDefaultDrawTarget(camBackground, false);
    FlxG.cameras.setDefaultDrawTarget(camPreview, true);

    super.create();

    root.cameras = [camUI];
    root.scrollFactor.set();

    previewGroup = new FlxTypedGroup<FlxSprite>();
    previewGroup.cameras = [camPreview];
    add(previewGroup);

    buildPanel();
    switchMenu(menuId);

    #if FEATURE_TOUCH_CONTROLS
    addBackButton(FlxG.width - 230, FlxG.height - 160, FlxColor.WHITE, exitEditor, 0.5);
    #end

    Cursor.show();
  }

  function buildPanel():Void
  {
    final scroll:ScrollView = new ScrollView();
    scroll.width = PANEL_WIDTH;
    scroll.height = FlxG.height;
    scroll.percentContentWidth = 100;
    if (funkin.ui.haxeui.HaxeUITouch.enabled) scroll.scrollMode = haxe.ui.constants.ScrollMode.INERTIAL;
    scroll.cameras = [camUI];
    scroll.scrollFactor.set();
    add(scroll);

    final panel:VBox = new VBox();
    panel.percentWidth = 100;
    panel.customStyle.paddingLeft = 8;
    panel.customStyle.paddingRight = 8;
    panel.customStyle.paddingTop = 8;
    panel.customStyle.paddingBottom = 8;
    scroll.addComponent(panel);

    panel.addComponent(EditorUI.title('Menu Editor'));

    menuDropDown = new DropDown();
    menuDropDown.percentWidth = 100;
    for (id in MenuData.MENUS) menuDropDown.dataSource.add({id: id, text: MenuData.MENU_NAMES.get(id) ?? id});
    funkin.ui.haxeui.HaxeUITouch.applyTouchSize(menuDropDown);
    menuDropDown.onChange = _ -> if (!syncing) switchMenu(EditorUI.selectedId(menuDropDown, menuId));
    panel.addComponent(EditorUI.labeled('Menu', menuDropDown));

    final fileRow:HBox = EditorUI.row();
    fileRow.addComponent(EditorUI.button('Open', openFile));
    fileRow.addComponent(EditorUI.button('Save', saveFile));
    fileRow.addComponent(EditorUI.button('Test', testMenu));
    panel.addComponent(fileRow);

    final resetRow:HBox = EditorUI.row();
    resetRow.addComponent(EditorUI.button('Undo', undo));
    resetRow.addComponent(EditorUI.button('Redo', redo));
    resetRow.addComponent(EditorUI.button('Reload', reloadMenu));
    resetRow.addComponent(EditorUI.button('Defaults', resetMenu));
    panel.addComponent(resetRow);

    fields = new VBox();
    fields.percentWidth = 100;
    panel.addComponent(fields);

    panel.addComponent(EditorUI.wrapLabel('Drag things in the preview to move them, hold Shift to snap. Arrow keys nudge the selected one. Ctrl+Z undoes, Ctrl+Y redoes, Ctrl+S saves, Ctrl+O opens, Ctrl+T tests, Ctrl+R reloads, Esc leaves.'));
    statusLabel = EditorUI.wrapLabel('');
    statusLabel.customStyle.marginTop = 6;
    panel.addComponent(statusLabel);
  }

  function switchMenu(id:String):Void
  {
    final sameMenu:Bool = id == menuId && snapshot.length > 0;
    if (!sameMenu && snapshot.length > 0) commitHistory();
    menuId = id;
    selectedItem = 0;
    dragging = null;
    syncing = true;
    EditorUI.select(menuDropDown, id);
    syncing = false;
    rebuildFields();
    refreshPreview();
    if (sameMenu) commitHistory();
    else
      snapshot = MenuData.serialize(data);
    setStatus('Editing ${MenuData.MENU_NAMES.get(id) ?? id}.');
  }

  var rebuildQueued:Bool = false;

  var savedSnapshots:Map<String, String> = [];

  var exitArmed:Bool = false;

  function queueRebuild():Void
  {
    rebuildQueued = true;
  }

  function rebuildFields():Void
  {
    rebuildQueued = false;
    syncing = true;
    fields.removeAllComponents();
    positionFields.clear();
    switch (menuId)
    {
      case 'title':
        buildTitleFields();
      case 'main-menu':
        buildMainMenuFields();
      case 'story-menu':
        buildStoryFields();
      default:
    }
    syncing = false;
  }

  function buildTitleFields():Void
  {
    fields.addComponent(EditorUI.title('Screen'));
    textInput(data, 'backgroundColor', 'Background Color', '#000000');
    textInput(data, 'backgroundImage', 'Background Image', 'menuBG');
    textInput(data, 'music', 'Music', 'ui/main-menu/freaky-menu/freaky-menu');

    for (part in [
      {field: 'logo', name: 'Logo', animated: true},
      {field: 'girlfriend', name: 'Girlfriend', animated: true},
      {field: 'enterText', name: 'Enter Text', animated: false}
    ])
    {
      final target:Dynamic = child(data, part.field);
      fields.addComponent(EditorUI.title(part.name));
      checkInput(target, 'visible', 'Visible', true);
      if (part.animated)
      {
        textInput(target, 'image', 'Image', '');
        textInput(target, 'animation', 'Animation Prefix', '');
      }
      positionInputs(target, part.field);
      numberInput(target, 'scale', 'Scale', 1, 0.05, 10, 0.05, 2);
      if (part.field == 'girlfriend')
      {
        listInput(target, 'danceLeft', 'Dance Left Frames');
        listInput(target, 'danceRight', 'Dance Right Frames');
      }
    }

    fields.addComponent(EditorUI.title('Intro'));
    fields.addComponent(EditorUI.wrapLabel('Each step runs on a beat. Separate lines with |. {random1} and {random2} use the random intro text.'));
    final intro:Array<Dynamic> = MenuData.array(data, 'intro');
    for (index => entry in intro)
    {
      final row:HBox = EditorUI.row();
      final beat:NumberStepper = EditorUI.stepper(MenuData.float(entry, 'beat', 1), 0, 999, 1, 0);
      beat.percentWidth = null;
      beat.width = 70;
      beat.onChange = _ -> if (!syncing) entry.beat = Std.int(EditorUI.stepperValue(beat, 1));
      row.addComponent(beat);
      final action:DropDown = EditorUI.dropDown(MenuData.INTRO_ACTIONS);
      action.percentWidth = null;
      action.width = 120;
      EditorUI.select(action, MenuData.string(entry, 'action', 'add'));
      action.onChange = _ -> if (!syncing) entry.action = EditorUI.selectedId(action, 'add');
      row.addComponent(action);
      row.addComponent(EditorUI.button('X', () ->
      {
        intro.remove(entry);
        queueRebuild();
      }));
      fields.addComponent(row);
      final text:TextField = EditorUI.textField(MenuData.strings(entry, 'text').join('|'), 'line 1|line 2');
      text.onChange = _ -> if (!syncing) entry.text = [for (line in text.text.split('|')) if (line.trim().length > 0) line.trim()];
      fields.addComponent(text);
    }
    fields.addComponent(EditorUI.button('Add Intro Step', () ->
    {
      var last:Float = 0;
      for (entry in intro) last = Math.max(last, MenuData.float(entry, 'beat', 0));
      intro.push({beat: Std.int(last) + 1, action: 'add', text: []});
      data.intro = intro;
      queueRebuild();
    }));
  }

  function buildMainMenuFields():Void
  {
    fields.addComponent(EditorUI.title('Screen'));
    textInput(data, 'background', 'Background', 'ui/main-menu/menu-bg');
    textInput(data, 'flashBackground', 'Flash Background', 'ui/main-menu/menu-bg-magenta');
    checkInput(data, 'flashing', 'Flash On Select', true);
    textInput(data, 'music', 'Music', 'ui/main-menu/freaky-menu/freaky-menu');

    fields.addComponent(EditorUI.title('Layout'));
    positionFields.set('x', numberInput(data, 'x', 'Center X', 640, -2000, 4000, 5, 1));
    numberInput(data, 'spacing', 'Spacing', 160, 0, 1000, 5, 1);
    numberInput(data, 'scale', 'Item Scale', 1, 0.05, 10, 0.05, 2);
    numberInput(data, 'scrollY', 'Scroll Y', 0.4, 0, 2, 0.05, 2);

    fields.addComponent(EditorUI.title('Items'));
    fields.addComponent(EditorUI.wrapLabel('ID is the animation prefix in the item atlas ("ID idle" and "ID selected"). url and state use Value.'));
    final items:Array<Dynamic> = MenuData.array(data, 'items');
    for (index => item in items)
    {
      final header:HBox = EditorUI.row();
      final select:CheckBox = EditorUI.check('#${index + 1}', index == selectedItem, value -> if (!syncing && value && index != selectedItem)
      {
        selectedItem = index;
        queueRebuild();
        queueRefresh();
      });
      header.addComponent(select);
      header.addComponent(EditorUI.button('Up', () -> moveItem(items, index, -1)));
      header.addComponent(EditorUI.button('Down', () -> moveItem(items, index, 1)));
      header.addComponent(EditorUI.button('Copy', () ->
      {
        final copy:Dynamic = MenuData.copy(item);
        items.insert(items.indexOf(item) + 1, copy);
        selectedItem = items.indexOf(copy);
        queueRebuild();
        queueRefresh();
      }));
      header.addComponent(EditorUI.button('X', () ->
      {
        items.remove(item);
        selectedItem = Std.int(Math.max(0, Math.min(selectedItem, items.length - 1)));
        queueRebuild();
        queueRefresh();
      }));
      fields.addComponent(header);
      textInput(item, 'id', 'ID', 'storymode');
      textInput(item, 'image', 'Image', 'ui/main-menu/items/story-mode');
      final action:DropDown = EditorUI.dropDown(MenuData.MAIN_MENU_ACTIONS);
      EditorUI.select(action, MenuData.string(item, 'action', 'none'));
      action.onChange = _ -> if (!syncing) item.action = EditorUI.selectedId(action, 'none');
      fields.addComponent(EditorUI.labeled('Action', action));
      textInput(item, 'value', 'Value', 'https://... or MyState');
    }
    fields.addComponent(EditorUI.button('Add Item', () ->
    {
      items.push({id: 'credits', image: 'ui/main-menu/items/credits', action: 'none', value: ''});
      data.items = items;
      selectedItem = items.length - 1;
      queueRebuild();
      queueRefresh();
    }));
  }

  function buildStoryFields():Void
  {
    fields.addComponent(EditorUI.title('Screen'));
    textInput(data, 'music', 'Music', 'ui/main-menu/freaky-menu/freaky-menu');
    checkInput(data, 'galaxy', 'Galaxy Background', true);
    checkInput(data, 'warpTransition', 'Warp Transition', true);
    numberInput(data, 'consoleAlpha', 'Console Alpha', 0.78, 0, 1, 0.01, 2);
    numberInput(data, 'backgroundAlpha', 'Week Color Alpha', 0.32, 0, 1, 0.01, 2);
    checkInput(data, 'pattern', 'Stripe Pattern', false);
    numberInput(data, 'patternAlpha', 'Pattern Alpha', 0.08, 0, 1, 0.01, 2);

    fields.addComponent(EditorUI.title('Colors'));
    textInput(data, 'consoleColor', 'Console', '#1A0F33');
    textInput(data, 'edgeColor', 'Edges', '#9B5CFF');
    textInput(data, 'glowColor', 'Neon Glow', '#C77DFF');
    textInput(data, 'plateColor', 'Plates', '#26174A');
    textInput(data, 'screenColor', 'Screens', '#0D0820');
    textInput(data, 'tracksColor', 'Tracks Label', '#FF7AD9');
    textInput(data, 'labelColor', 'Score Label', '#D9C6FF');
    textInput(data, 'counterColor', 'Week Counter', '#A48BD6');

    fields.addComponent(EditorUI.title('Text'));
    textInput(data, 'tracksLabel', 'Tracks Label', 'TRACKS:');
    textInput(data, 'highScoreLabel', 'High Score Label', 'HIGH SCORE');
  }

  function history():UndoStack
  {
    var stack:Null<UndoStack> = histories.get(menuId);
    if (stack == null)
    {
      stack = new UndoStack(200);
      histories.set(menuId, stack);
    }
    return stack;
  }

  function commitHistory():Void
  {
    final current:String = MenuData.serialize(data);
    if (current == snapshot) return;
    final before:String = snapshot;
    final id:String = menuId;
    snapshot = current;
    history().record('Edit', () -> restore(id, before), () -> restore(id, current));
  }

  function restore(id:String, json:String):Void
  {
    if (id != menuId) return;
    datas.set(id, Json.parse(json));
    snapshot = json;
    dragging = null;
    rebuildFields();
    refreshPreview();
  }

  function undo():Void
  {
    commitHistory();
    setStatus(history().undo() ? 'Undone.' : 'Nothing to undo.');
  }

  function redo():Void
  {
    commitHistory();
    setStatus(history().redo() ? 'Redone.' : 'Nothing to redo.');
  }

  function moveItem(items:Array<Dynamic>, index:Int, step:Int):Void
  {
    final target:Int = index + step;
    if (target < 0 || target >= items.length) return;
    final item:Dynamic = items[index];
    items[index] = items[target];
    items[target] = item;
    selectedItem = target;
    queueRebuild();
    queueRefresh();
  }

  function child(source:Dynamic, field:String):Dynamic
  {
    var value:Dynamic = Reflect.field(source, field);
    if (value == null || !Reflect.isObject(value))
    {
      value = {};
      Reflect.setField(source, field, value);
    }
    return value;
  }

  function textInput(target:Dynamic, field:String, label:String, placeholder:String):TextField
  {
    final input:TextField = EditorUI.textField(MenuData.string(target, field, ''), placeholder);
    input.onChange = _ -> if (!syncing && MenuData.string(target, field, '') != (input.text ?? ''))
    {
      Reflect.setField(target, field, input.text);
      queueRefresh();
    };
    fields.addComponent(EditorUI.labeled(label, input));
    return input;
  }

  function checkInput(target:Dynamic, field:String, label:String, fallback:Bool):CheckBox
  {
    final input:CheckBox = EditorUI.check(label, MenuData.bool(target, field, fallback), value -> if (!syncing && MenuData.bool(target, field, fallback) != value)
    {
      Reflect.setField(target, field, value);
      queueRefresh();
    });
    fields.addComponent(input);
    return input;
  }

  function numberInput(target:Dynamic, field:String, label:String, fallback:Float, min:Float, max:Float, step:Float, precision:Int):NumberStepper
  {
    final input:NumberStepper = EditorUI.stepper(MenuData.float(target, field, fallback), min, max, step, precision);
    input.onChange = _ -> if (!syncing && MenuData.float(target, field, fallback) != EditorUI.stepperValue(input, fallback))
    {
      Reflect.setField(target, field, EditorUI.stepperValue(input, fallback));
      queueRefresh();
    };
    fields.addComponent(EditorUI.labeled(label, input));
    return input;
  }

  function positionInputs(target:Dynamic, key:String):Void
  {
    final x:NumberStepper = numberInput(target, 'x', 'X', 0, -4000, 4000, 1, 1);
    final y:NumberStepper = numberInput(target, 'y', 'Y', 0, -4000, 4000, 1, 1);
    positionFields.set('$key.x', x);
    positionFields.set('$key.y', y);
  }

  function listInput(target:Dynamic, field:String, label:String):Void
  {
    final input:TextField = EditorUI.textField(MenuData.ints(target, field, []).join(', '), '0, 1, 2');
    input.onChange = _ -> if (!syncing)
    {
      final values:Array<Int> = [];
      for (part in input.text.split(','))
      {
        final parsed:Null<Int> = Std.parseInt(part.trim());
        if (parsed != null) values.push(parsed);
      }
      Reflect.setField(target, field, values);
    };
    fields.addComponent(EditorUI.labeled(label, input));
  }

  function queueRefresh():Void
  {
    refreshTimer = 0.2;
  }

  function clearPreview():Void
  {
    for (sprite in previewGroup.members)
      if (sprite != null) sprite.destroy();
    previewGroup.clear();
    draggables = [];
  }

  function refreshPreview():Void
  {
    refreshTimer = -1;
    clearPreview();
    switch (menuId)
    {
      case 'title':
        previewTitle();
      case 'main-menu':
        previewMainMenu();
      case 'story-menu':
        previewStory();
      default:
    }
  }

  function addPreview(sprite:FlxSprite):FlxSprite
  {
    sprite.scrollFactor.set(1, 1);
    previewGroup.add(sprite);
    return sprite;
  }

  function imageExists(key:String):Bool
  {
    return key.length > 0 && funkin.assets.Assets.exists(funkin.assets.Paths.image(key, false).toString());
  }

  function sparrow(key:String, prefix:String, ?indices:Array<Int>):Null<FunkinSprite>
  {
    if (!imageExists(key)) return null;
    final sprite:FunkinSprite = new FunkinSprite();
    try
    {
      sprite.frames = funkin.assets.Assets.getSparrowAtlas(funkin.assets.Paths.image(key));
    }
    catch (_:Dynamic)
    {
      return null;
    }
    if (sprite.frames == null) return null;
    if (indices != null && indices.length > 0) sprite.animation.addByIndices('idle', prefix, indices, '', 24, true);
    else
      sprite.animation.addByPrefix('idle', prefix, 24, true);
    if (sprite.animation.getByName('idle') != null) sprite.animation.play('idle');
    return sprite;
  }

  function scaled(sprite:FlxSprite, value:Float):Void
  {
    if (value > 0) sprite.scale.set(value, value);
    sprite.updateHitbox();
  }

  function previewTitle():Void
  {
    addPreview(new FunkinSprite().makeSolidColor(Std.int(GAME_WIDTH), Std.int(GAME_HEIGHT), MenuData.color(data, 'backgroundColor', FlxColor.BLACK)));
    final background:String = MenuData.string(data, 'backgroundImage', '');
    if (imageExists(background))
    {
      final image:FunkinSprite = new FunkinSprite().loadTexture(background);
      image.setGraphicSize(Std.int(GAME_WIDTH), Std.int(GAME_HEIGHT));
      image.updateHitbox();
      addPreview(image);
    }

    final logo:Dynamic = child(data, 'logo');
    final logoSprite:Null<FunkinSprite> = sparrow(MenuData.string(logo, 'image', ''), MenuData.string(logo, 'animation', 'logo bumpin'));
    if (logoSprite != null) placeDraggable(logoSprite, logo, 'logo');

    final gf:Dynamic = child(data, 'girlfriend');
    final gfSprite:Null<FunkinSprite> = sparrow(MenuData.string(gf, 'image', ''), MenuData.string(gf, 'animation', 'gfDance'), MenuData.ints(gf, 'danceLeft', []));
    if (gfSprite != null) placeDraggable(gfSprite, gf, 'girlfriend');

    final enter:Dynamic = child(data, 'enterText');
    var enterSprite:Null<FunkinSprite> = null;
    try
    {
      enterSprite = new FunkinSprite().loadTextureAtlas('ui/title/title-screen-text' #if mobile + '-mobile' #end, {cacheOnLoad: true});
      enterSprite.anim.addByFrameLabel('idle', 'Idle', 24);
      enterSprite.animation.play('idle');
    }
    catch (_:Dynamic)
    {
      enterSprite = null;
    }
    if (enterSprite == null)
    {
      enterSprite = new FunkinSprite().makeSolidColor(1000, 90, 0x66FFFFFF);
    }
    placeDraggable(enterSprite, enter, 'enterText');
  }

  function placeDraggable(sprite:FlxSprite, target:Dynamic, key:String):Void
  {
    scaled(sprite, MenuData.float(target, 'scale', 1));
    sprite.x = MenuData.float(target, 'x', 0);
    sprite.y = MenuData.float(target, 'y', 0);
    sprite.visible = MenuData.bool(target, 'visible', true);
    if (!sprite.visible) sprite.alpha = 0.25;
    sprite.visible = true;
    addPreview(sprite);
    draggables.push({sprite: sprite, target: target, x: '$key.x', y: '$key.y'});
  }

  function previewMainMenu():Void
  {
    final background:String = MenuData.string(data, 'background', '');
    final bgKey:String = imageExists(background) ? background : 'ui/main-menu/menu-bg';
    if (imageExists(bgKey))
    {
      final bg:FunkinSprite = new FunkinSprite().loadTexture(bgKey);
      bg.setGraphicSize(Std.int(GAME_WIDTH * 1.2));
      bg.updateHitbox();
      bg.x = (GAME_WIDTH - bg.width) / 2;
      bg.y = (GAME_HEIGHT - bg.height) / 2;
      addPreview(bg);
    }

    final items:Array<Dynamic> = MenuData.array(data, 'items');
    final spacing:Float = MenuData.float(data, 'spacing', 160);
    final scale:Float = MenuData.float(data, 'scale', 1);
    final centerX:Float = MenuData.float(data, 'x', GAME_WIDTH / 2);
    final top:Float = (GAME_HEIGHT - spacing * (items.length - 1)) / 2;
    for (index => item in items)
    {
      final id:String = MenuData.string(item, 'id', '');
      final sprite:Null<FunkinSprite> = sparrow(MenuData.string(item, 'image', ''), '$id ${index == selectedItem ? 'selected' : 'idle'}');
      final centerY:Float = top + spacing * index;
      if (sprite == null)
      {
        final missing:FlxText = new FlxText(0, 0, 0, '$id (missing)', 32);
        missing.color = FlxColor.RED;
        missing.x = centerX - missing.width / 2;
        missing.y = centerY - missing.height / 2;
        addPreview(missing);
        continue;
      }
      scaled(sprite, scale);
      sprite.x = centerX - sprite.width / 2;
      sprite.y = centerY - sprite.height / 2;
      addPreview(sprite);
      if (index == selectedItem) draggables.push({sprite: sprite, target: data, x: 'x', y: ''});
    }
  }

  function previewStory():Void
  {
    final console:FlxColor = MenuData.color(data, 'consoleColor', 0xFF1A0F33);
    final edge:FlxColor = MenuData.color(data, 'edgeColor', 0xFF9B5CFF);
    final plate:FlxColor = MenuData.color(data, 'plateColor', 0xFF26174A);
    final screen:FlxColor = MenuData.color(data, 'screenColor', 0xFF0D0820);
    final centerX:Float = GAME_WIDTH / 2;
    final side:Float = 24;

    addPreview(new FunkinSprite(0, 46).makeSolidColor(Std.int(GAME_WIDTH), 424, 0xFFF9CF51));
    if (MenuData.bool(data, 'pattern', false))
    {
      final stripes:FlxSprite = new FlxSprite(0, 46).makeGraphic(Std.int(GAME_WIDTH), 424, FlxColor.TRANSPARENT, true);
      for (i in 0...Std.int((GAME_WIDTH + 424) / 80) + 1)
      {
        final x:Float = i * 80 - 424;
        FlxSpriteUtil.drawPolygon(stripes, [
          FlxPoint.get(x, 424),
          FlxPoint.get(x + 26, 424),
          FlxPoint.get(x + 26 + 424, 0),
          FlxPoint.get(x + 424, 0)
        ], FlxColor.BLACK);
      }
      stripes.alpha = MenuData.float(data, 'patternAlpha', 0.08);
      addPreview(stripes);
    }
    addPreview(new FunkinSprite().makeSolidColor(Std.int(GAME_WIDTH), 46, FlxColor.BLACK));

    final body:FlxSprite = new FlxSprite(0, 430).makeGraphic(Std.int(GAME_WIDTH), 290, FlxColor.TRANSPARENT, true);
    FlxSpriteUtil.drawPolygon(body, [
      FlxPoint.get(0, 80),
      FlxPoint.get(centerX - 360, 60),
      FlxPoint.get(centerX - 300, 46),
      FlxPoint.get(centerX + 300, 46),
      FlxPoint.get(centerX + 360, 60),
      FlxPoint.get(GAME_WIDTH, 80),
      FlxPoint.get(GAME_WIDTH, 290),
      FlxPoint.get(0, 290)
    ], console, {thickness: 8, color: edge});
    addPreview(body);

    box(side + 14, 534, 310, 168, plate, edge);
    box(centerX - 280, 500, 560, 206, screen, edge);
    box(GAME_WIDTH - side - 340, 488, 340, 98, screen, edge);
    box(GAME_WIDTH - side - 340, 606, 340, 104, plate, edge);

    final tracksLabel:String = MenuData.string(data, 'tracksLabel', 'TRACKS:');
    final tracks:FlxText = new FlxText(side + 30, 548, 280, '$tracksLabel\nBopeebo\nFresh\nDad Battle', 26);
    tracks.font = funkin.assets.Paths.font('ui/fonts/VCR OSD Mono');
    tracks.addFormat(new FlxTextFormat(MenuData.color(data, 'tracksColor', 0xFFE55777)), 0, tracksLabel.length);
    addPreview(tracks);

    final label:FlxText = new FlxText(GAME_WIDTH - side - 330, 500, 320, MenuData.string(data, 'highScoreLabel', 'HIGH SCORE'), 22);
    label.font = tracks.font;
    label.alignment = CENTER;
    label.color = MenuData.color(data, 'labelColor', 0xFFB8B5D6);
    addPreview(label);

    final score:FlxText = new FlxText(GAME_WIDTH - side - 330, 530, 320, '123456', 36);
    score.font = tracks.font;
    score.alignment = CENTER;
    addPreview(score);

    final counter:FlxText = new FlxText(centerX - 252, 678, 0, '1 / 7', 18);
    counter.font = tracks.font;
    counter.color = MenuData.color(data, 'counterColor', 0xFF8A87AD);
    addPreview(counter);

    final title:FlxText = new FlxText(centerX - 230, 22, 460, 'LEVEL 1', 40);
    title.font = tracks.font;
    title.alignment = CENTER;
    addPreview(title);
  }

  function box(x:Float, y:Float, width:Float, height:Float, fill:FlxColor, outline:FlxColor):Void
  {
    final sprite:FlxSprite = new FlxSprite(x, y).makeGraphic(Std.int(width), Std.int(height), FlxColor.TRANSPARENT, true);
    FlxSpriteUtil.drawRoundRect(sprite, 2, 2, width - 4, height - 4, 26, 26, fill, {thickness: 4, color: outline});
    addPreview(sprite);
  }

  function handleDrag():Void
  {
    final mouse:FlxPoint = FlxG.mouse.getWorldPosition(camPreview);
    final screenX:Float = FlxG.mouse.viewX;
    final insidePreview:Bool = screenX >= PANEL_WIDTH;
    if (FlxG.mouse.justPressed && insidePreview)
    {
      dragging = null;
      var index:Int = draggables.length - 1;
      while (index >= 0)
      {
        final entry = draggables[index];
        final sprite:FlxSprite = entry.sprite;
        if (mouse.x >= sprite.x && mouse.x <= sprite.x + sprite.width && mouse.y >= sprite.y && mouse.y <= sprite.y + sprite.height)
        {
          dragging = entry;
          dragStart.set(mouse.x, mouse.y);
          dragOrigin.set(currentValue(entry.target, entry.x), currentValue(entry.target, entry.y));
          break;
        }
        index--;
      }
    }
    if (dragging != null && FlxG.mouse.pressed)
    {
      var targetX:Float = dragOrigin.x + mouse.x - dragStart.x;
      var targetY:Float = dragOrigin.y + mouse.y - dragStart.y;
      if (FlxG.keys.pressed.SHIFT)
      {
        targetX = Math.round(targetX / GRID_SIZE) * GRID_SIZE;
        targetY = Math.round(targetY / GRID_SIZE) * GRID_SIZE;
      }
      setPosition(dragging, targetX, targetY);
      setStatus('X ${Math.round(currentValue(dragging.target, dragging.x))}  Y ${Math.round(currentValue(dragging.target, dragging.y))}${FlxG.keys.pressed.SHIFT ? '  (snapped to $GRID_SIZE px)' : '  (hold Shift to snap)'}');
    }
    if (FlxG.mouse.justReleased && dragging != null)
    {
      dragging = null;
      refreshPreview();
    }
    mouse.put();
  }

  function fieldName(path:String):String
  {
    final dot:Int = path.lastIndexOf('.');
    return dot >= 0 ? path.substr(dot + 1) : path;
  }

  function currentValue(target:Dynamic, path:String):Float
  {
    if (path.length == 0) return 0;
    return MenuData.float(target, fieldName(path), 0);
  }

  function setPosition(entry:{sprite:FlxSprite, target:Dynamic, x:String, y:String}, x:Float, y:Float):Void
  {
    final roundedX:Float = Math.round(x);
    final roundedY:Float = Math.round(y);
    if (entry.x.length > 0)
    {
      final before:Float = currentValue(entry.target, entry.x);
      Reflect.setField(entry.target, fieldName(entry.x), roundedX);
      entry.sprite.x += roundedX - before;
      syncStepper(entry.x, roundedX);
    }
    if (entry.y.length > 0)
    {
      final before:Float = currentValue(entry.target, entry.y);
      Reflect.setField(entry.target, fieldName(entry.y), roundedY);
      entry.sprite.y += roundedY - before;
      syncStepper(entry.y, roundedY);
    }
  }

  function syncStepper(path:String, value:Float):Void
  {
    final stepper:Null<NumberStepper> = positionFields.get(path);
    if (stepper == null) return;
    syncing = true;
    stepper.pos = value;
    syncing = false;
  }

  function nudge(dx:Float, dy:Float):Void
  {
    final entry = draggables.length > 0 ? (dragging ?? draggables[draggables.length - 1]) : null;
    if (entry == null) return;
    setPosition(entry, currentValue(entry.target, entry.x) + dx, currentValue(entry.target, entry.y) + dy);
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (rebuildQueued) rebuildFields();

    if (refreshTimer >= 0)
    {
      refreshTimer -= elapsed;
      if (refreshTimer < 0) refreshPreview();
    }

    handleDrag();

    historyTimer -= elapsed;
    if (historyTimer <= 0 && !FlxG.mouse.pressed)
    {
      historyTimer = 0.4;
      commitHistory();
    }

    if (FocusManager.instance.focus != null) return;
    final step:Float = FlxG.keys.pressed.SHIFT ? 10 : 1;
    if (FlxG.keys.justPressed.LEFT) nudge(-step, 0);
    if (FlxG.keys.justPressed.RIGHT) nudge(step, 0);
    if (FlxG.keys.justPressed.UP) nudge(0, -step);
    if (FlxG.keys.justPressed.DOWN) nudge(0, step);
    if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.S) saveFile();
    if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.O) openFile();
    if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.T) testMenu();
    if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.R) reloadMenu();
    if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.Z && !FlxG.keys.pressed.SHIFT) undo();
    if (FlxG.keys.pressed.CONTROL && (FlxG.keys.justPressed.Y || (FlxG.keys.pressed.SHIFT && FlxG.keys.justPressed.Z))) redo();
    if (FlxG.keys.justPressed.ESCAPE) exitEditor();
  }

  function saveFile():Void
  {
    final bytes:haxe.io.Bytes = haxe.io.Bytes.ofString(MenuData.serialize(data));
    final saved:String = MenuData.serialize(data);
    final id:String = menuId;
    FileUtil.saveFile('Save Menu', bytes, [FileUtil.FILE_FILTER_JSON], function(path:String):Void {
      savedSnapshots.set(id, saved);
      setStatus('Saved to $path. Put it in data/${MenuData.PATH_PREFIX}$menuId.json of your mod.');
    }, null, '$menuId.json');
  }

  function openFile():Void
  {
    FileUtil.browseForFile('Open Menu', [FileUtil.FILE_FILTER_JSON], function(file:funkin.util.FileUtil.SelectedFileData):Void {
      var parsed:Null<Dynamic> = null;
      try
      {
        parsed = Json.parse(file?.bytes?.toString() ?? '');
      }
      catch (_:Dynamic)
      {
        parsed = null;
      }
      if (parsed == null || !Reflect.isObject(parsed))
      {
        setStatus('That file is not a menu.');
        return;
      }
      final name:String = haxe.io.Path.withoutExtension(file.name);
      final target:String = MenuData.MENUS.contains(name) ? name : menuId;
      if (target != menuId) switchMenu(target);
      datas.set(target, MenuData.merge(MenuData.defaults(target), parsed));
      switchMenu(target);
      setStatus('Opened ${file.name}.');
    });
  }

  function reloadMenu():Void
  {
    MenuData.clearCache();
    datas.set(menuId, MenuData.fromFile(menuId));
    switchMenu(menuId);
    setStatus('Reloaded from the game files.');
  }

  function resetMenu():Void
  {
    datas.set(menuId, MenuData.defaults(menuId));
    switchMenu(menuId);
    setStatus('Restored the default ${MenuData.MENU_NAMES.get(menuId) ?? menuId}.');
  }

  function testMenu():Void
  {
    final id:String = menuId;
    final saved:Map<String, Dynamic> = [for (key => value in datas) key => MenuData.copy(value)];
    final savedFiles:Map<String, String> = savedSnapshots.copy();
    MenuData.startTest(id, data, () ->
    {
      funkin.ui.transition.Transition.switchState(() ->
      {
        final editor:MenuEditorState = new MenuEditorState(id);
        editor.datas = saved;
        editor.savedSnapshots = savedFiles;
        return editor;
      }, {
        assetQuery: funkin.ui.transition.Transition.NO_ASSETS
      });
    });
    switch (id)
    {
      case 'title':
        funkin.ui.title.TitleState.initialized = false;
        funkin.ui.transition.Transition.switchState(() -> new funkin.ui.title.TitleState(), {assetQuery: funkin.ui.title.TitleState.queryAssets});
      case 'main-menu':
        funkin.ui.transition.Transition.switchState(() -> new funkin.ui.mainmenu.MainMenuState(), {assetQuery: funkin.ui.mainmenu.MainMenuState.queryAssets});
      case 'story-menu':
        funkin.ui.transition.Transition.switchState(() -> new funkin.ui.story.StoryMenuState(), {assetQuery: funkin.ui.story.StoryMenuState.queryAssets});
      default:
    }
  }

  function hasUnsavedChanges():Bool
  {
    commitHistory();
    for (id => value in datas)
    {
      final saved:Null<String> = savedSnapshots.get(id);
      if (saved != null && saved != MenuData.serialize(value)) return true;
    }
    return false;
  }

  function exitEditor():Void
  {
    if (!exitArmed && hasUnsavedChanges())
    {
      exitArmed = true;
      setStatus('You have unsaved changes. Press Esc again to leave without saving, or Ctrl+S to save.');
      return;
    }
    funkin.ui.debug.DebugMenuState.leaveEditor();
  }

  function setStatus(text:String):Void
  {
    if (!StringTools.startsWith(text, 'You have unsaved')) exitArmed = false;
    if (statusLabel != null) statusLabel.text = text;
  }

  override public function destroy():Void
  {
    dragStart.put();
    dragOrigin.put();
    super.destroy();
  }
}
#end
