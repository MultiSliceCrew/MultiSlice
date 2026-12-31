package funkin.ui.debug.menu;

#if FEATURE_HAXEUI
import funkin.data.menu.MenuData;
import funkin.ui.debug.menu.MenuParts.MenuField;
import funkin.ui.debug.menu.MenuParts.MenuPart;
import haxe.ui.components.Button;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.components.TextField;
import haxe.ui.containers.HBox;
import haxe.ui.containers.VBox;
import haxe.ui.core.Component;

private typedef ShownField =
{
  field:MenuField,
  component:Component,
  show:Dynamic->Void
}

class MenuInspector
{
  static inline final LABEL_WIDTH:Float = 84;

  public final dock:EditorDock;

  final editor:MenuEditorState;
  final inner:Float;
  final title:Label;
  final hint:Label;
  final fields:VBox;
  final shown:Array<ShownField> = [];
  var shownPart:String = '';
  var shownVersion:Int = -1;
  var shownBeat:Int = -1;
  var shownSteps:String = '';
  var syncing:Bool = false;

  public function new(editor:MenuEditorState, width:Float)
  {
    this.editor = editor;
    inner = width - 32;
    final built = EditorUI.panel(100, 100);
    title = EditorUI.title('');
    built.content.addComponent(title);
    hint = EditorUI.wrapLabel('');
    hint.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    built.content.addComponent(hint);
    fields = new VBox();
    fields.percentWidth = 100;
    fields.customStyle.verticalSpacing = 6;
    fields.customStyle.marginTop = 4;
    built.content.addComponent(fields);
    dock = new EditorDock([{title: 'Values', icon: 'keys', content: built.scroll}], width);
  }

  public function refresh():Void
  {
    final key:String = '${editor.menu}/${editor.part}';
    if (key == shownPart && shownVersion == editor.version && shownBeat == editor.introBeat) return;
    final part:Null<MenuPart> = editor.currentPart();
    shownVersion = editor.version;
    shownBeat = editor.introBeat;
    syncing = true;
    if (key != shownPart)
    {
      shownPart = key;
      shownSteps = '';
      fields.removeAllComponents();
      shown.resize(0);
      if (part != null)
      {
        title.text = part.name;
        hint.text = part.hint;
        for (field in part.fields) build(part, field);
        if (part.id == 'screen' || part.id == 'layout') fields.addComponent(EditorUI.button('Back to the Original', () -> editor.resetPart()));
      }
      EditorUI.releaseKeys(fields);
    }
    if (part == null)
    {
      syncing = false;
      return;
    }
    if (part.id == 'intro') showSteps();
    final target:Dynamic = editor.target();
    for (entry in shown)
    {
      entry.show(target);
      final needs:Null<String> = entry.field.needs;
      final off:Bool = needs != null && !MenuData.bool(target, needs, true);
      if (entry.component.disabled != off) entry.component.disabled = off;
    }
    syncing = false;
  }

  function set(field:MenuField, value:Dynamic):Void
  {
    if (!syncing) editor.changePart(field.id, target -> Reflect.setField(target, field.id, value));
  }

  function addField(field:MenuField, component:Component, show:Dynamic->Void, ?row:Component):Void
  {
    if (field.hint != null) component.tooltip = field.hint;
    fields.addComponent(row ?? EditorUI.labeled(field.name, component, LABEL_WIDTH));
    shown.push({field: field, component: component, show: show});
  }

