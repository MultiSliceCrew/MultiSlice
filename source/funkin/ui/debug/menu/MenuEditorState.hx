package funkin.ui.debug.menu;

#if FEATURE_HAXEUI
import flixel.FlxCamera;
import funkin.audio.FunkinSound;
import funkin.data.menu.MenuData;
import funkin.graphics.FunkinCamera;
import funkin.input.Cursor;
import funkin.ui.debug.menu.MenuParts.MenuField;
import funkin.ui.debug.menu.MenuParts.MenuPart;
import funkin.ui.debug.script.ScriptFiles;
import funkin.ui.transition.Transition;
import funkin.util.file.FileUtil;
import haxe.Json;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.Label;
import haxe.ui.containers.HBox;
import haxe.ui.containers.dialogs.Dialogs;
import haxe.ui.containers.dialogs.MessageBox.MessageBoxType;
import haxe.ui.containers.menus.MenuBar;
import haxe.ui.core.Component;
import haxe.ui.core.Screen;
import haxe.ui.focus.FocusManager;

using StringTools;

class MenuEditorState extends UIState
{
  static inline final MENU_HEIGHT:Int = 34;

  static inline final LEFT_WIDTH:Int = 220;

  static inline final RIGHT_WIDTH:Int = 300;

  static final HELP:String = #if FEATURE_TOUCH_CONTROLS 'Tap a part to choose it and drag it to move it.' #else 'Click a part to choose it and drag it to move it. The wheel zooms and the right button moves the view.' #end;

  static var kept:Null<Map<String, {data:Dynamic, document:EditorDocument}>> = null;

  public var menu(default, null):String = 'title';

  public var part(default, null):String = 'screen';

  public var data(get, never):Dynamic;

  inline function get_data():Dynamic return datas.get(menu);

  public var version(get, never):Int;

  inline function get_version():Int return document.version;

  public var selectedItem(default, null):Int = 0;

  public var introBeat(default, null):Int = 1;

  var document(get, never):EditorDocument;

  inline function get_document():EditorDocument return documents.get(menu);

  final datas:Map<String, Dynamic> = [];

  final documents:Map<String, EditorDocument> = [];

  var preview:Null<MenuPreview> = null;

  var strip:Null<MenuIntroStrip> = null;

  var camUI:FunkinCamera;

  var menuBar:MenuBar;

  var toolbar:EditorToolbar;

  var statusBar:HBox;

  var statusLabel:Label;

  var side:MenuPartsPanel;

  var inspector:MenuInspector;

  var prompt:EditorPrompt;

  var leftOpen:Bool = true;

  var rightOpen:Bool = true;

  var layoutWidth:Int = -1;

  var layoutHeight:Int = -1;

  var playingIntro:Bool = false;

  var introTime:Float = 0;

  var listening:Bool = false;

  var assetNames:Map<String, Array<String>> = [];

  public function new(?initialMenu:String)
  {
    super();
    if (initialMenu != null && MenuData.MENUS.contains(initialMenu)) menu = initialMenu;
    final before = kept;
    kept = null;
    for (id in MenuData.MENUS)
    {
      datas.set(id, before?.get(id)?.data ?? MenuData.fromFile(id));
      final own:EditorDocument = new EditorDocument({
        name: 'menu',
        location: () -> '${MenuData.PATH_PREFIX}$id.json',
        serialize: () -> MenuData.serialize(datas.get(id)),
        restore: text -> restore(id, text),
        status: setStatus
      });
      documents.set(id, own);
      own.opened(findFile(id));
      final old:Null<EditorDocument> = before?.get(id)?.document;
      if (old != null) own.continueFrom(old);
    }
  }

  static function findFile(id:String):Null<String>
  {
    for (path in ['assets/${MenuData.PATH_PREFIX}$id.json', 'assets/data/${MenuData.PATH_PREFIX}$id.json'])
    {
      final found:Null<String> = ScriptFiles.pathOf(path);
      if (found != null) return found;
    }
    return null;
  }

