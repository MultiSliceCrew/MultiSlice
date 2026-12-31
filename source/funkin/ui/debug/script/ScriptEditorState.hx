package funkin.ui.debug.script;

#if FEATURE_HAXEUI
import flixel.input.FlxPointer;
import flixel.math.FlxPoint;
import flixel.text.FlxInputText;
import funkin.graphics.FunkinCamera;
import funkin.input.Cursor;
import funkin.ui.debug.EditorUI.EditorMenuItem;
import funkin.ui.debug.script.ScriptChecker.ScriptProblem;
import funkin.ui.debug.script.ScriptCompletion.ScriptSuggestion;
import funkin.ui.debug.script.ScriptCompletion.SuggestionList;
import funkin.ui.debug.script.ScriptFiles.ScriptModTarget;
import funkin.ui.debug.script.ScriptOutputPanel.OutputPage;
import funkin.ui.debug.script.ScriptOutputPanel.SearchHit;
import funkin.ui.debug.EditorPrompt.PromptItem;
import funkin.ui.debug.script.ScriptTemplates.ScriptLanguage;
import funkin.ui.haxeui.HaxeUITouch;
import funkin.ui.haxeui.components.editors.code.CodeArea;
import funkin.ui.haxeui.components.editors.code.CodeLanguage;
import funkin.util.file.FileUtil;
import funkin.util.mobile.DeviceSupport;
import haxe.io.Path;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.Label;
import haxe.ui.containers.HBox;
import haxe.ui.containers.VBox;
import haxe.ui.containers.dialogs.Dialogs;
import haxe.ui.containers.dialogs.MessageBox.MessageBoxType;
import haxe.ui.containers.menus.MenuBar;
import haxe.ui.core.Component;
import haxe.ui.focus.FocusManager;
import openfl.net.FileFilter;

typedef ScriptBackup =
{
  var name:String;
  var ?assetId:String;
  var ?path:String;
  var ?suggestedPath:String;
  var text:String;
}

class ScriptEditorState extends UIState
{
  static inline final MENU_HEIGHT:Int = 34;

  static inline final LEFT_WIDTH:Int = 280;

  static inline final RIGHT_WIDTH:Int = 280;

  static inline final OUTPUT_HEIGHT:Float = 170;

  static inline final STATUS_HEIGHT:Int = 26;

  static inline final CHECK_DELAY:Float = 0.7;

  static inline final BACKUP_DELAY:Float = 8;

  static inline final SEARCH_BATCH:Int = 12;

  static inline final MAX_HITS:Int = 400;

  static final BACKUP_PATH:String = 'backups/scripts.json';

  static final SCRIPTS:FileFilter = new FileFilter('Scripts', '*.hxc;*.hx;*.hxs;*.hscript;*.lua;*.luau;*.luaj;*.luajx;*.luajxx;*.luajg;*.luajgx;*.ms;*.py;*.js');

  static final WELCOME:String = 'Open a file from the left, or make one in New. Ctrl+Space suggests, Ctrl+P opens a file by its name.';

  static var documents:Array<ScriptDocument> = [];

  static var openIndex:Int = 0;

  static var codeSize:Int = 0;

  static var leftOpen:Bool = true;

  static var rightOpen:Bool = true;

  static var outputOpen:Bool = true;

  static var liveCheck:Bool = true;

  static var suggestions:Bool = true;

  static var pairs:Bool = true;

  public var current(get, never):ScriptDocument;

  var camUI:FunkinCamera;

  var menuBar:MenuBar;

  var toolbar:EditorToolbar;

  var tabs:ScriptTabs;

  var findBar:ScriptFindBar;

  var side:ScriptSidePanel;

  var info:ScriptInfoPanel;

  var output:ScriptOutputPanel;

  var codeBox:VBox;

  var code:CodeArea;

  var keyRow:ScriptKeyRow;

  var statusBar:HBox;

  var statusLabel:Label;

  var positionLabel:Label;

  var languageLabel:Label;

  var prompt:EditorPrompt;

  var popup:ScriptSuggestionBox;

  final point:FlxPoint = FlxPoint.get();

  var layoutWidth:Int = -1;

  var layoutHeight:Int = -1;

  var keyboardTop:Float = 0;

  var checkTimer:Float = -1;

  var backupTimer:Float = -1;

  var lastCaret:Int = -1;

  var lastChange:Float = -10;

  var editing:Bool = false;

  var searchQueue:Array<String> = [];

  var searchText:String = '';

  var hits:Array<SearchHit> = [];

  var shownPosition:String = '';

  function get_current():ScriptDocument
  {
    return documents[openIndex];
  }

  override public function create():Void
  {
    camUI = new FunkinCamera('scriptUI');
    camUI.bgColor = 0xFF1B1F29;
    FlxG.cameras.reset(camUI);

    super.create();
    funkin.util.plugins.ReloadAssetsDebugPlugin.keepKeys(this);
    root.cameras = [camUI];
    root.scrollFactor.set();

    if (codeSize == 0) codeSize = HaxeUITouch.touchSized ? 17 : 15;

    popup = new ScriptSuggestionBox(camUI);
    popup.onPick = accept;

    buildMenuBar();
    buildToolbar();
    tabs = new ScriptTabs(this);
    findBar = new ScriptFindBar(this);
    side = new ScriptSidePanel(this, LEFT_WIDTH);
    info = new ScriptInfoPanel(this, RIGHT_WIDTH);
    output = new ScriptOutputPanel(this);
    keyRow = new ScriptKeyRow(this);
    buildCode();
    buildStatusBar();
    prompt = new EditorPrompt(focusCode);

    for (component in [codeBox, tabs, findBar, side.dock, info.dock, output, keyRow, statusBar, toolbar, menuBar]) place(component);
    add(popup);
    place(prompt);

    side.refreshFiles();
    if (documents.length == 0) restoreBackup();
    if (documents.length == 0) addDocument(new ScriptDocument('script.lua', ScriptTemplates.get('Lua Song Script', 'my-song')));
    layout();
    showDocument(Std.int(Math.min(openIndex, documents.length - 1)), true);

    #if mobile
    DeviceSupport.onKeyboardChange.add(onKeyboard);
    #end
    Cursor.show();
    setStatus(WELCOME);
  }

