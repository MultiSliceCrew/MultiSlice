package funkin.ui.debug.scene3d;

#if (FEATURE_HAXEUI && FEATURE_FOXLITE)
import flixel.text.FlxText;
import flixel.util.FlxColor;
import foxlite.FoxCamera;
import foxlite.FoxModel;
import foxlite.FoxScene;
import foxlite.FoxShader;
import foxlite.material.FoxMaterial;
import foxlite.mesh.FoxLineMesh;
import funkin.data.scene3d.Scene3DData;
import funkin.graphics.FunkinCamera;
import funkin.graphics.scene3d.Scene3DInstance;
import funkin.graphics.scene3d.Scene3DOrbit;
import funkin.input.Cursor;
import funkin.ui.debug.EditorUI;
import funkin.util.FileUtil;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.components.TextField;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.VBox;
import haxe.ui.core.Screen;
import haxe.ui.containers.dialogs.Dialogs;
import haxe.ui.util.Shortcuts;
import openfl.geom.Vector3D;

using StringTools;

class Scene3DEditorState extends UIState
{
  static final PANEL_WIDTH:Int = 420;

  static final CLICK_DISTANCE:Float = 6;

  static final PICK_RADIUS:Float = 48;

  static final TOOLS:Array<String> = ['orbit', 'move', 'rotate', 'scale'];

  static final AXES:Array<String> = ['free', 'x', 'y', 'z'];

  static final HISTORY_LIMIT:Int = 100;

  var data:Dynamic;

  var filePath:String = '';

  var instance:Scene3DInstance;

  var foxScene:FoxScene;

  var camera3D:FoxCamera;

  var orbit:Scene3DOrbit = new Scene3DOrbit();

  var gizmo:Null<FoxModel> = null;

  var grid:Null<FoxModel> = null;

  var camUI:FunkinCamera;

  var viewWidth:Int = 0;

  var viewHeight:Int = 0;

  var selected:String = '';

  var tool:String = 'orbit';

  var axis:String = 'free';

  var syncing:Bool = false;

  var dirty:Bool = false;

  var inspectorDirty:Bool = false;

  var dragButton:Int = 0;

  var dragStartX:Float = 0;

  var dragStartY:Float = 0;

  var lastX:Float = 0;

  var lastY:Float = 0;

  var dragMoved:Bool = false;

  var transforming:Bool = false;

  var history:Array<String> = [];

  var future:Array<String> = [];

  var snapshot:String = '';

  var savedSnapshot:String = '';

  var shortcuts:Null<Shortcuts> = null;

  var historyTimer:Float = 0;

  var objectDropDown:DropDown;

  var nameField:TextField;

  var kindDropDown:DropDown;

  var toolDropDown:DropDown;

  var axisDropDown:DropDown;

  var inspector:VBox;

  var sceneFields:VBox;

  var statusLabel:Label;

  var hud:FlxText;

  var diagnostics:FlxText;

  var showDiagnostics:Bool = false;

  var autoDiagnostics:Bool = false;

  var framesDrawn:Int = 0;

  var blankFrames:Int = 0;

  var layoutWidth:Int = 0;

  var layoutHeight:Int = 0;

  var panelScroll:Null<ScrollView> = null;

  var vectorSteppers:Map<String, Array<NumberStepper>> = [];

  static var clipboard:Null<Dynamic> = null;

  var snapEnabled:Bool = false;

  var dragRaw:Null<Array<Float>> = null;

  public function new(?initialData:Dynamic, ?path:String)
  {
    super();
    data = initialData != null ? Scene3DData.normalize(Scene3DData.copy(initialData)) : Scene3DData.defaults('game');
    if (path != null) filePath = path;
  }

  override public function create():Void
  {
    FlxG.sound.music?.stop();

    final camBackground:FunkinCamera = new FunkinCamera('scene3DEditorBackground');
    camBackground.bgColor = 0xFF101018;
    camUI = new FunkinCamera('scene3DEditorUI');
    camUI.bgColor.alpha = 0;
    FlxG.cameras.reset(camBackground);
    FlxG.cameras.add(camUI, false);
    FlxG.cameras.setDefaultDrawTarget(camBackground, true);

    super.create();
    root.cameras = [camUI];
    root.scrollFactor.set();

    viewWidth = FlxG.width - PANEL_WIDTH;
    viewHeight = FlxG.height;
    foxScene = new FoxScene(viewWidth, viewHeight);
    foxScene.antialiasing = true;
    foxScene.setPosition(PANEL_WIDTH, 0);
    foxScene.scrollFactor.set();
    camera3D = new FoxCamera(0, 0, 0, 0xFF202028);
    camera3D.near = 0.05;
    camera3D.far = 3000;
    camera3D.fov = 60;
    foxScene.foxCameras.push(camera3D);
    add(foxScene);

    instance = new Scene3DInstance(data, 'data/${Scene3DData.PATH_PREFIX}');
    foxScene.add(instance.root);
    final helperErrors:Array<String> = [];
    try
    {
      grid = createGrid();
      foxScene.add(grid);
    }
    catch (e:Dynamic)
    {
      grid = null;
      helperErrors.push('grid: $e');
    }
    try
    {
      gizmo = createGizmo();
      foxScene.add(gizmo);
    }
    catch (e:Dynamic)
    {
      gizmo = null;
      helperErrors.push('gizmo: $e');
    }
    instance.applyEnvironment(foxScene, camera3D);
    orbit.focus(0, 0.5, 0, 10);
    orbit.yaw = 30;
    orbit.pitch = -25;

    hud = new FlxText(PANEL_WIDTH + 10, 8, viewWidth - 20, '', 14);
    hud.setBorderStyle(OUTLINE, FlxColor.BLACK, 1);
    hud.scrollFactor.set();
    add(hud);

    diagnostics = new FlxText(PANEL_WIDTH + 10, 34, viewWidth - 20, '', 13);
    diagnostics.setBorderStyle(OUTLINE, FlxColor.BLACK, 1);
    diagnostics.color = 0xFFFFD27A;
    diagnostics.scrollFactor.set();
    diagnostics.visible = false;
    add(diagnostics);
    layoutWidth = FlxG.width;
    layoutHeight = FlxG.height;
    foxlite.renderer.FoxRenderer.onIssue.add(onRendererIssue);

    buildPanel();
    selected = instance.names()[0] ?? '';
    snapshot = Scene3DData.serialize(data);
    savedSnapshot = snapshot;
    refreshAll();
    buildShortcuts();

    #if FEATURE_TOUCH_CONTROLS
    addBackButton(FlxG.width - 230, FlxG.height - 160, FlxColor.WHITE, exitEditor, 0.5);
    #end

    Cursor.show();
    final problems:Array<String> = helperErrors.concat(instance.errors);
    if (problems.length > 0) setStatus('Some parts could not be built: ' + problems.join(' | '));
    else
      setStatus('Left drag orbits, right drag pans, wheel zooms. Click an object to select it.');
  }

  function lineMaterial():FoxMaterial
  {
    final material:FoxMaterial = new FoxMaterial(FoxShader.fromAsset(FoxShader.BASIC, ['SOLID', 'UNSHADED', 'VERTEX_COLORS']));
    material.renderMode = 1;
    material.lineWidth = 1;
    return material;
  }

