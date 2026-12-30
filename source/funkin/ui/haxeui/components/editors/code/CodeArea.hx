package funkin.ui.haxeui.components.editors.code;

#if FEATURE_HAXEUI
import flixel.FlxSprite;
import flixel.math.FlxPoint;
import flixel.text.FlxInputText;
import flixel.text.FlxInputTextManager;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.ui.haxeui.components.editors.code.CodeHighlighter;
import haxe.ui.components.TextArea;
import haxe.ui.containers.Box;
import haxe.ui.containers.HBox;

typedef CodeSnapshot =
{
  var text:String;
  var caret:Int;
  var typing:Bool;
}

typedef CodeState =
{
  var history:Array<CodeSnapshot>;
  var historyIndex:Int;
  var caret:Int;
  var scrollV:Int;
  var scrollH:Int;
  var usesTabs:Bool;
  var indentation:String;
}

typedef CodeMark =
{
  var start:Int;
  var end:Int;
}

enum abstract CodeKey(Int)
{
  var UP = 0;
  var DOWN = 1;
  var ACCEPT = 2;
  var MOVE = 3;
}

@:access(haxe.ui.core.Component)
class CodeArea extends HBox
{
  public static final FONT:String = 'assets/ui/fonts/Inconsolata Medium.ttf';

  static final MAX_HISTORY:Int = 200;

  static final ERROR_NUMBER:FlxTextFormat = new FlxTextFormat(0xFFFF7A7A);

  static final CURRENT_NUMBER:FlxTextFormat = new FlxTextFormat(0xFFE5E7EB);

  static final WARNING_NUMBER:FlxTextFormat = new FlxTextFormat(0xFFF0C36B);

  static final TYPING_PAUSE:Float = 0.8;

  static final OPENERS:String = '([{';

  static final CLOSERS:String = ')]}';

  static final MAX_MARKS:Int = 120;

  static final MAX_BRACKET_DISTANCE:Int = 20000;

  public var code(get, set):String;

  public var tokenizer:Null<String->Array<CodeToken>> = null;

  public var indentation:String = '  ';

  public var onCodeChange:Null<Void->Void> = null;

  public var onKey:Null<CodeKey->Bool> = null;

  public var autoPairs:Bool = false;

  public var lineComment:String = '//';

  public var opensBlock:String->Bool = line -> StringTools.rtrim(line).endsWith('{');

  public var closesBlock:String->Bool = line -> line == '}';

  public var marks(default, set):Array<CodeMark> = [];

  public var currentMark:Int = -1;

  public var fontSize(default, set):Int = 14;

  public var area(default, null):TextArea;

  public var caretLine(default, null):Int = 1;

  public var caretColumn(default, null):Int = 1;

  public var canUndo(get, never):Bool;

  public var canRedo(get, never):Bool;

  var gutter:Box;

  var numbers:Null<FlxText> = null;

  var lineBar:Null<FlxSprite> = null;

  final errorBars:Array<FlxSprite> = [];

  final errorLines:Map<Int, Bool> = [];

  final markBars:Array<FlxSprite> = [];

  var brackets:Array<CodeMark> = [];

  var bracketCaret:Int = -1;

  var charWidth:Float = 0;

  var charSize:Int = 0;

  var tokens:Array<CodeToken> = [];

  var lineStarts:Array<Int> = [0];

  var knownText:Null<String> = null;

  var history:Array<CodeSnapshot> = [{text: '', caret: 0, typing: false}];

  var historyIndex:Int = 0;

  var lastEdit:Float = 0;

  var changing:Bool = false;

  var waitingLine:Int = 0;

  var waitingFrames:Int = 0;

  var paintedScroll:Int = -1;

  var paintedLines:Int = -1;

  var paintedCaret:Int = -1;

  var paintedText:Null<String> = null;

  var errorsDirty:Bool = false;

  var lastCaret:Int = 0;

  var prepared:Bool = false;

  var usesTabs:Bool = false;

  public function new()
  {
    super();
    customStyle.horizontalSpacing = 0;

    gutter = new Box();
    gutter.width = 44;
    gutter.percentHeight = 100;
    gutter.customStyle.backgroundColor = 0x1A1C21;
    addComponent(gutter);

    area = new TextArea();
    area.takesTab = true;
    area.percentWidth = 100;
    area.percentHeight = 100;
    area.wrap = false;
    area.customStyle.fontName = FONT;
    area.customStyle.fontSize = fontSize;
    area.customStyle.fontBold = false;
    area.customStyle.color = CodeHighlighter.TEXT_COLOR & 0xFFFFFF;
    area.customStyle.backgroundColor = 0x22252B;
    area.customStyle.borderSize = 0;
    area.onChange = _ -> onAreaChange();
    addComponent(area);
  }

