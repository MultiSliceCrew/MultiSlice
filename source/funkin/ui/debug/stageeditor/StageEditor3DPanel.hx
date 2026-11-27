package funkin.ui.debug.stageeditor;

#if FEATURE_STAGE_EDITOR
import funkin.data.stage.StageData.StageDataModel;
import funkin.play.stage.Stage3D;
import haxe.ui.components.Button;
import haxe.ui.components.CheckBox;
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
import haxe.ui.events.UIEvent;

class StageEditor3DPanel extends CollapsibleDialog
{
  var editor:StageEditorState;

  var syncing:Bool = false;

  var lastSelected:Null<StageEditorObject> = null;

  var selectedModelIndex:Int = -1;

  var previewCheck:CheckBox;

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

  public function new(editor:StageEditorState)
  {
    super();
    this.editor = editor;
    title = '3D';
    closable = true;
    width = 300;
    height = 560;
    destroyOnClose = false;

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

    previewCheck = new CheckBox();
    previewCheck.text = '3D Preview';
    previewCheck.selected = editor.show3DPreview;
    previewCheck.onChange = function(_):Void
    {
      if (syncing) return;
      editor.show3DPreview = previewCheck.selected;
      editor.rebuild3DPreview();
    };
    content.addComponent(previewCheck);

    content.addComponent(makeHeader('Selected Object'));
    objectLabel = makeLabel('No object selected');
    content.addComponent(objectLabel);
    objectRotX = addStepper(content, 'Rotation X', -360, 360, 1);
    objectRotY = addStepper(content, 'Rotation Y', -360, 360, 1);
    objectRotZ = addStepper(content, 'Rotation Z', -360, 360, 1);
    objectDepth = addStepper(content, 'Depth', -100000, 100000, 10);
    for (stepper in [objectRotX, objectRotY, objectRotZ, objectDepth]) stepper.onChange = (_) -> applyObjectFields();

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
    modelName.onChange = (_) -> applyModelFields(false);
    content.addComponent(modelName);

    content.addComponent(makeLabel('Asset path (.glb, .gltf, .obj)'));
    modelPath = new TextField();
    modelPath.percentWidth = 100;
    modelPath.placeholder = 'gameplay/stages/mystage/model.glb';
    content.addComponent(modelPath);
    content.addComponent(makeButton('Reload Model', () -> applyModelFields(true)));

    modelX = addStepper(content, 'X', -100000, 100000, 10);
    modelY = addStepper(content, 'Y', -100000, 100000, 10);
    modelDepth = addStepper(content, 'Depth', -100000, 100000, 10);
    modelRotX = addStepper(content, 'Rotation X', -360, 360, 1);
    modelRotY = addStepper(content, 'Rotation Y', -360, 360, 1);
    modelRotZ = addStepper(content, 'Rotation Z', -360, 360, 1);
    modelScale = addStepper(content, 'Scale', 0, 10000, 0.1);
    modelZIndex = addStepper(content, 'Z-Index', -100000, 100000, 1);
    for (stepper in [modelX, modelY, modelDepth, modelRotX, modelRotY, modelRotZ, modelScale]) stepper.onChange = (_) -> applyModelFields(false);
    modelZIndex.onChange = (_) -> applyModelFields(true);

    refreshModelList();
    selectModel(editor.models3D.length > 0 ? 0 : -1);
    syncSelection(true);
  }

  public static function copyModel(model:StageDataModel):StageDataModel
  {
    return {
      name: model.name,
      assetPath: model.assetPath,
      position: (model.position ?? [0, 0]).copy(),
      depth: model.depth ?? 0,
      rotation: (model.rotation ?? [0, 0, 0]).copy(),
      scale: (model.scale ?? [1, 1, 1]).copy(),
      zIndex: model.zIndex,
      visible: model.visible
    };
  }

  function makeHeader(text:String):SectionHeader
  {
    final header:SectionHeader = new SectionHeader();
    header.text = text;
    return header;
  }

  function makeLabel(text:String):Label
  {
    final label:Label = new Label();
    label.text = text;
    return label;
  }

  function makeButton(text:String, callback:Void->Void):Button
  {
    final button:Button = new Button();
    button.text = text;
    button.onClick = (_) -> callback();
    return button;
  }

