package funkin.ui.debug.modchart;

#if FEATURE_HAXEUI
import funkin.play.modchart.ModchartData;
import funkin.play.modchart.ModchartData.ModchartEventData;
import haxe.ui.components.Button;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.HorizontalSlider;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ListView;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.VBox;

/**
 * The panel at the right of the Modchart Editor: what is selected, and the list of every event.
 */
class ModchartInspector
{
  static final LANE_LABELS:Array<String> = ['All lanes', 'Left', 'Down', 'Up', 'Right'];

  static final LANE_NAMES:Array<String> = ['all', 'left', 'down', 'up', 'right'];

  static inline final LABEL_WIDTH:Float = 66;

  public final dock:EditorDock;

  final editor:ModchartEditorState;
  final innerWidth:Float;
  final title:Label;
  final hint:Label;
  final fields:VBox;
  final modifierDropDown:DropDown;
  final valueStepper:NumberStepper;
  final valueSlider:HorizontalSlider;
  final relativeCheck:CheckBox;
  final beatStepper:NumberStepper;
  final lengthStepper:NumberStepper;
  final targetButtons:Map<String, Button> = [];
  final laneButtons:Array<Button> = [];
  final easePicker:ModchartEasePicker;
  final eventList:ListView;
  final listTitle:Label;
  final listed:Array<ModchartEventData> = [];
  var syncing:Bool = false;
  var shownVersion:Int = -1;
  var sliding:Bool = false;

  public static function targetName(target:String):String
  {
    return switch (target)
    {
      case 'opponent': 'Opponent';
      case 'both': 'Both';
      default: 'Player';
    }
  }

  static function laneIconPath(lane:Int):String
  {
    final index:Int = lane < 0 || lane >= LANE_NAMES.length - 1 ? 0 : lane + 1;
    return 'assets/ui/editors/modchart-editor/lane-${LANE_NAMES[index]}-small.png';
  }