  function build(part:MenuPart, field:MenuField):Void
  {
    switch (field.kind)
    {
      case CHECK:
        final input:CheckBox = EditorUI.check(field.name, false, value -> set(field, value));
        addField(field, input, target -> input.selected = MenuData.bool(target, field.id, field.fallback), input);
      case NUMBER:
        final input:NumberStepper = EditorUI.stepper(field.fallback, field.min ?? -10000, field.max ?? 10000, field.step ?? 1, field.precision ?? 2);
        input.onChange = _ -> set(field, EditorUI.stepperValue(input, field.fallback));
        addField(field, input, target -> input.pos = MenuData.float(target, field.id, field.fallback));
      case COLOR:
        final box:HBox = EditorUI.colorField('', field.fallback, text -> set(field, text));
        final input:TextField = box.findComponent(TextField);
        addField(field, box, target ->
        {
          final value:String = MenuData.string(target, field.id, field.fallback);
          if (input.text != value) input.text = value;
        });
      case FRAMES:
        final input:TextField = EditorUI.textField('', '0-14');
        input.onChange = _ -> set(field, MenuParts.parseFrames(input.text ?? ''));
        addField(field, input, target ->
        {
          final frames:Array<Int> = MenuData.ints(target, field.id, field.fallback);
          if (MenuParts.parseFrames(input.text ?? '').join(',') != frames.join(',')) input.text = MenuParts.writeFrames(frames);
        });
      case ACTION:
        final input:DropDown = new DropDown();
        input.percentWidth = 100;
        for (action in MenuData.MAIN_MENU_ACTIONS) input.dataSource.add({id: action, text: MenuParts.actionName(action)});
        funkin.ui.haxeui.HaxeUITouch.applyTouchSize(input);
        input.onChange = _ -> set(field, EditorUI.selectedId(input, 'none'));
        addField(field, input, target -> EditorUI.select(input, MenuData.string(target, field.id, 'none')));
      case TEXT:
        addField(field, makeText(field), _ -> {});
        final input:TextField = cast shown[shown.length - 1].component;
        shown[shown.length - 1].show = target -> showText(input, target, field);
      case IMAGE | ATLAS | MUSIC | ANIMATION:
        final row:HBox = EditorUI.row();
        final input:TextField = makeText(field);
        row.addComponent(input);
        final search:Button = EditorUI.button('...', () -> editor.search(field));
        search.tooltip = field.kind == ANIMATION ? 'The animations of the picture' : 'Search in the files of the game and the mods';
        row.addComponent(search);
        addField(field, row, target -> showText(input, target, field));
    }
  }

  function makeText(field:MenuField):TextField
  {
    final input:TextField = EditorUI.textField('', Std.string(field.fallback));
    input.onChange = _ -> set(field, input.text ?? '');
    return input;
  }

  function showText(input:TextField, target:Dynamic, field:MenuField):Void
  {
    final value:String = MenuData.string(target, field.id, field.fallback);
    if (field.id == 'description') input.placeholder = funkin.ui.mainmenu.MainMenuState.DEFAULT_DESCRIPTIONS.get(MenuData.string(target, 'id', '')) ?? '';
    if (input.text != value) input.text = value;
  }

  function showSteps():Void
  {
    final steps:Array<Dynamic> = editor.stepsAt(editor.introBeat);
    final key:String = '${editor.introBeat}|${steps.length}|${[for (step in steps) MenuData.string(step, 'action', '')].join(',')}';
    if (key == shownSteps) return;
    shownSteps = key;
    fields.removeAllComponents();
    fields.addComponent(EditorUI.label(steps.length == 0 ? 'Nothing happens on beat ${editor.introBeat}.' : 'On beat ${editor.introBeat}:'));
    for (step in steps) buildStep(step);
    final adding:HBox = EditorUI.row();
    final buttons:Array<Button> = [
      EditorUI.button('Add Text', () -> editor.addStep('add')),
      EditorUI.button('Clear', () -> editor.addStep('clear')),
      EditorUI.button('End', () -> editor.addStep('skip'))
    ];
    for (button in buttons) adding.addComponent(button);
    EditorUI.shareWidth(buttons, inner);
    fields.addComponent(adding);
    fields.addComponent(EditorUI.wrapLabel('Write | to start another line. {random1} and {random2} are the two halves of a random text.'));
    EditorUI.releaseKeys(fields);
  }

  function buildStep(step:Dynamic):Void
  {
    final row:HBox = EditorUI.row();
    final action:DropDown = new DropDown();
    action.percentWidth = 100;
    for (id in MenuData.INTRO_ACTIONS) action.dataSource.add({id: id, text: MenuParts.introName(id)});
    EditorUI.select(action, MenuData.string(step, 'action', 'add'));
    funkin.ui.haxeui.HaxeUITouch.applyTouchSize(action);
    action.onChange = _ -> if (!syncing) editor.change('', () -> step.action = EditorUI.selectedId(action, 'add'));
    row.addComponent(action);
    final remove:Button = EditorUI.button('', () -> editor.removeStep(step));
    remove.icon = EditorToolbar.picture('trash');
    remove.tooltip = 'Delete this step';
    row.addComponent(remove);
    fields.addComponent(row);
    final kind:String = MenuData.string(step, 'action', 'add');
    if (kind != 'add' && kind != 'create') return;
    final text:TextField = EditorUI.textField(MenuData.strings(step, 'text').join('|'), 'line 1|line 2');
    text.onChange = _ -> if (!syncing) editor.change('step', () -> step.text = [for (line in (text.text ?? '').split('|')) if (line.trim().length > 0) line.trim()]);
    fields.addComponent(text);
  }

  public function reset():Void
  {
    shownPart = '';
    shownSteps = '';
  }
}
#end
