package funkin.ui.debug.script;

#if FEATURE_HAXEUI
import flixel.input.keyboard.FlxKey;
import funkin.data.character.CharacterRegistry;
import funkin.data.event.SongEventRegistry;
import funkin.data.notestyle.NoteStyleRegistry;
import funkin.play.modchart.ModchartData;
import funkin.ui.debug.script.ScriptApi.ScriptFunction;
import funkin.ui.debug.script.ScriptTemplates.ScriptLanguage;
import funkin.ui.haxeui.components.editors.code.CodeHighlighter;
import funkin.ui.haxeui.components.editors.code.CodeHighlighter.CodeTokenKind;
import funkin.ui.haxeui.components.editors.code.CodeLanguage;

enum abstract SuggestionKind(Int) to Int
{
  var WORD = 0;
  var KEYWORD = 1;
  var FUNCTION = 2;
  var CALLBACK = 3;
  var TYPE = 4;
  var FIELD = 5;
  var VALUE = 6;
}

typedef ScriptSuggestion =
{
  var text:String;
  var detail:String;
  var insert:String;
  var back:Int;
  var kind:SuggestionKind;
}

typedef SuggestionList =
{
  var from:Int;
  var to:Int;
  var items:Array<ScriptSuggestion>;
}

typedef CallContext =
{
  var name:String;
  var argument:Int;
  var quoteStart:Int;
}

class ScriptCompletion
{
  static final MAX_ITEMS:Int = 80;

  static final MAX_LOOK_BACK:Int = 1200;

  static final CAMERAS:Array<String> = ['game', 'hud', 'other'];

  static final CHARACTERS:Array<String> = ['boyfriend', 'dad', 'gf'];

  static final OBJECTS:Array<String> = ['boyfriend', 'dad', 'gf', 'healthBar', 'iconP1', 'iconP2', 'scoreText', 'camGame', 'camHUD'];

  static final CONTROLS:Array<String> = ['left', 'down', 'up', 'right', 'accept', 'back', 'pause', 'reset'];

  static final FIELDS:Array<String> = [
    'boyfriend.x', 'boyfriend.y', 'boyfriend.alpha', 'dad.x', 'dad.y', 'dad.alpha', 'gf.x', 'gf.y', 'gf.alpha', 'camGame.zoom', 'camGame.angle',
    'camHUD.zoom', 'camHUD.angle', 'camHUD.alpha', 'camHUD.visible', 'healthBar.visible', 'iconP1.visible', 'iconP2.visible', 'scoreText.visible',
    'defaultCamZoom', 'cameraSpeed', 'health', 'songScore', 'inCutscene'
  ];

  static final BLENDS:Array<String> = ['add', 'alpha', 'darken', 'difference', 'erase', 'hardlight', 'invert', 'layer', 'lighten', 'multiply', 'normal', 'overlay', 'screen', 'subtract'];

  static final files:Map<String, Array<String>> = [];

  static var eases:Null<Array<String>> = null;

  public static function forget():Void
  {
    files.clear();
  }

  public static function suggest(text:String, caret:Int, language:ScriptLanguage, syntax:CodeLanguage, insideText:Bool, forced:Bool):Null<SuggestionList>
  {
    if (insideText || quoteBefore(text, caret))
    {
      if (!ScriptDocument.usesApi(language)) return null;
      final call:Null<CallContext> = callAt(text, caret);
      if (call == null || call.quoteStart < 0) return null;
      final from:Int = call.quoteStart + 1;
      final typed:String = text.substring(from, caret);
      if (typed.contains('\n')) return null;
      return filter([for (value in valuesFor(call, text)) make(value, '', value, 0, VALUE)], typed, from, endOfValue(text, caret));
    }

    var from:Int = caret;
    while (from > 0 && CodeHighlighter.isWord(StringTools.fastCodeAt(text, from - 1))) from--;
    final typed:String = text.substring(from, caret);
    if (typed.length > 0 && CodeHighlighter.isDigit(StringTools.fastCodeAt(typed, 0))) return null;
    final previous:Int = from > 0 ? StringTools.fastCodeAt(text, from - 1) : 0;
    if (previous == '.'.code)
    {
      final chain:Array<String> = chainBefore(text, from - 1);
      if (chain.length == 0 || language == LUA || language == LUAU || language == PYTHON) return null;
      return filter([for (field in ScriptClasses.membersOf(chain, text)) make(field, '', field, 0, FIELD)], typed, from, caret);
    }
    if (typed.length == 0 && !forced) return null;
    if (typed.length == 1 && !forced) return null;
    if (!forced && syntax.words.get(typed) == CodeTokenKind.KEYWORD) return null;
    return filter(words(text, from, language, syntax), typed, from, caret);
  }

