package funkin.ui.debug.script;

#if FEATURE_HAXEUI
import funkin.ui.debug.script.ScriptChecker.ScriptProblem;
import funkin.ui.haxeui.HaxeUITouch;
import funkin.ui.haxeui.components.editors.code.CodeArea;
import haxe.ui.components.Button;
import haxe.ui.components.TextArea;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ListView;
import haxe.ui.containers.VBox;

typedef SearchHit =
{
  var id:String;
  var name:String;
  var line:Int;
  var text:String;
}

enum abstract OutputPage(Int) to Int
{
  var PROBLEMS = 0;
  var CONSOLE = 1;
  var SEARCH = 2;
}

class ScriptOutputPanel extends VBox
{
  static inline final HEADER:Float = 32;

  static inline final MAX_LINES:Int = 400;

  static final TITLES:Array<String> = ['Problems', 'Console', 'Found in Files'];

  public var page(default, null):OutputPage = PROBLEMS;

  final editor:ScriptEditorState;

  final buttons:Array<Button> = [];

  final problemList:ListView = new ListView();

  final console:TextArea = new TextArea();

  final searchList:ListView = new ListView();

  final lines:Array<String> = [];

  var problems:Array<ScriptProblem> = [];

  var hits:Array<SearchHit> = [];

  var consoleChanged:Bool = false;

  public function new(editor:ScriptEditorState)
  {
    super();
    this.editor = editor;
    styleNames = 'dock';
    final header:HBox = new HBox();
    header.styleNames = 'dockHeader';
    header.percentWidth = 100;
    header.height = HEADER;
    for (index => title in TITLES)
    {
      final button:Button = new Button();
      button.allowFocus = false;
      button.styleNames = 'dockTab';
      button.percentHeight = 100;
      button.width = 130;
      button.text = title;
      button.onClick = _ -> open(cast index);
      buttons.push(button);
      header.addComponent(button);
    }
    header.addComponent(EditorUI.spacer());
    final clear:Button = new Button();
    clear.allowFocus = false;
    clear.styleNames = 'dockTab';
    clear.percentHeight = 100;
    clear.width = 70;
    clear.text = 'Clear';
    clear.onClick = _ -> clearPage();
    header.addComponent(clear);
    final hide:Button = new Button();
    hide.allowFocus = false;
    hide.styleNames = 'dockTab';
    hide.percentHeight = 100;
    hide.width = 40;
    hide.icon = EditorToolbar.picture('down');
    hide.onClick = _ -> editor.showOutput(false);
    header.addComponent(hide);
    addComponent(header);

    for (list in [problemList, searchList])
    {
      list.percentWidth = 100;
      list.percentHeight = 100;
      if (HaxeUITouch.enabled) list.scrollMode = haxe.ui.constants.ScrollMode.INERTIAL;
      addComponent(list);
    }
    searchList.virtual = true;
    problemList.onChange = _ ->
    {
      final problem:Null<ScriptProblem> = problems[problemList.selectedIndex];
      if (problem == null) return;
      haxe.ui.Toolkit.callLater(() ->
      {
        problemList.selectedIndex = -1;
        editor.goToLine(problem.line);
      });
    };
    searchList.onChange = _ ->
    {
      final hit:Null<SearchHit> = hits[searchList.selectedIndex];
      if (hit == null) return;
      haxe.ui.Toolkit.callLater(() ->
      {
        if (editor.openFile(hit.id)) editor.goToLine(hit.line);
      });
    };
    console.percentWidth = 100;
    console.percentHeight = 100;
    console.customStyle.fontName = CodeArea.FONT;
    console.customStyle.fontSize = 13;
    console.customStyle.borderSize = 0;
    console.customStyle.backgroundColor = 0x181B22;
    console.customStyle.color = 0xC9D1E0;
    addComponent(console);
    showPage();
  }

  public function open(value:OutputPage):Void
  {
    page = value;
    showPage();
    editor.showOutput(true);
  }

  function showPage():Void
  {
    problemList.hidden = page != PROBLEMS;
    console.hidden = page != CONSOLE;
    searchList.hidden = page != SEARCH;
    for (index => button in buttons)
    {
      if (index == page) button.addClass('dockTabOpen');
      else
        button.removeClass('dockTabOpen');
    }
    if (page == CONSOLE) consoleChanged = true;
  }

  public function setProblems(value:Array<ScriptProblem>):Void
  {
    problems = value;
    problemList.dataSource.clear();
    for (problem in value)
      problemList.dataSource.add({text: (problem.line > 0 ? 'Line ${problem.line}: ' : '') + (problem.warning ? '' : 'ERROR: ') + problem.message});
    final title:String = value.length == 0 ? TITLES[0] : '${TITLES[0]} (${value.length})';
    if (buttons[0].text != title) buttons[0].text = title;
  }

  public function log(text:String):Void
  {
    for (line in text.split('\n')) lines.push(line);
    while (lines.length > MAX_LINES) lines.shift();
    consoleChanged = true;
  }

  public function setHits(value:Array<SearchHit>, finished:Bool):Void
  {
    final before:Int = searchList.dataSource.size;
    if (value.length < before || hits != value) searchList.dataSource.clear();
    hits = value;
    for (i in searchList.dataSource.size...value.length)
      searchList.dataSource.add({text: '${value[i].name}:${value[i].line}   ${value[i].text}'});
    buttons[2].text = finished ? '${TITLES[2]} (${value.length})' : 'Searching...';
  }

  function clearPage():Void
  {
    switch (page)
    {
      case CONSOLE:
        lines.resize(0);
        consoleChanged = true;
      case SEARCH:
        setHits([], true);
        buttons[2].text = TITLES[2];
      default:
    }
  }

  public function tick():Void
  {
    if (!consoleChanged || page != CONSOLE || hidden) return;
    consoleChanged = false;
    if (console.hasTextInput()) console.getTextInput().literalText = true;
    console.text = lines.join('\n');
    console.scrollToBottom();
  }
}
#end