  public function getField():Null<FlxInputText>
  {
    if (area == null || !area.hasTextInput()) return null;
    final input = area.getTextInput();
    if (!input.literalText)
    {
      input.literalText = true;
      input.field.typingFilter = filterTyping;
    }
    return input.field;
  }

  public function hasFocus():Bool
  {
    final field:Null<FlxInputText> = getField();
    return field != null && field.hasFocus;
  }

  function set_marks(value:Array<CodeMark>):Array<CodeMark>
  {
    marks = value;
    currentMark = -1;
    return value;
  }

  public function saveState():CodeState
  {
    final field:Null<FlxInputText> = getField();
    return {
      history: history,
      historyIndex: historyIndex,
      caret: field != null ? lastCaret : 0,
      scrollV: field != null ? field.scrollV : 1,
      scrollH: field != null ? field.scrollH : 0,
      usesTabs: usesTabs,
      indentation: indentation
    };
  }

  public function loadState(state:CodeState):Void
  {
    history = state.history;
    historyIndex = state.historyIndex;
    usesTabs = state.usesTabs;
    indentation = state.indentation;
    final text:String = history[historyIndex].text;
    setText(text, Std.int(Math.max(0, Math.min(state.caret, text.length))));
    final field:Null<FlxInputText> = getField();
    if (field != null)
    {
      field.scrollV = state.scrollV;
      field.scrollH = state.scrollH;
      field.onScrollChange.dispatch(field.scrollH, field.scrollV);
    }
    marks = [];
    setErrors([]);
    paintedScroll = -1;
  }

  public static function newState(text:String, standard:String = '  '):CodeState
  {
    final clean:String = StringTools.replace(text, '\r\n', '\n');
    final tabs:Bool = clean.contains('\t');
    final indentation:String = tabs ? standard : findIndentation(clean, standard);
    return {
      history: [{text: StringTools.replace(clean, '\t', indentation), caret: 0, typing: false}],
      historyIndex: 0,
      caret: 0,
      scrollV: 1,
      scrollH: 0,
      usesTabs: tabs,
      indentation: indentation
    };
  }

  static function findIndentation(text:String, standard:String):String
  {
    final counts:Map<Int, Int> = [];
    var previous:Int = 0;
    for (line in text.split('\n'))
    {
      final trimmed:String = StringTools.ltrim(line);
      if (trimmed.length == 0 || trimmed.startsWith('*')) continue;
      final spaces:Int = line.length - trimmed.length;
      final step:Int = spaces - previous;
      previous = spaces;
      if (step >= 2 && step <= 8) counts.set(step, (counts.get(step) ?? 0) + 1);
    }
    var best:Int = 0;
    for (step => count in counts)
      if (best == 0 || count > counts.get(best)) best = step;
    return best == 0 ? standard : StringTools.rpad('', ' ', best);
  }

  function clean(value:Null<String>):String
  {
    final text:String = StringTools.replace(value ?? '', '\r\n', '\n');
    usesTabs = text.contains('\t');
    return StringTools.replace(text, '\t', indentation);
  }

  public function getSavedCode():String
  {
    return savedText(code, usesTabs);
  }

  public function savedText(text:String, tabs:Bool):String
  {
    return tabs ? [for (line in text.split('\n')) tabbed(line)].join('\n') : text;
  }

  function tabbed(line:String):String
  {
    var start:Int = 0;
    while (line.substr(start, indentation.length) == indentation) start += indentation.length;
    return StringTools.rpad('', '\t', Std.int(start / indentation.length)) + line.substr(start);
  }

  function get_code():String
  {
    return area.text ?? '';
  }

  function set_code(value:String):String
  {
    final text:String = clean(value);
    setText(text, 0);
    history = [{text: text, caret: 0, typing: false}];
    historyIndex = 0;
    setErrors([]);
    return text;
  }

  public function replaceCode(value:String):Void
  {
    final text:String = clean(value);
    if (text == code) return;
    setText(text, 0);
    pushHistory(text, 0, false);
    setErrors([]);
  }

  function setText(text:String, caret:Int):Void
  {
    final field:Null<FlxInputText> = getField();
    changing = true;
    area.text = text;
    if (field != null)
    {
      field.text = text;
      field.setSelection(caret, caret);
      if (caret == 0) field.scrollV = 1;
      lastCaret = caret;
    }
    changing = false;
  }

  function set_fontSize(value:Int):Int
  {
    fontSize = Std.int(Math.max(9, Math.min(32, value)));
    if (area != null)
    {
      area.customStyle.fontSize = fontSize;
      area.invalidateComponentStyle();
      if (numbers != null) numbers.size = fontSize;
      paintedScroll = -1;
    }
    return fontSize;
  }

  function get_canUndo():Bool
  {
    return historyIndex > 0;
  }

  function get_canRedo():Bool
  {
    return historyIndex < history.length - 1;
  }

