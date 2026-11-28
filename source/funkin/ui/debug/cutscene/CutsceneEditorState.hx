package funkin.ui.debug.cutscene;

#if FEATURE_HAXEUI
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.math.FlxPoint;
import flixel.util.FlxColor;
import funkin.data.character.CharacterRegistry;
import funkin.data.song.SongRegistry;
import funkin.data.stage.StageRegistry;
import funkin.graphics.FunkinCamera;
import funkin.input.Cursor;
import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import funkin.play.character.BaseCharacter;
import funkin.play.character.BaseCharacter.CharacterType;
import funkin.play.cutscene.custom.CutsceneData;
import funkin.play.cutscene.custom.CutsceneData.CutsceneEventData;
import funkin.play.cutscene.custom.CutsceneData.CutsceneFileData;
import funkin.play.cutscene.custom.CutscenePlayer;
import funkin.play.modchart.ModchartEase;
import funkin.play.song.Song;
import funkin.play.stage.Stage;
import funkin.ui.transition.Transition;
import funkin.util.FileUtil;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.Button;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.HorizontalSlider;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.components.TextField;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ListView;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.VBox;
import haxe.ui.core.Component;
import haxe.ui.events.MouseEvent;
import haxe.ui.events.UIEvent;
import haxe.ui.focus.FocusManager;

class CutsceneEditorState extends UIState
{
  static final PANEL_WIDTH:Int = 440;

  static final TIMELINE_HEIGHT:Int = 110;

  static final BEAT_INTERVAL:Float = 0.6;

  var data:CutsceneFileData;

  var camPreview:FunkinCamera;

  var camOverlay:FunkinCamera;

  var camUI:FunkinCamera;

  var previewZoom:Float = 1;

  var stage:Null<Stage> = null;

  var stageZoom:Float = 1;

  var focusObject:FlxObject;

  var cutscene:Null<CutscenePlayer> = null;

  var context:CutsceneContext;

  var selectedEventIndex:Int = -1;

  var syncing:Bool = false;

  var draggingSlider:Bool = false;

  var beatTimer:Float = 0;

  var lastSavedName:String = 'cutscene';

  var songDropDown:DropDown;

  var variationDropDown:DropDown;

  var triggerDropDown:DropDown;

  var nameField:TextField;

  var lengthStepper:NumberStepper;

  var storyOnlyCheck:CheckBox;

  var skippableCheck:CheckBox;

  var hideHudCheck:CheckBox;

  var stageDropDown:DropDown;

  var playerDropDown:DropDown;

  var opponentDropDown:DropDown;

  var girlfriendDropDown:DropDown;

  var eventList:ListView;

  var timeStepper:NumberStepper;

  var typeDropDown:DropDown;

  var targetDropDown:DropDown;

  var animField:TextField;

  var xStepper:NumberStepper;

  var yStepper:NumberStepper;

  var valueStepper:NumberStepper;

  var durationStepper:NumberStepper;

  var easeDropDown:DropDown;

  var textField:TextField;

  var pathField:TextField;

  var colorField:TextField;

  var flagCheck:CheckBox;

  var typeHint:Label;

  var statusLabel:Label;

  var playButton:Button;

  var timeLabel:Label;

  var positionSlider:HorizontalSlider;

  public function new(?initialData:CutsceneFileData)
  {
    super();
    data = initialData ?? CutsceneData.createEmpty();
  }