  function createGrid():FoxModel
  {
    final mesh:FoxLineMesh = new FoxLineMesh(lineMaterial());
    final size:Int = 20;
    for (index in -size...size + 1)
    {
      final color:FlxColor = index == 0 ? 0xFF606070 : 0xFF34343E;
      mesh.addLine(new Vector3D(index, 0, -size), new Vector3D(index, 0, size), index == 0 ? 0xFF3060FF : color, index == 0 ? 0xFF3060FF : color);
      mesh.addLine(new Vector3D(-size, 0, index), new Vector3D(size, 0, index), index == 0 ? 0xFFFF4040 : color, index == 0 ? 0xFFFF4040 : color);
    }
    mesh.build();
    final model:FoxModel = new FoxModel(0, 0, 0);
    model.frustumCulling = false;
    model.castShadows = false;
    model.addMesh(mesh);
    return model;
  }

  function createGizmo():FoxModel
  {
    final material:FoxMaterial = lineMaterial();
    material.depthTest = false;
    material.renderPriority = 100;
    material.lineWidth = 3;
    final mesh:FoxLineMesh = new FoxLineMesh(material);
    final origin:Vector3D = new Vector3D(0, 0, 0);
    mesh.addLine(origin, new Vector3D(1, 0, 0), 0xFFFF4040, 0xFFFF4040);
    mesh.addLine(origin, new Vector3D(0, 1, 0), 0xFF40FF40, 0xFF40FF40);
    mesh.addLine(origin, new Vector3D(0, 0, 1), 0xFF4080FF, 0xFF4080FF);
    mesh.build();
    final model:FoxModel = new FoxModel(0, 0, 0);
    model.frustumCulling = false;
    model.castShadows = false;
    model.addMesh(mesh);
    return model;
  }

  function buildPanel():Void
  {
    final built = EditorUI.panel(PANEL_WIDTH, FlxG.height);
    final scroll:ScrollView = built.scroll;
    panelScroll = scroll;
    final panel:VBox = built.content;
    scroll.cameras = [camUI];
    scroll.scrollFactor.set();
    add(scroll);

    panel.addComponent(EditorUI.title('3D Editor'));

    final fileRow:HBox = EditorUI.row();
    fileRow.addComponent(EditorUI.button('New', askNewScene));
    fileRow.addComponent(EditorUI.button('Open', openFile));
    fileRow.addComponent(EditorUI.button('Save', saveFile));
    fileRow.addComponent(EditorUI.button('Play', playScene));
    panel.addComponent(fileRow);

    final historyRow:HBox = EditorUI.row();
    historyRow.addComponent(EditorUI.button('Undo', undo));
    historyRow.addComponent(EditorUI.button('Redo', redo));
    historyRow.addComponent(EditorUI.button('Exit', exitEditor));
    panel.addComponent(historyRow);

    final modScenes:Array<String> = listModScenes();
    if (modScenes.length > 0)
    {
      final modDropDown:DropDown = EditorUI.dropDown(modScenes, true);
      final modRow:HBox = EditorUI.row();
      modRow.addComponent(modDropDown);
      modRow.addComponent(EditorUI.button('Load', () -> loadModScene(EditorUI.selectedId(modDropDown, ''))));
      panel.addComponent(EditorUI.labeled('Mod Scene', modRow, 100));
    }

    panel.addComponent(EditorUI.title('Scene'));
    nameField = EditorUI.textField(Scene3DData.string(data, 'name', 'Untitled'));
    nameField.onChange = _ -> if (!syncing) data.name = nameField.text;
    panel.addComponent(EditorUI.labeled('Name', nameField, 100));
    kindDropDown = EditorUI.dropDown(Scene3DData.KINDS);
    kindDropDown.onChange = _ -> if (!syncing)
    {
      data.kind = EditorUI.selectedId(kindDropDown, 'game');
      rebuildSceneFields();
    };
    panel.addComponent(EditorUI.labeled('Kind', kindDropDown, 100));

    panel.addComponent(EditorUI.title('Tools'));
    toolDropDown = EditorUI.dropDown(TOOLS);
    toolDropDown.onChange = _ -> if (!syncing) setTool(EditorUI.selectedId(toolDropDown, 'orbit'));
    panel.addComponent(EditorUI.labeled('Tool (Q W E R)', toolDropDown, 140));
    axisDropDown = EditorUI.dropDown(AXES);
    axisDropDown.onChange = _ -> if (!syncing) setAxis(EditorUI.selectedId(axisDropDown, 'free'));
    panel.addComponent(EditorUI.labeled('Axis (X Y Z)', axisDropDown, 140));

    panel.addComponent(EditorUI.title('Add'));
    final addRow1:HBox = EditorUI.row();
    addRow1.addComponent(EditorUI.button('Cube', () -> addObject('cube', 'Cube')));
    addRow1.addComponent(EditorUI.button('Plane', () -> addObject('plane', 'Plane')));
    addRow1.addComponent(EditorUI.button('Sprite', () -> addObject('sprite', 'Sprite')));
    addRow1.addComponent(EditorUI.button('Model', () -> addObject('model', 'Model')));
    panel.addComponent(addRow1);
    final addRow2:HBox = EditorUI.row();
    addRow2.addComponent(EditorUI.button('Empty', () -> addObject('empty', 'Empty')));
    addRow2.addComponent(EditorUI.button('Point', () -> addObject('pointLight', 'Point Light')));
    addRow2.addComponent(EditorUI.button('Spot', () -> addObject('spotLight', 'Spot Light')));
    addRow2.addComponent(EditorUI.button('Sun', () -> addObject('directionalLight', 'Sun')));
    panel.addComponent(addRow2);
    final addRow3:HBox = EditorUI.row();
    addRow3.addComponent(EditorUI.button('Sphere', () -> addObject('sphere', 'Sphere')));
    addRow3.addComponent(EditorUI.button('Cylinder', () -> addObject('cylinder', 'Cylinder')));
    addRow3.addComponent(EditorUI.button('Cone', () -> addObject('cone', 'Cone')));
    addRow3.addComponent(EditorUI.button('Torus', () -> addObject('torus', 'Torus')));
    addRow3.addComponent(EditorUI.button('Floor', () -> addObject('floor', 'Floor')));
    panel.addComponent(addRow3);

    panel.addComponent(EditorUI.title('Objects'));
    objectDropDown = EditorUI.dropDown([], true);
    objectDropDown.onChange = _ -> if (!syncing) select(EditorUI.selectedId(objectDropDown, ''));
    panel.addComponent(objectDropDown);
    final objectRow:HBox = EditorUI.row();
    objectRow.addComponent(EditorUI.button('Duplicate', duplicateSelected));
    objectRow.addComponent(EditorUI.button('Delete', deleteSelected));
    objectRow.addComponent(EditorUI.button('Focus', focusSelected));
    panel.addComponent(objectRow);

    inspector = new VBox();
    inspector.percentWidth = 100;
    panel.addComponent(inspector);

    sceneFields = new VBox();
    sceneFields.percentWidth = 100;
    panel.addComponent(sceneFields);

    panel.addComponent(EditorUI.wrapLabel('Left drag orbits (or uses the tool), right drag pans, wheel zooms. Click picks objects. F focuses, Delete removes, Ctrl+D duplicates, Ctrl+Z/Y undo/redo, Ctrl+S saves, P plays.'));
    statusLabel = EditorUI.wrapLabel('');
    statusLabel.customStyle.marginTop = 6;
    panel.addComponent(statusLabel);
  }

