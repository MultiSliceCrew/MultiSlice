package funkin.ui.debug.cutscene;

#if FEATURE_HAXEUI
import flixel.FlxCamera;
import funkin.data.song.SongRegistry;
import funkin.graphics.FunkinCamera;
import funkin.input.Cursor;
import funkin.play.cutscene.custom.CutsceneData;
import funkin.play.cutscene.custom.CutsceneData.CutsceneEventData;
import funkin.play.cutscene.custom.CutsceneData.CutsceneFileData;
import funkin.play.song.Song;
import funkin.ui.debug.EditorUI.EditorMenuItem;
import funkin.ui.debug.script.ScriptFiles;
import funkin.util.file.FileUtil;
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

class CutsceneEditorState extends UIState
{
  static inline final MENU_HEIGHT:Int = 34;

  static inline final LEFT_WIDTH:Int = 250;

  static inline final RIGHT_WIDTH:Int = 290;

  static inline final MIN_TIMELINE:Float = 120;

  static final SNAPS:Array<Float> = [0, 0.01, 0.05, 0.1, 0.25, 0.5, 1];

  static final HELP:String = #if FEATURE_TOUCH_CONTROLS 'Choose an event at the left to add it. Hold an event of the timeline for more.' #else 'Choose an event at the left to add it. Right click the timeline for more.' #end;

  static var clipboard:Array<CutsceneEventData> = [];

  public var data(default, null):CutsceneFileData;

  public var version(get, never):Int;

  inline function get_version():Int return document.version;

  public final selection:Array<CutsceneEventData> = [];

  public var current(default, null):Null<CutsceneEventData> = null;

  public var chosenTrack(default, null):String = 'bf';

  public var playing(get, never):Bool;

  inline function get_playing():Bool return preview?.playing == true;

  final document:EditorDocument;

  var preview:Null<CutscenePreview> = null;

  var timeline:Null<CutsceneTimelineView> = null;

  var camUI:FunkinCamera;

  var menuBar:MenuBar;

  var toolbar:EditorToolbar;

  var transport:HBox;

  var transportBar:EditorToolbar;

  var timeLabel:Label;

  var statusLabel:Label;

  var side:CutsceneScenePanel;

  var inspector:CutsceneInspector;

  var prompt:EditorPrompt;

  var leftOpen:Bool = true;

  var rightOpen:Bool = true;

  var layoutWidth:Int = -1;

  var layoutHeight:Int = -1;

  var snapIndex:Int = 3;

  var loop:Bool = false;

  var needsRebuild:Bool = false;

  var assetNames:Map<String, Array<String>> = [];

  public function new(?initialData:CutsceneFileData)
  {
    super();
    data = initialData ?? CutsceneData.createEmpty();
    document = new EditorDocument({
      name: 'cutscene',
      location: location,
      serialize: () -> CutsceneData.serialize(data),
      restore: restore,
      status: setStatus
    });
  }

