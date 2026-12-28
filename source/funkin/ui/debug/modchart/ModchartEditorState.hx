package funkin.ui.debug.modchart;

#if FEATURE_HAXEUI
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.audio.FunkinSound;
import funkin.data.notestyle.NoteStyleRegistry;
import funkin.data.song.SongData.SongNoteData;
import funkin.data.song.SongRegistry;
import funkin.graphics.FunkinCamera;
import funkin.input.Cursor;
import funkin.play.modchart.ModchartData;
import funkin.play.modchart.ModchartData.ModchartEventData;
import funkin.play.modchart.ModchartData.ModchartFileData;
import funkin.play.modchart.ModchartManager;
import funkin.play.notes.Strumline;
import funkin.play.notes.notestyle.NoteStyle;
import funkin.play.song.Song;
import funkin.play.song.Song.SongDifficulty;
import funkin.ui.debug.EditorUI.EditorMenuItem;
import funkin.ui.transition.Transition;
import funkin.util.file.FileUtil;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.Label;
import haxe.ui.containers.HBox;
import haxe.ui.containers.menus.Menu;
import haxe.ui.containers.menus.MenuBar;
import haxe.ui.core.Component;
import haxe.ui.core.Screen;
import haxe.ui.events.UIEvent;
import haxe.ui.focus.FocusManager;

/**
 * Makes the effects of the notes of a song, over a preview that plays them as they are edited.
 */
class ModchartEditorState extends UIState
{
  static inline final MENU_HEIGHT:Int = 34;
  static inline final STATUS_HEIGHT:Int = EditorToolbar.HEIGHT;
  static inline final TIMELINE_HEIGHT:Float = 220;
  static inline final TALL_TIMELINE_HEIGHT:Float = 390;
  static inline final LEFT_WIDTH:Int = 280;
  static inline final RIGHT_WIDTH:Int = 300;
  static inline final PREVIEW_MARGIN:Float = 10;

  static inline final DEMO_BPM:Float = 120;
  static inline final DEMO_LENGTH_BEATS:Int = 256;
  static inline final MAX_UNDO:Int = 200;

  static final SNAPS:Array<{text:String, value:Float}> = [
    {text: '1 bar', value: 4},
    {text: '1 beat', value: 1},
    {text: '1/2', value: 0.5},
    {text: '1/3', value: 1 / 3},
    {text: '1/4', value: 0.25},
    {text: '1/8', value: 0.125},
    {text: 'Off', value: 0}
  ];

  static final RATES:Array<Float> = [0.25, 0.5, 0.75, 1, 1.25, 1.5, 2];

  static final HELP:String = #if FEATURE_TOUCH_CONTROLS 'Tap an event to change it, drag it to move it and its right edge to make it longer. Hold for more.' #else 'Drag an event to move it, its right edge to make it longer and the points of the graph to change its value.' #end;

  public var data(default, null):ModchartFileData;

  public var manager(default, null):ModchartManager;

  /**
   * What is selected. The one that the inspector shows is `current`.
   */
  public var selection(default, null):Array<ModchartEventData> = [];

  public var current(default, null):Null<ModchartEventData> = null;

  /**
   * Goes up every time the events change.
   */
  public var version(default, null):Int = 0;

  public var multiSelect:Bool = false;

  public var newTarget(default, null):String = 'player';

  public var playing(default, null):Bool = false;

  var snapIndex:Int = 4;
  var rateIndex:Int = 3;

  var undoStack:Array<String> = [];
  var redoStack:Array<String> = [];
  var lastUndoStamp:Float = -1;
  var savedSnapshot:String = '';
  var savePath:Null<String> = null;
  var saveName:String = 'modchart';
  var clipboard:Array<ModchartEventData> = [];

  var camPreview:FunkinCamera;
  var camUI:FunkinCamera;
  var opponentStrumline:Null<Strumline> = null;
  var playerStrumline:Null<Strumline> = null;
  var conductor:Conductor;

  var menuBar:MenuBar;
  var toolbar:EditorToolbar;
  var transport:HBox;
  var transportBar:EditorToolbar;
  var timeLabel:Label;
  var statusLabel:Label;
  var library:ModchartLibrary;
  var inspector:ModchartInspector;
  var timeline:ModchartTimelineView;
  var playTest:ModchartPlayTest;
  var frame:EditorCanvas;
  var leftOpen:Bool = true;
  var rightOpen:Bool = true;
  var tallTimeline:Bool = false;
  var layoutWidth:Int = -1;
  var layoutHeight:Int = -1;

  var song:Null<Song> = null;
  var chart:Null<SongDifficulty> = null;
  var loadedVariation:String = Constants.DEFAULT_VARIATION;
  var loadedDifficulty:String = Constants.DEFAULT_DIFFICULTY;
  var playerNotes:Array<SongNoteData> = [];
  var opponentNotes:Array<SongNoteData> = [];
  var songTime:Float = 0;
  var songLength:Float = 0;
  var loop:Bool = false;
  var loopFrom:Float = 0;
  var botplay:Bool = true;
  var testing:Bool = false;

  public function new(?initialData:ModchartFileData)
  {
    super();
    data = initialData ?? ModchartData.createEmpty();
  }

  override public function create():Void
  {
    FlxG.sound.music?.stop();

    camPreview = new FunkinCamera('modchartPreview');
    camPreview.bgColor = 0xFF0D0F14;
    camUI = new FunkinCamera('modchartUI');
    camUI.bgColor.alpha = 0;
    FlxG.cameras.reset(camPreview);
    FlxG.cameras.add(camUI, false);
    FlxG.cameras.setDefaultDrawTarget(camPreview, true);

    final background:FlxSprite = new FlxSprite().makeGraphic(1, 1, 0xFF1B1F29);
    background.setGraphicSize(FlxG.width, FlxG.height);
    background.updateHitbox();
    background.cameras = [camPreview];
    add(background);

    conductor = new Conductor();
    conductor.forceBPM(DEMO_BPM);

    super.create();
    root.cameras = [camUI];
    root.scrollFactor.set();

    manager = new ModchartManager(data, null, null);
    savedSnapshot = ModchartData.serialize(data, false);

    frame = new EditorCanvas();
    frame.cameras = [camUI];
    add(frame);
    timeline = new ModchartTimelineView(this, camUI);
    add(timeline);
    playTest = new ModchartPlayTest(this, camPreview);
    add(playTest);

    buildMenuBar();
    buildToolbar();
    buildTransport();
    library = new ModchartLibrary(this, LEFT_WIDTH);
    place(library.dock);
    inspector = new ModchartInspector(this, RIGHT_WIDTH);
    place(inspector.dock);
    layout();

    buildStrumlines(NoteStyleRegistry.instance.fetchDefault(), 1.0);
    loadDemoNotes();
    if (data.events.length > 0) select(data.events[0]);

    Cursor.show();
    setStatus(HELP);
  }

