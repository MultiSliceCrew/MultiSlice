package funkin.ui.debug.music;

#if FEATURE_HAXEUI
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.ui.debug.music.MusicEditorAudio;
import funkin.data.song.SongData.SongMetadata;
import funkin.data.song.SongData.SongOffsets;
import funkin.data.song.SongData.SongTimeChange;
import funkin.data.song.SongRegistry;
import funkin.graphics.FunkinCamera;
import funkin.input.Cursor;
import funkin.play.song.Song;
import funkin.play.song.Song.SongDifficulty;
import funkin.ui.debug.EditorUI;
import funkin.ui.transition.Transition;
import funkin.util.FileUtil;
import funkin.util.TouchUtil;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.Button;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.components.TextField;
import haxe.ui.containers.ListView;
import haxe.ui.containers.VBox;
import haxe.ui.focus.FocusManager;

using StringTools;

class MusicEditorState extends UIState
{
  static final PANEL_WIDTH:Int = 420;

  static final AREA_MARGIN:Int = 12;

  static final HEADER_HEIGHT:Int = 76;

  static final INST_HEIGHT:Int = 150;

  static final VOCAL_HEIGHT:Int = 105;

  static final LANE_GAP:Int = 10;

  static final OVERVIEW_HEIGHT:Int = 56;

  static final MIN_VIEW_LENGTH:Float = 1000;

  static final MAX_VIEW_LENGTH:Float = 60000;

  static final TAP_RESET_SECONDS:Float = 2.0;

  static final CLICK_LOOKAHEAD:Float = 90;

  static final SPECTRUM_WIDTH:Int = 300;

  var camArea:FunkinCamera;

  var camUI:FunkinCamera;

  var areaX:Float = 0;

  var areaWidth:Float = 0;

  var instY:Float = 0;

  var playerY:Float = 0;

  var opponentY:Float = 0;

  var gridBottom:Float = 0;

  var overviewY:Float = 0;

  var song:Null<Song> = null;

  var difficulty:Null<SongDifficulty> = null;

  var metadata:Null<SongMetadata> = null;

  var variation:String = Constants.DEFAULT_VARIATION;

  var instId:String = '';

  var audio:MusicEditorAudio;

  var detected:Null<{bpm:Float, offset:Float, confidence:Float}> = null;

  var songLength:Float = 0;

  var position:Float = 0;

  var playing:Bool = false;

  var viewStart:Float = 0;

  var viewLength:Float = 8000;

  var lastBeat:Int = -1;

  var taps:Array<Float> = [];

  var tappedBpm:Float = 0;

  var draggingOverview:Bool = false;

  var draggingArea:Bool = false;

  var waves:Array<MusicWaveform> = [];

  var overviewWave:MusicWaveform;

  var meterBars:Array<FlxSprite> = [];

  var meterPeaks:Array<FlxSprite> = [];

  var spectrumBars:Array<FlxSprite> = [];

  var spectrumLevels:Array<Float> = [];

  var loopOverlay:FlxSprite;

  var loopCheck:CheckBox;

  var focusCheck:CheckBox;

  var masterVolumeStepper:NumberStepper;

  var waveGainStepper:NumberStepper;

  var laneVolumeSteppers:Array<NumberStepper> = [];

  var lanePanSteppers:Array<NumberStepper> = [];

  var laneMuteChecks:Array<CheckBox> = [];

  var laneSoloChecks:Array<CheckBox> = [];

  var analysisLabels:Array<Label> = [];

  var detectLabel:Label;

  var lines:FlxTypedGroup<FlxSprite>;

  var lineLabels:FlxTypedGroup<FlxText>;

  var previewOverlay:FlxSprite;

  var overviewWindow:FlxSprite;

  var overviewPlayhead:FlxSprite;

  var playhead:FlxSprite;

  var headerText:FlxText;

  var laneTexts:Array<FlxText> = [];

  var songDropDown:DropDown;

  var variationDropDown:DropDown;

  var instDropDown:DropDown;

  var playButton:Button;

  var rateStepper:NumberStepper;

  var metronomeCheck:CheckBox;

  var followCheck:CheckBox;

  var loopPreviewCheck:CheckBox;

  var timeChangeList:ListView;

  var changeTimeStepper:NumberStepper;

  var changeBpmStepper:NumberStepper;

  var changeNumStepper:NumberStepper;

  var changeDenStepper:NumberStepper;

  var tapLabel:Label;

  var instOffsetStepper:NumberStepper;

  var playerOffsetStepper:NumberStepper;

  var opponentOffsetStepper:NumberStepper;

  var previewStartStepper:NumberStepper;

  var previewEndStepper:NumberStepper;

  var songNameField:TextField;

  var artistField:TextField;

  var loopedCheck:CheckBox;

  var statusLabel:Label;

  var syncing:Bool = false;

  var selectedChange:Int = -1;

  public static function queryAssets(type:funkin.assets.Assets.AssetType):Array<funkin.assets.Paths.AssetPath>
  {
    return switch (type)
    {
      default: [];
    };
  }

  override public function create():Void
  {
    FlxG.sound.music?.stop();
    audio = new MusicEditorAudio();

    areaX = PANEL_WIDTH + AREA_MARGIN;
    areaWidth = FlxG.width - PANEL_WIDTH - AREA_MARGIN * 2;
    instY = HEADER_HEIGHT;
    playerY = instY + INST_HEIGHT + LANE_GAP;
    opponentY = playerY + VOCAL_HEIGHT + LANE_GAP;
    gridBottom = opponentY + VOCAL_HEIGHT;
    overviewY = gridBottom + 34;

    camArea = new FunkinCamera('musicArea');
    camArea.bgColor = 0xFF14141C;
    camUI = new FunkinCamera('musicUI');
    camUI.bgColor.alpha = 0;
    FlxG.cameras.reset(camArea);
    FlxG.cameras.add(camUI, false);
    FlxG.cameras.setDefaultDrawTarget(camArea, true);

    super.create();
    root.cameras = [camUI];

    buildArea();
    buildPanel();

    #if FEATURE_TOUCH_CONTROLS
    addBackButton(FlxG.width - 230, FlxG.height - 160, FlxColor.WHITE, exitEditor, 0.5);
    #end

    Cursor.show();
    loadSelectedSong();
  }

