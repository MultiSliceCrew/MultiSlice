package funkin.ui.debug.script;

#if FEATURE_HAXEUI
import flixel.text.FlxInputText;
import flixel.util.FlxColor;
import funkin.graphics.FunkinCamera;
import funkin.input.Cursor;
import funkin.ui.debug.EditorUI;
import funkin.ui.debug.script.ScriptTemplates.ScriptLanguage;
import funkin.ui.haxeui.components.editors.code.CodeArea;
import funkin.ui.transition.Transition;
import funkin.util.file.FileUtil;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.TextArea;
import haxe.ui.components.TextField;
import haxe.ui.containers.ListView;
import haxe.ui.containers.VBox;
import haxe.ui.focus.FocusManager;
import openfl.net.FileFilter;

class ScriptEditorState extends UIState
{
  static final PANEL_WIDTH:Int = 330;

  static final CONSOLE_HEIGHT:Int = 140;

  static final MAX_CONSOLE_LINES:Int = 200;

  static final DIRTY_CHECK_INTERVAL:Float = 0.4;

  static final FILTERS:Array<String> = ['All', 'HScript', 'Lua', 'Luau', 'LuaJ', 'MultiScript'];

  static final FILE_FILTER_SCRIPTS:FileFilter = new FileFilter('Scripts', '*.hxc;*.hx;*.hxs;*.hscript;*.lua;*.luau;*.luaj;*.luajx;*.luajxx;*.luajg;*.luajgx;*.ms');

  static final AI_LANGUAGES:Array<String> = ['Current', 'HScript', 'Lua', 'Luau', 'LuaJ', 'MultiScript'];

  var aiPrompt:TextArea;

  var aiLanguage:DropDown;

  var aiExamples:DropDown;

  var camUI:FunkinCamera;

  var allScripts:Array<String> = [];

  var visibleScripts:Array<String> = [];

  var searchField:TextField;

  var filterDropDown:DropDown;

  var fileList:ListView;

  var templateDropDown:DropDown;

  var templateIdField:TextField;

  var titleLabel:Label;

  var editor:TextArea;

  var consoleArea:TextArea;

  var findField:TextField;

  var replaceField:TextField;

  var lineField:TextField;

  var snippetDropDown:DropDown;

  var statusLabel:Label;

  var cursorLabel:Label;

  var consoleLines:Array<String> = [];

  var fileName:String = 'script.hxc';

  var assetId:Null<String> = null;

  var diskPath:Null<String> = null;

  var language:ScriptLanguage = HSCRIPT;

  var savedText:String = '';

  var dirty:Bool = false;

  var dirtyTimer:Float = 0;

  var searchIndex:Int = 0;

  var lastSearch:String = '';

  override public function create():Void
  {
    camUI = new FunkinCamera('scriptUI');
    camUI.bgColor = 0xFF15151D;
    FlxG.cameras.reset(camUI);

    super.create();
    root.cameras = [camUI];

    buildBrowser();
    buildEditor();

    #if FEATURE_TOUCH_CONTROLS
    addBackButton(FlxG.width - 230, FlxG.height - 160, FlxColor.WHITE, exitEditor, 0.5);
    #end

    Cursor.show();
    refreshScripts();
    newFromTemplate();
    log('Ready. Open a script from the list, open one from disk or start from a template.');
  }

