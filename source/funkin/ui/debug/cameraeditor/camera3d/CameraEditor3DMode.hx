package funkin.ui.debug.cameraeditor.camera3d;

#if (FEATURE_CAMERA_EDITOR && FEATURE_FOXLITE)
import flixel.math.FlxPoint;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.data.song.SongData.SongEventData;
import funkin.data.song.SongData.SongEventDataRaw;
import funkin.graphics.FunkinCamera;
import funkin.graphics.scene3d.Scene3DOrbit;
import funkin.play.event.Camera3DSongEvent;
import funkin.play.stage.Stage3D;
import funkin.ui.debug.EditorCanvas;
import funkin.ui.debug.cameraeditor.camera3d.Camera3DTrack.Camera3DKey;
import funkin.ui.debug.cameraeditor.camera3d.CameraPose.CameraBase;
import funkin.ui.debug.cameraeditor.commands.AddEventCommand;
import funkin.ui.debug.cameraeditor.commands.EditEventPropertiesCommand;
import funkin.ui.debug.cameraeditor.commands.RemoveEventCommand;
import funkin.ui.debug.cameraeditor.handlers.CameraEditorCommandHandler;
import funkin.ui.debug.scene3d.CameraShape;
import funkin.ui.debug.scene3d.EditorView;
import funkin.ui.debug.scene3d.SceneMath;
import funkin.ui.debug.scene3d.TransformGizmo;
import haxe.ui.containers.menus.MenuCheckBox;

private enum abstract PointerUse(Int)
{
  var NOTHING;
  var ORBIT;
  var LOOK;
  var PAN;
  var GIZMO;
}

private typedef PlacedCamera =
{
  key:Camera3DKey,
  start:CameraPose,
  pose:CameraPose
}

/**
 * The 3D mode of the Camera Editor. It shows the stage through the camera of the song or from anywhere around it, with every
 * 3D camera of the song in its place, and turns what is moved there into events.
 */
@:access(funkin.ui.debug.cameraeditor.CameraEditorState)
class CameraEditor3DMode
{
  static inline final CLICK_DISTANCE:Float = 6;
  static inline final TURN_SPEED:Float = 0.3;
  static inline final FREE_FOV:Float = 50;
  static inline final FRAME_MARGIN:Float = 14;
  static inline final ICON_SIZE:Float = 28;

  static final FREE_BACKGROUND:FlxColor = 0xFF20242D;
  static final LIVE_COLOR:FlxColor = 0xFF7ED6FF;
  static final KEY_COLOR:FlxColor = 0xFFB9C0CE;
  static final SELECTED_COLOR:FlxColor = 0xFFFFB43B;
  static final EDITED_COLOR:FlxColor = 0xFFFF6B6B;

  public var active(default, null):Bool = false;

  /**
   * Whether the stage is seen from around it instead of through the camera.
   */
  public var freeView(default, set):Bool = false;

  function set_freeView(value:Bool):Bool
  {
    freeView = value;
    panel?.refreshButtons();
    return value;
  }

  /**
   * Whether moving the camera with nothing selected makes a new 3D camera at the playhead by itself.
   */
  public var autoKey:Bool = false;

  public var showGuides:Bool = true;
  public var showAll:Bool = true;

  /**
   * How a new camera gets to its place: an ease with its direction, or `INSTANT`.
   */
  public var newEase:String = 'INSTANT';

  public var wholeStage:Bool = true;

  /**
   * Whether the camera was moved without being in the song yet.
   */
  public var edited(default, null):Bool = false;

  public final track:Camera3DTrack = new Camera3DTrack();
  public final pose:CameraPose = new CameraPose();
  public final gizmo:TransformGizmo = new TransformGizmo();

  final state:CameraEditorState;
  final orbit:Scene3DOrbit = new Scene3DOrbit();
  final view:EditorView = new EditorView();
  final canvas:EditorCanvas = new EditorCanvas();
  final numbers:Array<FlxText> = [];
  final caption:FlxText;
  final grabbed:CameraPose = new CameraPose();
  final placed:Array<PlacedCamera> = [];
  var placedVersion:Int = -1;
  var placedTimer:Float = 0;
  final stageView:Stage3DView = {x: 0, y: 0, z: 0, pitch: 0, yaw: 0, roll: 0, fov: 90, shiftX: 0, shiftY: 0};

  var camera:Null<FunkinCamera> = null;
  var panel:Null<Camera3DPanel> = null;
  var menuItem:Null<MenuCheckBox> = null;
  var orbitReady:Bool = false;

  /**
   * The parts of the camera frame of the 2D view that were visible, because showing the frame shows all of them.
   */
  var shownParts:Array<flixel.FlxSprite> = [];

  var frameX:Float = 0;
  var frameY:Float = 0;
  var frameWidth:Float = 1;
  var frameHeight:Float = 1;

  var pointer:PointerUse = NOTHING;
  var pointerButton:Int = 0;
  var pointerMoved:Bool = false;
  var pressX:Float = 0;
  var pressY:Float = 0;
  var lastX:Float = 0;
  var lastY:Float = 0;
  var hovered:Null<Camera3DKey> = null;
  var turnStart:Array<Float> = [];
  var keysMoving:Bool = false;
  var wheelTimer:Float = 0;
  var lastPosition:Float = -1;
  var lastSelected:Null<SongEventData> = null;