  override public function create():Void
  {
    funkin.util.plugins.ReloadAssetsDebugPlugin.keepKeys(this);
    FlxG.sound.music?.stop();

    final camBackground:FunkinCamera = new FunkinCamera('menuEditorBackground');
    camBackground.bgColor = 0xFF0E1015;
    final camView:FunkinCamera = new FunkinCamera('menuEditorView');
    camView.bgColor = 0xFF14171E;
    final camCanvas:FlxCamera = new FlxCamera();
    camCanvas.bgColor = 0x00000000;
    camUI = new FunkinCamera('menuEditorUI');
    camUI.bgColor.alpha = 0;
    FlxG.cameras.reset(camBackground);
    FlxG.cameras.add(camView, false);
    FlxG.cameras.add(camCanvas, false);
    FlxG.cameras.add(camUI, false);
    FlxG.cameras.setDefaultDrawTarget(camBackground, true);

    super.create();
    root.cameras = [camUI];
    root.scrollFactor.set();

    final view:MenuPreview = new MenuPreview(this, camView, camCanvas);
    preview = view;
    add(view);
    final beats:MenuIntroStrip = new MenuIntroStrip(this, camCanvas);
    strip = beats;
    add(beats);

    buildMenuBar();
    buildToolbar();
    buildStatusBar();
    side = new MenuPartsPanel(this, LEFT_WIDTH);
    inspector = new MenuInspector(this, RIGHT_WIDTH);
    for (component in [(side.dock : Component), inspector.dock, statusBar, toolbar, menuBar]) place(component);
    prompt = new EditorPrompt();
    place(prompt);
    layout();

    Cursor.show();
    openMenu(menu, true);
    setStatus(HELP);
  }

  function place(component:Component):Void
  {
    component.cameras = [camUI];
    component.scrollFactor.set();
    EditorUI.releaseKeys(component);
    EditorUI.withoutFocus(() -> add(component));
  }

  function layout():Void
  {
    layoutWidth = FlxG.width;
    layoutHeight = FlxG.height;
    final top:Float = MENU_HEIGHT + EditorToolbar.HEIGHT;
    final statusHeight:Float = 28;
    menuBar.width = toolbar.width = FlxG.width;
    toolbar.top = MENU_HEIGHT;
    side.dock.hidden = !leftOpen;
    inspector.dock.hidden = !rightOpen;
    side.dock.top = inspector.dock.top = top;
    side.dock.height = inspector.dock.height = FlxG.height - top;
    inspector.dock.left = FlxG.width - RIGHT_WIDTH;

    final left:Float = leftOpen ? LEFT_WIDTH : 0;
    final room:Float = FlxG.width - left - (rightOpen ? RIGHT_WIDTH : 0);
    statusBar.left = left;
    statusBar.width = room;
    statusBar.top = FlxG.height - statusHeight;
    statusBar.height = statusHeight;
    final withStrip:Bool = menu == 'title' && part == 'intro';
    if (strip != null)
    {
      strip.visible = strip.active = withStrip;
      strip.setArea(left, statusBar.top - MenuIntroStrip.HEIGHT, room);
    }
    preview?.setArea(left, top, room, statusBar.top - top - (withStrip ? MenuIntroStrip.HEIGHT : 0));
  }

