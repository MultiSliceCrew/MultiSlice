package funkin.ui.debug.script;

#if FEATURE_HAXEUI
import haxe.ui.components.Button;
import haxe.ui.containers.HBox;

class ScriptKeyRow extends HBox
{
  public static inline final HEIGHT:Int = 46;

  static final SYMBOLS:Array<String> = ['(', ')', '{', '}', '[', ']', '"', "'", '=', '.', ',', ':', ';', '+', '-', '*', '/', '<', '>', '!', '&', '|', '_', '#'];

  final buttons:Array<Button> = [];

  public function new(editor:ScriptEditorState)
  {
    super();
    styleNames = 'dockHeader';
    height = HEIGHT;
    hidden = true;
    addKey('Tab', () -> editor.typeSymbol('\t'));
    addKey('<', () -> editor.moveCaret(-1), 'left');
    addKey('>', () -> editor.moveCaret(1), 'right');
    for (symbol in SYMBOLS) addKey(symbol, () -> editor.typeSymbol(symbol));
    addKey('', editor.undo, 'undo');
    addKey('Hide', editor.hideKeyboard, 'down');
  }

  function addKey(text:String, action:Void->Void, ?icon:String):Void
  {
    final button:Button = new Button();
    button.allowFocus = false;
    button.styleNames = 'dockTab';
    button.percentHeight = 100;
    if (icon == null) button.text = text;
    else
      button.icon = EditorToolbar.picture(icon);
    button.onClick = _ -> action();
    buttons.push(button);
    addComponent(button);
  }

  public function fit(total:Float):Void
  {
    if (width == total) return;
    width = total;
    for (button in buttons) button.width = Math.floor(total / buttons.length);
  }
}
#end