  public function new(editor:ModchartEditorState, width:Float)
  {
    this.editor = editor;
    innerWidth = width - 32;

    final built = EditorUI.panel(100, 100);
    final content:VBox = built.content;
    title = EditorUI.title('');
    content.addComponent(title);
    hint = EditorUI.wrapLabel('');
    hint.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    content.addComponent(hint);

    fields = new VBox();
    fields.percentWidth = 100;
    fields.customStyle.verticalSpacing = 6;
    content.addComponent(fields);

    modifierDropDown = EditorUI.dropDown(ModchartData.MODIFIERS.concat(funkin.play.modchart.ModchartManager.listCustomModifiers()), true);
    modifierDropDown.onChange = _ -> if (!syncing) changeModifier(EditorUI.selectedId(modifierDropDown, 'x'));
    fields.addComponent(EditorUI.labeled('Effect', modifierDropDown, LABEL_WIDTH));

    valueStepper = EditorUI.stepper(0, -100000, 100000, 0.1, 3);
    valueStepper.onChange = _ -> if (!syncing) changeValue(EditorUI.stepperValue(valueStepper, editor.current?.value ?? 0));
    fields.addComponent(EditorUI.labeled('Value', valueStepper, LABEL_WIDTH));

    valueSlider = new HorizontalSlider();
    valueSlider.percentWidth = 100;
    valueSlider.min = 0;
    valueSlider.max = 100;
    valueSlider.onDragStart = _ ->
    {
      sliding = true;
      editor.pushUndo(true);
    };
    valueSlider.onDragEnd = _ ->
    {
      sliding = false;
      editor.commit(null);
    };
    valueSlider.onChange = _ -> if (!syncing && sliding) slideValue();
    fields.addComponent(valueSlider);

    final valueRow:HBox = EditorUI.row();
    final valueButtons:Array<Button> = [
      EditorUI.button('Normal', () -> if (editor.current != null) changeValue(ModchartData.getDefaultValue(editor.current.modifier))),
      EditorUI.button('Suggested', () -> if (editor.current != null) changeValue(ModchartData.getSuggestedValue(editor.current.modifier))),
      EditorUI.button('Opposite', () -> if (editor.current != null) changeValue(-editor.current.value))
    ];
    for (button in valueButtons)
    {
      button.customStyle.fontSize = 12;
      valueRow.addComponent(button);
    }
    EditorUI.shareWidth(valueButtons, innerWidth);
    fields.addComponent(valueRow);
    relativeCheck = EditorUI.check('Add to the current value', false, value -> if (!syncing) editor.change(event -> setRelative(event, value)));
    fields.addComponent(relativeCheck);

    beatStepper = EditorUI.stepper(0, 0, 100000, 0.25, 3);
    beatStepper.onChange = _ -> if (!syncing) changeBeat(EditorUI.stepperValue(beatStepper, editor.current?.beat ?? 0));
    fields.addComponent(EditorUI.labeled('Beat', beatStepper, LABEL_WIDTH));
    lengthStepper = EditorUI.stepper(1, 0, 1000, 0.25, 3);
    lengthStepper.onChange = _ -> if (!syncing) changeLength(EditorUI.stepperValue(lengthStepper, editor.current?.duration ?? 0));
    fields.addComponent(EditorUI.labeled('Length', lengthStepper, LABEL_WIDTH));

    fields.addComponent(EditorUI.label('Who'));
    final targetRow:HBox = EditorUI.row();
    final targets:Array<Button> = [];
    for (target in ModchartData.TARGETS)
    {
      final button:Button = EditorUI.toggle(targetName(target), () -> editor.change(event -> event.target = target));
      targetButtons.set(target, button);
      targets.push(button);
      targetRow.addComponent(button);
    }
    EditorUI.shareWidth(targets, innerWidth);
    fields.addComponent(targetRow);

    fields.addComponent(EditorUI.label('Lane'));
    final laneRow:HBox = EditorUI.row();
    for (index in 0...LANE_LABELS.length)
    {
      final lane:Int = index - 1;
      final button:Button = EditorUI.toggle('', () -> editor.change(event -> event.lane = lane));
      button.icon = laneIconPath(lane);
      button.tooltip = LANE_LABELS[index];
      button.height = 40;
      laneButtons.push(button);
      laneRow.addComponent(button);
    }
    EditorUI.shareWidth(laneButtons, innerWidth);
    fields.addComponent(laneRow);

    fields.addComponent(EditorUI.label('Movement'));
    easePicker = new ModchartEasePicker(innerWidth);
    easePicker.onPick = name -> if (!syncing) editor.change(event -> event.ease = name);
    fields.addComponent(easePicker);

    final actionRow:HBox = EditorUI.row();
    final actions:Array<Button> = [
      EditorUI.button('Go To', editor.goToCurrent),
      EditorUI.button('Double', editor.duplicate),
      EditorUI.button('Delete', editor.deleteSelected)
    ];
    for (button in actions) actionRow.addComponent(button);
    EditorUI.shareWidth(actions, innerWidth);
    fields.addComponent(actionRow);

    final listPage:VBox = new VBox();
    listPage.customStyle.padding = 8;
    listTitle = EditorUI.label('');
    listTitle.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    listPage.addComponent(listTitle);
    eventList = new ListView();
    eventList.percentWidth = 100;
    eventList.percentHeight = 100;
    if (funkin.ui.haxeui.HaxeUITouch.enabled) eventList.scrollMode = haxe.ui.constants.ScrollMode.INERTIAL;
    eventList.onChange = _ ->
    {
      if (syncing) return;
      final event:Null<ModchartEventData> = listed[eventList.selectedIndex];
      if (event == null || event == editor.current) return;
      haxe.ui.Toolkit.callLater(() ->
      {
        editor.select(event);
        editor.goToCurrent();
      });
    };
    listPage.addComponent(eventList);

    dock = new EditorDock([
      {title: 'Event', icon: 'keys', content: built.scroll},
      {title: 'All Events', icon: 'list', content: listPage}
    ], width);
    refresh();
  }

  static function setRelative(event:ModchartEventData, value:Bool):Void
  {
    if (value) event.relative = true;
    else
      Reflect.deleteField(event, 'relative');
  }

  function changeModifier(modifier:String):Void
  {
    if (editor.current == null || editor.current.modifier == modifier) return;
    editor.change(event ->
    {
      event.modifier = modifier;
      event.value = ModchartData.getSuggestedValue(modifier);
    });
  }

  function changeValue(value:Float):Void
  {
    if (editor.current == null || Math.abs(editor.current.value - value) < 0.0005) return;
    editor.change(event -> event.value = value);
  }

  function changeBeat(value:Float):Void
  {
    if (editor.current == null) return;
    final moved:Float = value - editor.current.beat;
    if (Math.abs(moved) < 0.0005) return;
    editor.change(event -> event.beat = Math.max(0, event.beat + moved));
  }

  function changeLength(value:Float):Void
  {
    if (editor.current == null || Math.abs(editor.current.duration - value) < 0.0005) return;
    editor.change(event -> event.duration = value);
  }