  public function undo():Void
  {
    if (canUndo) restore(historyIndex - 1);
  }

  public function redo():Void
  {
    if (canRedo) restore(historyIndex + 1);
  }

  function restore(index:Int):Void
  {
    historyIndex = index;
    final entry:CodeSnapshot = history[index];
    final field:Null<FlxInputText> = getField();
    final scroll:Int = field != null ? field.scrollV : 1;
    setText(entry.text, Std.int(Math.min(entry.caret, entry.text.length)));
    if (field != null) field.scrollV = scroll;
    lastEdit = 0;
    if (onCodeChange != null) onCodeChange();
  }

  function pushHistory(text:String, caret:Int, typing:Bool):Void
  {
    final now:Float = haxe.Timer.stamp();
    final top:CodeSnapshot = history[historyIndex];
    if (historyIndex < history.length - 1) history.resize(historyIndex + 1);
    if (typing && top.typing && now - lastEdit < TYPING_PAUSE) history[historyIndex] = {text: text, caret: caret, typing: true};
    else
    {
      history.push({text: text, caret: caret, typing: typing});
      if (history.length > MAX_HISTORY) history.shift();
      historyIndex = history.length - 1;
    }
    lastEdit = now;
  }

  function onAreaChange():Void
  {
    if (changing) return;
    final field:Null<FlxInputText> = getField();
    if (field == null) return;
    final previous:String = history[historyIndex].text;
    var text:String = field.text;
    if (text == previous) return;

    final caret:Int = field.caretIndex;
    if (text.length == previous.length + 1 && caret > 0)
    {
      changing = true;
      if (text.charAt(caret - 1) == '\n')
      {
        final indent:String = indentAfter(text, caret - 1);
        final rest:String = text.substring(caret, text.indexOf('\n', caret) < 0 ? text.length : text.indexOf('\n', caret));
        final closing:Bool = caret > 1 && rest.length > 0 && OPENERS.indexOf(text.charAt(caret - 2)) >= 0
          && OPENERS.indexOf(text.charAt(caret - 2)) == CLOSERS.indexOf(rest.charAt(0));
        if (closing)
        {
          final outer:String = indent.substr(0, Std.int(Math.max(0, indent.length - (opensBlock(text.substring(0, caret - 1)) ? indentation.length : 0))));
          field.replaceSelectedText(outer + indentation + '\n' + outer);
          final target:Int = caret + outer.length + indentation.length;
          field.setSelection(target, target);
        }
        else if (indent.length > 0) field.replaceSelectedText(indent);
      }
      else
        outdent(field, caret);
      changing = false;
      if (field.text != text)
      {
        text = field.text;
        area.text = text;
      }
    }
    pushHistory(text, field.caretIndex, Math.abs(text.length - previous.length) <= 1);
    if (onCodeChange != null) onCodeChange();
  }

  function outdent(field:FlxInputText, caret:Int):Void
  {
    final text:String = field.text;
    final start:Int = text.lastIndexOf('\n', caret - 1) + 1;
    final line:String = text.substring(start, caret);
    if (start < 2 || !closesBlock(StringTools.trim(line))) return;
    final indent:Int = line.length - StringTools.ltrim(line).length;
    var previous:Int = start - 1;
    while (previous > 0 && StringTools.trim(text.substring(text.lastIndexOf('\n', previous - 1) + 1, previous)).length == 0)
      previous = text.lastIndexOf('\n', previous - 1);
    if (previous <= 0 || indent < indentation.length || indent != indentAfter(text, previous).length) return;
    field.setSelection(start, start + indentation.length);
    field.replaceSelectedText('');
    field.setSelection(caret - indentation.length, caret - indentation.length);
  }

  function indentAfter(text:String, newLine:Int):String
  {
    final start:Int = newLine == 0 ? 0 : text.lastIndexOf('\n', newLine - 1) + 1;
    final line:String = text.substring(start, newLine);
    var end:Int = 0;
    while (end < line.length && (line.charAt(end) == ' ' || line.charAt(end) == '\t')) end++;
    final indent:String = line.substr(0, end);
    return opensBlock(line) ? indent + indentation : indent;
  }

  function filterTyping(action:TypingAction):Bool
  {
    final field:Null<FlxInputText> = getField();
    if (field == null) return false;
    switch (action)
    {
      case ADD_TEXT(text):
        return autoPairs && text.length == 1 && typePair(field, text);
      case MOVE_CURSOR(type, shift):
        final key:CodeKey = switch (type)
        {
          case UP: UP;
          case DOWN: DOWN;
          default: MOVE;
        };
        if (!shift && onKey != null && onKey(key)) return true;
        if (type == LINE_LEFT) return moveHome(field, shift);
        return false;
      case COMMAND(command):
        return switch (command)
        {
          case NEW_LINE: onKey != null && onKey(ACCEPT);
          case DELETE_LEFT: deletePair(field);
          default: false;
        };
    }
  }