  function listModScenes():Array<String>
  {
    final prefix:String = 'assets/data/${Scene3DData.PATH_PREFIX}';
    final result:Array<String> = [];
    for (path in openfl.utils.Assets.list(TEXT))
    {
      if (!path.startsWith(prefix) || !path.endsWith('.json')) continue;
      final id:String = path.substr(prefix.length, path.length - prefix.length - 5);
      if (!result.contains(id)) result.push(id);
    }
    result.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
    return result;
  }

  function refreshAll():Void
  {
    instance.sync();
    instance.applyEnvironment(foxScene, camera3D);
    if (instance.get(selected) == null) selected = instance.names()[0] ?? '';
    syncing = true;
    nameField.text = Scene3DData.string(data, 'name', 'Untitled');
    EditorUI.select(kindDropDown, Scene3DData.string(data, 'kind', 'game'));
    EditorUI.select(toolDropDown, tool);
    EditorUI.select(axisDropDown, axis);
    syncing = false;
    refreshObjectList();
    rebuildInspector();
    rebuildSceneFields();
  }

  function refreshObjectList():Void
  {
    syncing = true;
    EditorUI.setItems(objectDropDown, instance.names(), selected);
    syncing = false;
  }

  function markDirty():Void
  {
    dirty = true;
  }

  function selectedEntry():Null<Dynamic>
  {
    return selected.length > 0 ? Scene3DData.findObject(data, selected) : null;
  }

  function select(name:String):Void
  {
    if (name == selected) return;
    selected = name;
    syncing = true;
    EditorUI.select(objectDropDown, name);
    syncing = false;
    rebuildInspector();
  }

  function setTool(value:String):Void
  {
    tool = TOOLS.contains(value) ? value : 'orbit';
    syncing = true;
    EditorUI.select(toolDropDown, tool);
    syncing = false;
  }

  function setAxis(value:String):Void
  {
    axis = AXES.contains(value) ? value : 'free';
    syncing = true;
    EditorUI.select(axisDropDown, axis);
    syncing = false;
  }

  function addObject(type:String, baseName:String):Void
  {
    final name:String = Scene3DData.uniqueName(data, baseName);
    final entry:Dynamic = Scene3DData.objectDefaults(type, name);
    if (type != 'directionalLight')
    {
      final position:Array<Float> = Scene3DData.vector(entry, 'position', 0);
      entry.position = [round(orbit.targetX), position[1] + Math.max(0, round(orbit.targetY)), round(orbit.targetZ)];
    }
    Scene3DData.objects(data).push(entry);
    selected = name;
    afterStructureChange();
    setStatus('Added $name.');
  }

  function duplicateSelected():Void
  {
    final entry:Null<Dynamic> = selectedEntry();
    if (entry == null) return;
    final copy:Dynamic = Scene3DData.copy(entry);
    copy.name = Scene3DData.uniqueName(data, selected);
    final list:Array<Dynamic> = Scene3DData.objects(data);
    list.insert(list.indexOf(entry) + 1, copy);
    selected = copy.name;
    afterStructureChange();
    setStatus('Duplicated into ${copy.name}.');
  }

  function deleteSelected():Void
  {
    final entry:Null<Dynamic> = selectedEntry();
    if (entry == null) return;
    final removed:String = selected;
    Scene3DData.objects(data).remove(entry);
    for (other in Scene3DData.objects(data))
    {
      if (Scene3DData.string(other, 'parent', '') == removed) other.parent = '';
    }
    selected = '';
    afterStructureChange();
    setStatus('Deleted $removed.');
  }

  function copySelected():Void
  {
    final entry:Null<Dynamic> = selectedEntry();
    if (entry == null) return;
    clipboard = Scene3DData.copy(entry);
    setStatus('Copied $selected.');
  }

  function pasteClipboard():Void
  {
    if (clipboard == null)
    {
      setStatus('Nothing to paste. Copy an object with Ctrl+C first.');
      return;
    }
    final copy:Dynamic = Scene3DData.copy(clipboard);
    copy.name = Scene3DData.uniqueName(data, Scene3DData.string(copy, 'name', 'Object'));
    if (instance.get(Scene3DData.string(copy, 'parent', '')) == null) copy.parent = '';
    if (Scene3DData.string(copy, 'type', '') != 'directionalLight')
    {
      final position:Array<Float> = Scene3DData.vector(copy, 'position', 0);
      copy.position = [round(orbit.targetX), position[1], round(orbit.targetZ)];
    }
    Scene3DData.objects(data).push(copy);
    selected = copy.name;
    afterStructureChange();
    setStatus('Pasted ${copy.name}.');
  }

  function toggleSnap():Void
  {
    snapEnabled = !snapEnabled;
    setStatus(snapEnabled ? 'Snapping on: 0.25 units, 15 degrees, 0.1 scale. Hold Ctrl to move freely.' : 'Snapping off. Hold Ctrl to snap.');
    updateHud();
  }

  function viewFrom(yaw:Float, pitch:Float, name:String):Void
  {
    orbit.yaw = yaw;
    orbit.pitch = pitch;
    setStatus('$name view.');
  }

  function cycleSelection(step:Int):Void
  {
    final names:Array<String> = instance.names();
    if (names.length == 0) return;
    final index:Int = names.indexOf(selected);
    select(names[((index < 0 ? 0 : index + step) % names.length + names.length) % names.length]);
  }

  function focusSelected():Void
  {
    final position:Null<Vector3D> = instance.worldPosition(selected);
    if (position == null) return;
    orbit.focus(position.x, position.y, position.z, Math.min(orbit.distance, 6));
  }

  function afterStructureChange():Void
  {
    instance.sync();
    if (instance.get(selected) == null) selected = instance.names()[0] ?? '';
    refreshObjectList();
    rebuildInspector();
    rebuildSceneFields();
    commitHistory();
  }

