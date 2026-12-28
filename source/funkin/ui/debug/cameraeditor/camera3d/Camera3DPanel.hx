package funkin.ui.debug.cameraeditor.camera3d;

#if (FEATURE_CAMERA_EDITOR && FEATURE_FOXLITE)
import funkin.play.event.Camera3DSongEvent;
import funkin.ui.debug.EditorUI;
import funkin.ui.debug.cameraeditor.camera3d.Camera3DTrack.Camera3DKey;
import funkin.ui.debug.scene3d.TransformGizmo.GizmoTool;
import haxe.ui.components.Button;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.NumberStepper;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ListView;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.VBox;

private typedef ShownValue =
{
  title:String,
  min:Float,
  max:Float,
  step:Float,
  precision:Int
}

/**
 * The panel of the 3D mode of the Camera Editor, at the left of the view.
 */
class Camera3DPanel
{
  static inline final WIDTH:Float = 268;

  static inline final INNER_WIDTH:Float = WIDTH - 32;

  static final EASES:Map<String, String> = ['Cut' => 'INSTANT', 'Smooth' => 'sineInOut', 'Fast then slow' => 'expoOut', 'Same speed' => 'linear'];
  static final EASE_ORDER:Array<String> = ['Cut', 'Smooth', 'Fast then slow', 'Same speed'];

  static final VALUES:Array<ShownValue> = [
    {title: 'X', min: -20000, max: 20000, step: 10, precision: 1},
    {title: 'Y', min: -20000, max: 20000, step: 10, precision: 1},
    {title: 'Z', min: -20000, max: 20000, step: 10, precision: 1},
    {title: 'Pitch', min: -89, max: 89, step: 1, precision: 1},
    {title: 'Yaw', min: -180, max: 180, step: 1, precision: 1},
    {title: 'Roll', min: -180, max: 180, step: 1, precision: 1},
    {title: 'FOV', min: 5, max: 150, step: 1, precision: 1}
  ];

  public final panel:VBox;

  final mode:CameraEditor3DMode;
  final list:ListView;
  final cameraButton:Button;
  final freeButton:Button;
  final moveButton:Button;
  final rotateButton:Button;
  final toolRow:HBox;
  final addButton:Button;
  final deleteButton:Button;
  final steppers:Array<NumberStepper> = [];
  final wholeCheck:CheckBox;
  final shown:Array<Float> = [for (value in VALUES) Math.max(value.min, 0)];
  var keys:Array<Camera3DKey> = [];
  var listVersion:Int = -1;
  var syncing:Bool = false;
  var valueTimer:Float = 0;

