package funkin.ui.debug.charting.handlers.chart;

#if FEATURE_CHART_EDITOR
import funkin.data.song.SongData.SongEventData;
import funkin.data.song.SongData.SongNoteData;
import funkin.ui.debug.charting.commands.notes.ReplaceNotesCommand;
import funkin.ui.debug.charting.commands.selection.SetItemSelectionCommand;
import haxe.ui.components.Button;
import haxe.ui.containers.menus.Menu;
import haxe.ui.containers.menus.MenuItem;
import haxe.ui.containers.menus.MenuSeparator;

typedef ChartToolEntry =
{
  var text:String;
  @:optional var shortcut:String;
  @:optional var tooltip:String;
  var action:ChartEditorState->Void;
}

@:nullSafety
@:access(funkin.ui.debug.charting.ChartEditorState)
class ChartEditorToolsHandler
{
  static final SIZE:Int = ChartEditorState.STRUMLINE_SIZE;

  public static function setupToolsMenu(state:ChartEditorState):Void
  {
    final bar = state.menubar;
    if (bar == null || bar.findComponent('menubarTools', Menu) != null) return;

    final tools:Menu = new Menu();
    tools.id = 'menubarTools';
    tools.text = 'Tools';

    tools.addComponent(section('Notes', [
      {text: 'Quantize to Snap', tooltip: 'Move the selected notes onto the current snap grid.', action: quantizeSelection},
      {text: 'Shift Forward 1 Step', shortcut: 'Alt+]', action: s -> shiftSelection(s, 1)},
      {text: 'Shift Back 1 Step', shortcut: 'Alt+[', action: s -> shiftSelection(s, -1)},
      null,
      {text: 'Stretch Timing x2', tooltip: 'Spread the selected notes twice as far apart from the first one.', action: s -> stretchSelection(s, 2)},
      {text: 'Compress Timing x0.5', tooltip: 'Pull the selected notes twice as close to the first one.', action: s -> stretchSelection(s, 0.5)},
      null,
      {text: 'Double Hold Lengths', action: s -> scaleLengths(s, 2)},
      {text: 'Halve Hold Lengths', action: s -> scaleLengths(s, 0.5)},
      {text: 'Remove Holds', tooltip: 'Turn the selected hold notes into taps.', action: s -> scaleLengths(s, 0)},
      null,
      {text: 'Randomize Lanes', tooltip: 'Shuffle the lanes of the selected notes without changing their side.', action: randomizeLanes},
      {text: 'Swap Left and Right', tooltip: 'Swap the left and right arrows of the selected notes.', action: s -> remapLanes(s, [3, 1, 2, 0])},
      {text: 'Swap Up and Down', tooltip: 'Swap the up and down arrows of the selected notes.', action: s -> remapLanes(s, [0, 2, 1, 3])},
      {text: 'Copy to the Other Side', tooltip: 'Add a copy of the selected notes to the other strumline.', action: copyToOtherSide}
    ]));

    tools.addComponent(section('Selection', [
      {text: 'Select Player Notes', action: s -> selectWhere(s, n -> n.getStrumlineIndex(SIZE) == 0)},
      {text: 'Select Opponent Notes', action: s -> selectWhere(s, n -> n.getStrumlineIndex(SIZE) == 1)},
      {text: 'Select Hold Notes', action: s -> selectWhere(s, n -> n.length > 0)},
      {text: 'Select Notes with a Kind', tooltip: 'Select every note that has a note kind.', action: s -> selectWhere(s, n -> n.kind != null && n.kind != '')},
      {text: 'Select Overlapping Notes', tooltip: 'Select notes that start inside a hold note of the same lane.', action: selectOverlapping},
      null,
      {text: 'Keep Every Other Note', tooltip: 'Keep only every second note of the selection selected.', action: s -> thinSelection(s, 2)}
    ]));

    tools.addComponent(section('Navigation', [
      {text: 'Next Note', shortcut: 'Alt+.', action: s -> jumpToNote(s, 1)},
      {text: 'Previous Note', shortcut: 'Alt+,', action: s -> jumpToNote(s, -1)},
      {text: 'First Note', action: s -> jumpToEdge(s, true)},
      {text: 'Last Note', action: s -> jumpToEdge(s, false)},
      {text: 'Next Event', action: s -> jumpToEvent(s, 1)},
      {text: 'Previous Event', action: s -> jumpToEvent(s, -1)}
    ]));

    tools.addComponent(section('Analysis', [
      {text: 'Chart Statistics', action: showStatistics},
      {text: 'Find Problems', tooltip: 'Look for stacked notes, overlapping holds and notes past the end of the song.', action: findProblems}
    ]));

    bar.addComponent(tools);

    var toolsButton:Null<Button> = null;
    var helpIndex:Int = -1;
    for (i => child in bar.childComponents)
    {
      if (!Std.isOfType(child, Button)) continue;
      final button:Button = cast child;
      if (button.text == 'Help' && helpIndex < 0) helpIndex = i;
      if (button.text == 'Tools') toolsButton = button;
    }
    if (toolsButton != null && helpIndex >= 0) bar.setComponentIndex(toolsButton, helpIndex);
  }