  function place(component:Component):Void
  {
    component.cameras = [camUI];
    component.scrollFactor.set();
    EditorUI.releaseKeys(component);
    EditorUI.withoutFocus(() -> add(component));
  }

  function topHeight():Float return MENU_HEIGHT + EditorToolbar.HEIGHT;

  function layout():Void
  {
    layoutWidth = FlxG.width;
    layoutHeight = FlxG.height;
    final below:Float = tallTimeline ? TALL_TIMELINE_HEIGHT : TIMELINE_HEIGHT;
    menuBar.width = toolbar.width = transport.width = FlxG.width;
    toolbar.top = MENU_HEIGHT;
    transport.top = FlxG.height - below - STATUS_HEIGHT;
    timeline.y = FlxG.height - below;
    timeline.width = FlxG.width;
    timeline.height = below;
    final height:Float = transport.top - topHeight();
    library.dock.hidden = !leftOpen;
    inspector.dock.hidden = !rightOpen;
    library.dock.top = inspector.dock.top = topHeight();
    library.dock.height = inspector.dock.height = height;
    inspector.dock.left = FlxG.width - RIGHT_WIDTH;

    final left:Float = leftOpen ? LEFT_WIDTH : 0;
    final areaWidth:Float = FlxG.width - left - (rightOpen ? RIGHT_WIDTH : 0);
    final zoom:Float = Math.min((areaWidth - PREVIEW_MARGIN * 2) / FlxG.width, (height - PREVIEW_MARGIN * 2) / FlxG.height);
    final width:Float = FlxG.width * zoom;
    final tall:Float = FlxG.height * zoom;
    final x:Float = left + (areaWidth - width) / 2;
    final y:Float = topHeight() + (height - tall) / 2;
    camPreview.zoom = zoom;
    camPreview.scroll.x = -x / zoom - (FlxG.width / 2 - FlxG.width / (2 * zoom));
    camPreview.scroll.y = -y / zoom - (FlxG.height / 2 - FlxG.height / (2 * zoom));
    frame.begin();
    frame.frame(x - 1, y - 1, width + 2, tall + 2, 1, 0xFF3A4252);
    playTest.setArea(x, y, width, tall);
  }

  function buildMenuBar():Void
  {
    menuBar = new MenuBar();
    menuBar.addClass('chartMenubar');
    menuBar.height = MENU_HEIGHT;
    menuBar.addComponent(EditorUI.menu('File', [
      {text: 'New', shortcut: 'Ctrl+N', action: () -> unlessUnsaved(newModchart)},
      {text: 'Open...', shortcut: 'Ctrl+O', action: () -> unlessUnsaved(openModchart)},
      {text: 'Save', shortcut: 'Ctrl+S', action: () -> save(false)},
      {text: 'Save As...', shortcut: 'Ctrl+Shift+S', action: () -> save(true)},
      null,
      {text: 'Exit', shortcut: 'Esc', action: exitEditor}
    ]));
    menuBar.addComponent(EditorUI.menu('Edit', [
      {text: 'Undo', shortcut: 'Ctrl+Z', action: undo},
      {text: 'Redo', shortcut: 'Ctrl+Y', action: redo},
      null,
      {text: 'Cut', shortcut: 'Ctrl+X', action: cut},
      {text: 'Copy', shortcut: 'Ctrl+C', action: copy},
      {text: 'Paste at Playhead', shortcut: 'Ctrl+V', action: () -> pasteAt(snapBeat(currentBeat()))},
      {text: 'Duplicate', shortcut: 'Ctrl+D', action: duplicate},
      {text: 'Delete', shortcut: 'Delete', action: deleteSelected},
      null,
      {text: 'Select All', shortcut: 'Ctrl+A', action: () -> selectMany(data.events.copy())},
      {text: 'Select Everything After Playhead', action: () -> selectMany([for (event in data.events) if (event.beat >= currentBeat() - 0.001) event])},
      {text: 'Select the Same Effect', action: selectSameEffect},
      null,
      {text: 'Move One Beat Later', shortcut: 'Alt+Right', action: () -> nudge(1)},
      {text: 'Move One Beat Earlier', shortcut: 'Alt+Left', action: () -> nudge(-1)},
      {text: 'Send to the Other Side', shortcut: 'T', action: swapTarget},
      {text: 'Mirror the Lanes', shortcut: 'M', action: mirrorLanes},
      {text: 'Reverse the Order', action: reverseSelected}
    ]));
    menuBar.addComponent(EditorUI.menu('Playback', [
      {text: 'Play / Pause', shortcut: 'Space', action: togglePlayback},
      {text: 'Back to the Start', shortcut: 'Home', action: () -> seekToMs(0)},
      {text: 'Previous Event', shortcut: 'Up', action: () -> jumpToEvent(-1)},
      {text: 'Next Event', shortcut: 'Down', action: () -> jumpToEvent(1)},
      null,
      {
        text: 'Speed',
        items: [for (index => rate in RATES) {text: '${rate}x', action: () -> setRate(index)}]
      },
      null,
      {text: 'Play Here', shortcut: 'P', action: togglePlayTest},
      {text: 'Test in Game', shortcut: 'Enter', action: testInGame}
    ]));
    menuBar.addComponent(EditorUI.menu('View', [
      {text: 'Zoom In', shortcut: '+', action: () -> timeline.zoomTo(timeline.beatsVisible / 1.5)},
      {text: 'Zoom Out', shortcut: '-', action: () -> timeline.zoomTo(timeline.beatsVisible * 1.5)},
      {text: 'Fit the Whole Song', shortcut: '0', action: fitSong},
      null,
      {text: 'Value Graph', shortcut: 'G', action: () -> timeline.showGraph = !timeline.showGraph},
      {text: 'Taller Timeline', shortcut: 'Shift+G', action: toggleTimelineHeight},
      {text: 'Left Panel', shortcut: 'F1', action: () -> togglePanel(true)},
      {text: 'Right Panel', shortcut: 'F2', action: () -> togglePanel(false)},
      {text: 'Both Panels', shortcut: 'Tab', action: toggleBothPanels}
    ]));
    menuBar.addComponent(EditorUI.menu('Help', [{text: 'How It Works', action: showHelp}]));
    place(menuBar);
  }