  function buildMenuBar():Void
  {
    menuBar = new MenuBar();
    menuBar.addClass('chartMenubar');
    menuBar.height = MENU_HEIGHT;
    menuBar.addComponent(EditorUI.menu('File', [
      {text: 'Open...', shortcut: 'Ctrl+O', action: open},
      null,
      {text: 'Save', shortcut: 'Ctrl+S', action: save},
      {text: 'Save As...', shortcut: 'Ctrl+Shift+S', action: () -> document.saveAs()},
      {text: 'Save a Copy in a Mod', items: document.modItems(() -> document)},
      {text: 'Go Back to the Saved One', action: () -> document.revert()},
      {text: 'Load It Again', shortcut: 'Ctrl+R', action: reload},
      {text: 'Use the Original Menu', action: useDefaults},
      null,
      {text: 'Exit', shortcut: 'Esc', action: exitEditor}
    ]));
    menuBar.addComponent(EditorUI.menu('Edit', [
      {text: 'Undo', shortcut: 'Ctrl+Z', action: () -> document.undo()},
      {text: 'Redo', shortcut: 'Ctrl+Y', action: () -> document.redo()},
      null,
      {text: 'Show or Hide', shortcut: 'H', action: toggleVisible},
      {text: 'Center Sideways', shortcut: 'C', action: () -> center(true)},
      {text: 'Center Up and Down', action: () -> center(false)},
      {text: 'Back to the Original', action: resetPart},
      null,
      {text: 'Add a Button', action: addItem},
      {text: 'Double the Button', shortcut: 'Ctrl+D', action: duplicateItem},
      {text: 'Move the Button Up', shortcut: 'Ctrl+Up', action: () -> moveItem(-1)},
      {text: 'Move the Button Down', shortcut: 'Ctrl+Down', action: () -> moveItem(1)},
      {text: 'Delete', shortcut: 'Delete', action: deleteItem}
    ]));
    menuBar.addComponent(EditorUI.menu('Test', [
      {text: 'Try in the Game', shortcut: 'Ctrl+T', action: test},
      {text: 'Play the Intro', shortcut: 'Space', action: toggleIntro},
      {text: 'Listen to the Music', shortcut: 'M', action: toggleMusic}
    ]));
    menuBar.addComponent(EditorUI.menu('View', [
      {text: 'Zoom In', shortcut: '+', action: () -> preview?.zoomBy(1.25)},
      {text: 'Zoom Out', shortcut: '-', action: () -> preview?.zoomBy(0.8)},
      {text: 'The Whole Screen', shortcut: 'F', action: () -> preview?.resetView()},
      {text: 'Frames Over the Parts', shortcut: 'G', action: toggleGuides},
      null,
      {text: 'Left Panel', shortcut: 'Q', action: () -> togglePanel(true)},
      {text: 'Right Panel', shortcut: 'E', action: () -> togglePanel(false)}
    ]));
    menuBar.addComponent(EditorUI.menu('Help', [{text: 'How It Works', action: showHelp}]));
  }

  function buildToolbar():Void
  {
    toolbar = new EditorToolbar();
    #if FEATURE_TOUCH_CONTROLS
    toolbar.addButton('back', 'Leave the editor', exitEditor);
    #end
    toolbar.addButton('open', 'Open a file (Ctrl+O)', open);
    toolbar.addButton('save', 'Save (Ctrl+S)', save, () -> document.unsaved);
    toolbar.addRule();
    toolbar.addButton('undo', 'Undo (Ctrl+Z)', () -> document.undo(), () -> document.canUndo);
    toolbar.addButton('redo', 'Redo (Ctrl+Y)', () -> document.redo(), () -> document.canRedo);
    toolbar.addRule();
    toolbar.addButton('test', 'Try the menu in the game (Ctrl+T)', test);
    toolbar.addChanging(() -> playingIntro ? 'pause' : 'play', 'Play the intro (Space)', toggleIntro);
    toolbar.addToggle('song', 'Listen to the music (M)', () -> listening, _ -> toggleMusic());
    toolbar.addRule();
    toolbar.addToggle('box', 'Frames over the parts (G)', () -> preview?.showGuides == true, _ -> toggleGuides());
    toolbar.addStepper('search', 'Zoom. Click to see the whole screen.', () -> '${Math.round((preview?.zoom ?? 1) * 100)}%', () -> preview?.zoomBy(0.8), () -> preview?.zoomBy(1.25),
      () -> preview?.resetView());
    toolbar.addSpace();
    toolbar.addToggle('panel-left', 'Menus and parts (Q)', () -> leftOpen, _ -> togglePanel(true));
    toolbar.addToggle('panel-right', 'Values (E)', () -> rightOpen, _ -> togglePanel(false));
  }