  static function make(text:String, detail:String, insert:String, back:Int, kind:SuggestionKind):ScriptSuggestion
  {
    return {
      text: text,
      detail: detail,
      insert: insert,
      back: back,
      kind: kind
    };
  }

  static function filter(items:Array<ScriptSuggestion>, typed:String, from:Int, to:Int):Null<SuggestionList>
  {
    final query:String = typed.toLowerCase();
    final starts:Array<ScriptSuggestion> = [];
    final contains:Array<ScriptSuggestion> = [];
    final loose:Array<ScriptSuggestion> = [];
    for (item in items)
    {
      final name:String = item.text.toLowerCase();
      if (query.length == 0 || name.startsWith(query)) starts.push(item);
      else if (name.indexOf(query) > 0) contains.push(item);
      else if (query.length > 2 && follows(name, query)) loose.push(item);
    }
    final order = (a:ScriptSuggestion, b:ScriptSuggestion) -> a.text.length - b.text.length;
    if (query.length > 0)
    {
      haxe.ds.ArraySort.sort(starts, order);
      haxe.ds.ArraySort.sort(contains, order);
    }
    final found:Array<ScriptSuggestion> = starts.concat(contains).concat(loose);
    if (found.length == 0) return null;
    if (found.length == 1 && found[0].text == typed && found[0].kind != FUNCTION && found[0].kind != CALLBACK) return null;
    if (found.length > MAX_ITEMS) found.resize(MAX_ITEMS);
    return {from: from, to: to, items: found};
  }

  static function follows(name:String, query:String):Bool
  {
    if (name.charAt(0) != query.charAt(0)) return false;
    var at:Int = 0;
    for (i in 0...query.length)
    {
      at = name.indexOf(query.charAt(i), at);
      if (at < 0) return false;
      at++;
    }
    return true;
  }

  static function words(text:String, from:Int, language:ScriptLanguage, syntax:CodeLanguage):Array<ScriptSuggestion>
  {
    final result:Array<ScriptSuggestion> = [];
    final seen:Map<String, Bool> = [];
    final push = (item:ScriptSuggestion) ->
    {
      if (seen.exists(item.text)) return;
      seen.set(item.text, true);
      result.push(item);
    };
    final lineStart:Int = from == 0 ? 0 : text.lastIndexOf('\n', from - 1) + 1;
    final before:String = StringTools.trim(text.substring(lineStart, from));

    if (before == '' || before == 'function' || before == 'local function' || before == 'fun' || before == 'def' || before.endsWith('override') || before.endsWith('override function'))
      for (callback in callbacks(language, before)) push(callback);
    if (ScriptDocument.usesApi(language))
    {
      final called:Bool = hasCall(text, from);
      for (entry in ScriptApi.functions)
      {
        final empty:Bool = entry.args.length == 0;
        push(make(entry.name, '(${entry.args.join(', ')})', called ? entry.name : '${entry.name}()', called || empty ? 0 : 1, FUNCTION));
      }
    }
    for (name in syntax.options.keywords) push(make(name, '', name, 0, KEYWORD));
    for (list in [syntax.options.types, syntax.options.builtins]) if (list != null) for (name in list) push(make(name, '', name, 0, WORD));
    if (syntax.options.capitalTypes == true) for (name => path in ScriptClasses.names()) push(make(name, path, name, 0, TYPE));
    if (language == HSCRIPT) for (name in ScriptClasses.baseMethods(text)) push(make(name, '', name, 0, FIELD));

    final own:EReg = ~/[A-Za-z_]\w{2,}/;
    var at:Int = 0;
    while (own.matchSub(text, at))
    {
      final position = own.matchedPos();
      at = position.pos + position.len;
      if (position.pos == from) continue;
      push(make(own.matched(0), '', own.matched(0), 0, WORD));
    }
    return result;
  }

  static function hasCall(text:String, from:Int):Bool
  {
    var at:Int = from;
    while (at < text.length && CodeHighlighter.isWord(StringTools.fastCodeAt(text, at))) at++;
    return at < text.length && StringTools.fastCodeAt(text, at) == '('.code;
  }

