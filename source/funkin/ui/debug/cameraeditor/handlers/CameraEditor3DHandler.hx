package funkin.ui.debug.cameraeditor.handlers;

#if FEATURE_CAMERA_EDITOR
import flixel.FlxG;
import funkin.data.song.SongData.SongEventData;
import funkin.data.song.SongData.SongEventDataRaw;
import funkin.play.stage.Stage3D;
import funkin.ui.debug.EditorUI;
import funkin.ui.debug.cameraeditor.commands.AddEventCommand;
import funkin.ui.debug.cameraeditor.commands.EditEventPropertiesCommand;
import funkin.ui.haxeui.components.editors.camera.CameraViewportEvent;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.menus.MenuCheckBox;
import haxe.ui.events.UIEvent;

@:access(funkin.ui.debug.cameraeditor.CameraEditorState)
class CameraEditor3DHandler
{
  static final PANEL_WIDTH:Float = 270;
  static final PANEL_HEIGHT:Float = 470;
  static final ORBIT_SPEED:Float = 0.3;
  static final MAX_PITCH:Float = 89;
  static final DOLLY_SPEED:Float = 25;
  static final EVENT_KIND:String = 'Camera3D';
  static final FIELDS:Array<String> = ['yaw', 'pitch', 'roll', 'fov', 'dolly', 'panX', 'panY'];

  public static var active(default, null):Bool = false;

  static var yaw:Float = 0;
  static var pitch:Float = 0;
  static var roll:Float = 0;
  static var fov:Float = 90;
  static var dolly:Float = 0;
  static var panX:Float = 0;
  static var panY:Float = 0;
  static var useDiorama:Bool = true;

  static var dragMode:Int = 0;
  static var touchOrbit:Bool = false;
  static var lastX:Float = 0;
  static var lastY:Float = 0;
  static var syncing:Bool = false;

  static var panel:Null<ScrollView> = null;
  static var steppers:Map<String, NumberStepper> = [];
  static var infoLabel:Null<Label> = null;
  static var menuItem:Null<MenuCheckBox> = null;

  public static function initialize(state:CameraEditorState):Void
  {
    active = false;
    dragMode = 0;
    panel = null;
    steppers = [];
    infoLabel = null;
    resetOrbit();

    final anchor:Null<haxe.ui.core.Component> = state.menubarItemDoSongEvents;
    final parent:Null<haxe.ui.core.Component> = anchor?.parentComponent;
    if (parent == null) return;
    menuItem = new MenuCheckBox();
    menuItem.percentWidth = 100;
    menuItem.text = '3D Mode (F3)';
    menuItem.selected = false;
    menuItem.onChange = _ -> if (menuItem != null && menuItem.selected != active) setActive(state, menuItem.selected);
    parent.addComponentAt(menuItem, parent.getComponentIndex(anchor) + 1);
  }

  public static function shutdown(state:CameraEditorState):Void
  {
    if (active) setActive(state, false);
    menuItem = null;
  }

  public static function toggle(state:CameraEditorState):Void
  {
    setActive(state, !active);
  }

  public static function setActive(state:CameraEditorState, enabled:Bool):Void
  {
    if (enabled == active) return;
    #if FEATURE_FOXLITE
    final stage3D:Null<Stage3D> = state.currentStage?.stage3D;
    if (enabled && stage3D == null)
    {
      state.showToast('3D Mode needs a loaded stage');
      syncMenu();
      return;
    }
    active = enabled;
    dragMode = 0;
    if (enabled)
    {
      loadFromSelection(state);
      stage3D?.setDiorama(useDiorama);
      state.cameraRect.visible = false;
      state.cameraRect.active = false;
      buildPanel(state);
      apply(state);
      state.showToast(FlxG.onMobile ? '3D Mode: drag to orbit, two fingers to pan, pinch to dolly' : '3D Mode: drag to orbit, right drag to pan, scroll to dolly');
    }
    else
    {
      stage3D?.setDiorama(false);
      stage3D?.resetCamera();
      state.cameraRect.visible = true;
      state.cameraRect.active = true;
      destroyPanel(state);
      state.requestCameraReplay();
    }
    #else
    active = false;
    if (enabled) state.showToast('3D Mode is not available on this platform');
    #end
    syncMenu();
  }