  function place(component:Component):Void
  {
    component.cameras = [camUI];
    component.scrollFactor.set();
    EditorUI.releaseKeys(component);
    EditorUI.withoutFocus(() -> add(component));
  }

  function buildMenuBar():Void
  {
    menuBar = new MenuBar();
    menuBar.addClass('chartMenubar');
    menuBar.height = MENU_HEIGHT;
    final mods:Array<Null<EditorMenuItem>> = [for (mod in ScriptFiles.mods()) {text: mod.title, action: () -> saveInMod(mod)}];
    if (mods.length == 0) mods.push({text: 'No mods are enabled'});
    menuBar.addComponent(EditorUI.menu('File', [
      {text: 'New from Template', shortcut: 'Ctrl+N', action: openTemplates},
      {text: 'Open by Name...', shortcut: 'Ctrl+P', action: openByName},
      {text: 'Open from Disk...', shortcut: 'Ctrl+O', action: openFromDisk},
      null,
      {text: 'Save', shortcut: 'Ctrl+S', action: () -> save()},
      {text: 'Save As...', shortcut: 'Ctrl+Shift+S', action: () -> saveAs()},
      {text: 'Save All', action: saveAll},
      {text: 'Save a Copy in a Mod', items: mods},
      null,
      {text: 'Close', shortcut: 'Ctrl+W', action: () -> closeDocument(openIndex)},
      {text: 'Close All Saved', action: closeSaved},
      {text: 'Exit', shortcut: 'Esc', action: exitEditor}
    ]));
    menuBar.addComponent(EditorUI.menu('Edit', [
      {text: 'Undo', shortcut: 'Ctrl+Z', action: undo},
      {text: 'Redo', shortcut: 'Ctrl+Y', action: () -> code.redo()},
      null,
      {text: 'Copy', shortcut: 'Ctrl+C', action: copy},
      {text: 'Cut', shortcut: 'Ctrl+X', action: cut},
      {text: 'Paste', shortcut: 'Ctrl+V', action: paste},
      {text: 'Select All', shortcut: 'Ctrl+A', action: () -> code.selectRange(0, code.code.length)},
      null,
      {text: 'Comment Lines', shortcut: 'Ctrl+/', action: () -> code.toggleComment()},
      {text: 'Duplicate Lines', shortcut: 'Ctrl+D', action: () -> code.duplicateLines()},
      {text: 'Delete Lines', shortcut: 'Ctrl+Shift+K', action: () -> code.deleteLines()},
      {text: 'Move Lines Up', shortcut: 'Alt+Up', action: () -> code.moveLines(-1)},
      {text: 'Move Lines Down', shortcut: 'Alt+Down', action: () -> code.moveLines(1)},
      {text: 'Indent', shortcut: 'Tab', action: () -> code.indentLines(1)},
      {text: 'Unindent', shortcut: 'Shift+Tab', action: () -> code.indentLines(-1)},
      null,
      {text: 'Suggest', shortcut: 'Ctrl+Space', action: () -> suggest(true)},
      {text: 'Close Brackets and Quotes', action: () -> setPairs(!pairs)}
    ]));
    menuBar.addComponent(EditorUI.menu('Search', [
      {text: 'Find', shortcut: 'Ctrl+F', action: () -> findBar.open(code.selectedText())},
      {text: 'Replace', shortcut: 'Ctrl+H', action: () -> findBar.open(code.selectedText(), true)},
      {text: 'Find in All Files', shortcut: 'Ctrl+Shift+F', action: findInFiles},
      null,
      {text: 'Go to Line...', shortcut: 'Ctrl+G', action: askLine},
      {text: 'Go to Function...', shortcut: 'Ctrl+Shift+O', action: askFunction},
      {text: 'Look Up in the Reference', shortcut: 'F1', action: lookUp},
      {text: 'Next Problem', shortcut: 'F8', action: nextProblem}
    ]));
    menuBar.addComponent(EditorUI.menu('Run', [
      {text: 'Check', shortcut: 'F7', action: () -> check(true)},
      {text: 'Run Here', shortcut: 'F5', action: run},
      {text: 'Save and Reload the Mods', shortcut: 'Ctrl+F5', action: reloadMods},
      {text: 'Check While Typing', action: () -> setLiveCheck(!liveCheck)}
    ]));
    menuBar.addComponent(EditorUI.menu('View', [
      {text: 'Bigger Text', shortcut: 'Ctrl++', action: () -> setCodeSize(codeSize + 1)},
      {text: 'Smaller Text', shortcut: 'Ctrl+-', action: () -> setCodeSize(codeSize - 1)},
      null,
      {text: 'Files', action: () -> togglePanel(true)},
      {text: 'Outline and Reference', action: () -> togglePanel(false)},
      {text: 'Problems and Console', shortcut: 'Ctrl+J', action: () -> showOutput(!outputOpen)},
      {text: 'Suggestions While Typing', action: () -> setSuggestions(!suggestions)}
    ]));
    menuBar.addComponent(EditorUI.menu('Help', [{text: 'Shortcuts', action: showHelp}]));
  }

