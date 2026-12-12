package funkin.ui.debug.modchart;

#if FEATURE_HAXEUI
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.math.FlxPoint;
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
import funkin.play.modchart.ModchartEase;
import funkin.play.modchart.ModchartManager;
import funkin.play.notes.NoteSprite;
import funkin.play.notes.Strumline;
import funkin.play.notes.notestyle.NoteStyle;
import funkin.play.song.Song;
import funkin.play.song.Song.SongDifficulty;
import funkin.ui.transition.Transition;
import funkin.util.FileUtil;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.Button;
import haxe.ui.components.DropDown;
import haxe.ui.components.HorizontalSlider;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ListView;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.VBox;
import haxe.ui.containers.menus.Menu;
import haxe.ui.containers.menus.MenuBar;
import haxe.ui.containers.menus.MenuItem;
import haxe.ui.containers.menus.MenuSeparator;
import haxe.ui.core.Component;
import haxe.ui.events.MouseEvent;
import haxe.ui.events.UIEvent;
import haxe.ui.focus.FocusManager;

class ModchartEditorState extends UIState
{
  static final PANEL_WIDTH:Int = 340;

  static final MENU_HEIGHT:Int = 30;

  static final DEMO_BPM:Float = 120;

  static final DEMO_LENGTH_BEATS:Int = 256;

  static final TIMELINE_HEIGHT:Int = 220;

  static final MAX_UNDO:Int = 100;

  static final SNAPS:Array<{text:String, value:Float}> = [
    {text: '1 beat', value: 1},
    {text: '1/2 beat', value: 0.5},
    {text: '1/4 beat', value: 0.25},
    {text: '1/8 beat', value: 0.125},
    {text: 'Off', value: 0}
  ];

  static final RATES:Array<Float> = [0.25, 0.5, 0.75, 1, 1.25, 1.5];

  static final PRESETS:Array<String> = [
    'Drunk Wave', 'Tipsy Groove', 'Tornado', 'Wavy Path', 'Zig Zag', 'Beat Bounce', 'Spin Receptors', 'Strumline Spin', 'Dizzy Notes', 'Swap Sides',
    'Flip Lanes', 'Invert Lanes', 'Reverse Scroll', 'Hide Notes', 'Hidden + Sudden', 'Speed Up', 'Big Notes', 'Fade Out Lanes', 'Reset All'
  ];

  var timelineView:ModchartTimelineView;

  var snap:Float = 0.25;

  var undoStack:Array<String> = [];

  var redoStack:Array<String> = [];

  var lastUndoStamp:Float = -1;

  var clipboard:Null<ModchartEventData> = null;

  var draggingEvent:Null<ModchartEventData> = null;

  var selection:Array<ModchartEventData> = [];

  var multiSelectMode:Bool = false;

  var dragStartBeats:Array<Float> = [];

  var resizingEvent:Null<ModchartEventData> = null;

  var resizeStartEnd:Float = 0;

  var boxSelecting:Bool = false;

  var boxRect:Array<Float> = [];

  var clipboardEvents:Array<ModchartEventData> = [];

  var pinching:Bool = false;

  var pinchStartDistance:Float = 0;

  var pinchStartBeats:Float = 16;

  var pinchStartY:Float = 0;

  var pinchStartScroll:Int = 0;

  var dragStartBeat:Float = 0;

  var dragStartX:Float = 0;

  var dragMoved:Bool = false;

  var scrubbing:Bool = false;

  var categoryDropDown:DropDown;

  var presetDropDown:DropDown;

  var snapDropDown:DropDown;

  var zoomStepper:NumberStepper;

  var camPreview:FunkinCamera;

  var camUI:FunkinCamera;

  var previewBackground:FlxSprite;

  var opponentStrumline:Null<Strumline> = null;

  var playerStrumline:Null<Strumline> = null;

  var conductor:Conductor;

  var manager:ModchartManager;

  var data:ModchartFileData;

  var selectedEventIndex:Int = -1;

  var song:Null<Song> = null;

  var chart:Null<SongDifficulty> = null;

  var playerNotes:Array<SongNoteData> = [];

  var opponentNotes:Array<SongNoteData> = [];

  var songTime:Float = 0;

  var songLength:Float = 0;

  var playing:Bool = false;

  var syncing:Bool = false;

  var draggingSlider:Bool = false;

  var lastSavedName:String = 'modchart';

  static final PLAY_LEAD_IN_MS:Float = 1500;

  static final DIRECTIONS:Array<funkin.play.notes.NoteDirection> = [LEFT, DOWN, UP, RIGHT];

  var playMode:Bool = false;

  var playHud:Null<flixel.text.FlxText> = null;

  var playScore:Int = 0;

  var playCombo:Int = 0;

  var playMaxCombo:Int = 0;

  var playMisses:Int = 0;

  var playJudged:Int = 0;

  var playAccuracy:Float = 0;

  var playRatings:Map<String, Int> = [];

  var playTouches:Map<Int, Int> = [];

  var playTestButton:Button;

  var loadedVariation:String = Constants.DEFAULT_VARIATION;

  var loadedDifficulty:String = Constants.DEFAULT_DIFFICULTY;

  var playbackRate:Float = 1;

  var rateDropDown:DropDown;

  var botplayCheck:haxe.ui.components.CheckBox;

  var testing:Bool = false;

  var songDropDown:DropDown;

  var chartDropDown:DropDown;

  var playButton:Button;

  var timeLabel:Label;

  var positionSlider:HorizontalSlider;

  var eventList:ListView;

  var beatStepper:NumberStepper;

  var durationStepper:NumberStepper;

  var targetDropDown:DropDown;

  var laneDropDown:DropDown;

  var laneButtons:Array<Button> = [];

  static final LANE_NAMES:Array<String> = ['all', 'left', 'down', 'up', 'right'];

  static final LANE_LABELS:Array<String> = ['All lanes', 'Left', 'Down', 'Up', 'Right'];

  public static function laneIconPath(lane:Int, small:Bool):String
  {
    final index:Int = lane < 0 || lane >= LANE_NAMES.length - 1 ? 0 : lane + 1;
    return 'assets/multi/images/modchart/lane-' + LANE_NAMES[index] + (small ? '-small' : '') + '.png';
  }

  var modifierDropDown:DropDown;

  var valueStepper:NumberStepper;

  var easeDropDown:DropDown;

  var relativeCheck:haxe.ui.components.CheckBox;

  var modifierHint:Label;

  var statusLabel:Label;

  public function new(?initialData:ModchartFileData)
  {
    super();
    data = initialData ?? ModchartData.createEmpty();
  }

  override public function create():Void
  {
    FlxG.sound.music?.stop();

    camPreview = new FunkinCamera('modchartPreview');
    camPreview.bgColor = 0xFF161622;
    camUI = new FunkinCamera('modchartUI');
    camUI.bgColor.alpha = 0;

    FlxG.cameras.reset(camPreview);
    FlxG.cameras.add(camUI, false);
    FlxG.cameras.setDefaultDrawTarget(camPreview, true);
    fitPreviewCamera();

    previewBackground = new FlxSprite(-FlxG.width, -FlxG.height).makeGraphic(1, 1, 0xFF161622);
    previewBackground.setGraphicSize(FlxG.width * 3, FlxG.height * 3);
    previewBackground.updateHitbox();
    previewBackground.cameras = [camPreview];
    add(previewBackground);

    conductor = new Conductor();
    conductor.forceBPM(DEMO_BPM);

    super.create();

    root.cameras = [camUI];
    root.scrollFactor.set();

    buildPanel();
    buildMenuBar();

    timelineView = new ModchartTimelineView(0, FlxG.height - TIMELINE_HEIGHT, FlxG.width, TIMELINE_HEIGHT);
    timelineView.cameras = [camUI];
    timelineView.scrollFactor.set();
    add(timelineView);

    manager = new ModchartManager(data, null, null);
    buildStrumlines(NoteStyleRegistry.instance.fetchDefault(), 1.0);
    loadDemoNotes();
    refreshEventList();
    selectEvent(data.events.length > 0 ? 0 : -1);

    #if FEATURE_TOUCH_CONTROLS
    addBackButton(FlxG.width - PANEL_WIDTH - 130, FlxG.height - TIMELINE_HEIGHT - 120, FlxColor.WHITE, exitEditor, 0.5);
    #end

    Cursor.show();
    setStatus('Ready. Load a song or edit with the demo notes.');
  }

  function fitPreviewCamera():Void
  {
    final width:Float = FlxG.width;
    final height:Float = FlxG.height;
    final areaWidth:Float = width - PANEL_WIDTH;
    final areaHeight:Float = height - TIMELINE_HEIGHT - MENU_HEIGHT;
    final zoom:Float = Math.min(areaWidth / width, areaHeight / height);
    final left:Float = (areaWidth - width * zoom) / 2;
    final top:Float = MENU_HEIGHT + (areaHeight - height * zoom) / 2;
    camPreview.zoom = zoom;
    camPreview.scroll.x = -left / zoom - (width / 2 - width / (2 * zoom));
    camPreview.scroll.y = -top / zoom - (height / 2 - height / (2 * zoom));
  }

