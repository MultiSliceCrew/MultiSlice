package funkin.ui.debug.script;

import funkin.ui.debug.script.ScriptTemplates.ScriptLanguage;
import funkin.ui.haxeui.components.editors.code.CodeHighlighter.CodeToken;
import funkin.ui.haxeui.components.editors.code.CodeLanguage;

typedef ScriptProblem =
{
  var line:Int;
  var message:String;
  var warning:Bool;
}

class ScriptChecker
{
  static final LINE:EReg = ~/:(\d+):\s*(.*)/s;

  static final IMPORT:EReg = ~/import "([^"]+)"/;

  static final PYTHON_LINE:EReg = ~/line (\d+)/;

  public static function unsupported(language:ScriptLanguage):Null<String>
  {
    #if !FEATURE_MULTISCRIPT
    if (language == MULTISCRIPT) return 'MultiScript scripts can not be checked on this platform.';
    #end
    #if !FEATURE_LUA
    if (language != HSCRIPT && language != MULTISCRIPT) return '$language scripts can not be checked on this platform.';
    #end
    return null;
  }

  public static function check(name:String, text:String, language:ScriptLanguage):Array<ScriptProblem>
  {
    if (unsupported(language) != null || StringTools.trim(text).length == 0) return [];
    return switch (language)
    {
      case HSCRIPT: checkHScript(name, text);
      case MULTISCRIPT: checkMultiScript(name, text);
      default: checkLua(name, text, language);
    };
  }

  static function checkHScript(name:String, text:String):Array<ScriptProblem>
  {
    try
    {
      final parser = new polymod.hscript._internal.Parser();
      parser.allowTypes = true;
      parser.allowMetadata = true;
      parser.allowJSON = true;
      parser.parseModule(text, name);
      return [
        for (issue in polymod.hscript.ScriptLinter.lintModule(text, name))
          {line: issue.line > 0 ? issue.line : importLine(text, issue.message), message: issue.message + (issue.hint != null ? ' (${issue.hint})' : ''), warning: issue.severity != ERROR}
      ];
    }
    catch (e:polymod.hscript._internal.Expr.Error)
    {
      return [{line: #if hscriptPos e.line #else 0 #end, message: clean(Std.string(e)), warning: false}];
    }
    catch (e:Dynamic)
    {
      return [{line: 0, message: Std.string(e), warning: false}];
    }
  }

  static function importLine(text:String, message:String):Int
  {
    if (!IMPORT.match(message)) return 0;
    final name:String = IMPORT.matched(1);
    final pattern:EReg = new EReg('^\\s*import\\s+(?:.*[.\\s])?' + EReg.escape(name) + '\\s*;', '');
    for (index => line in text.split('\n')) if (pattern.match(line)) return index + 1;
    return 0;
  }

  static function checkMultiScript(name:String, text:String):Array<ScriptProblem>
  {
    #if FEATURE_MULTISCRIPT
    try
    {
      multiscript.MultiScript.parse(text, name);
      return [
        for (message in funkin.modding.multiscript.MultiScriptManager.lint(text, name))
          {line: message.line, message: message.message, warning: message.severity != 'error'}
      ];
    }
    catch (e:multiscript.MSError)
    {
      return [{line: e.line, message: e.reason, warning: false}];
    }
    #else
    return [];
    #end
  }

  static function checkLua(name:String, text:String, language:ScriptLanguage):Array<ScriptProblem>
  {
    final result:Array<ScriptProblem> = [];
    #if FEATURE_LUA
    final error:Null<String> = try funkin.modding.lua.LuaScript.checkSyntax(name, text) catch (e:Dynamic) Std.string(e);
    if (error != null)
    {
      result.push({line: lineOf(error), message: clean(error), warning: false});
      return result;
    }
    #end
    if (language == LUA || language == LUAU) findUnknownCalls(text, language, result);
    return result;
  }

  static function findUnknownCalls(text:String, language:ScriptLanguage, result:Array<ScriptProblem>):Void
  {
    final syntax:CodeLanguage = language == LUAU ? CodeLanguage.LUAU : CodeLanguage.LUA;
    final tokens:Array<CodeToken> = syntax.tokenize(text);
    final own:Map<String, Bool> = [];
    final names:EReg = ~/\b(?:function\s+|local\s+(?:function\s+)?)([A-Za-z_]\w*)|\b([A-Za-z_]\w*)\s*=[^=]/;
    var from:Int = 0;
    while (names.matchSub(text, from))
    {
      final found:Null<String> = names.matched(1) ?? names.matched(2);
      if (found != null) own.set(found, true);
      final position = names.matchedPos();
      from = position.pos + Std.int(Math.max(1, position.len - 1));
    }
    final parameters:EReg = ~/\bfunction\b[^()\n]*\(([^()]*)\)|\blocal\s+([\w ,]+)|\bfor\s+([\w ,]+)\s+in\b/;
    from = 0;
    while (parameters.matchSub(text, from))
    {
      final list:Null<String> = parameters.matched(1) ?? parameters.matched(2) ?? parameters.matched(3);
      if (list != null) for (part in list.split(',')) own.set(StringTools.trim(part.split(':')[0]), true);
      final position = parameters.matchedPos();
      from = position.pos + Std.int(Math.max(1, position.len));
    }
    var line:Int = 1;
    var counted:Int = 0;
    for (token in tokens)
    {
      if (token.kind != FUNCTION) continue;
      var before:Int = token.start - 1;
      while (before >= 0 && StringTools.fastCodeAt(text, before) == ' '.code) before--;
      final previous:Int = before < 0 ? 0 : StringTools.fastCodeAt(text, before);
      if (previous == '.'.code || previous == ':'.code) continue;
      final name:String = text.substring(token.start, token.end);
      if (own.exists(name) || ScriptApi.exists(name)) continue;
      final close:Null<String> = ScriptApi.closest(name);
      if (close == null) continue;
      while (counted < token.start)
      {
        if (StringTools.fastCodeAt(text, counted) == '\n'.code) line++;
        counted++;
      }
      result.push({line: line, message: '$name is not a function of the game. Did you mean $close?', warning: true});
    }
  }

  public static function lineOf(message:String):Int
  {
    if (LINE.match(message)) return Std.parseInt(LINE.matched(1)) ?? 0;
    return PYTHON_LINE.match(message) ? Std.parseInt(PYTHON_LINE.matched(1)) ?? 0 : 0;
  }

  static function clean(message:String):String
  {
    final text:String = StringTools.trim(message);
    final rest:String = LINE.match(text) ? StringTools.trim(LINE.matched(2)) : text;
    return StringTools.replace(rest.length == 0 ? text : rest, '\n', ' ');
  }
}