  static function syncMenu():Void
  {
    if (menuItem != null && menuItem.selected != active) menuItem.selected = active;
  }

  static function resetOrbit():Void
  {
    yaw = 0;
    pitch = 0;
    roll = 0;
    fov = Stage3D.DEFAULT_FOV;
    dolly = 0;
    panX = 0;
    panY = 0;
  }

  static function playing(state:CameraEditorState):Bool
  {
    return state.currentInstrumental != null && state.currentInstrumental.playing;
  }

  static function selectedCameraEvent(state:CameraEditorState):Null<SongEventData>
  {
    final event:Null<SongEventData> = state.selectedSongEvent;
    if (event == null || event.eventKind != EVENT_KIND) return null;
    return event;
  }

  static function loadFromSelection(state:CameraEditorState):Void
  {
    final event:Null<SongEventData> = selectedCameraEvent(state);
    if (event == null) return;
    if (event.getString('mode') == 'reset')
    {
      resetOrbit();
      return;
    }
    final x:Float = event.getFloat('x') ?? 0;
    final y:Float = event.getFloat('y') ?? 0;
    final z:Float = event.getFloat('z') ?? 0;
    yaw = event.getFloat('yaw') ?? 0;
    pitch = clampPitch(event.getFloat('pitch') ?? 0);
    roll = event.getFloat('roll') ?? 0;
    fov = event.getFloat('fov') ?? Stage3D.DEFAULT_FOV;
    useDiorama = event.getBool('diorama') ?? useDiorama;
    final viewHeight:Float = state.currentStage?.stage3D?.viewHeight() ?? FlxG.height;
    final distance:Float = Stage3D.cameraDistance(fov, viewHeight);
    final a:Float = yaw * Math.PI / 180;
    final b:Float = pitch * Math.PI / 180;
    final forwardZ:Float = Math.cos(a) * Math.cos(b);
    final radius:Float = Math.abs(forwardZ) > 0.0001 ? (z + distance) / forwardZ : distance;
    dolly = radius - distance;
    panX = x - radius * Math.sin(a) * Math.cos(b);
    panY = y - radius * Math.sin(b);
  }

  static function clampPitch(value:Float):Float
  {
    return Math.max(-MAX_PITCH, Math.min(MAX_PITCH, value));
  }

  static function currentValues(state:CameraEditorState):Dynamic
  {
    final viewHeight:Float = state.currentStage?.stage3D?.viewHeight() ?? FlxG.height;
    return Stage3D.orbitValues(yaw, pitch, roll, fov, dolly, panX, panY, viewHeight);
  }

  static function apply(state:CameraEditorState):Void
  {
    #if FEATURE_FOXLITE
    final stage3D:Null<Stage3D> = state.currentStage?.stage3D;
    if (stage3D == null) return;
    stage3D.tweenCamera(currentValues(state), 0);
    syncSteppers();
    #end
  }

  public static function update(state:CameraEditorState, elapsed:Float):Void
  {
    if (!active) return;
    #if FEATURE_FOXLITE
    final stage3D:Null<Stage3D> = state.currentStage?.stage3D;
    if (stage3D == null)
    {
      setActive(state, false);
      return;
    }
    if (playing(state))
    {
      dragMode = 0;
      return;
    }
    if (stage3D.dioramaActive != useDiorama) stage3D.setDiorama(useDiorama);
    final changed:Bool = handleMouse(state) || handleKeys(state, elapsed);
    if (changed) apply(state);
    #end
  }

  static function insideViewport(state:CameraEditorState, x:Float, y:Float):Bool
  {
    final view = state.mainView;
    if (view == null) return false;
    if (x < view.screenLeft || x > view.screenLeft + view.width || y < view.screenTop || y > view.screenTop + view.height) return false;
    if (panel != null && x >= panel.screenLeft && x <= panel.screenLeft + panel.width && y >= panel.screenTop
      && y <= panel.screenTop + panel.height) return false;
    return true;
  }

  static function touchCount():Int
  {
    #if FLX_TOUCH
    return FlxG.touches.list.length;
    #else
    return 0;
    #end
  }