  function buildArea():Void
  {
    addLaneBackground(instY, INST_HEIGHT, 'Instrumental');
    addLaneBackground(playerY, VOCAL_HEIGHT, 'Player Vocals');
    addLaneBackground(opponentY, VOCAL_HEIGHT, 'Opponent Vocals');
    addLaneBackground(overviewY, OVERVIEW_HEIGHT, 'Overview');

    final lanes:Array<MusicLane> = audio.lanes;
    final laneY:Array<Float> = [instY, playerY, opponentY];
    final laneHeight:Array<Float> = [INST_HEIGHT, VOCAL_HEIGHT, VOCAL_HEIGHT];
    for (i in 0...lanes.length)
    {
      final wave:MusicWaveform = new MusicWaveform(areaX, laneY[i] + 18, Std.int(areaWidth - 16), Std.int(laneHeight[i] - 22), lanes[i].color);
      waves.push(wave);
      add(wave);
      final meterBack:FlxSprite = makeRect(0xFF101018);
      placeRect(meterBack, areaX + areaWidth - 12, laneY[i] + 4, 8, laneHeight[i] - 8);
      add(meterBack);
      final bar:FlxSprite = makeRect(0xFF5CE07A);
      meterBars.push(bar);
      add(bar);
      final peak:FlxSprite = makeRect(0xFFFFFFFF);
      meterPeaks.push(peak);
      add(peak);
    }
    overviewWave = new MusicWaveform(areaX, overviewY + 4, Std.int(areaWidth), OVERVIEW_HEIGHT - 8, 0xFF9090B0);
    add(overviewWave);

    for (i in 0...32)
    {
      final bar:FlxSprite = makeRect(0xFF56CCF2);
      spectrumBars.push(bar);
      spectrumLevels.push(0);
      add(bar);
    }

    previewOverlay = makeRect(0x3300FF88);
    add(previewOverlay);
    loopOverlay = makeRect(0x30FFC040);
    add(loopOverlay);

    lines = new FlxTypedGroup<FlxSprite>();
    add(lines);
    lineLabels = new FlxTypedGroup<FlxText>();
    add(lineLabels);

    overviewWindow = makeRect(0x40FFFFFF);
    add(overviewWindow);

    playhead = makeRect(0xFFFF4060);
    add(playhead);
    overviewPlayhead = makeRect(0xFFFF4060);
    add(overviewPlayhead);

    headerText = new FlxText(areaX, 10, areaWidth - SPECTRUM_WIDTH - 12, '', 16);
    headerText.setBorderStyle(OUTLINE, FlxColor.BLACK, 1);
    add(headerText);

    final hint:FlxText = new FlxText(areaX, overviewY + OVERVIEW_HEIGHT + 10, areaWidth,
      'Space play/pause | Click or drag to seek | Wheel scroll | Ctrl+Wheel zoom | Left/Right beat (Shift measure) | [ ] loop in/out | L loop | T tap BPM | M metronome | F focus vocals | 1 2 3 solo | Ctrl+S save',
      12);
    hint.color = 0xFFA0A0B8;
    add(hint);
  }

  function addLaneBackground(y:Float, height:Float, title:String):Void
  {
    final background:FlxSprite = makeRect(0xFF1E1E2A);
    placeRect(background, areaX, y, areaWidth, height);
    add(background);
    final label:FlxText = new FlxText(areaX + 6, y + 4, 0, title, 12);
    label.color = 0xFFB8B8D0;
    laneTexts.push(label);
    add(label);
  }

  function makeRect(color:FlxColor):FlxSprite
  {
    final sprite:FlxSprite = new FlxSprite();
    sprite.makeGraphic(1, 1, FlxColor.WHITE);
    sprite.origin.set(0, 0);
    sprite.color = color.rgb;
    sprite.alpha = color.alphaFloat;
    return sprite;
  }

  function placeRect(sprite:FlxSprite, x:Float, y:Float, width:Float, height:Float):Void
  {
    sprite.setPosition(x, y);
    sprite.scale.set(Math.max(0, width), Math.max(0, height));
    sprite.updateHitbox();
  }