  function buildStatusBar():Void
  {
    statusBar = new HBox();
    statusBar.styleNames = 'chartPlaybar';
    statusBar.customStyle.paddingLeft = 10;
    statusLabel = EditorUI.label('');
    statusLabel.percentWidth = 100;
    statusLabel.verticalAlign = 'center';
    statusLabel.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    statusBar.addComponent(statusLabel);
  }

  public function canUsePreview(x:Float, y:Float):Bool
  {
    return !EditorUI.popupOpen && prompt?.opened != true && !funkin.util.haxeui.HaxeUIUtil.isModalDialogOpen()
      && !Screen.instance.hasSolidComponentUnderPoint(x, y);
  }

  public function openMenu(id:String, force:Bool = false):Void
  {
    if (id == menu && !force) return;
    menu = id;
    selectedItem = 0;
    playingIntro = false;
    if (listening) toggleMusic();
    inspector.reset();
    choosePart(id == 'main-menu' ? 'layout' : 'screen');
    preview?.resetView();
    preview?.showChanges(true);
    setStatus('Editing ${MenuData.MENU_NAMES.get(id) ?? id}.');
  }

  public function choosePart(id:String):Void
  {
    if (id == '') return;
    final item:Int = MenuParts.itemIndex(id);
    if (item >= 0 && item != selectedItem)
    {
      selectedItem = item;
      preview?.showChanges(true);
    }
    part = id;
    playingIntro = false;
    if (preview != null) preview.introBeat = id == 'intro' ? introBeat : -1;
    layout();
  }

  public function currentPart():Null<MenuPart>
  {
    return MenuParts.of(menu, data).find(entry -> entry.id == part);
  }

  public function target():Dynamic
  {
    final current:Null<MenuPart> = currentPart();
    return current == null ? data : MenuParts.target(data, current) ?? data;
  }

  public function isUnsaved(id:String):Bool
  {
    return documents.get(id)?.unsaved == true;
  }

  public function describeFile():String
  {
    return document.path ?? 'It goes in ${MenuData.PATH_PREFIX}$menu.json of a mod.';
  }

  public function change(key:String, action:Void->Void, dragging:Bool = false):Void
  {
    if (document.edit(key, action, dragging)) preview?.showChanges();
  }

  public function changePart(key:String, action:Dynamic->Void, dragging:Bool = false):Void
  {
    change('$part.$key', () -> action(target()), dragging);
  }

  public function finishDrag():Void
  {
    document.finishEdit();
  }

  function restore(id:String, text:String):Void
  {
    datas.set(id, Json.parse(text));
    if (id != menu) return;
    final count:Int = MenuData.array(data, 'items').length;
    selectedItem = Std.int(Math.max(0, Math.min(selectedItem, count - 1)));
    if (MenuParts.itemIndex(part) >= count) part = count > 0 ? MenuParts.ITEM + selectedItem : 'layout';
    inspector.reset();
    preview?.showChanges(true);
  }

  public function resetPart():Void
  {
    final current:Null<MenuPart> = currentPart();
    if (current == null) return;
    final original:Dynamic = MenuData.defaults(menu);
    final from:Dynamic = current.object == '' ? original : MenuData.object(original, current.object);
    change('', () ->
    {
      if (part == 'intro') data.intro = MenuData.array(original, 'intro');
      else if (current.object == MenuParts.ITEM) return;
      else
        for (field in current.fields) Reflect.setField(target(), field.id, Reflect.field(from, field.id) ?? field.fallback);
    });
    inspector.reset();
    setStatus('${current.name} is like the original again.');
  }

  function toggleVisible():Void
  {
    final current:Null<MenuPart> = currentPart();
    if (current == null || !current.fields.exists(field -> field.id == 'visible')) return;
    changePart('', values -> values.visible = !MenuData.bool(values, 'visible', true));
  }