  public function new(state:CameraEditorState)
  {
    this.state = state;
    caption = makeText(13);
    gizmo.tool = MOVE;
    final anchor:Null<haxe.ui.core.Component> = state.menubarItemDoSongEvents;
    final parent:Null<haxe.ui.core.Component> = anchor?.parentComponent;
    if (parent == null) return;
    final item:MenuCheckBox = new MenuCheckBox();
    item.percentWidth = 100;
    item.text = '3D Mode (3)';
    item.selected = false;
    item.onChange = _ -> if (item.selected != active) setActive(item.selected);
    parent.addComponentAt(item, parent.getComponentIndex(anchor) + 1);
    menuItem = item;
  }

  static function makeText(size:Int):FlxText
  {
    final result:FlxText = new FlxText(0, 0, 0, '', size);
    result.setBorderStyle(OUTLINE, FlxColor.BLACK, 1);
    result.scrollFactor.set();
    result.visible = false;
    return result;
  }

  public function toggle():Void
  {
    setActive(!active);
  }

  public function setActive(enabled:Bool):Void
  {
    if (enabled != active)
    {
      final stage3D:Null<Stage3D> = state.currentStage?.stage3D;
      if (enabled && stage3D == null) state.showToast('3D Mode needs a loaded stage');
      else if (enabled) open(stage3D);
      else
        close();
    }
    if (menuItem != null && menuItem.selected != active) menuItem.selected = active;
  }

  function open(stage3D:Stage3D):Void
  {
    active = true;
    pointer = NOTHING;
    edited = false;
    hovered = null;
    stage3D.dioramaLock = true;
    shownParts = [for (part in state.cameraRect.members) if (part.visible) part];
    state.cameraRect.visible = false;
    state.applyCameraViewportScale();

    final overlay:FunkinCamera = new FunkinCamera('cameraEditor3DOverlay');
    overlay.bgColor.alpha = 0;
    FlxG.cameras.insert(overlay, FlxG.cameras.list.indexOf(state.camHUD), false);
    camera = overlay;
    for (item in ([canvas, caption] : Array<flixel.FlxBasic>))
    {
      item.cameras = [overlay];
      state.add(item);
    }
    for (number in numbers)
    {
      number.cameras = [overlay];
      state.add(number);
    }

    final side:Camera3DPanel = new Camera3DPanel(this);
    panel = side;
    state.mainView.parentComponent.addComponentAt(side.panel, 0);
    track.invalidate();
    reload();
    if (!orbitReady) resetFreeView();
    state.showToast(FlxG.onMobile ? 'Drag to turn, two fingers to move and zoom' : 'Drag turns, the middle button moves, the right button looks around, the wheel gets closer');
  }

  function close():Void
  {
    active = false;
    pointer = NOTHING;
    gizmo.release();
    state.camRelative.bgColor = FlxColor.BLACK;
    final stage3D:Null<Stage3D> = state.currentStage?.stage3D;
    if (stage3D != null)
    {
      stage3D.viewOverride = null;
      stage3D.dioramaLock = null;
    }
    state.cameraRect.visible = true;
    for (part in state.cameraRect.members) part.visible = shownParts.contains(part);
    state.remove(canvas, true);
    state.remove(caption, true);
    for (number in numbers) state.remove(number, true);
    final side:Null<Camera3DPanel> = panel;
    panel = null;
    if (side != null) side.panel.parentComponent?.removeComponent(side.panel);
    final overlay:Null<FunkinCamera> = camera;
    camera = null;
    if (overlay != null && FlxG.cameras.list.contains(overlay)) FlxG.cameras.remove(overlay);
    state.applyCameraViewportScale();
    state.requestCameraReplay();
  }

  public function destroy():Void
  {
    if (active) close();
    canvas.destroy();
    caption.destroy();
    for (number in numbers) number.destroy();
    menuItem = null;
  }

  function playing():Bool
  {
    return state.currentInstrumental != null && state.currentInstrumental.playing;
  }

  /**
   * The selected 3D camera of the song, if that is what is selected.
   */
  public function selectedEvent():Null<SongEventData>
  {
    final event:Null<SongEventData> = state.selectedSongEvent;
    return event != null && event.eventKind == Camera3DSongEvent.KIND && event.getString('mode') != 'reset' ? event : null;
  }

  /**
   * What the game camera shows right now without the 3D camera.
   */
  function currentBase():CameraBase
  {
    final zoom:Float = state.cameraRect.zoom > 0 ? state.cameraRect.zoom : 1;
    return {
      x: state.cameraRect.vcamPoint.x + CameraEditorState.gameplayWidth / 2,
      y: state.cameraRect.vcamPoint.y + CameraEditorState.gameplayHeight / 2,
      viewHeight: CameraEditorState.gameplayHeight / zoom
    };
  }

