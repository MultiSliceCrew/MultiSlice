package funkin.ui.debug.menu;

#if FEATURE_HAXEUI
import funkin.data.menu.MenuData;
import funkin.ui.debug.menu.MenuParts.MenuPart;
import haxe.ui.components.Button;
import haxe.ui.components.Label;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ListView;
import haxe.ui.containers.VBox;

class MenuPartsPanel
{
  public final dock:EditorDock;

  final editor:MenuEditorState;
  final menuButtons:Map<String, Button> = [];
  final list:ListView;
  final itemRow:HBox;
  final itemButtons:Array<Button> = [];
  final fileLabel:Label;
  var parts:Array<MenuPart> = [];
  var shownNames:String = '';
  var syncing:Bool = false;
  var shownVersion:Int = -1;
  var shownPart:String = '';

  public function new(editor:MenuEditorState, width:Float)
  {
    this.editor = editor;
    final inner:Float = width - 18;
    final page:VBox = new VBox();
    page.customStyle.padding = 8;
    page.customStyle.verticalSpacing = 6;
    for (id in MenuData.MENUS)
    {
      final button:Button = EditorUI.toggle(MenuData.MENU_NAMES.get(id) ?? id, () -> editor.openMenu(id));
      button.width = inner;
      menuButtons.set(id, button);
      page.addComponent(button);
    }
    page.addComponent(EditorUI.title('Parts'));

    list = new ListView();
    list.percentWidth = 100;
    list.percentHeight = 100;
    if (funkin.ui.haxeui.HaxeUITouch.enabled) list.scrollMode = haxe.ui.constants.ScrollMode.INERTIAL;
    list.onChange = _ ->
    {
      if (syncing) return;
      final part:Null<MenuPart> = parts[list.selectedIndex];
      if (part != null && part.id != editor.part) haxe.ui.Toolkit.callLater(() -> editor.choosePart(part.id));
    };
    page.addComponent(list);

    itemRow = EditorUI.row();
    for (entry in [
      {icon: 'plus', tooltip: 'Add a button', action: editor.addItem},
      {icon: 'duplicate', tooltip: 'Double the button (Ctrl+D)', action: editor.duplicateItem},
      {icon: 'up', tooltip: 'Move it up', action: () -> editor.moveItem(-1)},
      {icon: 'down', tooltip: 'Move it down', action: () -> editor.moveItem(1)},
      {icon: 'trash', tooltip: 'Delete it (Delete)', action: editor.deleteItem}
    ])
    {
      final button:Button = EditorUI.button('', entry.action);
      button.icon = EditorToolbar.picture(entry.icon);
      button.tooltip = entry.tooltip;
      button.height = 34;
      itemButtons.push(button);
      itemRow.addComponent(button);
    }
    EditorUI.shareWidth(itemButtons, inner);
    page.addComponent(itemRow);

    fileLabel = EditorUI.wrapLabel('');
    fileLabel.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    page.addComponent(fileLabel);
    dock = new EditorDock([{title: 'Menu', icon: 'list', content: page}], width);
  }

  public function refresh():Void
  {
    if (shownVersion == editor.version && shownPart == editor.part) return;
    shownVersion = editor.version;
    shownPart = editor.part;
    syncing = true;
    for (id => button in menuButtons)
    {
      EditorUI.setOn(button, id == editor.menu);
      final name:String = MenuData.MENU_NAMES.get(id) ?? id;
      final text:String = editor.isUnsaved(id) ? '$name *' : name;
      if (button.text != text) button.text = text;
    }
    parts = MenuParts.of(editor.menu, editor.data);
    final names:String = [for (part in parts) part.name].join('|');
    if (names != shownNames)
    {
      shownNames = names;
      list.dataSource.clear();
      for (part in parts) list.dataSource.add({text: part.name});
    }
    final index:Int = parts.findIndex(part -> part.id == editor.part);
    if (list.selectedIndex != index) list.selectedIndex = index;
    itemRow.hidden = editor.menu != 'main-menu';
    final chosen:Bool = MenuParts.itemIndex(editor.part) >= 0;
    for (index => button in itemButtons) if (index > 0) button.disabled = !chosen;
    fileLabel.text = editor.describeFile();
    syncing = false;
  }
}
#end