  function rebuildInspector():Void
  {
    syncing = true;
    inspector.removeAllComponents();
    vectorSteppers.clear();
    final entry:Null<Dynamic> = selectedEntry();
    if (entry == null)
    {
      inspector.addComponent(EditorUI.title('Inspector'));
      inspector.addComponent(EditorUI.wrapLabel('Nothing selected.'));
      syncing = false;
      return;
    }
    final type:String = Scene3DData.string(entry, 'type', 'empty');
    inspector.addComponent(EditorUI.title('Inspector: $type'));

    final nameInput:TextField = EditorUI.textField(selected);
    nameInput.onChange = _ -> if (!syncing) renameSelected(nameInput.text);
    inspector.addComponent(EditorUI.labeled('Name', nameInput, 100));

    final parents:Array<String> = ['(none)'].concat([for (name in instance.names()) if (name != selected) name]);
    final parentDropDown:DropDown = EditorUI.dropDown(parents, true);
    final currentParent:String = Scene3DData.string(entry, 'parent', '');
    EditorUI.select(parentDropDown, currentParent.length > 0 ? currentParent : '(none)');
    parentDropDown.onChange = _ -> if (!syncing)
    {
      final value:String = EditorUI.selectedId(parentDropDown, '(none)');
      entry.parent = value == '(none)' ? '' : value;
      markDirty();
    };
    inspector.addComponent(EditorUI.labeled('Parent', parentDropDown, 100));

    inspector.addComponent(EditorUI.check('Visible', Scene3DData.bool(entry, 'visible', true), value ->
    {
      entry.visible = value;
      markDirty();
    }));

    vectorRow(entry, 'position', 'Position', 0.1, 2, -10000, 10000);
    vectorRow(entry, 'rotation', 'Rotation', 5, 1, -360, 360);
    if (!Scene3DData.isLight(type)) vectorRow(entry, 'scale', 'Scale', 0.1, 2, -1000, 1000);

    switch (type)
    {
      case 'cube':
        vectorRow(entry, 'size', 'Size', 0.1, 2, 0.01, 1000);
        materialFields(entry);
      case 'plane':
        vectorRow(entry, 'size', 'Size', 0.1, 2, 0.01, 1000, 2);
        materialFields(entry);
      case 'sphere' | 'cylinder' | 'cone' | 'torus' | 'floor':
        vectorRow(entry, 'size', type == 'torus' ? 'Ring / Tube' : 'Size', 0.1, 2, 0.01, 1000, type == 'sphere' ? 1 : (type == 'floor' ? 3 : 2));
        numberRow(entry, 'segments', 'Segments', 24, 3, 128, 1, 0);
        if (type == 'floor') numberRow(entry, 'tiling', 'Texture Tiling', 1, 0.01, 100, 0.5, 2);
        textRow(entry, 'asset', 'Texture', 'images/path (optional)');
        materialFields(entry);
      case 'sprite':
        textRow(entry, 'asset', 'Image', 'images/path or mod image key');
        vectorRow(entry, 'size', 'Size', 0.1, 2, 0, 1000, 2);
        checkRow(entry, 'billboard', 'Face the Camera', false);
        materialFields(entry);
      case 'model':
        textRow(entry, 'asset', 'Model', 'models/thing.glb (.gltf .obj)');
        final clips:Array<String> = ['(none)'].concat(instance.animationNames(selected));
        final clipDropDown:DropDown = EditorUI.dropDown(clips);
        final currentClip:String = Scene3DData.string(entry, 'animation', '');
        EditorUI.select(clipDropDown, currentClip.length > 0 ? currentClip : '(none)');
        clipDropDown.onChange = _ -> if (!syncing)
        {
          final value:String = EditorUI.selectedId(clipDropDown, '(none)');
          entry.animation = value == '(none)' ? '' : value;
          markDirty();
        };
        inspector.addComponent(EditorUI.labeled('Animation', clipDropDown, 100));
        checkRow(entry, 'castShadows', 'Cast Shadows', true);
      case 'pointLight' | 'spotLight' | 'directionalLight':
        textRow(entry, 'color', 'Color', '#FFFFFF');
        numberRow(entry, 'energy', 'Energy', 1, 0, 100, 0.1, 2);
        if (type != 'directionalLight') numberRow(entry, 'range', 'Range', 8, 0.1, 1000, 0.5, 1);
        checkRow(entry, 'shadow', 'Shadows', false);
      default:
    }
    syncing = false;
  }

  function materialFields(entry:Dynamic):Void
  {
    textRow(entry, 'color', 'Color', '#FFFFFF');
    numberRow(entry, 'alpha', 'Alpha', 1, 0, 1, 0.05, 2);
    textRow(entry, 'emissive', 'Glow', '#000000');
    numberRow(entry, 'roughness', 'Roughness', 0.5, 0, 1, 0.05, 2);
    numberRow(entry, 'metallic', 'Metallic', 0, 0, 1, 0.05, 2);
    checkRow(entry, 'unshaded', 'Unshaded', false);
    checkRow(entry, 'castShadows', 'Cast Shadows', true);
  }

  function vectorRow(entry:Dynamic, field:String, title:String, step:Float, precision:Int, min:Float, max:Float, count:Int = 3):Void
  {
    final fallback:Float = field == 'scale' || field == 'size' ? 1 : 0;
    final values:Array<Float> = Scene3DData.vector(entry, field, fallback);
    final row:HBox = EditorUI.row();
    final label:Label = EditorUI.label(title, 70);
    row.addComponent(label);
    final steppers:Array<NumberStepper> = [];
    for (index in 0...count)
    {
      final stepper:NumberStepper = EditorUI.stepper(values[index], min, max, step, precision);
      stepper.percentWidth = count == 2 ? 48 : 32;
      stepper.onChange = _ -> if (!syncing)
      {
        final current:Array<Float> = Scene3DData.vector(entry, field, fallback);
        current[index] = EditorUI.stepperValue(stepper, current[index]);
        Reflect.setField(entry, field, current);
        markDirty();
      };
      steppers.push(stepper);
      row.addComponent(stepper);
    }
    vectorSteppers.set(field, steppers);
    inspector.addComponent(row);
  }

  function textRow(entry:Dynamic, field:String, title:String, placeholder:String, ?target:VBox):Void
  {
    final input:TextField = EditorUI.textField(Scene3DData.string(entry, field, ''), placeholder);
    input.onChange = _ -> if (!syncing)
    {
      Reflect.setField(entry, field, input.text);
      markDirty();
    };
    (target ?? inspector).addComponent(EditorUI.labeled(title, input, 100));
  }

  function numberRow(entry:Dynamic, field:String, title:String, fallback:Float, min:Float, max:Float, step:Float, precision:Int, ?target:VBox):Void
  {
    final stepper:NumberStepper = EditorUI.stepper(Scene3DData.float(entry, field, fallback), min, max, step, precision);
    stepper.onChange = _ -> if (!syncing)
    {
      Reflect.setField(entry, field, EditorUI.stepperValue(stepper, fallback));
      markDirty();
    };
    (target ?? inspector).addComponent(EditorUI.labeled(title, stepper, 100));
  }

  function checkRow(entry:Dynamic, field:String, title:String, fallback:Bool, ?target:VBox):Void
  {
    (target ?? inspector).addComponent(EditorUI.check(title, Scene3DData.bool(entry, field, fallback), value ->
    {
      if (syncing) return;
      Reflect.setField(entry, field, value);
      markDirty();
    }));
  }