  override public function create():Void
  {
    funkin.util.plugins.ReloadAssetsDebugPlugin.keepKeys(this);
    FlxG.sound.music?.stop();

    final camBackground:FunkinCamera = new FunkinCamera('cutsceneBackground');
    camBackground.bgColor = 0xFF0E1015;
    final camScene:FunkinCamera = new FunkinCamera('cutsceneScene');
    camScene.bgColor = 0xFF000000;
    final camOverlay:FunkinCamera = new FunkinCamera('cutsceneOverlay');
    camOverlay.bgColor.alpha = 0;
    final camCanvas:FlxCamera = new FlxCamera();
    camCanvas.bgColor = 0x00000000;
    camUI = new FunkinCamera('cutsceneUI');
    camUI.bgColor.alpha = 0;
    FlxG.cameras.reset(camBackground);
    FlxG.cameras.add(camScene, true);
    FlxG.cameras.add(camOverlay, false);
    FlxG.cameras.add(camCanvas, false);
    FlxG.cameras.add(camUI, false);
    FlxG.cameras.setDefaultDrawTarget(camBackground, false);
    FlxG.cameras.setDefaultDrawTarget(camScene, true);

    super.create();
    root.cameras = [camUI];
    root.scrollFactor.set();

    final scene:CutscenePreview = new CutscenePreview(this, camScene, camOverlay, camCanvas);
    preview = scene;
    add(scene);
    final line:CutsceneTimelineView = new CutsceneTimelineView(this, camCanvas);
    timeline = line;
    add(line);

    buildMenuBar();
    buildToolbar();
    buildTransport();
    side = new CutsceneScenePanel(this, LEFT_WIDTH);
    inspector = new CutsceneInspector(this, RIGHT_WIDTH);
    for (component in [(side.dock : Component), inspector.dock, transport, toolbar, menuBar]) place(component);
    prompt = new EditorPrompt();
    place(prompt);
    layout();

    Cursor.show();
    document.opened();
    scene.rebuild(data);
    select(data.events[0]);
    line.showAll();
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
    menuBar.width = toolbar.width = FlxG.width;
    toolbar.top = MENU_HEIGHT;
    side.dock.hidden = !leftOpen;
    inspector.dock.hidden = !rightOpen;

    final left:Float = leftOpen ? LEFT_WIDTH : 0;
    final right:Float = rightOpen ? RIGHT_WIDTH : 0;
    final room:Float = FlxG.width - left - right;
    final free:Float = FlxG.height - top - EditorToolbar.HEIGHT;
    final sceneHeight:Float = Math.floor(Math.min(room * FlxG.height / FlxG.width, free - MIN_TIMELINE));
    preview?.setArea(left, top, room, sceneHeight);
    transport.left = left;
    transport.width = room;
    transport.top = top + sceneHeight;
    final timelineTop:Float = transport.top + EditorToolbar.HEIGHT;
    timeline?.setArea(left, timelineTop, room, FlxG.height - timelineTop);

    side.dock.top = inspector.dock.top = top;
    side.dock.height = inspector.dock.height = FlxG.height - top;
    inspector.dock.left = FlxG.width - RIGHT_WIDTH;
  }

  function buildMenuBar():Void
  {
    menuBar = new MenuBar();
    menuBar.addClass('chartMenubar');
    menuBar.height = MENU_HEIGHT;
    menuBar.addComponent(EditorUI.menu('File', [
      {text: 'New', shortcut: 'Ctrl+N', action: createNew},
      {text: 'Open...', shortcut: 'Ctrl+O', action: open},
      {text: 'Open the Cutscene of the Song', action: openFromSong},
      null,
      {text: 'Save', shortcut: 'Ctrl+S', action: save},
      {text: 'Save As...', shortcut: 'Ctrl+Shift+S', action: document.saveAs},
      {text: 'Save a Copy in a Mod', items: document.modItems()},
      {text: 'Go Back to the Saved One', action: document.revert},
      null,
      {text: 'Exit', shortcut: 'Esc', action: exitEditor}
    ]));
    menuBar.addComponent(EditorUI.menu('Edit', [
      {text: 'Undo', shortcut: 'Ctrl+Z', action: document.undo},
      {text: 'Redo', shortcut: 'Ctrl+Y', action: document.redo},
      null,
      {text: 'Cut', shortcut: 'Ctrl+X', action: cut},
      {text: 'Copy', shortcut: 'Ctrl+C', action: copy},
      {text: 'Paste', shortcut: 'Ctrl+V', action: paste},
      {text: 'Double', shortcut: 'Ctrl+D', action: duplicate},
      {text: 'Delete', shortcut: 'Delete', action: deleteSelected},
      null,
      {text: 'Select All', shortcut: 'Ctrl+A', action: () -> selectMany(data.events.copy())},
      {text: 'Select All From Here', action: () -> selectMany(data.events.filter(event -> event.time >= currentTime() - 0.001))},
      {text: 'Start Here', shortcut: 'M', action: moveHere},
      {text: 'End Here', shortcut: 'E', action: stretchHere},
      null,
      {text: 'End the Cutscene Here', action: () -> setLength(currentTime())},
      {text: 'End It After the Last Event', action: () -> setLength(endOfEvents())}
    ]));
    menuBar.addComponent(EditorUI.menu('Add', [
      for (group in CutsceneEvents.GROUPS)
        {text: group.name, items: [for (type in group.types) ({text: CutsceneEvents.view(type).name, action: () -> addEvent(type)} : Null<EditorMenuItem>)]}
    ]));
    menuBar.addComponent(EditorUI.menu('Playback', [
      {text: 'Play / Pause', shortcut: 'Space', action: togglePlayback},
      {text: 'Go to the Start', shortcut: 'Home', action: () -> goTo(0)},
      {text: 'Go to the End', shortcut: 'End', action: () -> goTo(data.length)},
      {text: 'Previous Event', shortcut: ',', action: () -> stepEvent(-1)},
      {text: 'Next Event', shortcut: '.', action: () -> stepEvent(1)},
      {text: 'Repeat', shortcut: 'L', action: () -> loop = !loop}
    ]));
    menuBar.addComponent(EditorUI.menu('View', [
      {text: 'Zoom In', shortcut: 'Up', action: () -> timeline?.zoom(0.7)},
      {text: 'Zoom Out', shortcut: 'Down', action: () -> timeline?.zoom(1 / 0.7)},
      {text: 'The Whole Cutscene', shortcut: 'W', action: () -> timeline?.showAll()},
      {text: 'Guides Over the Scene', shortcut: 'G', action: toggleGuides},
      {text: 'Load the Scene Again', shortcut: 'F5', action: () -> preview?.rebuild(data)},
      null,
      {text: 'Left Panel', shortcut: 'Q', action: () -> togglePanel(true)},
      {text: 'Right Panel', shortcut: 'R', action: () -> togglePanel(false)}
    ]));
    menuBar.addComponent(EditorUI.menu('Help', [{text: 'How It Works', action: showHelp}]));
  }

