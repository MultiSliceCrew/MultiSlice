package funkin.ui.haxeui.components.editors.code;

import funkin.ui.haxeui.components.editors.code.CodeHighlighter.CodeToken;
import funkin.ui.haxeui.components.editors.code.CodeHighlighter.CodeTokenKind;

typedef CodeLanguageOptions =
{
  var name:String;
  var keywords:Array<String>;
  var ?types:Array<String>;
  var ?builtins:Array<String>;
  var ?lineComments:Array<String>;
  var ?blockComments:Array<Array<String>>;
  var ?quotes:Array<String>;
  var ?longQuotes:Array<Array<String>>;
  var ?directives:Array<String>;
  var ?capitalTypes:Bool;
  var ?regex:Bool;
  var ?multiline:Bool;
  var ?opens:EReg;
  var ?closes:EReg;
}

class CodeLanguage
{
  static final LUA_WORDS:Array<String> = [
    'and', 'break', 'do', 'else', 'elseif', 'end', 'false', 'for', 'function', 'goto', 'if', 'in', 'local', 'nil', 'not', 'or', 'repeat', 'return', 'then',
    'true', 'until', 'while'
  ];

  static final LUA_BUILTINS:Array<String> = [
    'assert', 'bit', 'coroutine', 'error', 'getmetatable', 'ipairs', 'math', 'next', 'os', 'pairs', 'pcall', 'print', 'rawequal', 'rawget', 'rawset',
    'require', 'select', 'self', 'setmetatable', 'string', 'table', 'tonumber', 'tostring', 'type', 'unpack', 'xpcall'
  ];