  static function handleTouch(state:CameraEditorState):Bool
  {
    #if FLX_TOUCH
    final touch = FlxG.touches.list[0];
    if (touch == null) return false;
    if (touch.justPressed)
    {
      dragMode = insideViewport(state, touch.gameX, touch.gameY) && !funkin.util.TouchUtil.isOverUI(touch.gameX, touch.gameY) ? 1 : 0;
      lastX = touch.gameX;
      lastY = touch.gameY;
      return false;
    }
    if (dragMode != 1 || !touch.pressed)
    {
      if (!touch.pressed) dragMode = 0;
      return false;
    }
    final dx:Float = touch.gameX - lastX;
    final dy:Float = touch.gameY - lastY;
    lastX = touch.gameX;
    lastY = touch.gameY;
    if (dx == 0 && dy == 0) return false;
    yaw = wrapAngle(yaw - dx * ORBIT_SPEED);
    pitch = clampPitch(pitch + dy * ORBIT_SPEED);
    return true;
    #else
    return false;
    #end
  }

  static function handleMouse(state:CameraEditorState):Bool
  {
    final touches:Int = touchCount();
    if (touches > 1)
    {
      dragMode = 0;
      touchOrbit = false;
      return false;
    }
    if (touches == 1 || touchOrbit)
    {
      touchOrbit = touches == 1;
      return handleTouch(state);
    }
    final mx:Float = FlxG.mouse.gameX;
    final my:Float = FlxG.mouse.gameY;
    if (dragMode == 0 && insideViewport(state, mx, my))
    {
      if (FlxG.mouse.justPressed) dragMode = FlxG.keys.pressed.ALT || FlxG.keys.pressed.SHIFT ? 2 : 1;
      else if (FlxG.mouse.justPressedRight || FlxG.mouse.justPressedMiddle) dragMode = 2;
      if (dragMode != 0)
      {
        lastX = mx;
        lastY = my;
        return false;
      }
    }
    if (dragMode == 0) return false;
    if (!FlxG.mouse.pressed && !FlxG.mouse.pressedRight && !FlxG.mouse.pressedMiddle)
    {
      dragMode = 0;
      return false;
    }
    final dx:Float = mx - lastX;
    final dy:Float = my - lastY;
    lastX = mx;
    lastY = my;
    if (dx == 0 && dy == 0) return false;
    if (dragMode == 1)
    {
      yaw = wrapAngle(yaw - dx * ORBIT_SPEED);
      pitch = clampPitch(pitch + dy * ORBIT_SPEED);
    }
    else
    {
      panBy(state, dx, dy);
    }
    return true;
  }

  static function handleKeys(state:CameraEditorState, elapsed:Float):Bool
  {
    if (state.isHaxeUIFocused || FlxG.keys.pressed.CONTROL) return false;
    final speed:Float = (FlxG.keys.pressed.SHIFT ? 180 : 60) * elapsed;
    var changed:Bool = false;
    if (FlxG.keys.pressed.J)
    {
      yaw = wrapAngle(yaw + speed);
      changed = true;
    }
    if (FlxG.keys.pressed.L)
    {
      yaw = wrapAngle(yaw - speed);
      changed = true;
    }
    if (FlxG.keys.pressed.I)
    {
      pitch = clampPitch(pitch + speed);
      changed = true;
    }
    if (FlxG.keys.pressed.K)
    {
      pitch = clampPitch(pitch - speed);
      changed = true;
    }
    if (FlxG.keys.pressed.U)
    {
      roll = wrapAngle(roll - speed);
      changed = true;
    }
    if (FlxG.keys.pressed.O)
    {
      roll = wrapAngle(roll + speed);
      changed = true;
    }
    return changed;
  }

  static function wrapAngle(value:Float):Float
  {
    var result:Float = value % 360;
    if (result > 180) result -= 360;
    if (result < -180) result += 360;
    return result;
  }