  public static function reserveDebugArea(state:ChartEditorState):Void
  {
    final bar = state.menubar;
    if (bar == null) return;
    Main.reserveTopArea(bar.screenTop + bar.height);
  }

  public static function handleToolKeys(state:ChartEditorState):Void
  {
    if (!FlxG.keys.pressed.ALT || state.isHaxeUIFocused) return;
    if (FlxG.keys.justPressed.RBRACKET) shiftSelection(state, 1);
    if (FlxG.keys.justPressed.LBRACKET) shiftSelection(state, -1);
    if (FlxG.keys.justPressed.PERIOD) jumpToNote(state, 1);
    if (FlxG.keys.justPressed.COMMA) jumpToNote(state, -1);
  }

  static function section(title:String, entries:Array<Null<ChartToolEntry>>):Menu
  {
    final menu:Menu = new Menu();
    menu.text = title;
    for (entry in entries)
    {
      if (entry == null)
      {
        menu.addComponent(new MenuSeparator());
        continue;
      }
      final item:MenuItem = new MenuItem();
      item.text = entry.text;
      if (entry.shortcut != null) item.shortcutText = entry.shortcut;
      if (entry.tooltip != null) item.tooltip = entry.tooltip;
      final action:ChartEditorState->Void = entry.action;
      item.onClick = _ -> {
        final current:Null<ChartEditorState> = Std.isOfType(FlxG.state, ChartEditorState) ? cast FlxG.state : null;
        if (current != null) action(current);
      };
      menu.addComponent(item);
    }
    return menu;
  }

  static function selection(state:ChartEditorState):Null<Array<SongNoteData>>
  {
    if (state.currentNoteSelection.length == 0)
    {
      state.warning('No Notes Selected', 'Select some notes first.');
      return null;
    }
    return state.currentNoteSelection.copy();
  }

  static function replace(state:ChartEditorState, oldNotes:Array<SongNoteData>, newNotes:Array<SongNoteData>, label:String):Void
  {
    state.performCommand(new ReplaceNotesCommand(oldNotes, newNotes, label));
  }

  static function copyNote(note:SongNoteData, ?time:Float, ?data:Int, ?length:Float):SongNoteData
  {
    return new SongNoteData(time ?? note.time, data ?? note.data, length ?? note.length, note.kind ?? '', note.params != null ? note.params.copy() : null);
  }

  static function stepMs(time:Float):Float
  {
    final conductor = Conductor.instance;
    final step:Float = conductor.getTimeInSteps(time);
    return conductor.getStepTimeInMs(step + 1) - conductor.getStepTimeInMs(step);
  }

  static function quantizeSelection(state:ChartEditorState):Void
  {
    final notes = selection(state);
    if (notes == null) return;
    final conductor = Conductor.instance;
    final ratio:Float = state.noteSnapRatio;
    final result:Array<SongNoteData> = [];
    for (note in notes)
    {
      final steps:Float = conductor.getTimeInSteps(note.time);
      final snapped:Float = Math.round(steps / ratio) * ratio;
      result.push(copyNote(note, Math.max(0, conductor.getStepTimeInMs(snapped))));
    }
    replace(state, notes, result, 'Quantize');
  }

  static function shiftSelection(state:ChartEditorState, steps:Int):Void
  {
    final notes = selection(state);
    if (notes == null) return;
    final conductor = Conductor.instance;
    final result:Array<SongNoteData> = [];
    for (note in notes)
    {
      final step:Float = conductor.getTimeInSteps(note.time) + steps * state.noteSnapRatio;
      result.push(copyNote(note, Math.max(0, conductor.getStepTimeInMs(step))));
    }
    replace(state, notes, result, steps > 0 ? 'Shift Forward' : 'Shift Back');
  }