  function buildBrowser():Void
  {
    final built = EditorUI.panel(PANEL_WIDTH, FlxG.height);
    built.scroll.cameras = [camUI];
    add(built.scroll);
    final panel:VBox = built.content;

    panel.addComponent(EditorUI.title('Script Editor'));

    panel.addComponent(EditorUI.title('Scripts in the game and mods'));
    searchField = EditorUI.textField('', 'Search...');
    searchField.onChange = _ -> applyFilter();
    panel.addComponent(searchField);
    filterDropDown = EditorUI.dropDown(FILTERS);
    filterDropDown.onChange = _ -> applyFilter();
    panel.addComponent(EditorUI.labeled('Type', filterDropDown, 60));

    fileList = new ListView();
    fileList.percentWidth = 100;
    fileList.height = 300;
    fileList.onChange = _ ->
    {
      final index:Int = fileList.selectedIndex;
      if (index < 0 || index >= visibleScripts.length) return;
      final id:String = visibleScripts[index];
      if (id == assetId) return;
      haxe.ui.Toolkit.callLater(() -> openAsset(id));
    };
    panel.addComponent(fileList);

    final listButtons = EditorUI.row();
    listButtons.addComponent(EditorUI.button('Refresh', refreshScripts));
    listButtons.addComponent(EditorUI.button('Open from Disk', openFromDisk));
    panel.addComponent(listButtons);

    panel.addComponent(EditorUI.title('New Script'));
    templateDropDown = EditorUI.dropDown(ScriptTemplates.NAMES);
    panel.addComponent(templateDropDown);
    templateIdField = EditorUI.textField('my-song', 'Song, stage or character id');
    panel.addComponent(EditorUI.labeled('Id', templateIdField, 60));
    panel.addComponent(EditorUI.button('Create from Template', newFromTemplate));

    panel.addComponent(EditorUI.title(funkin.ui.debug.script.ai.SliceAI.NAME));
    panel.addComponent(EditorUI.wrapLabel('Describe what the script should do, in English or Portuguese. Quote image, sound, text and character names.'));
    aiPrompt = new TextArea();
    aiPrompt.percentWidth = 100;
    aiPrompt.height = 90;
    aiPrompt.placeholder = 'Every 2 beats zoom the camera...';
    panel.addComponent(aiPrompt);
    aiLanguage = EditorUI.dropDown(AI_LANGUAGES);
    panel.addComponent(EditorUI.labeled('Language', aiLanguage, 80));
    aiExamples = EditorUI.dropDown(['Examples...'].concat(funkin.ui.debug.script.ai.SliceAI.EXAMPLES));
    aiExamples.onChange = _ ->
    {
      final index:Int = aiExamples.selectedIndex;
      if (index > 0) aiPrompt.text = funkin.ui.debug.script.ai.SliceAI.EXAMPLES[index - 1];
    };
    panel.addComponent(aiExamples);
    panel.addComponent(EditorUI.button('Generate Script', generateWithAI));

    panel.addComponent(EditorUI.title('Shortcuts'));
    panel.addComponent(EditorUI.wrapLabel('Ctrl+S save, Ctrl+Shift+S save as, F7 check, F8 run Lua or MultiScript, Ctrl+F find next, Ctrl+G go to line, Esc leave the editor (when not typing).'));
  }

  function buildEditor():Void
  {
    final area:VBox = new VBox();
    area.width = FlxG.width - PANEL_WIDTH;
    area.height = FlxG.height;
    area.customStyle.paddingLeft = 8;
    area.customStyle.paddingRight = 8;
    area.customStyle.paddingTop = 8;
    area.cameras = [camUI];
    add(area);
    area.x = PANEL_WIDTH;
    area.y = 0;

    final toolbar = EditorUI.row();
    titleLabel = EditorUI.label('');
    titleLabel.customStyle.fontBold = true;
    titleLabel.customStyle.fontSize = 15;
    toolbar.addComponent(titleLabel);
    toolbar.addComponent(EditorUI.button('Save', save));
    toolbar.addComponent(EditorUI.button('Save As', saveAs));
    toolbar.addComponent(EditorUI.button('Check', checkSyntax));
    toolbar.addComponent(EditorUI.button('Run', runLua));
    toolbar.addComponent(EditorUI.button('Copy', () -> lime.system.Clipboard.text = editor.text ?? ''));
    toolbar.addComponent(EditorUI.button('Exit', exitEditor));
    area.addComponent(toolbar);

    final tools = EditorUI.row();
    findField = new TextField();
    findField.width = 170;
    findField.placeholder = 'Find';
    tools.addComponent(findField);
    tools.addComponent(EditorUI.button('Next', findNext));
    replaceField = new TextField();
    replaceField.width = 150;
    replaceField.placeholder = 'Replace with';
    tools.addComponent(replaceField);
    tools.addComponent(EditorUI.button('Replace', replaceCurrent));
    tools.addComponent(EditorUI.button('All', replaceAll));
    lineField = new TextField();
    lineField.width = 60;
    lineField.placeholder = 'Line';
    tools.addComponent(lineField);
    tools.addComponent(EditorUI.button('Go', goToLine));
    snippetDropDown = new DropDown();
    snippetDropDown.width = 170;
    tools.addComponent(snippetDropDown);
    tools.addComponent(EditorUI.button('Insert', insertSnippet));
    area.addComponent(tools);

    editor = new TextArea();
    editor.percentWidth = 100;
    editor.height = FlxG.height - CONSOLE_HEIGHT - 120;
    editor.wrap = false;
    editor.customStyle.fontName = CodeArea.FONT;
    editor.customStyle.fontSize = 15;
    area.addComponent(editor);

    final statusRow = EditorUI.row();
    cursorLabel = EditorUI.label('', 190);
    statusRow.addComponent(cursorLabel);
    statusLabel = EditorUI.label('');
    statusRow.addComponent(statusLabel);
    area.addComponent(statusRow);

    consoleArea = new TextArea();
    consoleArea.percentWidth = 100;
    consoleArea.height = CONSOLE_HEIGHT;
    consoleArea.customStyle.fontName = CodeArea.FONT;
    consoleArea.customStyle.fontSize = 13;
    consoleArea.autoScrollToBottom = true;
    area.addComponent(consoleArea);
  }