  function buildToolbar():Void
  {
    toolbar = new EditorToolbar();
    #if FEATURE_TOUCH_CONTROLS
    toolbar.addButton('back', 'Leave the editor', exitEditor);
    #end
    toolbar.addButton('new', 'New modchart (Ctrl+N)', () -> unlessUnsaved(newModchart));
    toolbar.addButton('open', 'Open (Ctrl+O)', () -> unlessUnsaved(openModchart));
    toolbar.addButton('save', 'Save (Ctrl+S)', () -> save(false));
    toolbar.addRule();
    toolbar.addButton('undo', 'Undo (Ctrl+Z)', undo, () -> undoStack.length > 0);
    toolbar.addButton('redo', 'Redo (Ctrl+Y)', redo, () -> redoStack.length > 0);
    toolbar.addRule();
    toolbar.addButton('cut', 'Cut (Ctrl+X)', cut, hasSelection);
    toolbar.addButton('copy', 'Copy (Ctrl+C)', copy, hasSelection);
    toolbar.addButton('paste', 'Paste at the playhead (Ctrl+V)', () -> pasteAt(snapBeat(currentBeat())), () -> clipboard.length > 0);
    toolbar.addButton('duplicate', 'Duplicate (Ctrl+D)', duplicate, hasSelection);
    toolbar.addButton('trash', 'Delete (Delete)', deleteSelected, hasSelection);
    toolbar.addRule();
    toolbar.addStepper('magnet', 'Snap to the beat. Click to go back to 1/4.', () -> SNAPS[snapIndex].text, () -> snapIndex = Std.int(Math.max(0, snapIndex - 1)),
      () -> snapIndex = Std.int(Math.min(SNAPS.length - 1, snapIndex + 1)), () -> snapIndex = 4);
    toolbar.addStepper('search', 'Zoom. Click to go back to 16 beats.', () -> '${Math.round(timeline.beatsVisible)} b', () -> timeline.zoomTo(timeline.beatsVisible * 1.5),
      () -> timeline.zoomTo(timeline.beatsVisible / 1.5), () -> timeline.zoomTo(16));
    toolbar.addRule();
    toolbar.addToggle('all', 'Select several: tap adds, dragging selects a box (Shift)', () -> multiSelect, value -> multiSelect = value);
    toolbar.addToggle('curve', 'Value graph (G)', () -> timeline.showGraph, value -> timeline.showGraph = value);
    toolbar.addSpace();
    toolbar.addToggle('panel-left', 'Effects panel (F1)', () -> leftOpen, _ -> togglePanel(true));
    toolbar.addToggle('panel-right', 'Event panel (F2)', () -> rightOpen, _ -> togglePanel(false));
    place(toolbar);
  }

  function buildTransport():Void
  {
    transport = new HBox();
    transport.styleNames = 'chartPlaybar';
    transport.height = STATUS_HEIGHT;
    transport.customStyle.paddingLeft = 12;
    transport.customStyle.paddingRight = 8;
    transport.customStyle.horizontalSpacing = 8;

    timeLabel = EditorUI.label('', 150);
    timeLabel.verticalAlign = 'center';
    transport.addComponent(timeLabel);

    transportBar = new EditorToolbar(false);
    transportBar.verticalAlign = 'center';
    transportBar.addButton('restart', 'Back to the start (Home)', () -> seekToMs(0));
    transportBar.addButton('left', 'One beat back (Left)', () -> seekBeats(-1));
    transportBar.addChanging(() -> playing && !playTest.active ? 'pause' : 'play', 'Play or pause (Space)', togglePlayback);
    transportBar.addButton('right', 'One beat forward (Right)', () -> seekBeats(1));
    transportBar.addToggle('loop', 'Repeat what is selected, or four beats (L)', () -> loop, setLoop);
    transportBar.addStepper('clock', 'Speed. Click to go back to 1x.', () -> '${RATES[rateIndex]}x', () -> setRate(rateIndex - 1), () -> setRate(rateIndex + 1), () -> setRate(3));
    transportBar.addToggle('user', 'Play here with your keys or by touch (P)', () -> playTest.active, _ -> togglePlayTest());
    transportBar.addButton('game', 'Test in the real game (Enter)', testInGame);
    transportBar.addChanging(() -> tallTimeline ? 'down' : 'up', 'Taller timeline (Shift+G)', toggleTimelineHeight);
    transport.addComponent(transportBar);

    statusLabel = EditorUI.label('');
    statusLabel.percentWidth = 100;
    statusLabel.verticalAlign = 'center';
    statusLabel.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    transport.addComponent(statusLabel);
    place(transport);
  }


  public function currentBeat():Float return conductor.currentBeatTime;

  public function beatOf(ms:Float):Float return conductor.getTimeInSteps(ms) / Constants.STEPS_PER_BEAT;

  public function lengthInBeats():Float return Math.max(1, beatOf(songLength));

  public function beatsPerBar():Int return Std.int(Math.max(1, conductor.beatsPerMeasure));

  public function snapBeat(beat:Float):Float
  {
    final snap:Float = SNAPS[snapIndex].value;
    final value:Float = snap <= 0 ? beat : Math.round(beat / snap) * snap;
    return Math.max(0, Math.round(value * 10000) / 10000);
  }

  public function canUseTimeline():Bool return !playTest.active && !testing && !funkin.util.haxeui.HaxeUIUtil.isModalDialogOpen();

  public function overUI(x:Float, y:Float):Bool return EditorUI.popupOpen || Screen.instance.hasSolidComponentUnderPoint(x, y);

  function togglePlayback():Void
  {
    if (playTest.active) stopPlayTest();
    else if (playing) pausePlayback();
    else
      startPlayback();
  }

  function startPlayback():Void
  {
    if (songTime >= songLength - 1) seekToMs(0);
    playing = true;
    timeline.reveal(currentBeat());
    if (FlxG.sound.music == null || chart == null) return;
    FlxG.sound.music.time = songTime;
    FlxG.sound.music.play(false, songTime);
    applyRate();
  }

  function pausePlayback():Void
  {
    playing = false;
    if (FlxG.sound.music != null && FlxG.sound.music.playing) FlxG.sound.music.pause();
  }

  function setRate(index:Int):Void
  {
    rateIndex = Std.int(Math.max(0, Math.min(RATES.length - 1, index)));
    applyRate();
  }