  function buildToolbar():Void
  {
    toolbar = new EditorToolbar();
    #if FEATURE_TOUCH_CONTROLS
    toolbar.addButton('back', 'Leave the editor', exitEditor);
    #end
    toolbar.addButton('new', 'New cutscene (Ctrl+N)', createNew);
    toolbar.addButton('open', 'Open a file (Ctrl+O)', open);
    toolbar.addButton('save', 'Save (Ctrl+S)', save, () -> document.unsaved);
    toolbar.addRule();
    toolbar.addButton('undo', 'Undo (Ctrl+Z)', document.undo, () -> document.canUndo);
    toolbar.addButton('redo', 'Redo (Ctrl+Y)', document.redo, () -> document.canRedo);
    toolbar.addRule();
    toolbar.addButton('cut', 'Cut (Ctrl+X)', cut, () -> selection.length > 0);
    toolbar.addButton('copy', 'Copy (Ctrl+C)', copy, () -> selection.length > 0);
    toolbar.addButton('paste', 'Paste at the yellow line (Ctrl+V)', paste, () -> clipboard.length > 0);
    toolbar.addButton('duplicate', 'Double (Ctrl+D)', duplicate, () -> selection.length > 0);
    toolbar.addButton('trash', 'Delete (Delete)', deleteSelected, () -> selection.length > 0);
    toolbar.addRule();
    toolbar.addStepper('magnet', 'What the events stick to. Hold Alt to place them freely.', () -> SNAPS[snapIndex] == 0 ? 'Free' : '${SNAPS[snapIndex]} s',
      () -> snapIndex = Std.int(Math.max(0, snapIndex - 1)), () -> snapIndex = Std.int(Math.min(SNAPS.length - 1, snapIndex + 1)), () -> snapIndex = 3);
    toolbar.addToggle('stage', 'Guides over the scene (G)', () -> preview?.showGuides == true, _ -> toggleGuides());
    toolbar.addButton('fit', 'See the whole cutscene (W)', () -> timeline?.showAll());
    toolbar.addSpace();
    toolbar.addToggle('panel-left', 'Events to add and the scene (Q)', () -> leftOpen, _ -> togglePanel(true));
    toolbar.addToggle('panel-right', 'The selected event (R)', () -> rightOpen, _ -> togglePanel(false));
  }

  function buildTransport():Void
  {
    transport = new HBox();
    transport.styleNames = 'chartPlaybar';
    transport.height = EditorToolbar.HEIGHT;
    transport.customStyle.paddingLeft = 8;
    transport.customStyle.paddingRight = 8;
    transport.customStyle.horizontalSpacing = 8;
    transportBar = new EditorToolbar(false);
    transportBar.verticalAlign = 'center';
    transportBar.addButton('restart', 'Go to the start (Home)', () -> goTo(0));
    transportBar.addButton('left', 'Previous event (,)', () -> stepEvent(-1));
    transportBar.addChanging(() -> playing ? 'pause' : 'play', 'Play or pause (Space)', togglePlayback);
    transportBar.addButton('right', 'Next event (.)', () -> stepEvent(1));
    transportBar.addToggle('loop', 'Repeat (L)', () -> loop, value -> loop = value);
    transport.addComponent(transportBar);
    timeLabel = EditorUI.label('', 120);
    timeLabel.verticalAlign = 'center';
    transport.addComponent(timeLabel);
    statusLabel = EditorUI.label('');
    statusLabel.percentWidth = 100;
    statusLabel.verticalAlign = 'center';
    statusLabel.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    transport.addComponent(statusLabel);
  }

