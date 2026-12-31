package funkin.ui.debug.cutscene;

#if FEATURE_HAXEUI
import funkin.play.cutscene.custom.CutsceneData;
import funkin.play.cutscene.custom.CutsceneData.CutsceneEventData;
import funkin.ui.debug.cutscene.CutsceneEvents.CutsceneTypeView;
import funkin.ui.debug.modchart.ModchartEasePicker;
import haxe.ui.components.Button;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.components.TextField;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ListView;
import haxe.ui.containers.VBox;

private typedef InspectorRow =
{
  row:HBox,
  label:Label
}

class CutsceneInspector
{
  static inline final LABEL_WIDTH:Float = 74;

  static inline final NOBODY:String = 'A point';

  public final dock:EditorDock;

  final editor:CutsceneEditorState;
  final title:Label;
  final hint:Label;
  final fields:VBox;
  final typeDropDown:DropDown;
  final timeStepper:NumberStepper;
  final targetDropDown:DropDown;
  final classField:TextField;
  final animDropDown:DropDown;
  final functionField:TextField;
  final textField:TextField;
  final pathField:TextField;
  final xStepper:NumberStepper;
  final yStepper:NumberStepper;
  final valueStepper:NumberStepper;
  final colorBox:HBox;
  final colorField:TextField;
  final durationStepper:NumberStepper;
  final flagCheck:CheckBox;
  final easeTitle:Label;
  final easePicker:ModchartEasePicker;
  final rows:Map<String, InspectorRow> = [];
  final list:ListView;
  final listTitle:Label;
  var syncing:Bool = false;
  var shownVersion:Int = -1;
  var shownEvent:Null<CutsceneEventData> = null;
  var shownCount:Int = -1;
  var targetNames:Array<String> = [];
  var animNames:Array<String> = [];