  function refreshScripts():Void
  {
    final found:Map<String, Bool> = [];
    for (id in openfl.utils.Assets.list())
    {
      final lower:String = id.toLowerCase();
      var matches:Bool = false;
      for (extension in ScriptTemplates.EXTENSIONS)
      {
        if (lower.endsWith(extension)) matches = true;
      }
      if (matches) found.set(id, true);
    }
    allScripts = EditorUI.sorted([for (id in found.keys()) id]);
    applyFilter();
    setStatus('${allScripts.length} scripts found.');
  }

  function applyFilter():Void
  {
    final search:String = (searchField.text ?? '').toLowerCase();
    final filter:String = EditorUI.selectedId(filterDropDown, 'All');
    visibleScripts = [];
    for (id in allScripts)
    {
      if (search.length > 0 && !id.toLowerCase().contains(search)) continue;
      if (filter != 'All' && (ScriptLanguage.fromPath(id) : String) != filter) continue;
      visibleScripts.push(id);
    }
    fileList.dataSource.clear();
    for (id in visibleScripts) fileList.dataSource.add({text: shortName(id)});
  }

  function shortName(id:String):String
  {
    final colon:Int = id.indexOf(':');
    final clean:String = colon >= 0 ? id.substr(colon + 1) : id;
    return clean.startsWith('assets/') ? clean.substr(7) : clean;
  }

  function openAsset(id:String):Void
  {
    if (!confirmDiscard()) return;
    try
    {
      final text:String = openfl.utils.Assets.getText(id);
      assetId = id;
      diskPath = resolveDiskPath(id);
      setDocument(haxe.io.Path.withoutDirectory(shortName(id)), text);
      log('Opened ${shortName(id)}' + (diskPath != null ? ' ($diskPath)' : ' (read-only asset, use Save As)'));
    }
    catch (e:Dynamic)
    {
      log('Could not open $id: $e');
    }
  }

  function resolveDiskPath(id:String):Null<String>
  {
    #if sys
    try
    {
      final path:Null<String> = openfl.utils.Assets.getPath(id);
      if (path != null && sys.FileSystem.exists(path) && !sys.FileSystem.isDirectory(path)) return path;
    }
    catch (e:Dynamic) {}
    #end
    return null;
  }

  function openFromDisk():Void
  {
    if (!confirmDiscard()) return;
    FileUtil.browseForFile('Open Script', [FILE_FILTER_SCRIPTS], function(file:funkin.util.file.FileUtil.SelectedFileData):Void
    {
      final text:Null<String> = file?.bytes?.toString();
      if (text == null)
      {
        log('Could not read that file.');
        return;
      }
      assetId = null;
      diskPath = file.fullPath;
      setDocument(file.name, text);
      log('Opened ${file.name}');
    });
  }