  function buildToolbar():Void
  {
    toolbar = new EditorToolbar();
    #if FEATURE_TOUCH_CONTROLS
    toolbar.addButton('back', 'Leave the editor', exitEditor);
    #end
    toolbar.addButton('new', 'New from a template (Ctrl+N)', openTemplates);
    toolbar.addButton('open', 'Open by name (Ctrl+P)', openByName);
    toolbar.addButton('save', 'Save (Ctrl+S)', () -> save(), () -> current.dirty);
    toolbar.addRule();
    toolbar.addButton('undo', 'Undo (Ctrl+Z)', undo, () -> code.canUndo);
    toolbar.addButton('redo', 'Redo (Ctrl+Y)', () -> code.redo(), () -> code.canRedo);
    toolbar.addRule();
    toolbar.addButton('cut', 'Cut (Ctrl+X)', cut);
    toolbar.addButton('copy', 'Copy (Ctrl+C)', copy);
    toolbar.addButton('paste', 'Paste (Ctrl+V)', paste);
    toolbar.addButton('duplicate', 'Duplicate the lines (Ctrl+D)', () -> code.duplicateLines());
    toolbar.addRule();
    toolbar.addToggle('search', 'Find and replace (Ctrl+F)', () -> !findBar.hidden, value -> value ? findBar.open(code.selectedText()) : findBar.close());
    toolbar.addButton('list', 'Go to a function (Ctrl+Shift+O)', askFunction);
    toolbar.addRule();
    toolbar.addButton('tools', 'Check (F7)', () -> check(true));
    toolbar.addButton('play', 'Run here (F5)', run, () -> ScriptRunner.canRun(current.language));
    toolbar.addRule();
    toolbar.addStepper('sheet', 'Size of the text. Click to go back.', () -> '$codeSize', () -> setCodeSize(codeSize - 1), () -> setCodeSize(codeSize + 1),
      () -> setCodeSize(HaxeUITouch.touchSized ? 17 : 15));
    toolbar.addSpace();
    toolbar.addToggle('panel-left', 'Files', () -> leftOpen, _ -> togglePanel(true));
    toolbar.addToggle('down', 'Problems and console (Ctrl+J)', () -> outputOpen, _ -> showOutput(!outputOpen));
    toolbar.addToggle('panel-right', 'Outline and reference', () -> rightOpen, _ -> togglePanel(false));
  }

  function buildCode():Void
  {
    codeBox = new VBox();
    codeBox.customStyle.padding = 0;
    code = new CodeArea();
    code.percentWidth = 100;
    code.percentHeight = 100;
    code.fontSize = codeSize;
    code.autoPairs = pairs;
    code.onCodeChange = onCodeChange;
    code.onKey = onCodeKey;
    codeBox.addComponent(code);
  }

  function buildStatusBar():Void
  {
    statusBar = new HBox();
    statusBar.styleNames = 'chartPlaybar';
    statusBar.height = STATUS_HEIGHT;
    statusBar.customStyle.paddingLeft = 10;
    statusBar.customStyle.paddingRight = 10;
    statusBar.customStyle.horizontalSpacing = 16;
    statusLabel = EditorUI.label('');
    statusLabel.percentWidth = 100;
    positionLabel = EditorUI.label('', 210);
    languageLabel = EditorUI.label('', 90);
    for (label in [statusLabel, positionLabel, languageLabel])
    {
      label.verticalAlign = 'center';
      label.customStyle.fontSize = 13;
      label.customStyle.color = EditorUI.DIM_TEXT_COLOR;
      statusBar.addComponent(label);
    }
  }

  public function layout():Void
  {
    layoutWidth = FlxG.width;
    layoutHeight = FlxG.height;
    final typing:Bool = keyboardTop > 0;
    var top:Float = MENU_HEIGHT;
    menuBar.width = toolbar.width = statusBar.width = FlxG.width;
    toolbar.top = top;
    top += EditorToolbar.HEIGHT;

    final showLeft:Bool = leftOpen && !typing;
    final showRight:Bool = rightOpen && !typing;
    final left:Float = showLeft ? LEFT_WIDTH : 0;
    final width:Float = FlxG.width - left - (showRight ? RIGHT_WIDTH : 0);
    final bottom:Float = typing ? keyboardTop : FlxG.height - STATUS_HEIGHT;
    side.dock.hidden = !showLeft;
    info.dock.hidden = !showRight;
    side.dock.top = info.dock.top = top;
    side.dock.height = info.dock.height = bottom - top;
    info.dock.left = FlxG.width - RIGHT_WIDTH;
    statusBar.hidden = typing;
    statusBar.top = FlxG.height - STATUS_HEIGHT;

    tabs.left = findBar.left = output.left = codeBox.left = keyRow.left = left;
    tabs.top = top;
    tabs.width = findBar.width = output.width = codeBox.width = width;
    top += ScriptTabs.HEIGHT;
    if (!findBar.hidden)
    {
      findBar.top = top;
      top += EditorToolbar.HEIGHT;
    }
    var end:Float = bottom;
    keyRow.hidden = !typing;
    if (typing)
    {
      keyRow.fit(width);
      end -= ScriptKeyRow.HEIGHT;
      keyRow.top = end;
    }
    output.hidden = !outputOpen || typing;
    if (!output.hidden)
    {
      end -= OUTPUT_HEIGHT;
      output.top = end;
      output.height = OUTPUT_HEIGHT;
    }
    codeBox.top = top;
    codeBox.height = Math.max(60, end - top);
  }

  #if mobile
  function onKeyboard(visible:Bool, height:Int):Void
  {
    final covered:Float = height * FlxG.height / Math.max(1, FlxG.stage.stageHeight);
    keyboardTop = visible && height > 0 && code.hasFocus() ? FlxG.height - covered : 0;
    layout();
  }
  #end

  function keepsFocus(pointer:FlxPointer):Bool
  {
    pointer.getViewPosition(camUI, point);
    if (popup.covers(point.x, point.y) || EditorUI.popupOpen) return true;
    if (point.y < MENU_HEIGHT + EditorToolbar.HEIGHT) return true;
    return !keyRow.hidden && point.y >= keyRow.top;
  }

  function addDocument(document:ScriptDocument):Int
  {
    documents.push(document);
    return documents.length - 1;
  }

  function keepState():Void
  {
    if (editing && documents[openIndex] != null) current.state = code.saveState();
  }