  public function new(editor:CutsceneEditorState, width:Float)
  {
    this.editor = editor;
    final inner:Float = width - 32;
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

    typeDropDown = new DropDown();
    typeDropDown.percentWidth = 100;
    for (group in CutsceneEvents.GROUPS)
      for (type in group.types)
        typeDropDown.dataSource.add({id: type, text: CutsceneEvents.view(type).name});
    funkin.ui.haxeui.HaxeUITouch.applyTouchSize(typeDropDown);
    typeDropDown.onChange = _ -> if (!syncing) editor.changeType(EditorUI.selectedId(typeDropDown, 'camera_focus'));
    addRow('type', 'Event', typeDropDown);

    timeStepper = EditorUI.stepper(0, 0, 3600, 0.1, 3);
    timeStepper.onChange = _ -> if (!syncing) editor.changeTime(EditorUI.stepperValue(timeStepper, 0));
    addRow('time', 'Starts at', timeStepper);
    durationStepper = numberField('duration', 0, 600, 0.1, 3);

    targetDropDown = EditorUI.dropDown([], true);
    targetDropDown.onChange = _ -> if (!syncing) set('target', targetNames[targetDropDown.selectedIndex] ?? '');
    addRow('target', 'Who', targetDropDown);
    classField = textInput('target', 'MyModule');
    addRow('class', 'Class', classField);

    animDropDown = EditorUI.dropDown([], true);
    animDropDown.onChange = _ -> if (!syncing && animNames[animDropDown.selectedIndex] != null) set('anim', animNames[animDropDown.selectedIndex]);
    addRow('anim', 'Animation', animDropDown);
    functionField = textInput('anim', 'onCutscene');
    addRow('function', 'Function', functionField);

    textField = textInput('text', 'What it says');
    addRow('text', 'Text', textField);
    pathField = textInput('path', '');
    addRow('path', 'File', pathField);
    final browse:Button = EditorUI.button('...', editor.choosePath);
    browse.tooltip = 'Search in the files of the game and the mods';
    rows.get('path')?.row.addComponent(browse);

    xStepper = numberField('x', -100000, 100000, 10, 1);
    yStepper = numberField('y', -100000, 100000, 10, 1);
    valueStepper = numberField('value', -100000, 100000, 0.05, 3);

    colorBox = EditorUI.colorField('#000000', '#000000', text -> if (!syncing) set('color', text));
    colorField = colorBox.findComponent(TextField);
    addRow('color', 'Color', colorBox);

    flagCheck = EditorUI.check('', false, value -> if (!syncing) set('flag', value));
    fields.addComponent(flagCheck);

    easeTitle = EditorUI.label('Movement');
    fields.addComponent(easeTitle);
    easePicker = new ModchartEasePicker(inner);
    easePicker.onPick = name -> if (!syncing) set('ease', name);
    fields.addComponent(easePicker);

    final actionRow:HBox = EditorUI.row();
    final actions:Array<Button> = [
      EditorUI.button('Go To', editor.goToCurrent),
      EditorUI.button('Double', editor.duplicate),
      EditorUI.button('Delete', editor.deleteSelected)
    ];
    for (button in actions) actionRow.addComponent(button);
    EditorUI.shareWidth(actions, inner);
    fields.addComponent(actionRow);

    final page:VBox = new VBox();
    page.customStyle.padding = 8;
    listTitle = EditorUI.label('');
    listTitle.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    page.addComponent(listTitle);
    list = new ListView();
    list.percentWidth = 100;
    list.percentHeight = 100;
    if (funkin.ui.haxeui.HaxeUITouch.enabled) list.scrollMode = haxe.ui.constants.ScrollMode.INERTIAL;
    list.onChange = _ ->
    {
      if (syncing) return;
      final event:Null<CutsceneEventData> = editor.data.events[list.selectedIndex];
      if (event == null || event == editor.current) return;
      haxe.ui.Toolkit.callLater(() ->
      {
        editor.select(event);
        editor.goToCurrent();
      });
    };
    page.addComponent(list);

    dock = new EditorDock([
      {title: 'Event', icon: 'keys', content: built.scroll},
      {title: 'All Events', icon: 'list', content: page}
    ], width);
  }

  function addRow(id:String, text:String, component:haxe.ui.core.Component):Void
  {
    final row:HBox = EditorUI.labeled(text, component, LABEL_WIDTH);
    rows.set(id, {row: row, label: cast row.getComponentAt(0)});
    fields.addComponent(row);
  }

  function textInput(field:String, placeholder:String):TextField
  {
    final input:TextField = EditorUI.textField('', placeholder);
    input.onChange = _ -> if (!syncing) set(field, input.text ?? '');
    return input;
  }

  function numberField(field:String, min:Float, max:Float, step:Float, precision:Int):NumberStepper
  {
    final input:NumberStepper = EditorUI.stepper(0, min, max, step, precision);
    input.onChange = _ -> if (!syncing) set(field, EditorUI.stepperValue(input, 0));
    addRow(field, field, input);
    return input;
  }

  function set(field:String, value:Dynamic):Void
  {
    editor.changeField(field, value);
  }

  public function refresh():Void
  {
    if (shownVersion == editor.version && shownEvent == editor.current && shownCount == editor.selection.length) return;
    final listChanged:Bool = shownVersion != editor.version;
    shownVersion = editor.version;
    shownEvent = editor.current;
    shownCount = editor.selection.length;
    syncing = true;
    if (listChanged) fillList();
    final index:Int = editor.current == null ? -1 : editor.data.events.indexOf(editor.current);
    if (list.selectedIndex != index) list.selectedIndex = index;
    showEvent(editor.current);
    syncing = false;
  }

  function fillList():Void
  {
    list.dataSource.clear();
    for (event in editor.data.events)
      list.dataSource.add({text: '${EditorUI.formatNumber(event.time, 2)}s  ${CutsceneEvents.title(event)}'});
    listTitle.text = '${editor.data.events.length} events in ${EditorUI.formatNumber(editor.data.length, 2)} seconds';
  }

