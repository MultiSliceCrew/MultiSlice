package funkin.ui.debug.script;

#if FEATURE_HAXEUI
import funkin.ui.debug.script.ScriptChecker.ScriptProblem;
import funkin.ui.debug.script.ScriptTemplates.ScriptLanguage;
import funkin.ui.haxeui.components.editors.code.CodeArea;
import funkin.ui.haxeui.components.editors.code.CodeLanguage;

class ScriptDocument
{
  public var name:String;

  public var assetId:Null<String> = null;

  public var path:Null<String> = null;

  public var suggestedPath:Null<String> = null;

  public var language:ScriptLanguage;

  public var state:CodeState;

  public var savedText:String;

  public var neverSaved:Bool = false;

  public var fromGame:Bool = false;

  public var problems:Array<ScriptProblem> = [];

  public var text(get, never):String;

  public var dirty(get, never):Bool;

  public var syntax(get, never):CodeLanguage;

  public function new(name:String, content:String)
  {
    this.name = name;
    language = ScriptLanguage.fromPath(name);
    state = CodeArea.newState(content, language == PYTHON ? '    ' : '  ');
    savedText = text;
  }

  public function rename(name:String):Void
  {
    this.name = name;
    language = ScriptLanguage.fromPath(name);
  }

  function get_text():String
  {
    return state.history[state.historyIndex].text;
  }

  function get_dirty():Bool
  {
    return neverSaved || text != savedText;
  }

  function get_syntax():CodeLanguage
  {
    return syntaxOf(language);
  }

  public static function syntaxOf(language:ScriptLanguage):CodeLanguage
  {
    return switch (language)
    {
      case LUA: CodeLanguage.LUA;
      case LUAU: CodeLanguage.LUAU;
      case LUAJ: CodeLanguage.LUAJ;
      case MULTISCRIPT: CodeLanguage.MULTISCRIPT;
      case PYTHON: CodeLanguage.PYTHON;
      case JAVASCRIPT: CodeLanguage.JAVASCRIPT;
      default: CodeLanguage.HAXE;
    };
  }

  public static function isLua(language:ScriptLanguage):Bool
  {
    return language == LUA || language == LUAU || language == LUAJ;
  }

  public static function usesApi(language:ScriptLanguage):Bool
  {
    return isLua(language) || language == PYTHON || language == JAVASCRIPT;
  }
}
#end
