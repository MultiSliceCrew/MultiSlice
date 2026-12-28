package funkin.ui.debug.anim;

#if FEATURE_ANIMATION_EDITOR
import flixel.FlxSprite;
import flixel.animation.FlxAnimation;
import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxFrame;
import flixel.group.FlxGroup;
import flixel.math.FlxPoint;
import flixel.util.FlxColor;
import funkin.audio.FunkinSound;
import funkin.ui.debug.anim.CharacterDocument.CharacterSnapshot;
import funkin.data.animation.AnimationData;
import funkin.data.character.CharacterData;
import funkin.data.character.CharacterRegistry;
import funkin.data.stage.StageRegistry;
import funkin.graphics.FunkinCamera;
import funkin.input.Cursor;
import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import funkin.play.character.BaseCharacter;
import funkin.play.stage.Stage;
import funkin.ui.debug.EditorUI.EditorMenuItem;
import funkin.util.assets.FlxAnimationUtil;
import funkin.util.file.FileUtil;
import funkin.util.input.TouchGestureUtil;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.Label;
import haxe.ui.containers.HBox;
import haxe.ui.containers.dialogs.Dialogs;
import haxe.ui.containers.menus.MenuBar;
import haxe.ui.core.Component;
import haxe.ui.core.Screen;
import haxe.ui.focus.FocusManager;

enum abstract AnimationEditorSide(Int) to Int
{
  var OPPONENT;
  var GIRLFRIEND;
  var PLAYER;
}

private enum abstract ViewDrag(Int)
{
  var NOTHING;
  var PRESSED;
  var MOVE_CHARACTER;
  var PAN;
  var IGNORED;
}

/**
 * Edits the animations of a character: which frames they use, how fast they go and where each one is drawn.
 */
class AnimationEditorState extends UIState
{
  public static final DEFAULT_STAGE:String = 'mainStage';

  static final DEFAULT_CHARACTER:String = 'bf';

  static inline final MENU_HEIGHT:Int = 34;
  static inline final TRANSPORT_HEIGHT:Int = EditorToolbar.HEIGHT;
  static inline final STRIP_HEIGHT:Int = #if FEATURE_TOUCH_CONTROLS 116 #else 106 #end;
  static inline final LEFT_WIDTH:Int = 272;
  static inline final RIGHT_WIDTH:Int = 296;
  static inline final MAX_UNDO:Int = 200;
  static inline final MIN_ZOOM:Float = 0.1;
  static inline final MAX_ZOOM:Float = 12;
  static inline final REPLAY_DELAY:Float = 0.35;
  static inline final SLOP:Float = #if FEATURE_TOUCH_CONTROLS 10 #else 3 #end;

  static final STEPS:Array<Float> = [0.5, 1, 2, 5, 10, 25];
  static final SPEEDS:Array<Float> = [0.1, 0.25, 0.5, 1, 1.5, 2];

  static final HELP:String = #if FEATURE_TOUCH_CONTROLS 'Drag the character to move this animation. Drag the rest to look around, and pinch to zoom.' #else 'Drag the character or use the arrow keys to move this animation. The wheel zooms, the middle button looks around.' #end;

  public var document(default, null):Null<CharacterDocument> = null;

  public var character(default, null):Null<BaseCharacter> = null;

  public var currentName(default, null):String = '';

  /**
   * The names of the animations inside the sheet of the character.
   */
  public var prefixes(default, null):Array<String> = [];

  public var side(default, null):AnimationEditorSide = PLAYER;
  public var flipped(default, null):Bool = false;
  public var stageVisible(default, null):Bool = true;
  public var ghostVisible(default, null):Bool = true;
  public var ghostName(default, null):String = '';
  public var ghostMoves:Bool = false;
  public var showGuides:Bool = true;

  var ghost:Null<BaseCharacter> = null;
  var ghostInFront:Bool = false;
  var ghostAlpha:Float = 0.45;
  var ghostFrame:Int = 0;

  var camView:FunkinCamera;
  var camUI:FunkinCamera;
  var world:FlxGroup;
  var figures:FlxGroup;
  var stage:Null<Stage> = null;
  var stageId:String = '';
  var overlay:EditorCanvas;
  var labels:EditorLabels;
  var sheet:SpriteSheetView;
  var strip:AnimationFrameStrip;
  var menuBar:MenuBar;
  var toolbar:EditorToolbar;
  var transport:HBox;
  var transportBar:EditorToolbar;
  var frameLabel:Label;
  var statusLabel:Label;
  var list:AnimationListPanel;
  var inspector:AnimationInspector;

  var leftOpen:Bool = true;
  var rightOpen:Bool = true;
  var layoutWidth:Int = -1;
  var layoutHeight:Int = -1;
  var background:FlxColor = 0xFF7A8290;
  var stepIndex:Int = 1;
  var speedIndex:Int = 3;
  var playing:Bool = true;
  var repeat:Bool = true;
  var replayTimer:Float = 0;
  var missing:Map<String, Bool> = [];

  var undoStack:Array<CharacterSnapshot> = [];
  var redoStack:Array<CharacterSnapshot> = [];
  var lastUndoStamp:Float = -1;
  var savedSnapshot:Null<CharacterSnapshot> = null;
  var savePath:Null<String> = null;
  var copiedOffset:Null<Array<Float>> = null;

  var drag:ViewDrag = NOTHING;
  var dragButton:Int = 0;
  var overCharacter:Bool = false;
  var pressX:Float = 0;
  var pressY:Float = 0;
  var lastX:Float = 0;
  var lastY:Float = 0;
  var startOffset:Array<Float> = [0, 0];
  var pinched:Bool = false;
  var lastTap:Float = -1;

  final initialCharacter:Null<String>;

  public function new(?characterId:String)
  {
    super();
    initialCharacter = characterId;
  }