  function renameSelected(value:String):Void
  {
    final name:String = value.trim();
    final entry:Null<Dynamic> = selectedEntry();
    if (entry == null || name.length == 0 || name == selected) return;
    if (Scene3DData.findObject(data, name) != null)
    {
      setStatus('Another object is already called $name.');
      return;
    }
    for (other in Scene3DData.objects(data))
    {
      if (Scene3DData.string(other, 'parent', '') == selected) other.parent = name;
    }
    final settings:Dynamic = Reflect.field(data, 'camera');
    if (Scene3DData.string(settings, 'target', '') == selected) settings.target = name;
    final character:Dynamic = Reflect.field(data, 'character');
    if (Scene3DData.string(character, 'model', '') == selected) character.model = name;
    entry.name = name;
    selected = name;
    instance.sync();
    refreshObjectList();
  }

  function rebuildSceneFields():Void
  {
    syncing = true;
    sceneFields.removeAllComponents();

    final environment:Dynamic = Scene3DData.child(data, 'environment');
    sceneFields.addComponent(EditorUI.title('Environment'));
    textRow(environment, 'background', 'Background', '#202028', sceneFields);
    textRow(environment, 'ambient', 'Ambient', '#5A5A66', sceneFields);
    textRow(environment, 'sky', 'Sky Image', 'images/sky (panorama)', sceneFields);
    checkRow(environment, 'fog', 'Fog', false, sceneFields);
    textRow(environment, 'fogColor', 'Fog Color', '#202028', sceneFields);
    numberRow(environment, 'fogStart', 'Fog Start', 10, 0, 10000, 1, 1, sceneFields);
    numberRow(environment, 'fogEnd', 'Fog End', 60, 0, 10000, 1, 1, sceneFields);

    final settings:Dynamic = Scene3DData.child(data, 'camera');
    sceneFields.addComponent(EditorUI.title('Start Camera'));
    final modeDropDown:DropDown = EditorUI.dropDown(Scene3DData.CAMERA_MODES);
    EditorUI.select(modeDropDown, Scene3DData.string(settings, 'mode', 'orbit'));
    modeDropDown.onChange = _ -> if (!syncing) settings.mode = EditorUI.selectedId(modeDropDown, 'orbit');
    sceneFields.addComponent(EditorUI.labeled('Mode', modeDropDown, 100));
    final targets:Array<String> = ['(none)'].concat(instance.names());
    final targetDropDown:DropDown = EditorUI.dropDown(targets, true);
    final currentTarget:String = Scene3DData.string(settings, 'target', '');
    EditorUI.select(targetDropDown, currentTarget.length > 0 ? currentTarget : '(none)');
    targetDropDown.onChange = _ -> if (!syncing)
    {
      final value:String = EditorUI.selectedId(targetDropDown, '(none)');
      settings.target = value == '(none)' ? '' : value;
    };
    sceneFields.addComponent(EditorUI.labeled('Orbit Target', targetDropDown, 100));
    numberRow(settings, 'fov', 'FOV', 70, 10, 150, 1, 0, sceneFields);
    final cameraRow:HBox = EditorUI.row();
    cameraRow.addComponent(EditorUI.button('Use Current View', useCurrentView));
    cameraRow.addComponent(EditorUI.button('Go to Start View', goToStartView));
    sceneFields.addComponent(cameraRow);

    switch (Scene3DData.string(data, 'kind', 'game'))
    {
      case 'game':
        final game:Dynamic = Scene3DData.child(data, 'game');
        sceneFields.addComponent(EditorUI.title('Game'));
        final scriptInput:TextField = EditorUI.textField(Scene3DData.string(data, 'script', ''), 'Script class that extends Scene3DGame');
        scriptInput.onChange = _ -> if (!syncing) data.script = scriptInput.text.trim();
        sceneFields.addComponent(EditorUI.labeled('Script Class', scriptInput, 100));
        numberRow(game, 'playerSpeed', 'Player Speed', 5, 0, 1000, 0.5, 1, sceneFields);
        textRow(game, 'music', 'Music', 'music key', sceneFields);
        sceneFields.addComponent(EditorUI.wrapLabel('Start it from a script with funkin.ui.scene3d.Scene3DPlayState.start("your-scene-id").'));
      case 'character':
        final character:Dynamic = Scene3DData.child(data, 'character');
        final animations:Dynamic = Scene3DData.child(character, 'animations');
        sceneFields.addComponent(EditorUI.title('Character'));
        final modelDropDown:DropDown = EditorUI.dropDown(['(none)'].concat(instance.names()), true);
        final currentModel:String = Scene3DData.string(character, 'model', '');
        EditorUI.select(modelDropDown, currentModel.length > 0 ? currentModel : '(none)');
        modelDropDown.onChange = _ -> if (!syncing)
        {
          final value:String = EditorUI.selectedId(modelDropDown, '(none)');
          character.model = value == '(none)' ? '' : value;
          rebuildSceneFields();
        };
        sceneFields.addComponent(EditorUI.labeled('Animated Model', modelDropDown, 120));
        final clips:Array<String> = ['(none)'].concat(instance.animationNames(currentModel));
        for (animation in Scene3DData.CHARACTER_ANIMATIONS)
        {
          final clipDropDown:DropDown = EditorUI.dropDown(clips);
          final current:String = Scene3DData.string(animations, animation, '');
          EditorUI.select(clipDropDown, current.length > 0 ? current : '(none)');
          clipDropDown.onChange = _ -> if (!syncing)
          {
            final value:String = EditorUI.selectedId(clipDropDown, '(none)');
            Reflect.setField(animations, animation, value == '(none)' ? '' : value);
            if (value != '(none)' && currentModel.length > 0) instance.play(currentModel, value, true);
          };
          sceneFields.addComponent(EditorUI.labeled(animation, clipDropDown, 120));
        }
        sceneFields.addComponent(EditorUI.wrapLabel('Use it in a character JSON with "model3D": {"scene": "your-scene-id", "scale": 1, "offset": [0, 0]}.'));
      case 'stage':
        sceneFields.addComponent(EditorUI.title('Stage'));
        sceneFields.addComponent(EditorUI.wrapLabel('Add it to a stage JSON in "models": [{"assetPath": "data/scenes3d/your-scene-id.json", "position": [0, 0], "zIndex": 0}]. One unit is 100 pixels.'));
      default:
    }
    syncing = false;
  }

  function useCurrentView():Void
  {
    final settings:Dynamic = Scene3DData.child(data, 'camera');
    final position:Array<Float> = orbit.position();
    settings.position = [round(position[0]), round(position[1]), round(position[2])];
    settings.rotation = [round(orbit.pitch), round(orbit.yaw), 0.0];
    setStatus('Start camera set to the current view.');
    commitHistory();
  }

  function goToStartView():Void
  {
    final settings:Dynamic = Scene3DData.child(data, 'camera');
    final position:Array<Float> = Scene3DData.vector(settings, 'position', 0);
    final rotation:Array<Float> = Scene3DData.vector(settings, 'rotation', 0);
    orbit.yaw = rotation[1];
    orbit.pitch = Math.max(-Scene3DOrbit.MAX_PITCH, Math.min(Scene3DOrbit.MAX_PITCH, rotation[0]));
    final forward:Array<Float> = orbit.forward();
    orbit.focus(position[0] + forward[0] * orbit.distance, position[1] + forward[1] * orbit.distance, position[2] + forward[2] * orbit.distance);
  }

