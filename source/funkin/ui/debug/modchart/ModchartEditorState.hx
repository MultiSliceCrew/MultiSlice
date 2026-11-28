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
import haxe.ui.core.Component;
import haxe.ui.events.MouseEvent;
import haxe.ui.events.UIEvent;
import haxe.ui.focus.FocusManager;

class ModchartEditorState extends UIState
{
  static final PANEL_WIDTH:Int = 440;

  static final DEMO_BPM:Float = 120;

  static final DEMO_LENGTH_BEATS:Int = 256;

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

  var modifierDropDown:DropDown;

  var valueStepper:NumberStepper;

  var easeDropDown:DropDown;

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

    manager = new ModchartManager(data, null, null);
    buildStrumlines(NoteStyleRegistry.instance.fetchDefault(), 1.0);
    loadDemoNotes();
    refreshEventList();
    selectEvent(data.events.length > 0 ? 0 : -1);

    #if FEATURE_TOUCH_CONTROLS
    addBackButton(FlxG.width - 230, FlxG.height - 200, FlxColor.WHITE, exitEditor, 0.5);
    #end

    Cursor.show();
    setStatus('Ready. Load a song or edit with the demo notes.');
  }

  function fitPreviewCamera():Void
  {
    final width:Float = FlxG.width;
    final height:Float = FlxG.height;
    final zoom:Float = (width - PANEL_WIDTH) / width;
    camPreview.zoom = zoom;
    camPreview.scroll.x = -PANEL_WIDTH / zoom - width / 2 + width / (2 * zoom);
    camPreview.scroll.y = 0;
  }

  function buildPanel():Void
  {
    final scroll:ScrollView = new ScrollView();
    scroll.width = PANEL_WIDTH;
    scroll.height = FlxG.height;
    scroll.percentContentWidth = 100;
    scroll.cameras = [camUI];
    scroll.scrollFactor.set();
    add(scroll);
    scroll.x = 0;
    scroll.y = 0;

    final panel:VBox = new VBox();
    panel.percentWidth = 100;
    panel.customStyle.paddingLeft = 8;
    panel.customStyle.paddingRight = 8;
    panel.customStyle.paddingTop = 8;
    panel.customStyle.paddingBottom = 8;
    scroll.addComponent(panel);

    panel.addComponent(makeTitle('Modchart Editor'));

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

    panel.addComponent(makeTitle('Events'));
    eventList = new ListView();
    eventList.percentWidth = 100;
    eventList.height = 180;
    eventList.onChange = function(_:UIEvent):Void
    {
      if (syncing) return;
      selectEvent(eventList.selectedIndex);
    };
    panel.addComponent(eventList);

    final eventButtons:HBox = makeRow();
    eventButtons.addComponent(makeButton('Add', addEvent));
    eventButtons.addComponent(makeButton('Duplicate', duplicateEvent));
    eventButtons.addComponent(makeButton('Delete', deleteEvent));
    eventButtons.addComponent(makeButton('Go To', goToSelectedEvent));
    panel.addComponent(eventButtons);

    panel.addComponent(makeTitle('Selected Event'));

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
    laneDropDown = makeDropDown([
      {id: -1, text: 'All lanes'},
      {id: 0, text: 'Left'},
      {id: 1, text: 'Down'},
      {id: 2, text: 'Up'},
      {id: 3, text: 'Right'}
    ]);
    panel.addComponent(laneDropDown);

    panel.addComponent(makeLabel('Modifier'));
    modifierDropDown = makeDropDown([for (modifier in ModchartData.MODIFIERS) {id: modifier, text: modifier}]);
    panel.addComponent(modifierDropDown);

    modifierHint = makeLabel('');
    modifierHint.percentWidth = 100;
    modifierHint.wordWrap = true;
    panel.addComponent(modifierHint);

    panel.addComponent(makeLabel('Value'));
    valueStepper = makeStepper(0, -100000, 100000, 1, 3);
    panel.addComponent(valueStepper);

    panel.addComponent(makeLabel('Ease'));
    easeDropDown = makeDropDown([for (ease in ModchartEase.NAMES) {id: ease, text: ease}]);
    panel.addComponent(easeDropDown);

    for (control in [beatStepper, durationStepper, valueStepper])
    {
      control.onChange = (_) -> applyFieldsToEvent();
    }
    for (control in [targetDropDown, laneDropDown, modifierDropDown, easeDropDown])
    {
      control.onChange = (_) -> applyFieldsToEvent();
    }

    panel.addComponent(makeTitle('File'));
    final fileButtons:HBox = makeRow();
    fileButtons.addComponent(makeButton('New', newModchart));
    fileButtons.addComponent(makeButton('Open', openModchart));
    fileButtons.addComponent(makeButton('Save', saveModchart));
    fileButtons.addComponent(makeButton('Exit', exitEditor));
    panel.addComponent(fileButtons);

    statusLabel = makeLabel('');
    statusLabel.percentWidth = 100;
    statusLabel.wordWrap = true;
    panel.addComponent(statusLabel);

    panel.addComponent(makeLabel('Space: play/pause. Left/Right: move 1 beat.'));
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

  override public function update(elapsed:Float):Void
  {
    if (playing)
    {
      if (FlxG.sound.music != null && chart != null && FlxG.sound.music.playing)
      {
        songTime = FlxG.sound.music.time;
      }
      else
      {
        songTime += elapsed * 1000;
      }
      if (songTime >= songLength)
      {
        pausePlayback();
        songTime = songLength;
      }
    }

    conductor.update(songTime, false);

    super.update(elapsed);

    autoHitNotes(opponentStrumline);
    autoHitNotes(playerStrumline);

    manager.update(conductor.currentBeatTime);
    if (Preferences.middlescroll && opponentStrumline != null) opponentStrumline.capAlpha(0.6);

    updatePlaybackLabels();
    handleShortcuts();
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
    if (FocusManager.instance.focus != null) return;
    if (FlxG.keys.justPressed.SPACE) togglePlayback();
    if (FlxG.keys.justPressed.LEFT) seekBeats(-1);
    if (FlxG.keys.justPressed.RIGHT) seekBeats(1);
    if (FlxG.keys.justPressed.ESCAPE) exitEditor();
    #if android
    if (FlxG.android.justReleased.BACK) exitEditor();
    #end
  }

  function setData(newData:ModchartFileData):Void
  {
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
    return 'b${formatNumber(event.beat, 2)}  ${event.target}[$lane]  ${event.modifier} = ${formatNumber(event.value, 2)}  (${formatNumber(event.duration, 2)}b ${event.ease})';
  }

  function refreshEventList():Void
  {
    syncing = true;
    eventList.dataSource.clear();
    for (event in data.events) eventList.dataSource.add({text: describeEvent(event)});
    eventList.selectedIndex = selectedEventIndex;
    syncing = false;
  }

  function selectEvent(index:Int):Void
  {
    selectedEventIndex = index;
    final event:Null<ModchartEventData> = getSelectedEvent();
    syncing = true;
    eventList.selectedIndex = index;
    if (event != null)
    {
      beatStepper.pos = event.beat;
      durationStepper.pos = event.duration;
      valueStepper.pos = event.value;
      selectById(targetDropDown, event.target);
      selectById(laneDropDown, event.lane);
      selectById(modifierDropDown, event.modifier);
      selectById(easeDropDown, event.ease);
      modifierHint.text = ModchartData.getModifierDescription(event.modifier);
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
    if (event == null) return;

    event.beat = Math.max(0, stepperValue(beatStepper, event.beat));
    event.duration = Math.max(0, stepperValue(durationStepper, event.duration));
    event.value = stepperValue(valueStepper, event.value);
    if (targetDropDown.selectedItem != null) event.target = targetDropDown.selectedItem.id;
    if (laneDropDown.selectedItem != null) event.lane = laneDropDown.selectedItem.id;
    if (easeDropDown.selectedItem != null) event.ease = easeDropDown.selectedItem.id;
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
    final event:ModchartEventData = ModchartData.createEvent(Math.round(conductor.currentBeatTime * 4) / 4);
    final template:Null<ModchartEventData> = getSelectedEvent();
    if (template != null)
    {
      event.target = template.target;
      event.lane = template.lane;
      event.modifier = template.modifier;
      event.ease = template.ease;
      event.duration = template.duration;
    }
    event.value = ModchartData.getDefaultValue(event.modifier);
    data.events.push(event);
    commitEvents(event);
    selectEvent(data.events.indexOf(event));
    setStatus('Event added at beat ${formatNumber(event.beat, 2)}.');
  }

  function duplicateEvent():Void
  {
    final source:Null<ModchartEventData> = getSelectedEvent();
    if (source == null) return;
    final copy:ModchartEventData = ModchartData.copyEvent(source);
    copy.beat = source.beat + Math.max(1, source.duration);
    data.events.push(copy);
    commitEvents(copy);
    selectEvent(data.events.indexOf(copy));
  }

  function deleteEvent():Void
  {
    final event:Null<ModchartEventData> = getSelectedEvent();
    if (event == null) return;
    data.events.remove(event);
    final nextIndex:Int = Std.int(Math.min(selectedEventIndex, data.events.length - 1));
    commitEvents();
    selectEvent(nextIndex);
    setStatus('Event deleted.');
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
    Transition.switchState(() -> new funkin.ui.debug.DebugMenuState(), {
      assetQuery: Transition.NO_ASSETS,
      transition: None
    });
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