  override public function create():Void
  {
    FlxG.sound.music?.stop();

    final areaWidth:Float = FlxG.width - PANEL_WIDTH;
    final areaHeight:Float = FlxG.height - TIMELINE_HEIGHT;
    previewZoom = Math.min(areaWidth / FlxG.width, areaHeight / FlxG.height);
    final viewWidth:Int = Std.int(FlxG.width * previewZoom);
    final viewHeight:Int = Std.int(FlxG.height * previewZoom);
    final viewX:Int = Std.int(PANEL_WIDTH + (areaWidth - viewWidth) / 2);
    final viewY:Int = Std.int((areaHeight - viewHeight) / 2);

    final camBackground:FunkinCamera = new FunkinCamera('cutsceneBackground');
    camBackground.bgColor = 0xFF101018;
    camPreview = new FunkinCamera('cutscenePreview', viewX, viewY, viewWidth, viewHeight);
    camPreview.bgColor = FlxColor.BLACK;
    camOverlay = new FunkinCamera('cutsceneOverlay');
    camOverlay.bgColor.alpha = 0;
    camOverlay.zoom = previewZoom;
    camOverlay.scroll.x = -(viewX) / previewZoom - (FlxG.width / 2 - FlxG.width / (2 * previewZoom));
    camOverlay.scroll.y = -(viewY) / previewZoom - (FlxG.height / 2 - FlxG.height / (2 * previewZoom));
    camUI = new FunkinCamera('cutsceneUI');
    camUI.bgColor.alpha = 0;

    FlxG.cameras.reset(camBackground);
    FlxG.cameras.add(camPreview, true);
    FlxG.cameras.add(camOverlay, false);
    FlxG.cameras.add(camUI, false);
    FlxG.cameras.setDefaultDrawTarget(camBackground, false);
    FlxG.cameras.setDefaultDrawTarget(camPreview, true);

    focusObject = new FlxObject(0, 0, 1, 1);
    add(focusObject);

    super.create();

    root.cameras = [camUI];
    root.scrollFactor.set();

    context = buildContext();

    buildPanel();
    buildTimeline();

    rebuildPreview();
    refreshFileFields();
    refreshEventList();
    selectEvent(data.events.length > 0 ? 0 : -1);

    #if FEATURE_TOUCH_CONTROLS
    addBackButton(FlxG.width - 230, FlxG.height - TIMELINE_HEIGHT - 160, FlxColor.WHITE, exitEditor, 0.5);
    #end

    Cursor.show();
    setStatus('Ready. Pick a song and press Use Song Setup, or build the scene by hand.');
  }

  function buildContext():CutsceneContext
  {
    final ctx:CutsceneContext = new CutsceneContext();
    ctx.getTarget = getTarget;
    ctx.getFocus = () -> FlxPoint.get(focusObject.x, focusObject.y);
    ctx.setFocus = (x, y) -> focusObject.setPosition(x, y);
    ctx.getZoom = () -> stageZoom;
    ctx.setZoom = value -> stageZoom = value;
    ctx.gameCamera = camPreview;
    ctx.overlayCamera = camOverlay;
    ctx.overlayScrollFactor = 1;
    ctx.addOverlay = basic -> add(basic);
    ctx.removeOverlay = basic -> remove(basic, true);
    return ctx;
  }