  function center(sideways:Bool):Void
  {
    if (menu == 'main-menu')
    {
      if (sideways) change('', () -> data.x = MenuPreview.GAME_WIDTH / 2);
      return;
    }
    final size = preview?.sizeOf(part);
    if (size == null) return;
    changePart('', values -> if (sideways) values.x = Math.round((MenuPreview.GAME_WIDTH - size.width) / 2);
    else
      values.y = Math.round((MenuPreview.GAME_HEIGHT - size.height) / 2));
  }

  function nudge(x:Float, y:Float):Void
  {
    if (part == 'intro')
    {
      if (x != 0) showBeat(introBeat + (x > 0 ? 1 : -1));
      return;
    }
    if (menu == 'main-menu')
    {
      if (y != 0) choosePart(MenuParts.ITEM + Std.int(Math.max(0, Math.min(MenuData.array(data, 'items').length - 1, selectedItem + (y > 0 ? 1 : -1)))));
      else
        change('nudge', () -> data.x = MenuData.float(data, 'x', 640) + x);
      return;
    }
    if (preview?.sizeOf(part) == null) return;
    changePart('nudge', values ->
    {
      values.x = MenuData.float(values, 'x', 0) + x;
      values.y = MenuData.float(values, 'y', 0) + y;
    });
  }

  public function addItem():Void
  {
    if (menu != 'main-menu') return;
    final items:Array<Dynamic> = MenuData.array(data, 'items');
    final at:Int = MenuParts.itemIndex(part) >= 0 ? selectedItem + 1 : items.length;
    insertItem(at, {id: 'credits', image: 'ui/main-menu/items/credits', action: 'none', value: ''});
  }

  public function duplicateItem():Void
  {
    if (MenuParts.itemIndex(part) < 0) return;
    insertItem(selectedItem + 1, MenuData.copy(MenuData.array(data, 'items')[selectedItem]));
  }

  function insertItem(at:Int, item:Dynamic):Void
  {
    final items:Array<Dynamic> = MenuData.array(data, 'items').copy();
    items.insert(at, item);
    change('', () -> data.items = items);
    selectedItem = -1;
    choosePart(MenuParts.ITEM + at);
  }

  public function moveItem(step:Int):Void
  {
    final index:Int = MenuParts.itemIndex(part);
    final items:Array<Dynamic> = MenuData.array(data, 'items').copy();
    final to:Int = index + step;
    if (index < 0 || to < 0 || to >= items.length) return;
    final moved:Dynamic = items[index];
    items[index] = items[to];
    items[to] = moved;
    change('', () -> data.items = items);
    choosePart(MenuParts.ITEM + to);
  }

  public function deleteItem():Void
  {
    if (part == 'intro')
    {
      final steps:Array<Dynamic> = stepsAt(introBeat);
      if (steps.length > 0) removeStep(steps[steps.length - 1]);
      return;
    }
    final index:Int = MenuParts.itemIndex(part);
    if (index < 0) return;
    final items:Array<Dynamic> = MenuData.array(data, 'items').copy();
    items.splice(index, 1);
    selectedItem = Std.int(Math.max(0, Math.min(index, items.length - 1)));
    part = items.length > 0 ? MenuParts.ITEM + selectedItem : 'layout';
    change('', () -> data.items = items);
    inspector.reset();
  }

  public function steps():Array<Dynamic>
  {
    return MenuData.array(data, 'intro');
  }

  public function stepsAt(beat:Int):Array<Dynamic>
  {
    return steps().filter(step -> Std.int(MenuData.float(step, 'beat', 0)) == beat);
  }

  public function addStep(action:String):Void
  {
    final all:Array<Dynamic> = steps().copy();
    all.push({beat: introBeat, action: action, text: action == 'add' ? ['Text'] : []});
    haxe.ds.ArraySort.sort(all, (a, b) -> Std.int(MenuData.float(a, 'beat', 0) - MenuData.float(b, 'beat', 0)));
    change('', () -> data.intro = all);
  }

