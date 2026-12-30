package funkin.ui.debug.script;

#if FEATURE_HAXEUI
import funkin.ui.haxeui.HaxeUITouch;
import haxe.ui.components.TextField;
import haxe.ui.containers.ListView;
import haxe.ui.containers.VBox;
import haxe.ui.focus.FocusManager;

typedef PromptItem =
{
  var text:String;
  var action:Void->Void;
}

class ScriptPrompt extends VBox
{
  static inline final MAX_ITEMS:Int = 60;

  final editor:ScriptEditorState;

  final field:TextField;

  final list:ListView;

  var provide:Null<String->Array<PromptItem>> = null;

  var accept:Null<String->Void> = null;

  var items:Array<PromptItem> = [];

  var chosen:Int = -1;

  public function new(editor:ScriptEditorState)
  {
    super();
    this.editor = editor;
    styleNames = 'dock';
    width = 460;
    hidden = true;
    customStyle.padding = 8;
    customStyle.verticalSpacing = 6;
    customStyle.borderColor = 0x4A5468;
    customStyle.borderSize = 1;
    field = EditorUI.textField('', '');
    field.onChange = _ -> fill();
    addComponent(field);
    list = new ListView();
    list.percentWidth = 100;
    list.height = 260;
    if (HaxeUITouch.enabled) list.scrollMode = haxe.ui.constants.ScrollMode.INERTIAL;
    list.onChange = _ ->
    {
      final item:Null<PromptItem> = items[list.selectedIndex];
      if (item == null || list.selectedIndex == chosen) return;
      haxe.ui.Toolkit.callLater(() -> run(item));
    };
    addComponent(list);
  }

  public function open(placeholder:String, ?provide:String->Array<PromptItem>, ?accept:String->Void):Void
  {
    this.provide = provide;
    this.accept = accept;
    field.placeholder = placeholder;
    field.text = '';
    list.hidden = provide == null;
    height = provide == null ? 54 : 320;
    left = Math.max(0, (FlxG.width - width) / 2);
    top = 90;
    hidden = false;
    fill();
    haxe.ui.Toolkit.callLater(() -> FocusManager.instance.focus = field);
  }

  public function close():Void
  {
    if (hidden) return;
    hidden = true;
    FocusManager.instance.focus = null;
    editor.focusCode();
  }

  function run(item:PromptItem):Void
  {
    close();
    item.action();
  }

  function fill():Void
  {
    if (hidden || provide == null) return;
    items = provide(StringTools.trim(field.text ?? '').toLowerCase());
    if (items.length > MAX_ITEMS) items.resize(MAX_ITEMS);
    chosen = -1;
    list.dataSource.clear();
    for (item in items) list.dataSource.add({text: item.text});
    list.selectedIndex = -1;
  }

  public function handleKeys():Bool
  {
    if (hidden) return false;
    if (FlxG.keys.justPressed.ENTER)
    {
      if (provide == null)
      {
        final text:String = field.text ?? '';
        final action = accept;
        close();
        if (action != null) action(text);
      }
      else
      {
        final item:Null<PromptItem> = items[Std.int(Math.max(0, chosen))];
        if (item != null) run(item);
      }
      return true;
    }
    final direction:Int = FlxG.keys.justPressed.DOWN ? 1 : (FlxG.keys.justPressed.UP ? -1 : 0);
    if (direction != 0 && items.length > 0)
    {
      chosen = chosen < 0 ? (direction > 0 ? 0 : items.length - 1) : (chosen + direction + items.length) % items.length;
      list.selectedIndex = chosen;
      return true;
    }
    return false;
  }
}
#end