  function getTarget(name:String):Null<FlxSprite>
  {
    if (stage == null) return null;
    return switch (name)
    {
      case 'bf' | 'boyfriend' | 'player': stage.getBoyfriend();
      case 'dad' | 'opponent': stage.getDad();
      case 'gf' | 'girlfriend': stage.getGirlfriend();
      default: stage.getNamedProp(name);
    };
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

    panel.addComponent(makeTitle('Cutscene Editor'));

    final fileRow:HBox = makeRow();
    fileRow.addComponent(makeButton('New', newCutscene));
    fileRow.addComponent(makeButton('Open', openCutscene));
    fileRow.addComponent(makeButton('Save', saveCutscene));
    fileRow.addComponent(makeButton('Load From Song', loadFromSong));
    panel.addComponent(fileRow);

    panel.addComponent(makeTitle('Song'));
    songDropDown = makeDropDown([for (id in listSorted(SongRegistry.instance.listEntryIds())) {id: id, text: id}]);
    songDropDown.searchable = true;
    songDropDown.onChange = _ ->
    {
      if (syncing) return;
      populateVariations();
      applyFileFields();
    };
    panel.addComponent(songDropDown);

    panel.addComponent(makeLabel('Variation'));
    variationDropDown = makeDropDown([]);
    variationDropDown.onChange = _ -> applyFileFields();
    panel.addComponent(variationDropDown);

    panel.addComponent(makeLabel('Trigger'));
    triggerDropDown = makeDropDown([for (trigger in CutsceneData.TRIGGERS) {id: trigger, text: trigger == 'start' ? 'Before the song' : 'After the song'}]);
    triggerDropDown.onChange = _ -> applyFileFields();
    panel.addComponent(triggerDropDown);

    panel.addComponent(makeLabel('Name'));
    nameField = makeTextField('');
    nameField.onChange = _ -> applyFileFields();
    panel.addComponent(nameField);

    panel.addComponent(makeLabel('Length (seconds)'));
    lengthStepper = makeStepper(4, 0.5, 600, 0.5, 2);
    lengthStepper.onChange = _ -> applyFileFields();
    panel.addComponent(lengthStepper);

    storyOnlyCheck = makeCheck('Story Mode only');
    storyOnlyCheck.onChange = _ -> applyFileFields();
    panel.addComponent(storyOnlyCheck);
    skippableCheck = makeCheck('Skippable');
    skippableCheck.onChange = _ -> applyFileFields();
    panel.addComponent(skippableCheck);
    hideHudCheck = makeCheck('Hide HUD');
    hideHudCheck.onChange = _ -> applyFileFields();
    panel.addComponent(hideHudCheck);

    panel.addComponent(makeTitle('Scene'));
    panel.addComponent(makeButton('Use Song Setup', useSongSetup));
    panel.addComponent(makeLabel('Stage'));
    stageDropDown = makeDropDown([for (id in listSorted(StageRegistry.instance.listEntryIds())) {id: id, text: id}]);
    stageDropDown.searchable = true;
    panel.addComponent(stageDropDown);

    final characterIds:Array<Dynamic> = [for (id in listSorted(CharacterRegistry.instance.listEntryIds())) {id: id, text: id}];
    characterIds.insert(0, {id: 'none', text: 'none'});
    panel.addComponent(makeLabel('Player'));
    playerDropDown = makeDropDown(characterIds);
    playerDropDown.searchable = true;
    panel.addComponent(playerDropDown);
    panel.addComponent(makeLabel('Opponent'));
    opponentDropDown = makeDropDown(characterIds);
    opponentDropDown.searchable = true;
    panel.addComponent(opponentDropDown);
    panel.addComponent(makeLabel('Girlfriend'));
    girlfriendDropDown = makeDropDown(characterIds);
    girlfriendDropDown.searchable = true;
    panel.addComponent(girlfriendDropDown);
    panel.addComponent(makeButton('Rebuild Scene', () ->
    {
      applySceneFields();
      rebuildPreview();
    }));

    panel.addComponent(makeTitle('Events'));
    eventList = new ListView();
    eventList.percentWidth = 100;
    eventList.height = 180;
    eventList.onChange = _ ->
    {
      if (syncing) return;
      final index:Int = eventList.selectedIndex;
      if (index == selectedEventIndex) return;
      haxe.ui.Toolkit.callLater(() ->
      {
        selectEvent(index);
        goToSelectedEvent();
      });
    };
    panel.addComponent(eventList);

    final eventRow:HBox = makeRow();
    eventRow.addComponent(makeButton('Add', addEvent));
    eventRow.addComponent(makeButton('Duplicate', duplicateEvent));
    eventRow.addComponent(makeButton('Delete', deleteEvent));
    eventRow.addComponent(makeButton('Go To', goToSelectedEvent));
    panel.addComponent(eventRow);

    panel.addComponent(makeLabel('Time (seconds)'));
    timeStepper = makeStepper(0, 0, 600, 0.1, 2);
    timeStepper.onChange = _ -> applyEventFields(true);
    panel.addComponent(timeStepper);

    panel.addComponent(makeLabel('Type'));
    typeDropDown = makeDropDown([for (type in CutsceneData.TYPES) {id: type, text: type}]);
    typeDropDown.onChange = _ -> applyEventFields();
    panel.addComponent(typeDropDown);

    typeHint = makeLabel('');
    typeHint.percentWidth = 100;
    typeHint.customStyle.color = 0xA0A0B0;
    panel.addComponent(typeHint);

    panel.addComponent(makeLabel('Target'));
    targetDropDown = makeDropDown([]);
    targetDropDown.searchable = true;
    targetDropDown.onChange = _ -> applyEventFields();
    panel.addComponent(targetDropDown);

    panel.addComponent(makeLabel('Anim / Function'));
    animField = makeTextField('');
    animField.onChange = _ -> applyEventFields();
    panel.addComponent(animField);

    final xyRow:HBox = makeRow();
    final xBox:VBox = new VBox();
    xBox.percentWidth = 50;
    xBox.addComponent(makeLabel('X'));
    xStepper = makeStepper(0, -10000, 10000, 10, 1);
    xStepper.onChange = _ -> applyEventFields();
    xBox.addComponent(xStepper);
    final yBox:VBox = new VBox();
    yBox.percentWidth = 50;
    yBox.addComponent(makeLabel('Y'));
    yStepper = makeStepper(0, -10000, 10000, 10, 1);
    yStepper.onChange = _ -> applyEventFields();
    yBox.addComponent(yStepper);
    xyRow.addComponent(xBox);
    xyRow.addComponent(yBox);
    panel.addComponent(xyRow);

    final valueRow:HBox = makeRow();
    final valueBox:VBox = new VBox();
    valueBox.percentWidth = 50;
    valueBox.addComponent(makeLabel('Value'));
    valueStepper = makeStepper(1, -100, 100, 0.05, 3);
    valueStepper.onChange = _ -> applyEventFields();
    valueBox.addComponent(valueStepper);
    final durationBox:VBox = new VBox();
    durationBox.percentWidth = 50;
    durationBox.addComponent(makeLabel('Duration'));
    durationStepper = makeStepper(1, 0, 120, 0.1, 2);
    durationStepper.onChange = _ -> applyEventFields();
    durationBox.addComponent(durationStepper);
    valueRow.addComponent(valueBox);
    valueRow.addComponent(durationBox);
    panel.addComponent(valueRow);

    panel.addComponent(makeLabel('Ease'));
    easeDropDown = makeDropDown([for (ease in ModchartEase.NAMES) {id: ease, text: ease}]);
    easeDropDown.onChange = _ -> applyEventFields();
    panel.addComponent(easeDropDown);

    panel.addComponent(makeLabel('Text'));
    textField = makeTextField('');
    textField.onChange = _ -> applyEventFields();
    panel.addComponent(textField);

    panel.addComponent(makeLabel('Path (sound / music)'));
    pathField = makeTextField('');
    pathField.onChange = _ -> applyEventFields();
    panel.addComponent(pathField);

    panel.addComponent(makeLabel('Color'));
    colorField = makeTextField('#000000');
    colorField.onChange = _ -> applyEventFields();
    panel.addComponent(colorField);

    flagCheck = makeCheck('Flag (force / relative / visible)');
    flagCheck.onChange = _ -> applyEventFields();
    panel.addComponent(flagCheck);

    statusLabel = makeLabel('');
    statusLabel.percentWidth = 100;
    statusLabel.customStyle.marginTop = 8;
    panel.addComponent(statusLabel);
  }