  function buildPanel():Void
  {
    final built = EditorUI.panel(PANEL_WIDTH, FlxG.height);
    built.scroll.cameras = [camUI];
    add(built.scroll);
    final panel:VBox = built.content;

    panel.addComponent(EditorUI.title('Music Editor'));

    panel.addComponent(EditorUI.label('Song'));
    songDropDown = EditorUI.dropDown(EditorUI.sorted(SongRegistry.instance.listEntryIds()), true);
    EditorUI.select(songDropDown, PlayStatePlaylistHelper.lastSongId() ?? 'bopeebo');
    songDropDown.onChange = _ ->
    {
      if (syncing) return;
      populateVariations();
      loadSelectedSong();
    };
    panel.addComponent(songDropDown);

    variationDropDown = EditorUI.dropDown([Constants.DEFAULT_VARIATION]);
    variationDropDown.onChange = _ ->
    {
      if (!syncing) loadSelectedSong();
    };
    panel.addComponent(EditorUI.labeled('Variation', variationDropDown, 90));

    instDropDown = EditorUI.dropDown(['']);
    instDropDown.onChange = _ ->
    {
      if (!syncing) reloadAudio();
    };
    panel.addComponent(EditorUI.labeled('Instrumental', instDropDown, 90));

    panel.addComponent(EditorUI.title('Playback'));
    final transport = EditorUI.row();
    playButton = EditorUI.button('Play', togglePlayback);
    transport.addComponent(playButton);
    transport.addComponent(EditorUI.button('Stop', stopPlayback));
    transport.addComponent(EditorUI.button('Start', () -> seek(0)));
    transport.addComponent(EditorUI.button('Preview', playPreview));
    panel.addComponent(transport);

    rateStepper = EditorUI.stepper(1, 0.25, 3, 0.05, 2);
    rateStepper.onChange = _ -> applyRate();
    panel.addComponent(EditorUI.labeled('Speed', rateStepper));
    masterVolumeStepper = EditorUI.stepper(1, 0, 2, 0.05, 2);
    masterVolumeStepper.onChange = _ -> applyVolumes();
    panel.addComponent(EditorUI.labeled('Master volume', masterVolumeStepper));

    final toggles2 = EditorUI.row();
    metronomeCheck = EditorUI.check('Metronome', false);
    followCheck = EditorUI.check('Follow playhead', true);
    loopPreviewCheck = EditorUI.check('Loop preview', false);
    toggles2.addComponent(metronomeCheck);
    toggles2.addComponent(followCheck);
    toggles2.addComponent(loopPreviewCheck);
    panel.addComponent(toggles2);
    final toggles3 = EditorUI.row();
    focusCheck = EditorUI.check('Focus vocals', false, selected -> audio.focusVocals = selected);
    loopCheck = EditorUI.check('Loop region', false, selected -> audio.loopEnabled = selected);
    toggles3.addComponent(focusCheck);
    toggles3.addComponent(loopCheck);
    panel.addComponent(toggles3);
    final loopRow = EditorUI.row();
    loopRow.addComponent(EditorUI.button('Loop In', () -> setLoopEdge(true)));
    loopRow.addComponent(EditorUI.button('Loop Out', () -> setLoopEdge(false)));
    loopRow.addComponent(EditorUI.button('Loop Bar', loopCurrentBar));
    loopRow.addComponent(EditorUI.button('Clear', clearLoop));
    panel.addComponent(loopRow);

    panel.addComponent(EditorUI.title('Mixer'));
    for (i in 0...audio.lanes.length)
    {
      final lane:MusicLane = audio.lanes[i];
      panel.addComponent(EditorUI.label(lane.name));
      final volume:NumberStepper = EditorUI.stepper(1, 0, 2, 0.05, 2);
      volume.onChange = _ -> applyVolumes();
      laneVolumeSteppers.push(volume);
      final pan:NumberStepper = EditorUI.stepper(0, -1, 1, 0.1, 1);
      pan.onChange = _ -> applyVolumes();
      lanePanSteppers.push(pan);
      final mixRow = EditorUI.row();
      mixRow.addComponent(EditorUI.label('Vol', 30));
      mixRow.addComponent(volume);
      mixRow.addComponent(EditorUI.label('Pan', 30));
      mixRow.addComponent(pan);
      panel.addComponent(mixRow);
      final checks = EditorUI.row();
      final mute:CheckBox = EditorUI.check('Mute', false, _ -> applyVolumes());
      final solo:CheckBox = EditorUI.check('Solo', false, _ -> applyVolumes());
      laneMuteChecks.push(mute);
      laneSoloChecks.push(solo);
      checks.addComponent(mute);
      checks.addComponent(solo);
      panel.addComponent(checks);
    }
    waveGainStepper = EditorUI.stepper(1, 0.25, 8, 0.25, 2);
    panel.addComponent(EditorUI.labeled('Waveform zoom', waveGainStepper));

    final zoomRow = EditorUI.row();
    zoomRow.addComponent(EditorUI.button('Zoom In', () -> zoomView(0.75)));
    zoomRow.addComponent(EditorUI.button('Zoom Out', () -> zoomView(1 / 0.75)));
    zoomRow.addComponent(EditorUI.button('Whole Song', () ->
    {
      viewStart = 0;
      viewLength = Math.max(MIN_VIEW_LENGTH, songLength);
    }));
    panel.addComponent(zoomRow);

    panel.addComponent(EditorUI.title('BPM / Time Changes'));
    timeChangeList = new ListView();
    timeChangeList.percentWidth = 100;
    timeChangeList.height = 120;
    timeChangeList.onChange = _ ->
    {
      if (syncing) return;
      final index:Int = timeChangeList.selectedIndex;
      if (index == selectedChange) return;
      haxe.ui.Toolkit.callLater(() -> selectTimeChange(index, true));
    };
    panel.addComponent(timeChangeList);

    changeTimeStepper = EditorUI.stepper(0, 0, 3600000, 10, 1);
    panel.addComponent(EditorUI.labeled('Time (ms)', changeTimeStepper));
    changeBpmStepper = EditorUI.stepper(100, 1, 999, 0.5, 3);
    panel.addComponent(EditorUI.labeled('BPM', changeBpmStepper));
    final signature = EditorUI.row();
    changeNumStepper = EditorUI.stepper(4, 1, 32, 1, 0);
    changeDenStepper = EditorUI.stepper(4, 1, 32, 1, 0);
    signature.addComponent(EditorUI.label('Signature', 120));
    signature.addComponent(changeNumStepper);
    signature.addComponent(EditorUI.label('/'));
    signature.addComponent(changeDenStepper);
    panel.addComponent(signature);
    for (stepper in [changeTimeStepper, changeBpmStepper, changeNumStepper, changeDenStepper])
    {
      stepper.onChange = _ ->
      {
        if (!syncing) applyTimeChangeFields();
      };
    }

    final changeButtons = EditorUI.row();
    changeButtons.addComponent(EditorUI.button('Add at Playhead', addTimeChange));
    changeButtons.addComponent(EditorUI.button('Snap to Playhead', snapTimeChange));
    changeButtons.addComponent(EditorUI.button('Delete', deleteTimeChange));
    panel.addComponent(changeButtons);

    final tapRow = EditorUI.row();
    tapRow.addComponent(EditorUI.button('Tap (T)', tapBpm));
    tapRow.addComponent(EditorUI.button('Use Tapped', useTappedBpm));
    tapRow.addComponent(EditorUI.button('Double', () -> scaleBpm(2)));
    tapRow.addComponent(EditorUI.button('Half', () -> scaleBpm(0.5)));
    panel.addComponent(tapRow);
    tapLabel = EditorUI.label('Tap along with the beat.');
    panel.addComponent(tapLabel);
    final detectRow = EditorUI.row();
    detectRow.addComponent(EditorUI.button('Detect BPM', detectTempo));
    detectRow.addComponent(EditorUI.button('Use Detected', useDetectedBpm));
    detectRow.addComponent(EditorUI.button('Align First Beat', alignFirstBeat));
    panel.addComponent(detectRow);
    detectLabel = EditorUI.wrapLabel('Detect reads the instrumental and guesses its tempo and first beat.');
    panel.addComponent(detectLabel);

    panel.addComponent(EditorUI.title('Offsets (ms)'));
    instOffsetStepper = EditorUI.stepper(0, -10000, 10000, 1, 1);
    panel.addComponent(EditorUI.labeled('Instrumental', instOffsetStepper));
    playerOffsetStepper = EditorUI.stepper(0, -10000, 10000, 1, 1);
    panel.addComponent(EditorUI.labeled('Player vocals', playerOffsetStepper));
    opponentOffsetStepper = EditorUI.stepper(0, -10000, 10000, 1, 1);
    panel.addComponent(EditorUI.labeled('Opponent vocals', opponentOffsetStepper));
    for (stepper in [instOffsetStepper, playerOffsetStepper, opponentOffsetStepper])
    {
      stepper.onChange = _ ->
      {
        if (!syncing) applyOffsets();
      };
    }

    panel.addComponent(EditorUI.title('Freeplay Preview (seconds)'));
    previewStartStepper = EditorUI.stepper(0, 0, 3600, 0.1, 2);
    panel.addComponent(EditorUI.labeled('Start', previewStartStepper));
    previewEndStepper = EditorUI.stepper(0, 0, 3600, 0.1, 2);
    panel.addComponent(EditorUI.labeled('End', previewEndStepper));
    for (stepper in [previewStartStepper, previewEndStepper])
    {
      stepper.onChange = _ ->
      {
        if (!syncing) applyPreview();
      };
    }
    final previewButtons = EditorUI.row();
    previewButtons.addComponent(EditorUI.button('Start = Playhead', () -> setPreviewEdge(true)));
    previewButtons.addComponent(EditorUI.button('End = Playhead', () -> setPreviewEdge(false)));
    panel.addComponent(previewButtons);

    panel.addComponent(EditorUI.title('Audio Analysis'));
    for (lane in audio.lanes)
    {
      final label:Label = EditorUI.wrapLabel('${lane.name}: not loaded');
      analysisLabels.push(label);
      panel.addComponent(label);
    }

    panel.addComponent(EditorUI.title('Song Info'));
    songNameField = EditorUI.textField('');
    songNameField.onChange = _ ->
    {
      if (!syncing && metadata != null) metadata.songName = songNameField.text ?? '';
    };
    panel.addComponent(EditorUI.labeled('Name', songNameField, 90));
    artistField = EditorUI.textField('');
    artistField.onChange = _ ->
    {
      if (!syncing && metadata != null) metadata.artist = artistField.text ?? '';
    };
    panel.addComponent(EditorUI.labeled('Artist', artistField, 90));
    loopedCheck = EditorUI.check('Looped song', false, selected ->
    {
      if (!syncing && metadata != null) metadata.looped = selected;
    });
    panel.addComponent(loopedCheck);

    panel.addComponent(EditorUI.title('File'));
    final files = EditorUI.row();
    files.addComponent(EditorUI.button('Save Metadata', saveMetadata));
    files.addComponent(EditorUI.button('Open Metadata', openMetadata));
    files.addComponent(EditorUI.button('Revert', loadSelectedSong));
    files.addComponent(EditorUI.button('Exit', exitEditor));
    panel.addComponent(files);

    statusLabel = EditorUI.wrapLabel('');
    panel.addComponent(statusLabel);

    populateVariations();
  }

  function populateVariations():Void
  {
    syncing = true;
    final selected:Null<Song> = SongRegistry.instance.fetchEntry(EditorUI.selectedId(songDropDown, ''));
    final ids:Array<String> = selected == null ? [] : selected.variations.copy();
    if (ids.length == 0) ids.push(Constants.DEFAULT_VARIATION);
    EditorUI.setItems(variationDropDown, ids, Constants.DEFAULT_VARIATION);
    syncing = false;
  }

