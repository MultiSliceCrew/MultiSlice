package funkin.ui.debug.asseteditor.components;

#if FEATURE_ASSET_EDITOR
import funkin.ui.debug.asseteditor.handlers.AssetEditorToolsHandler;
import haxe.ui.components.Button;
import haxe.ui.components.Label;
import haxe.ui.containers.Grid;
import haxe.ui.containers.VBox;
import haxe.ui.core.Screen;

using funkin.ui.debug.asseteditor.handlers.AssetEditorCommandHandler;
using funkin.ui.debug.asseteditor.handlers.AssetEditorSaveHandler;
using funkin.ui.debug.asseteditor.handlers.AssetEditorSelectionHandler;

/**
 * Buttons for the Stage Editor's keyboard shortcuts, for touch screens.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
class AssetEditorTouchToolbar extends VBox
{
  static final BUTTON_WIDTH:Int = 84;

  static final BUTTON_HEIGHT:Int = 42;

  static final COLUMNS:Int = 4;

  static final ZOOM_STEP:Float = 1.2;

  public static var instance:Null<AssetEditorTouchToolbar> = null;

  final editor:AssetEditorState;

  var grid:Grid;

  var toggleButton:Button;

  var infoLabel:Label;

  var snapButton:Button;

  var collapsed:Bool = false;

  var lastInfo:String = '';

  public function new(editor:AssetEditorState)
  {
    super();
    this.editor = editor;

    addClass('stage-editor-touch-toolbar');
    customStyle.backgroundColor = 0x140B26;
    customStyle.backgroundOpacity = 0.88;
    customStyle.borderColor = 0x9B4DE0;
    customStyle.borderSize = 1;
    customStyle.borderRadius = 6;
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

    addButton('Undo', () -> editor.undoLastCommand());
    addButton('Redo', () -> editor.redoLastCommand());
    addButton('Delete', () -> editor.deleteSelection());
    addButton('Save', () -> editor.saveSelection(false));

    addButton('Up', () -> AssetEditorToolsHandler.nudgeSelection(editor, 0, -1));
    addButton('Down', () -> AssetEditorToolsHandler.nudgeSelection(editor, 0, 1));
    addButton('Left', () -> AssetEditorToolsHandler.nudgeSelection(editor, -1, 0));
    addButton('Right', () -> AssetEditorToolsHandler.nudgeSelection(editor, 1, 0));

    addButton('Step -', () -> AssetEditorToolsHandler.changeNudgeStep(editor, -1));
    addButton('Step +', () -> AssetEditorToolsHandler.changeNudgeStep(editor, 1));
    addButton('Front', () -> AssetEditorToolsHandler.arrangeSelectedProp(editor, FORWARD));
    addButton('Back', () -> AssetEditorToolsHandler.arrangeSelectedProp(editor, BACKWARD));

    addButton('Duplicate', () -> AssetEditorToolsHandler.duplicateSelectedProp(editor));
    snapButton = addButton('Snap', () -> AssetEditorToolsHandler.setSnapToGrid(editor, !editor.snapToGrid));
    addButton('Grid -', () -> AssetEditorToolsHandler.cycleGridSize(editor, -1));
    addButton('Grid +', () -> AssetEditorToolsHandler.cycleGridSize(editor, 1));

    addButton('Zoom -', () -> AssetEditorToolsHandler.zoomView(editor, 1 / ZOOM_STEP));
    addButton('Zoom +', () -> AssetEditorToolsHandler.zoomView(editor, ZOOM_STEP));
    addButton('Reset Cam', () ->
    {
      editor.onResetCameraZoom(null);
      editor.onResetCameraScroll(null);
    });
    addButton('3D', () -> AssetEditorToolsHandler.set3DPanelShown(editor, editor.panel3D == null));

    setCollapsed(true);
  }

  public static function showToolbar(editor:AssetEditorState):AssetEditorTouchToolbar
  {
    if (instance != null) return instance;
    final toolbar:AssetEditorTouchToolbar = new AssetEditorTouchToolbar(editor);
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
    if (collapsed) return;
    final step:String = editor.snapToGrid ? 'Grid ${editor.gridSize}px' : 'Step ${editor.nudgeStep}px';
    final info:String = '$step  Zoom ${Math.round(editor.camView.zoom * 100)}%';
    if (info != lastInfo)
    {
      lastInfo = info;
      infoLabel.text = info;
    }
    final snapText:String = editor.snapToGrid ? 'Snap: On' : 'Snap: Off';
    if (snapButton.text != snapText) snapButton.text = snapText;
  }
}
#end