  function addStepper(parent:Component, title:String, min:Float, max:Float, step:Float):NumberStepper
  {
    final row:HBox = new HBox();
    row.percentWidth = 100;
    final label:Label = makeLabel(title);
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

  public function syncSelection(force:Bool = false):Void
  {
    if (!Stage3D.isSupported()) return;
    final selected:Null<StageEditorObject> = editor.selectedSprite;
    if (!force && selected == lastSelected) return;
    lastSelected = selected;
    syncing = true;
    final enabled:Bool = selected != null;
    for (stepper in [objectRotX, objectRotY, objectRotZ, objectDepth]) stepper.disabled = !enabled;
    if (selected != null)
    {
      objectLabel.text = selected.name;
      objectRotX.pos = selected.rotation3D[0] ?? 0;
      objectRotY.pos = selected.rotation3D[1] ?? 0;
      objectRotZ.pos = selected.rotation3D[2] ?? 0;
      objectDepth.pos = selected.depth;
    }
    else
    {
      objectLabel.text = 'No object selected';
    }
    syncing = false;
  }

  function applyObjectFields():Void
  {
    if (syncing) return;
    final selected:Null<StageEditorObject> = editor.selectedSprite;
    if (selected == null) return;
    selected.rotation3D = [stepperValue(objectRotX), stepperValue(objectRotY), stepperValue(objectRotZ)];
    selected.depth = stepperValue(objectDepth);
    editor.saved = false;
    editor.rebuild3DPreview();
  }

  function refreshModelList():Void
  {
    syncing = true;
    modelList.dataSource.clear();
    for (model in editor.models3D) modelList.dataSource.add({text: model.name ?? model.assetPath});
    modelList.selectedIndex = selectedModelIndex;
    syncing = false;
  }

  function selectModel(index:Int):Void
  {
    selectedModelIndex = index;
    final model:Null<StageDataModel> = editor.models3D[index];
    syncing = true;
    modelList.selectedIndex = index;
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

  function applyModelFields(rebuild:Bool):Void
  {
    if (syncing) return;
    final model:Null<StageDataModel> = editor.models3D[selectedModelIndex];
    if (model == null) return;
    final pathChanged:Bool = model.assetPath != modelPath.text;
    model.name = modelName.text;
    model.assetPath = modelPath.text ?? '';
    model.position = [stepperValue(modelX), stepperValue(modelY)];
    model.depth = stepperValue(modelDepth);
    model.rotation = [stepperValue(modelRotX), stepperValue(modelRotY), stepperValue(modelRotZ)];
    final scale:Float = stepperValue(modelScale);
    model.scale = [scale, scale, scale];
    model.zIndex = Std.int(stepperValue(modelZIndex));
    editor.saved = false;
    if (rebuild || pathChanged)
    {
      editor.rebuild3DPreview();
    }
    else
    {
      editor.update3DModelTransform(model);
    }
    refreshModelList();
  }

  function addModel():Void
  {
    final model:StageDataModel = {
      name: 'model${editor.models3D.length + 1}',
      assetPath: '',
      position: [0, 0],
      depth: 0,
      rotation: [0, 0, 0],
      scale: [1, 1, 1],
      zIndex: 0,
      visible: true
    };
    editor.models3D.push(model);
    editor.saved = false;
    selectedModelIndex = editor.models3D.length - 1;
    refreshModelList();
    selectModel(selectedModelIndex);
  }

  function duplicateModel():Void
  {
    final model:Null<StageDataModel> = editor.models3D[selectedModelIndex];
    if (model == null) return;
    final copy:StageDataModel = copyModel(model);
    copy.name = '${model.name ?? 'model'} copy';
    editor.models3D.push(copy);
    editor.saved = false;
    selectedModelIndex = editor.models3D.length - 1;
    refreshModelList();
    selectModel(selectedModelIndex);
    editor.rebuild3DPreview();
  }

  function removeModel():Void
  {
    final model:Null<StageDataModel> = editor.models3D[selectedModelIndex];
    if (model == null) return;
    editor.models3D.remove(model);
    editor.saved = false;
    selectedModelIndex = Std.int(Math.min(selectedModelIndex, editor.models3D.length - 1));
    refreshModelList();
    selectModel(selectedModelIndex);
    editor.rebuild3DPreview();
  }

  public function refreshAll():Void
  {
    if (!Stage3D.isSupported()) return;
    syncing = true;
    previewCheck.selected = editor.show3DPreview;
    syncing = false;
    refreshModelList();
    selectModel(editor.models3D.length > 0 ? Std.int(Math.max(0, Math.min(selectedModelIndex, editor.models3D.length - 1))) : -1);
    syncSelection(true);
  }
}
#end
