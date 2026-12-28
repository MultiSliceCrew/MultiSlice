package funkin.ui.debug.charting.components.layout;

#if FEATURE_CHART_EDITOR
import funkin.ui.debug.charting.components.ChartEditorTouchToolbar;
import funkin.ui.debug.charting.handlers.ui.ChartEditorLayoutHandler;
import haxe.ui.components.Button;
import haxe.ui.containers.HBox;
import haxe.ui.containers.VBox;
import haxe.ui.containers.dialogs.CollapsibleDialog;
import haxe.ui.containers.menus.MenuCheckBox;

using funkin.ui.debug.charting.handlers.ui.ChartEditorToolboxHandler;

enum ChartEditorDockSide
{
  LEFT;
  RIGHT;
}

typedef ChartEditorDockTab =
{
  id:String,
  title:String,
  icon:String,
  menuItem:MenuCheckBox
}

@:access(funkin.ui.debug.charting.ChartEditorState)
class ChartEditorDock extends VBox
{
  public static inline final HEADER_HEIGHT:Float = 36;

  static inline final ICON_LETTERS:Int = 5;

  public final side:ChartEditorDockSide;

  public final tabs:Array<ChartEditorDockTab>;

  public var current(default, null):Null<String> = null;

  public var recent:String;

  final buttons:Map<String, Button> = [];

  public function new(side:ChartEditorDockSide, tabs:Array<ChartEditorDockTab>, onTab:String->Void)
  {
    super();
    this.side = side;
    this.tabs = tabs;
    recent = tabs[0].id;
    styleNames = 'dock';
    hidden = true;

    final header:HBox = new HBox();
    header.styleNames = 'dockHeader';
    header.percentWidth = 100;
    header.height = HEADER_HEIGHT;
    var letters:Int = 0;
    for (tab in tabs)
      letters += tab.title.length + ICON_LETTERS;
    for (tab in tabs)
    {
      final button:Button = new Button();
      button.allowFocus = false;
      button.styleNames = 'dockTab';
      button.percentWidth = 100 * (tab.title.length + ICON_LETTERS) / letters;
      button.percentHeight = 100;
      button.text = tab.title;
      button.icon = funkin.ui.debug.EditorToolbar.picture(tab.icon);
      button.onClick = _ -> onTab(tab.id);
      buttons.set(tab.id, button);
      header.addComponent(button);
    }
    addComponent(header);
  }

  public function has(id:String):Bool
  {
    for (tab in tabs)
      if (tab.id == id) return true;
    return false;
  }

  public function open(id:Null<String>):Void
  {
    current = id;
    if (id != null) recent = id;
    hidden = id == null;
    for (tab => button in buttons)
    {
      if (tab == id) button.addClass('dockTabOpen');
      else
        button.removeClass('dockTabOpen');
    }
    ChartEditorTouchToolbar.instance?.refreshInfo();
  }
}

@:access(funkin.ui.debug.charting.ChartEditorState)
class ChartEditorDocks
{
  static final MAX_WIDTH:Float = 380;

  static final GAP:Float = 8;

  static final ICON_ROOM:Float = 128;

  public final left:ChartEditorDock;

  public final right:ChartEditorDock;

  public var enabled(default, set):Bool = true;

  final editor:ChartEditorState;

  final floating:Map<String, {left:Null<Float>, top:Null<Float>, width:Null<Float>, height:Null<Float>}> = [];

  final docked:Map<String, Bool> = [];

  var placedLeft:Float = -1;

  var placedTop:Float = -1;

  var placedBottom:Float = -1;

  public function new(state:ChartEditorState)
  {
    editor = state;
    left = new ChartEditorDock(LEFT, [
      {id: ChartEditorState.CHART_EDITOR_TOOLBOX_METADATA_LAYOUT, title: 'Song', icon: 'song', menuItem: state.menubarItemToggleToolboxMetadata},
      {id: ChartEditorState.CHART_EDITOR_TOOLBOX_DIFFICULTY_LAYOUT, title: 'Difficulty', icon: 'bars', menuItem: state.menubarItemToggleToolboxDifficulty},
      {id: ChartEditorState.CHART_EDITOR_TOOLBOX_TIMING_LAYOUT, title: 'Timing', icon: 'clock', menuItem: state.menubarItemToggleToolboxTiming}
    ], id -> pressTab(left, id));
    right = new ChartEditorDock(RIGHT, [
      {id: ChartEditorState.CHART_EDITOR_TOOLBOX_NOTE_DATA_LAYOUT, title: 'Notes', icon: 'arrow-note', menuItem: state.menubarItemToggleToolboxNoteData},
      {id: ChartEditorState.CHART_EDITOR_TOOLBOX_EVENT_DATA_LAYOUT, title: 'Events', icon: 'event', menuItem: state.menubarItemToggleToolboxEventData}
    ], id -> pressTab(right, id));
    for (dock in [left, right])
    {
      dock.includeInLayout = false;
      state.root.addComponent(dock);
    }
    place();
  }

  function dockOf(id:String):Null<ChartEditorDock>
  {
    if (!enabled) return null;
    if (left.has(id)) return left;
    return right.has(id) ? right : null;
  }

  function sideDock(side:ChartEditorDockSide):ChartEditorDock
  {
    return side == LEFT ? left : right;
  }

  public function isOpen(side:ChartEditorDockSide):Bool
  {
    final dock:ChartEditorDock = sideDock(side);
    if (enabled) return dock.current != null;
    for (tab in dock.tabs)
      if (tab.menuItem.selected) return true;
    return false;
  }