  function typePair(field:FlxInputText, typed:String):Bool
  {
    final text:String = field.text;
    final from:Int = field.selectionBeginIndex;
    final to:Int = field.selectionEndIndex;
    final next:String = text.charAt(to);
    final quote:Bool = typed == '"' || typed == "'" || typed == '`';
    if (from == to && next == typed && (quote || CLOSERS.contains(typed)))
    {
      field.setSelection(to + 1, to + 1);
      return true;
    }
    final opener:Int = OPENERS.indexOf(typed);
    if (opener < 0 && !quote) return false;
    final closer:String = quote ? typed : CLOSERS.charAt(opener);
    if (from != to)
    {
      final inside:String = text.substring(from, to);
      if (inside.contains('\n')) return false;
      edit(from, to, typed + inside + closer, from + 1, to + 1);
      return true;
    }
    if (next != '' && !' \n)]},;:'.contains(next)) return false;
    if (quote)
    {
      if (from > 0 && CodeHighlighter.isWord(StringTools.fastCodeAt(text, from - 1))) return false;
      final line:Int = from == 0 ? 0 : text.lastIndexOf('\n', from - 1) + 1;
      if (text.substring(line, from).split(typed).length % 2 == 0) return false;
    }
    edit(from, to, typed + closer, from + 1, from + 1);
    return true;
  }

  function deletePair(field:FlxInputText):Bool
  {
    final caret:Int = field.caretIndex;
    if (caret <= 0 || field.selectionBeginIndex != field.selectionEndIndex) return false;
    final text:String = field.text;
    if (autoPairs && caret < text.length)
    {
      final before:String = text.charAt(caret - 1);
      final after:String = text.charAt(caret);
      final opener:Int = OPENERS.indexOf(before);
      if ((opener >= 0 && CLOSERS.charAt(opener) == after) || (before == after && (before == '"' || before == "'" || before == '`')))
      {
        edit(caret - 1, caret + 1, '', caret - 1, caret - 1);
        return true;
      }
    }
    final start:Int = text.lastIndexOf('\n', caret - 1) + 1;
    final spaces:Int = caret - start;
    if (spaces < indentation.length || StringTools.trim(text.substring(start, caret)).length > 0) return false;
    final amount:Int = spaces % indentation.length == 0 ? indentation.length : spaces % indentation.length;
    edit(caret - amount, caret, '', caret - amount, caret - amount);
    return true;
  }

  function moveHome(field:FlxInputText, shift:Bool):Bool
  {
    final text:String = field.text;
    final caret:Int = field.caretIndex;
    final start:Int = caret == 0 ? 0 : text.lastIndexOf('\n', caret - 1) + 1;
    var first:Int = start;
    while (first < text.length && text.charAt(first) == ' ') first++;
    final target:Int = caret == first ? start : first;
    field.setSelection(shift ? anchorOf(field) : target, target);
    return true;
  }

  function anchorOf(field:FlxInputText):Int
  {
    return field.caretIndex == field.selectionBeginIndex ? field.selectionEndIndex : field.selectionBeginIndex;
  }

  public function edit(from:Int, to:Int, text:String, selectFrom:Int, selectTo:Int):Void
  {
    final field:Null<FlxInputText> = getField();
    if (field == null) return;
    changing = true;
    if (from != to || text.length > 0)
    {
      field.setSelection(from, to);
      field.replaceSelectedText(text);
      area.text = field.text;
    }
    field.setSelection(selectFrom, selectTo);
    lastCaret = selectTo;
    changing = false;
    pushHistory(field.text, selectTo, false);
    if (onCodeChange != null) onCodeChange();
  }

  public function selection():CodeMark
  {
    final field:Null<FlxInputText> = getField();
    if (field == null) return {start: 0, end: 0};
    if (field.caretIndex < 0) return {start: lastCaret, end: lastCaret};
    return {start: Std.int(Math.max(0, field.selectionBeginIndex)), end: Std.int(Math.max(0, field.selectionEndIndex))};
  }

  public function selectedText():String
  {
    final range:CodeMark = selection();
    return code.substring(range.start, range.end);
  }

  public function selectRange(from:Int, to:Int, focus:Bool = true):Void
  {
    final field:Null<FlxInputText> = getField();
    if (field == null) return;
    indexText();
    if (focus) field.startFocus();
    final line:Int = lineOf(from);
    final visible:Int = visibleLines(field);
    field.setSelection(from, to);
    lastCaret = to;
    if (line < field.scrollV + 1 || line > field.scrollV + visible - 3)
      field.scrollV = Std.int(Math.max(1, Math.min(line - Std.int(visible / 2), field.maxScrollV)));
    field.onScrollChange.dispatch(field.scrollH, field.scrollV);
  }