  public function canUseTimeline(x:Float, y:Float):Bool
  {
    return !EditorUI.popupOpen && prompt?.opened != true && !funkin.util.haxeui.HaxeUIUtil.isModalDialogOpen()
      && !Screen.instance.hasSolidComponentUnderPoint(x, y);
  }

  public function uses(event:CutsceneEventData, field:String):Bool
  {
    return CutsceneData.fieldsOf(event.type).contains(field);
  }

  public function targets():Array<String>
  {
    return preview?.targets() ?? CutsceneData.TARGETS.copy();
  }

  public function animationsOf(target:String):Array<String>
  {
    return preview?.animationsOf(target) ?? [];
  }

  public function trackOrder():Array<String>
  {
    final result:Array<String> = [CutsceneEvents.CAMERA, 'bf', 'dad', 'gf'];
    if (!result.contains(chosenTrack) && targets().contains(chosenTrack)) result.push(chosenTrack);
    for (event in data.events)
    {
      final track:String = CutsceneEvents.trackOf(event);
      if (!result.contains(track) && CutsceneEvents.view(event.type).track == '') result.push(track);
    }
    result.push(CutsceneEvents.SCREEN);
    result.push(CutsceneEvents.SOUND);
    if (data.events.exists(event -> CutsceneEvents.trackOf(event) == CutsceneEvents.SCRIPTS)) result.push(CutsceneEvents.SCRIPTS);
    return result;
  }

  public function currentTime():Float
  {
    return preview?.time ?? 0;
  }

  public function endOfEvents():Float
  {
    var last:Float = 0;
    for (event in data.events) last = Math.max(last, event.time + CutsceneData.durationOf(event));
    return last;
  }

  public function endTime():Float
  {
    return Math.max(data.length, endOfEvents());
  }

  public function snap(time:Float):Float
  {
    final step:Float = FlxG.keys.pressed.ALT ? 0 : SNAPS[snapIndex];
    final result:Float = step <= 0 ? Math.round(time * 1000) / 1000 : Math.round(Math.round(time / step) * step * 1000) / 1000;
    return Math.max(0, result);
  }

  public function scrub(time:Float):Void
  {
    preview?.seek(Math.max(0, time));
  }

  function goTo(time:Float):Void
  {
    scrub(time);
    timeline?.reveal(time);
  }

  function togglePlayback():Void
  {
    if (preview == null) return;
    if (playing)
    {
      preview.pause();
      return;
    }
    if (currentTime() >= data.length - 0.01) scrub(0);
    preview.play();
  }

  function stepEvent(direction:Int):Void
  {
    final now:Float = currentTime();
    var target:Float = direction > 0 ? data.length : 0;
    for (event in data.events)
    {
      if (direction > 0 && event.time > now + 0.001)
      {
        target = event.time;
        break;
      }
      if (direction < 0 && event.time < now - 0.001) target = event.time;
    }
    goTo(target);
  }

  public function goToCurrent():Void
  {
    final event:Null<CutsceneEventData> = current;
    if (event != null) goTo(event.time + (event.type == 'text' || event.type == 'image' ? 0 : CutsceneData.durationOf(event)));
  }

  public function chooseTrack(track:String):Void
  {
    chosenTrack = track;
    document.touch();
    if (track == CutsceneEvents.CAMERA || track == CutsceneEvents.SCREEN || track == CutsceneEvents.SOUND || track == CutsceneEvents.SCRIPTS) return;
    setStatus('New events are for ${CutsceneEvents.targetName(track)}.');
  }

  function chosenTarget():String
  {
    return targets().contains(chosenTrack) ? chosenTrack : 'bf';
  }

  public function select(event:Null<CutsceneEventData>):Void
  {
    selection.resize(0);
    if (event != null) selection.push(event);
    setCurrent(event);
  }

  public function setCurrent(event:Null<CutsceneEventData>):Void
  {
    current = event;
    if (event == null) return;
    final track:String = CutsceneEvents.trackOf(event);
    if (track == chosenTrack) return;
    chosenTrack = track;
    document.touch();
  }

  public function toggleSelected(event:CutsceneEventData):Void
  {
    if (selection.remove(event)) setCurrent(selection[selection.length - 1]);
    else
    {
      selection.push(event);
      setCurrent(event);
    }
  }

