package funkin.ui.debug.script;

#if FEATURE_HAXEUI
import haxe.ui.components.Button;
import haxe.ui.containers.HBox;
import haxe.ui.events.MouseEvent;

class ScriptTabs extends HBox
{
  public static inline final HEIGHT:Int = #if FEATURE_TOUCH_CONTROLS 42 #else 32 #end;

  static inline final MAX_WIDTH:Float = 210;

  static inline final MIN_WIDTH:Float = 74;

  static inline final CLOSE_WIDTH:Float = #if FEATURE_TOUCH_CONTROLS 34 #else 24 #end;

  final editor:ScriptEditorState;

  final names:Array<Button> = [];

  final closes:Array<Button> = [];

  var shownWidth:Float = -1;

  public function new(editor:ScriptEditorState)
  {
    super();
    this.editor = editor;
    styleNames = 'dockHeader';
    height = HEIGHT;
  }

  function make(index:Int):Void
  {
    final name:Button = new Button();
    name.allowFocus = false;
    name.styleNames = 'dockTab';
    name.percentHeight = 100;
    name.onClick = _ -> editor.showDocument(index);
    name.registerEvent(MouseEvent.MIDDLE_CLICK, _ -> haxe.ui.Toolkit.callLater(() -> editor.closeDocument(index)));
    name.registerEvent(MouseEvent.RIGHT_CLICK, (event:MouseEvent) -> editor.openTabMenu(index, event.screenX, event.screenY));
    names.push(name);
    addComponent(name);
    final close:Button = new Button();
    close.allowFocus = false;
    close.styleNames = 'dockTab';
    close.percentHeight = 100;
    close.width = CLOSE_WIDTH;
    close.text = 'x';
    close.onClick = _ -> haxe.ui.Toolkit.callLater(() -> editor.closeDocument(index));
    closes.push(close);
    addComponent(close);
  }

  public function sync(documents:Array<ScriptDocument>, current:Int):Void
  {
    while (names.length < documents.length) make(names.length);
    final room:Float = width / Math.max(1, documents.length) - CLOSE_WIDTH;
    final size:Float = Math.floor(Math.max(MIN_WIDTH, Math.min(MAX_WIDTH, room)));
    final letters:Int = Std.int(size / 7) - 1;
    for (index in 0...names.length)
    {
      final name:Button = names[index];
      final close:Button = closes[index];
      final document:Null<ScriptDocument> = documents[index];
      final off:Bool = document == null;
      if (name.hidden != off) name.hidden = close.hidden = off;
      if (document == null) continue;
      if (name.width != size) name.width = size;
      var text:String = (document.dirty ? '* ' : '') + document.name;
      if (text.length > letters) text = text.substr(0, letters - 1) + '…';
      if (name.text != text) name.text = text;
      final open:Bool = index == current;
      if (name.hasClass('dockTabOpen') == open) continue;
      for (button in [name, close])
      {
        if (open) button.addClass('dockTabOpen');
        else
          button.removeClass('dockTabOpen');
      }
    }
  }
}
#end