  function selectedLines():{first:Int, last:Int}
  {
    indexText();
    final range:CodeMark = selection();
    final first:Int = lineOf(range.start);
    var last:Int = lineOf(range.end);
    if (last > first && range.end == lineStarts[last - 1]) last--;
    return {first: first, last: last};
  }

  function lineStart(line:Int):Int
  {
    return line > lineStarts.length ? code.length : lineStarts[line - 1];
  }

  function lineFinish(line:Int):Int
  {
    return line >= lineStarts.length ? code.length : lineStarts[line] - 1;
  }

  public function duplicateLines():Void
  {
    final lines = selectedLines();
    final range:CodeMark = selection();
    final block:String = code.substring(lineStart(lines.first), lineFinish(lines.last));
    final at:Int = lineFinish(lines.last);
    edit(at, at, '\n' + block, range.start + block.length + 1, range.end + block.length + 1);
  }

  public function deleteLines():Void
  {
    final lines = selectedLines();
    var from:Int = lineStart(lines.first);
    var to:Int = lineFinish(lines.last);
    if (to < code.length) to++;
    else if (from > 0) from--;
    final caret:Int = Std.int(Math.min(from, code.length - (to - from)));
    edit(from, to, '', caret, caret);
  }

  public function moveLines(direction:Int):Void
  {
    final lines = selectedLines();
    final other:Int = direction < 0 ? lines.first - 1 : lines.last + 1;
    if (other < 1 || other > lineStarts.length) return;
    final range:CodeMark = selection();
    final block:String = code.substring(lineStart(lines.first), lineFinish(lines.last));
    final neighbor:String = code.substring(lineStart(other), lineFinish(other));
    final from:Int = lineStart(Std.int(Math.min(other, lines.first)));
    final to:Int = lineFinish(Std.int(Math.max(other, lines.last)));
    final shift:Int = direction < 0 ? -(neighbor.length + 1) : neighbor.length + 1;
    edit(from, to, direction < 0 ? block + '\n' + neighbor : neighbor + '\n' + block, range.start + shift, range.end + shift);
  }

  public function indentLines(direction:Int):Void
  {
    final lines = selectedLines();
    final range:CodeMark = selection();
    final from:Int = lineStart(lines.first);
    final to:Int = lineFinish(lines.last);
    final before:Array<String> = code.substring(from, to).split('\n');
    final after:Array<String> = [];
    for (line in before)
    {
      if (direction > 0) after.push(line.length == 0 ? line : indentation + line);
      else
      {
        var cut:Int = 0;
        while (cut < indentation.length && line.charAt(cut) == ' ') cut++;
        after.push(line.substr(cut));
      }
    }
    final text:String = after.join('\n');
    if (text == before.join('\n')) return;
    final firstShift:Int = after[0].length - before[0].length;
    final start:Int = Std.int(Math.max(from, range.start + (range.start == from ? 0 : firstShift)));
    edit(from, to, text, start, Std.int(Math.max(start, range.end + text.length - (to - from))));
  }

  public function wordBefore(?at:Int):CodeMark
  {
    final text:String = code;
    final caret:Int = Std.int(Math.min(at ?? lastCaret, text.length));
    var start:Int = caret;
    while (start > 0 && CodeHighlighter.isWord(StringTools.fastCodeAt(text, start - 1))) start--;
    return {start: start, end: caret};
  }

  public function getCaret():Int
  {
    final field:Null<FlxInputText> = getField();
    if (field != null && field.caretIndex >= 0) lastCaret = Std.int(Math.min(field.caretIndex, field.text.length));
    return lastCaret;
  }

  public function getTokens():Array<CodeToken>
  {
    indexText();
    return tokens;
  }

  public function lineAt(index:Int):Int
  {
    indexText();
    return lineOf(index);
  }

  public function pointOf(index:Int, ?result:FlxPoint):FlxPoint
  {
    final point:FlxPoint = result ?? FlxPoint.get();
    final field:Null<FlxInputText> = getField();
    if (field == null) return point.set(0, 0);
    indexText();
    final line:Int = lineOf(index);
    return point.set(field.x + 2 + (index - lineStarts[line - 1]) * measureChar(field) - field.scrollH, field.y + 2 + (line - field.scrollV) * lineHeight(field));
  }

  public function getLineHeight():Float
  {
    final field:Null<FlxInputText> = getField();
    return field == null ? fontSize + 2 : lineHeight(field);
  }

  function measureChar(field:FlxInputText):Float
  {
    if (charSize == field.size && charWidth > 0) return charWidth;
    final text:String = field.text;
    for (start in 0...Std.int(Math.min(text.length, 4000)))
    {
      if (!CodeHighlighter.isWord(StringTools.fastCodeAt(text, start))) continue;
      final bounds = @:privateAccess field.getCharBoundaries(start);
      if (bounds == null || bounds.width <= 0) continue;
      charWidth = bounds.width;
      charSize = field.size;
      return charWidth;
    }
    return field.size * 0.5;
  }