  public function showDocument(index:Int, force:Bool = false):Void
  {
    if (documents[index] == null || (index == openIndex && editing && !force)) return;
    keepState();
    popup.close();
    openIndex = index;
    final document:ScriptDocument = current;
    final syntax:CodeLanguage = document.syntax;
    code.tokenizer = syntax.tokenize;
    code.lineComment = syntax.lineComment;
    code.opensBlock = syntax.opensBlock;
    code.closesBlock = syntax.closesBlock;
    code.loadState(document.state);
    editing = true;
    lastCaret = -1;
    lastChange = -10;
    showProblems(document.problems);
    info.refresh(code.code, document.language);
    checkTimer = CHECK_DELAY;
    languageLabel.text = document.language;
    tabs.sync(documents, openIndex);
    findBar.searchAgain();
    focusCode();
  }

  public function focusCode():Void
  {
    if (HaxeUITouch.enabled && keyboardTop <= 0) return;
    haxe.ui.Toolkit.callLater(() ->
    {
      if (prompt.hidden && !findBar.typing) FocusManager.instance.focus = code.area;
    });
  }

  function documentIndex(document:ScriptDocument):Int
  {
    return documents.indexOf(document);
  }

  static function isFromGame(document:ScriptDocument):Bool
  {
    final path:Null<String> = document.path;
    return document.assetId != null && path != null && !ScriptFiles.isInMod(path);
  }

  public function openFile(id:String):Bool
  {
    for (index => document in documents)
    {
      if (document.assetId != id) continue;
      showDocument(index);
      return true;
    }
    try
    {
      final document:ScriptDocument = new ScriptDocument(Path.withoutDirectory(ScriptFiles.relative(id)), openfl.utils.Assets.getText(id) ?? '');
      document.assetId = id;
      document.path = ScriptFiles.pathOf(id);
      document.fromGame = isFromGame(document);
      final blank:Bool = documents.length == 1 && !current.dirty && current.assetId == null && current.path == null;
      if (blank)
      {
        documents[0] = document;
        editing = false;
        showDocument(0, true);
      }
      else
        showDocument(addDocument(document));
      setStatus(ScriptFiles.relative(id) + (document.path == null ? ', which can not be changed. Saving asks where to put a copy.' : ''));
      return true;
    }
    catch (e:Dynamic)
    {
      log('Could not open $id: $e', true);
      return false;
    }
  }

  function openFromDisk():Void
  {
    FileUtil.browseForFile('Open Script', [SCRIPTS], function(file:funkin.util.file.FileUtil.SelectedFileData):Void
    {
      final text:Null<String> = file?.bytes?.toString();
      if (text == null)
      {
        setStatus('Could not read that file.');
        return;
      }
      for (index => document in documents)
      {
        if (file.fullPath == null || document.path != file.fullPath) continue;
        showDocument(index);
        return;
      }
      final document:ScriptDocument = new ScriptDocument(file.name, text);
      document.path = file.fullPath;
      showDocument(addDocument(document));
      setStatus('Opened ${file.name}.');
    });
  }

  public function newDocument(name:String, text:String, path:Null<String>, suggestedPath:Null<String>):Void
  {
    #if sys
    if (path != null && sys.FileSystem.exists(path))
    {
      for (index => document in documents) if (document.path == path) return showDocument(index);
      Dialogs.confirm('$name already exists in that mod.\n\nOpen it instead of making a new one?', 'New Script', () ->
      {
        final document:ScriptDocument = new ScriptDocument(name, sys.io.File.getContent(path));
        document.path = path;
        showDocument(addDocument(document));
      });
      return;
    }
    #end
    final document:ScriptDocument = new ScriptDocument(name, text);
    document.path = path;
    document.suggestedPath = suggestedPath;
    document.neverSaved = true;
    showDocument(addDocument(document));
    startBackup();
    setStatus(path == null ? 'New script. Save asks where to put it.' : 'New script. Save puts it in the mod.');
  }

  function openTemplates():Void
  {
    if (!leftOpen) togglePanel(true);
    side.dock.open(1);
  }

  public function closeDocument(index:Int):Void
  {
    final document:Null<ScriptDocument> = documents[index];
    if (document == null) return;
    keepState();
    if (document.dirty)
    {
      openCloseMenu(document);
      return;
    }
    removeDocument(document);
  }

  function openCloseMenu(document:ScriptDocument):Void
  {
    final index:Int = documentIndex(document);
    showDocument(index);
    EditorUI.popup([
      {text: 'Save ${document.name} and Close', action: () -> save(() -> removeDocument(document))},
      {text: 'Close Without Saving', action: () -> removeDocument(document)},
      {text: 'Keep It Open', action: () -> {}}
    ], tabs.left + 60, tabs.top + ScriptTabs.HEIGHT);
  }

  public function openTabMenu(index:Int, x:Float, y:Float):Void
  {
    final document:Null<ScriptDocument> = documents[index];
    if (document == null) return;
    EditorUI.popup([
      {text: 'Close', action: () -> closeDocument(index)},
      {text: 'Close the Others That Are Saved', action: () -> {
        keepState();
        for (other in documents.copy()) if (other != document && !other.dirty) removeDocument(other);
      }},
      null,
      {text: 'Copy the Path', action: () -> lime.system.Clipboard.text = document.path ?? document.suggestedPath ?? document.name}
    ], x, y);
  }

  function removeDocument(document:ScriptDocument):Void
  {
    final index:Int = documentIndex(document);
    if (index < 0) return;
    final shown:ScriptDocument = current;
    keepState();
    documents.splice(index, 1);
    editing = false;
    if (documents.length == 0) addDocument(new ScriptDocument('script.lua', ''));
    final next:Int = shown == document ? Std.int(Math.min(index, documents.length - 1)) : documentIndex(shown);
    showDocument(next, true);
    startBackup();
  }

  function closeSaved():Void
  {
    keepState();
    for (document in documents.copy()) if (!document.dirty) removeDocument(document);
  }

  function contentOf(document:ScriptDocument):String
  {
    if (document == current && editing) keepState();
    final state:CodeState = document.state;
    if (!state.usesTabs) return document.text;
    final standard:String = code.indentation;
    code.indentation = state.indentation;
    final result:String = code.savedText(document.text, true);
    code.indentation = standard;
    return result;
  }