  function buildTimeline():Void
  {
    final bar:VBox = new VBox();
    bar.width = FlxG.width - PANEL_WIDTH;
    bar.height = TIMELINE_HEIGHT;
    bar.customStyle.backgroundColor = 0x1B1B26;
    bar.customStyle.paddingLeft = 12;
    bar.customStyle.paddingRight = 12;
    bar.customStyle.paddingTop = 10;
    bar.cameras = [camUI];
    bar.scrollFactor.set();
    add(bar);
    bar.x = PANEL_WIDTH;
    bar.y = FlxG.height - TIMELINE_HEIGHT;

    final controls:HBox = makeRow();
    playButton = makeButton('Play', togglePlayback);
    controls.addComponent(playButton);
    controls.addComponent(makeButton('Stop', stopPlayback));
    controls.addComponent(makeButton('-1s', () -> seek(currentTime() - 1)));
    controls.addComponent(makeButton('+1s', () -> seek(currentTime() + 1)));
    timeLabel = makeLabel('0.00 / 0.00');
    timeLabel.customStyle.marginLeft = 12;
    controls.addComponent(timeLabel);
    bar.addComponent(controls);

    positionSlider = new HorizontalSlider();
    positionSlider.percentWidth = 100;
    positionSlider.min = 0;
    positionSlider.max = 1000;
    positionSlider.pos = 0;
    positionSlider.onChange = _ ->
    {
      if (syncing) return;
      seek(positionSlider.pos / 1000 * data.length);
    };
    bar.addComponent(positionSlider);
  }