  /**
   * What the game camera ends up showing at a moment of the song without the 3D camera.
   */
  function baseAt(time:Float):CameraBase
  {
    var focus:Null<SongEventData> = null;
    var zoomEvent:Null<SongEventData> = null;
    var focusTime:Float = Math.NEGATIVE_INFINITY;
    var zoomTime:Float = Math.NEGATIVE_INFINITY;
    for (event in state.songEvents ?? [])
    {
      if (event == null || (event.eventKind != 'FocusCamera' && event.eventKind != 'ZoomCamera')) continue;
      final start:Float = event.getActivationTime(state.conductorInUse);
      if (start > time) continue;
      if (event.eventKind == 'FocusCamera' && start >= focusTime)
      {
        focus = event;
        focusTime = start;
      }
      else if (event.eventKind == 'ZoomCamera' && start >= zoomTime)
      {
        zoomEvent = event;
        zoomTime = start;
      }
    }
    final target:FlxPoint = (focus == null ? null : state.cameraRect.focusTargetOf(focus)) ?? state.cameraRect.defaultPosition;
    var zoom:Float = state.defaultStageZoom;
    if (zoomEvent != null)
    {
      zoom = zoomEvent.getFloat('zoom') ?? 1.0;
      if ((zoomEvent.getString('mode') ?? 'direct') != 'direct') zoom *= state.defaultStageZoom;
    }
    final result:CameraBase = {x: target.x, y: target.y, viewHeight: CameraEditorState.gameplayHeight / Math.max(0.01, zoom)};
    target.put();
    return result;
  }

  /**
   * Goes back to what the song says.
   */
  public function reload():Void
  {
    edited = false;
    loadPose();
    panel?.refreshValues();
  }

  function loadPose():Void
  {
    final event:Null<SongEventData> = playing() ? null : selectedEvent();
    if (event != null) pose.setValues(Camera3DTrack.valuesOf(event), baseAt(event.getActivationTime(state.conductorInUse)));
    else
      pose.setValues(track.sample(state.conductorInUse.songPosition), currentBase());
  }

  /**
   * Keeps the camera of the stage where the song says, also in the middle of a movement.
   */
  public function followSong(elapsed:Float):Void
  {
    final stage3D:Null<Stage3D> = state.currentStage?.stage3D;
    if (stage3D == null) return;
    track.update(state.songEvents, state.conductorInUse, elapsed);
    if (track.keys.length == 0) return;
    final values:Array<Float> = track.sample(state.conductorInUse.songPosition);
    final settings:Dynamic = {};
    for (index => field in Camera3DSongEvent.FIELDS) Reflect.setField(settings, field, values[index]);
    stage3D.tweenCamera(settings, 0);
  }

  public function update(elapsed:Float):Void
  {
    followSong(elapsed);
    if (!active) return;
    final stage3D:Null<Stage3D> = state.currentStage?.stage3D;
    if (stage3D == null)
    {
      setActive(false);
      return;
    }
    if (stage3D.dioramaLock != true) stage3D.dioramaLock = true;

    final position:Float = state.conductorInUse.songPosition;
    final selected:Null<SongEventData> = selectedEvent();
    if (position != lastPosition || selected != lastSelected)
    {
      if (pointer == NOTHING) edited = false;
      if (selected != lastSelected) panel?.refreshButtons();
      lastPosition = position;
      lastSelected = selected;
    }

    if (freeView) placeCameras(elapsed);
    measure();
    if (playing()) stopPointer();
    else
      handleInput(elapsed);
    if (!edited && pointer == NOTHING && !keysMoving && wheelTimer <= 0) loadPose();
    applyView(stage3D);
    drawOverlay();
    panel?.update(elapsed);
  }

  /**
   * Finds where every camera of the song is on the stage. It is a lot to look at, so it isn't done on every frame.
   */
  function placeCameras(elapsed:Float):Void
  {
    placedTimer -= elapsed;
    if (placedTimer > 0 && placedVersion == track.version) return;
    placedTimer = 0.3;
    placedVersion = track.version;
    placed.resize(0);
    var before:CameraBase = baseAt(0);
    for (key in track.keys)
    {
      final base:CameraBase = baseAt(key.time);
      if (!key.isReset) placed.push({key: key, start: new CameraPose().setValues(key.start, before), pose: new CameraPose().setValues(key.values, base)});
      before = base;
    }
  }

  /**
   * Finds where the picture goes on the screen.
   */
  function measure():Void
  {
    final area = state.mainView;
    final x:Float = area.screenLeft;
    final y:Float = area.screenTop;
    final width:Float = Math.max(64, area.width);
    final height:Float = Math.max(64, area.height);
    if (freeView)
    {
      frameX = x;
      frameY = y;
      frameWidth = width;
      frameHeight = height;
      return;
    }
    final scale:Float = Math.min((width - FRAME_MARGIN * 2) / CameraEditorState.gameplayWidth, (height - FRAME_MARGIN * 2) / CameraEditorState.gameplayHeight);
    frameWidth = Math.max(32, CameraEditorState.gameplayWidth * scale);
    frameHeight = Math.max(18, CameraEditorState.gameplayHeight * scale);
    frameX = x + (width - frameWidth) / 2;
    frameY = y + (height - frameHeight) / 2;
  }