  public function removeStep(step:Dynamic):Void
  {
    final all:Array<Dynamic> = steps().filter(other -> other != step);
    change('', () -> data.intro = all);
  }

  public function showBeat(beat:Int):Void
  {
    introBeat = Std.int(Math.max(1, Math.min(MenuIntroStrip.beats(steps()), beat)));
    if (preview != null) preview.introBeat = introBeat;
  }

  function toggleIntro():Void
  {
    if (menu != 'title')
    {
      setStatus('Only the title screen has an intro.');
      return;
    }
    final start:Bool = !playingIntro;
    if (part != 'intro') choosePart('intro');
    playingIntro = start;
    if (!start)
    {
      if (listening) toggleMusic();
      return;
    }
    introTime = 0;
    showBeat(1);
    if (listening) toggleMusic();
    toggleMusic();
  }

  function updateIntro(elapsed:Float):Void
  {
    if (!playingIntro) return;
    introTime += elapsed;
    final music = FlxG.sound.music;
    var beat:Int = Math.floor(introTime / MenuPreview.BEAT);
    if (listening && music != null && music.playing)
    {
      Conductor.instance.update(music.time);
      beat = Conductor.instance.currentBeat;
    }
    if (beat < 1) return;
    if (MenuPreview.introAt(steps(), beat) == null || beat > MenuIntroStrip.beats(steps()))
    {
      playingIntro = false;
      showBeat(beat);
      return;
    }
    if (beat != introBeat) showBeat(beat);
  }

  function toggleMusic():Void
  {
    listening = !listening;
    if (!listening)
    {
      FlxG.sound.music?.stop();
      return;
    }
    listening = FunkinSound.playMusicTrack(MenuData.music(data), {
      volume: 0.7,
      overrideExisting: true,
      forceRestart: true,
      stream: true
    });
    if (!listening) setStatus('The music ${MenuData.string(data, 'music', '')} was not found.');
  }

  public function search(field:MenuField):Void
  {
    final values:Dynamic = target();
    final names:Array<String> = field.kind == ANIMATION ? animations(values, field.id == 'id') : assetsOf(field.kind);
    if (names.length == 0)
    {
      setStatus('There is nothing to choose from. Check the picture first.');
      return;
    }
    prompt.choose(switch (field.kind)
    {
      case ANIMATION: 'Search an animation...';
      case MUSIC: 'Search music...';
      default: 'Search a picture...';
    }, names, name ->
    {
      changePart('', values -> Reflect.setField(values, field.id, name));
      inspector.reset();
    });
  }

  function animations(values:Dynamic, buttons:Bool):Array<String>
  {
    final frames = MenuPreview.framesOf(MenuData.string(values, 'image', ''));
    final result:Array<String> = [];
    if (frames == null) return result;
    for (frame in frames.frames)
    {
      var name:String = ~/[0-9]+$/.replace(frame.name ?? '', '').rtrim();
      if (buttons)
      {
        if (!name.endsWith(' idle')) continue;
        name = name.substr(0, name.length - 5);
      }
      if (name.length > 0 && !result.contains(name)) result.push(name);
    }
    return result;
  }

  function assetsOf(kind:funkin.ui.debug.menu.MenuParts.MenuFieldKind):Array<String>
  {
    final key:String = kind == MUSIC ? 'music' : (kind == ATLAS ? 'atlas' : 'image');
    final known:Null<Array<String>> = assetNames.get(key);
    if (known != null) return known;
    final all:Array<String> = openfl.utils.Assets.list();
    final described:Map<String, Bool> = [];
    if (kind == ATLAS) for (id in all) if (id.endsWith('.xml')) described.set(id.substr(0, id.length - 4), true);
    final extension:String = '.' + (kind == MUSIC ? Constants.EXT_SOUND : 'png');
    final result:Array<String> = [];
    for (id in all)
    {
      if (!id.endsWith(extension)) continue;
      final base:String = id.substr(0, id.length - extension.length);
      if (kind == ATLAS && !described.exists(base)) continue;
      final name:String = ScriptFiles.relative(base);
      if (kind == MUSIC)
      {
        final parts:Array<String> = name.split('/');
        if (parts.length < 2 || parts[parts.length - 1] != parts[parts.length - 2]) continue;
      }
      result.push(name);
    }
    result.sort(Reflect.compare);
    assetNames.set(key, result);
    return result;
  }