  function rebuildPreview():Void
  {
    pausePlayback();

    if (cutscene != null)
    {
      remove(cutscene, true);
      cutscene.destroy();
      cutscene = null;
    }

    if (stage != null)
    {
      try
      {
        ScriptEventDispatcher.callEvent(stage, new ScriptEvent(DESTROY, false));
      }
      catch (e:Dynamic) {}
      remove(stage, true);
      stage.kill();
      stage = null;
    }

    try
    {
      stage = StageRegistry.instance.fetchEntry(data.stage);
    }
    catch (e:Dynamic)
    {
      stage = null;
    }

    if (stage == null)
    {
      setStatus('Could not load stage "${data.stage}".');
    }
    else
    {
      stage.revive();
      stage.cameras = [camPreview];
      add(stage);
      try
      {
        stage.onCreate(null);
      }
      catch (e:Dynamic)
      {
        setStatus('The stage script failed: $e');
      }

      buildCharacter(data.characters.girlfriend, GF);
      buildCharacter(data.characters.player, BF);
      buildCharacter(data.characters.opponent, DAD);

      try
      {
        stage.resetStage();
      }
      catch (e:Dynamic) {}
      stage.refresh();

      stageZoom = stage.camZoom;
    }

    resetFocus();
    populateTargets();

    cutscene = new CutscenePlayer(data, context);
    add(cutscene);
    cutscene.onComplete = () -> updatePlayButton();
    seek(0);
  }

  function buildCharacter(id:String, type:CharacterType):Void
  {
    if (stage == null || id == null || id == '' || id == 'none') return;
    var character:Null<BaseCharacter> = null;
    try
    {
      character = CharacterRegistry.instance.fetchEntry(id);
    }
    catch (e:Dynamic)
    {
      character = null;
    }
    if (character == null) return;
    character.currentStage = stage;
    try
    {
      character.onCreate(null);
    }
    catch (e:Dynamic) {}
    stage.addCharacter(character, type);
    character.cameras = [camPreview];
    character.dance(true);
  }

  function resetFocus():Void
  {
    final dad:Null<BaseCharacter> = stage?.getDad();
    final bf:Null<BaseCharacter> = stage?.getBoyfriend();
    if (dad != null && bf != null) focusObject.setPosition((dad.cameraFocusPoint.x + bf.cameraFocusPoint.x) / 2, (dad.cameraFocusPoint.y + bf.cameraFocusPoint.y) / 2);
    else if (bf != null) focusObject.setPosition(bf.cameraFocusPoint.x, bf.cameraFocusPoint.y);
    else
      focusObject.setPosition(FlxG.width / 2, FlxG.height / 2);
    if (cutscene != null) cutscene.recapture();
  }

  function populateTargets():Void
  {
    syncing = true;
    final previous:Null<String> = targetDropDown.selectedItem?.id;
    targetDropDown.dataSource.clear();
    for (target in CutsceneData.TARGETS) targetDropDown.dataSource.add({id: target, text: target});
    if (stage != null)
    {
      @:privateAccess
      final names:Array<String> = [for (name in stage.namedProps.keys()) name];
      names.sort(Reflect.compare);
      for (name in names) targetDropDown.dataSource.add({id: name, text: name});
    }
    selectById(targetDropDown, previous ?? 'bf');
    syncing = false;
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    stageZoom = Math.max(0.05, stageZoom);
    camPreview.zoom = stageZoom * previewZoom;
    camPreview.focusOn(FlxPoint.weak(focusObject.x, focusObject.y));

    beatTimer += elapsed;
    if (beatTimer >= BEAT_INTERVAL)
    {
      beatTimer -= BEAT_INTERVAL;
      danceCharacters();
    }

    updatePlaybackLabels();
    handleShortcuts();
  }

  function danceCharacters():Void
  {
    if (stage == null) return;
    for (character in [stage.getBoyfriend(), stage.getDad(), stage.getGirlfriend()])
    {
      if (character == null) continue;
      final current:String = character.getCurrentAnimation() ?? '';
      if (current == '' || current.startsWith('idle') || current.startsWith('dance') || character.isAnimationFinished()) character.dance();
    }
  }

