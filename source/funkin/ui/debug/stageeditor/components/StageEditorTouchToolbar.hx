package funkin.ui.debug.stageeditor.components;

#if FEATURE_STAGE_EDITOR
import funkin.save.Save;
import funkin.ui.debug.stageeditor.StageEditorState.StageEditorDialogType;
import haxe.ui.components.Button;
import haxe.ui.components.Label;
import haxe.ui.containers.Grid;
import haxe.ui.containers.VBox;
import haxe.ui.core.Screen;

using funkin.ui.debug.stageeditor.handlers.UndoRedoHandler;

@:access(funkin.ui.debug.stageeditor.StageEditorState)
class StageEditorTouchToolbar extends VBox
{
  static final BUTTON_WIDTH:Int = 84;

  static final BUTTON_HEIGHT:Int = 42;

  static final COLUMNS:Int = 4;

  static final MOVE_STEPS:Array<Int> = [1, 5, 10, 25, 50, 100];

  public static var instance:Null<StageEditorTouchToolbar> = null;

  final editor:StageEditorState;

  var grid:Grid;

  var toggleButton:Button;

  var infoLabel:Label;

  var lockButton:Null<Button> = null;

  var collapsed:Bool = false;

  public function new(editor:StageEditorState)
  {
    super();
    this.editor = editor;

    customStyle.backgroundColor = 0x1E1E1E;
    customStyle.backgroundOpacity = 0.85;
    customStyle.paddingLeft = 6;
    customStyle.paddingRight = 6;
    customStyle.paddingTop = 6;
    customStyle.paddingBottom = 6;
    customStyle.verticalSpacing = 4;

    toggleButton = new Button();
    toggleButton.width = BUTTON_WIDTH * COLUMNS + 12;
    toggleButton.height = 36;
    toggleButton.onClick = _ -> setCollapsed(!collapsed);
    addComponent(toggleButton);

    infoLabel = new Label();
    infoLabel.customStyle.color = 0xFFFFFF;
    infoLabel.customStyle.fontSize = 12;
    addComponent(infoLabel);

    grid = new Grid();
    grid.columns = COLUMNS;
    grid.customStyle.horizontalSpacing = 4;
    grid.customStyle.verticalSpacing = 4;
    addComponent(grid);

    addButton('Undo', () -> editor.onMenuItemClick('undo'));
    addButton('Redo', () -> editor.onMenuItemClick('redo'));
    addButton('Mode', () -> editor.onMenuItemClick('switch mode'));
    addButton('Test', () -> editor.onMenuItemClick('test stage'));

    addButton('Copy', () -> editor.onMenuItemClick('copy object'));
    addButton('Paste', () -> editor.onMenuItemClick('paste object'));
    addButton('Cut', () -> editor.onMenuItemClick('cut object'));
    addButton('Delete', () -> editor.onMenuItemClick('delete object'));

    addButton('Up', () -> nudge(0, -1));
    addButton('Down', () -> nudge(0, 1));
    addButton('Left', () -> nudge(-1, 0));
    addButton('Right', () -> nudge(1, 0));

    addButton('Rotate -', () -> rotate(-1));
    addButton('Rotate +', () -> rotate(1));
    addButton('Scale -', () -> editor.scaleSelected(-0.05));
    addButton('Scale +', () -> editor.scaleSelected(0.05));

    addButton('Layer -', () -> editor.shiftSelectedLayer(-1));
    addButton('Layer +', () -> editor.shiftSelectedLayer(1));
    addButton('Flip X', () -> editor.flipSelected());
    addButton('Center', () -> editor.onMenuItemClick('center on screen'));

    addButton('Step -', () -> changeStep(-1));
    addButton('Step +', () -> changeStep(1));
    addButton('Zoom -', () -> editor.zoomCamera(1 / 1.15));
    addButton('Zoom +', () -> editor.zoomCamera(1.15));

    addButton('Reset Cam', () -> editor.resetCamera());
    addButton('Find', () -> editor.onMenuItemClick('find object'));
    lockButton = addButton('Lock: Off', toggleLock);
    addButton('Save', () -> editor.onMenuItemClick('save stage'));

    setCollapsed(false);
  }

  public static function showToolbar(editor:StageEditorState):StageEditorTouchToolbar
  {
    if (instance != null) return instance;
    final toolbar:StageEditorTouchToolbar = new StageEditorTouchToolbar(editor);
    toolbar.cameras = [editor.camHUD];
    toolbar.left = 8;
    toolbar.top = 44;
    Screen.instance.addComponent(toolbar);
    instance = toolbar;
    return toolbar;
  }

  public static function hideToolbar():Void
  {
    if (instance == null) return;
    Screen.instance.removeComponent(instance);
    instance = null;
  }

  function addButton(text:String, callback:Void->Void):Button
  {
    final button:Button = new Button();
    button.text = text;
    button.width = BUTTON_WIDTH;
    button.height = BUTTON_HEIGHT;
    button.onClick = function(_)
    {
      callback();
      refreshInfo();
    };
    grid.addComponent(button);
    return button;
  }

  function setCollapsed(value:Bool):Void
  {
    collapsed = value;
    grid.hidden = collapsed;
    infoLabel.hidden = collapsed;
    toggleButton.text = collapsed ? 'Tools' : 'Tools (Hide)';
    refreshInfo();
  }

  public function refreshInfo():Void
  {
    final target:String = editor.moveMode == 'assets' ? (editor.selectedSprite?.name ?? 'None') : (editor.selectedChar == null ? 'None' : Std.string(editor.selectedChar.characterType));
    infoLabel.text = 'Mode ${editor.moveMode}  Step ${editor.moveStep}  Zoom ${Math.round(editor.camGame.zoom * 100)}%  Target $target';
  }

  function nudge(directionX:Int, directionY:Int):Void
  {
    final target:Null<flixel.FlxSprite> = editor.moveMode == 'assets' ? editor.selectedSprite : editor.selectedChar;
    if (target == null || editor.testingMode) return;
    editor.createAndPushAction(editor.moveMode == 'assets' ? OBJECT_MOVED : CHARACTER_MOVED);
    target.x += directionX * editor.moveStep;
    target.y += directionY * editor.moveStep;
    editor.saved = false;
    if (editor.moveMode == 'assets') editor.updateDialog(StageEditorDialogType.OBJECT_PROPERTIES);
    else
    {
      editor.updateDialog(StageEditorDialogType.CHARACTER);
      editor.updateMarkerPos();
    }
  }

  function rotate(direction:Int):Void
  {
    if (editor.selectedSprite == null || editor.moveMode != 'assets' || editor.testingMode) return;
    editor.createAndPushAction(OBJECT_ROTATED);
    editor.selectedSprite.angle += direction * Save.instance.stageEditorAngleStep.value;
    editor.saved = false;
    editor.updateDialog(StageEditorDialogType.OBJECT_PROPERTIES);
  }

  function changeStep(direction:Int):Void
  {
    var index:Int = MOVE_STEPS.indexOf(editor.moveStep);
    if (index < 0) index = 0;
    index = Std.int(Math.max(0, Math.min(MOVE_STEPS.length - 1, index + direction)));
    editor.moveStep = MOVE_STEPS[index];
  }

  function toggleLock():Void
  {
    editor.touchSelectionLock = !editor.touchSelectionLock;
    if (lockButton != null) lockButton.text = editor.touchSelectionLock ? 'Lock: On' : 'Lock: Off';
  }
}
#end