  function applyRate():Void
  {
    #if FLX_PITCH
    if (FlxG.sound.music != null && chart != null) FlxG.sound.music.pitch = RATES[rateIndex];
    #end
  }

  function setLoop(value:Bool):Void
  {
    loop = value;
    loopFrom = snapBeat(currentBeat());
    setStatus(value ? 'It repeats what is selected. With nothing selected, it repeats four beats from here.' : 'Repeat is off.');
  }

  function loopRange():{from:Float, to:Float}
  {
    if (selection.length == 0) return {from: loopFrom, to: loopFrom + 4};
    var from:Float = Math.POSITIVE_INFINITY;
    var to:Float = 0;
    for (event in selection)
    {
      from = Math.min(from, event.beat);
      to = Math.max(to, event.beat + event.duration);
    }
    from = Math.max(0, Math.floor(from) - 1);
    return {from: from, to: Math.max(from + 2, Math.ceil(to) + 1)};
  }

  public function startScrub():Void
  {
    if (playing) pausePlayback();
  }

  public function scrubTo(beat:Float):Void
  {
    if (playing) pausePlayback();
    if (Math.abs(beat - currentBeat()) < 0.001) return;
    seekToMs(conductor.getBeatTimeInMs(beat));
  }

  function seekBeats(amount:Float):Void
  {
    final now:Float = currentBeat();
    final target:Float = amount > 0 ? Math.floor(now + 0.001) + amount : Math.ceil(now - 0.001) + amount;
    seekToMs(conductor.getBeatTimeInMs(Math.max(0, target)));
    timeline.reveal(currentBeat());
  }

  function seekToMs(ms:Float):Void
  {
    songTime = Math.max(0, Math.min(ms, songLength));
    if (FlxG.sound.music != null && chart != null) FlxG.sound.music.time = songTime;
    conductor.update(songTime, false);
    reloadNotes();
    if (ms <= 0) timeline.reveal(0);
  }

  function jumpToEvent(direction:Int):Void
  {
    final now:Float = currentBeat();
    var target:Null<ModchartEventData> = null;
    for (event in data.events)
    {
      if (direction > 0 && event.beat > now + 0.001)
      {
        target = event;
        break;
      }
      if (direction < 0 && event.beat < now - 0.001) target = event;
    }
    if (target == null) return;
    if (playing) pausePlayback();
    select(target);
    goToCurrent();
  }

  public function goToCurrent():Void
  {
    if (current == null) return;
    seekToMs(conductor.getBeatTimeInMs(current.beat));
    timeline.show(current);
  }

  function fitSong():Void
  {
    timeline.zoomTo(lengthInBeats() * 1.05);
    timeline.viewStart = 0;
  }


  public function populateCharts():Void
  {
    final selected:Null<Song> = SongRegistry.instance.fetchEntry(EditorUI.selectedId(library.songDropDown, ''));
    final dropDown = library.chartDropDown;
    dropDown.dataSource.clear();
    if (selected == null) return;
    for (variation in selected.variations)
      for (difficulty in selected.listDifficulties(variation, null, true, true))
        dropDown.dataSource.add({
          id: '$variation|$difficulty',
          text: variation == Constants.DEFAULT_VARIATION ? difficulty : '$difficulty ($variation)'
        });
    if (dropDown.dataSource.size > 0) dropDown.selectedIndex = 0;
  }

  public function loadSelectedSong(withModchart:Bool):Void
  {
    if (library.chartDropDown.dataSource.size == 0) populateCharts();
    final chosen:Null<Song> = SongRegistry.instance.fetchEntry(EditorUI.selectedId(library.songDropDown, ''));
    final parts:Array<String> = EditorUI.selectedId(library.chartDropDown, '').split('|');
    if (chosen == null || parts.length < 2)
    {
      setStatus('Choose a song and a chart first.');
      return;
    }
    if (withModchart) unlessUnsaved(() -> loadSong(chosen, parts[0], parts[1], true));
    else
      loadSong(chosen, parts[0], parts[1], false);
  }

  function loadSong(chosen:Song, variation:String, difficultyId:String, withModchart:Bool):Void
  {
    var difficulty:Null<SongDifficulty> = null;
    try
    {
      chosen.cacheCharts();
      difficulty = chosen.getDifficulty(difficultyId, variation);
    }
    catch (e:Dynamic) {}
    if (difficulty == null || difficulty.notes == null)
    {
      setStatus('Could not read the chart of ${chosen.id}.');
      return;
    }

    pausePlayback();
    FlxG.sound.music?.stop();
    song = chosen;
    chart = difficulty;
    loadedVariation = variation;
    loadedDifficulty = difficultyId;

    conductor.forceBPM(null);
    if (difficulty.timeChanges != null && difficulty.timeChanges.length > 0) conductor.mapTimeChanges(difficulty.timeChanges);
    else
      conductor.forceBPM(DEMO_BPM);
    loadMusic();

    playerNotes = [];
    opponentNotes = [];
    var lastNote:Float = 0;
    for (note in difficulty.notes)
    {
      switch (note.getStrumlineIndex())
      {
        case 0:
          playerNotes.push(note);
        case 1:
          opponentNotes.push(note);
        default:
      }
      lastNote = Math.max(lastNote, note.time + note.length);
    }
    songLength = FlxG.sound.music != null && FlxG.sound.music.length > 0 ? FlxG.sound.music.length : lastNote + 2000;
    buildStrumlines((difficulty.noteStyle != null ? NoteStyleRegistry.instance.fetchEntry(difficulty.noteStyle) : null) ?? NoteStyleRegistry.instance.fetchDefault(),
      difficulty.scrollSpeed);
    timeline.setNotes(opponentNotes, playerNotes);
    seekToMs(0);

    if (withModchart)
    {
      final loaded:Null<ModchartFileData> = ModchartData.load(chosen.id, variation);
      setData(loaded ?? ModchartData.createEmpty());
      savePath = null;
      saveName = '${chosen.id}${ModchartData.FILE_SUFFIX}' + (variation == Constants.DEFAULT_VARIATION ? '' : '-$variation');
      setStatus(loaded == null ? '${chosen.id} has no modchart yet, this is a new one.' : 'Loaded the modchart of ${chosen.id}.');
    }
    else
      setStatus('Loaded ${chosen.id} ($difficultyId).');
  }