  function markSaved(document:ScriptDocument):Void
  {
    document.savedText = document.text;
    document.neverSaved = false;
    startBackup();
    tabs.sync(documents, openIndex);
  }

  function writeDocument(document:ScriptDocument, path:String):Bool
  {
    try
    {
      ScriptFiles.write(path, contentOf(document));
      document.path = path;
      document.fromGame = false;
      if (document.name != Path.withoutDirectory(path))
      {
        document.rename(Path.withoutDirectory(path));
        if (document == current) showDocument(openIndex, true);
      }
      markSaved(document);
      setStatus('Saved $path' + (path.indexOf('mods/') >= 0 ? '. Ctrl+F5 reloads the mods.' : ''));
      return true;
    }
    catch (e:Dynamic)
    {
      log('Could not write $path: $e', true);
      return false;
    }
  }

  public function save(?done:Void->Void):Void
  {
    final document:ScriptDocument = current;
    final path:Null<String> = document.path;
    #if sys
    if (path != null && !document.fromGame)
    {
      if (writeDocument(document, path))
      {
        if (liveCheck) check(false);
        if (done != null) done();
      }
      return;
    }
    #end
    final mods:Array<ScriptModTarget> = ScriptFiles.mods();
    if (mods.length == 0 && !document.fromGame)
    {
      saveAs(done);
      return;
    }
    final items:Array<Null<EditorMenuItem>> = [
      for (mod in mods)
        {text: 'Save in ${mod.title}', action: () -> {
          saveInMod(mod);
          if (done != null && !document.dirty) done();
        }}
    ];
    if (mods.length > 0) items.push(null);
    #if sys
    if (path != null)
      items.push({text: 'Replace the One of the Game', action: () -> {
        if (writeDocument(document, path) && done != null) done();
      }});
    #end
    items.push({text: 'Choose a File...', action: () -> saveAs(done)});
    EditorUI.popup(items, 90, MENU_HEIGHT + EditorToolbar.HEIGHT);
  }

  function saveInMod(mod:ScriptModTarget):Void
  {
    final document:ScriptDocument = current;
    final relative:String = document.assetId != null ? ScriptFiles.relative(document.assetId) : document.suggestedPath ?? (document.language == HSCRIPT ? 'scripts/songs/${document.name}' : 'scripts/${document.name}');
    final path:String = ScriptFiles.pathIn(mod, relative);
    #if sys
    if (path != document.path && sys.FileSystem.exists(path))
    {
      Dialogs.confirm('$relative already exists in ${mod.title}.\n\nReplace it?', 'Save in a Mod', () -> writeDocument(document, path));
      return;
    }
    #end
    writeDocument(document, path);
  }

  function saveAs(?done:Void->Void):Void
  {
    final document:ScriptDocument = current;
    FileUtil.saveFile('Save Script', haxe.io.Bytes.ofString(contentOf(document)), [SCRIPTS], function(path:String):Void
    {
      if (path != null && path.length > 0)
      {
        document.path = path;
        document.fromGame = false;
        document.rename(Path.withoutDirectory(path));
        if (document == current) showDocument(openIndex, true);
      }
      markSaved(document);
      setStatus('Saved $path');
      if (done != null) done();
    }, null, document.name);
  }

  function saveAll():Void
  {
    keepState();
    var saved:Int = 0;
    var left:Int = 0;
    for (document in documents)
    {
      if (!document.dirty) continue;
      final path:Null<String> = document.path;
      if (path != null && !document.fromGame && writeDocument(document, path)) saved++;
      else
        left++;
    }
    setStatus('$saved saved.' + (left > 0 ? ' $left still need a place: open each one and save it.' : ''));
  }

  function reloadMods():Void
  {
    saveAll();
    writeBackup();
    funkin.util.plugins.ReloadAssetsDebugPlugin.reloadNow();
  }

  function startBackup():Void
  {
    if (backupTimer < 0) backupTimer = BACKUP_DELAY;
  }

  function writeBackup():Void
  {
    backupTimer = -1;
    #if sys
    keepState();
    final pending:Array<ScriptBackup> = [];
    for (document in documents)
    {
      if (!document.dirty) continue;
      final entry:ScriptBackup = {name: document.name, text: contentOf(document)};
      if (document.assetId != null) entry.assetId = document.assetId;
      if (document.path != null) entry.path = document.path;
      if (document.suggestedPath != null) entry.suggestedPath = document.suggestedPath;
      pending.push(entry);
    }
    try
    {
      if (pending.length > 0) ScriptFiles.write(BACKUP_PATH, haxe.Json.stringify(pending));
      else if (sys.FileSystem.exists(BACKUP_PATH)) sys.FileSystem.deleteFile(BACKUP_PATH);
    }
    catch (e:Dynamic)
    {
      lime.utils.Log.warn('Could not keep the unsaved scripts: $e');
    }
    #end
  }

  function restoreBackup():Void
  {
    #if sys
    try
    {
      if (!sys.FileSystem.exists(BACKUP_PATH)) return;
      final pending:Array<ScriptBackup> = haxe.Json.parse(sys.io.File.getContent(BACKUP_PATH));
      for (entry in pending)
      {
        final document:ScriptDocument = new ScriptDocument(entry.name, entry.text);
        document.assetId = entry.assetId;
        document.path = entry.path;
        document.fromGame = isFromGame(document);
        document.suggestedPath = entry.suggestedPath;
        document.neverSaved = true;
        addDocument(document);
      }
      if (documents.length > 0) log('${documents.length} scripts that were not saved are open again.', true);
    }
    catch (e:Dynamic) {}
    #end
  }

  function onCodeChange():Void
  {
    final document:ScriptDocument = current;
    document.state.historyIndex = code.saveState().historyIndex;
    checkTimer = CHECK_DELAY;
    lastChange = haxe.Timer.stamp();
    startBackup();
    findBar.searchAgain();
    if (suggestions && code.hasFocus()) suggest(false);
    else
      popup.close();
    lastCaret = code.getCaret();
  }