  function newFromTemplate():Void
  {
    if (!confirmDiscard()) return;
    final name:String = EditorUI.selectedId(templateDropDown, ScriptTemplates.NAMES[0]);
    final id:String = (templateIdField.text ?? '').trim();
    final safeId:String = id.length > 0 ? id : 'my-song';
    final templateLanguage:ScriptLanguage = ScriptTemplates.language(name);
    assetId = null;
    diskPath = null;
    final prefix:String = templateLanguage == HSCRIPT ? ScriptTemplates.toClassName(safeId) : safeId;
    setDocument('$prefix.${ScriptTemplates.extensionOf(name)}', ScriptTemplates.get(name, safeId));
    savedText = '';
    dirty = true;
    refreshTitle();
  }

  function generateWithAI():Void
  {
    final prompt:String = (aiPrompt.text ?? '').trim();
    if (prompt.length == 0)
    {
      log('Write what the script should do first.');
      return;
    }
    final choice:String = EditorUI.selectedId(aiLanguage, 'Current');
    final target:ScriptLanguage = switch (choice)
    {
      case 'HScript': HSCRIPT;
      case 'Lua': LUA;
      case 'Luau': LUAU;
      case 'LuaJ': LUAJ;
      case 'MultiScript': MULTISCRIPT;
      default: language;
    }
    final id:String = (templateIdField.text ?? '').trim();
    final result = funkin.ui.debug.script.ai.SliceAI.generate(prompt, target, id.length > 0 ? id : 'ai-script');
    if (!result.understood)
    {
      log('${funkin.ui.debug.script.ai.SliceAI.NAME} could not find anything to do in that request. Try words like zoom, shake, flash, sprite, text, move, fade, health, sound, wave or spin, with a moment like every beat, on note hit or when the song starts.');
      return;
    }
    if (!confirmDiscard())
    {
      log('Press Generate Script again to replace the unsaved document.');
      return;
    }
    assetId = null;
    diskPath = null;
    setDocument(result.fileName, result.code);
    savedText = '';
    dirty = true;
    refreshTitle();
    log('${funkin.ui.debug.script.ai.SliceAI.NAME} generated ${result.fileName}:');
    for (line in result.summary) log('  - $line');
  }

  var pendingDiscard:Bool = false;

  function confirmDiscard():Bool
  {
    if (!dirty || pendingDiscard)
    {
      pendingDiscard = false;
      return true;
    }
    pendingDiscard = true;
    setStatus('Unsaved changes! Repeat the action to discard them.');
    haxe.Timer.delay(() -> pendingDiscard = false, 3000);
    return false;
  }

  function setDocument(name:String, text:String):Void
  {
    fileName = name;
    language = ScriptLanguage.fromPath(name);
    editor.text = text;
    savedText = text;
    dirty = false;
    searchIndex = 0;
    EditorUI.setItems(snippetDropDown, ScriptTemplates.snippetNames(language));
    refreshTitle();
    setStatus('${countLines(text)} lines, ${language}.');
  }

  function refreshTitle():Void
  {
    titleLabel.text = '${dirty ? '* ' : ''}$fileName  [$language]';
  }

  function currentText():String
  {
    return editor.text ?? '';
  }