  function loadMusic():Void
  {
    if (chart == null) return;
    try
    {
      chart.cacheInst();
      chart.playInst();
      FlxG.sound.music?.pause();
      applyRate();
    }
    catch (e:Dynamic)
    {
      setStatus('Could not load the music, the notes still play.');
    }
  }

  public function useDemo():Void
  {
    pausePlayback();
    FlxG.sound.music?.stop();
    song = null;
    chart = null;
    conductor.forceBPM(DEMO_BPM);
    buildStrumlines(NoteStyleRegistry.instance.fetchDefault(), 1.0);
    loadDemoNotes();
    setStatus('Using the demo notes.');
  }

  function loadDemoNotes():Void
  {
    playerNotes = [];
    opponentNotes = [];
    final beatMs:Float = 60000 / DEMO_BPM;
    for (beat in 0...DEMO_LENGTH_BEATS)
      for (half in 0...2)
      {
        final time:Float = (beat + half * 0.5) * beatMs;
        final lane:Int = (beat * 2 + half) % Strumline.KEY_COUNT;
        final length:Float = beat % 8 == 7 && half == 0 ? beatMs * 0.5 : 0;
        playerNotes.push(new SongNoteData(time, lane, length));
        opponentNotes.push(new SongNoteData(time, (Strumline.KEY_COUNT - 1 - lane) + Strumline.KEY_COUNT, length));
      }
    songLength = DEMO_LENGTH_BEATS * beatMs;
    timeline.setNotes(opponentNotes, playerNotes);
    seekToMs(0);
  }

  function buildStrumlines(noteStyle:NoteStyle, scrollSpeed:Float):Void
  {
    for (old in [opponentStrumline, playerStrumline])
    {
      if (old == null) continue;
      remove(old, true);
      old.destroy();
    }

    final opponent:Strumline = new Strumline(noteStyle, false, scrollSpeed);
    final player:Strumline = new Strumline(noteStyle, false, scrollSpeed);
    for (strumline in [opponent, player])
    {
      strumline.conductorInUse = conductor;
      strumline.cameras = [camPreview];
      strumline.scrollSpeed = scrollSpeed;
      strumline.setDownscroll(Preferences.downscroll);
      strumline.y = Preferences.downscroll ? FlxG.height - strumline.height - Constants.STRUMLINE_Y_OFFSET - noteStyle.getStrumlineOffsets()[1] : Constants.STRUMLINE_Y_OFFSET;
    }
    opponent.x = Constants.STRUMLINE_X_OFFSET;
    player.x = FlxG.width / 2 + Constants.STRUMLINE_X_OFFSET;
    if (Preferences.middlescroll)
    {
      player.x = (FlxG.width - player.width) / 2;
      opponent.strumlineScale.set(0.65, 0.65);
      opponent.x = Math.max(0, (player.x - opponent.width) / 2);
    }
    if (!Preferences.opponentNotes) opponent.visible = false;

    final at:Int = members.indexOf(frame);
    insert(at, player);
    insert(at, opponent);
    opponentStrumline = opponent;
    playerStrumline = player;
    playTest.strumline = player;
    manager.setStrumlines(opponent, player);
  }

  function reloadNotes():Void
  {
    final from:Float = songTime - 100;
    for (side in [{strumline: opponentStrumline, notes: opponentNotes}, {strumline: playerStrumline, notes: playerNotes}])
    {
      final strumline:Null<Strumline> = side.strumline;
      if (strumline == null) continue;
      final speed:Float = strumline.scrollSpeed;
      strumline.clean();
      strumline.scrollSpeed = speed;
      strumline.applyNoteData(side.notes.filter(note -> note.time >= from));
    }
  }

  static function hitPassedNotes(strumline:Null<Strumline>, time:Float):Void
  {
    if (strumline == null) return;
    for (note in strumline.notes.members)
      if (note != null && note.alive && !note.hasBeenHit && note.strumTime <= time) strumline.hitNote(note);
  }


  function hasSelection():Bool return selection.length > 0;

  public function select(event:ModchartEventData):Void
  {
    selection = [event];
    setCurrent(event);
  }

  public function selectMany(events:Array<ModchartEventData>):Void
  {
    selection = events;
    setCurrent(events.length > 0 ? events[0] : null);
    if (events.length > 1) setStatus('${events.length} events selected.');
  }

  public function toggleSelected(event:ModchartEventData):Void
  {
    if (selection.contains(event)) selection.remove(event);
    else
      selection.push(event);
    setCurrent(selection.contains(event) ? event : (selection.length > 0 ? selection[selection.length - 1] : null));
  }

  public function clearSelection():Void
  {
    if (selection.length > 0 || current != null) selectMany([]);
  }

  public function setCurrent(event:Null<ModchartEventData>):Void
  {
    current = event;
    inspector.refresh();
  }

  function selectSameEffect():Void
  {
    if (current == null) return;
    selectMany([for (event in data.events) if (event.modifier == current.modifier) event]);
  }

  /**
   * Selects the event of a row that is closest to the playhead, to open the row.
   */
  public function chooseRow(modifier:String):Void
  {
    final beat:Float = currentBeat();
    var best:Null<ModchartEventData> = null;
    for (event in data.events)
      if (event.modifier == modifier && (best == null || Math.abs(event.beat - beat) < Math.abs(best.beat - beat))) best = event;
    if (best != null) select(best);
  }

  public function setNewTarget(target:String):Void
  {
    newTarget = target;
    library.refreshTarget();
  }


  public function pushUndo(force:Bool = false):Void
  {
    final now:Float = haxe.Timer.stamp();
    if (!force && lastUndoStamp >= 0 && now - lastUndoStamp < 0.6) return;
    lastUndoStamp = now;
    final snapshot:String = ModchartData.serialize(data, false);
    if (undoStack.length > 0 && undoStack[undoStack.length - 1] == snapshot) return;
    undoStack.push(snapshot);
    if (undoStack.length > MAX_UNDO) undoStack.shift();
    redoStack = [];
  }

  function undo():Void
  {
    if (undoStack.length == 0) return;
    redoStack.push(ModchartData.serialize(data, false));
    restore(undoStack.pop());
  }

  function redo():Void
  {
    if (redoStack.length == 0) return;
    undoStack.push(ModchartData.serialize(data, false));
    restore(redoStack.pop());
  }

  function restore(snapshot:String):Void
  {
    final restored:Null<ModchartFileData> = ModchartData.parse(snapshot);
    if (restored == null) return;
    final places:Array<Int> = [for (event in selection) data.events.indexOf(event)];
    final place:Int = current == null ? -1 : data.events.indexOf(current);
    data = restored;
    lastUndoStamp = -1;
    selection = [for (index in places) if (index >= 0 && index < data.events.length) data.events[index]];
    current = data.events[place];
    if (current != null && !selection.contains(current)) selection.push(current);
    commit(null);
  }