  function loadSelectedSong():Void
  {
    final songId:String = EditorUI.selectedId(songDropDown, '');
    final selected:Null<Song> = SongRegistry.instance.fetchEntry(songId);
    if (selected == null)
    {
      setStatus('Song "$songId" could not be loaded.');
      return;
    }
    song = selected;
    variation = EditorUI.selectedId(variationDropDown, Constants.DEFAULT_VARIATION);
    final parsed:Null<SongMetadata> = SongRegistry.instance.parseEntryMetadata(songId, variation);
    if (parsed == null)
    {
      setStatus('No metadata found for $songId ($variation).');
      return;
    }
    setMetadata(parsed);
    setStatus('Loaded $songId ($variation).');
  }

  function setMetadata(value:SongMetadata):Void
  {
    metadata = value;
    if (value.offsets == null) value.offsets = new SongOffsets();
    sortTimeChanges();

    final currentSong:Null<Song> = song;
    difficulty = null;
    if (currentSong != null)
    {
      final difficulties:Array<String> = currentSong.listDifficulties(variation, null, true, true);
      difficulty = currentSong.getDifficulty(difficulties.length > 0 ? difficulties[0] : null, variation);
    }

    syncing = true;
    final instruments:Array<String> = [''];
    final characters = value.playData.characters;
    if (characters != null)
    {
      if ((characters.instrumental ?? '') != '' && !instruments.contains(characters.instrumental)) instruments.push(characters.instrumental);
      for (alt in characters.altInstrumentals ?? []) if (!instruments.contains(alt)) instruments.push(alt);
    }
    EditorUI.setItems(instDropDown, instruments, '');
    syncing = false;

    refreshFields();
    reloadAudio();
  }

  function reloadAudio():Void
  {
    stopAudio();
    instId = EditorUI.selectedId(instDropDown, '');

    final currentSong:Null<Song> = song;
    if (currentSong == null) return;
    if (!audio.available) setStatus('miniaudio is not available on this build, so the editor cannot play audio.');
    final suffixVariation:String = variation != Constants.DEFAULT_VARIATION ? '-$variation' : '';
    final suffix:String = instId != '' ? '-$instId' : suffixVariation;
    var path = difficulty != null ? difficulty.getInstPath(instId) : funkin.assets.Paths.inst(currentSong.id, suffix, false);
    if (!path.exists()) path = funkin.assets.Paths.inst(currentSong.id, suffix, false);
    if (!path.exists() || audio.load(audio.inst, [path.toString()]) == 0) setStatus('Instrumental not found: ${path.toString()}');

    final currentDifficulty:Null<SongDifficulty> = difficulty;
    var players:Array<String> = [];
    var opponents:Array<String> = [];
    if (currentDifficulty != null)
    {
      try
      {
        players = [for (voice in currentDifficulty.buildPlayerVoiceList()) if (voice.exists()) voice.toString()];
        opponents = [for (voice in currentDifficulty.buildOpponentVoiceList()) if (voice.exists()) voice.toString()];
      }
      catch (e:Dynamic) {}
    }
    audio.load(audio.player, players);
    audio.load(audio.opponent, opponents);

    songLength = audio.length;
    position = 0;
    lastBeat = -1;
    viewStart = 0;
    viewLength = Math.min(8000, Math.max(MIN_VIEW_LENGTH, songLength));
    detected = null;

    applyOffsets();
    applyRate();
    applyVolumes();
    rebuildWaveforms();
    refreshPreviewFields();
    refreshAnalysis();
  }

  function rebuildWaveforms():Void
  {
    for (i in 0...audio.lanes.length)
    {
      final lane:MusicLane = audio.lanes[i];
      waves[i].setData(lane.lows, lane.highs, lane.length);
      laneTexts[i].text = lane.loaded ? (lane.files > 1 ? '${lane.name} (${lane.files} files)' : lane.name) : '${lane.name} (none)';
    }
    overviewWave.setData(audio.inst.lows, audio.inst.highs, audio.inst.length);
  }

  function refreshAnalysis():Void
  {
    for (i in 0...audio.lanes.length)
    {
      final lane:MusicLane = audio.lanes[i];
      analysisLabels[i].text = lane.loaded ? '${lane.name}: ${lane.stats}' : '${lane.name}: not loaded';
    }
  }

  function stopAudio():Void
  {
    audio.pause();
    playing = false;
    position = audio.position;
    updatePlayButton();
  }

  function destroyAudio():Void
  {
    audio.destroy();
  }

  function togglePlayback():Void
  {
    if (playing) stopAudio();
    else startPlayback();
  }

  function startPlayback():Void
  {
    if (!audio.inst.loaded) return;
    if (position >= songLength - 5) position = 0;
    audio.play(position);
    playing = audio.playing;
    lastBeat = Math.floor(beatAt(songPositionOf(position)) - 0.001);
    updatePlayButton();
  }

  function stopPlayback():Void
  {
    stopAudio();
    seek(0);
  }