  static final LUA_OPENS:EReg = ~/(\b(then|do|else|repeat)|\bfunction\b[^()]*\([^()]*\)|[{(])\s*(--.*)?$/;

  static final LUA_CLOSES:EReg = ~/^(end|else|elseif|until|\})$/;

  static final BRACE_OPENS:EReg = ~/([{(\[]|=>)\s*(\/\/.*)?$/;

  static final BRACE_CLOSES:EReg = ~/^\}$/;

  public static final HAXE:CodeLanguage = new CodeLanguage({
    name: 'HScript',
    keywords: [
      'abstract', 'break', 'case', 'cast', 'catch', 'class', 'continue', 'default', 'do', 'dynamic', 'else', 'enum', 'extends', 'extern', 'false', 'final',
      'for', 'function', 'if', 'implements', 'import', 'in', 'inline', 'interface', 'is', 'macro', 'new', 'null', 'operator', 'overload', 'override',
      'package', 'private', 'public', 'return', 'static', 'super', 'switch', 'this', 'throw', 'true', 'try', 'typedef', 'untyped', 'using', 'var', 'while'
    ],
    capitalTypes: true,
    lineComments: ['//'],
    blockComments: [['/*', '*/']],
    quotes: ['"', "'"],
    directives: ['#if', '#else', '#elseif', '#end', '#error', '@:', '@'],
    regex: true,
    multiline: true,
    opens: BRACE_OPENS,
    closes: BRACE_CLOSES
  });

  public static final LUA:CodeLanguage = new CodeLanguage({
    name: 'Lua',
    keywords: LUA_WORDS,
    builtins: LUA_BUILTINS,
    lineComments: ['--'],
    blockComments: [['--[[', ']]'], ['--[=[', ']=]']],
    quotes: ['"', "'"],
    longQuotes: [['[[', ']]'], ['[=[', ']=]']],
    opens: LUA_OPENS,
    closes: LUA_CLOSES
  });

  public static final LUAU:CodeLanguage = new CodeLanguage({
    name: 'Luau',
    keywords: LUA_WORDS.concat(['continue', 'export', 'typeof']),
    types: ['any', 'boolean', 'buffer', 'never', 'number', 'string', 'thread', 'unknown'],
    builtins: LUA_BUILTINS.concat(['bit32', 'buffer', 'task', 'utf8', 'vector']),
    lineComments: ['--'],
    blockComments: [['--[[', ']]'], ['--[=[', ']=]']],
    quotes: ['"', "'", '`'],
    longQuotes: [['[[', ']]'], ['[=[', ']=]']],
    opens: LUA_OPENS,
    closes: LUA_CLOSES
  });

  public static final LUAJ:CodeLanguage = new CodeLanguage({
    name: 'LuaJ',
    keywords: LUA_WORDS.concat([
      'case', 'catch', 'class', 'continue', 'default', 'enum', 'extends', 'final', 'get', 'import', 'is', 'new', 'null', 'set', 'static', 'step', 'super',
      'switch', 'this', 'try', 'var'
    ]),
    types: ['Any', 'Bool', 'Float', 'Int', 'String'],
    builtins: LUA_BUILTINS.concat(['after', 'cancel', 'every', 'spawn', 'task', 'untilBeat', 'untilStep', 'wait', 'waitBeat', 'waitFor', 'waitStep']),
    lineComments: ['--'],
    blockComments: [['--[[', ']]'], ['/*', '*/']],
    quotes: ['"', "'", '`'],
    longQuotes: [['[[', ']]']],
    capitalTypes: true,
    opens: LUA_OPENS,
    closes: LUA_CLOSES
  });

  public static final MULTISCRIPT:CodeLanguage = new CodeLanguage({
    name: 'MultiScript',
    keywords: [
      'as', 'break', 'case', 'catch', 'class', 'const', 'continue', 'default', 'do', 'else', 'extends', 'false', 'finally', 'for', 'fun', 'function', 'if',
      'import', 'in', 'let', 'new', 'null', 'return', 'static', 'super', 'switch', 'this', 'throw', 'true', 'try', 'var', 'while'
    ],
    builtins: ['after', 'cancel', 'color', 'curBeat', 'curStep', 'emit', 'every', 'game', 'on', 'once', 'print', 'scriptPath'],
    capitalTypes: true,
    lineComments: ['//'],
    blockComments: [['/*', '*/']],
    quotes: ['"', "'", '`'],
    opens: BRACE_OPENS,
    closes: BRACE_CLOSES
  });

  public static final PYTHON:CodeLanguage = new CodeLanguage({
    name: 'Python',
    keywords: [
      'and', 'as', 'assert', 'async', 'await', 'break', 'class', 'continue', 'def', 'del', 'elif', 'else', 'except', 'False', 'finally', 'for', 'from',
      'global', 'if', 'import', 'in', 'is', 'lambda', 'None', 'nonlocal', 'not', 'or', 'pass', 'raise', 'return', 'True', 'try', 'while', 'with', 'yield'
    ],
    types: ['bool', 'bytes', 'dict', 'float', 'int', 'list', 'object', 'set', 'str', 'tuple'],
    builtins: ['abs', 'enumerate', 'len', 'map', 'max', 'min', 'print', 'range', 'round', 'self', 'sorted', 'sum', 'super', 'zip'],
    lineComments: ['#'],
    longQuotes: [['"""', '"""'], ["'''", "'''"]],
    quotes: ['"', "'"],
    directives: ['@'],
    opens: ~/([:{(\[])\s*(#.*)?$/,
    closes: ~/^(else:|elif|except|finally:|\})$/
  });

  public static final JAVASCRIPT:CodeLanguage = new CodeLanguage({
    name: 'JavaScript',
    keywords: [
      'async', 'await', 'break', 'case', 'catch', 'class', 'const', 'continue', 'default', 'delete', 'do', 'else', 'export', 'extends', 'false', 'finally',
      'for', 'from', 'function', 'get', 'if', 'import', 'in', 'instanceof', 'let', 'new', 'null', 'of', 'return', 'set', 'static', 'super', 'switch', 'this',
      'throw', 'true', 'try', 'typeof', 'undefined', 'var', 'void', 'while', 'with', 'yield'
    ],
    builtins: ['console', 'globalThis', 'print'],
    capitalTypes: true,
    lineComments: ['//'],
    blockComments: [['/*', '*/']],
    quotes: ['"', "'", '`'],
    opens: BRACE_OPENS,
    closes: BRACE_CLOSES
  });

  public final name:String;

  public final lineComment:String;

  public final words:Map<String, CodeTokenKind> = [];

  public final options:CodeLanguageOptions;

  public function new(options:CodeLanguageOptions)
  {
    this.options = options;
    name = options.name;
    lineComment = options.lineComments == null ? '//' : options.lineComments[0];
    if (options.builtins != null) for (word in options.builtins) words.set(word, BUILTIN);
    if (options.types != null) for (word in options.types) words.set(word, TYPE);
    for (word in options.keywords) words.set(word, KEYWORD);
  }

  public function opensBlock(line:String):Bool
  {
    return options.opens != null && options.opens.match(line);
  }

  public function closesBlock(line:String):Bool
  {
    return options.closes != null && options.closes.match(line);
  }

  public function tokenize(text:String):Array<CodeToken>
  {
    final tokens:Array<CodeToken> = [];
    final length:Int = text.length;
    final blocks:Array<Array<String>> = options.blockComments ?? [];
    final lines:Array<String> = options.lineComments ?? [];
    final longs:Array<Array<String>> = options.longQuotes ?? [];
    final quotes:Array<String> = options.quotes ?? [];
    final directives:Array<String> = options.directives ?? [];
    final quoteCodes:Array<Int> = [for (quote in quotes) StringTools.fastCodeAt(quote, 0)];
    var i:Int = 0;
    while (i < length)
    {
      final code:Int = StringTools.fastCodeAt(text, i);
      if (code <= ' '.code)
      {
        i++;
        continue;
      }
      if (CodeHighlighter.isDigit(code) || (code == '.'.code && i + 1 < length && CodeHighlighter.isDigit(StringTools.fastCodeAt(text, i + 1)) && (i == 0 || StringTools.fastCodeAt(text, i - 1) != '.'.code)))
      {
        final end:Int = numberEnd(text, i);
        tokens.push({start: i, end: end, kind: NUMBER});
        i = end;
        continue;
      }
      if (CodeHighlighter.isWord(code) || code > 127)
      {
        var end:Int = i + 1;
        while (end < length && (CodeHighlighter.isWord(StringTools.fastCodeAt(text, end)) || StringTools.fastCodeAt(text, end) > 127)) end++;
        final word:String = text.substring(i, end);
        final known:Null<CodeTokenKind> = words.get(word);
        final member:Bool = i > 0 && StringTools.fastCodeAt(text, i - 1) == '.'.code && !(i > 1 && StringTools.fastCodeAt(text, i - 2) == '.'.code);
        if (known != null && !(member && known != KEYWORD)) tokens.push({start: i, end: end, kind: known});
        else if (options.capitalTypes == true && code >= 'A'.code && code <= 'Z'.code && !isConstant(word)) tokens.push({start: i, end: end, kind: TYPE});
        else if (calls(text, end)) tokens.push({start: i, end: end, kind: FUNCTION});
        i = end;
        continue;
      }

      var end:Int = -1;
      var kind:CodeTokenKind = COMMENT;
      for (block in blocks)
      {
        if (!at(text, i, block[0])) continue;
        final close:Int = text.indexOf(block[1], i + block[0].length);
        end = close < 0 ? length : close + block[1].length;
        break;
      }
      if (end < 0)
      {
        for (mark in lines)
        {
          if (!at(text, i, mark)) continue;
          end = CodeHighlighter.lineEnd(text, i);
          break;
        }
      }
      if (end < 0)
      {
        for (quote in longs)
        {
          if (!at(text, i, quote[0])) continue;
          final close:Int = text.indexOf(quote[1], i + quote[0].length);
          end = close < 0 ? length : close + quote[1].length;
          kind = STRING;
          break;
        }
      }
      if (end < 0 && quoteCodes.indexOf(code) >= 0)
      {
        end = stringEnd(text, i, code, options.multiline == true || code == '`'.code);
        kind = STRING;
      }
      if (end < 0 && options.regex == true && code == '~'.code && i + 1 < length && StringTools.fastCodeAt(text, i + 1) == '/'.code)
      {
        end = stringEnd(text, i + 1, '/'.code, false);
        kind = STRING;
      }
      if (end < 0)
      {
        for (mark in directives)
        {
          if (!at(text, i, mark)) continue;
          end = i + mark.length;
          while (end < length && CodeHighlighter.isWord(StringTools.fastCodeAt(text, end))) end++;
          kind = DIRECTIVE;
          break;
        }
      }
      if (end < 0)
      {
        i++;
        continue;
      }
      tokens.push({start: i, end: end, kind: kind});
      i = end;
    }
    return tokens;
  }

  static function calls(text:String, end:Int):Bool
  {
    while (end < text.length && StringTools.fastCodeAt(text, end) == ' '.code) end++;
    return end < text.length && StringTools.fastCodeAt(text, end) == '('.code;
  }

  static function isConstant(word:String):Bool
  {
    return word.length > 1 && word == word.toUpperCase();
  }

  static function numberEnd(text:String, from:Int):Int
  {
    var end:Int = from + 1;
    while (end < text.length)
    {
      final current:Int = StringTools.fastCodeAt(text, end);
      final previous:Int = StringTools.fastCodeAt(text, end - 1);
      final exponent:Bool = (current == '-'.code || current == '+'.code) && (previous == 'e'.code || previous == 'E'.code)
        && !(from + 1 < text.length && StringTools.fastCodeAt(text, from + 1) == 'x'.code);
      if (current == '.'.code && end + 1 < text.length && StringTools.fastCodeAt(text, end + 1) == '.'.code) break;
      if (!CodeHighlighter.isWord(current) && current != '.'.code && !exponent) break;
      end++;
    }
    return end;
  }

  static function stringEnd(text:String, from:Int, quote:Int, multiline:Bool):Int
  {
    var end:Int = from + 1;
    while (end < text.length)
    {
      final code:Int = StringTools.fastCodeAt(text, end);
      if (code == '\\'.code) end += 2;
      else if (code == quote) return end + 1;
      else if (code == '\n'.code && !multiline) return end;
      else
        end++;
    }
    return text.length;
  }

  static function at(text:String, index:Int, part:String):Bool
  {
    if (StringTools.fastCodeAt(text, index) != StringTools.fastCodeAt(part, 0)) return false;
    return part.length == 1 || text.substr(index, part.length) == part;
  }
}