  static function round(value:Float):Float
  {
    return Math.round(value * 100) / 100;
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (dirty)
    {
      dirty = false;
      instance.sync();
      instance.applyEnvironment(foxScene, camera3D);
    }

    handleViewport();
    #if mobile
    handleTouch();
    #end

    if (FlxG.width != layoutWidth || FlxG.height != layoutHeight) relayout();
    if (FlxG.keys.justPressed.F3)
    {
      showDiagnostics = !showDiagnostics;
      autoDiagnostics = false;
    }

    orbit.apply(camera3D);
    camera3D.update(0);
    updateGizmo();
    updateHud();
    updateDiagnostics();

    historyTimer -= elapsed;
    if (historyTimer <= 0 && !FlxG.mouse.pressed && !transforming)
    {
      historyTimer = 0.4;
      commitHistory();
    }

    if (inspectorDirty && !transforming)
    {
      inspectorDirty = false;
      syncVectorSteppers();
    }

  }

  function overUI():Bool
  {
    final x:Float = FlxG.mouse.screenX;
    final y:Float = FlxG.mouse.screenY;
    return x < PANEL_WIDTH || Screen.instance.hasSolidComponentUnderPoint(x, y);
  }

  function handleViewport():Void
  {
    final x:Float = FlxG.mouse.screenX;
    final y:Float = FlxG.mouse.screenY;
    #if mobile
    if (FlxG.touches.list.length > 1)
    {
      dragButton = 0;
      transforming = false;
      return;
    }
    #end
    if (dragButton == 0)
    {
      if (overUI()) return;
      if (FlxG.mouse.wheel != 0) orbit.zoom(FlxG.mouse.wheel > 0 ? 0.88 : 1.12);
      if (FlxG.mouse.justPressed) dragButton = 1;
      else if (FlxG.mouse.justPressedRight) dragButton = 2;
      else if (FlxG.mouse.justPressedMiddle) dragButton = 3;
      if (dragButton == 0) return;
      dragStartX = lastX = x;
      dragStartY = lastY = y;
      dragMoved = false;
      transforming = false;
      return;
    }

    final released:Bool = switch (dragButton)
    {
      case 1: !FlxG.mouse.pressed;
      case 2: !FlxG.mouse.pressedRight;
      default: !FlxG.mouse.pressedMiddle;
    };
    final dx:Float = x - lastX;
    final dy:Float = y - lastY;
    lastX = x;
    lastY = y;
    if (!dragMoved && Math.abs(x - dragStartX) + Math.abs(y - dragStartY) > CLICK_DISTANCE) dragMoved = true;

    if (released)
    {
      if (!dragMoved && dragButton == 1) pick(x, y);
      dragRaw = null;
      if (transforming)
      {
        transforming = false;
        inspectorDirty = true;
        commitHistory();
      }
      dragButton = 0;
      return;
    }
    if (!dragMoved || (dx == 0 && dy == 0)) return;

    final panning:Bool = dragButton == 3 || (dragButton == 2) || (dragButton == 1 && FlxG.keys.pressed.SHIFT && tool == 'orbit');
    if (dragButton == 1 && tool != 'orbit' && selectedEntry() != null)
    {
      transforming = true;
      applyTool(dx, dy);
    }
    else if (panning)
    {
      orbit.pan(dx, dy, viewHeight, camera3D.fov);
    }
    else
    {
      orbit.orbit(-dx * 0.3, -dy * 0.3);
    }
  }

  #if mobile
  function handleTouch():Void
  {
    if (!funkin.util.TouchGestureUtil.update()) return;
    if (funkin.util.TouchGestureUtil.centerX < PANEL_WIDTH) return;
    final ratio:Float = funkin.util.TouchGestureUtil.zoomRatio;
    if (ratio != 1 && ratio > 0) orbit.zoom(1 / ratio);
    orbit.pan(funkin.util.TouchGestureUtil.panX, funkin.util.TouchGestureUtil.panY, viewHeight, camera3D.fov);
  }
  #end

  function screenPoint(position:Vector3D):Null<Array<Float>>
  {
    final cam:Array<Float> = orbit.position();
    final forward:Array<Float> = orbit.forward();
    final depth:Float = (position.x - cam[0]) * forward[0] + (position.y - cam[1]) * forward[1] + (position.z - cam[2]) * forward[2];
    if (depth <= camera3D.near) return null;
    final point = camera3D.getFlixelScreenPoint(position, viewWidth, viewHeight);
    final result:Array<Float> = [point.x + PANEL_WIDTH, point.y, depth];
    point.put();
    return result;
  }

  function pick(x:Float, y:Float):Void
  {
    final ray:foxlite.math.FoxRay = camera3D.screenRay(x - PANEL_WIDTH, y, viewWidth, viewHeight);
    final hit:Null<foxlite.math.FoxRay.FoxRayHit> = foxScene.raycast(ray);
    if (hit != null)
    {
      final owner:Null<String> = ownerOf(hit.object);
      if (owner != null)
      {
        select(owner);
        return;
      }
    }

    var best:String = '';
    var bestScore:Float = PICK_RADIUS;
    for (name in instance.names())
    {
      final position:Null<Vector3D> = instance.worldPosition(name);
      if (position == null) continue;
      final point:Null<Array<Float>> = screenPoint(position);
      if (point == null) continue;
      final distance:Float = Math.sqrt((point[0] - x) * (point[0] - x) + (point[1] - y) * (point[1] - y));
      if (distance < bestScore)
      {
        bestScore = distance;
        best = name;
      }
    }
    if (best.length > 0) select(best);
  }

  function ownerOf(object:Dynamic):Null<String>
  {
    for (name in instance.names())
    {
      final content:Null<foxlite.FoxObject> = instance.getContent(name);
      if (content == null) continue;
      if (content == object || containsObject(content, object)) return name;
    }
    return null;
  }

  function containsObject(parent:Dynamic, object:Dynamic):Bool
  {
    final children:Dynamic = Reflect.field(parent, 'members');
    if (children == null || !Std.isOfType(children, Array)) return false;
    for (child in (children : Array<Dynamic>))
      if (child == object || containsObject(child, object)) return true;
    return false;
  }

  function axisVector():Array<Float>
  {
    return switch (axis)
    {
      case 'x': [1, 0, 0];
      case 'y': [0, 1, 0];
      case 'z': [0, 0, 1];
      default: [0, 0, 0];
    };
  }

