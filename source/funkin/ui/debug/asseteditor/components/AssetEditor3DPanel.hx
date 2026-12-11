package funkin.ui.debug.asseteditor.components;

#if FEATURE_ASSET_EDITOR
import funkin.data.stage.StageData;
import funkin.play.stage.Stage;
import funkin.play.stage.Stage3D;
import funkin.ui.debug.asseteditor.AssetEditorObject;
import funkin.ui.debug.asseteditor.handlers.AssetEditorToolboxHandler;
import funkin.ui.debug.asseteditor.handlers.AssetEditorToolsHandler;
import funkin.ui.debug.asseteditor.toolboxes.AssetEditorPropertiesToolbox;
import haxe.Json;
import haxe.ui.components.Button;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.components.SectionHeader;
import haxe.ui.components.TextField;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ListView;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.VBox;
import haxe.ui.containers.dialogs.CollapsibleDialog;
import haxe.ui.core.Component;

/**
 * Edits the 3D depth and rotation of the selected prop, and the 3D models of the selected stage.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
@:access(funkin.ui.debug.asseteditor.toolboxes.AssetEditorPropertiesToolbox)
class AssetEditor3DPanel extends CollapsibleDialog
{
  static final SYNC_INTERVAL:Float = 0.2;

  var editor:AssetEditorState;

  var syncing:Bool = false;

  var syncTimer:Float = 0;

  var lastSignature:String = '';

  var selectedModelIndex:Int = -1;

  var stageLabel:Label;

  var objectLabel:Label;

  var objectRotX:NumberStepper;

  var objectRotY:NumberStepper;

  var objectRotZ:NumberStepper;

  var objectDepth:NumberStepper;

  var modelList:ListView;

  var modelName:TextField;

  var modelPath:TextField;

  var modelX:NumberStepper;

  var modelY:NumberStepper;

  var modelDepth:NumberStepper;

  var modelRotX:NumberStepper;

  var modelRotY:NumberStepper;

  var modelRotZ:NumberStepper;

  var modelScale:NumberStepper;

  var modelZIndex:NumberStepper;

  public function new(editor:AssetEditorState)
  {
    super();
    this.editor = editor;
    title = '3D';
    closable = true;
    width = 300;
    height = 580;
    destroyOnClose = true;

    final scroll:ScrollView = new ScrollView();
    scroll.percentWidth = 100;
    scroll.percentHeight = 100;
    scroll.percentContentWidth = 100;
    addComponent(scroll);

    final content:VBox = new VBox();
    content.percentWidth = 100;
    scroll.addComponent(content);

    if (!Stage3D.isSupported())
    {
      content.addComponent(makeLabel('3D is not available in this build.'));
      return;
    }

    stageLabel = makeLabel('No stage selected');
    content.addComponent(stageLabel);

    content.addComponent(makeHeader('Selected Prop'));
    objectLabel = makeLabel('Select a prop in the Build tab');
    content.addComponent(objectLabel);
    objectRotX = addStepper(content, 'Rotation X', -360, 360, 1);
    objectRotY = addStepper(content, 'Rotation Y', -360, 360, 1);
    objectRotZ = addStepper(content, 'Rotation Z', -360, 360, 1);
    objectDepth = addStepper(content, 'Depth', -100000, 100000, 10);
    for (stepper in [objectRotX, objectRotY, objectRotZ, objectDepth]) stepper.onChange = _ -> applyPropFields();

    content.addComponent(makeHeader('3D Models'));
    modelList = new ListView();
    modelList.percentWidth = 100;
    modelList.height = 110;
    modelList.onChange = function(_):Void
    {
      if (syncing) return;
      selectModel(modelList.selectedIndex);
    };
    content.addComponent(modelList);

    final buttons:HBox = new HBox();
    buttons.addComponent(makeButton('Add', addModel));
    buttons.addComponent(makeButton('Duplicate', duplicateModel));
    buttons.addComponent(makeButton('Remove', removeModel));
    content.addComponent(buttons);

    content.addComponent(makeLabel('Name'));
    modelName = new TextField();
    modelName.percentWidth = 100;
    modelName.onChange = _ -> applyModelFields();
    content.addComponent(modelName);

    content.addComponent(makeLabel('Asset path (.glb, .gltf, .obj)'));
    modelPath = new TextField();
    modelPath.percentWidth = 100;
    modelPath.placeholder = 'gameplay/stages/mystage/model.glb';
    content.addComponent(modelPath);
    content.addComponent(makeButton('Apply Path', applyModelFields));

    modelX = addStepper(content, 'X', -100000, 100000, 10);
    modelY = addStepper(content, 'Y', -100000, 100000, 10);
    modelDepth = addStepper(content, 'Depth', -100000, 100000, 10);
    modelRotX = addStepper(content, 'Rotation X', -360, 360, 1);
    modelRotY = addStepper(content, 'Rotation Y', -360, 360, 1);
    modelRotZ = addStepper(content, 'Rotation Z', -360, 360, 1);
    modelScale = addStepper(content, 'Scale', 0, 10000, 0.1);
    modelZIndex = addStepper(content, 'Z-Index', -100000, 100000, 1);
    for (stepper in [modelX, modelY, modelDepth, modelRotX, modelRotY, modelRotZ, modelScale, modelZIndex]) stepper.onChange = _ -> applyModelFields();

    sync(true);
  }

  static function makeHeader(text:String):SectionHeader
  {
    final header:SectionHeader = new SectionHeader();
    header.text = text;
    return header;
  }

  static function makeLabel(text:String):Label
  {
    final label:Label = new Label();
    label.text = text;
    label.percentWidth = 100;
    return label;
  }

  static function makeButton(text:String, callback:Void->Void):Button
  {
    final button:Button = new Button();
    button.text = text;
    button.onClick = _ -> callback();
    return button;
  }

  static function addStepper(parent:Component, title:String, min:Float, max:Float, step:Float):NumberStepper
  {
    final row:HBox = new HBox();
    row.percentWidth = 100;
    final label:Label = makeLabel(title);
    label.percentWidth = null;
    label.width = 90;
    row.addComponent(label);
    final stepper:NumberStepper = new NumberStepper();
    stepper.min = min;
    stepper.max = max;
    stepper.step = step;
    stepper.precision = 2;
    stepper.pos = 0;
    stepper.percentWidth = 100;
    row.addComponent(stepper);
    parent.addComponent(row);
    return stepper;
  }

  static function stepperValue(stepper:NumberStepper):Float
  {
    final value:Null<Float> = stepper.pos;
    return value == null || Math.isNaN(value) ? 0 : value;
  }

  function getToolbox():Null<AssetEditorPropertiesToolbox>
  {
    return AssetEditorToolboxHandler.getPropertiesToolbox(editor);
  }

  function getStage():Null<AssetEditorObject>
  {
    return getToolbox()?.getSelectedStage();
  }

  function getData():Null<StageData>
  {
    final stage:Null<AssetEditorObject> = getStage();
    return stage == null ? null : (cast stage.sprite : Stage)._data;
  }

  function getPropIndex():Int
  {
    final toolbox:Null<AssetEditorPropertiesToolbox> = getToolbox();
    return toolbox != null && toolbox.isBuildTabActive() ? toolbox.selectedPropIndex : -1;
  }

  function getModels():Array<StageDataModel>
  {
    return getData()?.models ?? [];
  }

  /**
   * Show the selected stage and prop, when either changed.
   */
  public function sync(force:Bool = false):Void
  {
    if (!Stage3D.isSupported()) return;
    syncTimer -= FlxG.elapsed;
    if (!force && syncTimer > 0) return;
    syncTimer = SYNC_INTERVAL;

    final data:Null<StageData> = getData();
    final index:Int = getPropIndex();
    final prop:Null<StageDataProp> = data?.props[index];
    final signature:String = '${getStage()?.id}|$index|${prop?.rotation3D}|${prop?.depth}|${data == null ? '' : Json.stringify(data.models ?? [])}';
    if (!force && signature == lastSignature) return;
    lastSignature = signature;

    syncing = true;
    stageLabel.text = data == null ? 'Select a stage to edit its 3D' : 'Stage: ${getStage()?.id}';
    for (stepper in [objectRotX, objectRotY, objectRotZ, objectDepth]) stepper.disabled = prop == null;
    if (prop != null)
    {
      final rotation:Array<Float> = prop.rotation3D ?? [0, 0, 0];
      objectLabel.text = prop.name ?? 'Prop $index';
      objectRotX.pos = rotation[0] ?? 0;
      objectRotY.pos = rotation[1] ?? 0;
      objectRotZ.pos = rotation[2] ?? 0;
      objectDepth.pos = prop.depth ?? 0;
    }
    else
    {
      objectLabel.text = 'Select a prop in the Build tab';
    }

    final models:Array<StageDataModel> = getModels();
    modelList.dataSource.clear();
    for (model in models) modelList.dataSource.add({text: model.name ?? model.assetPath});
    if (selectedModelIndex >= models.length) selectedModelIndex = models.length - 1;
    if (selectedModelIndex < 0 && models.length > 0) selectedModelIndex = 0;
    syncing = false;
    selectModel(selectedModelIndex);
  }

  function applyPropFields():Void
  {
    if (syncing) return;
    final stage:Null<AssetEditorObject> = getStage();
    final index:Int = getPropIndex();
    if (stage == null || index < 0) return;
    final rotation:Array<Float> = [stepperValue(objectRotX), stepperValue(objectRotY), stepperValue(objectRotZ)];
    final depth:Float = stepperValue(objectDepth);
    AssetEditorToolsHandler.editStageData(editor, stage, 'Change Prop 3D', 'prop3d$index', function(data:StageData):Void
    {
      final prop:Null<StageDataProp> = data.props[index];
      if (prop == null) return;
      prop.rotation3D = rotation;
      prop.depth = depth;
    });
  }

  function selectModel(index:Int):Void
  {
    selectedModelIndex = index;
    final model:Null<StageDataModel> = getModels()[index];
    syncing = true;
    modelList.selectedIndex = index;
    for (component in [modelName, modelPath, modelX, modelY, modelDepth, modelRotX, modelRotY, modelRotZ, modelScale, modelZIndex])
      component.disabled = model == null;
    if (model != null)
    {
      modelName.text = model.name ?? '';
      modelPath.text = model.assetPath;
      modelX.pos = model.position[0] ?? 0;
      modelY.pos = model.position[1] ?? 0;
      modelDepth.pos = model.depth ?? 0;
      final rotation:Array<Float> = model.rotation ?? [0, 0, 0];
      modelRotX.pos = rotation[0] ?? 0;
      modelRotY.pos = rotation[1] ?? 0;
      modelRotZ.pos = rotation[2] ?? 0;
      modelScale.pos = (model.scale ?? [1])[0] ?? 1;
      modelZIndex.pos = model.zIndex;
    }
    syncing = false;
  }

  function editModels(description:String, mergeKey:Null<String>, change:Array<StageDataModel>->Void):Void
  {
    final stage:Null<AssetEditorObject> = getStage();
    if (stage == null) return;
    AssetEditorToolsHandler.editStageData(editor, stage, description, mergeKey, function(data:StageData):Void
    {
      if (data.models == null) data.models = [];
      change(data.models);
    });
    sync(true);
  }

  function applyModelFields():Void
  {
    if (syncing || selectedModelIndex < 0) return;
    final index:Int = selectedModelIndex;
    final scale:Float = stepperValue(modelScale);
    final fields:StageDataModel = {
      name: modelName.text ?? '',
      assetPath: modelPath.text ?? '',
      position: [stepperValue(modelX), stepperValue(modelY)],
      depth: stepperValue(modelDepth),
      rotation: [stepperValue(modelRotX), stepperValue(modelRotY), stepperValue(modelRotZ)],
      scale: [scale, scale, scale],
      zIndex: Std.int(stepperValue(modelZIndex)),
      visible: getModels()[index]?.visible ?? true
    };
    editModels('Change 3D Model', 'model$index', function(models:Array<StageDataModel>):Void
    {
      if (index < models.length) models[index] = fields;
    });
  }

  function addModel():Void
  {
    final count:Int = getModels().length;
    editModels('Add 3D Model', null, models -> models.push({
      name: 'model${count + 1}',
      assetPath: '',
      position: [0, 0],
      depth: 0,
      rotation: [0, 0, 0],
      scale: [1, 1, 1],
      zIndex: 0,
      visible: true
    }));
    selectModel(count);
  }

  function duplicateModel():Void
  {
    final model:Null<StageDataModel> = getModels()[selectedModelIndex];
    if (model == null) return;
    final copy:StageDataModel = {
      name: '${model.name ?? 'model'} copy',
      assetPath: model.assetPath,
      position: (model.position ?? [0, 0]).copy(),
      depth: model.depth ?? 0,
      rotation: (model.rotation ?? [0, 0, 0]).copy(),
      scale: (model.scale ?? [1, 1, 1]).copy(),
      zIndex: model.zIndex,
      visible: model.visible
    };
    final count:Int = getModels().length;
    editModels('Duplicate 3D Model', null, models -> models.push(copy));
    selectModel(count);
  }

  function removeModel():Void
  {
    final index:Int = selectedModelIndex;
    if (getModels()[index] == null) return;
    editModels('Remove 3D Model', null, models -> models.splice(index, 1));
  }
}
#end
