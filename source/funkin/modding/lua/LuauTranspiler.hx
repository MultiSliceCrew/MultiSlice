package funkin.modding.lua;

using StringTools;

private enum abstract TokenKind(Int)
{
  var Space = 0;
  var Comment = 1;
  var Name = 2;
  var Number = 3;
  var Str = 4;
  var Interp = 5;
  var Symbol = 6;
}

private typedef Token =
{
  var kind:TokenKind;
  var text:String;
  var before:String;
  var after:String;
  var removed:Bool;
  var replace:Null<String>;
}

private typedef Block =
{
  var kind:String;
  var openIndex:Int;
  var label:Int;
}

class LuauTranspiler
{
  static final SYMBOLS:Array<String> = [
    '...', '//=', '..=', '::', '->', '==', '~=', '<=', '>=', '+=', '-=', '*=', '/=', '%=', '^=', '..', '//', '+', '-', '*', '/', '%', '^', '#', '&', '~',
    '|', '<', '>', '=', '(', ')', '{', '}', '[', ']', ';', ':', ',', '.', '?', '@', '!'
  ];

  static final STATEMENT_KEYWORDS:Array<String> = [
    'end', 'else', 'elseif', 'until', 'local', 'return', 'function', 'if', 'for', 'while', 'repeat', 'do', 'break', 'continue', 'goto'
  ];

  static final EXPRESSION_PREFIX:Array<String> = [
    '=', '(', ',', '{', '[', 'return', '..', '+', '-', '*', '/', '//', '%', '^', '==', '~=', '<', '>', '<=', '>=', 'and', 'or', 'not', 'then', 'else',
    'do', '#', '+=', '-=', '*=', '/=', '//=', '%=', '^=', '..='
  ];