  function applyView(stage3D:Stage3D):Void
  {
    view.setArea(frameX, frameY, frameWidth, frameHeight);
    view.near = 0.05;
    state.camRelative.bgColor = freeView ? FREE_BACKGROUND : FlxColor.BLACK;
    if (freeView)
    {
      final eye:Array<Float> = orbit.position();
      view.setCamera(eye[0], eye[1], eye[2], orbit.pitch, orbit.yaw, 0, FREE_FOV);
      stageView.pitch = orbit.pitch;
      stageView.yaw = orbit.yaw;
      stageView.roll = 0;
    }
    else
    {
      view.setCamera(pose.x, pose.y, pose.z, pose.pitch, pose.yaw, pose.roll, pose.fov);
      stageView.pitch = pose.pitch;
      stageView.yaw = pose.yaw;
      stageView.roll = pose.roll;
    }
    stageView.x = view.eye[0];
    stageView.y = view.eye[1];
    stageView.z = view.eye[2];
    final half:Float = Math.tan(Math.max(1, Math.min(170, view.fov)) * Math.PI / 360) * FlxG.height / frameHeight;
    stageView.fov = Math.atan(half) * 360 / Math.PI;
    stageView.shiftX = (frameX + frameWidth / 2) / FlxG.width - 0.5;
    stageView.shiftY = (frameY + frameHeight / 2) / FlxG.height - 0.5;
    stage3D.viewOverride = stageView;
  }

  public function resetFreeView():Void
  {
    orbitReady = true;
    final base:CameraBase = currentBase();
    final distance:Float = Stage3D.cameraDistance(Stage3D.DEFAULT_FOV, base.viewHeight) / Stage3D.PIXELS_PER_UNIT;
    orbit.focus(base.x / Stage3D.PIXELS_PER_UNIT, -base.y / Stage3D.PIXELS_PER_UNIT, distance * 0.35, distance * 4.4);
    orbit.yaw = 42;
    orbit.pitch = -16;
  }

  function insideArea(x:Float, y:Float):Bool
  {
    final area = state.mainView;
    if (x < area.screenLeft || x >= area.screenLeft + area.width || y < area.screenTop || y >= area.screenTop + area.height) return false;
    return !state.isCursorOverHaxeUI && !funkin.util.haxeui.HaxeUIUtil.isModalDialogOpen();
  }

  function handleInput(elapsed:Float):Void
  {
    if (wheelTimer > 0)
    {
      wheelTimer -= elapsed;
      if (wheelTimer <= 0) commit();
    }
    if (!state.isHaxeUIFocused) handleKeys(elapsed);

    #if FLX_TOUCH
    if (FlxG.touches.list.length > 1)
    {
      stopPointer();
      return;
    }
    #end
    final x:Float = FlxG.mouse.gameX;
    final y:Float = FlxG.mouse.gameY;
    if (pointer == NOTHING)
    {
      hovered = null;
      gizmo.clearHover();
      if (!insideArea(x, y)) return;
      placeGizmo();
      #if !mobile
      if (freeView && !gizmo.hover(view, x, y)) hovered = keyUnder(x, y);
      #end
      startPointer(x, y);
      return;
    }

    final down:Bool = switch (pointerButton)
    {
      case 1: FlxG.mouse.pressed;
      case 2: FlxG.mouse.pressedRight;
      default: FlxG.mouse.pressedMiddle;
    };
    final dx:Float = x - lastX;
    final dy:Float = y - lastY;
    lastX = x;
    lastY = y;
    if (!pointerMoved && Math.abs(x - pressX) + Math.abs(y - pressY) > CLICK_DISTANCE) pointerMoved = true;
    if (!down)
    {
      final use:PointerUse = pointer;
      pointer = NOTHING;
      gizmo.release();
      if (!pointerMoved)
      {
        if (pointerButton == 1 && freeView) click(x, y);
        return;
      }
      if (use == GIZMO || !freeView) commit();
      return;
    }
    if (!pointerMoved) return;
    if (pointer == LOOK) fly(elapsed);
    if (pointer == GIZMO) dragGizmo(x, y);
    else if (dx != 0 || dy != 0) drag(dx, dy);
  }

  function stopPointer():Void
  {
    if (pointer != NOTHING && pointerMoved && (pointer == GIZMO || !freeView) && !playing()) commit();
    pointer = NOTHING;
    gizmo.release();
    hovered = null;
  }

  function startPointer(x:Float, y:Float):Void
  {
    pointerButton = FlxG.mouse.justPressed ? 1 : (FlxG.mouse.justPressedRight ? 2 : (FlxG.mouse.justPressedMiddle ? 3 : 0));
    if (pointerButton == 0) return;
    pressX = lastX = x;
    pressY = lastY = y;
    pointerMoved = false;
    if (pointerButton == 1 && freeView && gizmo.grab(view, x, y))
    {
      turnStart = pose.axesOf();
      grabbed.copyFrom(pose);
      pointer = GIZMO;
      return;
    }
    pointer = switch (pointerButton)
    {
      case 1: FlxG.keys.pressed.SHIFT || FlxG.keys.pressed.ALT ? PAN : ORBIT;
      case 2: LOOK;
      default: PAN;
    };
  }