  static function stretchSelection(state:ChartEditorState, factor:Float):Void
  {
    final notes = selection(state);
    if (notes == null) return;
    var start:Float = Math.POSITIVE_INFINITY;
    for (note in notes)
      if (note.time < start) start = note.time;
    final result:Array<SongNoteData> = [for (note in notes) copyNote(note, start + (note.time - start) * factor, null, note.length * factor)];
    replace(state, notes, result, factor > 1 ? 'Stretch Timing' : 'Compress Timing');
  }

  static function scaleLengths(state:ChartEditorState, factor:Float):Void
  {
    final notes = selection(state);
    if (notes == null) return;
    final holds:Array<SongNoteData> = [for (note in notes) if (note.length > 0) note];
    if (holds.length == 0)
    {
      state.warning('No Hold Notes', 'None of the selected notes are hold notes.');
      return;
    }
    final result:Array<SongNoteData> = [for (note in holds) copyNote(note, null, null, factor <= 0 ? 0 : Math.max(stepMs(note.time) / 2, note.length * factor))];
    replace(state, holds, result, factor <= 0 ? 'Remove Holds' : 'Scale Holds');
  }

  static function randomizeLanes(state:ChartEditorState):Void
  {
    final notes = selection(state);
    if (notes == null) return;
    final result:Array<SongNoteData> = [];
    for (note in notes)
    {
      final side:Int = note.getStrumlineIndex(SIZE);
      result.push(copyNote(note, null, side * SIZE + FlxG.random.int(0, SIZE - 1)));
    }
    replace(state, notes, result, 'Randomize Lanes');
  }

  static function remapLanes(state:ChartEditorState, map:Array<Int>):Void
  {
    final notes = selection(state);
    if (notes == null) return;
    final result:Array<SongNoteData> = [];
    for (note in notes)
    {
      final side:Int = note.getStrumlineIndex(SIZE);
      final lane:Int = note.getDirection(SIZE);
      result.push(copyNote(note, null, side * SIZE + map[lane]));
    }
    replace(state, notes, result, 'Swap Lanes');
  }

  static function copyToOtherSide(state:ChartEditorState):Void
  {
    final notes = selection(state);
    if (notes == null) return;
    final copies:Array<SongNoteData> = [];
    for (note in notes)
    {
      final side:Int = note.getStrumlineIndex(SIZE) == 0 ? 1 : 0;
      copies.push(copyNote(note, null, side * SIZE + note.getDirection(SIZE)));
    }
    replace(state, [], copies, 'Copy to Other Side');
  }

  static function selectWhere(state:ChartEditorState, filter:SongNoteData->Bool):Void
  {
    final notes:Array<SongNoteData> = [for (note in state.currentSongChartNoteData) if (filter(note)) note];
    state.performCommand(new SetItemSelectionCommand(notes, []));
    state.info('Selection', '${notes.length} notes selected.');
  }

  static function overlapping(notes:Array<SongNoteData>):Array<SongNoteData>
  {
    final result:Array<SongNoteData> = [];
    final lastEnd:Map<Int, Float> = [];
    final sorted:Array<SongNoteData> = notes.copy();
    sorted.sort((a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));
    for (note in sorted)
    {
      final end:Null<Float> = lastEnd.get(note.data);
      if (end != null && note.time < end - 1) result.push(note);
      final noteEnd:Float = note.time + note.length;
      if (end == null || noteEnd > end) lastEnd.set(note.data, noteEnd);
    }
    return result;
  }

  static function selectOverlapping(state:ChartEditorState):Void
  {
    selectNotes(state, overlapping(state.currentSongChartNoteData));
  }

  static function selectNotes(state:ChartEditorState, notes:Array<SongNoteData>):Void
  {
    state.performCommand(new SetItemSelectionCommand(notes, []));
    state.info('Selection', '${notes.length} notes selected.');
  }

  static function thinSelection(state:ChartEditorState, every:Int):Void
  {
    final notes = selection(state);
    if (notes == null) return;
    notes.sort((a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));
    selectNotes(state, [for (i => note in notes) if (i % every == 0) note]);
  }