  function applyTool(dx:Float, dy:Float):Void
  {
    final entry:Null<Dynamic> = selectedEntry();
    if (entry == null) return;
    final snap:Bool = snapEnabled != FlxG.keys.pressed.CONTROL;
    switch (tool)
    {
      case 'move':
        if (dragRaw == null) dragRaw = Scene3DData.vector(entry, 'position', 0).copy();
        var position:Array<Float> = dragRaw.copy();
        if (axis == 'free')
        {
          final world:Null<Vector3D> = instance.worldPosition(selected);
          final cam:Array<Float> = orbit.position();
          var distance:Float = orbit.distance;
          if (world != null)
          {
            final ox:Float = world.x - cam[0];
            final oy:Float = world.y - cam[1];
            final oz:Float = world.z - cam[2];
            distance = Math.sqrt(ox * ox + oy * oy + oz * oz);
          }
          final unitsPerPixel:Float = 2 * distance * Math.tan(camera3D.fov * Math.PI / 360) / Math.max(1, viewHeight);
          final a:Float = orbit.yaw * Math.PI / 180;
          final b:Float = orbit.pitch * Math.PI / 180;
          position[0] += (dx * Math.cos(a) - dy * Math.sin(a) * Math.sin(b)) * unitsPerPixel;
          position[1] += (-dy * Math.cos(b)) * unitsPerPixel;
          position[2] += (-dx * Math.sin(a) - dy * Math.cos(a) * Math.sin(b)) * unitsPerPixel;
        }
        else
        {
          final amount:Float = axisAmount(dx, dy);
          final vector:Array<Float> = axisVector();
          for (index in 0...3) position[index] += vector[index] * amount;
        }
        dragRaw = position.copy();
        if (snap) position = [for (value in position) Math.round(value * 4) / 4];
        entry.position = [for (value in position) round(value)];
      case 'rotate':
        if (dragRaw == null) dragRaw = Scene3DData.vector(entry, 'rotation', 0).copy();
        final rotation:Array<Float> = dragRaw.copy();
        final index:Int = axis == 'x' ? 0 : (axis == 'z' ? 2 : 1);
        rotation[index] = Scene3DOrbit.wrap(rotation[index] + dx * 0.5);
        dragRaw = rotation.copy();
        if (snap) rotation[index] = Scene3DOrbit.wrap(Math.round(rotation[index] / 15) * 15);
        entry.rotation = [for (value in rotation) round(value)];
      case 'scale':
        if (dragRaw == null) dragRaw = Scene3DData.vector(entry, 'scale', 1).copy();
        var scale:Array<Float> = dragRaw.copy();
        final factor:Float = Math.max(0.01, 1 + (dx - dy) * 0.01);
        if (axis == 'free') scale = [for (value in scale) value * factor];
        else
        {
          final index:Int = axis == 'x' ? 0 : (axis == 'y' ? 1 : 2);
          scale[index] *= factor;
        }
        dragRaw = scale.copy();
        if (snap) scale = [for (value in scale) (value < 0 ? -1 : 1) * Math.max(0.1, Math.round(Math.abs(value) * 10) / 10)];
        entry.scale = [for (value in scale) round(Math.max(0.01, Math.abs(value)) * (value < 0 ? -1 : 1))];
      default:
    }
    instance.sync();
    inspectorDirty = true;
  }

  function axisAmount(dx:Float, dy:Float):Float
  {
    final world:Null<Vector3D> = instance.worldPosition(selected);
    if (world == null) return 0;
    final vector:Array<Float> = axisVector();
    final start:Null<Array<Float>> = screenPoint(world);
    final end:Null<Array<Float>> = screenPoint(new Vector3D(world.x + vector[0], world.y + vector[1], world.z + vector[2]));
    if (start == null || end == null) return 0;
    final sx:Float = end[0] - start[0];
    final sy:Float = end[1] - start[1];
    final length:Float = sx * sx + sy * sy;
    if (length < 0.0001) return 0;
    return (dx * sx + dy * sy) / length;
  }

  function syncVectorSteppers():Void
  {
    final entry:Null<Dynamic> = selectedEntry();
    if (entry == null) return;
    syncing = true;
    for (field => steppers in vectorSteppers)
    {
      final values:Array<Float> = Scene3DData.vector(entry, field, field == 'scale' || field == 'size' ? 1 : 0);
      for (index in 0...steppers.length)
      {
        if (steppers[index].pos != values[index]) steppers[index].pos = values[index];
      }
    }
    syncing = false;
  }

  function updateGizmo():Void
  {
    final helper:Null<FoxModel> = gizmo;
    if (helper == null) return;
    final world:Null<Vector3D> = instance.worldPosition(selected);
    helper.visible = world != null;
    if (world == null) return;
    final cam:Array<Float> = orbit.position();
    final dx:Float = world.x - cam[0];
    final dy:Float = world.y - cam[1];
    final dz:Float = world.z - cam[2];
    final size:Float = Math.max(0.05, Math.sqrt(dx * dx + dy * dy + dz * dz) * 0.15);
    helper.setPosition(world.x, world.y, world.z);
    helper.setScale(size, size, size);
  }

  function relayout():Void
  {
    layoutWidth = FlxG.width;
    layoutHeight = FlxG.height;
    viewWidth = Std.int(Math.max(64, FlxG.width - PANEL_WIDTH));
    viewHeight = Std.int(Math.max(64, FlxG.height));
    foxScene.setupBuffers(viewWidth, viewHeight);
    foxScene.setPosition(PANEL_WIDTH, 0);
    camera3D.aspect = camera3D.aspect;
    hud.fieldWidth = viewWidth - 20;
    diagnostics.fieldWidth = viewWidth - 20;
    final scroll:Null<ScrollView> = panelScroll;
    if (scroll != null) scroll.height = FlxG.height;
  }

  function onRendererIssue(message:String):Void
  {
    setStatus('3D renderer: $message (F3 shows details)');
  }

  function updateDiagnostics():Void
  {
    framesDrawn++;
    final drawCalls:Int = foxlite.renderer.FoxRenderer.drawCalls;
    if (framesDrawn > 20 && drawCalls == 0) blankFrames++;
    else if (drawCalls > 0) blankFrames = 0;
    if (!showDiagnostics && !autoDiagnostics && (blankFrames > 30 || foxlite.renderer.FoxRenderer.issues.length > 0))
    {
      autoDiagnostics = true;
      showDiagnostics = true;
      setStatus('The 3D view has a problem, the details are on the viewport. F3 hides them.');
    }
    diagnostics.visible = showDiagnostics;
    if (!showDiagnostics || framesDrawn % 15 != 0) return;
    var text:String = foxScene.describe();
    if (blankFrames > 30) text = 'Nothing was drawn in the last frames.\n' + text;
    if (instance.errors.length > 0) text += '\nScene: ' + instance.errors.join(' | ');
    diagnostics.text = text + '\nF3 hides this';
  }

  function updateHud():Void
  {
    final entry:Null<Dynamic> = selectedEntry();
    final info:String = entry == null ? 'Nothing selected' : '$selected (${Scene3DData.string(entry, 'type', 'empty')})';
    hud.text = '${Scene3DData.string(data, 'name', 'Untitled')} [${Scene3DData.string(data, 'kind', 'game')}]  |  Tool: ${tool.toUpperCase()}  Axis: ${axis.toUpperCase()}${snapEnabled ? '  SNAP' : ''}  |  $info';
  }

