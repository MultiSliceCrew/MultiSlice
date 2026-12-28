package funkin.ui.debug.charting.components;

#if FEATURE_CHART_EDITOR
import funkin.ui.debug.charting.commands.items.MoveItemsCommand;
import funkin.ui.debug.charting.commands.notes.RemoveStackedNotesCommand;
import funkin.ui.debug.charting.commands.selection.DeselectAllItemsCommand;
import funkin.ui.debug.charting.commands.selection.InvertSelectedItemsCommand;
import funkin.ui.debug.charting.commands.selection.SelectAllItemsCommand;
import funkin.ui.debug.charting.components.palette.ChartEditorCommandPalette;
import haxe.ui.components.Button;
import haxe.ui.containers.Grid;
import haxe.ui.containers.VBox;
import haxe.ui.core.Screen;

/**
 * The tools that a keyboard would do, in a small box at the left of the notes on phones and tablets.
 */
@:access(funkin.ui.debug.charting.ChartEditorState)
class ChartEditorTouchToolbar extends VBox
{
  static inline final BUTTON_WIDTH:Int = 72;

  static inline final BUTTON_HEIGHT:Int = 54;

  static inline final COLUMNS:Int = 2;

  public static var instance:Null<ChartEditorTouchToolbar> = null;

  final editor:ChartEditorState;

  final grid:Grid = new Grid();

  final toggleButton:Button;

  final multiButton:Button;

  final boxButton:Button;

  var collapsed:Bool = false;

  public function new(state:ChartEditorState)
  {
    super();
    this.editor = state;

    customStyle.backgroundColor = 0x20242E;
    customStyle.backgroundOpacity = 0.94;
    customStyle.borderRadius = 8;
    customStyle.padding = 4;
    customStyle.verticalSpacing = 2;

    toggleButton = makeButton('Tools', 'tools', () -> setCollapsed(!collapsed));
    toggleButton.width = BUTTON_WIDTH * COLUMNS + 2;
    toggleButton.height = 34;
    toggleButton.iconPosition = 'left';
    addComponent(toggleButton);

    grid.columns = COLUMNS;
    grid.customStyle.horizontalSpacing = 2;
    grid.customStyle.verticalSpacing = 2;
    addComponent(grid);

    multiButton = addButton('Several', 'several', () -> editor.touchMultiSelect = !editor.touchMultiSelect);
    boxButton = addButton('Box', 'box', () -> editor.touchBoxSelect = !editor.touchBoxSelect);
    addButton('All', 'all', () -> editor.performCommand(new SelectAllItemsCommand(true, true)));
    addButton('None', 'none', () -> editor.performCommand(new DeselectAllItemsCommand()));
    addButton('Earlier', 'up', () -> nudgeSelection(-1));
    addButton('Later', 'down', () -> nudgeSelection(1));
    addButton('Invert', 'invert', () -> editor.performCommand(new InvertSelectedItemsCommand()));
    addButton('Stacked', 'stacked', removeStacked);
    refreshInfo();
  }

  public static function showToolbar(state:ChartEditorState):ChartEditorTouchToolbar
  {
    if (instance != null) return instance;
    final toolbar:ChartEditorTouchToolbar = new ChartEditorTouchToolbar(state);
    toolbar.left = 8;
    toolbar.top = ChartEditorState.TOP_BAR_HEIGHT + 8;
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

  function makeButton(text:String, icon:String, callback:Void->Void):Button
  {
    final button:Button = new Button();
    button.allowFocus = false;
    button.styleNames = 'toolbarButton';
    button.customStyle.fontSize = 11;
    button.text = text;
    button.icon = funkin.ui.debug.EditorToolbar.picture(icon);
    button.iconPosition = 'top';
    button.width = BUTTON_WIDTH;
    button.height = BUTTON_HEIGHT;
    button.onClick = _ ->
    {
      if (editor.isHaxeUIDialogOpen && ChartEditorCommandPalette.instance == null) return;
      callback();
      refreshInfo();
    };
    return button;
  }

  function addButton(text:String, icon:String, callback:Void->Void):Button
  {
    final button:Button = makeButton(text, icon, callback);
    grid.addComponent(button);
    return button;
  }

  function setCollapsed(value:Bool):Void
  {
    collapsed = value;
    grid.hidden = collapsed;
    refreshInfo();
  }

  public function isCollapsed():Bool
  {
    return collapsed;
  }

  public function applySession(collapsedState:Bool):Void
  {
    setCollapsed(collapsedState);
  }

  /**
   * Shows which tools are on, and leaves the place to the panel of the left when it is open.
   */
  public function refreshInfo():Void
  {
    final covered:Bool = editor.docks?.left.current != null;
    if (hidden != covered) hidden = covered;
    light(multiButton, editor.touchMultiSelect);
    light(boxButton, editor.touchBoxSelect);
  }

  static function light(button:Null<Button>, on:Bool):Void
  {
    if (button == null || button.hasClass('toolbarOn') == on) return;
    if (on) button.addClass('toolbarOn');
    else
      button.removeClass('toolbarOn');
  }

  override function onReady():Void
  {
    super.onReady();
    setCollapsed(collapsed);
  }

  function hasSelection():Bool
  {
    return editor.currentNoteSelection.length > 0 || editor.currentEventSelection.length > 0;
  }

  function nudgeSelection(direction:Int):Void
  {
    if (!hasSelection()) return;
    editor.performCommand(new MoveItemsCommand(editor.currentNoteSelection, editor.currentEventSelection, editor.noteSnapRatio * direction, 0, true));
  }

  function removeStacked():Void
  {
    if (editor.currentNoteSelection.length > 0) editor.performCommand(new RemoveStackedNotesCommand(editor.currentNoteSelection));
    else
      editor.performCommand(new RemoveStackedNotesCommand());
  }
}
#end