  function playPreview():Void
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null) return;
    seek(meta.playData.previewStart * songLength);
    loopPreviewCheck.selected = true;
    startPlayback();
  }

  function seek(time:Float):Void
  {
    position = Math.max(0, Math.min(songLength, time));
    audio.seek(position);
    lastBeat = Math.floor(beatAt(songPositionOf(position)) - 0.001);
    keepPlayheadVisible(true);
  }

  function updatePlayButton():Void
  {
    if (playButton != null) playButton.text = playing ? 'Pause' : 'Play';
  }

  function applyRate():Void
  {
    audio.rate = EditorUI.stepperValue(rateStepper, 1);
  }

  function applyVolumes():Void
  {
    if (masterVolumeStepper == null) return;
    audio.masterVolume = EditorUI.stepperValue(masterVolumeStepper, 1);
    for (i in 0...audio.lanes.length)
    {
      final lane:MusicLane = audio.lanes[i];
      lane.volume = EditorUI.stepperValue(laneVolumeSteppers[i], 1);
      lane.pan = EditorUI.stepperValue(lanePanSteppers[i], 0);
      lane.muted = laneMuteChecks[i].selected;
      lane.solo = laneSoloChecks[i].selected;
    }
  }

  function toggleSolo(index:Int):Void
  {
    if (index >= laneSoloChecks.length) return;
    laneSoloChecks[index].selected = !laneSoloChecks[index].selected;
    applyVolumes();
  }

  function setLoopEdge(isStart:Bool):Void
  {
    if (isStart) audio.loopStart = position;
    else
      audio.loopEnd = position;
    if (audio.loopEnd >= 0 && audio.loopStart >= 0 && audio.loopEnd < audio.loopStart)
    {
      final swap:Float = audio.loopStart;
      audio.loopStart = audio.loopEnd;
      audio.loopEnd = swap;
    }
    if (audio.loopStart >= 0 && audio.loopEnd > audio.loopStart + 50)
    {
      loopCheck.selected = true;
      audio.loopEnabled = true;
    }
  }

  function loopCurrentBar():Void
  {
    final songTime:Float = songPositionOf(position);
    final change:SongTimeChange = timeChangeAt(songTime);
    final barLength:Float = 60000 / change.bpm * change.timeSignatureNum;
    final bar:Float = Math.floor((songTime - change.timeStamp) / barLength);
    audio.loopStart = audioTimeOf(change.timeStamp + bar * barLength);
    audio.loopEnd = audio.loopStart + barLength;
    loopCheck.selected = true;
    audio.loopEnabled = true;
    if (playing) seek(audio.loopStart);
  }

  function clearLoop():Void
  {
    audio.loopStart = -1;
    audio.loopEnd = -1;
    audio.loopEnabled = false;
    loopCheck.selected = false;
  }

  function detectTempo():Void
  {
    if (!audio.inst.loaded)
    {
      detectLabel.text = 'Load an instrumental first.';
      return;
    }
    detected = audio.detectTempo();
    final result = detected;
    if (result == null)
    {
      detectLabel.text = 'Could not find a steady beat in this instrumental.';
      return;
    }
    detectLabel.text = 'Detected ${EditorUI.formatNumber(result.bpm, 2)} BPM (${Math.round(result.confidence * 100)}% sure), first beat at ${Math.round(result.offset)} ms. Use Double or Half if it is twice or half the real tempo.';
  }

  function useDetectedBpm():Void
  {
    final result = detected;
    final meta:Null<SongMetadata> = metadata;
    if (result == null || meta == null) return;
    final change:SongTimeChange = timeChangeAt(songPositionOf(position));
    change.bpm = result.bpm;
    sortTimeChanges();
    refreshTimeChangeList(selectedChange < 0 ? 0 : selectedChange);
    setStatus('BPM set to ${EditorUI.formatNumber(result.bpm, 2)}.');
  }

  function alignFirstBeat():Void
  {
    final result = detected;
    if (result == null) return;
    final change:SongTimeChange = timeChangeAt(0);
    final beatLength:Float = 60000 / change.bpm;
    var offset:Float = -(result.offset % beatLength);
    if (offset < -beatLength / 2) offset += beatLength;
    syncing = true;
    instOffsetStepper.pos = Math.round(offset);
    syncing = false;
    applyOffsets();
    setStatus('Instrumental offset set to ${Math.round(offset)} ms so the beats line up.');
  }

  function applyOffsets():Void
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null) return;
    final offsets:SongOffsets = meta.offsets ?? new SongOffsets();
    meta.offsets = offsets;
    offsets.setInstrumentalOffset(EditorUI.stepperValue(instOffsetStepper, 0), instId);
    final characters = meta.playData.characters;
    final playerId:String = characters?.player ?? 'bf';
    final opponentId:String = characters?.opponent ?? 'dad';
    offsets.setVocalOffset(playerId, EditorUI.stepperValue(playerOffsetStepper, 0));
    offsets.setVocalOffset(opponentId, EditorUI.stepperValue(opponentOffsetStepper, 0));
    audio.player.offset = offsets.getVocalOffset(playerId, instId);
    audio.opponent.offset = offsets.getVocalOffset(opponentId, instId);
    waves[1].timeOffset = audio.player.offset;
    waves[2].timeOffset = audio.opponent.offset;
    if (playing) audio.play(audio.position);
  }

  function applyPreview():Void
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null || songLength <= 0) return;
    final start:Float = EditorUI.stepperValue(previewStartStepper, 0) * 1000;
    final end:Float = EditorUI.stepperValue(previewEndStepper, 0) * 1000;
    meta.playData.previewStart = Math.max(0, Math.min(1, start / songLength));
    meta.playData.previewEnd = Math.max(meta.playData.previewStart, Math.min(1, end / songLength));
  }

  function setPreviewEdge(isStart:Bool):Void
  {
    syncing = true;
    if (isStart) previewStartStepper.pos = Math.round(position / 10) / 100;
    else
      previewEndStepper.pos = Math.round(position / 10) / 100;
    syncing = false;
    applyPreview();
    refreshPreviewFields();
  }

  function refreshPreviewFields():Void
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null) return;
    syncing = true;
    previewStartStepper.pos = Math.round(meta.playData.previewStart * songLength / 10) / 100;
    previewEndStepper.pos = Math.round(meta.playData.previewEnd * songLength / 10) / 100;
    syncing = false;
  }

  function refreshFields():Void
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null) return;
    syncing = true;
    final offsets:SongOffsets = meta.offsets ?? new SongOffsets();
    final characters = meta.playData.characters;
    instOffsetStepper.pos = offsets.getInstrumentalOffset(EditorUI.selectedId(instDropDown, ''));
    playerOffsetStepper.pos = offsets.getVocalOffset(characters?.player ?? 'bf');
    opponentOffsetStepper.pos = offsets.getVocalOffset(characters?.opponent ?? 'dad');
    songNameField.text = meta.songName;
    artistField.text = meta.artist;
    loopedCheck.selected = meta.looped;
    syncing = false;
    refreshTimeChangeList(selectedChange < 0 ? 0 : selectedChange);
    refreshPreviewFields();
  }

  function sortTimeChanges():Void
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null) return;
    if (meta.timeChanges.length == 0) meta.timeChanges.push(new SongTimeChange(0, 100));
    meta.timeChanges.sort((a, b) -> a.timeStamp < b.timeStamp ? -1 : (a.timeStamp > b.timeStamp ? 1 : 0));
    var beats:Float = 0;
    for (i in 0...meta.timeChanges.length)
    {
      final change:SongTimeChange = meta.timeChanges[i];
      if (i > 0)
      {
        final previous:SongTimeChange = meta.timeChanges[i - 1];
        beats += (change.timeStamp - previous.timeStamp) / (60000 / previous.bpm);
      }
      change.beatTime = Math.round(beats * 1000) / 1000;
    }
  }

  function refreshTimeChangeList(select:Int):Void
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null) return;
    syncing = true;
    timeChangeList.dataSource.clear();
    for (i in 0...meta.timeChanges.length)
    {
      final change:SongTimeChange = meta.timeChanges[i];
      timeChangeList.dataSource.add({
        text: '#$i  ${EditorUI.formatTime(change.timeStamp)}  ${EditorUI.formatNumber(change.bpm, 3)} BPM  ${change.timeSignatureNum}/${change.timeSignatureDen}'
      });
    }
    syncing = false;
    selectTimeChange(Std.int(Math.min(select, meta.timeChanges.length - 1)));
  }

  function selectTimeChange(index:Int, fromList:Bool = false):Void
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null || index < 0 || index >= meta.timeChanges.length) return;
    selectedChange = index;
    final change:SongTimeChange = meta.timeChanges[index];
    syncing = true;
    if (!fromList && timeChangeList.selectedIndex != index) timeChangeList.selectedIndex = index;
    changeTimeStepper.pos = change.timeStamp;
    changeBpmStepper.pos = change.bpm;
    changeNumStepper.pos = change.timeSignatureNum;
    changeDenStepper.pos = change.timeSignatureDen;
    changeTimeStepper.disabled = index == 0;
    syncing = false;
  }

  function applyTimeChangeFields():Void
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null || selectedChange < 0 || selectedChange >= meta.timeChanges.length) return;
    final change:SongTimeChange = meta.timeChanges[selectedChange];
    change.timeStamp = selectedChange == 0 ? 0 : EditorUI.stepperValue(changeTimeStepper, change.timeStamp);
    change.bpm = Math.max(1, EditorUI.stepperValue(changeBpmStepper, change.bpm));
    change.timeSignatureNum = Std.int(Math.max(1, EditorUI.stepperValue(changeNumStepper, 4)));
    change.timeSignatureDen = Std.int(Math.max(1, EditorUI.stepperValue(changeDenStepper, 4)));
    sortTimeChanges();
    refreshTimeChangeList(meta.timeChanges.indexOf(change));
  }

  function addTimeChange():Void
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null) return;
    final time:Float = Math.round(songPositionOf(position));
    for (change in meta.timeChanges)
    {
      if (Math.abs(change.timeStamp - time) < 1)
      {
        setStatus('There is already a time change at that position.');
        return;
      }
    }
    final current:SongTimeChange = timeChangeAt(time);
    final created:SongTimeChange = new SongTimeChange(time, current.bpm, current.timeSignatureNum, current.timeSignatureDen);
    meta.timeChanges.push(created);
    sortTimeChanges();
    refreshTimeChangeList(meta.timeChanges.indexOf(created));
    setStatus('Added a time change at ${EditorUI.formatTime(time)}.');
  }

  function snapTimeChange():Void
  {
    if (selectedChange <= 0)
    {
      setStatus('The first time change always starts at 0.');
      return;
    }
    syncing = true;
    changeTimeStepper.pos = Math.round(songPositionOf(position));
    syncing = false;
    applyTimeChangeFields();
  }

  function deleteTimeChange():Void
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null) return;
    if (selectedChange <= 0 || selectedChange >= meta.timeChanges.length)
    {
      setStatus('The first time change can not be deleted.');
      return;
    }
    meta.timeChanges.splice(selectedChange, 1);
    sortTimeChanges();
    refreshTimeChangeList(selectedChange - 1);
  }

  function tapBpm():Void
  {
    final now:Float = haxe.Timer.stamp();
    if (taps.length > 0 && now - taps[taps.length - 1] > TAP_RESET_SECONDS) taps = [];
    taps.push(now);
    if (taps.length > 16) taps.shift();
    if (taps.length < 4)
    {
      tapLabel.text = 'Keep tapping... (${taps.length})';
      return;
    }
    final average:Float = (taps[taps.length - 1] - taps[0]) / (taps.length - 1);
    tappedBpm = average <= 0 ? 0 : 60 / average;
    tapLabel.text = 'Tapped: ${EditorUI.formatNumber(tappedBpm, 2)} BPM (${taps.length} taps)';
  }

  function useTappedBpm():Void
  {
    if (tappedBpm <= 0)
    {
      setStatus('Tap at least 4 times first.');
      return;
    }
    syncing = true;
    changeBpmStepper.pos = Math.round(tappedBpm * 100) / 100;
    syncing = false;
    applyTimeChangeFields();
  }

  function scaleBpm(factor:Float):Void
  {
    syncing = true;
    changeBpmStepper.pos = EditorUI.stepperValue(changeBpmStepper, 100) * factor;
    syncing = false;
    applyTimeChangeFields();
  }

  function timeChangeAt(songTime:Float):SongTimeChange
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null || meta.timeChanges.length == 0) return new SongTimeChange(0, 100);
    var result:SongTimeChange = meta.timeChanges[0];
    for (change in meta.timeChanges)
    {
      if (change.timeStamp <= songTime) result = change;
    }
    return result;
  }

  function beatAt(songTime:Float):Float
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null || meta.timeChanges.length == 0) return songTime / 600;
    final change:SongTimeChange = timeChangeAt(songTime);
    return change.beatTime + (songTime - change.timeStamp) / (60000 / change.bpm);
  }

  function instOffset():Float
  {
    return EditorUI.stepperValue(instOffsetStepper, 0);
  }

  function songPositionOf(audioTime:Float):Float
  {
    return audioTime + instOffset();
  }

  function audioTimeOf(songTime:Float):Float
  {
    return songTime - instOffset();
  }

  function timeToX(audioTime:Float):Float
  {
    return areaX + (audioTime - viewStart) / viewLength * areaWidth;
  }

  function zoomView(factor:Float):Void
  {
    final center:Float = position;
    viewLength = Math.max(MIN_VIEW_LENGTH, Math.min(MAX_VIEW_LENGTH, viewLength * factor));
    viewStart = Math.max(0, center - viewLength * 0.3);
  }

  function keepPlayheadVisible(force:Bool):Void
  {
    if (!force && !followCheck.selected) return;
    if (position < viewStart || position > viewStart + viewLength * 0.85)
    {
      viewStart = Math.max(0, position - viewLength * 0.15);
    }
  }

  function stepBeats(amount:Int):Void
  {
    final songTime:Float = songPositionOf(position);
    final change:SongTimeChange = timeChangeAt(songTime);
    final beatLength:Float = 60000 / change.bpm;
    final beat:Float = (songTime - change.timeStamp) / beatLength;
    final target:Float = amount > 0 ? Math.floor(beat + 0.001) + amount : Math.ceil(beat - 0.001) + amount;
    seek(audioTimeOf(change.timeStamp + target * beatLength));
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    updateAudio();
    handleInput();
    drawTimeline();
    updateHeader();
  }

  function updateAudio():Void
  {
    final ended:Bool = audio.update(FlxG.elapsed);
    if (ended)
    {
      playing = false;
      position = songLength;
      updatePlayButton();
    }
    if (!playing) return;
    position = audio.position;

    final meta:Null<SongMetadata> = metadata;
    if (loopPreviewCheck.selected && meta != null && songLength > 0)
    {
      final start:Float = meta.playData.previewStart * songLength;
      final end:Float = meta.playData.previewEnd * songLength;
      if (end > start + 100 && position >= end)
      {
        seek(start);
        return;
      }
    }

    if (metronomeCheck.selected)
    {
      final lookahead:Float = position + CLICK_LOOKAHEAD * audio.rate;
      final upcoming:Int = Math.floor(beatAt(songPositionOf(lookahead)));
      while (lastBeat < upcoming)
      {
        lastBeat++;
        final beatTime:Float = timeOfBeat(lastBeat);
        if (beatTime < songPositionOf(position) - 5) continue;
        final change:SongTimeChange = timeChangeAt(beatTime);
        final beatInChange:Int = Math.round(lastBeat - change.beatTime);
        audio.click(beatInChange % change.timeSignatureNum == 0, audioTimeOf(beatTime));
      }
    }
    else
      lastBeat = Math.floor(beatAt(songPositionOf(position)));
    keepPlayheadVisible(false);
  }

  function timeOfBeat(beat:Float):Float
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null || meta.timeChanges.length == 0) return beat * 600;
    var result:SongTimeChange = meta.timeChanges[0];
    for (change in meta.timeChanges)
      if (change.beatTime <= beat) result = change;
    return result.timeStamp + (beat - result.beatTime) * (60000 / result.bpm);
  }

  function handleInput():Void
  {
    final typing:Bool = FocusManager.instance.focus != null;
    if (!typing)
    {
      if (FlxG.keys.justPressed.SPACE) togglePlayback();
      if (FlxG.keys.justPressed.T) tapBpm();
      if (FlxG.keys.justPressed.M) metronomeCheck.selected = !metronomeCheck.selected;
      if (FlxG.keys.justPressed.HOME) seek(0);
      if (FlxG.keys.justPressed.END) seek(songLength);
      if (FlxG.keys.justPressed.LEFT) stepBeats(FlxG.keys.pressed.SHIFT ? -timeChangeAt(songPositionOf(position)).timeSignatureNum : -1);
      if (FlxG.keys.justPressed.RIGHT) stepBeats(FlxG.keys.pressed.SHIFT ? timeChangeAt(songPositionOf(position)).timeSignatureNum : 1);
      if (FlxG.keys.justPressed.ESCAPE) exitEditor();
      if (FlxG.keys.justPressed.LBRACKET) setLoopEdge(true);
      if (FlxG.keys.justPressed.RBRACKET) setLoopEdge(false);
      if (FlxG.keys.justPressed.L)
      {
        loopCheck.selected = !loopCheck.selected;
        audio.loopEnabled = loopCheck.selected;
      }
      if (FlxG.keys.justPressed.F)
      {
        focusCheck.selected = !focusCheck.selected;
        audio.focusVocals = focusCheck.selected;
      }
      if (FlxG.keys.justPressed.ONE) toggleSolo(0);
      if (FlxG.keys.justPressed.TWO) toggleSolo(1);
      if (FlxG.keys.justPressed.THREE) toggleSolo(2);
    }
    if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.S) saveMetadata();
    #if android
    if (FlxG.android.justReleased.BACK) exitEditor();
    #end

    final pointerX:Float = FlxG.mouse.viewX;
    final pointerY:Float = FlxG.mouse.viewY;
    final inside:Bool = pointerX >= areaX && pointerX <= areaX + areaWidth;
    final overGrid:Bool = inside && pointerY >= instY && pointerY <= gridBottom;
    final overOverview:Bool = inside && pointerY >= overviewY && pointerY <= overviewY + OVERVIEW_HEIGHT;

    if (overGrid && FlxG.mouse.wheel != 0)
    {
      if (FlxG.keys.pressed.CONTROL) zoomView(FlxG.mouse.wheel > 0 ? 0.8 : 1.25);
      else
        viewStart = Math.max(0, Math.min(Math.max(0, songLength - viewLength * 0.5), viewStart - FlxG.mouse.wheel * viewLength * 0.1));
    }

    if (TouchUtil.justPressed)
    {
      final touch = TouchUtil.touch;
      if (touch != null)
      {
        final tx:Float = touch.screenX;
        final ty:Float = touch.screenY;
        final touchInside:Bool = tx >= areaX && tx <= areaX + areaWidth;
        draggingArea = touchInside && ty >= instY && ty <= gridBottom;
        draggingOverview = touchInside && ty >= overviewY && ty <= overviewY + OVERVIEW_HEIGHT;
      }
    }
    if (!TouchUtil.pressed)
    {
      draggingArea = false;
      draggingOverview = false;
    }
    if (draggingArea || draggingOverview)
    {
      final touch = TouchUtil.touch;
      if (touch != null)
      {
        final ratio:Float = Math.max(0, Math.min(1, (touch.screenX - areaX) / areaWidth));
        final target:Float = draggingOverview ? ratio * songLength : viewStart + ratio * viewLength;
        if (Math.abs(target - position) > 1) seekWithoutScroll(target, draggingOverview);
      }
    }
    if (overOverview && FlxG.mouse.wheel != 0) zoomView(FlxG.mouse.wheel > 0 ? 0.8 : 1.25);
  }

  function seekWithoutScroll(time:Float, recenter:Bool):Void
  {
    final keepStart:Float = viewStart;
    seek(time);
    if (!recenter) viewStart = keepStart;
  }

  function drawTimeline():Void
  {
    final gain:Float = EditorUI.stepperValue(waveGainStepper, 1);
    final waveWidth:Float = areaWidth - 16;
    for (wave in waves)
    {
      wave.gain = gain;
      wave.render(viewStart, viewLength * waveWidth / areaWidth);
    }
    overviewWave.render(0, Math.max(1, songLength));

    final loopLeft:Float = Math.max(areaX, timeToX(audio.loopStart));
    final loopRight:Float = Math.min(areaX + areaWidth, timeToX(audio.loopEnd));
    loopOverlay.visible = audio.loopStart >= 0 && audio.loopEnd > audio.loopStart && loopRight > loopLeft;
    loopOverlay.alpha = audio.loopEnabled ? 0.22 : 0.08;
    if (loopOverlay.visible) placeRect(loopOverlay, loopLeft, instY, loopRight - loopLeft, gridBottom - instY);

    var lineIndex:Int = 0;
    var labelIndex:Int = 0;
    final meta:Null<SongMetadata> = metadata;
    if (meta != null)
    {
      final viewEndSong:Float = songPositionOf(viewStart + viewLength);
      final viewStartSong:Float = songPositionOf(viewStart);
      final changes:Array<SongTimeChange> = meta.timeChanges;
      for (i in 0...changes.length)
      {
        final change:SongTimeChange = changes[i];
        final segmentEnd:Float = i + 1 < changes.length ? changes[i + 1].timeStamp : Math.max(viewEndSong, songPositionOf(songLength));
        if (segmentEnd < viewStartSong || change.timeStamp > viewEndSong) continue;
        final beatLength:Float = 60000 / change.bpm;
        final stepLength:Float = beatLength / 4;
        final showSteps:Bool = areaWidth * stepLength / viewLength > 10;
        final unit:Float = showSteps ? stepLength : beatLength;
        var index:Int = Std.int(Math.max(0, Math.floor((viewStartSong - change.timeStamp) / unit)));
        while (true)
        {
          final songTime:Float = change.timeStamp + index * unit;
          if (songTime >= segmentEnd || songTime > viewEndSong) break;
          final x:Float = timeToX(audioTimeOf(songTime));
          final isBeat:Bool = !showSteps || index % 4 == 0;
          final beatNumber:Int = showSteps ? Std.int(index / 4) : index;
          final isMeasure:Bool = isBeat && beatNumber % change.timeSignatureNum == 0;
          if (x >= areaX && x <= areaX + areaWidth)
          {
            final color:FlxColor = isMeasure ? 0xC0FFFFFF : (isBeat ? 0x60FFFFFF : 0x24FFFFFF);
            final line:FlxSprite = getLine(lineIndex++);
            line.color = color.rgb;
            line.alpha = color.alphaFloat;
            placeRect(line, x, instY, isMeasure ? 2 : 1, gridBottom - instY);
            if (isMeasure)
            {
              final label:FlxText = getLabel(labelIndex++);
              final measure:Int = Std.int(Math.round(change.beatTime + beatNumber) / change.timeSignatureNum) + 1;
              label.text = Std.string(measure);
              label.setPosition(x + 3, instY - 16);
            }
          }
          index++;
        }
        final changeX:Float = timeToX(audioTimeOf(change.timeStamp));
        if (changeX >= areaX && changeX <= areaX + areaWidth)
        {
          final marker:FlxSprite = getLine(lineIndex++);
          marker.color = 0xFFFFD040;
          marker.alpha = 1;
          placeRect(marker, changeX, instY - 4, 3, gridBottom - instY + 8);
          final label:FlxText = getLabel(labelIndex++);
          label.text = '${EditorUI.formatNumber(change.bpm, 2)} BPM';
          label.setPosition(changeX + 4, gridBottom + 2);
        }
      }

      final previewStart:Float = meta.playData.previewStart * songLength;
      final previewEnd:Float = meta.playData.previewEnd * songLength;
      final left:Float = Math.max(areaX, timeToX(previewStart));
      final right:Float = Math.min(areaX + areaWidth, timeToX(previewEnd));
      previewOverlay.visible = right > left;
      if (previewOverlay.visible) placeRect(previewOverlay, left, instY, right - left, gridBottom - instY);
    }
    for (i in lineIndex...lines.length)
    {
      final unused:Null<FlxSprite> = lines.members[i];
      if (unused != null) unused.visible = false;
    }
    for (i in labelIndex...lineLabels.length)
    {
      final unused:Null<FlxText> = lineLabels.members[i];
      if (unused != null) unused.visible = false;
    }

    final playheadX:Float = timeToX(position);
    playhead.visible = playheadX >= areaX && playheadX <= areaX + areaWidth;
    placeRect(playhead, playheadX - 1, instY - 6, 3, gridBottom - instY + 12);

    if (songLength > 0)
    {
      final windowX:Float = areaX + viewStart / songLength * areaWidth;
      final windowWidth:Float = Math.min(areaWidth, viewLength / songLength * areaWidth);
      placeRect(overviewWindow, windowX, overviewY, Math.min(windowWidth, areaX + areaWidth - windowX), OVERVIEW_HEIGHT);
      placeRect(overviewPlayhead, areaX + position / songLength * areaWidth - 1, overviewY, 2, OVERVIEW_HEIGHT);
    }
  }

  function getLine(index:Int):FlxSprite
  {
    while (lines.length <= index) lines.add(makeRect(FlxColor.WHITE));
    final line:Null<FlxSprite> = lines.members[index];
    if (line == null) return lines.add(makeRect(FlxColor.WHITE));
    line.visible = true;
    return line;
  }

  function getLabel(index:Int):FlxText
  {
    while (lineLabels.length <= index)
    {
      final text:FlxText = new FlxText(0, 0, 0, '', 11);
      text.color = 0xFFD0D0E8;
      lineLabels.add(text);
    }
    final label:Null<FlxText> = lineLabels.members[index];
    if (label == null) return lineLabels.add(new FlxText(0, 0, 0, '', 11));
    label.visible = true;
    return label;
  }

  function updateMeters():Void
  {
    final laneY:Array<Float> = [instY, playerY, opponentY];
    final laneHeight:Array<Float> = [INST_HEIGHT, VOCAL_HEIGHT, VOCAL_HEIGHT];
    for (i in 0...audio.lanes.length)
    {
      final lane:MusicLane = audio.lanes[i];
      final full:Float = laneHeight[i] - 8;
      final height:Float = full * lane.level;
      final bar:FlxSprite = meterBars[i];
      bar.color = lane.clipped ? 0xFFEB5757 : (lane.level > 0.9 ? 0xFFF2C94C : 0xFF5CE07A);
      placeRect(bar, areaX + areaWidth - 12, laneY[i] + 4 + full - height, 8, height);
      placeRect(meterPeaks[i], areaX + areaWidth - 12, laneY[i] + 4 + full - full * lane.peakLevel, 8, 2);
      waves[i].alpha = lane.loaded && (lane.muted || isSilencedBySolo(lane)) ? 0.35 : 1;
    }
    final bands:Array<Float> = audio.spectrum;
    final slot:Float = SPECTRUM_WIDTH / spectrumBars.length;
    final left:Float = areaX + areaWidth - SPECTRUM_WIDTH;
    for (i in 0...spectrumBars.length)
    {
      final target:Float = i < bands.length ? Math.min(1, Math.sqrt(Math.max(0, bands[i]))) : 0;
      spectrumLevels[i] += (target - spectrumLevels[i]) * (target > spectrumLevels[i] ? 0.6 : 0.15);
      final height:Float = Math.max(1, spectrumLevels[i] * 52);
      final bar:FlxSprite = spectrumBars[i];
      bar.color = FlxColor.interpolate(0xFF56CCF2, 0xFFBB6BD9, i / (spectrumBars.length - 1));
      placeRect(bar, left + i * slot + 1, HEADER_HEIGHT - 16 - height, slot - 2, height);
    }
  }

  function isSilencedBySolo(lane:MusicLane):Bool
  {
    if (lane.solo) return false;
    for (other in audio.lanes)
      if (other.solo && other.loaded) return true;
    return false;
  }

  function updateHeader():Void
  {
    updateMeters();
    final songTime:Float = songPositionOf(position);
    final change:SongTimeChange = timeChangeAt(songTime);
    final beat:Float = beatAt(songTime);
    final measure:Int = Std.int(Math.floor((beat - change.beatTime) / change.timeSignatureNum));
    final beatInMeasure:Int = Std.int(Math.floor(beat - change.beatTime)) % change.timeSignatureNum + 1;
    headerText.text = '${EditorUI.formatTime(position)} / ${EditorUI.formatTime(songLength)}    '
      + 'Beat ${EditorUI.formatNumber(beat, 2)}  Step ${Math.floor(beat * 4)}  Bar ${measure + 1}.${beatInMeasure}    '
      + '${EditorUI.formatNumber(change.bpm, 3)} BPM  ${change.timeSignatureNum}/${change.timeSignatureDen}    '
      + 'View ${EditorUI.formatNumber(viewLength / 1000, 1)}s    ${EditorUI.formatNumber(audio.rate, 2)}x'
      + (audio.loopEnabled && audio.loopEnd > audio.loopStart ? '    Loop ${EditorUI.formatTime(audio.loopStart)}-${EditorUI.formatTime(audio.loopEnd)}' : '');
  }

  function fileName():String
  {
    final id:String = song?.id ?? 'song';
    return variation == Constants.DEFAULT_VARIATION ? '$id-metadata.json' : '$id-metadata-$variation.json';
  }

  function saveMetadata():Void
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null) return;
    applyOffsets();
    applyPreview();
    sortTimeChanges();
    final bytes:haxe.io.Bytes = haxe.io.Bytes.ofString(meta.serialize());
    FileUtil.saveFile('Save Song Metadata', bytes, [FileUtil.FILE_FILTER_JSON], function(path:String):Void
    {
      setStatus('Saved to $path');
    }, null, fileName());
  }

  function openMetadata():Void
  {
    FileUtil.browseForFile('Open Song Metadata', [FileUtil.FILE_FILTER_JSON], function(file:funkin.util.FileUtil.SelectedFileData):Void
    {
      final text:Null<String> = file?.bytes?.toString();
      if (text == null)
      {
        setStatus('Could not read that file.');
        return;
      }
      final parsed:Null<SongMetadata> = SongRegistry.instance.parseEntryMetadataRaw(text, file.name, variation);
      if (parsed == null)
      {
        setStatus('That file is not valid song metadata.');
        return;
      }
      setMetadata(parsed);
      setStatus('Opened ${file.name}. The audio comes from the song picked above.');
    });
  }

  function setStatus(text:String):Void
  {
    if (statusLabel != null) statusLabel.text = text;
  }

  function exitEditor():Void
  {
    stopAudio();
    destroyAudio();
    funkin.ui.debug.DebugMenuState.leaveEditor();
  }

  override public function destroy():Void
  {
    audio.destroy();
    super.destroy();
  }
}

private class PlayStatePlaylistHelper
{
  public static function lastSongId():Null<String>
  {
    final ids:Array<String> = funkin.play.PlayStatePlaylist.playlistSongIds;
    return ids.length > 0 ? ids[0] : null;
  }
}
#end