  /**
   * Changes every selected event at once.
   */
  public function change(edit:ModchartEventData->Void):Void
  {
    if (selection.length == 0) return;
    pushUndo();
    for (event in selection) edit(event);
    commit(null);
  }

  /**
   * Shows a change that is still being made.
   */
  public function refreshLive():Void
  {
    version++;
    manager.reset();
    manager.setData(data);
    inspector.refresh();
  }

  public function commit(?message:String):Void
  {
    ModchartData.sortEvents(data.events);
    refreshLive();
    if (message != null) setStatus(message);
  }

  function setData(next:ModchartFileData):Void
  {
    data = next;
    undoStack = [];
    redoStack = [];
    selection = [];
    current = data.events[0];
    if (current != null) selection.push(current);
    commit(null);
    savedSnapshot = ModchartData.serialize(data, false);
  }

  public function addAt(modifier:String, beat:Float):Void
  {
    pushUndo(true);
    final event:ModchartEventData = ModchartData.createEvent(beat);
    event.modifier = modifier;
    event.target = newTarget;
    event.value = ModchartData.getSuggestedValue(modifier);
    event.duration = 1;
    event.ease = 'cubeOut';
    if (current != null)
    {
      event.duration = current.duration;
      event.ease = current.ease;
      if (current.modifier == modifier && Math.abs(manager.getModifier(modifier, beat, newTarget != 'opponent') - event.value) < 0.001)
        event.value = ModchartData.getDefaultValue(modifier);
    }
    data.events.push(event);
    selection = [event];
    current = event;
    commit('Added $modifier at beat ${EditorUI.formatNumber(beat, 3)}');
    timeline.show(event);
  }

  public function insertPreset(name:String):Void
  {
    final used:Array<String> = [];
    for (event in data.events) if (!used.contains(event.modifier)) used.push(event.modifier);
    final beat:Float = snapBeat(currentBeat());
    final events:Array<ModchartEventData> = ModchartPresets.build(name, beat, newTarget, -1, used);
    if (events.length == 0)
    {
      setStatus('There is nothing to reset.');
      return;
    }
    pushUndo(true);
    for (event in events) data.events.push(event);
    selection = events;
    current = events[0];
    commit('Added "$name" at beat ${EditorUI.formatNumber(beat, 3)}');
    timeline.show(events[0]);
  }

  function cut():Void
  {
    if (selection.length == 0) return;
    copy();
    deleteSelected();
  }

  function copy():Void
  {
    if (selection.length == 0) return;
    clipboard = [for (event in selection) ModchartData.copyEvent(event)];
    ModchartData.sortEvents(clipboard);
    setStatus(clipboard.length == 1 ? 'Copied 1 event.' : 'Copied ${clipboard.length} events.');
  }

  function pasteAt(beat:Float):Void
  {
    if (clipboard.length == 0) return;
    final first:Float = clipboard[0].beat;
    addCopies(clipboard, beat - first, 'Pasted');
  }

  function addCopies(events:Array<ModchartEventData>, shift:Float, word:String):Void
  {
    pushUndo(true);
    final copies:Array<ModchartEventData> = [];
    for (event in events)
    {
      final copy:ModchartEventData = ModchartData.copyEvent(event);
      copy.beat = Math.max(0, copy.beat + shift);
      copies.push(copy);
      data.events.push(copy);
    }
    selection = copies;
    current = copies[0];
    commit(copies.length == 1 ? '$word 1 event.' : '$word ${copies.length} events.');
    timeline.show(copies[0]);
  }

  public function duplicate():Void
  {
    if (selection.length == 0) return;
    var start:Float = Math.POSITIVE_INFINITY;
    var end:Float = 0;
    for (event in selection)
    {
      start = Math.min(start, event.beat);
      end = Math.max(end, event.beat + event.duration);
    }
    addCopies(selection.copy(), Math.max(1, Math.ceil(end - start - 0.001)), 'Doubled');
  }

  public function deleteSelected():Void
  {
    if (selection.length == 0) return;
    pushUndo(true);
    final count:Int = selection.length;
    for (event in selection) data.events.remove(event);
    selection = [];
    current = null;
    commit(count == 1 ? 'Deleted 1 event.' : 'Deleted $count events.');
  }

  function nudge(beats:Float):Void
  {
    change(event -> event.beat = Math.max(0, event.beat + beats));
  }

  function swapTarget():Void
  {
    change(event -> event.target = switch (event.target)
    {
      case 'player': 'opponent';
      case 'opponent': 'player';
      default: event.target;
    });
  }

  function mirrorLanes():Void
  {
    change(event -> if (event.lane >= 0) event.lane = 3 - event.lane);
  }

  function reverseSelected():Void
  {
    if (selection.length < 2) return;
    var start:Float = Math.POSITIVE_INFINITY;
    var end:Float = 0;
    for (event in selection)
    {
      start = Math.min(start, event.beat);
      end = Math.max(end, event.beat + event.duration);
    }
    change(event -> event.beat = start + end - event.beat - event.duration);
  }

  public function openEventMenu(x:Float, y:Float):Void
  {
    EditorUI.popup([
      {text: 'Cut', shortcut: 'Ctrl+X', action: cut},
      {text: 'Copy', shortcut: 'Ctrl+C', action: copy},
      {text: 'Duplicate', shortcut: 'Ctrl+D', action: duplicate},
      {text: 'Delete', shortcut: 'Delete', action: deleteSelected},
      null,
      {text: 'Go To', action: goToCurrent},
      {text: 'Select the Same Effect', action: selectSameEffect},
      {text: 'Send to the Other Side', action: swapTarget},
      {text: 'Go Back to Normal After It', action: addReturn}
    ], x, y).cameras = [camUI];
  }

  public function openEmptyMenu(beat:Float, modifier:Null<String>, x:Float, y:Float):Void
  {
    final chosen:String = library.chosenEffect();
    final items:Array<Null<EditorMenuItem>> = [{text: 'Add $chosen Here', action: () -> addAt(chosen, beat)}];
    if (modifier != null && modifier != chosen) items.push({text: 'Add $modifier Here', action: () -> addAt(modifier, beat)});
    items.push({text: 'Paste Here', action: clipboard.length > 0 ? () -> pasteAt(beat) : null});
    items.push(null);
    items.push({
      text: 'Play from Here',
      action: () ->
      {
        scrubTo(beat);
        startPlayback();
      }
    });
    EditorUI.popup(items, x, y).cameras = [camUI];
  }