  function drag(dx:Float, dy:Float):Void
  {
    if (freeView)
    {
      switch (pointer)
      {
        case ORBIT:
          orbit.orbit(-dx * TURN_SPEED, -dy * TURN_SPEED);
        case PAN:
          orbit.pan(dx, dy, frameHeight, FREE_FOV);
        case LOOK:
          final eye:Array<Float> = orbit.position();
          orbit.orbit(-dx * 0.18, -dy * 0.18);
          final ahead:Array<Float> = orbit.forward();
          orbit.focus(eye[0] + ahead[0] * orbit.distance, eye[1] + ahead[1] * orbit.distance, eye[2] + ahead[2] * orbit.distance);
        default:
      }
      return;
    }
    switch (pointer)
    {
      case ORBIT:
        pose.orbit(-dx * TURN_SPEED, -dy * TURN_SPEED);
      case PAN:
        final units:Float = 1 / unitPixels();
        pose.move(-dx * units, dy * units, 0);
      case LOOK:
        pose.look(-dx * 0.12, -dy * 0.12);
      default:
    }
    touched();
  }

  inline function unitPixels():Float
  {
    return frameHeight / 2 / Math.tan(pose.fov * Math.PI / 360) / pose.lookDistance();
  }

  function touched():Void
  {
    edited = true;
    panel?.refreshValues();
  }

  function fly(elapsed:Float):Void
  {
    final keys = FlxG.keys.pressed;
    final ahead:Float = (keys.W ? 1 : 0) - (keys.S ? 1 : 0);
    final side:Float = (keys.D ? 1 : 0) - (keys.A ? 1 : 0);
    final rise:Float = (keys.E ? 1 : 0) - (keys.Q ? 1 : 0);
    if (ahead == 0 && side == 0 && rise == 0) return;
    final speed:Float = (keys.SHIFT ? 24 : 8) * elapsed;
    if (!freeView)
    {
      pose.move(side * speed, 0, ahead * speed);
      pose.y += rise * speed;
      touched();
      return;
    }
    orbit.targetX += (view.forward[0] * ahead + view.right[0] * side) * speed;
    orbit.targetY += (view.forward[1] * ahead + rise) * speed;
    orbit.targetZ += (view.forward[2] * ahead + view.right[2] * side) * speed;
  }

  function handleKeys(elapsed:Float):Void
  {
    final keys = FlxG.keys.pressed;
    final speed:Float = (keys.SHIFT ? 150 : 50) * elapsed;
    var yaw:Float = 0;
    var pitch:Float = 0;
    var roll:Float = 0;
    if (!keys.CONTROL && !keys.ALT)
    {
      yaw = (keys.J ? 1 : 0) - (keys.L ? 1 : 0);
      pitch = (keys.I ? 1 : 0) - (keys.K ? 1 : 0);
      roll = (keys.O ? 1 : 0) - (keys.U ? 1 : 0);
    }
    final moving:Bool = yaw != 0 || pitch != 0 || roll != 0;
    if (moving)
    {
      if (yaw != 0 || pitch != 0) pose.orbit(yaw * speed, pitch * speed);
      pose.roll = CameraPose.wrap(pose.roll + roll * speed);
      touched();
    }
    else if (keysMoving) commit();
    keysMoving = moving;
  }

  /**
   * Gets closer or farther. Returns whether the 3D mode took the wheel or the pinch.
   */
  public function zoom(delta:Float):Bool
  {
    if (!active) return false;
    if (playing() && !freeView) return true;
    final amount:Float = Math.max(-0.3, Math.min(0.3, delta * 0.1));
    if (freeView)
    {
      orbit.zoom(1 - amount);
      return true;
    }
    pose.move(0, 0, pose.lookDistance() * amount);
    touched();
    wheelTimer = 0.35;
    return true;
  }

  public function pan(deltaX:Float, deltaY:Float):Bool
  {
    if (!active) return false;
    if (playing() && !freeView) return true;
    if (freeView) orbit.pan(deltaX, deltaY, frameHeight, FREE_FOV);
    else
    {
      final units:Float = 1 / unitPixels();
      pose.move(-deltaX * units, deltaY * units, 0);
      touched();
      wheelTimer = 0.35;
    }
    return true;
  }

  function placeGizmo():Void
  {
    gizmo.visible = freeView && !playing();
    gizmo.origin[0] = pose.x;
    gizmo.origin[1] = pose.y;
    gizmo.origin[2] = pose.z;
    final axes:Array<Float> = gizmo.tool == ROTATE ? pose.axesOf() : [1, 0, 0, 0, 1, 0, 0, 0, 1];
    for (axis in 0...3)
      for (i in 0...3)
        gizmo.axes[axis][i] = axes[axis * 3 + i];
  }