  static function panBy(state:CameraEditorState, dx:Float, dy:Float):Void
  {
    final viewHeight:Float = state.currentStage?.stage3D?.viewHeight() ?? FlxG.height;
    final distance:Float = Stage3D.cameraDistance(fov, viewHeight);
    final zoom:Float = state.camGame != null && state.camGame.zoom > 0 ? state.camGame.zoom : 1;
    final scale:Float = Math.max(0.1, (distance + dolly) / distance) / zoom;
    final a:Float = yaw * Math.PI / 180;
    panX -= dx * scale * Math.cos(a);
    panY -= dy * scale;
  }

  public static function onZoom(state:CameraEditorState, e:CameraViewportEvent):Bool
  {
    if (!active || playing(state)) return active;
    final viewHeight:Float = state.currentStage?.stage3D?.viewHeight() ?? FlxG.height;
    final distance:Float = Stage3D.cameraDistance(fov, viewHeight);
    final step:Float = Math.max(-distance * 0.1, Math.min(distance * 0.1, e.zoomDelta * DOLLY_SPEED));
    dolly = Math.max(-distance * 0.85, Math.min(distance * 4, dolly - step));
    apply(state);
    return true;
  }

  public static function onGesturePan(state:CameraEditorState, e:CameraViewportEvent):Bool
  {
    if (!active || playing(state)) return active;
    if (touchCount() > 1) panBy(state, e.panDeltaX, e.panDeltaY);
    else
    {
      yaw = wrapAngle(yaw + e.panDeltaX * ORBIT_SPEED * 0.1);
      pitch = clampPitch(pitch - e.panDeltaY * ORBIT_SPEED * 0.1);
    }
    apply(state);
    return true;
  }

  public static function blocksPan():Bool
  {
    return active;
  }

  static function buildPanel(state:CameraEditorState):Void
  {
    destroyPanel(state);
    final built = EditorUI.panel(PANEL_WIDTH, PANEL_HEIGHT);
    final scroll:ScrollView = built.scroll;
    final content = built.content;
    scroll.cameras = [state.camHUD];
    scroll.scrollFactor.set();
    scroll.left = FlxG.width - PANEL_WIDTH - 10;
    scroll.top = 45;
    scroll.zIndex = 99999;

    content.addComponent(EditorUI.title('3D Camera'));
    addStepper(state, content, 'Yaw', 'yaw', -180, 180, 1, 1);
    addStepper(state, content, 'Pitch', 'pitch', -MAX_PITCH, MAX_PITCH, 1, 1);
    addStepper(state, content, 'Roll', 'roll', -180, 180, 1, 1);
    addStepper(state, content, 'FOV', 'fov', 10, 150, 1, 1);
    addStepper(state, content, 'Dolly', 'dolly', -5000, 20000, 10, 0);
    addStepper(state, content, 'Pan X', 'panX', -20000, 20000, 10, 0);
    addStepper(state, content, 'Pan Y', 'panY', -20000, 20000, 10, 0);

    content.addComponent(EditorUI.check('Whole Stage (Diorama)', useDiorama, function(selected:Bool):Void
    {
      useDiorama = selected;
      state.currentStage?.stage3D?.setDiorama(useDiorama);
    }));

    final viewRow = EditorUI.row();
    viewRow.addComponent(EditorUI.button('Front', () -> setView(state, 0, 0)));
    viewRow.addComponent(EditorUI.button('Side', () -> setView(state, 60, 0)));
    viewRow.addComponent(EditorUI.button('Top', () -> setView(state, 0, -60)));
    content.addComponent(viewRow);

    final resetRow = EditorUI.row();
    resetRow.addComponent(EditorUI.button('Reset', function():Void
    {
      resetOrbit();
      apply(state);
    }));
    resetRow.addComponent(EditorUI.button('Load Selected', function():Void
    {
      loadFromSelection(state);
      apply(state);
    }));
    content.addComponent(resetRow);

    content.addComponent(EditorUI.button('Add 3D Camera Event at Playhead', () -> addEvent(state)));
    content.addComponent(EditorUI.button('Apply to Selected 3D Event', () -> applyToSelected(state)));
    content.addComponent(EditorUI.button('Exit 3D Mode', () -> setActive(state, false)));

    infoLabel = EditorUI.wrapLabel('Drag: orbit  |  Right/Alt drag: pan  |  Scroll/Pinch: dolly  |  IJKL: orbit  |  U/O: roll');
    content.addComponent(infoLabel);

    state.add(scroll);
    panel = scroll;
    syncSteppers();
  }