  public function selectMany(events:Array<CutsceneEventData>):Void
  {
    selection.resize(0);
    for (event in events) selection.push(event);
    setCurrent(selection[0]);
    if (events.length > 1) setStatus('${events.length} events selected.');
  }

  public function change(key:String, action:Void->Void, dragging:Bool = false):Void
  {
    final changed:Bool = document.edit(key, () ->
    {
      action();
      CutsceneData.sortEvents(data);
    }, dragging);
    if (changed) preview?.showChanges(data);
  }

  public function finishDrag():Void
  {
    document.finishEdit();
  }

  public function changeFile(key:String, action:Void->Void, rebuild:Bool = false):Void
  {
    if (document.edit(key, action) && rebuild) needsRebuild = true;
  }

  public function changeField(field:String, value:Dynamic):Void
  {
    final events:Array<CutsceneEventData> = selection.filter(event -> uses(event, field));
    if (events.length == 0) return;
    change('$field${data.events.indexOf(events[0])}', () -> for (event in events) Reflect.setField(event, field, value));
  }

  public function changeTime(time:Float):Void
  {
    final event:Null<CutsceneEventData> = current;
    if (event == null || Math.abs(event.time - time) < 0.0001) return;
    final delta:Float = time - event.time;
    change('time', () -> for (item in selection) item.time = Math.max(0, Math.round((item.time + delta) * 1000) / 1000));
  }

  public function changeType(type:String):Void
  {
    if (current == null || current.type == type) return;
    change('', () -> for (event in selection)
    {
      final fresh:CutsceneEventData = CutsceneData.createEvent(event.time, type);
      if (CutsceneEvents.view(event.type).track == '' && CutsceneEvents.view(type).track == '') fresh.target = event.target;
      if (uses(event, 'duration')) fresh.duration = event.duration;
      if (uses(event, 'ease')) fresh.ease = event.ease;
      for (field in Reflect.fields(fresh)) Reflect.setField(event, field, Reflect.field(fresh, field));
    });
    setCurrent(current);
  }

  public function nudgeValue(direction:Int):Void
  {
    final event:Null<CutsceneEventData> = current;
    if (event == null) return;
    final view = CutsceneEvents.view(event.type);
    final step:Float = view.step ?? 0.1;
    final value:Float = Math.round(((event.value ?? 0) + step * direction) * 10000) / 10000;
    changeField('value', Math.max(view.min ?? -100000, Math.min(view.max ?? 100000, value)));
  }

  public function setLength(length:Float, dragging:Bool = false):Void
  {
    final value:Float = Math.max(0.1, Math.round(length * 1000) / 1000);
    if (value == data.length) return;
    change('length', () -> data.length = value, dragging);
  }

  public function addEvent(type:String):Void
  {
    addAt(type, snap(currentTime()));
  }

  public function addAt(type:String, time:Float, ?target:String):Void
  {
    final event:CutsceneEventData = CutsceneData.createEvent(time, type);
    prepare(event, target ?? chosenTarget());
    change('', () ->
    {
      data.events.push(event);
      final end:Float = time + CutsceneData.durationOf(event);
      if (end > data.length) data.length = Math.round(end * 1000) / 1000;
    });
    select(event);
    inspector.openEvent();
    timeline?.show(event);
    if (type == 'image' || type == 'sound' || type == 'music') choosePath();
    else
      setStatus('Added ${CutsceneEvents.view(type).name} at ${EditorUI.formatNumber(time, 2)} s.');
  }

  function prepare(event:CutsceneEventData, target:String):Void
  {
    event.target = target;
    final sprite = preview?.findTarget(target);
    switch (event.type)
    {
      case 'camera_focus':
        event.ease = 'cubeOut';
      case 'camera_zoom':
        event.ease = 'cubeOut';
        event.value = Math.round((preview?.stage?.camZoom ?? 1) * 110) / 100;
      case 'camera_shake' | 'flash':
        event.duration = 0.5;
      case 'play_anim':
        final names:Array<String> = animationsOf(target);
        event.anim = names.contains('hey') ? 'hey' : (names.find(name -> !name.startsWith('idle') && !name.startsWith('dance')) ?? names[0] ?? 'idle');
        event.flag = true;
      case 'move':
        event.flag = true;
        event.x = 100;
        event.ease = 'cubeInOut';
      case 'scale' | 'angle':
        event.ease = 'cubeInOut';
        if (event.type == 'angle') event.value = 15;
        else
          event.value = 1.2;
      case 'alpha':
        event.value = sprite != null && sprite.alpha < 0.5 ? 1 : 0;
      case 'visible':
        event.flag = sprite != null && !sprite.visible;
      case 'text':
        event.text = 'Hello!';
        event.duration = 2;
        event.color = '#FFFFFF';
      case 'image':
        event.duration = 2;
      case 'script':
        event.target = '';
        event.anim = '';
      default:
    }
  }