  function dragGizmo(x:Float, y:Float):Void
  {
    gizmo.drag(view, x, y);
    final snap:Bool = FlxG.keys.pressed.CONTROL;
    if (gizmo.tool == ROTATE)
    {
      if (snap) gizmo.snapTurn(15);
      final angles:Array<Float> = SceneMath.cameraAngles(SceneMath.multiply(SceneMath.turn(gizmo.turnAxis, gizmo.turned), turnStart));
      pose.pitch = CameraPose.clampPitch(angles[0]);
      pose.yaw = angles[1];
      pose.roll = angles[2];
    }
    else
    {
      if (snap) gizmo.snapMove(0.25);
      pose.x = grabbed.x + gizmo.moved[0];
      pose.y = grabbed.y + gizmo.moved[1];
      pose.z = grabbed.z + gizmo.moved[2];
      gizmo.origin[0] = pose.x;
      gizmo.origin[1] = pose.y;
      gizmo.origin[2] = pose.z;
    }
    touched();
  }

  function keyUnder(x:Float, y:Float):Null<Camera3DKey>
  {
    final reach:Float = ICON_SIZE / 2 + #if mobile 14 #else 2 #end;
    var best:Null<Camera3DKey> = null;
    var bestDepth:Float = Math.POSITIVE_INFINITY;
    for (camera in placed)
    {
      if (!view.project(camera.pose.x, camera.pose.y, camera.pose.z) || view.depth >= bestDepth) continue;
      if (Math.abs(view.px - x) > reach || Math.abs(view.py - y) > reach) continue;
      best = camera.key;
      bestDepth = view.depth;
    }
    return best;
  }

  function click(x:Float, y:Float):Void
  {
    final key:Null<Camera3DKey> = keyUnder(x, y);
    if (key != null) choose(key);
    else if (selectedEvent() != null) state.selectedSongEvent = null;
  }

  /**
   * Selects a 3D camera of the song and goes to its moment.
   */
  public function choose(key:Camera3DKey):Void
  {
    state.setTimePosition(key.time);
    state.selectedSongEvent = key.event;
    reload();
  }

  /**
   * Chooses the next 3D camera, or the one before with `-1`.
   */
  public function step(direction:Int):Void
  {
    final keys:Array<Camera3DKey> = track.keys;
    if (keys.length == 0) return;
    final chosen:Null<Camera3DKey> = track.keyOf(selectedEvent());
    var index:Int = chosen == null ? -1 : keys.indexOf(chosen);
    if (index < 0)
    {
      final now:Null<Camera3DKey> = track.keyAt(state.conductorInUse.songPosition);
      index = now == null ? (direction > 0 ? -1 : 0) : keys.indexOf(now) + (direction > 0 ? 0 : 1);
    }
    choose(keys[((index + direction) % keys.length + keys.length) % keys.length]);
  }

  /**
   * Keeps what was moved: in the selected camera, or in a new one when that is on.
   */
  function commit():Void
  {
    if (!edited) return;
    if (selectedEvent() != null) save();
    else if (autoKey) addKey();
    panel?.refreshButtons();
  }

  /**
   * Writes the camera that is shown into the selected event.
   */
  public function save():Void
  {
    final event:Null<SongEventData> = selectedEvent();
    if (event == null)
    {
      addKey();
      return;
    }
    write(event, baseAt(event.getActivationTime(state.conductorInUse)));
  }

  function write(event:SongEventData, base:CameraBase):Void
  {
    final raw:SongEventDataRaw = event;
    final before:Dynamic = Reflect.copy(raw.value);
    raw.value = eventValue(raw.value, base);
    EditEventPropertiesCommand.push(state, [event], [before], [Reflect.copy(raw.value)]);
    changed();
  }

  function changed():Void
  {
    edited = false;
    track.invalidate();
    if (state.selectedSongEvents.length > 0) state.selectedSongEvents = state.selectedSongEvents.copy();
    state.timeline.viewport.refreshBlockVisuals();
    state.requestCameraReplay();
    panel?.refreshButtons();
  }

  function eventValue(old:Dynamic, base:CameraBase):Dynamic
  {
    final result:Dynamic = old != null && Reflect.isObject(old) ? Reflect.copy(old) : {};
    final values:Array<Float> = pose.toValues(base);
    result.mode = 'set';
    for (index => field in Camera3DSongEvent.FIELDS) Reflect.setField(result, field, Math.round(values[index] * 100) / 100);
    result.diorama = wholeStage;
    return result;
  }

  /**
   * Puts a 3D camera at the playhead with what is shown now, or changes the one that is already there.
   */
  public function addKey():Void
  {
    final time:Float = state.pastePositionMs();
    for (key in track.keys)
    {
      if (Math.abs(key.event.time - time) > 1) continue;
      write(key.event, baseAt(key.time));
      state.selectedSongEvent = key.event;
      state.showToast('Changed the 3D camera that was here');
      return;
    }
    final value:Dynamic = eventValue(null, currentBase());
    final parts:EReg = ~/^([a-z]+)(In|Out|InOut)$/;
    if (parts.match(newEase))
    {
      value.ease = parts.matched(1);
      value.easeDir = parts.matched(2);
    }
    else
      value.ease = newEase;
    value.duration = newEase == 'INSTANT' ? 0.0 : 8.0;
    final layer = state.timeline.viewport.layers[state.timeline.viewport.selectedLayerIndex];
    final event:SongEventData = new SongEventData(time, Camera3DSongEvent.KIND, value, layer == null || layer.name == 'Default' ? null : layer.name);
    CameraEditorCommandHandler.performCommand(state, new AddEventCommand(event));
    state.selectedSongEvent = event;
    changed();
    state.showToast('Added a 3D camera');
  }