  function onCodeKey(key:CodeKey):Bool
  {
    if (!popup.opened)
    {
      return false;
    }
    switch (key)
    {
      case UP: popup.move(-1);
      case DOWN: popup.move(1);
      case ACCEPT: accept(popup.current());
      case MOVE:
        popup.close();
        return false;
    }
    return true;
  }

  public function suggest(forced:Bool):Void
  {
    final text:String = code.code;
    final caret:Int = code.getCaret();
    final inside:Bool = code.getTokens() != null && caret > 0 && code.insideText(caret - 1) && !(caret < text.length && !code.insideText(caret));
    final list:Null<SuggestionList> = try ScriptCompletion.suggest(text, caret, current.language, current.syntax, inside, forced) catch (e:Dynamic) null;
    if (list == null)
    {
      popup.close();
      if (forced) setStatus('Nothing to suggest here.');
      return;
    }
    code.pointOf(list.from, point);
    final height:Float = code.getLineHeight();
    popup.open(list, point.x - 26, point.y + height, point.y, keyRow.hidden ? FlxG.height : keyRow.top);
  }

  function accept(suggestion:Null<ScriptSuggestion>):Void
  {
    final list:Null<SuggestionList> = popup.list;
    popup.close();
    if (suggestion == null || list == null) return;
    final text:String = code.code;
    final to:Int = Std.int(Math.max(code.getCaret(), Math.min(list.to, text.length)));
    var insert:String = suggestion.insert;
    var back:Int = suggestion.back;
    if (suggestion.kind == CALLBACK && insert.contains('\n'))
    {
      final start:Int = list.from == 0 ? 0 : text.lastIndexOf('\n', list.from - 1) + 1;
      if (StringTools.trim(text.substring(start, list.from)).length > 0)
      {
        final line:String = text.substring(start, list.from);
        final indent:Int = line.length - StringTools.ltrim(line).length;
        if (current.language != HSCRIPT && indent > 0) insert = StringTools.replace(insert, '\n', '\n' + StringTools.rpad('', ' ', indent));
      }
    }
    if (suggestion.kind == VALUE && to < text.length && '"\''.indexOf(text.charAt(to)) >= 0) back = -1;
    final caret:Int = list.from + insert.length - back;
    code.edit(list.from, to, insert, caret, caret);
    popup.close();
    if (suggestion.kind == FUNCTION && back > 0) suggestValue();
  }

  function suggestValue():Void
  {
    updateHint();
  }

  function updateHint():Void
  {
    if (!code.hasFocus())
    {
      popup.showHint(null, 0, 0);
      return;
    }
    final caret:Int = code.getCaret();
    final hint = ScriptCompletion.hint(code.code, caret, current.language);
    if (hint == null)
    {
      popup.showHint(null, 0, 0);
      return;
    }
    code.pointOf(caret, point);
    popup.showHint(hint, point.x, point.y);
  }

  function showProblems(problems:Array<ScriptProblem>):Void
  {
    code.setErrors([for (problem in problems) if (!problem.warning) problem.line], [for (problem in problems) if (problem.warning) problem.line]);
    output.setProblems(problems);
  }

  function check(asked:Bool):Bool
  {
    final document:ScriptDocument = current;
    checkTimer = -1;
    final text:String = code.code;
    info.refresh(text, document.language);
    final missing:Null<String> = ScriptChecker.unsupported(document.language);
    if (missing != null)
    {
      if (asked) setStatus(missing);
      return false;
    }
    document.problems = ScriptChecker.check(document.name, text, document.language);
    showProblems(document.problems);
    var errors:Int = 0;
    for (problem in document.problems) if (!problem.warning) errors++;
    final warnings:Int = document.problems.length - errors;
    if (asked)
    {
      if (document.problems.length > 0) output.open(PROBLEMS);
      setStatus(document.problems.length == 0 ? 'No problems found in ${document.name}.' : '${amountOf(errors, 'error')}, ${amountOf(warnings, 'warning')}.');
    }
    return errors == 0;
  }

  static function amountOf(amount:Int, name:String):String
  {
    return amount == 1 ? '1 $name' : '$amount ${name}s';
  }

  function nextProblem():Void
  {
    final problems:Array<ScriptProblem> = current.problems;
    if (problems.length == 0)
    {
      setStatus('There are no problems.');
      return;
    }
    var target:ScriptProblem = problems[0];
    for (problem in problems)
    {
      if (problem.line <= code.caretLine) continue;
      target = problem;
      break;
    }
    goToLine(target.line);
    setStatus(target.message);
  }

  function run():Void
  {
    final document:ScriptDocument = current;
    if (!ScriptRunner.canRun(document.language))
    {
      setStatus(document.language == HSCRIPT ? 'HScript classes only run in the game. Check finds what is wrong in them.' : '${document.language} scripts do not run on this platform.');
      return;
    }
    if (!check(false))
    {
      output.open(PROBLEMS);
      setStatus('Fix the errors before running it.');
      return;
    }
    output.open(CONSOLE);
    ScriptRunner.run(document.name, code.code, document.language, text -> log(text));
  }

  public function log(text:String, show:Bool = false):Void
  {
    output.log(text);
    if (show) output.open(CONSOLE);
  }

  public function setStatus(text:String):Void
  {
    if (statusLabel != null) statusLabel.text = text;
  }

  public function goToLine(line:Int):Void
  {
    if (line <= 0) return;
    popup.close();
    code.goToLine(line);
    FocusManager.instance.focus = code.area;
  }

  public function setMarks(marks:Array<CodeMark>, index:Int):Void
  {
    code.marks = marks;
    code.currentMark = index;
  }

  public function codeText():String
  {
    return code.code;
  }

  public function codeSelection():CodeMark
  {
    return code.selection();
  }