  public function insertText(text:String):Void
  {
    final field:Null<FlxInputText> = getField();
    if (field == null) return;
    changing = true;
    field.replaceSelectedText(StringTools.replace(StringTools.replace(text, '\r\n', '\n'), '\t', indentation));
    area.text = field.text;
    changing = false;
    pushHistory(field.text, field.caretIndex, false);
    if (onCodeChange != null) onCodeChange();
  }

  public function toggleComment(?commentMarker:String):Void
  {
    final marker:String = commentMarker ?? lineComment;
    final field:Null<FlxInputText> = getField();
    if (field == null) return;
    indexText();
    final first:Int = lineOf(Std.int(Math.max(0, field.selectionBeginIndex)));
    var last:Int = lineOf(Std.int(Math.max(0, field.selectionEndIndex)));
    if (last > first && field.selectionEndIndex == lineStarts[last - 1]) last--;
    final lines:Array<String> = field.text.split('\n');
    var commented:Bool = true;
    for (i in first - 1...last)
      if (StringTools.trim(lines[i]).length > 0 && !StringTools.ltrim(lines[i]).startsWith(marker)) commented = false;
    for (i in first - 1...last)
    {
      final line:String = lines[i];
      if (StringTools.trim(line).length == 0) continue;
      final at:Int = line.length - StringTools.ltrim(line).length;
      if (commented)
      {
        var rest:String = line.substr(at + marker.length);
        if (rest.startsWith(' ')) rest = rest.substr(1);
        lines[i] = line.substr(0, at) + rest;
      }
      else
        lines[i] = line.substr(0, at) + marker + ' ' + line.substr(at);
    }
    final text:String = lines.join('\n');
    final scroll:Int = field.scrollV;
    var caret:Int = 0;
    for (i in 0...last) caret += lines[i].length + 1;
    caret = Std.int(Math.min(caret - 1, text.length));
    setText(text, caret);
    field.scrollV = scroll;
    pushHistory(text, caret, false);
    if (onCodeChange != null) onCodeChange();
  }

  public function goToLine(line:Int):Void
  {
    final field:Null<FlxInputText> = getField();
    if (field == null) return;
    indexText();
    final target:Int = Std.int(Math.max(1, Math.min(line, lineStarts.length)));
    var caret:Int = lineStarts[target - 1];
    final text:String = field.text;
    while (caret < text.length && (text.charAt(caret) == ' ' || text.charAt(caret) == '\t')) caret++;
    field.startFocus();
    field.setSelection(caret, caret);
    lastCaret = caret;
    showLine(field, target);
    waitingLine = target;
    waitingFrames = 3;
  }

  function showLine(field:FlxInputText, line:Int):Void
  {
    final wanted:Int = Std.int(Math.max(1, Math.min(line - Std.int(visibleLines(field) / 2), field.maxScrollV)));
    if (field.scrollV == wanted) return;
    field.scrollV = wanted;
    field.onScrollChange.dispatch(field.scrollH, field.scrollV);
  }

  public function setErrors(lines:Array<Int>, ?warnings:Array<Int>):Void
  {
    errorLines.clear();
    if (warnings != null) for (line in warnings) errorLines.set(line, false);
    for (line in lines) errorLines.set(line, true);
    errorsDirty = true;
  }

  function indexText():Void
  {
    final field:Null<FlxInputText> = getField();
    final text:String = field != null ? field.text : code;
    if (text == knownText) return;
    knownText = text;
    lineStarts = [0];
    var at:Int = text.indexOf('\n');
    while (at >= 0)
    {
      lineStarts.push(at + 1);
      at = text.indexOf('\n', at + 1);
    }
    tokens = tokenizer != null ? tokenizer(text) : [];
  }

  function lineOf(index:Int):Int
  {
    var low:Int = 0;
    var high:Int = lineStarts.length - 1;
    while (low < high)
    {
      final middle:Int = (low + high + 1) >> 1;
      if (lineStarts[middle] <= index) low = middle;
      else
        high = middle - 1;
    }
    return low + 1;
  }

  function lineHeight(field:FlxInputText):Float
  {
    final lines:Int = field.textField.numLines;
    return lines <= 0 ? fontSize + 2 : Math.max(4, field.textField.getLineMetrics(0).height);
  }

  function visibleLines(field:FlxInputText):Int
  {
    return Std.int(Math.max(1, Math.floor((field.height - 4) / lineHeight(field))));
  }