  function open():Void
  {
    document.unlessUnsaved(() ->
    {
      FileUtil.browseForFile('Open a Menu', [FileUtil.FILE_FILTER_JSON], function(file:funkin.util.file.FileUtil.SelectedFileData):Void
      {
        final parsed:Dynamic = try Json.parse(file?.bytes?.toString() ?? '') catch (_:Dynamic) null;
        if (parsed == null || !Reflect.isObject(parsed))
        {
          setStatus('That file is not a menu.');
          return;
        }
        final name:String = haxe.io.Path.withoutExtension(file.name);
        final id:String = MenuData.MENUS.contains(name) ? name : menu;
        datas.set(id, MenuData.merge(MenuData.defaults(id), parsed));
        documents.get(id)?.opened(file.fullPath);
        openMenu(id, true);
        setStatus('Opened ${file.name}.');
      });
    });
  }

  function save():Void
  {
    document.save(60, MENU_HEIGHT + EditorToolbar.HEIGHT);
  }

  function reload():Void
  {
    document.unlessUnsaved(() ->
    {
      MenuData.clearCache();
      assetNames.clear();
      datas.set(menu, MenuData.fromFile(menu));
      document.opened(findFile(menu));
      openMenu(menu, true);
      setStatus('Loaded the menu again.');
    });
  }

  function useDefaults():Void
  {
    final original:Dynamic = MenuData.defaults(menu);
    document.edit('', () -> datas.set(menu, original));
    openMenu(menu, true);
    setStatus('This is the original menu. Undo brings yours back.');
  }

  function test():Void
  {
    final id:String = menu;
    FlxG.sound.music?.stop();
    final saved:Map<String, {data:Dynamic, document:EditorDocument}> = [for (key => value in datas) key => {data: value, document: documents.get(key)}];
    MenuData.startTest(id, data, () ->
    {
      kept = saved;
      Transition.switchState(() -> new MenuEditorState(id), {assetQuery: Transition.NO_ASSETS});
    });
    switch (id)
    {
      case 'title':
        funkin.ui.title.TitleState.initialized = false;
        Transition.switchState(() -> new funkin.ui.title.TitleState(), {assetQuery: funkin.ui.title.TitleState.queryAssets});
      case 'main-menu':
        Transition.switchState(() -> new funkin.ui.mainmenu.MainMenuState(), {assetQuery: funkin.ui.mainmenu.MainMenuState.queryAssets});
      default:
        Transition.switchState(() -> new funkin.ui.story.StoryMenuState(), {assetQuery: funkin.ui.story.StoryMenuState.queryAssets});
    }
  }

  function toggleGuides():Void
  {
    if (preview != null) preview.showGuides = !preview.showGuides;
  }

  function togglePanel(left:Bool):Void
  {
    if (left) leftOpen = !leftOpen;
    else
      rightOpen = !rightOpen;
    layout();
  }

  function showHelp():Void
  {
    Dialogs.messageBox([
      'Choose a menu and one of its parts at the left, or click the part in the preview. Its values are at the right.',
      '',
      'Drag a part to move it and its corner to resize it. It sticks to the middle and the sides of the screen and of the other parts: hold Alt to place it freely, or Shift for steps of 10.',
      '',
      'In the main menu, dragging a button sideways moves them all, and up or down changes the space between them.',
      '',
      'The intro of the title has a strip with its beats: click one to see it, double click to add a text and drag a step to another beat.',
      '',
      'Try the menu in the game with Ctrl+T, and press Back there to return here.'
    ].join('\n'), 'Menu Editor', MessageBoxType.TYPE_INFO);
  }