  public function deleteKey():Void
  {
    final event:Null<SongEventData> = selectedEvent();
    if (event == null) return;
    CameraEditorCommandHandler.performCommand(state, new RemoveEventCommand(event));
    changed();
    reload();
  }

  /**
   * Adds the event that goes back to the normal camera at the playhead.
   */
  public function addReset():Void
  {
    final event:SongEventData = new SongEventData(state.pastePositionMs(), Camera3DSongEvent.KIND, {mode: 'reset'});
    CameraEditorCommandHandler.performCommand(state, new AddEventCommand(event));
    changed();
    state.showToast('The normal camera comes back here');
  }

  /**
   * Looks at the same point from other angles.
   */
  public function shoot(yaw:Float, pitch:Float, roll:Float = 0):Void
  {
    final distance:Float = pose.lookDistance();
    final ahead:Array<Float> = pose.forward();
    final target:Array<Float> = [pose.x + ahead[0] * distance, pose.y + ahead[1] * distance, pose.z + ahead[2] * distance];
    pose.yaw = yaw;
    pose.pitch = pitch;
    pose.roll = roll;
    pose.lookFrom(target, distance);
    touched();
    commit();
  }

  /**
   * Fills the picture with a character, seen from the same side as now.
   */
  public function lookAtCharacter(which:Int):Void
  {
    final character = switch (which)
    {
      case 0: state.currentStage?.getBoyfriend();
      case 1: state.currentStage?.getDad();
      default: state.currentStage?.getGirlfriend();
    };
    if (character == null)
    {
      state.showToast('That character is not on this stage');
      return;
    }
    final unit:Float = Stage3D.PIXELS_PER_UNIT;
    final height:Float = character.height / unit;
    final distance:Float = Math.max(0.6, height / 2 / Math.tan(pose.fov * Math.PI / 360) / 0.72);
    pose.lookFrom([(character.x + character.width / 2) / unit, -(character.y + character.height / 2) / unit, 0], distance);
    touched();
    commit();
  }

  public function resetPose():Void
  {
    pose.setValues(Camera3DTrack.restValues(), selectedEvent() == null ? currentBase() : baseAt(selectedEvent().getActivationTime(state.conductorInUse)));
    touched();
    commit();
  }

  /**
   * The values that the panel shows, as an event would have them.
   */
  public function shownValues():Array<Float>
  {
    final event:Null<SongEventData> = selectedEvent();
    return pose.toValues(event == null ? currentBase() : baseAt(event.getActivationTime(state.conductorInUse)));
  }

  public function setShownValue(index:Int, value:Float):Void
  {
    final event:Null<SongEventData> = selectedEvent();
    final base:CameraBase = event == null ? currentBase() : baseAt(event.getActivationTime(state.conductorInUse));
    final values:Array<Float> = pose.toValues(base);
    values[index] = value;
    pose.setValues(values, base);
    edited = true;
    commit();
  }

  public function setWholeStage(value:Bool):Void
  {
    wholeStage = value;
    final event:Null<SongEventData> = selectedEvent();
    if (event == null || (event.getBool('diorama') ?? false) == value) return;
    save();
  }

  function drawOverlay():Void
  {
    canvas.begin();
    for (number in numbers) number.visible = false;
    caption.visible = true;
    if (freeView) drawFreeView();
    else
      drawPicture();
    setCaption();
  }

  function setCaption():Void
  {
    final key:Null<Camera3DKey> = track.keyOf(selectedEvent());
    final what:String = edited && selectedEvent() == null ? 'Not in the song yet, press Add' : (key != null ? 'Camera ${track.keys.indexOf(key) + 1}' : 'Song');
    final text:String = '${freeView ? 'FREE VIEW' : 'CAMERA VIEW'}   $what';
    if (caption.text != text) caption.text = text;
    caption.color = edited && selectedEvent() == null ? EDITED_COLOR : (key != null ? SELECTED_COLOR : FlxColor.WHITE);
    caption.setPosition(frameX + 12, frameY + frameHeight - caption.height - 10);
  }

  function drawPicture():Void
  {
    final area = state.mainView;
    final left:Float = area.screenLeft;
    final top:Float = area.screenTop;
    final right:Float = left + area.width;
    final bottom:Float = top + area.height;
    final shade:FlxColor = 0xB30A0C10;
    canvas.rect(left, top, right - left, frameY - top, shade);
    canvas.rect(left, frameY + frameHeight, right - left, bottom - frameY - frameHeight, shade);
    canvas.rect(left, frameY, frameX - left, frameHeight, shade);
    canvas.rect(frameX + frameWidth, frameY, right - frameX - frameWidth, frameHeight, shade);
    final color:FlxColor = edited && selectedEvent() == null ? EDITED_COLOR : (selectedEvent() != null ? SELECTED_COLOR : LIVE_COLOR);
    canvas.frame(frameX, frameY, frameWidth, frameHeight, 2, color);
    if (!showGuides) return;
    final guide:FlxColor = 0x4DFFFFFF;
    for (part in [1, 2])
    {
      canvas.line(frameX + frameWidth * part / 3, frameY, frameX + frameWidth * part / 3, frameY + frameHeight, 1, guide);
      canvas.line(frameX, frameY + frameHeight * part / 3, frameX + frameWidth, frameY + frameHeight * part / 3, 1, guide);
    }
    final x:Float = frameX + frameWidth / 2;
    final y:Float = frameY + frameHeight / 2;
    canvas.line(x - 9, y, x + 9, y, 1.5, 0x99FFFFFF);
    canvas.line(x, y - 9, x, y + 9, 1.5, 0x99FFFFFF);
  }