  function show(id:String, visible:Bool, ?text:String):Void
  {
    final entry:Null<InspectorRow> = rows.get(id);
    if (entry == null) return;
    if (entry.row.hidden == visible) entry.row.hidden = !visible;
    if (text != null && entry.label.text != text) entry.label.text = text;
  }

  function showEvent(event:Null<CutsceneEventData>):Void
  {
    fields.hidden = event == null;
    if (event == null)
    {
      title.text = 'Nothing selected';
      hint.text = 'Choose what to add at the left, or click an event of the timeline to change it.';
      return;
    }
    final type:String = event.type;
    final view:CutsceneTypeView = CutsceneEvents.view(type);
    final isScript:Bool = type == 'script';
    title.text = editor.selection.length > 1 ? '${editor.selection.length} events' : view.name;
    hint.text = view.hint;
    EditorUI.select(typeDropDown, type);
    timeStepper.pos = event.time;

    show('target', editor.uses(event, 'target') && !isScript, CutsceneEvents.label(type, 'target'));
    show('class', isScript);
    show('anim', type == 'play_anim', CutsceneEvents.label(type, 'anim'));
    show('function', isScript);
    for (field in ['text', 'path', 'x', 'y', 'value', 'color', 'duration']) show(field, editor.uses(event, field), CutsceneEvents.label(type, field));

    if (isScript)
    {
      classField.text = event.target ?? '';
      functionField.text = event.anim ?? '';
    }
    else if (editor.uses(event, 'target')) fillTargets(event);
    if (type == 'play_anim') fillAnimations(event);
    textField.text = event.text ?? '';
    pathField.text = event.path ?? '';
    xStepper.pos = event.x ?? 0;
    yStepper.pos = event.y ?? 0;
    valueStepper.min = view.min ?? -100000;
    valueStepper.max = view.max ?? 100000;
    valueStepper.step = view.step ?? 0.1;
    valueStepper.pos = event.value ?? 0;
    durationStepper.pos = event.duration ?? 0;
    if (colorField.text != event.color) colorField.text = event.color ?? '';

    final hasFlag:Bool = editor.uses(event, 'flag');
    flagCheck.hidden = !hasFlag;
    if (hasFlag)
    {
      flagCheck.text = CutsceneEvents.label(type, 'flag');
      flagCheck.selected = event.flag == true;
    }
    final hasEase:Bool = editor.uses(event, 'ease');
    easeTitle.hidden = easePicker.hidden = !hasEase;
    if (hasEase) easePicker.showEase(event.ease ?? 'linear');
  }

  function fillTargets(event:CutsceneEventData):Void
  {
    final wanted:String = event.target ?? '';
    final names:Array<String> = editor.targets();
    if (event.type == 'camera_focus') names.unshift('');
    if (!names.contains(wanted)) names.push(wanted);
    if (names.join('|') != targetNames.join('|'))
    {
      targetNames = names;
      targetDropDown.dataSource.clear();
      for (name in names) targetDropDown.dataSource.add({id: name, text: name == '' ? NOBODY : CutsceneEvents.targetName(name)});
    }
    targetDropDown.selectedIndex = targetNames.indexOf(wanted);
  }

  function fillAnimations(event:CutsceneEventData):Void
  {
    final wanted:String = event.anim ?? '';
    final names:Array<String> = editor.animationsOf(event.target ?? '');
    if (wanted.length > 0 && !names.contains(wanted)) names.unshift(wanted);
    if (names.join('|') != animNames.join('|'))
    {
      animNames = names;
      animDropDown.dataSource.clear();
      for (name in names) animDropDown.dataSource.add({id: name, text: name});
    }
    animDropDown.selectedIndex = animNames.indexOf(wanted);
  }

  public function openEvent():Void
  {
    dock.open(0);
  }
}
#end
