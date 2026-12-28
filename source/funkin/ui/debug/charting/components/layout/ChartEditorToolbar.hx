package funkin.ui.debug.charting.components.layout;

#if FEATURE_CHART_EDITOR
import funkin.ui.debug.EditorToolbar;
import funkin.ui.debug.charting.components.palette.ChartEditorCommandPalette;
import haxe.ui.core.Component;
import haxe.ui.events.MouseEvent;

@:access(funkin.ui.debug.charting.ChartEditorState)
class ChartEditorToolbar extends EditorToolbar
{
  public static inline final HEIGHT:Int = EditorToolbar.HEIGHT;

  final editor:ChartEditorState;

  public function new(state:ChartEditorState)
  {
    super();
    editor = state;
    id = 'chartEditorToolbar';

    #if FEATURE_TOUCH_CONTROLS
    addButton('back', 'Leave the editor', () -> editor.quitChartEditor(true));
    #end
    addButton('save', 'Save Chart (Ctrl+S)', () -> press(editor.menubarItemSaveChart));
    addRule();
    addButton('undo', 'Undo (Ctrl+Z)', () -> press(editor.menubarItemUndo), () -> editor.undoHistory.length > 0);
    addButton('redo', 'Redo (Ctrl+Y)', () -> press(editor.menubarItemRedo), () -> editor.redoHistory.length > 0);
    addRule();
    addButton('cut', 'Cut (Ctrl+X)', () -> press(editor.menubarItemCut), hasSelection);
    addButton('copy', 'Copy (Ctrl+C)', () -> press(editor.menubarItemCopy), hasSelection);
    addButton('paste', 'Paste at the playhead (Ctrl+V)', () -> press(editor.menubarItemPaste));
    addButton('trash', 'Delete the selection (Delete)', () -> press(editor.menubarItemDelete), hasSelection);
    addButton('flip', 'Mirror the selected notes left to right (Ctrl+Shift+M)', () -> press(editor.menubarItemMirrorX), hasNotes);
    addRule();
    addStepper('magnet', 'Note snap. Click to go back to 1/16.', () -> '1/${editor.noteSnapQuant}', () -> press(editor.menuBarItemNoteSnapDecrease),
      () -> press(editor.menuBarItemNoteSnapIncrease), () -> editor.noteSnapQuantIndex = ChartEditorState.BASE_QUANT_INDEX);
    addStepper('search', 'Zoom. Click to go back to 1x.', () -> '${ChartEditorState.ZOOM_LEVELS[editor.zoomLevelIndex]}x', () -> editor.zoomLevelIndex--,
      () -> editor.zoomLevelIndex++, () -> editor.zoomLevelIndex = ChartEditorState.BASE_ZOOM_INDEX);
    addRule();
    addToggle('wave', 'Waveforms', () -> editor.menubarItemViewWaveforms.selected, value -> editor.menubarItemViewWaveforms.selected = value);
    addToggle('heat', 'Difficulty heatmap', () -> editor.showDifficultyHeatmap, value -> editor.menubarItemViewDifficultyHeatmap.selected = value);
    addToggle('metronome', 'Metronome', () -> !editor.metronomeMuted, value -> editor.menubarItemMuteMetronome.selected = !value);
    addToggle('hit', 'Hitsounds', () -> !editor.hitsoundsMuted, value -> editor.menubarItemMuteHitsounds.selected = !value);
    addRule();
    addButton('test', 'Playtest (Enter)', () -> press(editor.menubarItemPlaytestFull));
    addButton('command', 'Find a command (Ctrl+Shift+P)', () -> ChartEditorCommandPalette.openPalette(editor, '>'));

    addSpace();

    addToggle('panel-left', 'Song panel', () -> isDockOpen(LEFT), value -> toggleDock(LEFT, value));
    addToggle('panel-right', 'Notes and events panel', () -> isDockOpen(RIGHT), value -> toggleDock(RIGHT, value));
  }

  function hasSelection():Bool
  {
    return editor.currentNoteSelection.length > 0 || editor.currentEventSelection.length > 0;
  }

  function hasNotes():Bool
  {
    return editor.currentNoteSelection.length > 0;
  }

  function isDockOpen(side:ChartEditorDock.ChartEditorDockSide):Bool
  {
    return editor.docks?.isOpen(side) ?? false;
  }

  function toggleDock(side:ChartEditorDock.ChartEditorDockSide, value:Bool):Void
  {
    editor.docks?.setOpen(side, value);
  }

  static function press(item:Component):Void
  {
    if (item != null && !item.disabled) item.dispatch(new MouseEvent(MouseEvent.CLICK));
  }

  override function run(action:Void->Void):Void
  {
    if (editor.isHaxeUIDialogOpen && ChartEditorCommandPalette.instance == null) return;
    super.run(action);
  }
}
#end