  public static final PRELUDE:String = '
local __luau_unpack = table.unpack or unpack
if table.find == nil then
  function table.find(t, value, init)
    for i = init or 1, #t do
      if t[i] == value then return i end
    end
    return nil
  end
end
if table.clear == nil then
  function table.clear(t)
    for k in pairs(t) do t[k] = nil end
  end
end
if table.create == nil then
  function table.create(count, value)
    local t = {}
    for i = 1, count do t[i] = value end
    return t
  end
end
if string.split == nil then
  function string.split(s, sep)
    sep = sep or ","
    local result = {}
    if sep == "" then
      for i = 1, #s do result[#result + 1] = s:sub(i, i) end
      return result
    end
    local start = 1
    while true do
      local a, b = string.find(s, sep, start, true)
      if a == nil then
        result[#result + 1] = s:sub(start)
        break
      end
      result[#result + 1] = s:sub(start, a - 1)
      start = b + 1
    end
    return result
  end
end
if math.clamp == nil then
  function math.clamp(x, lo, hi) return math.max(lo, math.min(hi, x)) end
end
if math.round == nil then
  function math.round(x) return math.floor(x + 0.5) end
end
if math.sign == nil then
  function math.sign(x) if x > 0 then return 1 elseif x < 0 then return -1 end return 0 end
end
if typeof == nil then typeof = type end
if warn == nil then warn = print end
if unpack == nil then unpack = __luau_unpack end
';

  public static function convert(source:String):String
  {
    final tokens:Array<Token> = tokenize(source);
    final sig:Array<Int> = [];
    for (i in 0...tokens.length)
    {
      if (tokens[i].kind != Space && tokens[i].kind != Comment) sig.push(i);
    }

    removeTypeDeclarations(tokens, sig);
    removeAnnotations(tokens, sig);
    convertFloorDivision(tokens, sig);
    convertCompoundAssignments(tokens, sig);
    convertIfExpressions(tokens, sig);
    convertContinue(tokens, sig);

    final buf:StringBuf = new StringBuf();
    for (token in tokens)
    {
      buf.add(token.before);
      if (!token.removed)
      {
        if (token.replace != null) buf.add(token.replace);
        else if (token.kind == Interp) buf.add(convertInterpolation(token.text));
        else if (token.kind == Number) buf.add(convertNumber(token.text));
        else
          buf.add(token.text);
      }
      buf.add(token.after);
    }
    return buf.toString();
  }

  static function makeToken(kind:TokenKind, text:String):Token
  {
    return {
      kind: kind,
      text: text,
      before: '',
      after: '',
      removed: false,
      replace: null
    };
  }

  static function isNameStart(c:Int):Bool
  {
    return (c >= 'a'.code && c <= 'z'.code) || (c >= 'A'.code && c <= 'Z'.code) || c == '_'.code || c >= 128;
  }

  static function isNamePart(c:Int):Bool
  {
    return isNameStart(c) || (c >= '0'.code && c <= '9'.code);
  }

  static function isDigit(c:Int):Bool
  {
    return c >= '0'.code && c <= '9'.code;
  }

  static function longBracketLevel(source:String, i:Int):Int
  {
    if (source.fastCodeAt(i) != '['.code) return -1;
    var j:Int = i + 1;
    var level:Int = 0;
    while (j < source.length && source.fastCodeAt(j) == '='.code)
    {
      level++;
      j++;
    }
    return (j < source.length && source.fastCodeAt(j) == '['.code) ? level : -1;
  }

  static function findLongClose(source:String, from:Int, level:Int):Int
  {
    final close:String = ']' + [for (_ in 0...level) '='].join('') + ']';
    final index:Int = source.indexOf(close, from);
    return index < 0 ? source.length : index + close.length;
  }

  static function tokenize(source:String):Array<Token>
  {
    final tokens:Array<Token> = [];
    var i:Int = 0;
    final length:Int = source.length;
    while (i < length)
    {
      final c:Int = source.fastCodeAt(i);
      final start:Int = i;
      if (c == ' '.code || c == '\t'.code || c == '\n'.code || c == '\r'.code)
      {
        while (i < length)
        {
          final d:Int = source.fastCodeAt(i);
          if (d != ' '.code && d != '\t'.code && d != '\n'.code && d != '\r'.code) break;
          i++;
        }
        tokens.push(makeToken(Space, source.substring(start, i)));
      }
      else if (c == '-'.code && i + 1 < length && source.fastCodeAt(i + 1) == '-'.code)
      {
        final level:Int = (i + 2 < length) ? longBracketLevel(source, i + 2) : -1;
        if (level >= 0)
        {
          i = findLongClose(source, i + 2, level);
        }
        else
        {
          while (i < length && source.fastCodeAt(i) != '\n'.code) i++;
        }
        tokens.push(makeToken(Comment, source.substring(start, i)));
      }
      else if (isNameStart(c))
      {
        while (i < length && isNamePart(source.fastCodeAt(i))) i++;
        tokens.push(makeToken(Name, source.substring(start, i)));
      }
      else if (isDigit(c) || (c == '.'.code && i + 1 < length && isDigit(source.fastCodeAt(i + 1))))
      {
        i++;
        while (i < length)
        {
          final d:Int = source.fastCodeAt(i);
          if (isNamePart(d) || d == '.'.code)
          {
            i++;
          }
          else if ((d == '+'.code || d == '-'.code) && (source.fastCodeAt(i - 1) == 'e'.code || source.fastCodeAt(i - 1) == 'E'.code)
            && !source.substring(start, i).toLowerCase().startsWith('0x'))
          {
            i++;
          }
          else
            break;
        }
        tokens.push(makeToken(Number, source.substring(start, i)));
      }
      else if (c == '"'.code || c == '\''.code || c == '`'.code)
      {
        i++;
        while (i < length)
        {
          final d:Int = source.fastCodeAt(i);
          if (d == '\\'.code)
          {
            i += 2;
            continue;
          }
          if (d == c)
          {
            i++;
            break;
          }
          if (c == '`'.code && d == '{'.code)
          {
            var depth:Int = 1;
            i++;
            while (i < length && depth > 0)
            {
              final e:Int = source.fastCodeAt(i);
              if (e == '{'.code) depth++;
              else if (e == '}'.code) depth--;
              else if (e == '"'.code || e == '\''.code)
              {
                i++;
                while (i < length && source.fastCodeAt(i) != e)
                {
                  if (source.fastCodeAt(i) == '\\'.code) i++;
                  i++;
                }
              }
              i++;
            }
            continue;
          }
          i++;
        }
        tokens.push(makeToken(c == '`'.code ? Interp : Str, source.substring(start, Std.int(Math.min(i, length)))));
      }
      else if (c == '['.code && longBracketLevel(source, i) >= 0)
      {
        i = findLongClose(source, i, longBracketLevel(source, i));
        tokens.push(makeToken(Str, source.substring(start, i)));
      }
      else
      {
        var matched:String = source.charAt(i);
        for (symbol in SYMBOLS)
        {
          if (source.substr(i, symbol.length) == symbol)
          {
            matched = symbol;
            break;
          }
        }
        i += matched.length;
        tokens.push(makeToken(Symbol, matched));
      }
    }
    return tokens;
  }

  static inline function text(tokens:Array<Token>, sig:Array<Int>, s:Int):String
  {
    return (s >= 0 && s < sig.length) ? tokens[sig[s]].text : '';
  }

  static function removeRange(tokens:Array<Token>, sig:Array<Int>, from:Int, to:Int):Void
  {
    if (from < 0 || to < from) return;
    for (i in sig[from]...sig[Std.int(Math.min(to, sig.length - 1))] + 1)
    {
      if (tokens[i].kind == Comment || tokens[i].kind == Space) continue;
      tokens[i].removed = true;
    }
  }

  static function skipBalanced(tokens:Array<Token>, sig:Array<Int>, s:Int, open:String, close:String):Int
  {
    var depth:Int = 0;
    var i:Int = s;
    while (i < sig.length)
    {
      final t:String = text(tokens, sig, i);
      if (t == open) depth++;
      else if (t == close)
      {
        depth--;
        if (depth == 0) return i;
      }
      i++;
    }
    return sig.length - 1;
  }

  static function parseTypeEnd(tokens:Array<Token>, sig:Array<Int>, s:Int):Int
  {
    var i:Int = s;
    if (text(tokens, sig, i) == '|' || text(tokens, sig, i) == '&') i++;
    while (i < sig.length)
    {
      final t:String = text(tokens, sig, i);
      var last:Int = i;
      if (t == '(')
      {
        last = skipBalanced(tokens, sig, i, '(', ')');
        if (text(tokens, sig, last + 1) == '->') last = parseTypeEnd(tokens, sig, last + 2);
      }
      else if (t == '{')
      {
        last = skipBalanced(tokens, sig, i, '{', '}');
      }
      else if (t == 'typeof' && text(tokens, sig, i + 1) == '(')
      {
        last = skipBalanced(tokens, sig, i + 1, '(', ')');
      }
      else if (t == '...')
      {
        last = (i + 1 < sig.length && tokens[sig[i + 1]].kind == Name) ? parseTypeEnd(tokens, sig, i + 1) : i;
      }
      else if (tokens[sig[i]].kind == Name || tokens[sig[i]].kind == Str)
      {
        last = i;
        while (text(tokens, sig, last + 1) == '.' && last + 2 < sig.length && tokens[sig[last + 2]].kind == Name) last += 2;
        if (text(tokens, sig, last + 1) == '<') last = skipBalanced(tokens, sig, last + 1, '<', '>');
      }
      else
      {
        return i - 1;
      }
      while (text(tokens, sig, last + 1) == '?') last++;
      final next:String = text(tokens, sig, last + 1);
      if (next == '|' || next == '&')
      {
        i = last + 2;
        continue;
      }
      return last;
    }
    return sig.length - 1;
  }

  static function isStatementStart(tokens:Array<Token>, sig:Array<Int>, s:Int):Bool
  {
    if (s == 0) return true;
    final previous:String = text(tokens, sig, s - 1);
    final kind:TokenKind = tokens[sig[s - 1]].kind;
    if (previous == ';' || previous == 'do' || previous == 'then' || previous == 'else' || previous == 'end' || previous == 'repeat') return true;
    if (kind == Name || kind == Number || kind == Str || kind == Interp || previous == ')' || previous == ']' || previous == '}') return true;
    return false;
  }

  static function removeTypeDeclarations(tokens:Array<Token>, sig:Array<Int>):Void
  {
    var s:Int = 0;
    while (s < sig.length)
    {
      var start:Int = s;
      var i:Int = s;
      if (text(tokens, sig, i) == 'export' && text(tokens, sig, i + 1) == 'type') i++;
      if (text(tokens, sig, i) == 'type'
        && tokens[sig[i]].kind == Name
        && i + 1 < sig.length
        && tokens[sig[i + 1]].kind == Name
        && (text(tokens, sig, i + 2) == '=' || text(tokens, sig, i + 2) == '<')
        && isStatementStart(tokens, sig, start))
      {
        var j:Int = i + 2;
        if (text(tokens, sig, j) == '<') j = skipBalanced(tokens, sig, j, '<', '>') + 1;
        if (text(tokens, sig, j) == '=')
        {
          final end:Int = parseTypeEnd(tokens, sig, j + 1);
          removeRange(tokens, sig, start, end);
          s = end + 1;
          continue;
        }
      }
      s++;
    }
  }

  static function removeAnnotations(tokens:Array<Token>, sig:Array<Int>):Void
  {
    var s:Int = 0;
    while (s < sig.length)
    {
      final t:String = text(tokens, sig, s);
      if (tokens[sig[s]].removed)
      {
        s++;
        continue;
      }
      if (t == 'local' && text(tokens, sig, s + 1) != 'function')
      {
        var i:Int = s + 1;
        while (i < sig.length && tokens[sig[i]].kind == Name)
        {
          if (text(tokens, sig, i + 1) == '<' && text(tokens, sig, i + 3) == '>') i += 3;
          if (text(tokens, sig, i + 1) == ':')
          {
            final end:Int = parseTypeEnd(tokens, sig, i + 2);
            removeRange(tokens, sig, i + 1, end);
            i = end;
          }
          if (text(tokens, sig, i + 1) == ',') i += 2;
          else
            break;
        }
      }
      else if (t == 'for')
      {
        var i:Int = s + 1;
        while (i < sig.length && tokens[sig[i]].kind == Name)
        {
          if (text(tokens, sig, i + 1) == ':')
          {
            final end:Int = parseTypeEnd(tokens, sig, i + 2);
            removeRange(tokens, sig, i + 1, end);
            i = end;
          }
          if (text(tokens, sig, i + 1) == ',') i += 2;
          else
            break;
        }
      }
      else if (t == 'function')
      {
        var i:Int = s + 1;
        while (i < sig.length && (tokens[sig[i]].kind == Name || text(tokens, sig, i) == '.' || text(tokens, sig, i) == ':')) i++;
        if (text(tokens, sig, i) == '<')
        {
          final end:Int = skipBalanced(tokens, sig, i, '<', '>');
          removeRange(tokens, sig, i, end);
          i = end + 1;
        }
        if (text(tokens, sig, i) == '(')
        {
          final close:Int = skipBalanced(tokens, sig, i, '(', ')');
          var j:Int = i + 1;
          while (j < close)
          {
            final param:String = text(tokens, sig, j);
            if ((tokens[sig[j]].kind == Name || param == '...') && text(tokens, sig, j + 1) == ':')
            {
              final end:Int = Std.int(Math.min(parseTypeEnd(tokens, sig, j + 2), close - 1));
              removeRange(tokens, sig, j + 1, end);
              j = end + 1;
              continue;
            }
            j++;
          }
          if (text(tokens, sig, close + 1) == ':')
          {
            final end:Int = parseTypeEnd(tokens, sig, close + 2);
            removeRange(tokens, sig, close + 1, end);
          }
        }
      }
      else if (t == '::')
      {
        final isLabel:Bool = s + 2 < sig.length && tokens[sig[s + 1]].kind == Name && text(tokens, sig, s + 2) == '::';
        if (isLabel)
        {
          s += 3;
          continue;
        }
        final end:Int = parseTypeEnd(tokens, sig, s + 1);
        removeRange(tokens, sig, s, end);
        s = end + 1;
        continue;
      }
      s++;
    }
  }

  static function findExpressionEnd(tokens:Array<Token>, sig:Array<Int>, from:Int):Int
  {
    var depth:Int = 0;
    var i:Int = from;
    while (i < sig.length)
    {
      final token:Token = tokens[sig[i]];
      final t:String = token.text;
      if (token.removed)
      {
        i++;
        continue;
      }
      if (t == '(' || t == '{' || t == '[') depth++;
      else if (t == ')' || t == '}' || t == ']')
      {
        if (depth == 0) return i - 1;
        depth--;
      }
      else if (depth == 0)
      {
        if (t == ';' || t == ',' || (token.kind == Name && STATEMENT_KEYWORDS.contains(t) && t != 'function' && i > from)) return i - 1;
        if (t == 'then' || t == 'do') return i - 1;
        if (i > from && hasNewlineBefore(tokens, sig[i]) && !continuesExpression(tokens, sig, i)) return i - 1;
      }
      i++;
    }
    return sig.length - 1;
  }

  static function hasNewlineBefore(tokens:Array<Token>, index:Int):Bool
  {
    var i:Int = index - 1;
    while (i >= 0 && (tokens[i].kind == Space || tokens[i].kind == Comment))
    {
      if (tokens[i].kind == Space && tokens[i].text.indexOf('\n') >= 0) return true;
      if (tokens[i].kind == Comment && tokens[i].text.startsWith('--') && !tokens[i].text.startsWith('--[')) return true;
      i--;
    }
    return false;
  }

  static function continuesExpression(tokens:Array<Token>, sig:Array<Int>, s:Int):Bool
  {
    final previous:String = text(tokens, sig, s - 1);
    final current:String = text(tokens, sig, s);
    final binary:Array<String> = ['+', '-', '*', '/', '//', '%', '^', '..', '==', '~=', '<', '>', '<=', '>=', 'and', 'or', '.', ':', '='];
    if (binary.contains(previous) || previous == 'not' || previous == '(' || previous == ',') return true;
    if (binary.contains(current) && current != '-' && current != '=') return true;
    return false;
  }

  static final LEFT_STOPS:Array<String> = [
    '+', '-', '..', '==', '~=', '<', '>', '<=', '>=', 'and', 'or', '=', ',', ';', 'not', '#', 'return', 'then', 'do', 'else', 'elseif', 'in', 'local',
    'until', 'if', 'while', 'function', 'repeat', 'end'
  ];

  static function isOperandEnd(tokens:Array<Token>, sig:Array<Int>, s:Int):Bool
  {
    if (s < 0 || s >= sig.length) return false;
    final token:Token = tokens[sig[s]];
    final t:String = token.text;
    if (token.kind == Name) return !LEFT_STOPS.contains(t);
    return token.kind == Number || token.kind == Str || token.kind == Interp || t == ')' || t == ']' || t == '}';
  }

  static function floorLeftStart(tokens:Array<Token>, sig:Array<Int>, s:Int):Int
  {
    var i:Int = s - 1;
    var depth:Int = 0;
    while (i >= 0)
    {
      final t:String = text(tokens, sig, i);
      final kind:TokenKind = tokens[sig[i]].kind;
      if (t == ')' || t == ']' || t == '}')
      {
        if (kind == Symbol) depth++;
      }
      else if (t == '(' || t == '[' || t == '{')
      {
        if (kind == Symbol)
        {
          if (depth == 0) return i + 1;
          depth--;
        }
      }
      else if (depth == 0)
      {
        if ((kind == Symbol || kind == Name) && LEFT_STOPS.contains(t))
        {
          if (t == '-' && i > 0 && !isOperandEnd(tokens, sig, i - 1)) return i;
          return i + 1;
        }
        if (isOperandEnd(tokens, sig, i) && i > 0 && isOperandEnd(tokens, sig, i - 1) && text(tokens, sig, i) != ')' && text(tokens, sig, i) != ']'
          && kind != Str && kind != Interp) return i;
      }
      i--;
    }
    return 0;
  }

  static function floorRightEnd(tokens:Array<Token>, sig:Array<Int>, s:Int):Int
  {
    var i:Int = s + 1;
    while (i < sig.length)
    {
      while (i < sig.length && ['-', '#', 'not'].contains(text(tokens, sig, i)))
        i++;
      if (i >= sig.length) return sig.length - 1;
      final t:String = text(tokens, sig, i);
      if (t == '(' || t == '{') i = skipGroup(tokens, sig, i);
      else if (t == 'function') return i;
      i++;
      while (i < sig.length)
      {
        final next:String = text(tokens, sig, i);
        final kind:TokenKind = tokens[sig[i]].kind;
        if ((next == '.' || next == ':') && i + 1 < sig.length)
        {
          i += 2;
          continue;
        }
        if (next == '[' || next == '(' || next == '{')
        {
          i = skipGroup(tokens, sig, i) + 1;
          continue;
        }
        if (kind == Str || kind == Interp)
        {
          i++;
          continue;
        }
        break;
      }
      if (text(tokens, sig, i) == '^')
      {
        i++;
        continue;
      }
      return i - 1;
    }
    return sig.length - 1;
  }

  static function skipGroup(tokens:Array<Token>, sig:Array<Int>, s:Int):Int
  {
    final open:String = text(tokens, sig, s);
    final close:String = open == '(' ? ')' : (open == '[' ? ']' : '}');
    var depth:Int = 0;
    var i:Int = s;
    while (i < sig.length)
    {
      final t:String = text(tokens, sig, i);
      if (tokens[sig[i]].kind == Symbol)
      {
        if (t == open) depth++;
        else if (t == close)
        {
          depth--;
          if (depth == 0) return i;
        }
      }
      i++;
    }
    return sig.length - 1;
  }

  static function convertFloorDivision(tokens:Array<Token>, sig:Array<Int>):Void
  {
    for (s in 0...sig.length)
    {
      final token:Token = tokens[sig[s]];
      if (token.kind != Symbol || token.text != '//' || token.removed) continue;
      final start:Int = floorLeftStart(tokens, sig, s);
      final end:Int = floorRightEnd(tokens, sig, s);
      if (start >= s || end <= s) continue;
      tokens[sig[start]].before = tokens[sig[start]].before + 'math.floor(';
      token.replace = '/';
      tokens[sig[end]].after = ')' + tokens[sig[end]].after;
    }
  }

  static function convertCompoundAssignments(tokens:Array<Token>, sig:Array<Int>):Void
  {
    final ops:Map<String, String> = [
      '+=' => '+',
      '-=' => '-',
      '*=' => '*',
      '/=' => '/',
      '//=' => '/',
      '%=' => '%',
      '^=' => '^',
      '..=' => '..'
    ];
    for (s in 0...sig.length)
    {
      final token:Token = tokens[sig[s]];
      final op:Null<String> = ops.get(token.text);
      if (op == null || token.kind != Symbol) continue;

      var start:Int = s - 1;
      var depth:Int = 0;
      while (start >= 0)
      {
        final t:String = text(tokens, sig, start);
        if (t == ']' || t == ')') depth++;
        else if (t == '[' || t == '(')
        {
          depth--;
        }
        else if (depth == 0)
        {
          final kind:TokenKind = tokens[sig[start]].kind;
          if (!(kind == Name && !STATEMENT_KEYWORDS.contains(t)) && t != '.' && t != ':') break;
          if (kind == Name && start > 0)
          {
            final before:String = text(tokens, sig, start - 1);
            if (before != '.' && before != ':' && before != ']' && before != ')') break;
          }
        }
        start--;
      }
      start = Std.int(Math.max(0, start));
      if (text(tokens, sig, start) == ';' || STATEMENT_KEYWORDS.contains(text(tokens, sig, start)) && tokens[sig[start]].kind == Name
        && text(tokens, sig, start) != text(tokens, sig, s - 1)) start++;
      if (start >= s) continue;

      final lvalue:StringBuf = new StringBuf();
      for (i in sig[start]...sig[s])
      {
        if (tokens[i].kind == Comment) continue;
        lvalue.add(tokens[i].text);
      }
      final end:Int = findExpressionEnd(tokens, sig, s + 1);
      if (token.text == '//=')
      {
        token.replace = '= math.floor(' + StringTools.trim(lvalue.toString()) + ' / (';
        tokens[sig[end]].after = '))' + tokens[sig[end]].after;
        continue;
      }
      token.replace = '= ' + StringTools.trim(lvalue.toString()) + ' $op (';
      tokens[sig[end]].after = ')' + tokens[sig[end]].after;
    }
  }

  static function convertIfExpressions(tokens:Array<Token>, sig:Array<Int>):Void
  {
    var s:Int = sig.length - 1;
    while (s >= 0)
    {
      if (text(tokens, sig, s) == 'if' && tokens[sig[s]].kind == Name && s > 0 && !tokens[sig[s]].removed)
      {
        final previous:String = text(tokens, sig, s - 1);
        if (EXPRESSION_PREFIX.contains(previous) && previous != 'then' && previous != 'else' && previous != 'do')
        {
          convertIfExpression(tokens, sig, s);
        }
      }
      s--;
    }
  }

  static function convertIfExpression(tokens:Array<Token>, sig:Array<Int>, s:Int):Void
  {
    var depth:Int = 0;
    var i:Int = s + 1;
    var lastBranch:Int = -1;
    while (i < sig.length)
    {
      final t:String = text(tokens, sig, i);
      if (t == '(' || t == '{' || t == '[') depth++;
      else if (t == ')' || t == '}' || t == ']') depth--;
      else if (depth == 0 && (t == 'then' || t == 'else'))
      {
        tokens[sig[i]].after = ' return ' + tokens[sig[i]].after;
        if (t == 'else')
        {
          lastBranch = i;
          break;
        }
      }
      i++;
    }
    if (lastBranch < 0) return;
    final end:Int = findExpressionEnd(tokens, sig, lastBranch + 1);
    tokens[sig[s]].before = tokens[sig[s]].before + '(function() ';
    tokens[sig[end]].after = ' end end)()' + tokens[sig[end]].after;
  }

  static function convertContinue(tokens:Array<Token>, sig:Array<Int>):Void
  {
    final stack:Array<Block> = [];
    final loops:Array<{block:Block, closeIndex:Int}> = [];
    final used:Map<Int, Bool> = [];
    var pendingLoop:Bool = false;
    var nextLabel:Int = 0;
    var parenDepth:Int = 0;

    for (s in 0...sig.length)
    {
      final token:Token = tokens[sig[s]];
      if (token.removed) continue;
      final t:String = token.text;
      if (token.kind == Symbol)
      {
        if (t == '(' || t == '[' || t == '{') parenDepth++;
        else if (t == ')' || t == ']' || t == '}') parenDepth--;
        continue;
      }
      if (token.kind != Name) continue;
      switch (t)
      {
        case 'for' | 'while':
          pendingLoop = true;
        case 'do':
          if (pendingLoop)
          {
            pendingLoop = false;
            stack.push({kind: 'loop', openIndex: s, label: nextLabel++});
          }
          else
            stack.push({kind: 'do', openIndex: s, label: -1});
        case 'repeat':
          stack.push({kind: 'repeat', openIndex: s, label: nextLabel++});
        case 'function':
          stack.push({kind: 'function', openIndex: s, label: -1});
        case 'if':
          if (s > 0 && EXPRESSION_PREFIX.contains(text(tokens, sig, s - 1)) && text(tokens, sig, s - 1) != 'then'
            && text(tokens, sig, s - 1) != 'else' && text(tokens, sig, s - 1) != 'do') continue;
          stack.push({kind: 'if', openIndex: s, label: -1});
        case 'end' | 'until':
          final block:Null<Block> = stack.pop();
          if (block != null && used.exists(block.label) && (block.kind == 'loop' || block.kind == 'repeat'))
          {
            tokens[sig[block.openIndex]].after = ' do' + tokens[sig[block.openIndex]].after;
            token.before = ' end ::__continue_${block.label}:: ' + token.before;
          }
        case 'continue':
          final next:String = text(tokens, sig, s + 1);
          if (next == '(' || next == '=' || next == '.' || next == '[' || next == ':') continue;
          var target:Null<Block> = null;
          var k:Int = stack.length - 1;
          while (k >= 0)
          {
            if (stack[k].kind == 'function') break;
            if (stack[k].kind == 'loop' || stack[k].kind == 'repeat')
            {
              target = stack[k];
              break;
            }
            k--;
          }
          if (target == null) continue;
          used.set(target.label, true);
          token.replace = 'goto __continue_${target.label}';
        default:
      }
    }
  }

  static function convertNumber(value:String):String
  {
    var result:String = value.replace('_', '');
    if (result.length > 2 && (result.startsWith('0b') || result.startsWith('0B')))
    {
      var number:Float = 0;
      for (i in 2...result.length) number = number * 2 + (result.charAt(i) == '1' ? 1 : 0);
      return Std.string(Std.int(number));
    }
    return result;
  }

  static function convertInterpolation(raw:String):String
  {
    final body:String = raw.substring(1, raw.length - 1);
    final parts:Array<String> = [];
    var literal:StringBuf = new StringBuf();
    var i:Int = 0;
    while (i < body.length)
    {
      final c:Int = body.fastCodeAt(i);
      if (c == '\\'.code && i + 1 < body.length)
      {
        final n:String = body.charAt(i + 1);
        if (n == '`' || n == '{' || n == '}') literal.add(n);
        else
          literal.add('\\' + n);
        i += 2;
        continue;
      }
      if (c == '{'.code)
      {
        var depth:Int = 1;
        var j:Int = i + 1;
        while (j < body.length && depth > 0)
        {
          final d:Int = body.fastCodeAt(j);
          if (d == '{'.code) depth++;
          else if (d == '}'.code) depth--;
          if (depth > 0) j++;
        }
        if (literal.length > 0) parts.push(quote(literal.toString()));
        literal = new StringBuf();
        final expression:String = convert('__luau_expr = ' + body.substring(i + 1, j));
        parts.push('tostring(' + StringTools.trim(expression.substr('__luau_expr = '.length)) + ')');
        i = j + 1;
        continue;
      }
      if (c == '"'.code) literal.add('\\"');
      else if (c == '\n'.code) literal.add('\\n');
      else
        literal.add(String.fromCharCode(c));
      i++;
    }
    if (literal.length > 0 || parts.length == 0) parts.push(quote(literal.toString()));
    return '(' + parts.join(' .. ') + ')';
  }

  static inline function quote(value:String):String
  {
    return '"' + value + '"';
  }
}