  public function revealRange(range:CodeMark):Void
  {
    code.selectRange(range.start, range.end, false);
  }

  public function editCode(from:Int, to:Int, text:String, caret:Int):Void
  {
    code.edit(from, to, text, caret, caret);
  }

  public function replaceAllCode(text:String):Void
  {
    code.replaceCode(text);
    onCodeChange();
  }

  public function insertCode(text:String):Void
  {
    if (current.language == HSCRIPT && text.startsWith('import '))
    {
      final all:String = code.code;
      if (all.contains(text))
      {
        setStatus('It is imported already.');
        return;
      }
      final from:Int = code.getCaret() + text.length + 1;
      code.edit(0, 0, text + '\n', from, from);
      return;
    }
    if (current.language == HSCRIPT && text.contains('override function'))
    {
      final all:String = code.code;
      final closing:Int = all.lastIndexOf('}');
      if (closing > 0)
      {
        final piece:String = '\n' + text;
        code.edit(closing, closing, piece, closing + piece.length, closing + piece.length);
        goToLine(code.caretLine - 2);
        return;
      }
    }
    code.insertText(text);
    FocusManager.instance.focus = code.area;
  }

  public function typeSymbol(text:String):Void
  {
    final field:Null<FlxInputText> = code.getField();
    if (field == null) return;
    if (text == '\t')
    {
      if (popup.opened) accept(popup.current());
      else
        code.insertText(code.indentation);
      return;
    }
    field.dispatchTypingAction(ADD_TEXT(text));
  }

  public function moveCaret(direction:Int):Void
  {
    code.getField()?.dispatchTypingAction(MOVE_CURSOR(direction < 0 ? LEFT : RIGHT, false));
  }

  public function hideKeyboard():Void
  {
    code.getField()?.endFocus();
    FocusManager.instance.focus = null;
  }

  public function undo():Void
  {
    popup.close();
    code.undo();
  }

  function copy():Void
  {
    final text:String = code.selectedText();
    lime.system.Clipboard.text = text.length > 0 ? text : code.code;
    setStatus(text.length > 0 ? 'Copied.' : 'Copied the whole script.');
  }

  function cut():Void
  {
    final range:CodeMark = code.selection();
    if (range.start == range.end) return;
    lime.system.Clipboard.text = code.selectedText();
    code.edit(range.start, range.end, '', range.start, range.start);
  }

  function paste():Void
  {
    final text:Null<String> = lime.system.Clipboard.text;
    if (text != null && text.length > 0) code.insertText(text);
  }

  function setCodeSize(size:Int):Void
  {
    code.fontSize = size;
    codeSize = code.fontSize;
  }

  function setPairs(value:Bool):Void
  {
    pairs = code.autoPairs = value;
    setStatus(value ? 'Brackets and quotes close on their own.' : 'Brackets and quotes stay as you type them.');
  }

  function setLiveCheck(value:Bool):Void
  {
    liveCheck = value;
    if (value) checkTimer = 0;
    setStatus(value ? 'It checks while you type.' : 'It only checks with F7.');
  }

  function setSuggestions(value:Bool):Void
  {
    suggestions = value;
    if (!value) popup.close();
    setStatus(value ? 'It suggests while you type.' : 'It only suggests with Ctrl+Space.');
  }

  function togglePanel(left:Bool):Void
  {
    if (left) leftOpen = !leftOpen;
    else
      rightOpen = !rightOpen;
    layout();
  }

  public function showOutput(value:Bool):Void
  {
    if (outputOpen == value) return;
    outputOpen = value;
    layout();
  }

  function openByName():Void
  {
    prompt.open('Name of the file', query ->
    {
      final result:Array<PromptItem> = [];
      for (index => document in documents)
        if (query.length == 0 || document.name.toLowerCase().contains(query)) result.push({text: '${document.name}   (open)', action: () -> showDocument(index)});
      for (file in side.files)
      {
        if (query.length > 0 && !'${file.folder}/${file.name}'.toLowerCase().contains(query)) continue;
        result.push({text: '${file.name}   ${file.folder}', action: () -> openFile(file.id)});
        if (result.length > 80) break;
      }
      return result;
    });
  }

  function askLine():Void
  {
    prompt.open('Line, from 1 to ${code.code.split('\n').length}', null, text ->
    {
      final line:Null<Int> = Std.parseInt(StringTools.trim(text));
      if (line != null) goToLine(line);
    });
  }

  function askFunction():Void
  {
    final entries = ScriptOutline.read(code.code, current.language);
    prompt.open('Name of the function', query -> [
      for (entry in entries)
        if (query.length == 0 || entry.name.toLowerCase().contains(query))
          {text: (entry.isClass ? '${entry.kind} ${entry.name}' : '${entry.name}(${entry.args})') + '   line ${entry.line}', action: () -> goToLine(entry.line)}
    ]);
  }

  function lookUp():Void
  {
    final caret:Int = code.getCaret();
    final text:String = code.code;
    var end:Int = caret;
    while (end < text.length && ~/\w/.match(text.charAt(end))) end++;
    final start:Int = code.wordBefore(end).start;
    if (!rightOpen) togglePanel(false);
    if (!info.find(text.substring(start, end))) setStatus('The reference has nothing with that name.');
  }

  function findInFiles():Void
  {
    prompt.open('Text to find in every script', null, text ->
    {
      if (text.length == 0) return;
      searchText = text.toLowerCase();
      searchQueue = [for (file in side.files) file.id];
      hits = [];
      output.open(SEARCH);
      output.setHits(hits, false);
    });
  }

