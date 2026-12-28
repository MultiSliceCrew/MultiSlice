package funkin.ui.debug.charting.handlers.chart;

#if FEATURE_CHART_EDITOR
import funkin.data.song.SongData.SongEventData;
import funkin.data.song.SongData.SongNoteData;
import funkin.ui.debug.charting.commands.notes.ReplaceNotesCommand;
import funkin.ui.debug.charting.commands.selection.SetItemSelectionCommand;
import haxe.ui.components.Button;
import haxe.ui.components.Canvas;
import haxe.ui.containers.dialogs.Dialog;
import haxe.ui.containers.dialogs.Dialog.DialogButton;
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
      {text: 'Copy to the Other Side', tooltip: 'Add a copy of the selected notes to the other strumline.', action: copyToOtherSide},
      {text: 'Move to the Other Side', tooltip: 'Move the selected notes to the other strumline, keeping their lanes.', action: moveToOtherSide},
      null,
      {text: 'Reverse Order', tooltip: 'Play the selected notes backwards: the last note comes first, keeping the same rhythm span.', action: reverseOrder},
      {text: 'Connect into Holds', tooltip: 'Make each selected note hold until the next note in its lane.', action: connectHolds},
      {text: 'Make Jumps', tooltip: 'Add the mirrored arrow next to every selected note, turning singles into jumps.', action: makeJumps},
      {text: 'Remove Jumps', tooltip: 'Keep only one arrow where the selection has several at the same time on the same side.', action: removeJumps},
      {text: 'Turn Jacks into Trills', tooltip: 'When two selected notes in a row use the same lane, move the second one to a neighbour lane.', action: breakJacks}
    ]));

    tools.addComponent(section('Patterns', [
      {text: 'Stairs Up', tooltip: 'With notes selected, change their lanes; with none, fill this section at the current snap.', action: s -> applyPattern(s, 'Stairs Up', i -> i % 4)},
      {text: 'Stairs Down', action: s -> applyPattern(s, 'Stairs Down', i -> 3 - i % 4)},
      {text: 'Zigzag', action: s -> applyPattern(s, 'Zigzag', i -> [0, 1, 2, 3, 2, 1][i % 6])},
      {text: 'Trill Left and Right', action: s -> applyPattern(s, 'Trill', i -> i % 2 == 0 ? 0 : 3)},
      {text: 'Trill Down and Up', action: s -> applyPattern(s, 'Trill', i -> i % 2 == 0 ? 1 : 2)},
      {text: 'Jumptrill', tooltip: 'Alternate between the left pair and the right pair of arrows.', action: s -> applyPattern(s, 'Jumptrill', i -> i % 2 == 0 ? 0 : 3, i -> i % 2 == 0 ? 1 : 2)},
      {text: 'Jacks', tooltip: 'Repeat the lane of the first note.', action: s -> applyPattern(s, 'Jacks', null)},
      {text: 'Random Without Repeats', action: s -> applyPattern(s, 'Random', randomLane())}
    ]));

    tools.addComponent(section('Section', [
      {text: 'Select Section', tooltip: 'Select every note in the measure under the playhead.', action: s -> selectSection(s, false)},
      {text: 'Select Section Side', tooltip: 'Select the notes of one strumline in the measure under the playhead.', action: s -> selectSection(s, true)},
      null,
      {text: 'Copy Last Section Here', tooltip: 'Copy the notes of the previous measure into the measure under the playhead.', action: s -> copySection(s, -1, 0)},
      {text: 'Duplicate Section Forward', tooltip: 'Copy the notes of this measure into the next measure.', action: s -> copySection(s, 0, 1)},
      {text: 'Clear Section', tooltip: 'Remove every note in the measure under the playhead.', action: clearSection},
      {text: 'Swap Section Sides', tooltip: 'Move the player notes of this measure to the opponent and the opponent notes to the player.', action: swapSection},
      {text: 'Mirror Section', tooltip: 'Flip the arrows of this measure from left to right.', action: s -> remapSection(s, [3, 2, 1, 0])},
      null,
      {text: 'Next Section', shortcut: 'Alt+Down', action: s -> jumpSection(s, 1)},
      {text: 'Previous Section', shortcut: 'Alt+Up', action: s -> jumpSection(s, -1)}
    ]));

    tools.addComponent(section('Selection', [
      {text: 'Select Player Notes', action: s -> selectWhere(s, n -> n.getStrumlineIndex(SIZE) == 0)},
      {text: 'Select Opponent Notes', action: s -> selectWhere(s, n -> n.getStrumlineIndex(SIZE) == 1)},
      {text: 'Select Hold Notes', action: s -> selectWhere(s, n -> n.length > 0)},
      {text: 'Select Notes with a Kind', tooltip: 'Select every note that has a note kind.', action: s -> selectWhere(s, n -> n.kind != null && n.kind != '')},
      {text: 'Select Overlapping Notes', tooltip: 'Select notes that start inside a hold note of the same lane.', action: selectOverlapping},
      null,
      {text: 'Keep Every Other Note', tooltip: 'Keep only every second note of the selection selected.', action: s -> thinSelection(s, 2)},
      {text: 'Select Same Lane', tooltip: 'Select every note in the lanes of the selected notes.', action: selectSameLanes},
      {text: 'Select Same Kind', tooltip: 'Select every note with the same note kind as the selected notes.', action: selectSameKinds},
      {text: 'Select Unsnapped Notes', tooltip: 'Select notes that are not on a 1/192 grid line.', action: selectUnsnapped}
    ]));

    tools.addComponent(section('Navigation', [
      {text: 'Next Note', shortcut: 'Alt+.', action: s -> jumpToNote(s, 1)},
      {text: 'Previous Note', shortcut: 'Alt+,', action: s -> jumpToNote(s, -1)},
      {text: 'First Note', action: s -> jumpToEdge(s, true)},
      {text: 'Last Note', action: s -> jumpToEdge(s, false)},
      {text: 'Next Event', action: s -> jumpToEvent(s, 1)},
      {text: 'Previous Event', action: s -> jumpToEvent(s, -1)},
      {text: 'Next Comment', action: s -> jumpToComment(s, 1)},
      {text: 'Previous Comment', action: s -> jumpToComment(s, -1)},
      {text: 'Densest Section', tooltip: 'Jump to the measure with the most notes.', action: jumpToDensest}
    ]));

    tools.addComponent(section('Analysis', [
      {text: 'Chart Statistics', action: showStatistics},
      {text: 'Note Density Graph', tooltip: 'Show how many notes each side has in every section.', action: showDensityGraph},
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
    Main.debugDisplayInBar(state.menubar.height);
    Main.reserveTopArea(0);
    Main.debugDisplayMargin.y = -6;
  }

  public static function handleToolKeys(state:ChartEditorState):Void
  {
    if (!FlxG.keys.pressed.ALT || state.isHaxeUIFocused) return;
    if (FlxG.keys.justPressed.RBRACKET) shiftSelection(state, 1);
    if (FlxG.keys.justPressed.LBRACKET) shiftSelection(state, -1);
    if (FlxG.keys.justPressed.PERIOD) jumpToNote(state, 1);
    if (FlxG.keys.justPressed.COMMA) jumpToNote(state, -1);
    if (FlxG.keys.justPressed.DOWN) jumpSection(state, 1);
    if (FlxG.keys.justPressed.UP) jumpSection(state, -1);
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

  static function measureAt(time:Float):Int
  {
    return Math.floor(Conductor.instance.getTimeInMeasures(time + 1));
  }

  static function measureStart(measure:Int):Float
  {
    return Conductor.instance.getMeasureTimeInMs(Math.max(0, measure));
  }

  static function notesInMeasure(state:ChartEditorState, measure:Int):Array<SongNoteData>
  {
    final start:Float = measureStart(measure);
    final end:Float = measureStart(measure + 1);
    return [for (note in state.currentSongChartNoteData) if (note.time >= start - 1 && note.time < end - 1) note];
  }

  static function selectSection(state:ChartEditorState, side:Bool):Void
  {
    final notes:Array<SongNoteData> = notesInMeasure(state, measureAt(playheadTime(state)));
    if (!side)
    {
      selectNotes(state, notes);
      return;
    }
    final player:Array<SongNoteData> = [for (note in notes) if (note.getStrumlineIndex(SIZE) == 0) note];
    final current:Array<SongNoteData> = state.currentNoteSelection;
    final playerSelected:Bool = player.length > 0 && current.length == player.length && player.filter(n -> current.contains(n)).length == player.length;
    selectNotes(state, playerSelected ? [for (note in notes) if (note.getStrumlineIndex(SIZE) == 1) note] : player);
  }

  static function copySection(state:ChartEditorState, from:Int, to:Int):Void
  {
    final measure:Int = measureAt(playheadTime(state));
    final source:Int = measure + from;
    final target:Int = measure + to;
    if (source < 0)
    {
      state.warning('No Section', 'There is no section before this one.');
      return;
    }
    final notes:Array<SongNoteData> = notesInMeasure(state, source);
    if (notes.length == 0)
    {
      state.warning('Empty Section', 'The section to copy has no notes.');
      return;
    }
    final offset:Float = measureStart(target) - measureStart(source);
    final existing:Array<SongNoteData> = notesInMeasure(state, target);
    final copies:Array<SongNoteData> = [];
    for (note in notes)
    {
      final time:Float = note.time + offset;
      if (Lambda.exists(existing, n -> n.data == note.data && Math.abs(n.time - time) < 1)) continue;
      copies.push(copyNote(note, time));
    }
    replace(state, [], copies, 'Copy Section');
  }

  static function clearSection(state:ChartEditorState):Void
  {
    final notes:Array<SongNoteData> = notesInMeasure(state, measureAt(playheadTime(state)));
    if (notes.length == 0) return;
    replace(state, notes, [], 'Clear Section');
  }

  static function swapSection(state:ChartEditorState):Void
  {
    final notes:Array<SongNoteData> = notesInMeasure(state, measureAt(playheadTime(state)));
    if (notes.length == 0) return;
    final result:Array<SongNoteData> = [];
    for (note in notes)
    {
      final side:Int = note.getStrumlineIndex(SIZE) == 0 ? 1 : 0;
      result.push(copyNote(note, null, side * SIZE + note.getDirection(SIZE)));
    }
    replace(state, notes, result, 'Swap Section Sides');
  }

  static function remapSection(state:ChartEditorState, map:Array<Int>):Void
  {
    final notes:Array<SongNoteData> = notesInMeasure(state, measureAt(playheadTime(state)));
    if (notes.length == 0) return;
    final result:Array<SongNoteData> = [];
    for (note in notes)
    {
      final direction:Int = note.getDirection(SIZE);
      result.push(copyNote(note, null, note.getStrumlineIndex(SIZE) * SIZE + (direction < map.length ? map[direction] : direction)));
    }
    replace(state, notes, result, 'Mirror Section');
  }

  static function jumpSection(state:ChartEditorState, direction:Int):Void
  {
    final now:Float = playheadTime(state);
    final measure:Int = measureAt(now);
    final start:Float = measureStart(measure);
    final target:Int = direction < 0 && now - start > 1 ? measure : measure + direction;
    jumpTo(state, measureStart(Std.int(Math.max(0, target))));
  }

  static function jumpToComment(state:ChartEditorState, direction:Int):Void
  {
    final now:Float = playheadTime(state);
    var target:Null<Float> = null;
    for (comment in state.currentSongChartCommentData)
    {
      final time:Float = comment.time;
      if (direction > 0 && time > now + 1 && (target == null || time < target)) target = time;
      if (direction < 0 && time < now - 1 && (target == null || time > target)) target = time;
    }
    if (target != null) jumpTo(state, target);
    else
      state.info('Comments', 'No more comments that way.');
  }

  static function jumpToDensest(state:ChartEditorState):Void
  {
    final counts:Map<Int, Int> = [];
    var best:Int = -1;
    var bestCount:Int = 0;
    for (note in state.currentSongChartNoteData)
    {
      final measure:Int = measureAt(note.time);
      final count:Int = (counts.get(measure) ?? 0) + 1;
      counts.set(measure, count);
      if (count > bestCount || (count == bestCount && measure < best))
      {
        best = measure;
        bestCount = count;
      }
    }
    if (best < 0) return;
    jumpTo(state, measureStart(best));
    state.info('Densest Section', 'Section ${best + 1} has $bestCount notes.');
  }

  static function showDensityGraph(state:ChartEditorState):Void
  {
    final notes:Array<SongNoteData> = state.currentSongChartNoteData;
    if (notes.length == 0)
    {
      state.warning('No Notes', 'The chart has no notes yet.');
      return;
    }
    final player:Map<Int, Int> = [];
    final opponent:Map<Int, Int> = [];
    var last:Int = 0;
    var peak:Int = 1;
    for (note in notes)
    {
      final measure:Int = Std.int(Math.max(0, measureAt(note.time)));
      final side:Map<Int, Int> = note.getStrumlineIndex(SIZE) == 0 ? player : opponent;
      final count:Int = (side.get(measure) ?? 0) + 1;
      side.set(measure, count);
      if (count > peak) peak = count;
      if (measure > last) last = measure;
    }
    final current:Int = measureAt(playheadTime(state));

    final width:Float = 760;
    final height:Float = 300;
    final left:Float = 36;
    final bottom:Float = 24;
    final top:Float = 12;
    final graphHeight:Float = height - bottom - top;
    final graphWidth:Float = width - left - 10;
    final columns:Int = last + 1;
    final column:Float = graphWidth / columns;

    final canvas:Canvas = new Canvas();
    canvas.width = width;
    canvas.height = height;
    final g = canvas.componentGraphics;
    g.fillStyle(0x16151F);
    g.roundedRectangle(0, 0, width, height, 10);
    g.strokeStyle(0x3A3850, 1, 1);
    for (i in 0...5)
    {
      final y:Float = top + graphHeight * i / 4;
      g.moveTo(left, y);
      g.lineTo(left + graphWidth, y);
      g.text(Std.string(Math.round(peak * (4 - i) / 4)), 4, y - 8, 0x8A87AD, 11);
    }
    if (current >= 0 && current < columns)
    {
      g.fillStyle(0xFFFFFF, 0.08);
      g.strokeStyle(null, 0, 0);
      g.rectangle(left + current * column, top, Math.max(1, column), graphHeight);
    }
    for (side in [{counts: opponent, colors: [0xC24B99, 0x6A2456], offset: 0.0}, {counts: player, colors: [0x31A2FD, 0x175A8C], offset: 0.5}])
    {
      final points:Array<Float> = [left, top + graphHeight];
      for (measure in 0...columns)
      {
        final value:Int = side.counts.get(measure) ?? 0;
        points.push(left + (measure + side.offset) * column);
        points.push(top + graphHeight - graphHeight * value / peak);
      }
      points.push(left + graphWidth);
      points.push(top + graphHeight);
      g.strokeStyle(side.colors[0], 1.5, 1);
      g.gradientStyle(LINEAR, [side.colors[0], side.colors[1]], [0.55, 0.1], null, 90);
      g.polygon(points);
    }
    final step:Int = Std.int(Math.max(1, Math.ceil(columns / 12)));
    var label:Int = 0;
    while (label < columns)
    {
      g.text(Std.string(label + 1), left + label * column, height - bottom + 4, 0x8A87AD, 11);
      label += step;
    }
    g.text('Opponent', width - 170, top + 2, 0xC24B99, 12);
    g.text('Player', width - 80, top + 2, 0x31A2FD, 12);

    final dialog:Dialog = new Dialog();
    dialog.title = 'Note Density (peak $peak notes per section)';
    dialog.buttons = DialogButton.CLOSE;
    dialog.addComponent(canvas);
    dialog.showDialog(true);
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

  static function byTime(a:SongNoteData, b:SongNoteData):Int
  {
    return a.time < b.time ? -1 : (a.time > b.time ? 1 : (a.data - b.data));
  }

  static function moveToOtherSide(state:ChartEditorState):Void
  {
    final notes = selection(state);
    if (notes == null) return;
    final result:Array<SongNoteData> = [for (note in notes) copyNote(note, null, (note.getStrumlineIndex(SIZE) == 0 ? 1 : 0) * SIZE + note.getDirection(SIZE))];
    replace(state, notes, result, 'Move to Other Side');
  }

  static function reverseOrder(state:ChartEditorState):Void
  {
    final notes = selection(state);
    if (notes == null) return;
    var start:Float = Math.POSITIVE_INFINITY;
    var end:Float = Math.NEGATIVE_INFINITY;
    for (note in notes)
    {
      start = Math.min(start, note.time);
      end = Math.max(end, note.time);
    }
    final result:Array<SongNoteData> = [for (note in notes) copyNote(note, start + end - note.time)];
    replace(state, notes, result, 'Reverse Order');
  }

  static function connectHolds(state:ChartEditorState):Void
  {
    final notes = selection(state);
    if (notes == null) return;
    final all:Array<SongNoteData> = state.currentSongChartNoteData.copy();
    all.sort(byTime);
    final result:Array<SongNoteData> = [];
    final changed:Array<SongNoteData> = [];
    for (note in notes)
    {
      var next:Null<Float> = null;
      for (other in all)
      {
        if (other.data == note.data && other.time > note.time + 1)
        {
          next = other.time;
          break;
        }
      }
      if (next == null) continue;
      final gap:Float = stepMs(note.time) * state.noteSnapRatio * 0.5;
      final length:Float = Math.max(0, next - note.time - gap);
      if (length <= 0) continue;
      changed.push(note);
      result.push(copyNote(note, null, null, length));
    }
    if (changed.length == 0)
    {
      state.warning('Nothing to Connect', 'None of the selected notes have a later note in the same lane.');
      return;
    }
    replace(state, changed, result, 'Connect into Holds');
  }

  static function makeJumps(state:ChartEditorState):Void
  {
    final notes = selection(state);
    if (notes == null) return;
    final existing:Map<String, Bool> = [for (note in state.currentSongChartNoteData) '${note.data}:${Math.round(note.time)}' => true];
    final added:Array<SongNoteData> = [];
    for (note in notes)
    {
      final side:Int = note.getStrumlineIndex(SIZE);
      final data:Int = side * SIZE + (SIZE - 1 - note.getDirection(SIZE));
      final key:String = '$data:${Math.round(note.time)}';
      if (data == note.data || existing.exists(key)) continue;
      existing.set(key, true);
      added.push(copyNote(note, null, data));
    }
    if (added.length == 0)
    {
      state.warning('Nothing to Add', 'Every selected note already has its mirrored arrow.');
      return;
    }
    replace(state, [], added, 'Make Jumps');
  }

  static function removeJumps(state:ChartEditorState):Void
  {
    final notes = selection(state);
    if (notes == null) return;
    notes.sort(byTime);
    final kept:Map<String, Bool> = [];
    final removed:Array<SongNoteData> = [];
    for (note in notes)
    {
      final key:String = '${note.getStrumlineIndex(SIZE)}:${Math.round(note.time)}';
      if (kept.exists(key)) removed.push(note);
      else
        kept.set(key, true);
    }
    if (removed.length == 0)
    {
      state.warning('No Jumps', 'The selection has no notes at the same time on the same side.');
      return;
    }
    replace(state, removed, [], 'Remove Jumps');
  }

  static function breakJacks(state:ChartEditorState):Void
  {
    final notes = selection(state);
    if (notes == null) return;
    notes.sort(byTime);
    final previousLane:Map<Int, Int> = [];
    final changed:Array<SongNoteData> = [];
    final result:Array<SongNoteData> = [];
    for (note in notes)
    {
      final side:Int = note.getStrumlineIndex(SIZE);
      var lane:Int = note.getDirection(SIZE);
      if (previousLane.get(side) == lane)
      {
        lane = lane == SIZE - 1 ? lane - 1 : lane + 1;
        changed.push(note);
        result.push(copyNote(note, null, side * SIZE + lane));
      }
      previousLane.set(side, lane);
    }
    if (changed.length == 0)
    {
      state.warning('No Jacks', 'No two selected notes in a row share a lane.');
      return;
    }
    replace(state, changed, result, 'Break Jacks');
  }

  static function randomLane():Int->Int
  {
    var last:Int = -1;
    return i ->
    {
      var lane:Int = FlxG.random.int(0, SIZE - 1);
      if (lane == last) lane = (lane + FlxG.random.int(1, SIZE - 1)) % SIZE;
      last = lane;
      return lane;
    };
  }

  static function applyPattern(state:ChartEditorState, label:String, lanes:Null<Int->Int>, ?second:Int->Int):Void
  {
    final selected:Array<SongNoteData> = state.currentNoteSelection.copy();
    if (selected.length > 0)
    {
      selected.sort(byTime);
      final times:Array<Float> = [];
      for (note in selected)
        if (times.length == 0 || Math.abs(times[times.length - 1] - note.time) > 1) times.push(note.time);
      final side:Int = selected[0].getStrumlineIndex(SIZE);
      final firstLane:Int = selected[0].getDirection(SIZE);
      final result:Array<SongNoteData> = [];
      for (i => time in times)
      {
        final source:SongNoteData = Lambda.find(selected, n -> Math.abs(n.time - time) <= 1) ?? selected[0];
        result.push(copyNote(source, time, side * SIZE + (lanes == null ? firstLane : lanes(i))));
        if (second != null) result.push(copyNote(source, time, side * SIZE + second(i)));
      }
      replace(state, selected, result, label);
      return;
    }
    final conductor = Conductor.instance;
    final measure:Int = measureAt(playheadTime(state));
    final startStep:Float = conductor.getTimeInSteps(measureStart(measure));
    final endStep:Float = conductor.getTimeInSteps(measureStart(measure + 1));
    final ratio:Float = state.noteSnapRatio;
    final existing:Map<String, Bool> = [for (note in state.currentSongChartNoteData) '${note.data}:${Math.round(note.time)}' => true];
    final added:Array<SongNoteData> = [];
    var index:Int = 0;
    var step:Float = startStep;
    while (step < endStep - 0.001 && index < 512)
    {
      final time:Float = conductor.getStepTimeInMs(step);
      final datas:Array<Int> = [lanes == null ? 0 : lanes(index)];
      if (second != null) datas.push(second(index));
      for (data in datas)
      {
        final key:String = '$data:${Math.round(time)}';
        if (existing.exists(key)) continue;
        existing.set(key, true);
        added.push(new SongNoteData(time, data, 0, state.noteKindToPlace ?? ''));
      }
      index++;
      step += ratio;
    }
    if (added.length == 0)
    {
      state.warning('Nothing Added', 'This section already has those notes.');
      return;
    }
    replace(state, [], added, label);
    state.info(label, 'Added ${added.length} player notes to section ${measure + 1}. Use Move to the Other Side for the opponent.');
  }

  static function selectSameLanes(state:ChartEditorState):Void
  {
    final notes = selection(state);
    if (notes == null) return;
    final lanes:Array<Int> = [for (note in notes) note.data];
    selectWhere(state, n -> lanes.contains(n.data));
  }

  static function selectSameKinds(state:ChartEditorState):Void
  {
    final notes = selection(state);
    if (notes == null) return;
    final kinds:Array<String> = [for (note in notes) note.kind ?? ''];
    selectWhere(state, n -> kinds.contains(n.kind ?? ''));
  }

  static function selectUnsnapped(state:ChartEditorState):Void
  {
    final conductor = Conductor.instance;
    final unsnapped:Array<SongNoteData> = [];
    for (note in state.currentSongChartNoteData)
    {
      final grid:Float = conductor.getTimeInSteps(note.time) * 48;
      if (Math.abs(grid - Math.round(grid)) > 0.05) unsnapped.push(note);
    }
    if (unsnapped.length == 0)
    {
      state.success('All Snapped', 'Every note is on a 1/192 grid line.');
      return;
    }
    selectNotes(state, unsnapped);
    state.warning('Unsnapped Notes', '${unsnapped.length} notes are off the grid. Use Quantize to Snap to fix them.');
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