  public function new(mode:CameraEditor3DMode)
  {
    this.mode = mode;
    panel = new VBox();
    panel.width = WIDTH;
    panel.percentHeight = 100;
    panel.customStyle.backgroundColor = EditorUI.PANEL_COLOR;
    panel.customStyle.verticalSpacing = 0;

    final built = EditorUI.panel(100, 100);
    final scroll:ScrollView = built.scroll;
    scroll.percentWidth = 100;
    scroll.percentHeight = 100;
    final content:VBox = built.content;

    final viewRow:HBox = EditorUI.row();
    cameraButton = EditorUI.toggle('Camera', () -> mode.freeView = false);
    freeButton = EditorUI.toggle('Free View', () -> mode.freeView = true);
    for (button in [cameraButton, freeButton]) viewRow.addComponent(button);
    EditorUI.shareWidth([cameraButton, freeButton], INNER_WIDTH);
    content.addComponent(viewRow);

    toolRow = EditorUI.row();
    moveButton = EditorUI.toggle('Move', () -> setTool(MOVE));
    rotateButton = EditorUI.toggle('Rotate', () -> setTool(ROTATE));
    final centerButton:Button = EditorUI.button('Center', mode.resetFreeView);
    for (button in [moveButton, rotateButton, centerButton]) toolRow.addComponent(button);
    EditorUI.shareWidth([moveButton, rotateButton, centerButton], INNER_WIDTH);
    content.addComponent(toolRow);

    final head:HBox = EditorUI.row();
    head.addComponent(EditorUI.centered(EditorUI.title('3D Cameras')));
    head.addComponent(EditorUI.spacer());
    head.addComponent(EditorUI.centered(EditorUI.button('<', () -> mode.step(-1))));
    head.addComponent(EditorUI.centered(EditorUI.button('>', () -> mode.step(1))));
    content.addComponent(head);

    list = new ListView();
    list.percentWidth = 100;
    list.height = 118;
    list.onChange = _ ->
    {
      if (syncing) return;
      final key:Null<Camera3DKey> = keys[list.selectedIndex];
      if (key != null && key.event != mode.selectedEvent()) haxe.ui.Toolkit.callLater(() -> mode.choose(key));
    };
    content.addComponent(list);

    final editRow:HBox = EditorUI.row();
    addButton = EditorUI.button('Add', mode.addKey);
    deleteButton = EditorUI.button('Delete', mode.deleteKey);
    final endButton:Button = EditorUI.button('End 3D', mode.addReset);
    for (button in [addButton, deleteButton, endButton]) editRow.addComponent(button);
    EditorUI.shareWidth([addButton, deleteButton, endButton], INNER_WIDTH);
    content.addComponent(editRow);

    final easeDropDown:DropDown = EditorUI.dropDown(EASE_ORDER);
    for (name in EASE_ORDER) if (EASES.get(name) == mode.newEase) EditorUI.select(easeDropDown, name);
    easeDropDown.onChange = _ -> mode.newEase = EASES.get(EditorUI.selectedId(easeDropDown, 'Cut')) ?? 'INSTANT';
    content.addComponent(EditorUI.labeled('New ones', easeDropDown, 76));
    content.addComponent(EditorUI.check('Add when I move it', mode.autoKey, value -> mode.autoKey = value));

    content.addComponent(EditorUI.title('Camera'));
    for (index => value in VALUES)
    {
      final stepper:NumberStepper = EditorUI.stepper(shown[index], value.min, value.max, value.step, value.precision);
      stepper.onChange = _ ->
      {
        final number:Float = EditorUI.stepperValue(stepper, shown[index]);
        if (syncing || Math.abs(number - shown[index]) < 0.051) return;
        shown[index] = number;
        mode.setShownValue(index, number);
      };
      steppers.push(stepper);
      content.addComponent(EditorUI.labeled(value.title, stepper, 76));
    }
    wholeCheck = EditorUI.check('Turn the whole stage', mode.wholeStage, value -> if (!syncing) mode.setWholeStage(value));
    content.addComponent(wholeCheck);

    content.addComponent(EditorUI.title('Look at'));
    final whoRow:HBox = EditorUI.row();
    final who:Array<Button> = [
      for (item in [{text: 'Player', who: 0}, {text: 'Rival', who: 1}, {text: 'GF', who: 2}])
        EditorUI.button(item.text, () -> mode.lookAtCharacter(item.who))
    ];
    for (button in who) whoRow.addComponent(button);
    EditorUI.shareWidth(who, INNER_WIDTH);
    content.addComponent(whoRow);

    content.addComponent(EditorUI.title('Angles'));
    for (line in [
      [{text: 'Front', angles: [0.0, 0, 0]}, {text: 'Left', angles: [-50.0, 0, 0]}, {text: 'Right', angles: [50.0, 0, 0]}],
      [{text: 'High', angles: [0.0, -40, 0]}, {text: 'Low', angles: [0.0, 22, 0]}, {text: 'Tilted', angles: [18.0, 8, 12]}]
    ])
    {
      final row:HBox = EditorUI.row();
      final made:Array<Button> = [];
      for (item in line)
      {
        final button:Button = EditorUI.button(item.text, () -> mode.shoot(item.angles[0], item.angles[1], item.angles[2]));
        made.push(button);
        row.addComponent(button);
      }
      EditorUI.shareWidth(made, INNER_WIDTH);
      content.addComponent(row);
    }
    content.addComponent(EditorUI.button('Back to Normal', mode.resetPose));

    content.addComponent(EditorUI.title('Show'));
    content.addComponent(EditorUI.check('Guides', mode.showGuides, value -> mode.showGuides = value));
    content.addComponent(EditorUI.check('Every camera and its path', mode.showAll, value -> mode.showAll = value));
    content.addComponent(EditorUI.button('Exit 3D Mode', () -> haxe.ui.Toolkit.callLater(() -> mode.setActive(false))));

    panel.addComponent(scroll);
    EditorUI.releaseKeys(panel);
    refreshButtons();
  }

  function setTool(tool:GizmoTool):Void
  {
    mode.gizmo.tool = tool;
    refreshButtons();
  }

  public function refreshButtons():Void
  {
    EditorUI.setOn(cameraButton, !mode.freeView);
    EditorUI.setOn(freeButton, mode.freeView);
    EditorUI.setOn(moveButton, mode.gizmo.tool == MOVE);
    EditorUI.setOn(rotateButton, mode.gizmo.tool == ROTATE);
    toolRow.hidden = !mode.freeView;
    deleteButton.disabled = mode.selectedEvent() == null;
    syncing = true;
    final event = mode.selectedEvent();
    if (event != null) wholeCheck.selected = event.getBool('diorama') ?? false;
    final index:Int = [for (key in keys) key.event].indexOf(event);
    if (list.selectedIndex != index) list.selectedIndex = index;
    syncing = false;
  }

  public function refreshValues():Void
  {
    valueTimer = 0;
  }

  public function update(elapsed:Float):Void
  {
    if (listVersion != mode.track.version)
    {
      listVersion = mode.track.version;
      fillList();
      refreshButtons();
    }
    valueTimer -= elapsed;
    if (valueTimer > 0) return;
    valueTimer = 0.1;
    final values:Array<Float> = mode.shownValues();
    syncing = true;
    for (index => stepper in steppers)
    {
      final value:Float = Math.max(VALUES[index].min, Math.min(VALUES[index].max, Math.round(values[index] * 10) / 10));
      shown[index] = value;
      if (stepper.pos != value) stepper.pos = value;
    }
    syncing = false;
  }

  function fillList():Void
  {
    syncing = true;
    keys = mode.track.keys.copy();
    list.dataSource.allowCallbacks = false;
    list.dataSource.clear();
    for (index => key in keys)
    {
      final how:String = key.isReset ? 'normal camera' : (key.duration <= 0 ? 'cut' : '${EditorUI.formatNumber(key.duration / 1000, 1)} s');
      list.dataSource.add({text: '${index + 1}    ${EditorUI.formatTime(key.time)}    $how', color: key.isReset ? '#9AA3B2' : '#E8EBF0'});
    }
    list.dataSource.allowCallbacks = true;
    syncing = false;
  }
}
#end