  public function tick(elapsed:Float):Void
  {
    final field:Null<FlxInputText> = getField();
    if (field == null || hidden || field.height <= 4) return;
    field.dragToScroll = HaxeUITouch.enabled || HaxeUITouch.touchSized;
    if (!prepared)
    {
      prepared = true;
      field.selectionColor = 0xFF3D5A8C;
    }

    if (field.hasFocus) updateKeys();
    indexText();
    if (waitingFrames > 0 && --waitingFrames == 0) showLine(field, waitingLine);

    final caret:Int = field.caretIndex;
    if (caret >= 0) lastCaret = caret;
    lastCaret = Std.int(Math.min(lastCaret, field.text.length));
    caretLine = lineOf(lastCaret);
    caretColumn = lastCaret - lineStarts[caretLine - 1] + 1;

    final visible:Int = visibleLines(field);
    final scroll:Int = field.scrollV;
    if (paintedScroll != scroll || paintedLines != visible || paintedText != knownText || paintedCaret != caretLine || errorsDirty)
    {
      paintColors(field, scroll, visible);
      paintNumbers(field, scroll, visible);
      paintedScroll = scroll;
      paintedLines = visible;
      paintedText = knownText;
      paintedCaret = caretLine;
      errorsDirty = false;
    }
    placeBars(field, scroll, visible);
    placeMarks(field, scroll, visible);
  }

  function updateKeys():Void
  {
    #if FLX_KEYBOARD
    final command:Bool = FlxG.keys.pressed.CONTROL #if mac || FlxG.keys.pressed.WINDOWS #end;
    if (command && FlxG.keys.justPressed.Z)
    {
      if (FlxG.keys.pressed.SHIFT) redo();
      else
        undo();
    }
    else if (command && FlxG.keys.justPressed.Y) redo();
    else if (command && FlxG.keys.justPressed.SLASH) toggleComment();
    else if (!command && FlxG.keys.justPressed.TAB)
    {
      if (FlxG.keys.pressed.SHIFT) indentLines(-1);
      else if (onKey != null && onKey(ACCEPT)) return;
      else if (selectedText().contains('\n')) indentLines(1);
      else
        insertText(indentation);
    }
    #end
  }

  static final formats:Array<FlxTextFormat> = [];

  static function formatFor(kind:CodeTokenKind):FlxTextFormat
  {
    if (formats.length == 0) for (color in CodeHighlighter.COLORS) formats.push(new FlxTextFormat(color));
    return formats[kind];
  }

  function paintColors(field:FlxInputText, scroll:Int, visible:Int):Void
  {
    final from:Int = lineStarts[Std.int(Math.min(scroll - 1, lineStarts.length - 1))];
    final lastLine:Int = scroll + visible;
    final to:Int = lastLine < lineStarts.length ? lineStarts[lastLine] : field.text.length;
    final kinds:Array<FlxTextFormat> = [];
    final ranges:Array<Int> = [];
    for (token in tokens)
    {
      if (token.end <= from) continue;
      if (token.start >= to) break;
      kinds.push(formatFor(token.kind));
      ranges.push(token.start);
      ranges.push(token.end);
    }
    field.setFormats(kinds, ranges);
  }

  function paintNumbers(field:FlxInputText, scroll:Int, visible:Int):Void
  {
    if (numbers == null)
    {
      numbers = new FlxText(0, 0, 0, '', fontSize);
      numbers.font = field.font;
      numbers.alignment = RIGHT;
      numbers.color = 0xFF6B7280;
      numbers.active = false;
      gutter.add(numbers);
    }
    final label:FlxText = numbers;
    label.font = field.font;
    label.size = field.size;
    final lines:Array<String> = [];
    final kinds:Array<FlxTextFormat> = [];
    final ranges:Array<Int> = [];
    var at:Int = 0;
    for (line in scroll...scroll + visible)
    {
      if (line > lineStarts.length) break;
      final text:String = Std.string(line);
      if (errorLines.exists(line) || line == caretLine)
      {
        kinds.push(!errorLines.exists(line) ? CURRENT_NUMBER : (errorLines.get(line) == true ? ERROR_NUMBER : WARNING_NUMBER));
        ranges.push(at);
        ranges.push(at + text.length);
      }
      lines.push(text);
      at += text.length + 1;
    }
    label.fieldWidth = gutter.width * haxe.ui.Toolkit.scaleX - 8;
    label.text = lines.join('\n');
    label.setFormats(kinds, ranges);
  }

  function placeBars(field:FlxInputText, scroll:Int, visible:Int):Void
  {
    final height:Float = lineHeight(field);
    if (numbers != null) numbers.setPosition(gutter.screenLeft * haxe.ui.Toolkit.scaleX, field.y);

    if (lineBar == null)
    {
      lineBar = makeBar(0xFFFFFFFF, 0.05);
      area.add(lineBar);
    }
    placeBar(lineBar, field, caretLine, scroll, visible, height, field.hasFocus);

    var used:Int = 0;
    for (line in errorLines.keys())
    {
      if (used >= errorBars.length)
      {
        final bar:FlxSprite = makeBar(0xFFFF4D4D, 0.18);
        errorBars.push(bar);
        area.add(bar);
      }
      errorBars[used].color = errorLines.get(line) == true ? 0xFFFF4D4D : 0xFFF0B429;
      errorBars[used].alpha = errorLines.get(line) == true ? 0.18 : 0.1;
      placeBar(errorBars[used], field, line, scroll, visible, height, true);
      used++;
    }
    for (i in used...errorBars.length) errorBars[i].visible = false;
  }