  public function openAddMenu(track:String, time:Float, x:Float, y:Float):Void
  {
    final items:Array<Null<EditorMenuItem>> = [];
    for (group in CutsceneEvents.GROUPS)
    {
      final own:Bool = group.types.exists(type -> CutsceneEvents.view(type).track == track || (CutsceneEvents.view(type).track == '' && targets().contains(track)));
      final target:Null<String> = targets().contains(track) ? track : null;
      final lines:Array<Null<EditorMenuItem>> = [for (type in group.types) {text: CutsceneEvents.view(type).name, action: () -> addAt(type, time, target)}];
      if (own) for (index => line in lines) items.insert(index, line);
      else
        items.push({text: group.name, items: lines});
    }
    if (clipboard.length > 0)
    {
      items.push(null);
      items.push({text: 'Paste Here', action: () -> pasteAt(time)});
    }
    EditorUI.popup(items, x, y);
  }

  public function openEventMenu(x:Float, y:Float):Void
  {
    EditorUI.popup([
      {text: 'Go To', action: goToCurrent},
      {text: 'Start Here', action: moveHere},
      {text: 'End Here', action: stretchHere},
      null,
      {text: 'Cut', action: cut},
      {text: 'Copy', action: copy},
      {text: 'Double', action: duplicate},
      {text: 'Delete', action: deleteSelected}
    ], x, y);
  }

  function cloned(events:Array<CutsceneEventData>):Array<CutsceneEventData>
  {
    return [for (event in events) Reflect.copy(event)];
  }

  function copy():Void
  {
    if (selection.length == 0) return;
    clipboard = cloned(selection);
    CutsceneData.sortEvents(cast {events: clipboard});
    setStatus(clipboard.length == 1 ? 'Copied the event.' : 'Copied ${clipboard.length} events.');
  }

  function cut():Void
  {
    copy();
    deleteSelected();
  }

  function paste():Void
  {
    pasteAt(snap(currentTime()));
  }

  function pasteAt(time:Float):Void
  {
    if (clipboard.length == 0) return;
    final created:Array<CutsceneEventData> = cloned(clipboard);
    final delta:Float = time - created[0].time;
    insertEvents(created, delta);
    setStatus(created.length == 1 ? 'Pasted the event.' : 'Pasted ${created.length} events.');
  }

  function insertEvents(created:Array<CutsceneEventData>, delta:Float):Void
  {
    change('', () ->
    {
      for (event in created)
      {
        event.time = Math.max(0, Math.round((event.time + delta) * 1000) / 1000);
        data.events.push(event);
      }
      data.length = Math.max(data.length, Math.round(endOfEvents() * 1000) / 1000);
    });
    selectMany(created);
    if (created.length > 0) timeline?.show(created[0]);
  }

  public function duplicate():Void
  {
    if (selection.length == 0) return;
    var first:Float = Math.POSITIVE_INFINITY;
    var last:Float = 0;
    for (event in selection)
    {
      first = Math.min(first, event.time);
      last = Math.max(last, event.time + Math.max(0.1, CutsceneData.durationOf(event)));
    }
    insertEvents(cloned(selection), last - first);
  }

  public function deleteSelected():Void
  {
    if (selection.length == 0) return;
    final gone:Array<CutsceneEventData> = selection.copy();
    change('', () -> for (event in gone) data.events.remove(event));
    select(null);
    setStatus(gone.length == 1 ? 'Deleted the event.' : 'Deleted ${gone.length} events.');
  }

  function moveHere():Void
  {
    if (current != null) changeTime(snap(currentTime()));
  }

  function stretchHere():Void
  {
    final event:Null<CutsceneEventData> = current;
    if (event == null || !uses(event, 'duration')) return;
    if (currentTime() <= event.time)
    {
      setStatus('Go to a moment after the start of the event first.');
      return;
    }
    changeField('duration', Math.round((snap(currentTime()) - event.time) * 1000) / 1000);
  }