  /**
   * Adds the events that undo the selected ones, right after them.
   */
  function addReturn():Void
  {
    if (selection.length == 0) return;
    pushUndo(true);
    final added:Array<ModchartEventData> = [];
    for (event in selection)
    {
      final back:ModchartEventData = ModchartData.copyEvent(event);
      back.beat = event.beat + event.duration;
      back.value = event.relative == true ? -event.value : ModchartData.getDefaultValue(event.modifier);
      added.push(back);
      data.events.push(back);
    }
    selection = added;
    current = added[0];
    commit('They go back to normal.');
    timeline.show(added[0]);
  }


  function unsaved():Bool return ModchartData.serialize(data, false) != savedSnapshot;

  function unlessUnsaved(action:Void->Void):Void
  {
    if (!unsaved())
    {
      action();
      return;
    }
    haxe.ui.containers.dialogs.Dialogs.confirm('This modchart has changes that were not saved.\n\nContinue without saving them?', 'Unsaved Changes', action);
  }

  function newModchart():Void
  {
    setData(ModchartData.createEmpty());
    savePath = null;
    setStatus('New modchart.');
  }

  function openModchart():Void
  {
    FileUtil.browseForFile('Open Modchart', [FileUtil.FILE_FILTER_JSON], function(file:funkin.util.file.FileUtil.SelectedFileData):Void
    {
      final loaded:Null<ModchartFileData> = ModchartData.parse(file?.bytes?.toString());
      if (loaded == null)
      {
        setStatus('That file is not a modchart.');
        return;
      }
      saveName = haxe.io.Path.withoutExtension(file.name);
      savePath = #if desktop file.fullPath #else null #end;
      setData(loaded);
      setStatus('Opened ${file.name}.');
    });
  }

  function save(ask:Bool):Void
  {
    final snapshot:String = ModchartData.serialize(data, false);
    final content:String = ModchartData.serialize(data);
    #if desktop
    if (!ask && savePath != null)
    {
      try
      {
        sys.io.File.saveContent(savePath, content);
        savedSnapshot = snapshot;
        setStatus('Saved to $savePath');
        return;
      }
      catch (e:Dynamic) {}
    }
    #end
    FileUtil.saveFile('Save Modchart', haxe.io.Bytes.ofString(content), [FileUtil.FILE_FILTER_JSON], function(path:String):Void
    {
      #if desktop savePath = path; #end
      savedSnapshot = snapshot;
      setStatus('Saved to $path');
    }, null, '$saveName.json');
  }

  function exitEditor():Void
  {
    unlessUnsaved(() ->
    {
      pausePlayback();
      FlxG.sound.music?.stop();
      funkin.ui.debug.DebugMenuState.leaveEditor();
    });
  }


  function togglePlayTest():Void
  {
    if (playTest.active) stopPlayTest();
    else
      startPlayTest();
  }

  function startPlayTest():Void
  {
    if (playTest.active || testing || playerStrumline == null) return;
    closePopups();
    FocusManager.instance.focus = null;
    pausePlayback();
    seekToMs(Math.max(0, songTime - 1500));
    playTest.start();
    startPlayback();
    setStatus('Play with your keys or by touching the lanes. Esc or P stops.');
  }

  function stopPlayTest():Void
  {
    if (!playTest.active) return;
    pausePlayback();
    setStatus(playTest.stop());
    reloadNotes();
  }

  function testInGame():Void
  {
    if (testing) return;
    if (song == null || chart == null)
    {
      setStatus('Load a song first, in the Song tab at the left.');
      library.dock.open(2);
      return;
    }
    stopPlayTest();
    pausePlayback();
    closePopups();
    FlxG.sound.music?.stop();
    ModchartData.playtestData = ModchartData.parse(ModchartData.serialize(data, false));
    funkin.play.PlayStatePlaylist.reset();
    funkin.play.GameOverSubState.reset();
    funkin.play.PauseSubState.reset();

    testing = true;
    subStateClosed.remove(onTestClosed);
    subStateClosed.add(onTestClosed);
    camUI.kill();
    camPreview.kill();
    FlxG.cameras.remove(camUI, false);
    FlxG.cameras.remove(camPreview, false);
    FlxG.cameras.reset(new FunkinCamera('modchartTest'));
    persistentUpdate = false;
    persistentDraw = false;
    Cursor.hide();
    Main.debugDisplayInBar(0);

    Transition.openPlayState({
      targetSong: song,
      targetDifficulty: loadedDifficulty,
      targetVariation: loadedVariation,
      practiceMode: true,
      botPlayMode: botplay,
      startTimestamp: songTime,
      playbackRate: RATES[rateIndex]
    }, {
      transition: Throbber,
      shouldStopMusic: true
    }, true);
  }

  function onTestClosed(closed:flixel.FlxSubState):Void
  {
    if (closed != null && (funkin.util.state.FlxStateUtil.isTransition(closed) || funkin.util.state.FlxStateUtil.isLoadingState(closed))) return;
    subStateClosed.remove(onTestClosed);
    testing = false;
    ModchartData.playtestData = null;
    FlxG.sound.music?.stop();

    camPreview.revive();
    camUI.revive();
    FlxG.cameras.reset(camPreview);
    FlxG.cameras.add(camUI, false);
    FlxG.cameras.setDefaultDrawTarget(camPreview, true);
    layout();
    if (!members.contains(root)) add(root);
    persistentUpdate = true;
    persistentDraw = true;
    Cursor.show();
    loadMusic();
    seekToMs(songTime);
    setStatus('Back from the test.');
  }

  function closePopups():Void
  {
    EditorUI.closePopup();
    for (component in Screen.instance.rootComponents.copy())
    {
      if (Std.isOfType(component, Menu))
      {
        if (cast(component, Menu).menuBar != null) component.dispatch(new UIEvent(UIEvent.CLOSE));
        else
          Screen.instance.removeComponent(component, false);
      }
      for (dropDown in component.findComponents(null, haxe.ui.components.DropDown, -1)) dropDown.hideDropDown();
    }
  }