  public function setStatus(text:String):Void
  {
    if (statusLabel != null) statusLabel.text = text;
  }

  override public function onResize(width:Int, height:Int):Void
  {
    super.onResize(width, height);
    if (statusBar != null) layout();
  }

  override public function update(elapsed:Float):Void
  {
    Main.debugDisplayInBar(MENU_HEIGHT);
    menuBar.paddingLeft = Main.debugDisplayPadding(true);
    if (layoutWidth != FlxG.width || layoutHeight != FlxG.height) layout();
    updateIntro(elapsed);
    super.update(elapsed);
    side.refresh();
    inspector.refresh();
    toolbar.sync();
    handleShortcuts();
  }

  function handleShortcuts():Void
  {
    if (funkin.util.haxeui.HaxeUIUtil.isModalDialogOpen()) return;
    #if android
    if (FlxG.android.justReleased.BACK)
    {
      goBack();
      return;
    }
    #end
    final keys = FlxG.keys.justPressed;
    if (keys.ESCAPE)
    {
      goBack();
      return;
    }
    if (prompt.handleKeys()) return;
    final typing:Bool = FocusManager.instance.focus != null;
    final control:Bool = FlxG.keys.pressed.CONTROL #if mac || FlxG.keys.pressed.WINDOWS #end;
    final shift:Bool = FlxG.keys.pressed.SHIFT;
    if (control)
    {
      if (keys.S) shift ? document.saveAs() : save();
      else if (keys.O) open();
      else if (keys.T) test();
      else if (keys.R) reload();
      else if (!typing)
      {
        if (keys.Z) shift ? document.redo() : document.undo();
        else if (keys.Y) document.redo();
        else if (keys.D) duplicateItem();
        else if (keys.UP) moveItem(-1);
        else if (keys.DOWN) moveItem(1);
      }
      return;
    }
    if (typing) return;

    final step:Float = shift ? 10 : 1;
    if (keys.LEFT) nudge(-step, 0);
    if (keys.RIGHT) nudge(step, 0);
    if (keys.UP) nudge(0, -step);
    if (keys.DOWN) nudge(0, step);
    if (keys.SPACE) toggleIntro();
    if (keys.M) toggleMusic();
    if (keys.H) toggleVisible();
    if (keys.C) center(true);
    if (keys.G) toggleGuides();
    if (keys.F) preview?.resetView();
    if (keys.PLUS || keys.NUMPADPLUS) preview?.zoomBy(1.25);
    if (keys.MINUS || keys.NUMPADMINUS) preview?.zoomBy(0.8);
    if (keys.Q) togglePanel(true);
    if (keys.E) togglePanel(false);
    if (keys.DELETE || keys.BACKSPACE) deleteItem();
    for (index => pressed in [keys.ONE, keys.TWO, keys.THREE]) if (pressed) openMenu(MenuData.MENUS[index]);
  }

  function goBack():Void
  {
    if (EditorUI.popupOpen) EditorUI.closePopup();
    else if (prompt.opened) prompt.close();
    else if (FocusManager.instance.focus != null) FocusManager.instance.focus = null;
    else
      exitEditor();
  }

  function exitEditor():Void
  {
    final leave = () ->
    {
      FlxG.sound.music?.stop();
      funkin.ui.debug.DebugMenuState.leaveEditor();
    };
    final changed:Array<String> = [for (id in MenuData.MENUS) if (isUnsaved(id)) MenuData.MENU_NAMES.get(id) ?? id];
    if (changed.length == 0) leave();
    else
      Dialogs.confirm('There are changes that were not saved in ${changed.join(', ')}.\n\nLeave without saving them?', 'Unsaved Changes', leave);
  }
}
#end