  public function setOpen(side:ChartEditorDockSide, value:Bool):Void
  {
    final dock:ChartEditorDock = sideDock(side);
    if (value)
    {
      menuItem(dock, dock.recent).selected = true;
      editor.setToolboxState(dock.recent, true);
    }
    else
    {
      for (tab in dock.tabs)
        if (tab.menuItem.selected) tab.menuItem.selected = false;
    }
  }

  function pressTab(dock:ChartEditorDock, id:String):Void
  {
    if (dock.current == id) return;
    menuItem(dock, id).selected = true;
    editor.setToolboxState(id, true);
  }

  function menuItem(dock:ChartEditorDock, id:String):MenuCheckBox
  {
    for (tab in dock.tabs)
      if (tab.id == id) return tab.menuItem;
    return dock.tabs[0].menuItem;
  }

  public function isDocked(id:String):Bool
  {
    return dockOf(id) != null;
  }

  public function beforeShow(id:String, toolbox:Null<CollapsibleDialog>):Void
  {
    final dock:Null<ChartEditorDock> = dockOf(id);
    if (toolbox != null) toolbox.centerDialog = dock == null;
    if (dock == null) return;
    for (tab in dock.tabs)
    {
      if (tab.id == id) continue;
      editor.setToolboxState(tab.id, false);
      if (tab.menuItem.selected) tab.menuItem.selected = false;
    }
  }

  public function afterShow(id:String, toolbox:CollapsibleDialog):Void
  {
    final dock:Null<ChartEditorDock> = dockOf(id);
    if (dock == null)
    {
      release(id, toolbox);
      return;
    }
    if (!docked.exists(id))
    {
      docked.set(id, true);
      floating.set(id, {
        left: toolbox.left,
        top: toolbox.top,
        width: toolbox.autoWidth ? null : toolbox.width,
        height: toolbox.autoHeight ? null : toolbox.height
      });
    }
    toolbox.minimized = false;
    toolbox.draggable = false;
    toolbox.resizable = false;
    toolbox.closable = false;
    toolbox.dialogTitle.hide();
    toolbox.addClass('docked');
    dock.open(id);
    fit(dock, toolbox);
    haxe.ui.Toolkit.callLater(() -> if (dock.current == id) fit(dock, toolbox));
  }

  public function afterHide(id:String):Void
  {
    for (dock in [left, right])
      if (dock.current == id) dock.open(null);
  }

  function release(id:String, toolbox:CollapsibleDialog):Void
  {
    if (!docked.exists(id)) return;
    docked.remove(id);
    toolbox.dialogTitle.show();
    toolbox.removeClass('docked');
    toolbox.draggable = true;
    toolbox.resizable = true;
    toolbox.closable = true;
    final before = floating.get(id);
    if (before == null) return;
    if (before.width != null) toolbox.width = before.width;
    if (before.height != null) toolbox.height = before.height;
    toolbox.left = left.has(id) ? GAP : FlxG.width - toolbox.width - GAP;
    toolbox.top = top(left.has(id) ? LEFT : RIGHT) + GAP;
  }

  function set_enabled(value:Bool):Bool
  {
    if (enabled == value) return value;
    final opened:Array<ChartEditorDock.ChartEditorDockTab> = left.tabs.concat(right.tabs).filter(tab -> tab.menuItem.selected);
    for (tab in opened)
      editor.setToolboxState(tab.id, false);
    left.open(null);
    right.open(null);
    enabled = value;
    haxe.ui.Toolkit.callLater(() -> for (tab in opened) tab.menuItem.selected = true);
    return value;
  }

  function top(side:ChartEditorDockSide):Float
  {
    final bar:Float = ChartEditorState.TOP_BAR_HEIGHT;
    return Math.max(bar, Main.debugDisplayBottom(side == LEFT) ?? bar);
  }

  public function place():Void
  {
    final bottom:Float = FlxG.height - ChartEditorState.PLAYBAR_HEIGHT - 10;
    final leftWidth:Float = Math.min(MAX_WIDTH, ChartEditorLayoutHandler.notePreviewXPos() - GAP);
    final gridRight:Float = ChartEditorState.GRID_X_POS + ChartEditorState.GRID_SIZE * (ChartEditorState.STRUMLINE_SIZE * 2 + 1) + ICON_ROOM;
    final rightWidth:Float = Math.min(MAX_WIDTH, FlxG.width - gridRight);
    placeDock(left, 0, top(LEFT), leftWidth, bottom);
    placeDock(right, FlxG.width - rightWidth, top(RIGHT), rightWidth, bottom);
    placedLeft = leftWidth;
    placedTop = top(LEFT) + top(RIGHT) * 10000;
    placedBottom = bottom;
  }

  function placeDock(dock:ChartEditorDock, x:Float, y:Float, width:Float, bottom:Float):Void
  {
    dock.left = x;
    dock.top = y;
    dock.width = width;
    dock.height = bottom - y;
    final id:Null<String> = dock.current;
    final toolbox:Null<CollapsibleDialog> = id == null ? null : editor.activeToolboxes.get(id);
    if (toolbox != null) fit(dock, toolbox);
  }

  function fit(dock:ChartEditorDock, toolbox:CollapsibleDialog):Void
  {
    toolbox.width = dock.width;
    toolbox.height = dock.height - ChartEditorDock.HEADER_HEIGHT;
    toolbox.left = dock.left;
    toolbox.top = dock.top + ChartEditorDock.HEADER_HEIGHT;
  }

  public function update():Void
  {
    final bottom:Float = FlxG.height - ChartEditorState.PLAYBAR_HEIGHT - 10;
    final leftWidth:Float = Math.min(MAX_WIDTH, ChartEditorLayoutHandler.notePreviewXPos() - GAP);
    if (bottom != placedBottom || leftWidth != placedLeft || Math.abs(top(LEFT) + top(RIGHT) * 10000 - placedTop) > 1) place();
  }
}
#end