  override public function create():Void
  {
    FlxG.sound.music?.stop();
    funkin.util.system.WindowUtil.setWindowTitle('MultiSlice Animation Editor');

    camView = new FunkinCamera('animationView');
    camView.bgColor = background;
    camUI = new FunkinCamera('animationUI');
    camUI.bgColor.alpha = 0;
    FlxG.cameras.reset(camView);
    FlxG.cameras.add(camUI, false);
    FlxG.cameras.setDefaultDrawTarget(camView, true);

    world = new FlxGroup();
    add(world);
    figures = new FlxGroup();
    add(figures);
    sheet = new SpriteSheetView(this);
    sheet.visible = false;
    add(sheet);
    overlay = new EditorCanvas();
    overlay.cameras = [camUI];
    add(overlay);
    labels = new EditorLabels();
    labels.cameras = [camUI];
    add(labels);
    strip = new AnimationFrameStrip(this, camUI);
    add(strip);

    super.create();
    root.cameras = [camUI];
    root.scrollFactor.set();

    buildMenuBar();
    buildToolbar();
    buildTransport();
    list = new AnimationListPanel(this, LEFT_WIDTH);
    place(list.dock);
    inspector = new AnimationInspector(this, RIGHT_WIDTH);
    place(inspector.dock);
    layout();

    loadStage(DEFAULT_STAGE);
    final ids:Array<String> = CharacterRegistry.instance.listEntryIds();
    final first:Null<String> = initialCharacter ?? (ids.contains(DEFAULT_CHARACTER) ? DEFAULT_CHARACTER : ids[0]);
    if (first != null) loadCharacter(first);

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

  inline function viewLeft():Float return leftOpen ? LEFT_WIDTH : 0;

  inline function viewTop():Float return MENU_HEIGHT + EditorToolbar.HEIGHT;

  inline function viewWidth():Float return FlxG.width - viewLeft() - (rightOpen ? RIGHT_WIDTH : 0);

  inline function viewHeight():Float return FlxG.height - viewTop() - TRANSPORT_HEIGHT - STRIP_HEIGHT;

  function layout():Void
  {
    final resized:Bool = layoutWidth != -1;
    layoutWidth = FlxG.width;
    layoutHeight = FlxG.height;
    menuBar.width = toolbar.width = transport.width = FlxG.width;
    toolbar.top = MENU_HEIGHT;
    transport.top = FlxG.height - STRIP_HEIGHT - TRANSPORT_HEIGHT;
    strip.y = FlxG.height - STRIP_HEIGHT;
    strip.width = FlxG.width;
    strip.height = STRIP_HEIGHT;
    list.dock.hidden = !leftOpen;
    inspector.dock.hidden = !rightOpen;
    list.dock.top = inspector.dock.top = viewTop();
    list.dock.height = inspector.dock.height = viewHeight();
    inspector.dock.left = FlxG.width - RIGHT_WIDTH;
    if (resized) focusView();
  }

  function buildMenuBar():Void
  {
    menuBar = new MenuBar();
    menuBar.addClass('chartMenubar');
    menuBar.height = MENU_HEIGHT;
    menuBar.addComponent(EditorUI.menu('File', [
      {text: 'Save', shortcut: 'Ctrl+S', action: () -> save(false)},
      {text: 'Save As...', shortcut: 'Ctrl+Shift+S', action: () -> save(true)},
      {text: 'Save Only the Offsets...', action: saveOffsets},
      null,
      {text: 'Cut a Sheet into Frames...', action: importSheet},
      {text: 'Save the XML of That Sheet...', action: () -> sheet.saveXml(setStatus)},
      null,
      {text: 'Exit', shortcut: 'Esc', action: exitEditor}
    ]));
    menuBar.addComponent(EditorUI.menu('Edit', [
      {text: 'Undo', shortcut: 'Ctrl+Z', action: undo},
      {text: 'Redo', shortcut: 'Ctrl+Y', action: redo},
      null,
      {text: 'Copy Offset', shortcut: 'Ctrl+C', action: copyOffset},
      {text: 'Paste Offset', shortcut: 'Ctrl+V', action: pasteOffset},
      {text: 'Paste Offset in Every Animation', action: pasteOffsetEverywhere},
      {text: 'Give It to the Miss Too', action: offsetToMiss},
      null,
      {text: 'Duplicate Animation', shortcut: 'Ctrl+D', action: duplicateAnimation},
      {text: 'Delete Animation', shortcut: 'Delete', action: deleteAnimation}
    ]));
    menuBar.addComponent(EditorUI.menu('Playback', [
      {text: 'Play / Pause', shortcut: 'Space', action: togglePlaying},
      {text: 'From the Start', shortcut: 'Enter', action: replay},
      {text: 'Previous Frame', shortcut: ',', action: () -> stepFrame(-1)},
      {text: 'Next Frame', shortcut: '.', action: () -> stepFrame(1)},
      null,
      {text: 'Previous Animation', shortcut: 'Q', action: () -> stepAnimation(-1)},
      {text: 'Next Animation', shortcut: 'E', action: () -> stepAnimation(1)}
    ]));
    menuBar.addComponent(EditorUI.menu('View', [
      {text: 'Character', shortcut: '1', action: () -> setSheetView(false)},
      {text: 'Sheet', shortcut: '2', action: () -> setSheetView(true)},
      null,
      {text: 'Focus', shortcut: 'R', action: focusView},
      {text: 'Zoom In', shortcut: '+', action: () -> zoomBy(1.25)},
      {text: 'Zoom Out', shortcut: '-', action: () -> zoomBy(0.8)},
      null,
      {text: 'Ghost', shortcut: 'O', action: () -> setGhost(!ghostVisible)},
      {text: 'Stage', shortcut: 'B', action: () -> setStageVisible(!stageVisible)},
      {text: 'Guides', shortcut: 'G', action: toggleGuides},
      {text: 'Flip', shortcut: 'F', action: () -> setFlipped(!flipped)},
      {text: 'Panels', shortcut: 'Tab', action: togglePanels}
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
    toolbar.addButton('save', 'Save the character (Ctrl+S)', () -> save(false));
    toolbar.addRule();
    toolbar.addButton('undo', 'Undo (Ctrl+Z)', undo, () -> undoStack.length > 0);
    toolbar.addButton('redo', 'Redo (Ctrl+Y)', redo, () -> redoStack.length > 0);
    toolbar.addRule();
    toolbar.addButton('copy', 'Copy the offset (Ctrl+C)', copyOffset, hasAnimation);
    toolbar.addButton('paste', 'Paste the offset (Ctrl+V)', pasteOffset, () -> hasAnimation() && copiedOffset != null);
    toolbar.addRule();
    toolbar.addButton('new', 'Add an animation', () -> openAddMenu(LEFT_WIDTH, viewTop() + 8));
    toolbar.addButton('duplicate', 'Duplicate the animation (Ctrl+D)', duplicateAnimation, hasAnimation);
    toolbar.addButton('trash', 'Delete the animation (Delete)', deleteAnimation, hasAnimation);
    toolbar.addRule();
    toolbar.addStepper('magnet', 'How much the arrows move. Click to go back to 1.', () -> EditorUI.formatNumber(STEPS[stepIndex], 1), () -> changeStep(-1),
      () -> changeStep(1), () -> stepIndex = 1);
    toolbar.addStepper('search', 'Zoom. Click to fit the character (R).', () -> '${Math.round(camView.zoom * 100)}%', () -> zoomBy(0.8), () -> zoomBy(1.25), focusView);
    toolbar.addRule();
    toolbar.addToggle('onion', 'Ghost of another pose (O)', () -> ghostVisible, setGhost);
    toolbar.addToggle('stage', 'Stage (B)', () -> stageVisible, setStageVisible);
    toolbar.addToggle('fit', 'Box, feet and camera (G)', () -> showGuides, _ -> toggleGuides());
    toolbar.addToggle('flip', 'Flip (F)', () -> flipped, setFlipped);
    toolbar.addRule();
    toolbar.addToggle('sheet', 'See the whole sheet (2)', () -> sheet.visible, setSheetView);
    toolbar.addSpace();
    toolbar.addToggle('panel-left', 'Animations panel', () -> leftOpen, _ -> togglePanel(true));
    toolbar.addToggle('panel-right', 'Settings panel', () -> rightOpen, _ -> togglePanel(false));
    place(toolbar);
  }

  function buildTransport():Void
  {
    transport = new HBox();
    transport.styleNames = 'chartPlaybar';
    transport.height = TRANSPORT_HEIGHT;
    transport.customStyle.paddingLeft = 12;
    transport.customStyle.paddingRight = 8;
    transport.customStyle.horizontalSpacing = 8;

    frameLabel = EditorUI.label('', 236);
    frameLabel.verticalAlign = 'center';
    transport.addComponent(frameLabel);

    transportBar = new EditorToolbar(false);
    transportBar.verticalAlign = 'center';
    transportBar.addButton('restart', 'From the start (Enter)', replay);
    transportBar.addButton('left', 'Previous frame (,)', () -> stepFrame(-1));
    transportBar.addChanging(() -> playing ? 'pause' : 'play', 'Play or pause (Space)', togglePlaying);
    transportBar.addButton('right', 'Next frame (.)', () -> stepFrame(1));
    transportBar.addToggle('loop', 'Repeat it (L)', () -> repeat, value -> repeat = value);
    transportBar.addStepper('clock', 'Speed. Click to go back to 1x.', () -> '${SPEEDS[speedIndex]}x', () -> changeSpeed(-1), () -> changeSpeed(1), () -> changeSpeed(3 - speedIndex));
    transport.addComponent(transportBar);

    statusLabel = EditorUI.label('');
    statusLabel.percentWidth = 100;
    statusLabel.verticalAlign = 'center';
    statusLabel.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    transport.addComponent(statusLabel);
    place(transport);
  }

  public function setStatus(text:String):Void
  {
    if (statusLabel != null && statusLabel.text != text) statusLabel.text = text;
  }

  public function overUI(x:Float, y:Float):Bool return EditorUI.popupOpen || Screen.instance.hasSolidComponentUnderPoint(x, y);

  public function canEdit():Bool return !funkin.util.haxeui.HaxeUIUtil.isModalDialogOpen();

  function hasAnimation():Bool return current() != null;

  function current():Null<AnimationData> return document?.find(currentName);

  public function loadStage(id:String):Void
  {
    if (id == stageId && stage != null) return;
    var next:Null<Stage> = null;
    try
    {
      next = StageRegistry.instance.fetchEntry(id);
      if (next != null)
      {
        next.revive();
        final event:ScriptEvent = ScriptEvent.get(CREATE);
        ScriptEventDispatcher.callEvent(next, event);
        event.finish();
      }
    }
    catch (e:Dynamic)
    {
      next = null;
    }
    if (next == null)
    {
      setStatus('Could not load the stage "$id".');
      return;
    }
    if (stage != null)
    {
      world.remove(stage, true);
      stage.kill();
    }
    stage = next;
    stageId = id;
    world.add(next);
    world.visible = stageVisible;
    if (character != null)
    {
      placeFigure(character);
      if (ghost != null) placeFigure(ghost);
      focusView();
    }
  }

  function stagePosition():{x:Float, y:Float, scale:Float}
  {
    @:privateAccess
    final places = stage?._data?.characters;
    final spot = switch (side)
    {
      case OPPONENT: places?.dad;
      case GIRLFRIEND: places?.gf;
      default: places?.bf;
    };
    if (spot == null || spot.position == null || spot.position.length < 2) return {x: 640, y: 700, scale: 1};
    return {x: spot.position[0], y: spot.position[1], scale: spot.scale ?? 1.0};
  }

  function placeFigure(figure:BaseCharacter):Void
  {
    final data:Null<CharacterData> = document?.data;
    if (data == null) return;
    final playing:String = figure.getCurrentAnimation();
    figure.globalOffsets = [data.offsets[0], data.offsets[1]];
    final rest:Null<String> = figure.hasAnimation('idle') ? 'idle' : (figure.hasAnimation('danceLeft') ? 'danceLeft' : null);
    if (rest != null) figure.playAnimation(rest, true);
    final spot = stagePosition();
    final size:Float = (data.scale ?? 1) * spot.scale;
    figure.scale.set(size, size);
    figure.updateHitbox();
    figure.x = spot.x - figure.characterOrigin.x;
    figure.y = spot.y - figure.characterOrigin.y;
    figure.setScale(size);
    figure.isPixel = data.isPixel == true;
    figure.antialiasing = !figure.isPixel;
    figure.flipX = (data.flipX == true) != (side == PLAYER) != flipped;
    if (playing != null && figure.hasAnimation(playing)) figure.playAnimation(playing, true);
  }

  public function askCharacter(id:String):Void
  {
    if (document != null && document.id == id) return;
    unlessUnsaved(() -> loadCharacter(id), () -> list.refresh(true));
  }

  function makeFigure(id:String):Null<BaseCharacter>
  {
    try
    {
      final figure:Null<BaseCharacter> = CharacterRegistry.instance.fetchEntry(id, {debug: true});
      if (figure == null || figure.frames == null) return null;
      figure.skipDance = true;
      figure.shouldBop = false;
      if (figure.anim != null) figure.anim.autoCrossfade = 0;
      return figure;
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  function loadCharacter(id:String):Void
  {
    final next:Null<BaseCharacter> = makeFigure(id);
    if (next == null)
    {
      setStatus('Could not load the character "$id".');
      list.refresh(true);
      return;
    }
    for (old in [character, ghost])
    {
      if (old == null) continue;
      figures.remove(old, true);
      old.destroy();
    }
    character = next;
    document = new CharacterDocument(id, next._data);
    prefixes = listPrefixes(next);
    ghost = makeFigure(id);
    if (ghost != null) ghost.useRenderTexture = true;
    undoStack = [];
    redoStack = [];
    savePath = null;
    savedSnapshot = document.snapshot();
    flipped = false;
    side = guessSide(id, document.data);
    orderFigures();

    missing.clear();
    for (animation in document.animations)
      if (!next.hasAnimation(animation.name)) missing.set(animation.name, true);
    currentName = '';
    ghostName = pickRest();
    placeFigure(next);
    if (ghost != null) placeFigure(ghost);
    list.refresh(true);
    choose(pickRest());
    applyGhost();
    sheet.showCharacter(next);
    focusView();
    setStatus(missing.iterator().hasNext() ? 'Some animations have no frames in the sheet. They are in red.' : HELP);
  }

  static function guessSide(id:String, data:CharacterData):AnimationEditorSide
  {
    if (~/^(gf|nene)/.match(id)) return GIRLFRIEND;
    return data.flipX == true ? PLAYER : OPPONENT;
  }

  function pickRest():String
  {
    final wanted:Array<String> = [document.data.startingAnimation ?? 'idle', 'idle', 'danceLeft', 'danceRight'];
    for (name in wanted)
      if (document.find(name) != null && !isMissing(name)) return name;
    return document.animations.length > 0 ? document.animations[0].name : '';
  }

  function orderFigures():Void
  {
    for (figure in [character, ghost]) if (figure != null) figures.remove(figure, true);
    final order:Array<Null<BaseCharacter>> = ghostInFront ? [character, ghost] : [ghost, character];
    for (figure in order) if (figure != null) figures.add(figure);
  }

  static function listPrefixes(figure:BaseCharacter):Array<String>
  {
    final result:Array<String> = [];
    if (figure.isAnimate)
    {
      for (label in figure.anim.getFrameLabels()) if (!result.contains(label)) result.push(label);
      for (symbol in figure.anim.listSymbols()) if (!result.contains(symbol)) result.push(symbol);
    }
    final digits:EReg = ~/\d+$/;
    for (frame in figure.frames.frames)
    {
      if (frame == null || frame.name == null) continue;
      final name:String = digits.replace(frame.name, '');
      if (name != '' && !result.contains(name)) result.push(name);
    }
    return EditorUI.sorted(result);
  }

  static function addTo(figure:BaseCharacter, animation:AnimationData):Void
  {
    final kind:Null<String> = animation.renderType;
    final atlas:Bool = kind == 'animateatlas' || (kind != 'sparrow' && (figure.renderType == AnimateAtlas || figure.renderType == MultiAnimateAtlas));
    if (atlas) FlxAnimationUtil.addTextureAtlasAnimation(figure, animation);
    else
      FlxAnimationUtil.addAtlasAnimation(figure, animation);
    figure.setAnimationOffsets(animation.name, animation.offsets[0], animation.offsets[1]);
  }

  /**
   * Makes the animations of the sprites again from the data.
   */
  function rebuild(?only:String):Void
  {
    for (figure in [character, ghost])
    {
      if (figure == null) continue;
      if (only == null)
      {
        for (name in figure.animation.getNameList().copy()) figure.animation.remove(name);
        figure.animationOffsets.clear();
        for (animation in document.animations) addTo(figure, animation);
        continue;
      }
      if (figure.hasAnimation(only)) figure.animation.remove(only);
      final animation:Null<AnimationData> = document.find(only);
      if (animation != null) addTo(figure, animation);
    }
    missing.clear();
    for (animation in document.animations)
      if (!character.hasAnimation(animation.name)) missing.set(animation.name, true);
  }

  public function isMissing(name:String):Bool return missing.exists(name);

  /**
   * What is wrong with the chosen animation, or nothing.
   */
  public function problem():String
  {
    final animation:Null<AnimationData> = current();
    if (animation == null) return document == null ? '' : 'Add an animation to start.';
    if (!isMissing(animation.name)) return '';
    return animation.prefix == null || animation.prefix == '' ? 'Choose which frames of the sheet it uses.' : 'The sheet has no frames called "${animation.prefix}"' + (animation.frameIndices.length > 0 ? ' with those numbers.' : '.');
  }

  public function emptyReason():String
  {
    return document == null ? 'Choose a character at the left' : (problem() == '' ? 'No frames' : problem());
  }

  public function currentPlaying():Null<FlxAnimation>
  {
    return character == null || isMissing(currentName) ? null : character.animation.curAnim;
  }

  public function choose(name:String):Void
  {
    if (document == null || document.find(name) == null) return;
    currentName = name;
    replayTimer = 0;
    playCurrent(true);
    list.refresh();
    inspector.refresh();
    if (sheet.visible) sheet.focusFrames();
  }

  function playCurrent(restart:Bool, frame:Int = 0):Void
  {
    if (character == null || isMissing(currentName)) return;
    character.canPlayOtherAnims = true;
    character.playAnimation(currentName, restart);
    final animation:Null<FlxAnimation> = character.animation.curAnim;
    if (animation == null) return;
    if (frame > 0) animation.curFrame = Std.int(Math.min(frame, animation.numFrames - 1));
    animation.paused = !playing;
  }

  function replay():Void
  {
    playing = true;
    playCurrent(true);
  }

  function togglePlaying():Void
  {
    playing = !playing;
    final animation:Null<FlxAnimation> = currentPlaying();
    if (animation == null) return;
    if (playing && animation.finished) playCurrent(true);
    else
      animation.paused = !playing;
  }

  function stepFrame(by:Int):Void
  {
    final animation:Null<FlxAnimation> = currentPlaying();
    if (animation == null) return;
    goToFrame((animation.curFrame + by + animation.numFrames) % animation.numFrames);
  }

  public function goToFrame(index:Int):Void
  {
    final animation:Null<FlxAnimation> = currentPlaying();
    if (animation == null) return;
    playing = false;
    if (animation.finished) playCurrent(true);
    final playingNow:FlxAnimation = character.animation.curAnim;
    playingNow.paused = true;
    if (playingNow.curFrame != index) playingNow.curFrame = index;
  }

  function stepAnimation(by:Int):Void
  {
    if (document == null || document.animations.length == 0) return;
    final names:Array<String> = [for (animation in document.animations) animation.name];
    final index:Int = names.indexOf(currentName);
    choose(names[(index + by + names.length) % names.length]);
  }

  function changeStep(by:Int):Void
  {
    stepIndex = Std.int(Math.max(0, Math.min(STEPS.length - 1, stepIndex + by)));
  }

  function changeSpeed(by:Int):Void
  {
    speedIndex = Std.int(Math.max(0, Math.min(SPEEDS.length - 1, speedIndex + by)));
  }

  public function setSide(value:AnimationEditorSide):Void
  {
    side = value;
    replaceFigures();
  }

  public function setFlipped(value:Bool):Void
  {
    if (flipped == value) return;
    flipped = value;
    replaceFigures();
  }

  function replaceFigures():Void
  {
    if (character == null) return;
    placeFigure(character);
    if (ghost != null) placeFigure(ghost);
    playCurrent(true);
    applyGhost();
    focusView();
    list.refreshView();
  }

  public function setStageVisible(value:Bool):Void
  {
    stageVisible = value;
    world.visible = value && !sheet.visible;
    list?.refreshView();
  }

  public function setBackground(color:FlxColor):Void
  {
    background = color;
    camView.bgColor = color;
    if (stageVisible) setStageVisible(false);
  }

  function toggleGuides():Void
  {
    showGuides = !showGuides;
    list.refreshView();
  }

  public function setGhost(value:Bool):Void
  {
    ghostVisible = value;
    applyGhost();
    list?.refreshView();
  }

  public function setGhostInFront(value:Bool):Void
  {
    ghostInFront = value;
    orderFigures();
  }

  public function setGhostAlpha(value:Float):Void
  {
    ghostAlpha = value;
    if (ghost != null) ghost.alpha = value;
  }

  public function setGhostAnimation(name:String):Void
  {
    if (name == '' || name == ghostName) return;
    ghostName = name;
    ghostFrame = 0;
    applyGhost();
  }

  public function freezeGhost():Void
  {
    final animation:Null<FlxAnimation> = currentPlaying();
    if (animation == null) return;
    ghostName = currentName;
    ghostFrame = animation.curFrame;
    ghostVisible = true;
    applyGhost();
    list.refresh();
  }

  function applyGhost():Void
  {
    if (ghost == null) return;
    ghost.visible = ghostVisible && !isMissing(ghostName);
    ghost.alpha = ghostAlpha;
    if (!ghost.visible || document.find(ghostName) == null) return;
    ghost.canPlayOtherAnims = true;
    ghost.playAnimation(ghostName, true);
    final animation:Null<FlxAnimation> = ghost.animation.curAnim;
    if (animation == null) return;
    animation.curFrame = Std.int(Math.min(ghostFrame, animation.numFrames - 1));
    animation.paused = !ghostMoves;
  }

  function pushUndo(force:Bool = false, ?before:CharacterSnapshot):Void
  {
    if (document == null) return;
    final now:Float = haxe.Timer.stamp();
    if (!force && lastUndoStamp >= 0 && now - lastUndoStamp < 0.6)
    {
      lastUndoStamp = now;
      return;
    }
    lastUndoStamp = now;
    final snapshot:CharacterSnapshot = before ?? document.snapshot();
    if (undoStack.length > 0 && undoStack[undoStack.length - 1].text == snapshot.text) return;
    undoStack.push(snapshot);
    if (undoStack.length > MAX_UNDO) undoStack.shift();
    redoStack = [];
  }

  function undo():Void
  {
    if (document == null || undoStack.length == 0) return;
    redoStack.push(document.snapshot());
    restore(undoStack.pop());
  }

  function redo():Void
  {
    if (document == null || redoStack.length == 0) return;
    undoStack.push(document.snapshot());
    restore(redoStack.pop());
  }

  function restore(snapshot:CharacterSnapshot):Void
  {
    final frame:Int = currentPlaying()?.curFrame ?? 0;
    lastUndoStamp = -1;
    document.restore(snapshot);
    rebuild();
    placeFigure(character);
    if (ghost != null) placeFigure(ghost);
    if (document.find(currentName) == null) currentName = pickRest();
    if (document.find(ghostName) == null) ghostName = pickRest();
    playCurrent(true, frame);
    applyGhost();
    list.refresh();
    inspector.refresh();
  }

  /**
   * Changes the chosen animation and shows it again from the same frame.
   */
  public function edit(change:AnimationData->Void):Void
  {
    final animation:Null<AnimationData> = current();
    if (animation == null) return;
    final before:CharacterSnapshot = document.snapshot();
    change(animation);
    if (document.sameAs(before)) return;
    pushUndo(false, before);
    final frame:Int = currentPlaying()?.curFrame ?? 0;
    rebuild(animation.name);
    playCurrent(true, frame);
    if (ghostName == animation.name) applyGhost();
    list.refresh();
    inspector.refresh();
  }

  public function editCharacter(change:CharacterData->Void):Void
  {
    if (document == null) return;
    final before:CharacterSnapshot = document.snapshot();
    change(document.data);
    if (document.sameAs(before)) return;
    pushUndo(false, before);
    final frame:Int = currentPlaying()?.curFrame ?? 0;
    placeFigure(character);
    if (ghost != null) placeFigure(ghost);
    playCurrent(true, frame);
    applyGhost();
    inspector.refresh();
  }

  public function renameAnimation(name:String):Void
  {
    final animation:Null<AnimationData> = current();
    if (animation == null || name == '' || name == animation.name) return;
    if (document.find(name) != null)
    {
      setStatus('There is already an animation called "$name".');
      return;
    }
    pushUndo();
    final before:String = animation.name;
    animation.name = name;
    if (document.data.startingAnimation == before) document.data.startingAnimation = name;
    if (ghostName == before) ghostName = name;
    currentName = name;
    rebuild(before);
    rebuild(name);
    playCurrent(true);
    applyGhost();
    list.refresh();
    inspector.refresh();
  }

  public function setPrefix(prefix:String):Void
  {
    if (prefix == '' || current()?.prefix == prefix) return;
    edit(animation ->
    {
      animation.prefix = prefix;
      animation.frameIndices = [];
      if (character.isAnimate && animation.renderType != 'sparrow') animation.animType = character.anim.hasFrameLabel(prefix) ? 'framelabel' : 'symbol';
    });
  }

  public function setIndices(text:String):Void
  {
    final indices:Null<Array<Int>> = CharacterDocument.parseIndices(text);
    if (indices == null)
    {
      setStatus('Write the frames like 0-5, 8, 10');
      return;
    }
    if (current() == null || current().frameIndices.join(',') == indices.join(',')) return;
    edit(animation -> animation.frameIndices = indices);
  }

  /**
   * Moves the chosen animation. `null` keeps a side as it is.
   */
  public function setOffset(x:Null<Float>, y:Null<Float>, record:Bool = true):Void
  {
    final animation:Null<AnimationData> = current();
    if (animation == null) return;
    final next:Array<Float> = [x ?? animation.offsets[0], y ?? animation.offsets[1]];
    if (next[0] == animation.offsets[0] && next[1] == animation.offsets[1]) return;
    if (record) pushUndo();
    animation.offsets = next;
    for (figure in [character, ghost])
    {
      if (figure == null || !figure.hasAnimation(animation.name)) continue;
      figure.setAnimationOffsets(animation.name, next[0], next[1]);
      if (figure.getCurrentAnimation() == animation.name) figure.animOffsets = next.copy();
    }
    list.refresh();
    inspector.refresh();
  }

  /**
   * Moves the chosen animation in steps, to where it is seen going.
   */
  public function nudge(x:Int, y:Int, record:Bool = true):Void
  {
    final animation:Null<AnimationData> = current();
    if (animation == null) return;
    final step:Float = STEPS[stepIndex] * (FlxG.keys.pressed.SHIFT ? 10 : 1);
    setOffset(animation.offsets[0] - x * step, animation.offsets[1] - y * step, record);
  }

  public function copyOffset():Void
  {
    final animation:Null<AnimationData> = current();
    if (animation == null) return;
    copiedOffset = animation.offsets.copy();
    setStatus('Copied ${EditorUI.formatNumber(copiedOffset[0], 1)}, ${EditorUI.formatNumber(copiedOffset[1], 1)}');
  }

  public function pasteOffset():Void
  {
    if (copiedOffset != null) setOffset(copiedOffset[0], copiedOffset[1]);
  }

  function pasteOffsetEverywhere():Void
  {
    if (copiedOffset == null || document == null) return;
    pushUndo(true);
    for (animation in document.animations) animation.offsets = copiedOffset.copy();
    rebuild();
    playCurrent(true);
    applyGhost();
    list.refresh();
    inspector.refresh();
  }

  function offsetToMiss():Void
  {
    final animation:Null<AnimationData> = current();
    final miss:Null<AnimationData> = animation == null ? null : document.find('${animation.name}miss');
    if (miss == null)
    {
      setStatus('This animation has no miss.');
      return;
    }
    pushUndo(true);
    miss.offsets = animation.offsets.copy();
    rebuild(miss.name);
    list.refresh();
    setStatus('${miss.name} has the same offset now.');
  }

  public function openAddMenu(x:Float, y:Float):Void
  {
    if (document == null) return;
    final items:Array<Null<EditorMenuItem>> = [];
    for (name in CharacterDocument.KNOWN_NAMES)
      if (document.find(name) == null) items.push({text: name, action: () -> addAnimation(name)});
    if (items.length > 14) items.resize(14);
    if (items.length > 0) items.push(null);
    items.push({text: 'Another Name', action: () -> addAnimation(document.freeName('animation'))});
    EditorUI.popup(items, x, y).cameras = [camUI];
  }

  function addAnimation(name:String):Void
  {
    pushUndo(true);
    final prefix:Null<String> = CharacterDocument.guessPrefix(name, prefixes);
    final animation:AnimationData = cast {
      name: name,
      prefix: prefix ?? '',
      offsets: ([0.0, 0.0] : Array<Float>),
      frameRate: 24,
      looped: false,
      flipX: false,
      flipY: false,
      frameIndices: ([] : Array<Int>)
    };
    if (prefix != null && character.isAnimate) animation.animType = character.anim.hasFrameLabel(prefix) ? 'framelabel' : 'symbol';
    document.animations.push(animation);
    rebuild(name);
    choose(name);
    setStatus(prefix == null ? 'Added $name. Choose which frames of the sheet it uses.' : 'Added $name with the frames of "$prefix".');
  }

  public function duplicateAnimation():Void
  {
    final animation:Null<AnimationData> = current();
    if (animation == null) return;
    pushUndo(true);
    final copy:AnimationData = Reflect.copy(animation);
    copy.name = document.freeName('${animation.name}-alt');
    copy.offsets = animation.offsets.copy();
    copy.frameIndices = animation.frameIndices.copy();
    document.animations.insert(document.animations.indexOf(animation) + 1, copy);
    rebuild(copy.name);
    choose(copy.name);
    setStatus('Made ${copy.name}.');
  }

  public function deleteAnimation():Void
  {
    final animation:Null<AnimationData> = current();
    if (animation == null) return;
    pushUndo(true);
    final index:Int = document.animations.indexOf(animation);
    document.animations.remove(animation);
    rebuild(animation.name);
    if (ghostName == animation.name) ghostName = document.animations.length > 0 ? pickRest() : '';
    applyGhost();
    currentName = '';
    final next:Null<AnimationData> = document.animations[Std.int(Math.min(index, document.animations.length - 1))];
    if (next != null) choose(next.name);
    else
    {
      list.refresh();
      inspector.refresh();
    }
    setStatus('Deleted ${animation.name}.');
  }

  public function moveAnimation(by:Int):Void
  {
    final animation:Null<AnimationData> = current();
    if (animation == null) return;
    final index:Int = document.animations.indexOf(animation);
    final target:Int = index + by;
    if (target < 0 || target >= document.animations.length) return;
    pushUndo(true);
    document.animations.remove(animation);
    document.animations.insert(target, animation);
    list.refresh();
  }

  /**
   * The numbers of the frames that the chosen animation uses, counted from the first one of its name in the sheet.
   */
  function usedIndices():Array<Int>
  {
    final animation:Null<AnimationData> = current();
    if (animation == null) return [];
    if (animation.frameIndices.length > 0) return animation.frameIndices.copy();
    return [for (index in 0...currentPlaying()?.numFrames ?? 0) index];
  }

  public function openFrameMenu(index:Int, x:Float, y:Float):Void
  {
    final used:Array<Int> = usedIndices();
    if (index < 0 || index >= used.length) return;
    function apply(change:Array<Int>->Void):Void->Void
    {
      return () ->
      {
        final next:Array<Int> = used.copy();
        change(next);
        if (next.length > 0) edit(animation -> animation.frameIndices = next);
        goToFrame(Std.int(Math.min(index, next.length - 1)));
      };
    }
    EditorUI.popup([
      {text: 'Repeat This Frame', action: apply(frames -> frames.insert(index, used[index]))},
      {text: 'Remove This Frame', action: used.length > 1 ? apply(frames -> frames.splice(index, 1)) : null},
      null,
      {text: 'Move Before', action: index > 0 ? apply(frames -> swapFrames(frames, index, index - 1)) : null},
      {text: 'Move After', action: index < used.length - 1 ? apply(frames -> swapFrames(frames, index, index + 1)) : null},
      null,
      {text: 'Start Here', action: index > 0 ? apply(frames -> frames.splice(0, index)) : null},
      {text: 'End Here', action: index < used.length - 1 ? apply(frames -> frames.splice(index + 1, frames.length)) : null},
      {text: 'Use Every Frame Again', action: current().frameIndices.length > 0 ? () -> edit(animation -> animation.frameIndices = []) : null},
      null,
      {text: 'Use as the Ghost', action: freezeGhost}
    ], x, y).cameras = [camUI];
  }

  static function swapFrames(frames:Array<Int>, a:Int, b:Int):Void
  {
    final kept:Int = frames[a];
    frames[a] = frames[b];
    frames[b] = kept;
  }

  function setSheetView(value:Bool):Void
  {
    if (character == null || sheet.visible == value) return;
    sheet.setOpen(value);
    figures.visible = !value;
    world.visible = stageVisible && !value;
    if (value) sheet.fit(viewWidth(), viewHeight());
    focusView();
  }

  function focusView():Void
  {
    if (camView == null || character == null) return;
    if (sheet.visible)
    {
      lookAt(sheet.centerX(), sheet.centerY(), sheet.fittingZoom(viewWidth(), viewHeight()));
      return;
    }
    final tall:Float = Math.max(50, character.height);
    final zoom:Float = Math.max(MIN_ZOOM, Math.min(4, viewHeight() * 0.62 / tall));
    lookAt(character.x + character.width / 2, character.y + character.height / 2, zoom);
  }

  function lookAt(x:Float, y:Float, zoom:Float):Void
  {
    camView.zoom = zoom;
    camView.scroll.x = x - FlxG.width / 2 - (viewLeft() + viewWidth() / 2 - FlxG.width / 2) / zoom;
    camView.scroll.y = y - FlxG.height / 2 - (viewTop() + viewHeight() / 2 - FlxG.height / 2) / zoom;
  }

  public inline function screenX(x:Float):Float return (x - camView.scroll.x - FlxG.width / 2) * camView.zoom + FlxG.width / 2;

  public inline function screenY(y:Float):Float return (y - camView.scroll.y - FlxG.height / 2) * camView.zoom + FlxG.height / 2;

  public inline function worldX(x:Float):Float return (x - FlxG.width / 2) / camView.zoom + camView.scroll.x + FlxG.width / 2;

  public inline function worldY(y:Float):Float return (y - FlxG.height / 2) / camView.zoom + camView.scroll.y + FlxG.height / 2;

  function zoomBy(ratio:Float):Void
  {
    zoomAt(viewLeft() + viewWidth() / 2, viewTop() + viewHeight() / 2, ratio);
  }

  function zoomAt(x:Float, y:Float, ratio:Float):Void
  {
    final keepX:Float = worldX(x);
    final keepY:Float = worldY(y);
    camView.zoom = Math.max(MIN_ZOOM, Math.min(MAX_ZOOM, camView.zoom * ratio));
    camView.scroll.x += keepX - worldX(x);
    camView.scroll.y += keepY - worldY(y);
  }

  /**
   * Where the picture of a figure is drawn in the stage, with its offsets.
   */
  function pictureOf(figure:BaseCharacter):{x:Float, y:Float, width:Float, height:Float}
  {
    final width:Float = figure.frameWidth * Math.abs(figure.scale.x);
    final height:Float = figure.frameHeight * Math.abs(figure.scale.y);
    final offsets:Array<Float> = figure.animOffsets;
    return {
      x: figure.x - figure.offset.x + figure.origin.x - figure.origin.x * Math.abs(figure.scale.x) - (offsets[0] - figure.globalOffsets[0]) * figure.scale.x,
      y: figure.y - figure.offset.y + figure.origin.y - figure.origin.y * Math.abs(figure.scale.y) - (offsets[1] - figure.globalOffsets[1]) * figure.scale.y,
      width: width,
      height: height
    };
  }

  function insideView(x:Float, y:Float):Bool
  {
    return x >= viewLeft() && x < viewLeft() + viewWidth() && y >= viewTop() && y < viewTop() + viewHeight() && !overUI(x, y);
  }

  function handlePointer():Void
  {
    final x:Float = FlxG.mouse.gameX;
    final y:Float = FlxG.mouse.gameY;
    if (handlePinch()) return;
    if (drag == NOTHING)
    {
      if (!canEdit() || !insideView(x, y)) return;
      #if FLX_MOUSE
      if (FlxG.mouse.wheel != 0) zoomAt(x, y, FlxG.mouse.wheel > 0 ? 1.12 : 1 / 1.12);
      #end
      dragButton = FlxG.mouse.justPressed ? 1 : (FlxG.mouse.justPressedMiddle ? 2 : (FlxG.mouse.justPressedRight ? 3 : 0));
      if (dragButton == 0) return;
      pressX = lastX = x;
      pressY = lastY = y;
      drag = PRESSED;
      overCharacter = false;
      if (dragButton == 1 && !sheet.visible && character != null && hasAnimation())
      {
        final box = pictureOf(character);
        final wx:Float = worldX(x);
        final wy:Float = worldY(y);
        overCharacter = wx >= box.x && wx < box.x + box.width && wy >= box.y && wy < box.y + box.height;
        startOffset = current().offsets.copy();
      }
      return;
    }

    final down:Bool = switch (dragButton)
    {
      case 1: FlxG.mouse.pressed;
      case 2: FlxG.mouse.pressedMiddle;
      default: FlxG.mouse.pressedRight;
    };
    if (!down)
    {
      if (drag == PRESSED) tap(x, y);
      drag = NOTHING;
      return;
    }
    if (drag == PRESSED && Math.abs(x - pressX) + Math.abs(y - pressY) > SLOP)
    {
      drag = overCharacter ? MOVE_CHARACTER : PAN;
      if (drag == MOVE_CHARACTER) pushUndo(true);
    }
    switch (drag)
    {
      case MOVE_CHARACTER:
        final scaleX:Float = Math.max(0.01, Math.abs(character.scale.x)) * camView.zoom;
        final scaleY:Float = Math.max(0.01, Math.abs(character.scale.y)) * camView.zoom;
        final step:Float = FlxG.keys.pressed.CONTROL ? STEPS[stepIndex] : 1;
        setOffset(Math.round((startOffset[0] - (x - pressX) / scaleX) / step) * step, Math.round((startOffset[1] - (y - pressY) / scaleY) / step) * step, false);
      case PAN:
        camView.scroll.x -= (x - lastX) / camView.zoom;
        camView.scroll.y -= (y - lastY) / camView.zoom;
      default:
    }
    lastX = x;
    lastY = y;
  }

  function tap(x:Float, y:Float):Void
  {
    final now:Float = haxe.Timer.stamp();
    final again:Bool = now - lastTap < 0.35;
    lastTap = again ? -1 : now;
    if (sheet.visible)
    {
      final name:Null<String> = sheet.nameAt(worldX(x), worldY(y));
      if (name == null) return;
      final prefix:String = ~/\d+$/.replace(name, '');
      if (again) setPrefix(prefix);
      else
        setStatus(#if FEATURE_TOUCH_CONTROLS '$name. Double tap to use "$prefix" in this animation.' #else '$name. Double click to use "$prefix" in this animation.' #end);
      return;
    }
    if (!again) return;
    if (overCharacter) replay();
    else
      focusView();
  }

  function handlePinch():Bool
  {
    #if FLX_TOUCH
    final active:Bool = TouchGestureUtil.update();
    if (FlxG.touches.list.length < 2)
    {
      final before:Bool = pinched;
      pinched = false;
      return before;
    }
    if (!active) return pinched;
    if (!pinched && !insideView(TouchGestureUtil.centerX, TouchGestureUtil.centerY)) return false;
    if (!pinched && drag == MOVE_CHARACTER) setOffset(startOffset[0], startOffset[1], false);
    pinched = true;
    drag = NOTHING;
    zoomAt(TouchGestureUtil.centerX, TouchGestureUtil.centerY, TouchGestureUtil.zoomRatio);
    camView.scroll.x -= TouchGestureUtil.panX / camView.zoom;
    camView.scroll.y -= TouchGestureUtil.panY / camView.zoom;
    return true;
    #else
    return false;
    #end
  }

  function paintOverlay():Void
  {
    overlay.begin();
    labels.begin();
    if (character == null) return;
    if (sheet.visible)
    {
      sheet.paint(overlay, labels, worldX(FlxG.mouse.gameX), worldY(FlxG.mouse.gameY));
      return;
    }
    if (!showGuides || isMissing(currentName)) return;

    final box = pictureOf(character);
    overlay.frame(screenX(box.x), screenY(box.y), box.width * camView.zoom, box.height * camView.zoom, 1, 0xB35CC8FF);

    final spot = stagePosition();
    final feetX:Float = screenX(spot.x);
    final feetY:Float = screenY(spot.y);
    overlay.line(viewLeft(), feetY, viewLeft() + viewWidth(), feetY, 1, 0x66FFFFFF);
    overlay.line(feetX - 14, feetY, feetX + 14, feetY, 2, 0xFFFFC94D);
    overlay.line(feetX, feetY - 14, feetX, feetY + 14, 2, 0xFFFFC94D);

    final middle:FlxPoint = character.getMidpoint();
    final offsets:Array<Float> = document.data.cameraOffsets;
    final cameraX:Float = screenX(middle.x + offsets[0]);
    final cameraY:Float = screenY(middle.y + offsets[1]);
    middle.put();
    overlay.disc(cameraX, cameraY, 13, 0xCC12151C);
    overlay.icon(CAMERA, cameraX, cameraY, 18, 0xFF7ED6FF);

    final animation:Null<AnimationData> = current();
    if (animation == null) return;
    final text:String = '${animation.name}   ${EditorUI.formatNumber(animation.offsets[0], 1)}, ${EditorUI.formatNumber(animation.offsets[1], 1)}';
    final width:Float = labels.measure(text, 14);
    final top:Float = viewTop() + viewHeight() - 30;
    overlay.rect(viewLeft() + 8, top, width + 16, 22, 0xCC12151C);
    labels.put(text, viewLeft() + 16, top + 3, FlxColor.WHITE, 14);
  }

  override public function update(elapsed:Float):Void
  {
    Main.debugDisplayInBar(MENU_HEIGHT);
    menuBar.paddingLeft = Main.debugDisplayPadding(true);
    if (layoutWidth != FlxG.width || layoutHeight != FlxG.height) layout();
    for (figure in [character, ghost]) if (figure != null) figure.animation.timeScale = SPEEDS[speedIndex];

    super.update(elapsed);
    advance(elapsed);
    handlePointer();
    handleShortcuts();
    paintOverlay();
    toolbar.sync();
    transportBar.sync();

    final animation:Null<FlxAnimation> = currentPlaying();
    final text:String = animation == null ? 'No frames' : 'Frame ${animation.curFrame + 1}/${animation.numFrames}   ${Math.round(animation.frameRate)} fps   ${EditorUI.formatNumber(animation.numFrames / Math.max(1, animation.frameRate), 2)} s';
    if (frameLabel.text != text) frameLabel.text = text;
  }

  function advance(elapsed:Float):Void
  {
    if (character != null && playing)
    {
      final animation:Null<FlxAnimation> = currentPlaying();
      if (animation != null && animation.finished)
      {
        replayTimer += elapsed;
        if (repeat && replayTimer >= REPLAY_DELAY)
        {
          replayTimer = 0;
          playCurrent(true);
        }
        else if (!repeat) playing = false;
      }
      else
        replayTimer = 0;
    }
    if (ghost == null || !ghost.visible) return;
    final shadow:Null<FlxAnimation> = ghost.animation.curAnim;
    if (shadow == null) return;
    if (ghostMoves && shadow.finished) ghost.playAnimation(ghostName, true);
    else if (shadow.paused == ghostMoves) shadow.paused = !ghostMoves;
  }

  function togglePanel(left:Bool):Void
  {
    if (left) leftOpen = !leftOpen;
    else
      rightOpen = !rightOpen;
    layout();
  }

  function togglePanels():Void
  {
    final open:Bool = !leftOpen && !rightOpen;
    leftOpen = rightOpen = open;
    layout();
  }

  function unsaved():Bool return document != null && savedSnapshot != null && !document.sameAs(savedSnapshot);

  function unlessUnsaved(action:Void->Void, ?otherwise:Void->Void):Void
  {
    if (!unsaved())
    {
      action();
      return;
    }
    Dialogs.confirm('${document.id} has changes that were not saved.\n\nContinue without saving them?', 'Unsaved Changes', action, otherwise);
  }

  function save(ask:Bool):Void
  {
    if (document == null) return;
    final snapshot:CharacterSnapshot = document.snapshot();
    final content:String = document.toJson();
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
    FileUtil.saveFile('Save Character', haxe.io.Bytes.ofString(content), [FileUtil.FILE_FILTER_JSON], function(path:String):Void
    {
      #if desktop savePath = path; #end
      savedSnapshot = snapshot;
      setStatus('Saved to $path. It goes in gameplay/characters/${document.id}/ of your mod.');
    }, null, '${document.id}.json');
  }

  function saveOffsets():Void
  {
    if (document == null) return;
    FileUtil.saveFile('Save Offsets', haxe.io.Bytes.ofString(document.toOffsetsText()), null, path -> setStatus('Saved to $path'), null, '${document.id}Offsets.txt');
  }

  function importSheet():Void
  {
    sheet.importImage(message ->
    {
      setStatus(message);
      if (!sheet.visible) setSheetView(true);
      else
        focusView();
    });
  }

  function exitEditor():Void
  {
    unlessUnsaved(() ->
    {
      Cursor.hide();
      funkin.ui.debug.DebugMenuState.leaveEditor();
    });
  }

  function showHelp():Void
  {
    Dialogs.messageBox([
      'Choose a character and one of its animations at the left. The ones in red have no frames in the sheet.',
      '',
      #if FEATURE_TOUCH_CONTROLS 'Drag the character, or use the arrows at the right, to move the animation. Drag the rest to look around and pinch to zoom.' #else 'Drag the character, or use the arrow keys, to move the animation. Shift moves ten times more. The wheel zooms, and dragging the rest looks around.' #end,
      '',
      #if FEATURE_TOUCH_CONTROLS 'The frames are at the bottom. Tap one to stop there, and hold it to repeat, remove or move it.' #else 'The frames are at the bottom. Click one to stop there, and right click it to repeat, remove or move it.' #end,
      '',
      'The ghost is another pose that stays behind, to put this one in the same place.'
    ].join('\n'), 'Animation Editor', haxe.ui.containers.dialogs.MessageBox.MessageBoxType.TYPE_INFO);
  }

  var wasTyping:Bool = false;

  function handleShortcuts():Void
  {
    final typing:Bool = wasTyping;
    wasTyping = FocusManager.instance.focus != null;
    if (FlxG.keys.justPressed.TAB && !typing && canEdit())
    {
      FocusManager.instance.focus = null;
      wasTyping = false;
      togglePanels();
      return;
    }
    #if android
    if (FlxG.android.justReleased.BACK)
    {
      exitEditor();
      return;
    }
    #end
    if (FocusManager.instance.focus != null || !canEdit()) return;
    final keys = FlxG.keys.justPressed;
    if (FlxG.keys.pressed.CONTROL || FlxG.keys.pressed.WINDOWS)
    {
      if (keys.Z) FlxG.keys.pressed.SHIFT ? redo() : undo();
      if (keys.Y) redo();
      if (keys.C) copyOffset();
      if (keys.V) pasteOffset();
      if (keys.D) duplicateAnimation();
      if (keys.S) save(FlxG.keys.pressed.SHIFT);
      return;
    }
    final suffix:String = FlxG.keys.pressed.SHIFT ? 'miss' : '';
    if (keys.W) sing('singUP$suffix');
    if (keys.A) sing('singLEFT$suffix');
    if (keys.S) sing('singDOWN$suffix');
    if (keys.D) sing('singRIGHT$suffix');
    if (keys.I) sing(pickRest());
    if (keys.Q || keys.LBRACKET) stepAnimation(-1);
    if (keys.E || keys.RBRACKET) stepAnimation(1);
    if (keys.LEFT) nudge(-1, 0);
    if (keys.RIGHT) nudge(1, 0);
    if (keys.UP) nudge(0, -1);
    if (keys.DOWN) nudge(0, 1);
    if (keys.COMMA) stepFrame(-1);
    if (keys.PERIOD) stepFrame(1);
    if (keys.SPACE) togglePlaying();
    if (keys.ENTER) replay();
    if (keys.L) repeat = !repeat;
    if (keys.O) setGhost(!ghostVisible);
    if (keys.B) setStageVisible(!stageVisible);
    if (keys.G) toggleGuides();
    if (keys.F) setFlipped(!flipped);
    if (keys.R) focusView();
    if (keys.ONE) setSheetView(false);
    if (keys.TWO) setSheetView(true);
    if (keys.PLUS || keys.NUMPADPLUS) zoomBy(1.25);
    if (keys.MINUS || keys.NUMPADMINUS) zoomBy(0.8);
    if (keys.DELETE) deleteAnimation();
    if (keys.ESCAPE) exitEditor();
  }

  function sing(name:String):Void
  {
    if (document?.find(name) == null) return;
    if (name == currentName) replay();
    else
      choose(name);
  }

  override public function destroy():Void
  {
    EditorUI.closePopup();
    if (stage != null)
    {
      world.remove(stage, true);
      stage.kill();
      stage = null;
    }
    super.destroy();
    Cursor.hide();
    funkin.play.GameOverSubState.reset();
    funkin.play.PauseSubState.reset();
    funkin.play.Countdown.reset();
  }
}
#end