  static function callbacks(language:ScriptLanguage, before:String):Array<ScriptSuggestion>
  {
    final names:Array<{name:String, args:String}> = switch (language)
    {
      case HSCRIPT: [for (callback in ScriptTemplates.HSCRIPT_CALLBACKS) {name: callback.name, args: 'event:${callback.event}'}];
      case MULTISCRIPT: ScriptTemplates.MULTISCRIPT_CALLBACKS;
      default: ScriptTemplates.CALLBACK_LIST_LUA;
    };
    final result:Array<ScriptSuggestion> = [];
    for (callback in names)
    {
      var insert:String = '${callback.name}(${callback.args})';
      final whole:Bool = before == '';
      var back:Int = 0;
      switch (language)
      {
        case HSCRIPT:
          insert = (whole ? 'override function ' : (before.endsWith('override') ? 'function ' : '')) + insert + '\n  {\n    super.${callback.name}(event);\n    \n  }';
          back = 4;
        case PYTHON:
          insert = (whole ? 'def ' : '') + insert + ':\n    ';
        case MULTISCRIPT:
          insert = (whole ? 'fun ' : '') + insert + ' {\n  \n}';
          back = 2;
        case JAVASCRIPT:
          insert = (whole ? 'function ' : '') + insert + ' {\n  \n}';
          back = 2;
        default:
          insert = (whole ? 'function ' : '') + insert + '\n  \nend';
          back = 4;
      }
      result.push(make(callback.name, '(${callback.args})', insert, back, CALLBACK));
    }
    return result;
  }

  static function chainBefore(text:String, dot:Int):Array<String>
  {
    final result:Array<String> = [];
    var end:Int = dot;
    while (end > 0)
    {
      var start:Int = end;
      while (start > 0 && CodeHighlighter.isWord(StringTools.fastCodeAt(text, start - 1))) start--;
      if (start == end) return [];
      result.unshift(text.substring(start, end));
      if (start == 0 || StringTools.fastCodeAt(text, start - 1) != '.'.code) break;
      end = start - 1;
    }
    return result;
  }

  static function quoteBefore(text:String, caret:Int):Bool
  {
    return caret > 0 && '"\''.indexOf(text.charAt(caret - 1)) >= 0 && caret < text.length && text.charAt(caret) == text.charAt(caret - 1);
  }

  static function endOfValue(text:String, caret:Int):Int
  {
    var end:Int = caret;
    while (end < text.length && '"\'\n,)'.indexOf(text.charAt(end)) < 0) end++;
    return end < text.length && '"\''.indexOf(text.charAt(end)) >= 0 ? end : caret;
  }

  public static function callAt(text:String, caret:Int):Null<CallContext>
  {
    final least:Int = Std.int(Math.max(0, caret - MAX_LOOK_BACK));
    final lineStart:Int = caret == 0 ? 0 : text.lastIndexOf('\n', caret - 1) + 1;
    var quote:Int = 0;
    var quoteStart:Int = -1;
    for (i in lineStart...caret)
    {
      final code:Int = StringTools.fastCodeAt(text, i);
      if (quote == 0 && (code == '"'.code || code == "'".code))
      {
        quote = code;
        quoteStart = i;
      }
      else if (quote != 0 && code == quote && StringTools.fastCodeAt(text, i - 1) != '\\'.code)
      {
        quote = 0;
        quoteStart = -1;
      }
    }
    var depth:Int = 0;
    var argument:Int = 0;
    var i:Int = (quoteStart >= 0 ? quoteStart : caret) - 1;
    var skip:Int = 0;
    while (i >= least)
    {
      final code:Int = StringTools.fastCodeAt(text, i);
      if (skip != 0)
      {
        if (code == skip) skip = 0;
      }
      else
        switch (code)
        {
          case '"'.code | "'".code: skip = code;
          case ')'.code | ']'.code | '}'.code: depth++;
          case '['.code | '{'.code:
            if (depth == 0) return null;
            depth--;
          case ','.code: if (depth == 0) argument++;
          case ';'.code: return null;
          case '('.code:
            if (depth == 0)
            {
              var start:Int = i;
              while (start > 0 && CodeHighlighter.isWord(StringTools.fastCodeAt(text, start - 1))) start--;
              if (start == i) return null;
              return {name: text.substring(start, i), argument: argument, quoteStart: quoteStart};
            }
            depth--;
          default:
        }
      i--;
    }
    return null;
  }