  function findBrackets(caret:Int):Array<CodeMark>
  {
    final text:String = code;
    for (at in [caret - 1, caret])
    {
      if (at < 0 || at >= text.length) continue;
      final character:String = text.charAt(at);
      final opener:Int = OPENERS.indexOf(character);
      final closer:Int = CLOSERS.indexOf(character);
      if ((opener < 0 && closer < 0) || insideText(at)) continue;
      final open:Int = StringTools.fastCodeAt(OPENERS, opener >= 0 ? opener : closer);
      final close:Int = StringTools.fastCodeAt(CLOSERS, opener >= 0 ? opener : closer);
      final step:Int = opener >= 0 ? 1 : -1;
      var depth:Int = 0;
      var i:Int = at;
      var left:Int = MAX_BRACKET_DISTANCE;
      while (i >= 0 && i < text.length && left-- > 0)
      {
        final current:Int = StringTools.fastCodeAt(text, i);
        if ((current == open || current == close) && !insideText(i))
        {
          depth += current == open ? step : -step;
          if (depth == 0) return [{start: at, end: at + 1}, {start: i, end: i + 1}];
        }
        i += step;
      }
    }
    return [];
  }

  public function insideText(index:Int):Bool
  {
    var low:Int = 0;
    var high:Int = tokens.length - 1;
    while (low <= high)
    {
      final middle:Int = (low + high) >> 1;
      final token:CodeToken = tokens[middle];
      if (index < token.start) high = middle - 1;
      else if (index >= token.end) low = middle + 1;
      else
        return token.kind == STRING || token.kind == COMMENT;
    }
    return false;
  }

  function placeMarks(field:FlxInputText, scroll:Int, visible:Int):Void
  {
    if (bracketCaret != lastCaret || paintedText != knownText)
    {
      bracketCaret = lastCaret;
      brackets = field.hasFocus ? findBrackets(lastCaret) : [];
    }
    var used:Int = 0;
    final from:Int = lineStarts[Std.int(Math.min(scroll - 1, lineStarts.length - 1))];
    final lastLine:Int = scroll + visible - 1;
    final to:Int = lastLine < lineStarts.length ? lineStarts[lastLine] : field.text.length + 1;
    for (index => mark in marks)
    {
      if (mark.end <= from) continue;
      if (mark.start >= to || used >= MAX_MARKS) break;
      placeMark(used++, field, mark, scroll, index == currentMark ? 0xFFF0A36B : 0xFFE9D98A, index == currentMark ? 0.5 : 0.25);
    }
    for (mark in brackets)
      if (mark.start >= from && mark.start < to) placeMark(used++, field, mark, scroll, 0xFF8FD3F4, 0.3);
    for (i in used...markBars.length) markBars[i].visible = false;
  }

  function placeMark(index:Int, field:FlxInputText, mark:CodeMark, scroll:Int, color:FlxColor, alpha:Float):Void
  {
    if (index >= markBars.length)
    {
      final made:FlxSprite = makeBar(color, alpha);
      markBars.push(made);
      area.add(made);
    }
    final bar:FlxSprite = markBars[index];
    final line:Int = lineOf(mark.start);
    final width:Float = measureChar(field);
    final height:Float = lineHeight(field);
    final left:Float = field.x + 2 + (mark.start - lineStarts[line - 1]) * width - field.scrollH;
    final right:Float = Math.min(field.x + field.width, left + (mark.end - mark.start) * width);
    final x:Float = Math.max(field.x, left);
    bar.visible = right > x;
    bar.color = color;
    bar.alpha = alpha;
    bar.scale.set(Math.max(1, right - x), height);
    bar.setPosition(x, field.y + 2 + (line - scroll) * height);
  }

  function makeBar(color:FlxColor, alpha:Float):FlxSprite
  {
    final bar:FlxSprite = new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE);
    bar.color = color;
    bar.alpha = alpha;
    bar.active = false;
    bar.origin.set(0, 0);
    return bar;
  }

  function placeBar(bar:FlxSprite, field:FlxInputText, line:Int, scroll:Int, visible:Int, height:Float, shown:Bool):Void
  {
    bar.visible = shown && line >= scroll && line < scroll + visible;
    if (!bar.visible) return;
    bar.scale.set(Math.max(1, field.width), height);
    bar.setPosition(field.x, field.y + 2 + (line - scroll) * height);
  }
}
#end
