package funkin.ui.debug.script;

import funkin.ui.debug.script.ScriptTemplates.ScriptLanguage;

typedef OutlineEntry =
{
  var name:String;
  var args:String;
  var line:Int;
  var depth:Int;
  var isClass:Bool;
  var kind:String;
}

class ScriptOutline
{
  static final HAXE_FUNCTION:EReg = ~/^\s*(?:(?:override|public|private|static|inline|dynamic|final)\s+)*function\s+(\w+)\s*(?:<[^>]*>)?\(([^)]*)/;

  static final HAXE_TYPE:EReg = ~/^\s*(?:(?:private|final|scripted|@\S+)\s+)*(class|enum\s+abstract|abstract|enum|typedef|interface)\s+(\w+)/;

  static final LUA_FUNCTION:EReg = ~/^\s*(?:local\s+)?function\s+([\w.:]+)\s*\(([^)]*)|^\s*(?:local\s+)?([\w.]+)\s*=\s*function\s*\(([^)]*)/;

  static final LUA_TYPE:EReg = ~/^\s*(?:class|enum)\s+(\w+)|^\s*(?:local\s+)?(\w+)\s*=\s*class\(/;

  static final SCRIPT_FUNCTION:EReg = ~/^\s*(?:static\s+)?(?:fun|function)\s+(\w+)\s*\(([^)]*)|^\s*(?:export\s+)?(?:const|let|var)\s+(\w+)\s*=\s*(?:function\s*)?\(([^)]*)\)\s*(?:=>|\{)/;

  static final SCRIPT_TYPE:EReg = ~/^\s*(?:export\s+)?class\s+(\w+)/;

  static final PYTHON_FUNCTION:EReg = ~/^\s*(?:async\s+)?def\s+(\w+)\s*\(([^)]*)/;

  static final PYTHON_TYPE:EReg = ~/^\s*class\s+(\w+)/;

  public static function read(text:String, language:ScriptLanguage):Array<OutlineEntry>
  {
    final functions:EReg = switch (language)
    {
      case LUA | LUAU | LUAJ: LUA_FUNCTION;
      case PYTHON: PYTHON_FUNCTION;
      case MULTISCRIPT | JAVASCRIPT: SCRIPT_FUNCTION;
      default: HAXE_FUNCTION;
    };
    final types:EReg = switch (language)
    {
      case LUA | LUAU | LUAJ: LUA_TYPE;
      case PYTHON: PYTHON_TYPE;
      case MULTISCRIPT | JAVASCRIPT: SCRIPT_TYPE;
      default: HAXE_TYPE;
    };
    final result:Array<OutlineEntry> = [];
    var inside:Bool = false;
    for (index => line in text.split('\n'))
    {
      if (types.match(line))
      {
        final haxe:Bool = types == HAXE_TYPE;
        final name:Null<String> = haxe ? group(types, 2) : group(types, 1) ?? group(types, 2);
        if (name == null) continue;
        inside = true;
        result.push({name: name, args: '', line: index + 1, depth: 0, isClass: true, kind: haxe ? group(types, 1) ?? 'class' : 'class'});
      }
      else if (functions.match(line))
      {
        final name:Null<String> = group(functions, 1) ?? group(functions, 3);
        if (name == null) continue;
        final args:String = group(functions, 2) ?? group(functions, 4) ?? '';
        final indented:Bool = line.charAt(0) == ' ' || line.charAt(0) == '\t';
        result.push({name: name, args: StringTools.trim(args), line: index + 1, depth: inside && indented ? 1 : 0, isClass: false, kind: 'function'});
      }
    }
    return result;
  }

  static function group(pattern:EReg, index:Int):Null<String>
  {
    return try pattern.matched(index) catch (e:Dynamic) null;
  }
}