  /**
   * The values that the slider covers: from the opposite of twice the suggested change to twice of it.
   */
  static function sliderRange(modifier:String):{low:Float, high:Float}
  {
    final base:Float = ModchartData.getDefaultValue(modifier);
    final reach:Float = Math.max(1, Math.abs(ModchartData.getSuggestedValue(modifier) - base) * 2);
    return switch (modifier)
    {
      case 'alpha' | 'receptorAlpha' | 'noteAlpha' | 'stealth' | 'hidden' | 'sudden': {low: 0, high: 1};
      case 'scale' | 'noteScale' | 'speed' | 'drunkSpeed' | 'tipsySpeed': {low: 0, high: 3};
      default: {low: base - reach, high: base + reach};
    }
  }

  function slideValue():Void
  {
    final event:Null<ModchartEventData> = editor.current;
    if (event == null) return;
    final range = sliderRange(event.modifier);
    final raw:Float = range.low + (range.high - range.low) * valueSlider.pos / 100;
    final step:Float = (range.high - range.low) / 200;
    var value:Float = Math.round(raw / step) * step;
    final base:Float = ModchartData.getDefaultValue(event.modifier);
    if (Math.abs(value - base) < step * 2) value = base;
    value = Math.round(value * 1000) / 1000;
    if (value == event.value) return;
    for (selected in editor.selection)
      if (selected.modifier == event.modifier) selected.value = value;
    editor.refreshLive();
    showValue(event);
  }

  function showValue(event:ModchartEventData):Void
  {
    final wasSyncing:Bool = syncing;
    syncing = true;
    if (valueStepper.pos != event.value) valueStepper.pos = event.value;
    if (!sliding)
    {
      final range = sliderRange(event.modifier);
      valueSlider.pos = Math.max(0, Math.min(100, (event.value - range.low) / (range.high - range.low) * 100));
    }
    syncing = wasSyncing;
  }

  /**
   * Shows what is selected again.
   */
  public function refresh():Void
  {
    final event:Null<ModchartEventData> = editor.current;
    syncing = true;
    fields.hidden = event == null;
    if (event == null)
    {
      title.text = 'Nothing selected';
      hint.text = 'Tap an event in the timeline to change it, or add one from the effects at the left.';
    }
    else
    {
      final count:Int = editor.selection.length;
      title.text = count > 1 ? '$count events' : event.modifier;
      hint.text = count > 1 ? 'What you change here goes to all of them.' : ModchartData.getModifierDescription(event.modifier);
      EditorUI.select(modifierDropDown, event.modifier);
      final reach:Float = Math.abs(ModchartData.getSuggestedValue(event.modifier) - ModchartData.getDefaultValue(event.modifier));
      valueStepper.step = reach >= 50 ? 10 : (reach >= 5 ? 1 : 0.1);
      showValue(event);
      relativeCheck.selected = event.relative == true;
      if (beatStepper.pos != event.beat) beatStepper.pos = event.beat;
      if (lengthStepper.pos != event.duration) lengthStepper.pos = event.duration;
      for (target => button in targetButtons) EditorUI.setOn(button, target == event.target);
      for (index => button in laneButtons) EditorUI.setOn(button, index - 1 == event.lane);
      easePicker.showEase(event.ease);
    }
    syncing = false;
  }

  public function update():Void
  {
    if (dock.current != 1 || dock.hidden) return;
    if (shownVersion != editor.version)
    {
      shownVersion = editor.version;
      fillList();
    }
    final index:Int = editor.current == null ? -1 : listed.indexOf(editor.current);
    if (eventList.selectedIndex == index) return;
    syncing = true;
    eventList.selectedIndex = index;
    syncing = false;
  }

  function fillList():Void
  {
    syncing = true;
    listed.resize(0);
    eventList.dataSource.allowCallbacks = false;
    eventList.dataSource.clear();
    for (event in editor.data.events)
    {
      listed.push(event);
      final lane:String = event.lane < 0 ? '' : ' ${LANE_LABELS[event.lane + 1].toLowerCase()}';
      final color:Int = (ModchartTimelineView.targetColor(event.target) : Int) & 0xFFFFFF;
      eventList.dataSource.add({
        text: '${StringTools.rpad(EditorUI.formatNumber(event.beat, 2), ' ', 7)}${event.modifier} ${event.relative == true ? '+' : ''}${EditorUI.formatNumber(event.value, 2)}$lane',
        color: '#' + StringTools.hex(color, 6)
      });
    }
    eventList.dataSource.allowCallbacks = true;
    listTitle.text = listed.length == 1 ? '1 event' : '${listed.length} events, by beat';
    syncing = false;
  }
}
#end