  public function choosePath():Void
  {
    final event:Null<CutsceneEventData> = current;
    if (event == null) return;
    final what:String = event.type == 'image' ? 'image' : (event.type == 'music' ? 'music' : 'sound');
    prompt.choose(switch (what)
    {
      case 'image': 'Search a picture...';
      case 'music': 'Search music...';
      default: 'Search a sound...';
    }, assetsOf(what), name -> changeField('path', name));
  }

  function assetsOf(what:String):Array<String>
  {
    final known:Null<Array<String>> = assetNames.get(what);
    if (known != null) return known;
    final extension:String = what == 'image' ? 'png' : Constants.EXT_SOUND;
    final result:Array<String> = [];
    for (id in openfl.utils.Assets.list())
    {
      if (!id.endsWith('.$extension')) continue;
      var name:String = haxe.io.Path.withoutExtension(ScriptFiles.relative(id));
      if (what == 'music')
      {
        final parts:Array<String> = name.split('/');
        if (parts.length < 2 || parts[parts.length - 1] != parts[parts.length - 2]) continue;
        parts.pop();
        name = parts.join('/');
      }
      if (!result.contains(name)) result.push(name);
    }
    result.sort(Reflect.compare);
    assetNames.set(what, result);
    return result;
  }

  public function location():String
  {
    return '${CutsceneData.getAssetKey(data.song == '' ? 'my-song' : data.song, data.trigger, data.variation)}.json';
  }

  function restore(text:String):Void
  {
    final parsed:Null<CutsceneFileData> = CutsceneData.parse(text);
    if (parsed == null) return;
    final chosen:Array<Int> = [for (event in selection) data.events.indexOf(event)];
    final main:Int = current == null ? -1 : data.events.indexOf(current);
    if (parsed.stage != data.stage || haxe.Json.stringify(parsed.characters) != haxe.Json.stringify(data.characters)) needsRebuild = true;
    data = parsed;
    selection.resize(0);
    for (index in chosen) if (data.events[index] != null) selection.push(data.events[index]);
    current = data.events[main] ?? selection[0];
    if (current != null && !selection.contains(current)) selection.push(current);
    preview?.showChanges(data);
  }

  function setData(value:CutsceneFileData, ?file:String):Void
  {
    data = value;
    select(null);
    document.opened(file);
    needsRebuild = false;
    preview?.seek(0);
    preview?.rebuild(data);
    if (data.events.length > 0) select(data.events[0]);
    timeline?.showAll();
  }

  function createNew():Void
  {
    document.unlessUnsaved(() ->
    {
      final fresh:CutsceneFileData = CutsceneData.createEmpty(data.song);
      fresh.variation = data.variation;
      fresh.stage = data.stage;
      fresh.characters = Reflect.copy(data.characters);
      setData(fresh);
      setStatus('New cutscene, with the same scene.');
    });
  }

  function open():Void
  {
    document.unlessUnsaved(() ->
    {
      FileUtil.browseForFile('Open a Cutscene', [FileUtil.FILE_FILTER_JSON], function(file:funkin.util.file.FileUtil.SelectedFileData):Void
      {
        final loaded:Null<CutsceneFileData> = CutsceneData.parse(file?.bytes?.toString());
        if (loaded == null)
        {
          setStatus('That file is not a cutscene.');
          return;
        }
        setData(loaded, file.fullPath);
        setStatus('Opened ${file.name}.');
      });
    });
  }

  public function openFromSong():Void
  {
    if (data.song == '')
    {
      side.openScene();
      setStatus('Choose the song first.');
      return;
    }
    final song:String = data.song;
    final trigger:String = data.trigger;
    final loaded:Null<CutsceneFileData> = CutsceneData.load(song, trigger, data.variation);
    if (loaded == null)
    {
      setStatus('$song has no cutscene ${trigger == 'start' ? 'before' : 'after'} it yet. This one can be it.');
      return;
    }
    document.unlessUnsaved(() ->
    {
      loaded.song = song;
      setData(loaded, findFile(loaded));
      setStatus('Opened the cutscene of $song.');
    });
  }

  function findFile(value:CutsceneFileData):Null<String>
  {
    final key:String = CutsceneData.getAssetKey(value.song, value.trigger, value.variation);
    for (id in ['assets/$key.json', 'assets/data/$key.json'])
    {
      final path:Null<String> = ScriptFiles.pathOf(id);
      if (path != null) return path;
    }
    return null;
  }

