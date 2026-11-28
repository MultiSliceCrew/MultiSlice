package funkin.ui.debug.charting.handlers.editor;

#if FEATURE_CHART_EDITOR
import funkin.save.Save;
import funkin.ui.debug.charting.components.ChartEditorTouchToolbar;
import haxe.ui.containers.dialogs.CollapsibleDialog;
import haxe.ui.containers.menus.MenuCheckBox;

@:access(funkin.ui.debug.charting.ChartEditorState)
class ChartEditorSessionHandler
{
  static function getToolboxMenuItems(state:ChartEditorState):Map<String, Null<MenuCheckBox>>
  {
    return [
      ChartEditorState.CHART_EDITOR_TOOLBOX_DIFFICULTY_LAYOUT => state.menubarItemToggleToolboxDifficulty,
      ChartEditorState.CHART_EDITOR_TOOLBOX_METADATA_LAYOUT => state.menubarItemToggleToolboxMetadata,
      ChartEditorState.CHART_EDITOR_TOOLBOX_TIMING_LAYOUT => state.menubarItemToggleToolboxTiming,
      ChartEditorState.CHART_EDITOR_TOOLBOX_NOTE_DATA_LAYOUT => state.menubarItemToggleToolboxNoteData,
      ChartEditorState.CHART_EDITOR_TOOLBOX_EVENT_DATA_LAYOUT => state.menubarItemToggleToolboxEventData,
      ChartEditorState.CHART_EDITOR_TOOLBOX_PLAYER_PREVIEW_LAYOUT => state.menubarItemToggleToolboxPlayerPreview,
      ChartEditorState.CHART_EDITOR_TOOLBOX_OPPONENT_PREVIEW_LAYOUT => state.menubarItemToggleToolboxOpponentPreview,
      ChartEditorState.CHART_EDITOR_TOOLBOX_GIRLFRIEND_PREVIEW_LAYOUT => state.menubarItemToggleToolboxGirlfriendPreview
    ];
  }

  public static function saveSession(state:ChartEditorState):Void
  {
    try
    {
      final toolboxes:Array<Dynamic> = [];
      for (id => menuItem in getToolboxMenuItems(state))
      {
        if (menuItem == null || !menuItem.selected) continue;
        final toolbox:Null<CollapsibleDialog> = state.activeToolboxes.get(id);
        if (toolbox == null || toolbox.hidden) continue;
        toolboxes.push({
          id: id,
          x: toolbox.left,
          y: toolbox.top,
          width: toolbox.width,
          height: toolbox.height,
          minimized: toolbox.minimized,
          transparent: toolbox.hasClass(funkin.ui.debug.charting.handlers.ui.ChartEditorToolboxHandler.PREVIEW_TRANSPARENT_CLASS)
        });
      }

      final toolbar:Null<ChartEditorTouchToolbar> = ChartEditorTouchToolbar.instance;
      Save.instance.setChartEditorSession({
        toolboxes: toolboxes,
        toolbarCollapsed: toolbar?.isCollapsed() ?? false,
        multiSelect: state.touchMultiSelect,
        boxSelect: state.touchBoxSelect
      });
    }
    catch (e:Dynamic) {}
  }

  public static function restoreSession(state:ChartEditorState):Void
  {
    final session:Dynamic = Save.instance.getChartEditorSession();
    if (session == null) return;

    state.touchMultiSelect = session.multiSelect == true;
    state.touchBoxSelect = session.boxSelect == true;
    ChartEditorTouchToolbar.instance?.applySession(session.toolbarCollapsed == true);

    final toolboxes:Null<Array<Dynamic>> = Std.isOfType(session.toolboxes, Array) ? session.toolboxes : null;
    if (toolboxes == null) return;

    final menuItems:Map<String, Null<MenuCheckBox>> = getToolboxMenuItems(state);
    for (entry in toolboxes)
    {
      final id:String = Std.string(entry.id);
      final menuItem:Null<MenuCheckBox> = menuItems.get(id);
      if (menuItem == null) continue;
      if (!menuItem.selected) menuItem.selected = true;

      haxe.ui.Toolkit.callLater(() -> haxe.ui.Toolkit.callLater(() -> applyToolboxLayout(state, id, entry)));
    }
  }

  static function applyToolboxLayout(state:ChartEditorState, id:String, entry:Dynamic):Void
  {
    final toolbox:Null<CollapsibleDialog> = state.activeToolboxes.get(id);
    if (toolbox == null) return;

    final x:Float = toFloat(entry.x, toolbox.left);
    final y:Float = toFloat(entry.y, toolbox.top);
    final width:Float = toFloat(entry.width, toolbox.width);
    final height:Float = toFloat(entry.height, toolbox.height);

    toolbox.left = Math.max(0, Math.min(FlxG.width - 40, x));
    toolbox.top = Math.max(0, Math.min(FlxG.height - 40, y));
    final isPreview:Bool = id == ChartEditorState.CHART_EDITOR_TOOLBOX_PLAYER_PREVIEW_LAYOUT
      || id == ChartEditorState.CHART_EDITOR_TOOLBOX_OPPONENT_PREVIEW_LAYOUT
      || id == ChartEditorState.CHART_EDITOR_TOOLBOX_GIRLFRIEND_PREVIEW_LAYOUT;
    if (isPreview && width > 40 && height > 40)
    {
      funkin.ui.debug.charting.handlers.ui.ChartEditorUIHandler.pendingPreviewSizes.set(toolbox.id ?? '', {width: width, height: height});
      toolbox.userData = null;
    }
    else
    {
      if (width > 40) toolbox.width = width;
      if (height > 40) toolbox.height = height;
    }
    if (entry.minimized == true) toolbox.minimized = true;

    if (entry.transparent == true && !toolbox.hasClass(funkin.ui.debug.charting.handlers.ui.ChartEditorToolboxHandler.PREVIEW_TRANSPARENT_CLASS))
    {
      toolbox.addClass(funkin.ui.debug.charting.handlers.ui.ChartEditorToolboxHandler.PREVIEW_TRANSPARENT_CLASS);
    }

    if (id == ChartEditorState.CHART_EDITOR_TOOLBOX_PLAYER_PREVIEW_LAYOUT) state.playerPreviewDirty = true;
    if (id == ChartEditorState.CHART_EDITOR_TOOLBOX_OPPONENT_PREVIEW_LAYOUT) state.opponentPreviewDirty = true;
    if (id == ChartEditorState.CHART_EDITOR_TOOLBOX_GIRLFRIEND_PREVIEW_LAYOUT) state.girlfriendPreviewDirty = true;
  }

  static function toFloat(value:Dynamic, fallback:Float):Float
  {
    if (value == null) return fallback;
    final parsed:Float = Std.parseFloat(Std.string(value));
    return Math.isNaN(parsed) ? fallback : parsed;
  }
}
#end
