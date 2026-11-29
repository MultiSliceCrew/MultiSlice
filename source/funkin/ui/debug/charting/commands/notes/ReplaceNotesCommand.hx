package funkin.ui.debug.charting.commands.notes;

#if FEATURE_CHART_EDITOR
import funkin.data.song.SongData.SongNoteData;
import funkin.data.song.SongDataUtils;
import funkin.ui.debug.charting.commands.ChartEditorCommand;

@:nullSafety
@:access(funkin.ui.debug.charting.ChartEditorState)
class ReplaceNotesCommand implements ChartEditorCommand
{
  var oldNotes:Array<SongNoteData>;
  var newNotes:Array<SongNoteData>;
  var label:String;

  public function new(oldNotes:Array<SongNoteData>, newNotes:Array<SongNoteData>, label:String)
  {
    this.oldNotes = oldNotes;
    this.newNotes = newNotes;
    this.label = label;
  }

  public function execute(state:ChartEditorState):Void
  {
    apply(state, oldNotes, newNotes);
  }

  public function undo(state:ChartEditorState):Void
  {
    apply(state, newNotes, oldNotes);
  }

  function apply(state:ChartEditorState, remove:Array<SongNoteData>, add:Array<SongNoteData>):Void
  {
    state.currentSongChartNoteData = SongDataUtils.subtractNotes(state.currentSongChartNoteData, remove).concat(add);
    state.currentNoteSelection = add;
    state.currentEventSelection = [];
    state.saveDataDirty = true;
    state.noteDisplayDirty = true;
    state.notePreviewDirty = true;
    state.sortChartData();
  }

  public function shouldAddToHistory(state:ChartEditorState):Bool
  {
    return oldNotes.length > 0 || newNotes.length > 0;
  }

  public function toString():String
  {
    return '$label (${oldNotes.length} Notes)';
  }
}
#end