  static function playheadTime(state:ChartEditorState):Float
  {
    return state.scrollPositionInMs + state.playheadPositionInMs;
  }

  static function jumpTo(state:ChartEditorState, time:Float):Void
  {
    state.scrollPositionInMs = Math.max(0, time - state.playheadPositionInMs);
    state.moveSongToScrollPosition();
  }

  static function jumpToNote(state:ChartEditorState, direction:Int):Void
  {
    final now:Float = playheadTime(state);
    var target:Null<Float> = null;
    for (note in state.currentSongChartNoteData)
    {
      if (direction > 0 && note.time > now + 1 && (target == null || note.time < target)) target = note.time;
      if (direction < 0 && note.time < now - 1 && (target == null || note.time > target)) target = note.time;
    }
    if (target != null) jumpTo(state, target);
  }

  static function jumpToEvent(state:ChartEditorState, direction:Int):Void
  {
    final now:Float = playheadTime(state);
    var target:Null<Float> = null;
    for (event in state.currentSongChartEventData)
    {
      if (direction > 0 && event.time > now + 1 && (target == null || event.time < target)) target = event.time;
      if (direction < 0 && event.time < now - 1 && (target == null || event.time > target)) target = event.time;
    }
    if (target != null) jumpTo(state, target);
  }

  static function jumpToEdge(state:ChartEditorState, first:Bool):Void
  {
    final notes:Array<SongNoteData> = state.currentSongChartNoteData;
    if (notes.length == 0) return;
    var target:Float = first ? Math.POSITIVE_INFINITY : Math.NEGATIVE_INFINITY;
    for (note in notes)
      target = first ? Math.min(target, note.time) : Math.max(target, note.time);
    jumpTo(state, target);
  }

  static function showStatistics(state:ChartEditorState):Void
  {
    final notes:Array<SongNoteData> = state.currentSongChartNoteData;
    var player:Int = 0;
    var opponent:Int = 0;
    var holds:Int = 0;
    var kinds:Int = 0;
    final times:Array<Float> = [];
    for (note in notes)
    {
      if (note.getStrumlineIndex(SIZE) == 0) player++;
      else
        opponent++;
      if (note.length > 0) holds++;
      if (note.kind != null && note.kind != '') kinds++;
      if (note.getStrumlineIndex(SIZE) == 0) times.push(note.time);
    }
    times.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
    var peak:Int = 0;
    var start:Int = 0;
    for (end in 0...times.length)
    {
      while (times[end] - times[start] > 1000)
        start++;
      if (end - start + 1 > peak) peak = end - start + 1;
    }
    final seconds:Float = times.length > 1 ? (times[times.length - 1] - times[0]) / 1000 : 0;
    final average:Float = seconds > 0 ? Math.round(times.length / seconds * 10) / 10 : 0;
    state.info('Chart Statistics',
      'Notes: ${notes.length} (player $player, opponent $opponent)\nHolds: $holds, with a kind: $kinds\nEvents: ${state.currentSongChartEventData.length}\nPlayer NPS: average $average, peak $peak');
  }

  static function findProblems(state:ChartEditorState):Void
  {
    final notes:Array<SongNoteData> = state.currentSongChartNoteData;
    final stacked:Array<SongNoteData> = [];
    final seen:Map<String, Bool> = [];
    for (note in notes)
    {
      final key:String = '${note.data}:${Math.round(note.time)}';
      if (seen.exists(key)) stacked.push(note);
      else
        seen.set(key, true);
    }
    final overlaps:Array<SongNoteData> = overlapping(notes);
    final length:Float = state.songLengthInMs;
    final late:Array<SongNoteData> = [for (note in notes) if (length > 0 && note.time + note.length > length) note];
    final problems:Array<SongNoteData> = stacked.concat([for (n in overlaps) if (!stacked.contains(n)) n]).concat([for (n in late) if (!stacked.contains(n) && !overlaps.contains(n)) n]);
    if (problems.length == 0)
    {
      state.success('No Problems Found', 'The chart has no stacked notes, overlapping holds or notes past the end.');
      return;
    }
    state.performCommand(new SetItemSelectionCommand(problems, []));
    state.warning('Problems Found', 'Stacked: ${stacked.length}, overlapping: ${overlaps.length}, past the end: ${late.length}.\nThe notes are now selected.');
  }
}
#end