  public function useSongSetup():Void
  {
    final song:Null<Song> = data.song == '' ? null : SongRegistry.instance.fetchEntry(data.song);
    if (song == null)
    {
      setStatus('Choose the song first.');
      return;
    }
    final difficulties:Array<String> = song.listDifficulties(data.variation, null, true, true);
    final difficulty = song.getDifficulty(difficulties.length > 0 ? difficulties[0] : null, data.variation);
    if (difficulty == null)
    {
      setStatus('That song has no chart for ${data.variation}.');
      return;
    }
    changeFile('', () ->
    {
      data.stage = difficulty.stage;
      if (difficulty.characters == null) return;
      data.characters.player = difficulty.characters.player;
      data.characters.opponent = difficulty.characters.opponent;
      data.characters.girlfriend = difficulty.characters.girlfriend;
    }, true);
    setStatus('The scene has the stage and the characters of ${song.songName}.');
  }

  function save():Void
  {
    if (data.song == '')
    {
      side.openScene();
      setStatus('Choose the song that plays it, so the game can find it.');
      return;
    }
    document.save(60, MENU_HEIGHT + EditorToolbar.HEIGHT);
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
      'The events play from left to right. Each row of the timeline is the camera, a character, a prop of the stage, the screen or the sounds.',
      '',
      'Click a character in the scene, or the name of a row, and the next events are for it. Drag an event to move it and its right side to change how long it takes.',
      '',
      'Drag over the scene to move what the event moves: the camera, a character or a picture. The wheel over it changes the zoom, the size and other values.',
      '',
      'The red line is the end of the cutscene and can be dragged. The game looks for the file in the cutscenes folder of a mod, with the name of the song.'
    ].join('\n'), 'Cutscene Editor', MessageBoxType.TYPE_INFO);
  }

  public function setStatus(text:String):Void
  {
    if (statusLabel != null) statusLabel.text = text;
  }

  override public function onResize(width:Int, height:Int):Void
  {
    super.onResize(width, height);
    if (transport != null) layout();
  }

  override public function update(elapsed:Float):Void
  {
    Main.debugDisplayInBar(MENU_HEIGHT);
    menuBar.paddingLeft = Main.debugDisplayPadding(true);
    if (layoutWidth != FlxG.width || layoutHeight != FlxG.height) layout();
    if (needsRebuild)
    {
      needsRebuild = false;
      preview?.rebuild(data);
      document.touch();
    }
    super.update(elapsed);

    if (loop && preview?.player?.finished == true)
    {
      scrub(0);
      preview?.play();
    }
    side.refresh();
    inspector.refresh();
    toolbar.sync();
    transportBar.sync();
    final text:String = '${EditorUI.formatNumber(currentTime(), 2)} / ${EditorUI.formatNumber(data.length, 2)} s';
    if (timeLabel.text != text) timeLabel.text = text;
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
      else if (keys.N) createNew();
      else if (!typing)
      {
        if (keys.Z) shift ? document.redo() : document.undo();
        else if (keys.Y) document.redo();
        else if (keys.X) cut();
        else if (keys.C) copy();
        else if (keys.V) paste();
        else if (keys.D) duplicate();
        else if (keys.A) selectMany(data.events.copy());
      }
      return;
    }
    if (typing) return;

    if (keys.SPACE) togglePlayback();
    if (keys.HOME) goTo(0);
    if (keys.END) goTo(data.length);
    if (keys.COMMA) stepEvent(-1);
    if (keys.PERIOD) stepEvent(1);
    if (keys.LEFT) goTo(currentTime() - (shift ? 1 : 1 / 24));
    if (keys.RIGHT) goTo(currentTime() + (shift ? 1 : 1 / 24));
    if (keys.UP) timeline?.zoom(0.7);
    if (keys.DOWN) timeline?.zoom(1 / 0.7);
    if (keys.W) timeline?.showAll();
    if (keys.L) loop = !loop;
    if (keys.G) toggleGuides();
    if (keys.M) moveHere();
    if (keys.E) stretchHere();
    if (keys.Q) togglePanel(true);
    if (keys.R) togglePanel(false);
    if (keys.F5) preview?.rebuild(data);
    if (keys.DELETE || keys.BACKSPACE) deleteSelected();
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
    document.unlessUnsaved(() ->
    {
      preview?.pause();
      funkin.ui.debug.DebugMenuState.leaveEditor();
    });
  }
}
#end