  function inputText():Null<FlxInputText>
  {
    try
    {
      @:privateAccess
      return editor.getTextInput().tf;
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  function save():Void
  {
    final path:Null<String> = diskPath;
    #if sys
    if (path != null)
    {
      try
      {
        FileUtil.writeStringToPath(path, currentText(), Force);
        markSaved();
        log('Saved $path');
        return;
      }
      catch (e:Dynamic)
      {
        log('Could not write $path: $e');
      }
    }
    #end
    saveAs();
  }

  function saveAs():Void
  {
    final text:String = currentText();
    final bytes:haxe.io.Bytes = haxe.io.Bytes.ofString(text);
    FileUtil.saveFile('Save Script', bytes, [FILE_FILTER_SCRIPTS], function(path:String):Void
    {
      diskPath = path;
      fileName = haxe.io.Path.withoutDirectory(path);
      language = ScriptLanguage.fromPath(fileName);
      savedText = text;
      markSaved();
      log('Saved $path');
    }, null, fileName);
  }

  function markSaved():Void
  {
    savedText = currentText();
    dirty = false;
    refreshTitle();
  }

  function checkSyntax():Bool
  {
    final text:String = currentText();
    if (language == MULTISCRIPT)
    {
      #if FEATURE_MULTISCRIPT
      try
      {
        multiscript.MultiScript.parse(text, fileName);
        final messages = funkin.modding.multiscript.MultiScriptManager.lint(text, fileName);
        for (message in messages)
          log('line ${message.line}: ${message.severity}: ${message.message}');
        if (messages.length == 0) log('No problems found in $fileName.');
        return !Lambda.exists(messages, message -> message.severity == 'error');
      }
      catch (e:multiscript.MSError)
      {
        reportError(e.reason, e.line);
        return false;
      }
      #else
      log('MultiScript is not enabled on this platform.');
      return false;
      #end
    }

    if (language == HSCRIPT)
    {
      try
      {
        final parser = new polymod.hscript._internal.Parser();
        parser.allowTypes = true;
        parser.allowMetadata = true;
        parser.allowJSON = true;
        parser.parseModule(text, fileName);
        final issues = polymod.hscript.ScriptLinter.lintModule(text, fileName);
        for (issue in issues)
          log('line ${issue.line}: ${issue.severity}: ${issue.message}' + (issue.hint != null ? ' (${issue.hint})' : ''));
        if (issues.length == 0) log('No problems found in $fileName.');
        return !Lambda.exists(issues, issue -> issue.severity == ERROR);
      }
      catch (e:polymod.hscript._internal.Expr.Error)
      {
        reportError(Std.string(e), #if hscriptPos e.line #else -1 #end);
        return false;
      }
      catch (e:Dynamic)
      {
        log('Error: $e');
        return false;
      }
    }

    #if FEATURE_LUA
    final error:Null<String> = funkin.modding.lua.LuaScript.checkSyntax(fileName, text);
    if (error == null)
    {
      log('No syntax errors found in $fileName.');
      return true;
    }
    reportError(error, extractLuaLine(error));
    return false;
    #else
    log('Lua support is not enabled on this platform.');
    return false;
    #end
  }

  function extractLuaLine(message:String):Int
  {
    final pattern:EReg = ~/:(\d+):/;
    if (pattern.match(message)) return Std.parseInt(pattern.matched(1)) ?? -1;
    final python:EReg = ~/line (\d+)/;
    return python.match(message) ? Std.parseInt(python.matched(1)) ?? -1 : -1;
  }

  function reportError(message:String, line:Int):Void
  {
    log('ERROR: $message');
    if (line <= 0) return;
    final lines:Array<String> = currentText().split('\n');
    if (line - 1 < lines.length) log('  $line | ${lines[line - 1].trim()}');
    moveToLine(line);
  }

  function runLua():Void
  {
    if (language == MULTISCRIPT)
    {
      runMultiScript();
      return;
    }
    #if FEATURE_LUA
    if (language == HSCRIPT)
    {
      log('Only Lua, Luau, LuaJ, Python and JavaScript scripts can run inside the editor. HScript can be checked with Check.');
      return;
    }
    if (!checkSyntax()) return;
    final previousHandler = funkin.modding.lua.LuaScript.onError;
    funkin.modding.lua.LuaScript.onError = (_, text) -> log('ERROR: $text');
    log('--- running $fileName ---');
    final script = new funkin.modding.lua.LuaScript(fileName, currentText(), function(target):Void
    {
      target.set('version', Constants.VERSION);
      target.set('engine', funkin.modding.MultiSlice.ENGINE_NAME);
      target.set('platform', funkin.modding.MultiSlice.getPlatform());
      target.set('mobile', funkin.modding.MultiSlice.isMobile());
      target.set('luau', language == LUAU);
      target.set('songId', 'editor');
      target.set('songName', 'Editor');
      target.set('screenWidth', FlxG.width);
      target.set('screenHeight', FlxG.height);
      target.set('curBeat', 0);
      target.set('curStep', 0);
      target.addCallback('print', args -> printArgs(args));
      target.addCallback('debugPrint', args -> printArgs(args));
      for (name in ScriptTemplates.API_FUNCTION_NAMES)
      {
        target.addCallback(name, function(args:Array<Dynamic>):Dynamic
        {
          log('  > $name(${[for (arg in args) formatValue(arg)].join(', ')})');
          return null;
        });
      }
    });
    if (!script.closed)
    {
      for (callback in ['onCreate', 'onCreatePost', 'onSongStart'])
      {
        if (script.exists(callback))
        {
          log('calling $callback()');
          script.call(callback, []);
        }
      }
      if (script.exists('onBeatHit'))
      {
        log('calling onBeatHit(0)');
        script.call('onBeatHit', [0]);
      }
      if (script.exists('onUpdate'))
      {
        log('calling onUpdate(0.016)');
        script.call('onUpdate', [1 / 60]);
      }
    }
    script.close();
    funkin.modding.lua.LuaScript.onError = previousHandler;
    log('--- finished ---');
    #else
    log('Lua support is not enabled on this platform.');
    #end
  }

  function runMultiScript():Void
  {
    #if FEATURE_MULTISCRIPT
    if (!checkSyntax()) return;
    log('--- running $fileName ---');
    try
    {
      final script:multiscript.MultiScript = multiscript.MultiScript.fromSource(currentText(), fileName);
      script.onPrint = text -> log(text);
      script.blockedTypes = funkin.modding.multiscript.MultiScriptManager.BLOCKED_TYPES;
      script.set('game', null);
      script.execute();
      for (callback in ['main', 'onCreate'])
      {
        if (script.exists(callback))
        {
          log('calling $callback()');
          final result:Dynamic = script.call(callback);
          if (result != null) log('= ' + script.runtime.stringify(result));
        }
      }
    }
    catch (e:multiscript.MSError)
    {
      reportError(e.reason, e.line);
    }
    catch (e:haxe.Exception)
    {
      log('ERROR: ${e.message}');
    }
    log('--- finished ---');
    #else
    log('MultiScript is not enabled on this platform.');
    #end
  }

  function printArgs(args:Array<Dynamic>):Dynamic
  {
    log([for (arg in args) Std.string(arg)].join('\t'));
    return null;
  }

  function formatValue(value:Dynamic):String
  {
    if (value == null) return 'nil';
    if (Std.isOfType(value, String)) return '"$value"';
    return Std.string(value);
  }

  function findNext():Void
  {
    final query:String = findField.text ?? '';
    if (query.length == 0) return;
    final text:String = currentText();
    if (query != lastSearch)
    {
      lastSearch = query;
      searchIndex = 0;
    }
    var index:Int = text.indexOf(query, searchIndex);
    if (index < 0) index = text.indexOf(query);
    if (index < 0)
    {
      setStatus('"$query" was not found.');
      return;
    }
    searchIndex = index + query.length;
    selectRange(index, index + query.length);
    setStatus('Found at line ${lineOf(text, index)} (${countOccurrences(text, query)} matches).');
  }

  function replaceCurrent():Void
  {
    final query:String = findField.text ?? '';
    if (query.length == 0) return;
    final input:Null<FlxInputText> = inputText();
    final text:String = currentText();
    if (input != null && input.selectionEndIndex > input.selectionBeginIndex
      && text.substring(input.selectionBeginIndex, input.selectionEndIndex) == query)
    {
      final begin:Int = input.selectionBeginIndex;
      final replacement:String = replaceField.text ?? '';
      editor.text = text.substr(0, begin) + replacement + text.substr(begin + query.length);
      searchIndex = begin + replacement.length;
    }
    findNext();
  }

  function replaceAll():Void
  {
    final query:String = findField.text ?? '';
    if (query.length == 0) return;
    final text:String = currentText();
    final count:Int = countOccurrences(text, query);
    if (count == 0)
    {
      setStatus('"$query" was not found.');
      return;
    }
    editor.text = text.split(query).join(replaceField.text ?? '');
    setStatus('Replaced $count matches.');
  }

  function goToLine():Void
  {
    final line:Null<Int> = Std.parseInt((lineField.text ?? '').trim());
    if (line == null) return;
    moveToLine(line);
  }

  function moveToLine(line:Int):Void
  {
    final text:String = currentText();
    final lines:Array<String> = text.split('\n');
    final target:Int = Std.int(Math.max(1, Math.min(lines.length, line)));
    var index:Int = 0;
    for (i in 0...target - 1) index += lines[i].length + 1;
    selectRange(index, index + lines[target - 1].length);
    setStatus('Line $target');
  }

  function selectRange(begin:Int, end:Int):Void
  {
    final input:Null<FlxInputText> = inputText();
    if (input == null) return;
    try
    {
      FocusManager.instance.focus = editor;
      input.setSelection(begin, end);
      input.caretIndex = end;
      final line:Int = lineOf(currentText(), begin);
      input.scrollV = Std.int(Math.max(1, line - 5));
      editor.getTextInput().vscrollPos = Math.max(0, line - 6);
    }
    catch (e:Dynamic) {}
  }

  function insertSnippet():Void
  {
    final name:String = EditorUI.selectedId(snippetDropDown, '');
    if (name.length == 0) return;
    final code:String = ScriptTemplates.snippet(language, name);
    if (code.length == 0) return;
    final text:String = currentText();
    if (language == HSCRIPT)
    {
      final closing:Int = text.lastIndexOf('}');
      if (closing < 0) editor.text = text + code;
      else
      {
        final before:String = text.substr(0, closing).rtrim();
        editor.text = before + '\n' + code + text.substr(closing);
      }
    }
    else
    {
      final input:Null<FlxInputText> = inputText();
      final caret:Int = input != null && FocusManager.instance.focus == editor ? input.caretIndex : text.length;
      final position:Int = Std.int(Math.max(0, Math.min(text.length, caret)));
      editor.text = text.substr(0, position) + code + text.substr(position);
    }
    setStatus('Inserted $name.');
  }

  function lineOf(text:String, index:Int):Int
  {
    var line:Int = 1;
    for (i in 0...Std.int(Math.min(index, text.length)))
    {
      if (StringTools.fastCodeAt(text, i) == '\n'.code) line++;
    }
    return line;
  }

  function countLines(text:String):Int
  {
    return text.length == 0 ? 0 : text.split('\n').length;
  }

  function countOccurrences(text:String, query:String):Int
  {
    return query.length == 0 ? 0 : text.split(query).length - 1;
  }

  function log(text:String):Void
  {
    for (line in text.split('\n')) consoleLines.push(line);
    while (consoleLines.length > MAX_CONSOLE_LINES) consoleLines.shift();
    if (consoleArea != null)
    {
      consoleArea.text = consoleLines.join('\n');
      consoleArea.scrollToBottom();
    }
  }

  function setStatus(text:String):Void
  {
    if (statusLabel != null) statusLabel.text = text;
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    dirtyTimer += elapsed;
    if (dirtyTimer >= DIRTY_CHECK_INTERVAL)
    {
      dirtyTimer = 0;
      final text:String = currentText();
      final nowDirty:Bool = text != savedText;
      if (nowDirty != dirty)
      {
        dirty = nowDirty;
        refreshTitle();
      }
      final input:Null<FlxInputText> = inputText();
      if (input != null)
      {
        final caret:Int = Std.int(Math.min(input.caretIndex, text.length));
        final line:Int = lineOf(text, caret);
        final lineStart:Int = text.lastIndexOf('\n', caret - 1) + 1;
        cursorLabel.text = 'Ln $line, Col ${caret - lineStart + 1} / ${countLines(text)}';
      }
    }

    final typing:Bool = FocusManager.instance.focus != null;
    final control:Bool = FlxG.keys.pressed.CONTROL;
    if (control && FlxG.keys.justPressed.S)
    {
      if (FlxG.keys.pressed.SHIFT) saveAs();
      else
        save();
    }
    if (control && FlxG.keys.justPressed.F) findNext();
    if (control && FlxG.keys.justPressed.G) goToLine();
    if (FlxG.keys.justPressed.F7) checkSyntax();
    if (FlxG.keys.justPressed.F8) runLua();
    if (!typing && FlxG.keys.justPressed.ESCAPE) exitEditor();
    #if android
    if (FlxG.android.justReleased.BACK) exitEditor();
    #end
  }

  function exitEditor():Void
  {
    if (!confirmDiscard()) return;
    funkin.ui.debug.DebugMenuState.leaveEditor();
  }
}
#end
