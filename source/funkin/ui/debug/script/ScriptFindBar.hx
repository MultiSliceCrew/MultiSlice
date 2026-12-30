package funkin.ui.debug.script;

#if FEATURE_HAXEUI
import funkin.ui.haxeui.components.editors.code.CodeArea.CodeMark;
import funkin.ui.haxeui.components.editors.code.CodeHighlighter;
import haxe.ui.components.Button;
import haxe.ui.components.Label;
import haxe.ui.components.TextField;
import haxe.ui.containers.HBox;
import haxe.ui.focus.FocusManager;

class ScriptFindBar extends HBox
{
  static inline final MAX_MATCHES:Int = 5000;

  final editor:ScriptEditorState;

  final findField:TextField;

  final replaceField:TextField;

  final countLabel:Label;

  final caseButton:Button;

  final wordButton:Button;

  final patternButton:Button;

  final replaceButtons:Array<Button> = [];

  var matchCase:Bool = false;

  var wholeWord:Bool = false;

  var usePattern:Bool = false;

  var matches:Array<CodeMark> = [];

  var searched:Null<String> = null;

  var error:Bool = false;

  public var query(get, never):String;

  public var typing(get, never):Bool;

  public function new(editor:ScriptEditorState)
  {
    super();
    this.editor = editor;
    styleNames = 'toolbar';
    height = EditorToolbar.HEIGHT;
    hidden = true;

    findField = field('Find', 200);
    findField.onChange = _ -> search(true);
    addComponent(findField);
    addComponent(iconButton('up', 'Previous (Shift+Enter)', () -> step(-1)));
    addComponent(iconButton('down', 'Next (Enter)', () -> step(1)));
    caseButton = option('Aa', 'Same upper and lower case', () -> matchCase = !matchCase);
    wordButton = option('W', 'Whole words', () -> wholeWord = !wholeWord);
    patternButton = option('.*', 'Regular expression', () -> usePattern = !usePattern);
    countLabel = EditorUI.label('', 96);
    countLabel.verticalAlign = 'center';
    countLabel.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    addComponent(countLabel);
    replaceField = field('Replace with', 180);
    addComponent(replaceField);
    replaceButtons.push(textButton('Replace', 'Replace this one', replaceOne));
    replaceButtons.push(textButton('All', 'Replace all', replaceAll));
    for (button in replaceButtons) addComponent(button);
    addComponent(EditorUI.spacer());
    addComponent(iconButton('minus', 'Close (Esc)', close));
  }

  function field(placeholder:String, width:Float):TextField
  {
    final result:TextField = new TextField();
    result.placeholder = placeholder;
    result.width = width;
    result.height = EditorToolbar.HEIGHT - 8;
    result.verticalAlign = 'center';
    return result;
  }

  function textButton(text:String, tooltip:String, action:Void->Void):Button
  {
    final button:Button = new Button();
    button.allowFocus = false;
    button.styleNames = 'toolbarButton';
    button.tooltip = tooltip;
    button.text = text;
    button.height = EditorToolbar.HEIGHT - 8;
    button.verticalAlign = 'center';
    button.onClick = _ -> action();
    return button;
  }

  function iconButton(icon:String, tooltip:String, action:Void->Void):Button
  {
    final button:Button = textButton('', tooltip, action);
    button.icon = EditorToolbar.picture(icon);
    button.width = EditorToolbar.HEIGHT - 6;
    return button;
  }

  function option(text:String, tooltip:String, toggle:Void->Void):Button
  {
    final button:Button = textButton(text, tooltip, () ->
    {
      toggle();
      showOptions();
      search(true);
    });
    addComponent(button);
    return button;
  }

  function showOptions():Void
  {
    for (item in [{button: caseButton, on: matchCase}, {button: wordButton, on: wholeWord}, {button: patternButton, on: usePattern}])
    {
      if (item.on) item.button.addClass('toolbarOn');
      else
        item.button.removeClass('toolbarOn');
    }
  }

  function get_query():String
  {
    return findField.text ?? '';
  }

  function get_typing():Bool
  {
    final focused:Dynamic = FocusManager.instance.focus;
    return !hidden && (focused == findField || focused == replaceField);
  }

