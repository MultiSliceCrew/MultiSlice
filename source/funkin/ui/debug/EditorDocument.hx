package funkin.ui.debug;

#if FEATURE_HAXEUI
import funkin.ui.debug.EditorUI.EditorMenuItem;
import funkin.ui.debug.script.ScriptFiles;
import funkin.ui.debug.script.ScriptFiles.ScriptModTarget;
import funkin.util.file.FileUtil;
import haxe.io.Bytes;
import haxe.io.Path;
import haxe.ui.containers.dialogs.Dialogs;

typedef EditorDocumentSource =
{
  name:String,

  location:Void->String,

  serialize:Void->String,
  restore:String->Void,
  status:String->Void
}

class EditorDocument
{
  static inline final MAX_UNDO:Int = 200;

  static inline final UNDO_PAUSE:Float = 0.7;

  public var path(default, null):Null<String> = null;

  public var version(default, null):Int = 0;

  public var canUndo(get, never):Bool;

  inline function get_canUndo():Bool return undoStack.length > 0;

  public var canRedo(get, never):Bool;

  inline function get_canRedo():Bool return redoStack.length > 0;

  public var unsaved(get, never):Bool;

  function get_unsaved():Bool return snapshot() != saved;

  final source:EditorDocumentSource;
  var undoStack:Array<String> = [];
  var redoStack:Array<String> = [];
  var saved:String = '';
  var lastKey:String = '';
  var lastTime:Float = -10;
  var cached:String = '';
  var cachedVersion:Int = -1;

  public function new(source:EditorDocumentSource)
  {
    this.source = source;
  }

  public function opened(?file:String):Void
  {
    path = file;
    undoStack = [];
    redoStack = [];
    lastKey = '';
    version++;
    saved = snapshot();
  }

  public function touch():Void
  {
    version++;
  }

  public function snapshot():String
  {
    if (cachedVersion == version) return cached;
    cachedVersion = version;
    return cached = source.serialize();
  }

  public function edit(key:String, change:Void->Void, dragging:Bool = false):Bool
  {
    final before:String = snapshot();
    change();
    version++;
    if (snapshot() == before) return false;
    final now:Float = haxe.Timer.stamp();
    if (key.length == 0 || key != lastKey || (!dragging && now - lastTime > UNDO_PAUSE))
    {
      undoStack.push(before);
      if (undoStack.length > MAX_UNDO) undoStack.shift();
    }
    redoStack = [];
    lastKey = key;
    lastTime = now;
    return true;
  }

  public function finishEdit():Void
  {
    lastKey = '';
  }

  function restore(text:String):Void
  {
    lastKey = '';
    source.restore(text);
    version++;
  }

  public function undo():Void
  {
    final before:Null<String> = undoStack.pop();
    if (before == null)
    {
      source.status('There is nothing to undo.');
      return;
    }
    redoStack.push(snapshot());
    restore(before);
    source.status('Undid the last change.');
  }

  public function redo():Void
  {
    final after:Null<String> = redoStack.pop();
    if (after == null)
    {
      source.status('There is nothing to do again.');
      return;
    }
    undoStack.push(snapshot());
    restore(after);
    source.status('Did the change again.');
  }

  public function revert():Void
  {
    if (!unsaved) return;
    undoStack.push(snapshot());
    redoStack = [];
    restore(saved);
    source.status('Back to how it was saved. Undo brings the changes back.');
  }

  public function unlessUnsaved(action:Void->Void):Void
  {
    if (!unsaved)
    {
      action();
      return;
    }
    Dialogs.confirm('This ${source.name} has changes that were not saved.\n\nContinue without saving them?', 'Unsaved Changes', action);
  }

  public function continueFrom(other:EditorDocument):Void
  {
    path = other.path;
    undoStack = other.undoStack;
    redoStack = other.redoStack;
    saved = other.saved;
  }

  public function modItems(?chosen:Void->EditorDocument):Array<Null<EditorMenuItem>>
  {
    final result:Array<Null<EditorMenuItem>> = [
      for (mod in ScriptFiles.mods()) {text: mod.title, action: () -> (chosen == null ? this : chosen()).saveInMod(mod)}
    ];
    if (result.length == 0) result.push({text: 'No mods are enabled'});
    return result;
  }

  public function save(menuX:Float = 60, menuY:Float = 72):Void
  {
    final file:Null<String> = path;
    if (file != null && !isFromGame(file))
    {
      write(file);
      return;
    }
    final mods:Array<ScriptModTarget> = ScriptFiles.mods();
    if (mods.length == 0)
    {
      saveAs();
      return;
    }
    final items:Array<Null<EditorMenuItem>> = [for (mod in mods) {text: 'Save in ${mod.title}', action: () -> saveInMod(mod)}];
    items.push(null);
    if (file != null) items.push({text: 'Replace the One of the Game', action: () -> write(file)});
    items.push({text: 'Choose a File...', action: saveAs});
    EditorUI.popup(items, menuX, menuY);
  }

  static function isFromGame(file:String):Bool
  {
    if (ScriptFiles.isInMod(file)) return false;
    final clean:String = Path.normalize(file);
    return clean.startsWith('assets/') || clean.indexOf('/assets/') >= 0;
  }

  public function saveInMod(mod:ScriptModTarget):Void
  {
    final relative:String = source.location();
    final file:String = ScriptFiles.pathIn(mod, relative);
    #if sys
    if (file != path && sys.FileSystem.exists(file))
    {
      Dialogs.confirm('$relative already exists in ${mod.title}.\n\nReplace it?', 'Save in a Mod', () -> write(file));
      return;
    }
    #end
    write(file);
  }

  function write(file:String):Void
  {
    try
    {
      ScriptFiles.write(file, snapshot());
      path = file;
      saved = snapshot();
      version++;
      source.status('Saved $file');
    }
    catch (e:Dynamic)
    {
      source.status('Could not write $file: $e');
    }
  }

  public function saveAs():Void
  {
    final text:String = snapshot();
    FileUtil.saveFile('Save the ${source.name}', Bytes.ofString(text), [FileUtil.FILE_FILTER_JSON], function(file:String):Void
    {
      if (file != null && file.length > 0) path = file;
      saved = text;
      version++;
      source.status('Saved $file');
    }, null, Path.withoutDirectory(source.location()));
  }
}
#end
