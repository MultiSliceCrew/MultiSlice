package funkin.ui.debug.script;

#if FEATURE_HAXEUI
import funkin.ui.debug.script.ScriptOutline.OutlineEntry;
import funkin.ui.debug.script.ScriptTemplates.ScriptLanguage;
import funkin.ui.haxeui.HaxeUITouch;
import haxe.ui.components.Button;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.TextField;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ListView;
import haxe.ui.containers.VBox;

typedef ReferenceEntry =
{
  var text:String;
  var insert:String;
  var category:String;
}

class ScriptInfoPanel
{
  static final ALL:String = 'Everything';

  static final CALLBACKS:String = 'Callbacks';

  static final SNIPPETS:String = 'Ready pieces';

  static final CLASSES:String = 'Classes';

  public final dock:EditorDock;

  final editor:ScriptEditorState;

  final outline:ListView;

  final search:TextField;

  final categoryDropDown:DropDown;

  final list:ListView;

  final detail:Label;

  final insertButton:Button;

  var entries:Array<OutlineEntry> = [];

  var outlineText:String = '';

  var reference:Array<ReferenceEntry> = [];

  var shown:Array<ReferenceEntry> = [];

  var shownLanguage:Null<ScriptLanguage> = null;

  var picked:Null<ReferenceEntry> = null;

  var syncing:Bool = false;

  public function new(editor:ScriptEditorState, width:Float)
  {
    this.editor = editor;

    final first:VBox = new VBox();
    first.customStyle.padding = 8;
    outline = makeList();
    outline.onChange = _ ->
    {
      final entry:Null<OutlineEntry> = entries[outline.selectedIndex];
      if (!syncing && entry != null) haxe.ui.Toolkit.callLater(() -> editor.goToLine(entry.line));
    };
    first.addComponent(outline);

    final second:VBox = new VBox();
    second.customStyle.padding = 8;
    second.customStyle.verticalSpacing = 6;
    search = EditorUI.textField('', 'Search functions');
    search.onChange = _ -> refreshReference();
    second.addComponent(search);
    categoryDropDown = EditorUI.dropDown([ALL]);
    categoryDropDown.onChange = _ -> if (!syncing) refreshReference();
    second.addComponent(categoryDropDown);
    list = makeList();
    list.virtual = true;
    list.onChange = _ ->
    {
      final entry:Null<ReferenceEntry> = shown[list.selectedIndex];
      if (!syncing && entry != null) pick(entry);
    };
    second.addComponent(list);
    detail = EditorUI.wrapLabel('');
    detail.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    second.addComponent(detail);
    final row:HBox = EditorUI.row();
    insertButton = EditorUI.button('Insert', () -> if (picked != null) editor.insertCode(picked.insert));
    insertButton.width = width - 16;
    insertButton.disabled = true;
    row.addComponent(insertButton);
    second.addComponent(row);

    dock = new EditorDock([
      {title: 'Outline', icon: 'list', content: first},
      {title: 'Reference', icon: 'search', content: second}
    ], width);
  }

  function makeList():ListView
  {
    final result:ListView = new ListView();
    result.percentWidth = 100;
    result.percentHeight = 100;
    if (HaxeUITouch.enabled) result.scrollMode = haxe.ui.constants.ScrollMode.INERTIAL;
    return result;
  }

  public function refresh(text:String, language:ScriptLanguage):Void
  {
    entries = ScriptOutline.read(text, language);
    final lines:Array<String> = [for (entry in entries) (entry.depth > 0 ? '   ' : '') + (entry.isClass ? '${entry.kind} ${entry.name}' : '${entry.name}(${entry.args})')];
    final joined:String = lines.join('\n');
    if (joined != outlineText || outline.dataSource.size != lines.length)
    {
      outlineText = joined;
      syncing = true;
      outline.dataSource.clear();
      for (line in lines) outline.dataSource.add({text: line});
      outline.selectedIndex = -1;
      syncing = false;
    }
    if (language != shownLanguage) showLanguage(language);
  }

  function showLanguage(language:ScriptLanguage):Void
  {
    shownLanguage = language;
    reference = [];
    final categories:Array<String> = [ALL];
    final add = (category:String, text:String, insert:String) ->
    {
      if (categories.indexOf(category) < 0) categories.push(category);
      reference.push({text: text, insert: insert, category: category});
    };
    for (name in ScriptTemplates.snippetNames(language)) add(SNIPPETS, name, ScriptTemplates.snippet(language, name));
    if (language == HSCRIPT)
      for (callback in ScriptTemplates.HSCRIPT_CALLBACKS)
        add(CALLBACKS, '${callback.name}(event)', '  override function ${callback.name}(event:${callback.event})\n  {\n    super.${callback.name}(event);\n  }\n');
    if (ScriptDocument.usesApi(language)) for (entry in ScriptApi.functions) add(entry.category, ScriptApi.signature(entry), ScriptApi.signature(entry));
    if (language == HSCRIPT || language == MULTISCRIPT || language == LUAJ)
      for (path in ScriptClasses.PATHS) if (path.indexOf('.') > 0) add(CLASSES, path, 'import $path' + (language == HSCRIPT ? ';' : ''));
    syncing = true;
    EditorUI.setItems(categoryDropDown, categories);
    syncing = false;
    refreshReference();
  }

  function refreshReference():Void
  {
    final query:String = StringTools.trim(search.text ?? '').toLowerCase();
    final category:String = EditorUI.selectedId(categoryDropDown, ALL);
    shown = [
      for (entry in reference)
        if ((category == ALL || entry.category == category) && (query.length == 0 || entry.text.toLowerCase().contains(query))) entry
    ];
    syncing = true;
    list.dataSource.clear();
    for (entry in shown) list.dataSource.add({text: entry.text});
    list.selectedIndex = -1;
    syncing = false;
    picked = null;
    insertButton.disabled = true;
    detail.text = '${shown.length} results';
  }

  function pick(entry:ReferenceEntry):Void
  {
    picked = entry;
    insertButton.disabled = false;
    detail.text = entry.category + '\n' + entry.text;
  }

  public function find(name:String):Bool
  {
    dock.open(1);
    syncing = true;
    categoryDropDown.selectedIndex = 0;
    syncing = false;
    search.text = name;
    refreshReference();
    return shown.length > 0;
  }
}
#end