  public function open(?text:String, replace:Bool = false):Void
  {
    hidden = false;
    if (text != null && text.length > 0 && !text.contains('\n')) findField.text = text;
    editor.layout();
    search(false);
    haxe.ui.Toolkit.callLater(() ->
    {
      FocusManager.instance.focus = replace && query.length > 0 ? replaceField : findField;
    });
  }

  public function close():Void
  {
    if (hidden) return;
    hidden = true;
    searched = null;
    editor.setMarks([], -1);
    FocusManager.instance.focus = null;
    editor.layout();
    editor.focusCode();
  }

  function pattern():Null<EReg>
  {
    var source:String = query;
    if (!usePattern) source = EReg.escape(source);
    if (wholeWord) source = '\\b(?:$source)\\b';
    return try new EReg(source, matchCase ? 'gm' : 'gim') catch (e:Dynamic) null;
  }

  public function searchAgain():Void
  {
    if (!hidden) search(false);
  }

  function search(jump:Bool):Void
  {
    matches = [];
    error = false;
    final text:String = editor.codeText();
    if (query.length > 0)
    {
      final expression:Null<EReg> = pattern();
      if (expression == null) error = true;
      else
      {
        var at:Int = 0;
        while (at <= text.length && matches.length < MAX_MATCHES && expression.matchSub(text, at))
        {
          final position = expression.matchedPos();
          if (position.len > 0) matches.push({start: position.pos, end: position.pos + position.len});
          at = position.pos + Std.int(Math.max(1, position.len));
        }
      }
    }
    searched = query;
    if (jump && matches.length > 0) step(0);
    else
      showCount(indexAt(editor.codeSelection().start));
  }

  function indexAt(caret:Int):Int
  {
    for (i => match in matches) if (match.start == caret) return i;
    return -1;
  }

  function showCount(index:Int):Void
  {
    editor.setMarks(matches, index);
    countLabel.text = error ? 'Not valid' : (query.length == 0 ? '' : (matches.length == 0 ? 'Nothing' : (index < 0 ? '${matches.length} found' : '${index + 1} of ${matches.length}')));
  }

  public function step(direction:Int):Void
  {
    if (searched != query) search(false);
    if (matches.length == 0)
    {
      showCount(-1);
      return;
    }
    final selection:CodeMark = editor.codeSelection();
    var index:Int = 0;
    if (direction >= 0)
    {
      final from:Int = direction == 0 ? selection.start : selection.end;
      while (index < matches.length && matches[index].start < from) index++;
      if (index >= matches.length) index = 0;
    }
    else
    {
      index = matches.length - 1;
      while (index >= 0 && matches[index].start >= selection.start) index--;
      if (index < 0) index = matches.length - 1;
    }
    editor.revealRange(matches[index]);
    showCount(index);
  }

  function replacement(found:String):String
  {
    final text:String = StringTools.replace(StringTools.replace(replaceField.text ?? '', '\\n', '\n'), '\\t', '  ');
    if (!usePattern) return text;
    final expression:Null<EReg> = pattern();
    return expression == null ? text : expression.replace(found, text);
  }

  function replaceOne():Void
  {
    if (searched != query) search(false);
    final index:Int = indexAt(editor.codeSelection().start);
    if (index < 0)
    {
      step(1);
      return;
    }
    final match:CodeMark = matches[index];
    final text:String = replacement(editor.codeText().substring(match.start, match.end));
    editor.editCode(match.start, match.end, text, match.start + text.length);
    search(false);
    step(0);
  }

  function replaceAll():Void
  {
    search(false);
    if (matches.length == 0) return;
    final text:String = editor.codeText();
    final result:StringBuf = new StringBuf();
    var at:Int = 0;
    for (match in matches)
    {
      result.addSub(text, at, match.start - at);
      result.add(replacement(text.substring(match.start, match.end)));
      at = match.end;
    }
    result.addSub(text, at);
    final count:Int = matches.length;
    editor.replaceAllCode(result.toString());
    search(false);
    editor.setStatus('$count replaced.');
  }

  public function handleKeys():Bool
  {
    if (hidden || !typing) return false;
    if (FlxG.keys.justPressed.ENTER)
    {
      if ((FocusManager.instance.focus : Dynamic) == replaceField) replaceOne();
      else
        step(FlxG.keys.pressed.SHIFT ? -1 : 1);
      return true;
    }
    return false;
  }
}
#end