  override public function update(elapsed:Float):Void
  {
    if (testing)
    {
      super.update(elapsed);
      return;
    }
    Main.debugDisplayInBar(MENU_HEIGHT);
    menuBar.paddingLeft = Main.debugDisplayPadding(true);
    if (layoutWidth != FlxG.width || layoutHeight != FlxG.height) layout();
    if (playing) advance(elapsed);
    conductor.update(songTime, false);

    super.update(elapsed);

    hitPassedNotes(opponentStrumline, songTime);
    if (playTest.active) playTest.play(songTime, conductor);
    else
      hitPassedNotes(playerStrumline, songTime);
    manager.update(conductor.currentBeatTime);
    if (Preferences.middlescroll && opponentStrumline != null) opponentStrumline.capAlpha(0.6);

    toolbar.sync();
    transportBar.sync();
    inspector.update();
    final time:String = '${shortTime(songTime)} / ${shortTime(songLength)}';
    if (timeLabel.text != time) timeLabel.text = time;
    handleShortcuts();
  }

  static function shortTime(ms:Float):String
  {
    final seconds:Float = Math.max(0, ms) / 1000;
    final minutes:Int = Std.int(seconds / 60);
    final rest:Float = Math.floor((seconds - minutes * 60) * 10) / 10;
    final whole:Int = Std.int(rest);
    return '$minutes:${StringTools.lpad('$whole', '0', 2)}.${Math.round((rest - whole) * 10)}';
  }

  function advance(elapsed:Float):Void
  {
    if (FlxG.sound.music != null && chart != null && FlxG.sound.music.playing) songTime = FlxG.sound.music.time;
    else
      songTime += elapsed * 1000 * RATES[rateIndex];
    if (loop && !playTest.active)
    {
      final range = loopRange();
      final now:Float = beatOf(songTime);
      if (now >= range.to || now < range.from - 0.5) seekToMs(conductor.getBeatTimeInMs(range.from));
    }
    if (songTime < songLength) return;
    songTime = songLength;
    if (playTest.active) stopPlayTest();
    else
      pausePlayback();
  }

  function toggleTimelineHeight():Void
  {
    tallTimeline = !tallTimeline;
    layout();
  }

  function togglePanel(left:Bool):Void
  {
    if (left) leftOpen = !leftOpen;
    else
      rightOpen = !rightOpen;
    layout();
  }

  function toggleBothPanels():Void
  {
    final open:Bool = !leftOpen && !rightOpen;
    leftOpen = rightOpen = open;
    layout();
  }

  function showHelp():Void
  {
    haxe.ui.containers.dialogs.Dialogs.messageBox([
      'Choose an effect at the left and press Add. It goes to the playhead.',
      '',
      'Timeline: drag an event to move it, drag its right edge to make it longer. The open row shows the value over the song: drag its points up and down.',
      #if FEATURE_TOUCH_CONTROLS 'Drag an empty part to move around, pinch to zoom, hold for more options, double tap a row to add an event there.' #else 'Drag an empty part to select several, double click a row to add an event there, right click for more. Ctrl and the wheel zoom.' #end,
      '',
      'The strip at the top is the whole song. The one under the numbers shows its notes.'
    ].join('\n'), 'Modchart Editor', haxe.ui.containers.dialogs.MessageBox.MessageBoxType.TYPE_INFO);
  }

  public function setStatus(text:String):Void
  {
    if (statusLabel != null && statusLabel.text != text) statusLabel.text = text;
  }

  var wasTyping:Bool = false;

  function handleShortcuts():Void
  {
    final typing:Bool = wasTyping;
    wasTyping = FocusManager.instance.focus != null;
    if (FlxG.keys.justPressed.TAB && !typing && canUseTimeline())
    {
      FocusManager.instance.focus = null;
      wasTyping = false;
      toggleBothPanels();
      return;
    }
    #if android
    if (FlxG.android.justReleased.BACK)
    {
      if (playTest.active) stopPlayTest();
      else
        exitEditor();
      return;
    }
    #end
    final keys = FlxG.keys.justPressed;
    if (playTest.active)
    {
      if (keys.ESCAPE || keys.P) stopPlayTest();
      return;
    }
    if (FocusManager.instance.focus != null || funkin.util.haxeui.HaxeUIUtil.isModalDialogOpen()) return;
    if (FlxG.keys.pressed.CONTROL || FlxG.keys.pressed.WINDOWS)
    {
      if (keys.Z) FlxG.keys.pressed.SHIFT ? redo() : undo();
      if (keys.Y) redo();
      if (keys.X) cut();
      if (keys.C) copy();
      if (keys.V) pasteAt(snapBeat(currentBeat()));
      if (keys.D) duplicate();
      if (keys.A) selectMany(data.events.copy());
      if (keys.S) save(FlxG.keys.pressed.SHIFT);
      if (keys.O) unlessUnsaved(openModchart);
      if (keys.N) unlessUnsaved(newModchart);
      return;
    }
    if (FlxG.keys.pressed.ALT)
    {
      if (keys.LEFT) nudge(-1);
      if (keys.RIGHT) nudge(1);
      return;
    }
    if (keys.DELETE || keys.BACKSPACE) deleteSelected();
    if (keys.SPACE) togglePlayback();
    if (keys.LEFT) seekBeats(FlxG.keys.pressed.SHIFT ? -beatsPerBar() : -1);
    if (keys.RIGHT) seekBeats(FlxG.keys.pressed.SHIFT ? beatsPerBar() : 1);
    if (keys.UP) jumpToEvent(-1);
    if (keys.DOWN) jumpToEvent(1);
    if (keys.HOME) seekToMs(0);
    if (keys.A) addAt(library.chosenEffect(), snapBeat(currentBeat()));
    if (keys.G)
    {
      if (FlxG.keys.pressed.SHIFT) toggleTimelineHeight();
      else
        timeline.showGraph = !timeline.showGraph;
    }
    if (keys.L) setLoop(!loop);
    if (keys.M) mirrorLanes();
    if (keys.T) swapTarget();
    if (keys.P) startPlayTest();
    if (keys.F1) togglePanel(true);
    if (keys.F2) togglePanel(false);
    if (keys.PLUS || keys.NUMPADPLUS) timeline.zoomTo(timeline.beatsVisible / 1.5);
    if (keys.MINUS || keys.NUMPADMINUS) timeline.zoomTo(timeline.beatsVisible * 1.5);
    if (keys.ZERO) fitSong();
    if (keys.ENTER) testInGame();
    if (keys.ESCAPE) selection.length > 0 ? clearSelection() : exitEditor();
  }

  override public function destroy():Void
  {
    EditorUI.closePopup();
    super.destroy();
  }
}
#end