  function buildPanel():Void
  {
    final scroll:ScrollView = new ScrollView();
    scroll.width = PANEL_WIDTH;
    scroll.height = FlxG.height - MENU_HEIGHT - TIMELINE_HEIGHT;
    scroll.percentContentWidth = 100;
    scroll.cameras = [camUI];
    scroll.scrollFactor.set();
    add(scroll);
    scroll.x = FlxG.width - PANEL_WIDTH;
    scroll.y = MENU_HEIGHT;

    final panel:VBox = new VBox();
    panel.percentWidth = 100;
    panel.customStyle.paddingLeft = 8;
    panel.customStyle.paddingRight = 8;
    panel.customStyle.paddingTop = 8;
    panel.customStyle.paddingBottom = 8;
    scroll.addComponent(panel);

    panel.addComponent(makeLabel('Song'));
    songDropDown = new DropDown();
    songDropDown.percentWidth = 100;
    songDropDown.searchable = true;
    for (songId in listSongs()) songDropDown.dataSource.add({id: songId, text: songId});
    songDropDown.onChange = function(_:UIEvent):Void
    {
      if (syncing) return;
      populateCharts();
    };
    panel.addComponent(songDropDown);

    panel.addComponent(makeLabel('Chart'));
    chartDropDown = new DropDown();
    chartDropDown.percentWidth = 100;
    panel.addComponent(chartDropDown);

    final songButtons:HBox = makeRow();
    songButtons.addComponent(makeButton('Load Song', loadSelectedSong));
    songButtons.addComponent(makeButton('Song Modchart', loadSongModchart));
    songButtons.addComponent(makeButton('Demo', useDemo));
    panel.addComponent(songButtons);

    panel.addComponent(makeTitle('Playback'));
    final playback:HBox = makeRow();
    playButton = makeButton('Play', togglePlayback);
    playback.addComponent(playButton);
    playback.addComponent(makeButton('Stop', stopPlayback));
    playback.addComponent(makeButton('-1 Beat', () -> seekBeats(-1)));
    playback.addComponent(makeButton('+1 Beat', () -> seekBeats(1)));
    panel.addComponent(playback);

    final rateRow:HBox = makeRow();
    rateRow.addComponent(makeLabel('Rate'));
    rateDropDown = makeDropDown([for (rate in RATES) {id: rate, text: '${rate}x'}]);
    rateDropDown.percentWidth = null;
    rateDropDown.width = 90;
    selectById(rateDropDown, 1.0);
    rateDropDown.onChange = function(_):Void
    {
      if (rateDropDown.selectedItem != null) setPlaybackRate(rateDropDown.selectedItem.id);
    };
    rateRow.addComponent(rateDropDown);
    rateRow.addComponent(makeButton('-1 Bar', () -> seekBeats(-4)));
    rateRow.addComponent(makeButton('+1 Bar', () -> seekBeats(4)));
    panel.addComponent(rateRow);

    timeLabel = makeLabel('');
    panel.addComponent(timeLabel);

    positionSlider = new HorizontalSlider();
    positionSlider.percentWidth = 100;
    positionSlider.min = 0;
    positionSlider.max = 100;
    positionSlider.pos = 0;
    positionSlider.onDragStart = (_) -> draggingSlider = true;
    positionSlider.onDragEnd = function(_):Void
    {
      draggingSlider = false;
      seekToMs(positionSlider.pos / 100 * songLength);
    };
    positionSlider.onChange = function(_:UIEvent):Void
    {
      if (syncing || !draggingSlider) return;
      seekToMs(positionSlider.pos / 100 * songLength);
    };
    panel.addComponent(positionSlider);

    final viewRow:HBox = makeRow();
    viewRow.addComponent(makeLabel('Snap'));
    snapDropDown = makeDropDown([for (entry in SNAPS) {id: entry.value, text: entry.text}]);
    snapDropDown.percentWidth = null;
    snapDropDown.width = 110;
    selectById(snapDropDown, snap);
    snapDropDown.onChange = function(_):Void
    {
      if (snapDropDown.selectedItem != null) snap = snapDropDown.selectedItem.id;
    };
    viewRow.addComponent(snapDropDown);
    viewRow.addComponent(makeLabel('Zoom'));
    zoomStepper = makeStepper(16, 4, 128, 4, 0);
    zoomStepper.percentWidth = null;
    zoomStepper.width = 110;
    zoomStepper.onChange = function(_):Void
    {
      if (timelineView != null) timelineView.beatsVisible = stepperValue(zoomStepper, 16);
    };
    viewRow.addComponent(zoomStepper);
    panel.addComponent(viewRow);

    panel.addComponent(makeTitle('Test'));
    final testRow:HBox = makeRow();
    playTestButton = makeButton('Play Here', togglePlayTest);
    testRow.addComponent(playTestButton);
    testRow.addComponent(makeButton('Test in Game', testInGame));
    botplayCheck = new haxe.ui.components.CheckBox();
    botplayCheck.text = 'Botplay';
    botplayCheck.selected = true;
    testRow.addComponent(botplayCheck);
    panel.addComponent(testRow);
    panel.addComponent(makeLabel('Play Here plays the song in the preview from the playhead with your controls or by touching the lanes. Test in Game opens the full game.'));

    panel.addComponent(makeTitle('Quick Presets'));
    presetDropDown = makeDropDown([for (preset in PRESETS) {id: preset, text: preset}]);
    panel.addComponent(presetDropDown);
    final presetRow:HBox = makeRow();
    presetRow.addComponent(makeButton('Insert at Playhead', insertSelectedPreset));
    panel.addComponent(presetRow);
    panel.addComponent(makeLabel('Presets use the Target and Lane below.'));

    panel.addComponent(makeTitle('Events'));
    eventList = new ListView();
    eventList.percentWidth = 100;
    eventList.height = 160;
    eventList.onChange = function(_:UIEvent):Void
    {
      if (syncing) return;
      final index:Int = eventList.selectedIndex;
      if (index == selectedEventIndex) return;
      haxe.ui.Toolkit.callLater(() -> selectEvent(index));
    };
    panel.addComponent(eventList);

    final eventButtons:HBox = makeRow();
    eventButtons.addComponent(makeButton('Add', addEvent));
    eventButtons.addComponent(makeButton('Duplicate', duplicateEvent));
    eventButtons.addComponent(makeButton('Delete', deleteEvent));
    panel.addComponent(eventButtons);

    panel.addComponent(makeTitle('Selected Event'));

    panel.addComponent(makeLabel('Category'));
    categoryDropDown = makeDropDown([for (category in ModchartData.CATEGORIES) {id: category.name, text: category.name}]);
    categoryDropDown.onChange = function(_):Void
    {
      if (syncing) return;
      populateModifiers(categoryDropDown.selectedItem?.id, null);
    };
    panel.addComponent(categoryDropDown);

    panel.addComponent(makeLabel('Modifier'));
    modifierDropDown = makeDropDown([]);
    panel.addComponent(modifierDropDown);
    populateModifiers(ModchartData.CATEGORIES[0].name, null);

    modifierHint = makeLabel('');
    modifierHint.percentWidth = 100;
    modifierHint.wordWrap = true;
    panel.addComponent(modifierHint);

    panel.addComponent(makeLabel('Value'));
    final valueRow:HBox = makeRow();
    valueStepper = makeStepper(0, -100000, 100000, 1, 3);
    valueStepper.percentWidth = null;
    valueStepper.width = 130;
    valueRow.addComponent(valueStepper);
    valueRow.addComponent(makeButton('Default', () -> setValueField(ModchartData.getDefaultValue(getFieldModifier()))));
    valueRow.addComponent(makeButton('Suggested', () -> setValueField(ModchartData.getSuggestedValue(getFieldModifier()))));
    panel.addComponent(valueRow);

    panel.addComponent(makeLabel('Beat'));
    beatStepper = makeStepper(0, 0, 100000, 0.25, 3);
    panel.addComponent(beatStepper);

    panel.addComponent(makeLabel('Duration (beats)'));
    durationStepper = makeStepper(1, 0, 1000, 0.25, 3);
    panel.addComponent(durationStepper);

    panel.addComponent(makeLabel('Target'));
    targetDropDown = makeDropDown([for (target in ModchartData.TARGETS) {id: target, text: target}]);
    panel.addComponent(targetDropDown);

    panel.addComponent(makeLabel('Lane'));
    laneDropDown = makeDropDown([for (i in 0...LANE_LABELS.length) {id: i - 1, text: LANE_LABELS[i], icon: laneIconPath(i - 1, true)}]);
    laneDropDown.hidden = true;
    panel.addComponent(laneDropDown);

    final laneRow:HBox = makeRow();
    for (i in 0...LANE_LABELS.length)
    {
      final lane:Int = i - 1;
      final button:Button = new Button();
      button.icon = laneIconPath(lane, true);
      button.tooltip = LANE_LABELS[i];
      button.toggle = true;
      button.selected = lane == -1;
      button.width = 52;
      button.height = 44;
      button.onClick = (_:MouseEvent) -> selectLane(lane);
      laneButtons.push(button);
      laneRow.addComponent(button);
    }
    panel.addComponent(laneRow);

    panel.addComponent(makeLabel('Ease'));
    easeDropDown = makeDropDown([for (ease in ModchartEase.NAMES) {id: ease, text: ease}]);
    panel.addComponent(easeDropDown);

    relativeCheck = new haxe.ui.components.CheckBox();
    relativeCheck.text = 'Relative (adds to the current value)';
    relativeCheck.onChange = (_) -> applyFieldsToEvent();
    panel.addComponent(relativeCheck);

    for (control in [beatStepper, durationStepper, valueStepper])
    {
      control.onChange = (_) -> applyFieldsToEvent();
    }
    for (control in [targetDropDown, laneDropDown, modifierDropDown, easeDropDown])
    {
      control.onChange = (_) -> applyFieldsToEvent();
    }

    statusLabel = makeLabel('');
    statusLabel.percentWidth = 100;
    statusLabel.wordWrap = true;
    panel.addComponent(statusLabel);

  }