  function drawFreeView():Void
  {
    drawGround();
    final selected:Null<SongEventData> = selectedEvent();
    if (showAll) drawPath();
    final aspect:Float = CameraEditorState.gameplayWidth / CameraEditorState.gameplayHeight;
    if (showAll)
    {
      for (camera in placed)
      {
        if (camera.key.event == selected) continue;
        drawCamera(camera.pose, track.keys.indexOf(camera.key) + 1, camera.key == hovered ? FlxColor.WHITE : KEY_COLOR.withAlpha(190), aspect, 1.5);
      }
    }
    final chosen:Null<Camera3DKey> = track.keyOf(selected);
    final color:FlxColor = selected != null ? SELECTED_COLOR : (edited ? EDITED_COLOR : LIVE_COLOR);
    drawCamera(pose, chosen == null ? 0 : track.keys.indexOf(chosen) + 1, color, aspect, 2.5);
    if (pointer != GIZMO) placeGizmo();
    gizmo.draw(canvas, view);
  }

  function drawCamera(target:CameraPose, number:Int, color:FlxColor, aspect:Float, thickness:Float):Void
  {
    final distance:Float = view.depthOf(target.x, target.y, target.z);
    if (distance < 0.3) return;
    CameraShape.draw(canvas, view, [target.x, target.y, target.z], target.axesOf(), target.fov, aspect, Math.max(0.5, Math.min(2.4, distance * 0.11)), thickness, color);
    if (!view.project(target.x, target.y, target.z) || view.px < frameX || view.px > frameX + frameWidth || view.py < frameY || view.py > frameY + frameHeight) return;
    canvas.disc(view.px, view.py, ICON_SIZE / 2 + 1, color);
    canvas.disc(view.px, view.py, ICON_SIZE / 2 - 1.5, 0xF01E2128);
    if (number == 0)
    {
      canvas.icon(CAMERA, view.px, view.py, ICON_SIZE * 0.66, color);
      return;
    }
    while (numbers.length < number)
    {
      final text:FlxText = makeText(13);
      text.borderStyle = NONE;
      text.text = '${numbers.length + 1}';
      if (camera != null) text.cameras = [camera];
      numbers.push(text);
      state.add(text);
    }
    final label:FlxText = numbers[number - 1];
    label.visible = true;
    label.color = color;
    label.setPosition(view.px - label.width / 2, view.py - label.height / 2);
  }

  /**
   * Shows the way between the cameras. The dots are where it is at the same intervals of time.
   */
  function drawPath():Void
  {
    final color:FlxColor = 0xFF8FB4FF;
    for (camera in placed)
    {
      final key:Camera3DKey = camera.key;
      final from:CameraPose = camera.start;
      final to:CameraPose = camera.pose;
      final length:Float = Math.abs(from.x - to.x) + Math.abs(from.y - to.y) + Math.abs(from.z - to.z);
      if (length < 0.01) continue;
      view.line(canvas, from.x, from.y, from.z, to.x, to.y, to.z, 1.5, color.withAlpha(key.duration > 0 ? 200 : 90), key.duration <= 0);
      if (key.duration <= 0) continue;
      for (dot in 1...10)
      {
        final amount:Float = Camera3DTrack.progress(key, key.time + key.duration * dot / 10);
        if (view.project(from.x + (to.x - from.x) * amount, from.y + (to.y - from.y) * amount, from.z + (to.z - from.z) * amount)) canvas.disc(view.px, view.py, 3, color);
      }
    }
  }

  function drawGround():Void
  {
    final base:CameraBase = currentBase();
    final unit:Float = Stage3D.PIXELS_PER_UNIT;
    final low:Float = -lowestPoint(base) / unit;
    final center:Float = Math.round(base.x / unit / 2) * 2;
    for (index in -8...9)
    {
      final color:FlxColor = index == 0 ? 0x66FFFFFF : 0x26FFFFFF;
      view.line(canvas, center + index * 2, low, -4, center + index * 2, low, 16, 1, color);
    }
    for (index in -2...9) view.line(canvas, center - 16, low, index * 2, center + 16, low, index * 2, 1, index == 0 ? 0x66FFFFFF : 0x26FFFFFF);
  }

  /**
   * Where the feet of the characters are, in pixels.
   */
  function lowestPoint(base:CameraBase):Float
  {
    var result:Float = Math.NEGATIVE_INFINITY;
    for (character in [state.currentStage?.getBoyfriend(), state.currentStage?.getDad()])
      if (character != null) result = Math.max(result, character.y + character.height);
    return Math.isFinite(result) ? result : base.y + base.viewHeight / 2;
  }
}
#end