  function handleShortcuts():Void
  {
    if (FocusManager.instance.focus != null) return;
    if (FlxG.keys.justPressed.SPACE) togglePlayback();
    if (FlxG.keys.justPressed.ESCAPE) exitEditor();
    if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.S) saveCutscene();
    if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.O) openCutscene();
    if (FlxG.keys.justPressed.DELETE) deleteEvent();
  }

  function currentTime():Float
  {
    return cutscene?.time ?? 0;
  }

  function togglePlayback():Void
  {
    if (cutscene == null) return;
    if (cutscene.playing) pausePlayback();
    else
    {
      if (cutscene.finished || cutscene.time >= data.length) seek(0);
      cutscene.start();
    }
    updatePlayButton();
  }

  function pausePlayback():Void
  {
    cutscene?.pause();
    updatePlayButton();
  }

  function stopPlayback():Void
  {
    if (cutscene == null) return;
    cutscene.stop();
    FlxG.sound.music?.stop();
    updatePlayButton();
  }

  function seek(time:Float):Void
  {
    if (cutscene == null) return;
    final wasPlaying:Bool = cutscene.playing;
    cutscene.pause();
    cutscene.seek(Math.max(0, Math.min(data.length, time)));
    if (wasPlaying) cutscene.start();
    updatePlayButton();
  }

  function updatePlayButton():Void
  {
    if (playButton != null) playButton.text = (cutscene != null && cutscene.playing) ? 'Pause' : 'Play';
  }

  function updatePlaybackLabels():Void
  {
    final time:Float = currentTime();
    timeLabel.text = '${formatNumber(time, 2)} / ${formatNumber(data.length, 2)}';
    syncing = true;
    positionSlider.pos = data.length <= 0 ? 0 : Math.min(1000, time / data.length * 1000);
    syncing = false;
  }

  function goToSelectedEvent():Void
  {
    final event:Null<CutsceneEventData> = getSelectedEvent();
    if (event == null) return;
    seek(event.time + Math.max(0, event.duration ?? 0));
  }

  function listSorted(ids:Array<String>):Array<String>
  {
    final result:Array<String> = ids.copy();
    result.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
    return result;
  }

  function populateVariations():Void
  {
    final previous:Null<String> = variationDropDown.selectedItem?.id;
    variationDropDown.dataSource.clear();
    final song:Null<Song> = getSelectedSong();
    if (song != null)
    {
      for (variation in song.variations) variationDropDown.dataSource.add({id: variation, text: variation});
    }
    if (variationDropDown.dataSource.size == 0) variationDropDown.dataSource.add({id: Constants.DEFAULT_VARIATION, text: Constants.DEFAULT_VARIATION});
    selectById(variationDropDown, previous ?? data.variation);
  }

  function getSelectedSong():Null<Song>
  {
    final item:Dynamic = songDropDown.selectedItem;
    if (item == null) return null;
    return SongRegistry.instance.fetchEntry(item.id);
  }

  function useSongSetup():Void
  {
    final song:Null<Song> = getSelectedSong();
    if (song == null)
    {
      setStatus('Pick a song first.');
      return;
    }
    final variation:String = variationDropDown.selectedItem?.id ?? Constants.DEFAULT_VARIATION;
    final difficulties:Array<String> = song.listDifficulties(variation, null, true, true);
    final difficulty = song.getDifficulty(difficulties.length > 0 ? difficulties[0] : null, variation);
    if (difficulty == null)
    {
      setStatus('That song has no chart for "$variation".');
      return;
    }
    data.stage = difficulty.stage;
    if (difficulty.characters != null)
    {
      data.characters.player = difficulty.characters.player;
      data.characters.opponent = difficulty.characters.opponent;
      data.characters.girlfriend = difficulty.characters.girlfriend;
    }
    refreshFileFields();
    rebuildPreview();
    setStatus('Loaded the stage and characters of ${song.id}.');
  }

  function loadFromSong():Void
  {
    final song:Null<Song> = getSelectedSong();
    if (song == null)
    {
      setStatus('Pick a song first.');
      return;
    }
    final trigger:String = triggerDropDown.selectedItem?.id ?? 'start';
    final variation:String = variationDropDown.selectedItem?.id ?? Constants.DEFAULT_VARIATION;
    final loaded:Null<CutsceneFileData> = CutsceneData.load(song.id, trigger, variation);
    if (loaded == null)
    {
      setStatus('No ${trigger} cutscene found for ${song.id}. It goes in data/${CutsceneData.getAssetKey(song.id, trigger, variation)}.json');
      return;
    }
    setData(loaded);
    setStatus('Loaded the ${trigger} cutscene of ${song.id}.');
  }

  function refreshFileFields():Void
  {
    syncing = true;
    selectById(songDropDown, data.song);
    populateVariations();
    selectById(variationDropDown, data.variation);
    selectById(triggerDropDown, data.trigger);
    nameField.text = data.name;
    lengthStepper.pos = data.length;
    storyOnlyCheck.selected = data.storyOnly;
    skippableCheck.selected = data.skippable;
    hideHudCheck.selected = data.hideHUD;
    selectById(stageDropDown, data.stage);
    selectById(playerDropDown, data.characters.player);
    selectById(opponentDropDown, data.characters.opponent);
    selectById(girlfriendDropDown, data.characters.girlfriend);
    syncing = false;
  }

  function applyFileFields():Void
  {
    if (syncing) return;
    data.song = songDropDown.selectedItem?.id ?? '';
    data.variation = variationDropDown.selectedItem?.id ?? Constants.DEFAULT_VARIATION;
    data.trigger = triggerDropDown.selectedItem?.id ?? 'start';
    data.name = nameField.text ?? '';
    data.length = stepperValue(lengthStepper, data.length);
    data.storyOnly = storyOnlyCheck.selected;
    data.skippable = skippableCheck.selected;
    data.hideHUD = hideHudCheck.selected;
    if (data.song != '') lastSavedName = '${data.song}${data.variation == Constants.DEFAULT_VARIATION ? '' : '-' + data.variation}-${data.trigger}';
  }

  function applySceneFields():Void
  {
    data.stage = stageDropDown.selectedItem?.id ?? data.stage;
    data.characters.player = playerDropDown.selectedItem?.id ?? data.characters.player;
    data.characters.opponent = opponentDropDown.selectedItem?.id ?? data.characters.opponent;
    data.characters.girlfriend = girlfriendDropDown.selectedItem?.id ?? data.characters.girlfriend;
  }

  function getSelectedEvent():Null<CutsceneEventData>
  {
    if (selectedEventIndex < 0 || selectedEventIndex >= data.events.length) return null;
    return data.events[selectedEventIndex];
  }

  function describeEvent(event:CutsceneEventData):String
  {
    final detail:String = switch (event.type)
    {
      case 'camera_focus': event.target != null && event.target != '' ? event.target : '${event.x}, ${event.y}';
      case 'camera_zoom' | 'camera_shake' | 'alpha' | 'fade': formatNumber(event.value ?? 0, 2);
      case 'play_anim': '${event.target} ${event.anim}';
      case 'move' | 'visible': event.target ?? '';
      case 'text': event.text ?? '';
      case 'sound' | 'music': event.path ?? '';
      case 'script': '${event.target}.${event.anim}';
      default: '';
    };
    return '${formatNumber(event.time, 2)}s  ${event.type}  $detail';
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
    final event:Null<CutsceneEventData> = getSelectedEvent();
    syncing = true;
    if (eventList.selectedIndex != index) eventList.selectedIndex = index;
    if (event != null)
    {
      timeStepper.pos = event.time;
      selectById(typeDropDown, event.type);
      if (!hasItem(targetDropDown, event.target)) targetDropDown.dataSource.add({id: event.target, text: event.target});
      selectById(targetDropDown, event.target);
      animField.text = event.anim ?? '';
      xStepper.pos = event.x ?? 0;
      yStepper.pos = event.y ?? 0;
      valueStepper.pos = event.value ?? 0;
      durationStepper.pos = event.duration ?? 0;
      selectById(easeDropDown, event.ease);
      textField.text = event.text ?? '';
      pathField.text = event.path ?? '';
      colorField.text = event.color ?? '#000000';
      flagCheck.selected = event.flag == true;
      typeHint.text = CutsceneData.describeType(event.type);
    }
    else
    {
      typeHint.text = 'Press Add to create an event at the current time.';
    }
    syncing = false;
  }

  function hasItem(dropDown:DropDown, id:Dynamic):Bool
  {
    if (id == null) return true;
    for (i in 0...dropDown.dataSource.size)
    {
      if (dropDown.dataSource.get(i).id == id) return true;
    }
    return false;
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
    if (dropDown.dataSource.size > 0) dropDown.selectedIndex = 0;
  }

  function applyEventFields(resort:Bool = false):Void
  {
    if (syncing) return;
    final event:Null<CutsceneEventData> = getSelectedEvent();
    if (event == null) return;
    event.time = stepperValue(timeStepper, event.time);
    event.type = typeDropDown.selectedItem?.id ?? event.type;
    event.target = targetDropDown.selectedItem?.id ?? event.target;
    event.anim = animField.text ?? '';
    event.x = stepperValue(xStepper, 0);
    event.y = stepperValue(yStepper, 0);
    event.value = stepperValue(valueStepper, 0);
    event.duration = stepperValue(durationStepper, 0);
    event.ease = easeDropDown.selectedItem?.id ?? 'linear';
    event.text = textField.text ?? '';
    event.path = pathField.text ?? '';
    event.color = colorField.text ?? '#000000';
    event.flag = flagCheck.selected;
    typeHint.text = CutsceneData.describeType(event.type);
    commitEvents(event);
  }

  function stepperValue(stepper:NumberStepper, fallback:Float):Float
  {
    final value:Null<Float> = stepper.pos;
    return (value == null || Math.isNaN(value)) ? fallback : value;
  }

  function commitEvents(?keepSelected:CutsceneEventData):Void
  {
    CutsceneData.sortEvents(data);
    if (keepSelected != null) selectedEventIndex = data.events.indexOf(keepSelected);
    if (data.events.length > 0 && data.length < data.events[data.events.length - 1].time) data.length = data.events[data.events.length - 1].time;
    refreshEventList();
    cutscene?.setData(data);
    seek(currentTime());
  }

  function addEvent():Void
  {
    final type:String = typeDropDown.selectedItem?.id ?? 'camera_focus';
    final event:CutsceneEventData = CutsceneData.createEvent(Math.round(currentTime() * 100) / 100, type);
    event.target = targetDropDown.selectedItem?.id ?? 'bf';
    data.events.push(event);
    commitEvents(event);
    selectEvent(selectedEventIndex);
    setStatus('Added a $type event.');
  }

  function duplicateEvent():Void
  {
    final event:Null<CutsceneEventData> = getSelectedEvent();
    if (event == null) return;
    final copy:CutsceneEventData = Reflect.copy(event);
    copy.time = event.time + Math.max(0.1, event.duration ?? 0);
    data.events.push(copy);
    commitEvents(copy);
    selectEvent(selectedEventIndex);
  }

  function deleteEvent():Void
  {
    final event:Null<CutsceneEventData> = getSelectedEvent();
    if (event == null) return;
    data.events.remove(event);
    selectedEventIndex = Std.int(Math.min(selectedEventIndex, data.events.length - 1));
    commitEvents();
    selectEvent(selectedEventIndex);
  }

  function setData(newData:CutsceneFileData):Void
  {
    data = newData;
    selectedEventIndex = data.events.length > 0 ? 0 : -1;
    refreshFileFields();
    rebuildPreview();
    refreshEventList();
    selectEvent(selectedEventIndex);
  }

  function newCutscene():Void
  {
    final fresh:CutsceneFileData = CutsceneData.createEmpty(data.song);
    fresh.stage = data.stage;
    fresh.characters = Reflect.copy(data.characters);
    setData(fresh);
    setStatus('New cutscene.');
  }

  function openCutscene():Void
  {
    FileUtil.browseForFile('Open Cutscene', [FileUtil.FILE_FILTER_JSON], function(file:funkin.util.FileUtil.SelectedFileData):Void
    {
      final loaded:Null<CutsceneFileData> = CutsceneData.parse(file?.bytes?.toString());
      if (loaded == null)
      {
        setStatus('That file is not a valid cutscene.');
        return;
      }
      lastSavedName = haxe.io.Path.withoutExtension(file.name);
      setData(loaded);
      setStatus('Opened ${file.name}.');
    });
  }

  function saveCutscene():Void
  {
    applyFileFields();
    final bytes:haxe.io.Bytes = haxe.io.Bytes.ofString(CutsceneData.serialize(data));
    FileUtil.saveFile('Save Cutscene', bytes, [FileUtil.FILE_FILTER_JSON], function(path:String):Void
    {
      setStatus('Saved to $path. Put it in data/cutscenes/ of your mod.');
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

  function makeCheck(text:String):CheckBox
  {
    final check:CheckBox = new CheckBox();
    check.text = text;
    return check;
  }

  function makeTextField(text:String):TextField
  {
    final field:TextField = new TextField();
    field.percentWidth = 100;
    field.text = text;
    return field;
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
    if (items.length > 0) dropDown.selectedIndex = 0;
    return dropDown;
  }

  static function formatNumber(value:Float, decimals:Int):String
  {
    final factor:Float = Math.pow(10, decimals);
    return Std.string(Math.round(value * factor) / factor);
  }

  override public function destroy():Void
  {
    cutscene = null;
    super.destroy();
  }
}
#end