  function buildMenuBar():Void
  {
    final bar:MenuBar = new MenuBar();
    bar.width = FlxG.width;
    bar.height = MENU_HEIGHT;
    bar.cameras = [camUI];
    bar.scrollFactor.set();
    add(bar);
    bar.x = 0;
    bar.y = 0;

    bar.addComponent(makeMenu('File', [
      {text: 'New', shortcut: 'Ctrl+N', action: newModchart},
      {text: 'Open...', shortcut: 'Ctrl+O', action: openModchart},
      {text: 'Save', shortcut: 'Ctrl+S', action: saveModchart},
      null,
      {text: 'Load Song', action: loadSelectedSong},
      {text: 'Load Song Modchart', action: loadSongModchart},
      {text: 'Use Demo Notes', action: useDemo},
      null,
      {text: 'Exit', shortcut: 'Esc', action: exitEditor}
    ]));

    bar.addComponent(makeMenu('Edit', [
      {text: 'Undo', shortcut: 'Ctrl+Z', action: undo},
      {text: 'Redo', shortcut: 'Ctrl+Y', action: redo},
      null,
      {text: 'Copy', shortcut: 'Ctrl+C', action: copyEvent},
      {text: 'Paste at Playhead', shortcut: 'Ctrl+V', action: pasteEvent},
      {text: 'Duplicate', shortcut: 'Ctrl+D', action: duplicateEvent},
      {text: 'Delete', shortcut: 'Delete', action: deleteEvent},
      null,
      {text: 'Select All', shortcut: 'Ctrl+A', action: selectAll},
      {text: 'Select This Modifier Row', action: selectRow},
      {text: 'Clear Selection', action: clearSelection},
      {text: 'Multi-Select Mode', shortcut: 'Shift', action: toggleMultiSelect},
      null,
      {text: 'Add Event at Playhead', action: addEvent},
      null,
      {text: 'Shift Later Events +1 Beat', action: () -> shiftEventsAfterPlayhead(1)},
      {text: 'Shift Later Events -1 Beat', action: () -> shiftEventsAfterPlayhead(-1)},
      {text: 'Delete Events of This Modifier', action: deleteModifierRow}
    ]));

    bar.addComponent(makeMenu('Playback', [
      {text: 'Play / Pause', shortcut: 'Space', action: togglePlayback},
      {text: 'Stop', action: stopPlayback},
      null,
      {text: 'Back 1 Beat', shortcut: 'Left', action: () -> seekBeats(-1)},
      {text: 'Forward 1 Beat', shortcut: 'Right', action: () -> seekBeats(1)},
      {text: 'Back 1 Bar', action: () -> seekBeats(-4)},
      {text: 'Forward 1 Bar', action: () -> seekBeats(4)},
      null,
      {text: 'Go to Selected Event', action: goToSelectedEvent},
      {text: 'Go to Start', action: () -> seekToMs(0)},
      {text: 'Previous Event', shortcut: 'Up', action: () -> jumpToEvent(-1)},
      {text: 'Next Event', shortcut: 'Down', action: () -> jumpToEvent(1)},
      null,
      {text: 'Play Here', shortcut: 'P', action: togglePlayTest},
      {text: 'Test in Game', shortcut: 'Enter', action: testInGame}
    ]));

    bar.addComponent(makeMenu('View', [
      {text: 'Zoom In', action: () -> setTimelineZoom(timelineView.beatsVisible / 2)},
      {text: 'Zoom Out', action: () -> setTimelineZoom(timelineView.beatsVisible * 2)},
      {text: 'Reset Zoom', action: () -> setTimelineZoom(16)},
      null,
      {text: 'Scroll Rows Up', action: () -> timelineView.rowScroll = Std.int(Math.max(0, timelineView.rowScroll - 1))},
      {text: 'Scroll Rows Down', action: () -> timelineView.rowScroll++}
    ]));

    bar.addComponent(makeMenu('Presets', [
      for (preset in PRESETS)
        {
          text: preset,
          action: () -> {
            selectById(presetDropDown, preset);
            insertSelectedPreset();
          }
        }
    ]));

    bar.addComponent(makeMenu('Help', [
      {
        text: 'Controls',
        action: () -> setStatus('Timeline: tap an event to select it, drag to move, drag its right edge to change its length, tap empty space to seek. Shift+click (or Multi-Select Mode) adds events, Shift+drag box selects. Pinch with two fingers to zoom and drag them to scroll rows. Ctrl+wheel zooms. Space plays, Left/Right moves, Up/Down jumps, Enter tests in game, Ctrl+Z/Y, Ctrl+C/V/D/A, Delete.')
      }
    ]));
  }

  function makeMenu(title:String, items:Array<Null<{text:String, ?shortcut:String, action:Void->Void}>>):Menu
  {
    final menu:Menu = new Menu();
    menu.text = title;
    for (item in items)
    {
      if (item == null)
      {
        menu.addComponent(new MenuSeparator());
        continue;
      }
      final entry:MenuItem = new MenuItem();
      entry.text = item.text;
      if (item.shortcut != null) entry.shortcutText = item.shortcut;
      final action:Void->Void = item.action;
      entry.onClick = (_) -> haxe.ui.Toolkit.callLater(action);
      menu.addComponent(entry);
    }
    return menu;
  }

  function setTimelineZoom(beats:Float):Void
  {
    final value:Float = Math.max(4, Math.min(128, beats));
    timelineView.beatsVisible = value;
    if (zoomStepper != null)
    {
      syncing = true;
      zoomStepper.pos = value;
      syncing = false;
    }
  }

  function makeTitle(text:String):Label
  {
    final label:Label = new Label();
    label.text = text;
    label.customStyle.fontBold = true;
    label.customStyle.fontSize = 16;
    label.customStyle.marginTop = 6;
    return label;
  }

  function makeLabel(text:String):Label
  {
    final label:Label = new Label();
    label.text = text;
    return label;
  }

  function selectLane(lane:Int):Void
  {
    selectById(laneDropDown, lane);
    syncLaneButtons();
    applyFieldsToEvent();
  }

  function syncLaneButtons():Void
  {
    final lane:Int = getFieldLane();
    for (i => button in laneButtons) button.selected = i - 1 == lane;
  }

  function makeRow():HBox
  {
    final row:HBox = new HBox();
    row.percentWidth = 100;
    return row;
  }

  function makeButton(text:String, callback:Void->Void):Button
  {
    final button:Button = new Button();
    button.text = text;
    button.onClick = (_:MouseEvent) -> callback();
    return button;
  }

  function makeStepper(value:Float, min:Float, max:Float, step:Float, precision:Int):NumberStepper
  {
    final stepper:NumberStepper = new NumberStepper();
    stepper.percentWidth = 100;
    stepper.min = min;
    stepper.max = max;
    stepper.step = step;
    stepper.precision = precision;
    stepper.pos = value;
    return stepper;
  }

  function makeDropDown(items:Array<Dynamic>):DropDown
  {
    final dropDown:DropDown = new DropDown();
    dropDown.percentWidth = 100;
    for (item in items) dropDown.dataSource.add(item);
    dropDown.selectedIndex = 0;
    return dropDown;
  }

  function listSongs():Array<String>
  {
    final ids:Array<String> = SongRegistry.instance.listEntryIds();
    ids.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
    return ids;
  }

  function populateCharts():Void
  {
    syncing = true;
    chartDropDown.dataSource.clear();
    final selected:Dynamic = songDropDown.selectedItem;
    final selectedSong:Null<Song> = selected == null ? null : SongRegistry.instance.fetchEntry(selected.id);
    if (selectedSong != null)
    {
      for (variation in selectedSong.variations)
      {
        for (difficulty in selectedSong.listDifficulties(variation, null, true, true))
        {
          chartDropDown.dataSource.add({
            id: '$variation|$difficulty',
            text: variation == Constants.DEFAULT_VARIATION ? difficulty : '$difficulty ($variation)'
          });
        }
      }
    }
    if (chartDropDown.dataSource.size > 0) chartDropDown.selectedIndex = 0;
    syncing = false;
  }

  function getSelectedChart():Null<{song:Song, variation:String, difficulty:String}>
  {
    final songItem:Dynamic = songDropDown.selectedItem;
    final chartItem:Dynamic = chartDropDown.selectedItem;
    if (songItem == null || chartItem == null) return null;
    final selectedSong:Null<Song> = SongRegistry.instance.fetchEntry(songItem.id);
    if (selectedSong == null) return null;
    final parts:Array<String> = Std.string(chartItem.id).split('|');
    if (parts.length < 2) return null;
    return {song: selectedSong, variation: parts[0], difficulty: parts[1]};
  }