  function buildShortcuts():Void
  {
    shortcuts = new Shortcuts()
      .add('Ctrl+Z', undo)
      .add('Ctrl+Y', redo)
      .add('Ctrl+Shift+Z', redo)
      .add('Ctrl+S', saveFile)
      .add('Ctrl+N', askNewScene)
      .add('Ctrl+O', openFile)
      .add('Ctrl+D', duplicateSelected)
      .add('Ctrl+C', copySelected)
      .add('Ctrl+V', pasteClipboard)
      .add('G', toggleSnap)
      .add('Tab', () -> cycleSelection(1))
      .add('Shift+Tab', () -> cycleSelection(-1))
      .add('1', () -> viewFrom(0, 0, 'Front'))
      .add('3', () -> viewFrom(90, 0, 'Right'))
      .add('7', () -> viewFrom(0, -89, 'Top'))
      .add('Home', goToStartView)
      .add('Q', () -> setTool('orbit'))
      .add('W', () -> setTool('move'))
      .add('E', () -> setTool('rotate'))
      .add('R', () -> setTool('scale'))
      .add('X', () -> setAxis(axis == 'x' ? 'free' : 'x'))
      .add('Y', () -> setAxis(axis == 'y' ? 'free' : 'y'))
      .add('Z', () -> setAxis(axis == 'z' ? 'free' : 'z'))
      .add('F', focusSelected)
      .add('P', playScene)
      .add('Delete', deleteSelected)
      .add('Escape', exitEditor);
    haxe.ui.containers.dialogs.CommandPalette.clear();
    for (command in [
      ['Undo', 'Ctrl+Z'], ['Redo', 'Ctrl+Y'], ['Save Scene', 'Ctrl+S'], ['New Scene', 'Ctrl+N'], ['Open Scene', 'Ctrl+O'], ['Duplicate', 'Ctrl+D'], ['Copy', 'Ctrl+C'], ['Paste', 'Ctrl+V'],
      ['Toggle Snapping', 'G'], ['Next Object', 'Tab'], ['Previous Object', 'Shift+Tab'], ['Front View', '1'], ['Right View', '3'], ['Top View', '7'],
      ['Start View', 'Home'],
      ['Orbit Tool', 'Q'], ['Move Tool', 'W'], ['Rotate Tool', 'E'], ['Scale Tool', 'R'], ['Focus Selection', 'F'], ['Play Scene', 'P'], ['Delete', 'Delete'],
      ['Exit Editor', 'Escape']
    ])
    {
      haxe.ui.containers.dialogs.CommandPalette.register(command[0], () -> shortcuts.trigger(command[1]), command[1], 'Scene');
    }
    haxe.ui.containers.dialogs.CommandPalette.bind(shortcuts);
    shortcuts.listen();
  }

  function commitHistory():Void
  {
    final current:String = Scene3DData.serialize(data);
    if (current == snapshot) return;
    history.push(snapshot);
    if (history.length > HISTORY_LIMIT) history.shift();
    future = [];
    snapshot = current;
  }

  function restore(text:String):Void
  {
    final parsed:Null<Dynamic> = Scene3DData.parse(text);
    if (parsed == null) return;
    data = parsed;
    snapshot = text;
    instance.setData(data);
    refreshAll();
  }

  function undo():Void
  {
    commitHistory();
    if (history.length == 0)
    {
      setStatus('Nothing to undo.');
      return;
    }
    future.push(snapshot);
    restore(history.pop());
    setStatus('Undone.');
  }

  function redo():Void
  {
    commitHistory();
    if (future.length == 0)
    {
      setStatus('Nothing to redo.');
      return;
    }
    history.push(snapshot);
    restore(future.pop());
    setStatus('Redone.');
  }

  function askNewScene():Void
  {
    Dialogs.prompt('Name of the new scene', 'New 3D Scene', 'Untitled', newScene);
  }

  function newScene(?name:String):Void
  {
    commitHistory();
    final kind:String = Scene3DData.string(data, 'kind', 'game');
    data = Scene3DData.defaults(kind);
    if (name != null && StringTools.trim(name).length > 0) data.name = StringTools.trim(name);
    filePath = '';
    instance.setData(data);
    selected = '';
    refreshAll();
    commitHistory();
    setStatus('New $kind scene.');
  }

  function loadModScene(id:String):Void
  {
    if (id.length == 0) return;
    commitHistory();
    data = Scene3DData.load(id);
    filePath = id;
    instance.setData(data);
    selected = '';
    refreshAll();
    commitHistory();
    savedSnapshot = Scene3DData.serialize(data);
    setStatus('Loaded $id.');
  }

  function openFile():Void
  {
    FileUtil.browseForFile('Open 3D Scene', [FileUtil.FILE_FILTER_JSON], function(file:funkin.util.FileUtil.SelectedFileData):Void {
      final parsed:Null<Dynamic> = Scene3DData.parse(file?.bytes?.toString() ?? '');
      if (parsed == null)
      {
        setStatus('That file is not a 3D scene.');
        return;
      }
      commitHistory();
      data = parsed;
      filePath = haxe.io.Path.withoutExtension(file.name);
      instance.setData(data);
      selected = '';
      refreshAll();
      commitHistory();
      savedSnapshot = Scene3DData.serialize(data);
    setStatus('Opened ${file.name}.');
    });
  }

  function fileId():String
  {
    if (filePath.length > 0) return haxe.io.Path.withoutDirectory(filePath);
    final name:String = Scene3DData.string(data, 'name', 'scene').toLowerCase();
    final cleaned:String = ~/[^a-z0-9_-]+/g.replace(name, '-');
    return cleaned.length > 0 ? cleaned : 'scene';
  }

  function saveFile():Void
  {
    commitHistory();
    final id:String = fileId();
    final bytes:haxe.io.Bytes = haxe.io.Bytes.ofString(Scene3DData.serialize(data));
    final saving:String = Scene3DData.serialize(data);
    FileUtil.saveFile('Save 3D Scene', bytes, [FileUtil.FILE_FILTER_JSON], function(path:String):Void {
      savedSnapshot = saving;
      setStatus('Saved to $path. Put it in data/${Scene3DData.PATH_PREFIX}$id.json of your mod.');
    }, null, '$id.json');
  }

  function playScene():Void
  {
    commitHistory();
    final saved:Dynamic = Scene3DData.copy(data);
    final path:String = filePath;
    final id:String = fileId();
    Scene3DData.setPreview(id, saved);
    funkin.ui.transition.Transition.switchState(() -> new funkin.ui.scene3d.Scene3DPlayState(id, saved, () ->
    {
      Scene3DData.setPreview(id, null);
      funkin.ui.transition.Transition.switchState(() -> new Scene3DEditorState(saved, path), {assetQuery: funkin.ui.transition.Transition.NO_ASSETS});
    }), {assetQuery: funkin.ui.transition.Transition.NO_ASSETS});
  }

  function exitEditor():Void
  {
    commitHistory();
    if (Scene3DData.serialize(data) == savedSnapshot)
    {
      funkin.ui.debug.DebugMenuState.leaveEditor();
      return;
    }
    Dialogs.confirm('You have unsaved changes in this scene.\n\nLeave the editor anyway?', 'Leave Editor', () -> funkin.ui.debug.DebugMenuState.leaveEditor());
  }

  function setStatus(text:String):Void
  {
    if (statusLabel != null) statusLabel.text = text;
  }

  override public function destroy():Void
  {
    shortcuts?.unlisten();
    foxlite.renderer.FoxRenderer.onIssue.remove(onRendererIssue);
    instance?.destroy();
    super.destroy();
  }
}
#end