  static function valuesFor(call:CallContext, text:String):Array<String>
  {
    final entry:Null<ScriptFunction> = ScriptApi.find(call.name);
    if (entry == null || call.argument >= entry.args.length) return [];
    final argument:String = entry.args[call.argument];
    return switch (argument)
    {
      case 'variable' | 'path' if (call.name.contains('Property') || call.name.contains('Method') || call.name == 'getObject'):
        call.name.contains('FromClass') ? [] : tags(text).concat(FIELDS).concat(ScriptClasses.fieldsOf('funkin.play.PlayState', true));
      case 'className': ScriptClasses.PATHS;
      case 'object' | 'object1' | 'object2' | 'other': tags(text).concat(OBJECTS);
      case 'tag': tags(text);
      case 'camera': CAMERAS;
      case 'ease': easeNames();
      case 'image' | 'images': assets('images/', ['png', 'astc']);
      case 'sound': assets('sounds/', ['ogg', 'mp3', 'wav']);
      case 'music': assets('music/', ['ogg', 'mp3', 'wav']);
      case 'video': assets('videos/', ['mp4', 'webm']);
      case 'font': assets('fonts/', ['ttf', 'otf'], true);
      case 'shader': assets('shaders/', ['frag']);
      case 'state': ['MainMenuState', 'FreeplayState', 'StoryMenuState', 'OptionsState', 'TitleState', 'PlayState'];
      case 'side' | 'target' if (entry.category != 'Characters and notes'): ['player', 'opponent', 'both'];
      case 'side': ['player', 'opponent', 'both'];
      case 'target': CHARACTERS;
      case 'type' if (entry.category == 'Characters and notes'): CHARACTERS;
      case 'character': call.name == 'changeCharacter' || call.name == 'precacheCharacter' || call.name == 'addCharacterToList' ? CharacterRegistry.instance.listEntryIds() : CHARACTERS;
      case 'style': NoteStyleRegistry.instance.listEntryIds();
      case 'blend': BLENDS;
      case 'alignment': ['left', 'center', 'right'];
      case 'axis': ['x', 'y', 'xy'];
      case 'key': [for (name in FlxKey.fromStringMap.keys()) name];
      case 'callback' | 'functionName': [for (callback in ScriptTemplates.CALLBACK_LIST_LUA) callback.name];
      case 'name':
        switch (call.name)
        {
          case 'triggerEvent': SongEventRegistry.listEventIds();
          case 'keyJustPressed' | 'keyPressed' | 'keyReleased': CONTROLS;
          case 'initLuaShader': assets('shaders/', ['frag']);
          case 'setModifier' | 'tweenModifier' | 'getModifier' | 'addModchartEvent': ModchartData.MODIFIERS;
          case 'precacheImage': assets('images/', ['png', 'astc']);
          case 'precacheSound': assets('sounds/', ['ogg', 'mp3', 'wav']);
          case 'precacheMusic': assets('music/', ['ogg', 'mp3', 'wav']);
          default: [];
        }
      default: [];
    };
  }

  static function tags(text:String):Array<String>
  {
    final result:Array<String> = [];
    final pattern:EReg = ~/\b(?:make\w*|createInstance|runTimer|playSound)\(\s*["']([^"'\n]+)["']/;
    var at:Int = 0;
    while (pattern.matchSub(text, at))
    {
      final position = pattern.matchedPos();
      at = position.pos + position.len;
      final tag:String = pattern.matched(1);
      if (result.indexOf(tag) < 0) result.push(tag);
    }
    return result;
  }

  static function easeNames():Array<String>
  {
    final ready:Null<Array<String>> = eases;
    if (ready != null) return ready;
    final result:Array<String> = [];
    for (family in ['back', 'bounce', 'circ', 'cube', 'elastic', 'expo', 'quad', 'quart', 'quint', 'sine', 'smootherStep', 'smoothStep'])
      for (side in ['In', 'Out', 'InOut']) result.push(family + side);
    result.unshift('linear');
    eases = result;
    return result;
  }

  static function assets(folder:String, extensions:Array<String>, keepExtension:Bool = false):Array<String>
  {
    final known:Null<Array<String>> = files.get(folder);
    if (known != null) return known;
    final found:Map<String, Bool> = [];
    for (id in openfl.utils.Assets.list())
    {
      final at:Int = id.indexOf('/$folder');
      if (at < 0) continue;
      final extension:String = haxe.io.Path.extension(id).toLowerCase();
      if (extensions.indexOf(extension) < 0) continue;
      final name:String = id.substr(at + folder.length + 1);
      found.set(keepExtension ? name : name.substr(0, name.length - extension.length - 1), true);
    }
    final result:Array<String> = [for (name in found.keys()) name];
    result.sort((a, b) -> a < b ? -1 : 1);
    files.set(folder, result);
    return result;
  }

  public static function hint(text:String, caret:Int, language:ScriptLanguage):Null<{name:String, args:Array<String>, argument:Int}>
  {
    if (!ScriptDocument.usesApi(language)) return null;
    final call:Null<CallContext> = callAt(text, caret);
    if (call == null) return null;
    final entry:Null<ScriptFunction> = ScriptApi.find(call.name);
    if (entry == null || entry.args.length == 0 || entry.args[0] == '...') return null;
    return {name: entry.name, args: entry.args, argument: call.argument};
  }
}
#end