  function loadSelectedSong():Void
  {
    final selection = getSelectedChart();
    if (selection == null)
    {
      setStatus('Pick a song and a chart first.');
      return;
    }

    try
    {
      selection.song.cacheCharts();
    }
    catch (e:Dynamic)
    {
      setStatus('Could not read the chart files of ${selection.song.id}.');
      return;
    }

    final difficulty:Null<SongDifficulty> = selection.song.getDifficulty(selection.difficulty, selection.variation);
    if (difficulty == null || difficulty.notes == null)
    {
      setStatus('Could not load that chart.');
      return;
    }

    stopPlayback();
    FlxG.sound.music?.stop();

    song = selection.song;
    chart = difficulty;
    loadedVariation = selection.variation;
    loadedDifficulty = selection.difficulty;
    lastSavedName = '${song.id}${ModchartData.FILE_SUFFIX}' + (selection.variation == Constants.DEFAULT_VARIATION ? '' : '-${selection.variation}');

    conductor.forceBPM(null);
    if (difficulty.timeChanges != null && difficulty.timeChanges.length > 0) conductor.mapTimeChanges(difficulty.timeChanges);
    else
      conductor.forceBPM(DEMO_BPM);

    try
    {
      difficulty.cacheInst();
      difficulty.playInst();
      FlxG.sound.music?.pause();
      applyMusicRate();
    }
    catch (e:Dynamic)
    {
      setStatus('Could not load the instrumental, notes will still play.');
    }

    playerNotes = [];
    opponentNotes = [];
    var lastNoteTime:Float = 0;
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
      lastNoteTime = Math.max(lastNoteTime, note.time + note.length);
    }

    songLength = FlxG.sound.music != null && FlxG.sound.music.length > 0 ? FlxG.sound.music.length : lastNoteTime + 2000;