  static function addStepper(state:CameraEditorState, content:haxe.ui.core.Component, title:String, field:String, min:Float, max:Float, step:Float,
      precision:Int):Void
  {
    final stepper:NumberStepper = EditorUI.stepper(getField(field), min, max, step, precision);
    stepper.onChange = function(_:UIEvent):Void
    {
      if (syncing) return;
      setField(field, EditorUI.stepperValue(stepper, getField(field)));
      apply(state);
    };
    steppers.set(field, stepper);
    content.addComponent(EditorUI.labeled(title, stepper, 80));
  }

  static function getField(field:String):Float
  {
    return switch (field)
    {
      case 'yaw': yaw;
      case 'pitch': pitch;
      case 'roll': roll;
      case 'fov': fov;
      case 'dolly': dolly;
      case 'panX': panX;
      case 'panY': panY;
      default: 0;
    }
  }

  static function setField(field:String, value:Float):Void
  {
    switch (field)
    {
      case 'yaw':
        yaw = wrapAngle(value);
      case 'pitch':
        pitch = clampPitch(value);
      case 'roll':
        roll = wrapAngle(value);
      case 'fov':
        fov = Math.max(10, Math.min(150, value));
      case 'dolly':
        dolly = value;
      case 'panX':
        panX = value;
      case 'panY':
        panY = value;
      default:
    }
  }

  static function syncSteppers():Void
  {
    syncing = true;
    for (field in FIELDS)
    {
      final stepper:Null<NumberStepper> = steppers.get(field);
      if (stepper == null) continue;
      final value:Float = Math.round(getField(field) * 10) / 10;
      if (stepper.pos != value) stepper.pos = value;
    }
    syncing = false;
  }

  static function setView(state:CameraEditorState, newYaw:Float, newPitch:Float):Void
  {
    yaw = newYaw;
    pitch = clampPitch(newPitch);
    roll = 0;
    apply(state);
  }

  static function destroyPanel(state:CameraEditorState):Void
  {
    if (panel != null)
    {
      state.remove(panel, true);
      panel.destroy();
    }
    panel = null;
    steppers = [];
    infoLabel = null;
  }

  static function eventValue(state:CameraEditorState, base:Dynamic):Dynamic
  {
    final values:Dynamic = currentValues(state);
    final result:Dynamic = base != null ? Reflect.copy(base) : {};
    Reflect.setField(result, 'mode', 'set');
    for (field in funkin.play.event.Camera3DSongEvent.FIELDS)
    {
      Reflect.setField(result, field, Math.round(Reflect.field(values, field) * 100) / 100);
    }
    Reflect.setField(result, 'diorama', useDiorama);
    if (!Reflect.hasField(result, 'ease')) Reflect.setField(result, 'ease', 'INSTANT');
    return result;
  }

  static function addEvent(state:CameraEditorState):Void
  {
    final layers = state.timeline.viewport.layers;
    final selectedLayer = layers[state.timeline.viewport.selectedLayerIndex];
    final layerName:Null<String> = selectedLayer == null || selectedLayer.name == 'Default' ? null : selectedLayer.name;
    final time:Float = state.timeline.snapMs(state.pastePositionMs());
    final eventData:SongEventData = new SongEventData(time, EVENT_KIND, eventValue(state, null), layerName);
    CameraEditorCommandHandler.performCommand(state, new AddEventCommand(eventData));
    state.selectedSongEvent = eventData;
    state.showToast('Added 3D Camera event');
  }

  static function applyToSelected(state:CameraEditorState):Void
  {
    final event:Null<SongEventData> = selectedCameraEvent(state);
    if (event == null)
    {
      state.showToast('Select a 3D Camera event first');
      return;
    }
    final raw:SongEventDataRaw = event;
    final before:Dynamic = Reflect.copy(raw.value);
    raw.value = eventValue(state, raw.value);
    final after:Dynamic = Reflect.copy(raw.value);
    EditEventPropertiesCommand.push(state, [event], [before], [after]);
    state.showToast('Updated 3D Camera event');
  }
}
#end