  function searchSome():Void
  {
    if (searchQueue.length == 0) return;
    for (_ in 0...SEARCH_BATCH)
    {
      final id:Null<String> = searchQueue.shift();
      if (id == null || hits.length >= MAX_HITS) break;
      final text:Null<String> = try openfl.utils.Assets.getText(id) catch (e:Dynamic) null;
      if (text == null || text.toLowerCase().indexOf(searchText) < 0) continue;
      for (index => line in text.split('\n'))
      {
        if (line.toLowerCase().indexOf(searchText) < 0) continue;
        hits.push({
          id: id,
          name: Path.withoutDirectory(ScriptFiles.relative(id)),
          line: index + 1,
          text: StringTools.trim(line).substr(0, 160)
        });
        if (hits.length >= MAX_HITS) break;
      }
    }
    if (hits.length >= MAX_HITS) searchQueue = [];
    output.setHits(hits, searchQueue.length == 0);
  }

  function showHelp():Void
  {
    Dialogs.messageBox([
      'Ctrl+Space suggests functions, properties, files and names. Up and Down choose, Enter or Tab accept.',
      'Ctrl+P opens a file by its name, Ctrl+Tab goes to the next one, Ctrl+W closes it.',
      'Ctrl+F finds, Ctrl+H replaces, Ctrl+Shift+F looks in every script, Ctrl+G goes to a line.',
      'Ctrl+/ comments, Ctrl+D duplicates, Ctrl+Shift+K deletes, Alt+Up and Alt+Down move the lines.',
      'F1 looks up a function, F5 runs the script here, Ctrl+F5 saves everything and reloads the mods, F7 checks it, F8 goes to the next problem.',
      '',
      'Scripts that were not saved stay open when you leave the editor, and are kept in $BACKUP_PATH if the game closes.'
    ].join('\n'), 'Script Editor', MessageBoxType.TYPE_INFO);
  }

  override public function onResize(width:Int, height:Int):Void
  {
    super.onResize(width, height);
    if (codeBox != null) layout();
  }

  override public function update(elapsed:Float):Void
  {
    Main.debugDisplayInBar(MENU_HEIGHT);
    menuBar.paddingLeft = Main.debugDisplayPadding(true);
    if (layoutWidth != FlxG.width || layoutHeight != FlxG.height) layout();

    super.update(elapsed);

    code.tick(elapsed);
    final field:Null<FlxInputText> = code.getField();
    if (field != null && field.keepsFocus == null) field.keepsFocus = keepsFocus;

    final caret:Int = code.getCaret();
    if (caret != lastCaret)
    {
      lastCaret = caret;
      if (popup.opened && popup.list != null && (caret < popup.list.from || haxe.Timer.stamp() - lastChange > 0.1)) popup.close();
    }
    updateHint();

    if (checkTimer >= 0)
    {
      checkTimer -= elapsed;
      if (checkTimer < 0)
      {
        if (liveCheck) check(false);
        else
          info.refresh(code.code, current.language);
      }
    }
    if (backupTimer >= 0)
    {
      backupTimer -= elapsed;
      if (backupTimer < 0) writeBackup();
    }
    searchSome();
    output.tick();
    tabs.sync(documents, openIndex);
    toolbar.sync();
    showPosition();
    handleShortcuts();
  }

  function showPosition():Void
  {
    final range:CodeMark = code.selection();
    final chosen:Int = range.end - range.start;
    final text:String = 'Line ${code.caretLine}, column ${code.caretColumn}' + (chosen > 0 ? ' ($chosen)' : '');
    if (text == shownPosition) return;
    shownPosition = text;
    positionLabel.text = text;
  }

  function handleShortcuts():Void
  {
    if (funkin.util.haxeui.HaxeUIUtil.isModalDialogOpen()) return;
    #if android
    if (FlxG.android.justReleased.BACK)
    {
      goBack();
      return;
    }
    #end
    if (FlxG.keys.justPressed.ESCAPE)
    {
      goBack();
      return;
    }
    if (prompt.handleKeys() || findBar.handleKeys()) return;

    final control:Bool = FlxG.keys.pressed.CONTROL #if mac || FlxG.keys.pressed.WINDOWS #end;
    final shift:Bool = FlxG.keys.pressed.SHIFT;
    final alt:Bool = FlxG.keys.pressed.ALT;
    final keys = FlxG.keys.justPressed;
    if (control && !alt)
    {
      if (keys.S) shift ? saveAs() : save();
      else if (keys.O) shift ? askFunction() : openFromDisk();
      else if (keys.N) openTemplates();
      else if (keys.P) openByName();
      else if (keys.W) closeDocument(openIndex);
      else if (keys.F) shift ? findInFiles() : findBar.open(code.selectedText());
      else if (keys.H) findBar.open(code.selectedText(), true);
      else if (keys.G) askLine();
      else if (keys.J) showOutput(!outputOpen);
      else if (keys.TAB) showDocument((openIndex + (shift ? documents.length - 1 : 1)) % documents.length);
      else if (keys.PLUS || keys.NUMPADPLUS) setCodeSize(codeSize + 1);
      else if (keys.MINUS || keys.NUMPADMINUS) setCodeSize(codeSize - 1);
      else if (code.hasFocus())
      {
        if (keys.D) code.duplicateLines();
        else if (keys.K && shift) code.deleteLines();
        else if (keys.SPACE) suggest(true);
      }
    }
    else if (alt && code.hasFocus())
    {
      if (keys.UP) code.moveLines(-1);
      else if (keys.DOWN) code.moveLines(1);
    }
    if (keys.F1) lookUp();
    if (keys.F5) control ? reloadMods() : run();
    if (keys.F7) check(true);
    if (keys.F8) nextProblem();
  }

  function goBack():Void
  {
    if (popup.opened) popup.close();
    else if (EditorUI.popupOpen) EditorUI.closePopup();
    else if (!prompt.hidden) prompt.close();
    else if (!findBar.hidden) findBar.close();
    else if (FocusManager.instance.focus != null) hideKeyboard();
    else
      exitEditor();
  }

  function exitEditor():Void
  {
    writeBackup();
    funkin.ui.debug.DebugMenuState.leaveEditor();
  }

  override public function destroy():Void
  {
    keepState();
    #if mobile
    DeviceSupport.onKeyboardChange.remove(onKeyboard);
    #end
    point.put();
    super.destroy();
  }
}
#end