    final noteStyle:NoteStyle = (difficulty.noteStyle != null ? NoteStyleRegistry.instance.fetchEntry(difficulty.noteStyle) : null) ?? NoteStyleRegistry.instance.fetchDefault();
    buildStrumlines(noteStyle, difficulty.scrollSpeed);
    seekToMs(0);
    setStatus('Loaded ${selection.song.id} (${selection.difficulty}).');
  }

  function loadSongModchart():Void
  {
    final selection = getSelectedChart();
    if (selection == null)
    {
      setStatus('Pick a song and a chart first.');
      return;
    }
    final loaded:Null<ModchartFileData> = ModchartData.load(selection.song.id, selection.variation);
    if (loaded == null)
    {
      setStatus('This song has no modchart yet.');
      return;
    }
    setData(loaded);
    setStatus('Loaded the modchart of ${selection.song.id}.');
  }

  function useDemo():Void
  {
    stopPlayback();
    FlxG.sound.music?.stop();
    song = null;
    chart = null;
    conductor.forceBPM(DEMO_BPM);
    buildStrumlines(NoteStyleRegistry.instance.fetchDefault(), 1.0);
    loadDemoNotes();
    setStatus('Using demo notes.');
  }

  function loadDemoNotes():Void
  {
    playerNotes = [];
    opponentNotes = [];
    final beatMs:Float = 60000 / DEMO_BPM;
    for (beat in 0...DEMO_LENGTH_BEATS)
    {
      for (half in 0...2)
      {
        final time:Float = (beat + half * 0.5) * beatMs;
        final lane:Int = (beat * 2 + half) % Strumline.KEY_COUNT;
        final length:Float = beat % 8 == 7 && half == 0 ? beatMs * 0.5 : 0;
        playerNotes.push(new SongNoteData(time, lane, length));
        opponentNotes.push(new SongNoteData(time, (Strumline.KEY_COUNT - 1 - lane) + Strumline.KEY_COUNT, length));
      }
    }
    songLength = DEMO_LENGTH_BEATS * beatMs;
    seekToMs(0);
  }

  function buildStrumlines(noteStyle:NoteStyle, scrollSpeed:Float):Void
  {
    if (opponentStrumline != null)
    {
      remove(opponentStrumline, true);
      opponentStrumline.destroy();
    }
    if (playerStrumline != null)
    {
      remove(playerStrumline, true);
      playerStrumline.destroy();
    }

    final opponent:Strumline = new Strumline(noteStyle, false, scrollSpeed);
    final player:Strumline = new Strumline(noteStyle, false, scrollSpeed);

    for (strumline in [opponent, player])
    {
      strumline.conductorInUse = conductor;
      strumline.cameras = [camPreview];
      strumline.scrollSpeed = scrollSpeed;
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

    add(opponent);
    add(player);
    opponentStrumline = opponent;
    playerStrumline = player;
    manager.setStrumlines(opponent, player);
  }

  function reloadStrumlineNotes():Void
  {
    final from:Float = songTime - 100;
    for (pair in [{strumline: opponentStrumline, notes: opponentNotes}, {strumline: playerStrumline, notes: playerNotes}])
    {
      final strumline:Null<Strumline> = pair.strumline;
      if (strumline == null) continue;
      final speed:Float = strumline.scrollSpeed;
      strumline.clean();
      strumline.scrollSpeed = speed;
      strumline.applyNoteData(pair.notes.filter(note -> note.time >= from));
    }
  }

  function togglePlayback():Void
  {
    if (playing)
    {
      pausePlayback();
      return;
    }
    playing = true;
    playButton.text = 'Pause';
    if (FlxG.sound.music != null && chart != null)
    {
      FlxG.sound.music.time = songTime;
      FlxG.sound.music.play(false, songTime);
      applyMusicRate();
    }
  }

  function setPlaybackRate(rate:Float):Void
  {
    playbackRate = Math.max(0.05, rate);
    applyMusicRate();
    setStatus('Playback rate ${playbackRate}x.');
  }

  function applyMusicRate():Void
  {
    #if FLX_PITCH
    if (FlxG.sound.music != null && chart != null) FlxG.sound.music.pitch = playbackRate;
    #end
  }

  function jumpToEvent(direction:Int):Void
  {
    if (data.events.length == 0) return;
    final current:Float = conductor.currentBeatTime;
    var target:Null<ModchartEventData> = null;
    if (direction > 0)
    {
      for (event in data.events)
      {
        if (event.beat > current + 0.001)
        {
          target = event;
          break;
        }
      }
    }
    else
    {
      var i:Int = data.events.length - 1;
      while (i >= 0)
      {
        if (data.events[i].beat < current - 0.001)
        {
          target = data.events[i];
          break;
        }
        i--;
      }
    }
    if (target == null) return;
    if (playing) pausePlayback();
    selectEvent(data.events.indexOf(target));
    seekToBeat(target.beat);
  }

  function shiftEventsAfterPlayhead(beats:Float):Void
  {
    final from:Float = conductor.currentBeatTime - 0.001;
    final moved:Array<ModchartEventData> = [for (event in data.events) if (event.beat >= from) event];
    if (moved.length == 0)
    {
      setStatus('No events after the playhead.');
      return;
    }
    pushUndo(true);
    for (event in moved) event.beat = Math.max(0, event.beat + beats);
    commitEvents(getSelectedEvent());
    setStatus('Shifted ${moved.length} events by ${beats > 0 ? '+' : ''}$beats beat.');
  }

  function deleteModifierRow():Void
  {
    final event:Null<ModchartEventData> = getSelectedEvent();
    if (event == null) return;
    final modifier:String = event.modifier;
    final removed:Array<ModchartEventData> = [for (entry in data.events) if (entry.modifier == modifier) entry];
    pushUndo(true);
    for (entry in removed) data.events.remove(entry);
    commitEvents();
    selectEvent(Std.int(Math.min(selectedEventIndex, data.events.length - 1)));
    setStatus('Deleted ${removed.length} "$modifier" events.');
  }

  function testInGame():Void
  {
    if (testing) return;
    final testSong:Null<Song> = song;
    if (testSong == null || chart == null)
    {
      setStatus('Load a song first to test the modchart in game.');
      return;
    }
    pausePlayback();
    closeOpenDropdowns();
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

    Transition.openPlayState({
      targetSong: testSong,
      targetDifficulty: loadedDifficulty,
      targetVariation: loadedVariation,
      practiceMode: true,
      botPlayMode: botplayCheck.selected,
      startTimestamp: songTime,
      playbackRate: playbackRate
    }, {
      transition: Throbber,
      shouldStopMusic: true
    }, true);
  }

  function onTestClosed(closed:flixel.FlxSubState):Void
  {
    if (closed != null && (funkin.util.FlxStateUtil.isTransition(closed) || funkin.util.FlxStateUtil.isLoadingState(closed))) return;
    subStateClosed.remove(onTestClosed);
    testing = false;
    ModchartData.playtestData = null;
    FlxG.sound.music?.stop();

    camPreview.revive();
    camUI.revive();
    FlxG.cameras.reset(camPreview);
    FlxG.cameras.add(camUI, false);
    FlxG.cameras.setDefaultDrawTarget(camPreview, true);
    fitPreviewCamera();
    if (!members.contains(root)) add(root);
    persistentUpdate = true;
    persistentDraw = true;
    Cursor.show();

    if (chart != null)
    {
      try
      {
        chart.cacheInst();
        chart.playInst();
        FlxG.sound.music?.pause();
        applyMusicRate();
      }
      catch (e:Dynamic) {}
    }
    seekToMs(songTime);
    setStatus('Back from the test.');
  }

  function closeOpenDropdowns():Void
  {
    for (component in haxe.ui.core.Screen.instance.rootComponents.copy())
    {
      if (component is Menu)
      {
        if (cast(component, Menu).menuBar != null) component.dispatch(new UIEvent(UIEvent.CLOSE));
        else
          haxe.ui.core.Screen.instance.removeComponent(component, false);
      }
      for (dropDown in component.findComponents(null, DropDown, -1)) dropDown.hideDropDown();
    }
  }

  function pausePlayback():Void
  {
    playing = false;
    if (playButton != null) playButton.text = 'Play';
    if (FlxG.sound.music != null && FlxG.sound.music.playing) FlxG.sound.music.pause();
  }

  function stopPlayback():Void
  {
    pausePlayback();
    seekToMs(0);
  }

  function seekBeats(amount:Float):Void
  {
    final targetBeat:Float = Math.max(0, Math.round(conductor.currentBeatTime) + amount);
    seekToMs(conductor.getBeatTimeInMs(targetBeat));
  }

  function seekToMs(ms:Float):Void
  {
    songTime = Math.max(0, Math.min(ms, songLength));
    if (FlxG.sound.music != null && chart != null) FlxG.sound.music.time = songTime;
    conductor.update(songTime, false);
    reloadStrumlineNotes();
  }

  function goToSelectedEvent():Void
  {
    final event:Null<ModchartEventData> = getSelectedEvent();
    if (event == null) return;
    seekToMs(conductor.getBeatTimeInMs(event.beat));
  }

  function togglePlayTest():Void
  {
    playMode ? stopPlayTest() : startPlayTest();
  }

  function startPlayTest():Void
  {
    if (playMode || testing || playerStrumline == null) return;
    closeOpenDropdowns();
    FocusManager.instance.focus = null;
    pausePlayback();
    playMode = true;
    playScore = 0;
    playCombo = 0;
    playMaxCombo = 0;
    playMisses = 0;
    playJudged = 0;
    playAccuracy = 0;
    playRatings = [];
    playTouches = [];
    playerStrumline.isPlayer = !botplayCheck.selected;
    seekToMs(Math.max(0, songTime - PLAY_LEAD_IN_MS));
    if (playHud == null)
    {
      playHud = new flixel.text.FlxText(0, 0, FlxG.width, '', 20);
      playHud.setFormat(Paths.font('vcr.ttf'), 20, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
      playHud.cameras = [camPreview];
      playHud.scrollFactor.set();
      add(playHud);
    }
    playHud.y = Preferences.downscroll ? 24 : FlxG.height - 60;
    playHud.visible = true;
    updatePlayHud();
    if (playTestButton != null) playTestButton.text = 'Stop Playing';
    togglePlayback();
    setStatus(playerStrumline.isPlayer ? 'Playing from the playhead. Press Esc or P to stop.' : 'Botplay is on, watching from the playhead. Press Esc or P to stop.');
  }

  function stopPlayTest(?finished:Bool = false):Void
  {
    if (!playMode) return;
    playMode = false;
    pausePlayback();
    if (playerStrumline != null)
    {
      for (dir in DIRECTIONS)
      {
        playerStrumline.releaseKey(dir);
        playerStrumline.playStatic(dir);
      }
      playerStrumline.isPlayer = false;
    }
    playTouches = [];
    if (playHud != null) playHud.visible = false;
    if (playTestButton != null) playTestButton.text = 'Play Here';
    reloadStrumlineNotes();
    setStatus('${finished ? 'Song finished' : 'Stopped'}: score $playScore, accuracy ${formatNumber(accuracyPercent(), 2)}%, max combo $playMaxCombo, misses $playMisses.');
  }

  function accuracyPercent():Float
  {
    return playJudged == 0 ? 100 : playAccuracy / playJudged * 100;
  }

  function updatePlayHud():Void
  {
    if (playHud == null) return;
    final ratings:String = [for (name in ['sick', 'good', 'bad', 'shit']) '${name.toUpperCase()} ${playRatings.get(name) ?? 0}'].join('  ');
    playHud.text = 'Score $playScore  |  Combo $playCombo  |  Misses $playMisses  |  ${formatNumber(accuracyPercent(), 2)}%\n$ratings';
  }

  function handlePlayInput():Void
  {
    final strumline:Null<Strumline> = playerStrumline;
    if (strumline == null || !strumline.isPlayer) return;
    final controls = funkin.PlayerSettings.player1.controls;
    final pressed:Array<Bool> = [controls.NOTE_LEFT_P, controls.NOTE_DOWN_P, controls.NOTE_UP_P, controls.NOTE_RIGHT_P];
    final released:Array<Bool> = [controls.NOTE_LEFT_R, controls.NOTE_DOWN_R, controls.NOTE_UP_R, controls.NOTE_RIGHT_R];
    for (i in 0...4)
    {
      if (pressed[i]) pressLane(i, 1000 + i);
      if (released[i]) releaseLane(i, 1000 + i);
    }

    #if FLX_TOUCH
    for (touch in FlxG.touches.list)
    {
      if (touch.justPressed)
      {
        final point:FlxPoint = touch.getViewPosition(camPreview);
        final inside:Bool = point.x >= 0 && point.x < camPreview.width && point.y >= 0 && point.y < camPreview.height;
        if (inside)
        {
          final lane:Int = Std.int(Math.max(0, Math.min(3, point.x / (camPreview.width / 4))));
          playTouches.set(touch.touchPointID, lane);
          pressLane(lane, 2000 + touch.touchPointID);
        }
        point.put();
      }
      else if (touch.justReleased && playTouches.exists(touch.touchPointID))
      {
        releaseLane(playTouches.get(touch.touchPointID), 2000 + touch.touchPointID);
        playTouches.remove(touch.touchPointID);
      }
    }
    #end
  }

  function pressLane(lane:Int, code:Int):Void
  {
    final strumline:Null<Strumline> = playerStrumline;
    if (strumline == null) return;
    final dir:funkin.play.notes.NoteDirection = DIRECTIONS[lane];
    strumline.pressKey(dir, code);
    var target:Null<NoteSprite> = null;
    for (note in strumline.notes.members)
    {
      if (note == null || !note.alive || note.hasBeenHit || note.direction != dir || !note.mayHit) continue;
      if (target == null || note.strumTime < target.strumTime) target = note;
    }
    if (target == null)
    {
      strumline.playPress(dir);
      return;
    }
    final timing:Float = Math.abs(target.strumTime - songTime);
    final rating:String = funkin.play.scoring.Scoring.judgeNote(timing);
    playRatings.set(rating, (playRatings.get(rating) ?? 0) + 1);
    playScore += funkin.play.scoring.Scoring.scoreNote(timing);
    playJudged++;
    playAccuracy += switch (rating)
    {
      case 'sick': 1;
      case 'good': 0.75;
      case 'bad': 0.4;
      default: 0;
    };
    if (rating == 'shit' || rating == 'miss') playCombo = 0;
    else
      playCombo++;
    if (playCombo > playMaxCombo) playMaxCombo = playCombo;
    strumline.hitNote(target);
    updatePlayHud();
  }

  function releaseLane(lane:Int, code:Int):Void
  {
    final strumline:Null<Strumline> = playerStrumline;
    if (strumline == null) return;
    final dir:funkin.play.notes.NoteDirection = DIRECTIONS[lane];
    strumline.releaseKey(dir, code);
    if (!strumline.isKeyHeld(dir)) strumline.playStatic(dir);
  }

  function judgePlayNotes():Void
  {
    final strumline:Null<Strumline> = playerStrumline;
    if (strumline == null) return;
    var changed:Bool = false;
    for (note in strumline.notes.members)
    {
      if (note == null || !note.alive || note.hasBeenHit) continue;
      funkin.util.GRhythmUtil.processWindow(note, true, conductor);
      if (note.hasMissed && !note.handledMiss)
      {
        note.handledMiss = true;
        playMisses++;
        playJudged++;
        playCombo = 0;
        playScore += funkin.play.scoring.Scoring.getMissScore();
        changed = true;
      }
    }
    if (changed) updatePlayHud();
  }

  override public function update(elapsed:Float):Void
  {
    if (testing)
    {
      super.update(elapsed);
      return;
    }
    Main.reserveTopArea(MENU_HEIGHT);
    if (playing)
    {
      if (FlxG.sound.music != null && chart != null && FlxG.sound.music.playing)
      {
        songTime = FlxG.sound.music.time;
      }
      else
      {
        songTime += elapsed * 1000 * playbackRate;
      }
      if (songTime >= songLength)
      {
        pausePlayback();
        songTime = songLength;
        if (playMode) stopPlayTest(true);
      }
    }

    conductor.update(songTime, false);

    super.update(elapsed);

    autoHitNotes(opponentStrumline);
    if (playMode && playerStrumline != null && playerStrumline.isPlayer)
    {
      handlePlayInput();
      judgePlayNotes();
    }
    else
      autoHitNotes(playerStrumline);

    manager.update(conductor.currentBeatTime);
    if (Preferences.middlescroll && opponentStrumline != null) opponentStrumline.capAlpha(0.6);

    updatePlaybackLabels();
    handleTimelineInput();
    timelineView.updateRows(data.events, getSelectedEvent());
    timelineView.redraw(data.events, conductor.currentBeatTime, getSelectedEvent(), selection, boxSelecting ? boxRect : null);
    handleShortcuts();
  }

  function handleTimelineInput():Void
  {
    if (playMode) return;
    if (handleTimelinePinch()) return;
    final pointer = funkin.util.TouchUtil.touch;
    if (pointer == null) return;
    final position:FlxPoint = pointer.getViewPosition(camUI);
    final px:Float = position.x;
    final py:Float = position.y;
    position.put();

    #if FLX_MOUSE
    if (FlxG.mouse.wheel != 0 && timelineView.containsPoint(px, py))
    {
      if (FlxG.keys.pressed.CONTROL) setTimelineZoom(timelineView.beatsVisible * (FlxG.mouse.wheel > 0 ? 0.5 : 2));
      else
        timelineView.rowScroll = Std.int(Math.max(0, timelineView.rowScroll - (FlxG.mouse.wheel > 0 ? 1 : -1)));
    }
    #end

    final additive:Bool = multiSelectMode || FlxG.keys.pressed.SHIFT || FlxG.keys.pressed.CONTROL;

    if (funkin.util.TouchUtil.justPressed && timelineView.containsPoint(px, py))
    {
      final hit:Null<ModchartEventData> = timelineView.eventAt(px, py, data.events);
      if (hit != null)
      {
        if (!additive && timelineView.isOnEventEnd(px, hit, FlxG.onMobile ? 16 : 8))
        {
          selectEvent(data.events.indexOf(hit));
          resizingEvent = hit;
          resizeStartEnd = hit.beat + hit.duration;
          dragStartX = px;
          dragMoved = false;
          return;
        }
        if (additive)
        {
          toggleInSelection(hit);
          if (!selection.contains(hit)) return;
        }
        else if (!selection.contains(hit))
        {
          selectEvent(data.events.indexOf(hit));
        }
        else
        {
          selectPrimary(hit);
        }
        draggingEvent = hit;
        dragStartBeat = hit.beat;
        dragStartBeats = [for (event in selection) event.beat];
        dragStartX = px;
        dragMoved = false;
      }
      else if (timelineView.isInTrack(px, py))
      {
        if (additive)
        {
          boxSelecting = true;
          boxRect = [px, py, px, py];
          return;
        }
        if (playing) pausePlayback();
        scrubbing = true;
        seekToBeat(snapBeat(timelineView.beatAt(px)));
      }
      return;
    }

    if (funkin.util.TouchUtil.pressed)
    {
      final dragging:Null<ModchartEventData> = draggingEvent;
      final resizing:Null<ModchartEventData> = resizingEvent;
      if (resizing != null)
      {
        final end:Float = snapBeat(resizeStartEnd + (px - dragStartX) / timelineView.pixelsPerBeat);
        final duration:Float = Math.max(0, end - resizing.beat);
        if (duration != resizing.duration)
        {
          if (!dragMoved) pushUndo(true);
          dragMoved = true;
          resizing.duration = duration;
          manager.reset();
          manager.refresh();
        }
      }
      else if (dragging != null)
      {
        final target:Float = snapBeat(dragStartBeat + (px - dragStartX) / timelineView.pixelsPerBeat);
        var delta:Float = target - dragStartBeat;
        var lowest:Float = dragStartBeat;
        for (start in dragStartBeats)
          if (start < lowest) lowest = start;
        if (lowest + delta < 0) delta = -lowest;
        if (Math.abs(dragging.beat - (dragStartBeat + delta)) > 0.0001)
        {
          if (!dragMoved) pushUndo(true);
          dragMoved = true;
          for (i in 0...selection.length)
            if (i < dragStartBeats.length) selection[i].beat = dragStartBeats[i] + delta;
          if (!selection.contains(dragging)) dragging.beat = dragStartBeat + delta;
          manager.reset();
          manager.refresh();
        }
      }
      else if (boxSelecting)
      {
        boxRect[2] = px;
        boxRect[3] = py;
      }
      else if (scrubbing)
      {
        final targetBeat:Float = Math.max(0, snapBeat(timelineView.beatAt(px)));
        if (Math.abs(targetBeat - conductor.currentBeatTime) > 0.001) seekToBeat(targetBeat);
      }
    }

    if (funkin.util.TouchUtil.justReleased)
    {
      final dragging:Null<ModchartEventData> = draggingEvent;
      final resizing:Null<ModchartEventData> = resizingEvent;
      if (resizing != null && dragMoved)
      {
        commitEvents(resizing);
        selectPrimary(resizing);
        setStatus('Duration set to ${formatNumber(resizing.duration, 2)} beats.');
      }
      else if (dragging != null && dragMoved)
      {
        commitEvents(dragging);
        selectPrimary(dragging);
        setStatus(selection.length > 1 ? 'Moved ${selection.length} events.' : 'Moved event to beat ${formatNumber(dragging.beat, 2)}.');
      }
      else if (boxSelecting)
      {
        final found:Array<ModchartEventData> = timelineView.eventsInBox(boxRect[0], boxRect[1], boxRect[2], boxRect[3], data.events);
        for (event in found)
          if (!selection.contains(event)) selection.push(event);
        if (found.length > 0) selectPrimary(found[0]);
        setStatus('${selection.length} events selected.');
      }
      draggingEvent = null;
      resizingEvent = null;
      boxSelecting = false;
      scrubbing = false;
    }
  }

  function handleTimelinePinch():Bool
  {
    #if FLX_TOUCH
    final touches = FlxG.touches.list;
    if (touches.length < 2)
    {
      pinching = false;
      return false;
    }
    final a = touches[0].getViewPosition(camUI);
    final b = touches[1].getViewPosition(camUI);
    final midX:Float = (a.x + b.x) / 2;
    final midY:Float = (a.y + b.y) / 2;
    final distance:Float = Math.max(1, Math.sqrt((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y)));
    a.put();
    b.put();
    if (!pinching)
    {
      if (!timelineView.containsPoint(midX, midY)) return false;
      pinching = true;
      pinchStartDistance = distance;
      pinchStartBeats = timelineView.beatsVisible;
      pinchStartY = midY;
      pinchStartScroll = timelineView.rowScroll;
      draggingEvent = null;
      resizingEvent = null;
      boxSelecting = false;
      scrubbing = false;
    }
    final beats:Float = Math.max(1, Math.min(128, pinchStartBeats * pinchStartDistance / distance));
    if (Math.abs(beats - timelineView.beatsVisible) > 0.01) timelineView.beatsVisible = beats;
    final rowsMoved:Int = Math.round((pinchStartY - midY) / ModchartTimelineView.ROW_HEIGHT);
    timelineView.rowScroll = Std.int(Math.max(0, Math.min(Math.max(0, timelineView.rows.length - 1), pinchStartScroll + rowsMoved)));
    return true;
    #else
    return false;
    #end
  }

  function toggleInSelection(event:ModchartEventData):Void
  {
    if (selection.contains(event))
    {
      selection.remove(event);
      if (getSelectedEvent() == event) selectPrimary(selection.length > 0 ? selection[selection.length - 1] : null);
    }
    else
    {
      selection.push(event);
      selectPrimary(event);
    }
    setStatus(selection.length == 1 ? '1 event selected.' : '${selection.length} events selected.');
  }

  function selectPrimary(event:Null<ModchartEventData>):Void
  {
    final kept:Array<ModchartEventData> = selection.copy();
    selectEvent(event == null ? -1 : data.events.indexOf(event));
    selection = kept;
    if (event != null && !selection.contains(event)) selection.push(event);
  }

  function selectAll():Void
  {
    selection = data.events.copy();
    if (selection.length > 0) selectPrimary(getSelectedEvent() ?? selection[0]);
    setStatus('${selection.length} events selected.');
  }

  function selectRow():Void
  {
    final modifier:String = getSelectedEvent()?.modifier ?? getFieldModifier();
    selection = [for (event in data.events) if (event.modifier == modifier) event];
    if (selection.length > 0) selectPrimary(selection[0]);
    setStatus('${selection.length} $modifier events selected.');
  }

  function clearSelection():Void
  {
    final primary:Null<ModchartEventData> = getSelectedEvent();
    selection = primary != null ? [primary] : [];
    setStatus('Selection cleared.');
  }

  function toggleMultiSelect():Void
  {
    multiSelectMode = !multiSelectMode;
    setStatus(multiSelectMode ? 'Multi-select on: tap events to add or remove them, drag on empty space to box select.' : 'Multi-select off.');
  }

  function selectedEvents():Array<ModchartEventData>
  {
    final primary:Null<ModchartEventData> = getSelectedEvent();
    final list:Array<ModchartEventData> = [for (event in selection) if (data.events.contains(event)) event];
    if (primary != null && !list.contains(primary)) list.push(primary);
    list.sort((a, b) -> a.beat < b.beat ? -1 : (a.beat > b.beat ? 1 : 0));
    return list;
  }

  function snapBeat(beat:Float):Float
  {
    if (snap <= 0) return Math.round(beat * 1000) / 1000;
    return Math.round(beat / snap) * snap;
  }

  function seekToBeat(beat:Float):Void
  {
    seekToMs(conductor.getBeatTimeInMs(Math.max(0, beat)));
  }

  function pushUndo(force:Bool = false):Void
  {
    final now:Float = haxe.Timer.stamp();
    if (!force && lastUndoStamp >= 0 && now - lastUndoStamp < 0.6) return;
    lastUndoStamp = now;
    undoStack.push(ModchartData.serialize(data, false));
    if (undoStack.length > MAX_UNDO) undoStack.shift();
    redoStack = [];
  }

  function undo():Void
  {
    final previous:Null<String> = undoStack.pop();
    if (previous == null)
    {
      setStatus('Nothing to undo.');
      return;
    }
    redoStack.push(ModchartData.serialize(data, false));
    restoreSnapshot(previous);
    setStatus('Undo.');
  }

  function redo():Void
  {
    final next:Null<String> = redoStack.pop();
    if (next == null)
    {
      setStatus('Nothing to redo.');
      return;
    }
    undoStack.push(ModchartData.serialize(data, false));
    restoreSnapshot(next);
    setStatus('Redo.');
  }

  function restoreSnapshot(snapshot:String):Void
  {
    final restored:Null<ModchartFileData> = ModchartData.parse(snapshot);
    if (restored == null) return;
    final index:Int = selectedEventIndex;
    data = restored;
    manager.reset();
    manager.setData(data);
    lastUndoStamp = -1;
    selectedEventIndex = Std.int(Math.min(index, data.events.length - 1));
    refreshEventList();
    selectEvent(selectedEventIndex);
  }

  function copyEvent():Void
  {
    final events:Array<ModchartEventData> = selectedEvents();
    if (events.length == 0) return;
    clipboardEvents = [for (event in events) ModchartData.copyEvent(event)];
    clipboard = clipboardEvents[0];
    setStatus(events.length == 1 ? 'Event copied.' : '${events.length} events copied.');
  }

  function pasteEvent():Void
  {
    if (clipboardEvents.length == 0)
    {
      setStatus('Copy an event first.');
      return;
    }
    pushUndo(true);
    final first:Float = clipboardEvents[0].beat;
    final at:Float = Math.max(0, snapBeat(conductor.currentBeatTime));
    final pasted:Array<ModchartEventData> = [];
    for (source in clipboardEvents)
    {
      final copy:ModchartEventData = ModchartData.copyEvent(source);
      copy.beat = Math.max(0, at + (source.beat - first));
      data.events.push(copy);
      pasted.push(copy);
    }
    commitEvents(pasted[0]);
    selection = pasted;
    selectPrimary(pasted[0]);
    setStatus(pasted.length == 1 ? 'Event pasted at beat ${formatNumber(at, 2)}.' : '${pasted.length} events pasted at beat ${formatNumber(at, 2)}.');
  }

  function getFieldModifier():String
  {
    final item:Dynamic = modifierDropDown.selectedItem;
    return item == null ? 'x' : item.id;
  }

  function setValueField(value:Float):Void
  {
    valueStepper.pos = value;
    applyFieldsToEvent();
  }

  function getCategoryOf(modifier:String):String
  {
    for (category in ModchartData.CATEGORIES)
    {
      if (category.modifiers.contains(modifier)) return category.name;
    }
    return ModchartData.MODIFIERS.contains(modifier) ? ModchartData.CATEGORIES[0].name : 'Custom';
  }

  function populateModifiers(category:Null<String>, selected:Null<String>):Void
  {
    final wasSyncing:Bool = syncing;
    syncing = true;
    modifierDropDown.dataSource.clear();
    var modifiers:Array<String> = ModchartData.MODIFIERS;
    for (entry in ModchartData.CATEGORIES)
    {
      if (entry.name == category) modifiers = entry.modifiers;
    }
    if (selected != null && !modifiers.contains(selected)) modifiers = modifiers.concat([selected]);
    for (modifier in modifiers) modifierDropDown.dataSource.add({id: modifier, text: modifier});
    if (selected != null) selectById(modifierDropDown, selected);
    else
      modifierDropDown.selectedIndex = 0;
    syncing = wasSyncing;
    if (!syncing) applyFieldsToEvent();
  }

  function getFieldTarget():String
  {
    final item:Dynamic = targetDropDown.selectedItem;
    return item == null ? 'player' : item.id;
  }

  function getFieldLane():Int
  {
    final item:Dynamic = laneDropDown.selectedItem;
    return item == null ? -1 : item.id;
  }

  function makePresetEvent(beat:Float, modifier:String, value:Float, duration:Float, ease:String, ?target:String):ModchartEventData
  {
    return {
      beat: beat,
      duration: duration,
      target: target ?? getFieldTarget(),
      lane: getFieldLane(),
      modifier: modifier,
      value: value,
      ease: ease
    };
  }

  function insertSelectedPreset():Void
  {
    final preset:Null<String> = presetDropDown.selectedItem?.id;
    if (preset == null) return;
    final beat:Float = Math.max(0, snapBeat(conductor.currentBeatTime));
    final events:Array<ModchartEventData> = switch (preset)
    {
      case 'Drunk Wave': [
          makePresetEvent(beat, 'drunk', 1, 2, 'quadOut'),
          makePresetEvent(beat + 8, 'drunk', 0, 2, 'quadIn')
        ];
      case 'Tipsy Groove': [
          makePresetEvent(beat, 'tipsy', 1, 2, 'sineOut'),
          makePresetEvent(beat + 8, 'tipsy', 0, 2, 'sineIn')
        ];
      case 'Tornado': [
          makePresetEvent(beat, 'tornado', 1, 4, 'sineInOut'),
          makePresetEvent(beat + 8, 'tornado', 0, 4, 'sineInOut')
        ];
      case 'Wavy Path': [
          makePresetEvent(beat, 'wave', 1, 2, 'sineOut'),
          makePresetEvent(beat, 'bumpy', 0.5, 2, 'sineOut'),
          makePresetEvent(beat + 8, 'wave', 0, 2, 'sineIn'),
          makePresetEvent(beat + 8, 'bumpy', 0, 2, 'sineIn')
        ];
      case 'Zig Zag': [
          makePresetEvent(beat, 'zigzag', 1, 2, 'quadOut'),
          makePresetEvent(beat + 8, 'zigzag', 0, 2, 'quadIn')
        ];
      case 'Beat Bounce': [
          makePresetEvent(beat, 'beat', 1, 0, 'instant'),
          makePresetEvent(beat + 8, 'beat', 0, 0, 'instant')
        ];
      case 'Spin Receptors': [
          makePresetEvent(beat, 'angle', 360, 4, 'cubeInOut'),
          makePresetEvent(beat + 4, 'angle', 0, 0, 'instant')
        ];
      case 'Strumline Spin': [
          makePresetEvent(beat, 'rotate', 360, 4, 'cubeInOut'),
          makePresetEvent(beat + 4, 'rotate', 0, 0, 'instant')
        ];
      case 'Dizzy Notes': [
          makePresetEvent(beat, 'dizzy', 1, 0, 'instant'),
          makePresetEvent(beat + 8, 'dizzy', 0, 0, 'instant')
        ];
      case 'Swap Sides': [
          makePresetEvent(beat, 'x', -FlxG.width / 2, 2, 'quadInOut', 'player'),
          makePresetEvent(beat, 'x', FlxG.width / 2, 2, 'quadInOut', 'opponent')
        ];
      case 'Flip Lanes': [makePresetEvent(beat, 'flip', 1, 2, 'quadInOut')];
      case 'Invert Lanes': [makePresetEvent(beat, 'invert', 1, 2, 'quadInOut')];
      case 'Reverse Scroll': [makePresetEvent(beat, 'reverse', 1, 2, 'quadInOut')];
      case 'Hide Notes': [
          makePresetEvent(beat, 'stealth', 1, 2, 'linear'),
          makePresetEvent(beat + 8, 'stealth', 0, 2, 'linear')
        ];
      case 'Hidden + Sudden': [
          makePresetEvent(beat, 'hidden', 0.8, 2, 'linear'),
          makePresetEvent(beat, 'sudden', 0.8, 2, 'linear')
        ];
      case 'Speed Up': [makePresetEvent(beat, 'speed', 1.5, 2, 'quadOut')];
      case 'Big Notes': [
          makePresetEvent(beat, 'noteScale', 1.4, 1, 'backOut'),
          makePresetEvent(beat, 'scale', 1.4, 1, 'backOut')
        ];
      case 'Fade Out Lanes': [makePresetEvent(beat, 'alpha', 0, 2, 'linear')];
      case 'Reset All': [
          for (modifier in usedModifiers())
            makePresetEvent(beat, modifier, ModchartData.getDefaultValue(modifier), 1, 'quadOut', 'both')
        ];
      default: [];
    }
    if (events.length == 0)
    {
      setStatus('Nothing to reset.');
      return;
    }
    pushUndo(true);
    for (event in events) data.events.push(event);
    commitEvents(events[0]);
    selectEvent(data.events.indexOf(events[0]));
    setStatus('Inserted "$preset" at beat ${formatNumber(beat, 2)}.');
  }

  function usedModifiers():Array<String>
  {
    final result:Array<String> = [];
    for (event in data.events)
    {
      if (!result.contains(event.modifier)) result.push(event.modifier);
    }
    return result;
  }

  function autoHitNotes(strumline:Null<Strumline>):Void
  {
    if (strumline == null) return;
    for (note in strumline.notes.members)
    {
      if (note == null || !note.alive || note.hasBeenHit) continue;
      if (note.strumTime <= songTime) strumline.hitNote(note);
    }
  }

  function updatePlaybackLabels():Void
  {
    final seconds:Float = songTime / 1000;
    final totalSeconds:Float = songLength / 1000;
    timeLabel.text = '${formatTime(seconds)} / ${formatTime(totalSeconds)}   Beat ${formatNumber(conductor.currentBeatTime, 2)}';
    if (!draggingSlider && songLength > 0)
    {
      syncing = true;
      positionSlider.pos = songTime / songLength * 100;
      syncing = false;
    }
  }

  function handleShortcuts():Void
  {
    if (playMode)
    {
      if (FlxG.keys.justPressed.ESCAPE || FlxG.keys.justPressed.P) stopPlayTest();
      #if android
      if (FlxG.android.justReleased.BACK) stopPlayTest();
      #end
      return;
    }
    if (FocusManager.instance.focus != null) return;
    if (FlxG.keys.justPressed.P) startPlayTest();
    if (FlxG.keys.pressed.CONTROL)
    {
      if (FlxG.keys.justPressed.Z) undo();
      if (FlxG.keys.justPressed.Y) redo();
      if (FlxG.keys.justPressed.C) copyEvent();
      if (FlxG.keys.justPressed.V) pasteEvent();
      if (FlxG.keys.justPressed.D) duplicateEvent();
      if (FlxG.keys.justPressed.A) selectAll();
      if (FlxG.keys.justPressed.S) saveModchart();
      if (FlxG.keys.justPressed.O) openModchart();
      if (FlxG.keys.justPressed.N) newModchart();
      return;
    }
    if (FlxG.keys.justPressed.DELETE) deleteEvent();
    if (FlxG.keys.justPressed.SPACE) togglePlayback();
    if (FlxG.keys.justPressed.LEFT) seekBeats(-1);
    if (FlxG.keys.justPressed.RIGHT) seekBeats(1);
    if (FlxG.keys.justPressed.UP) jumpToEvent(-1);
    if (FlxG.keys.justPressed.DOWN) jumpToEvent(1);
    if (FlxG.keys.justPressed.ENTER) testInGame();
    if (FlxG.keys.justPressed.ESCAPE) exitEditor();
    #if android
    if (FlxG.android.justReleased.BACK) exitEditor();
    #end
  }

  function setData(newData:ModchartFileData):Void
  {
    if (data.events.length > 0) pushUndo(true);
    data = newData;
    manager.reset();
    manager.setData(data);
    refreshEventList();
    selectEvent(data.events.length > 0 ? 0 : -1);
  }

  function getSelectedEvent():Null<ModchartEventData>
  {
    if (selectedEventIndex < 0 || selectedEventIndex >= data.events.length) return null;
    return data.events[selectedEventIndex];
  }

  function describeEvent(event:ModchartEventData):String
  {
    final lane:String = event.lane < 0 ? 'all' : ['L', 'D', 'U', 'R'][event.lane];
    return 'b${formatNumber(event.beat, 2)}  ${event.target}[$lane]  ${event.modifier} ${event.relative == true ? '+=' : '='} ${formatNumber(event.value, 2)}  (${formatNumber(event.duration, 2)}b ${event.ease})';
  }

  function refreshEventList():Void
  {
    syncing = true;
    eventList.dataSource.clear();
    for (event in data.events) eventList.dataSource.add({text: describeEvent(event), icon: laneIconPath(event.lane, true)});
    eventList.selectedIndex = selectedEventIndex;
    syncing = false;
  }

  function selectEvent(index:Int):Void
  {
    selectedEventIndex = index;
    final event:Null<ModchartEventData> = getSelectedEvent();
    selection = event != null ? [event] : [];
    syncing = true;
    if (eventList.selectedIndex != index) eventList.selectedIndex = index;
    if (event != null)
    {
      beatStepper.pos = event.beat;
      durationStepper.pos = event.duration;
      valueStepper.pos = event.value;
      selectById(targetDropDown, event.target);
      selectById(laneDropDown, event.lane);
      syncLaneButtons();
      selectById(categoryDropDown, getCategoryOf(event.modifier));
      populateModifiers(getCategoryOf(event.modifier), event.modifier);
      selectById(easeDropDown, event.ease);
      relativeCheck.selected = event.relative == true;
      modifierHint.text = ModchartData.getModifierDescription(event.modifier);
      if (timelineView != null) timelineView.ensureRowVisible(event.modifier);
    }
    else
    {
      modifierHint.text = 'Press Add to create an event at the current beat.';
    }
    syncing = false;
  }

  function selectById(dropDown:DropDown, id:Dynamic):Void
  {
    for (i in 0...dropDown.dataSource.size)
    {
      if (dropDown.dataSource.get(i).id == id)
      {
        dropDown.selectedIndex = i;
        return;
      }
    }
    dropDown.selectedIndex = 0;
  }

  function applyFieldsToEvent():Void
  {
    if (syncing) return;
    final event:Null<ModchartEventData> = getSelectedEvent();
    if (event == null)
    {
      if (modifierHint != null) modifierHint.text = ModchartData.getModifierDescription(getFieldModifier());
      return;
    }

    pushUndo();
    event.beat = Math.max(0, stepperValue(beatStepper, event.beat));
    event.duration = Math.max(0, stepperValue(durationStepper, event.duration));
    event.value = stepperValue(valueStepper, event.value);
    if (targetDropDown.selectedItem != null) event.target = targetDropDown.selectedItem.id;
    if (laneDropDown.selectedItem != null) event.lane = laneDropDown.selectedItem.id;
    if (easeDropDown.selectedItem != null) event.ease = easeDropDown.selectedItem.id;
    if (relativeCheck.selected) event.relative = true;
    else
      Reflect.deleteField(event, 'relative');
    if (modifierDropDown.selectedItem != null)
    {
      final modifier:String = modifierDropDown.selectedItem.id;
      if (modifier != event.modifier)
      {
        event.modifier = modifier;
        event.value = ModchartData.getDefaultValue(modifier);
        syncing = true;
        valueStepper.pos = event.value;
        syncing = false;
      }
      modifierHint.text = ModchartData.getModifierDescription(modifier);
    }

    commitEvents(event);
  }

  function stepperValue(stepper:NumberStepper, fallback:Float):Float
  {
    final value:Null<Float> = stepper.pos;
    return value == null || Math.isNaN(value) ? fallback : value;
  }

  function commitEvents(?keepSelected:ModchartEventData):Void
  {
    ModchartData.sortEvents(data.events);
    manager.reset();
    manager.refresh();
    if (keepSelected != null) selectedEventIndex = data.events.indexOf(keepSelected);
    refreshEventList();
  }

  function addEvent():Void
  {
    pushUndo(true);
    final event:ModchartEventData = ModchartData.createEvent(Math.max(0, snapBeat(conductor.currentBeatTime)));
    event.target = getFieldTarget();
    event.lane = getFieldLane();
    event.modifier = getFieldModifier();
    if (easeDropDown.selectedItem != null) event.ease = easeDropDown.selectedItem.id;
    event.duration = Math.max(0, stepperValue(durationStepper, 1));
    event.value = ModchartData.getSuggestedValue(event.modifier);
    if (relativeCheck.selected) event.relative = true;
    data.events.push(event);
    commitEvents(event);
    selectEvent(data.events.indexOf(event));
    setStatus('Event added at beat ${formatNumber(event.beat, 2)}.');
  }

  function duplicateEvent():Void
  {
    final events:Array<ModchartEventData> = selectedEvents();
    if (events.length == 0) return;
    pushUndo(true);
    var start:Float = events[0].beat;
    var end:Float = start;
    for (event in events)
      end = Math.max(end, event.beat + Math.max(1, event.duration));
    final span:Float = Math.max(1, end - start);
    final copies:Array<ModchartEventData> = [];
    for (event in events)
    {
      final copy:ModchartEventData = ModchartData.copyEvent(event);
      copy.beat = event.beat + span;
      data.events.push(copy);
      copies.push(copy);
    }
    commitEvents(copies[0]);
    selection = copies;
    selectPrimary(copies[0]);
    if (copies.length > 1) setStatus('Duplicated ${copies.length} events.');
  }

  function deleteEvent():Void
  {
    final events:Array<ModchartEventData> = selectedEvents();
    if (events.length == 0) return;
    pushUndo(true);
    for (event in events)
      data.events.remove(event);
    final nextIndex:Int = Std.int(Math.min(selectedEventIndex, data.events.length - 1));
    selection = [];
    commitEvents();
    selectEvent(nextIndex);
    setStatus(events.length == 1 ? 'Event deleted.' : '${events.length} events deleted.');
  }

  function newModchart():Void
  {
    setData(ModchartData.createEmpty());
    setStatus('New modchart.');
  }

  function openModchart():Void
  {
    FileUtil.browseForFile('Open Modchart', [FileUtil.FILE_FILTER_JSON], function(file:funkin.util.FileUtil.SelectedFileData):Void
    {
      final loaded:Null<ModchartFileData> = ModchartData.parse(file?.bytes?.toString());
      if (loaded == null)
      {
        setStatus('That file is not a valid modchart.');
        return;
      }
      lastSavedName = haxe.io.Path.withoutExtension(file.name);
      setData(loaded);
      setStatus('Opened ${file.name}.');
    });
  }

  function saveModchart():Void
  {
    final bytes:haxe.io.Bytes = haxe.io.Bytes.ofString(ModchartData.serialize(data));
    FileUtil.saveFile('Save Modchart', bytes, [FileUtil.FILE_FILTER_JSON], function(path:String):Void
    {
      setStatus('Saved to $path');
    }, null, '$lastSavedName.json');
  }

  function exitEditor():Void
  {
    pausePlayback();
    FlxG.sound.music?.stop();
    funkin.ui.debug.DebugMenuState.leaveEditor();
  }

  function setStatus(text:String):Void
  {
    if (statusLabel != null) statusLabel.text = text;
  }

  static function formatTime(seconds:Float):String
  {
    final total:Int = Std.int(Math.max(0, seconds));
    final minutes:Int = Std.int(total / 60);
    final secs:Int = total % 60;
    return '$minutes:${secs < 10 ? '0' : ''}$secs';
  }

  static function formatNumber(value:Float, decimals:Int):String
  {
    final factor:Float = Math.pow(10, decimals);
    return Std.string(Math.round(value * factor) / factor);
  }
}
#end
