package funkin.ui.debug.script;

#if FEATURE_HAXEUI
import funkin.ui.debug.script.ScriptFiles.ScriptFile;
import funkin.ui.debug.script.ScriptFiles.ScriptModTarget;
import funkin.ui.debug.script.ScriptTemplates.ScriptLanguage;
import funkin.ui.debug.script.ai.SliceAI;
import funkin.ui.haxeui.HaxeUITouch;
import haxe.ui.components.Button;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.TextArea;
import haxe.ui.components.TextField;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ListView;
import haxe.ui.containers.VBox;

class ScriptSidePanel
{
  static final EVERYWHERE:String = 'Everywhere';

  static final ANY:String = 'All types';

  static final LANGUAGES:Array<ScriptLanguage> = [HSCRIPT, LUA, LUAU, LUAJ, MULTISCRIPT, PYTHON, JAVASCRIPT];

  static final SAME:String = 'Same as the open script';

  static final NO_MOD:String = 'Choose when saving';

  public final dock:EditorDock;

  public var files(default, null):Array<ScriptFile> = [];

  final editor:ScriptEditorState;

  final innerWidth:Float;

  final search:TextField;

  final ownerDropDown:DropDown;

  final typeDropDown:DropDown;

  final list:ListView;

  final countLabel:Label;

  final templateDropDown:DropDown;

  final idField:TextField;

  final modDropDown:DropDown;

  final pathLabel:Label;

  final prompt:TextArea;

  final aiLanguage:DropDown;

  var shown:Array<ScriptFile> = [];

  var targets:Array<ScriptModTarget> = [];

  var syncing:Bool = false;

  var listed:Bool = false;

  public function new(editor:ScriptEditorState, width:Float)
  {
    this.editor = editor;
    innerWidth = width - 32;

    final page:VBox = new VBox();
    page.customStyle.padding = 8;
    page.customStyle.verticalSpacing = 6;
    search = EditorUI.textField('', 'Search files');
    search.onChange = _ -> refreshList();
    page.addComponent(search);
    final filters:HBox = EditorUI.row();
    ownerDropDown = EditorUI.dropDown([EVERYWHERE]);
    typeDropDown = EditorUI.dropDown([ANY].concat([for (language in LANGUAGES) (language : String)]));
    for (dropDown in [ownerDropDown, typeDropDown])
    {
      dropDown.percentWidth = 50;
      dropDown.onChange = _ -> if (!syncing) refreshList();
      filters.addComponent(dropDown);
    }
    page.addComponent(filters);
    list = new ListView();
    list.percentWidth = 100;
    list.percentHeight = 100;
    list.virtual = true;
    if (HaxeUITouch.enabled) list.scrollMode = haxe.ui.constants.ScrollMode.INERTIAL;
    list.onChange = _ ->
    {
      final file:Null<ScriptFile> = shown[list.selectedIndex];
      if (!syncing && file != null) haxe.ui.Toolkit.callLater(() -> editor.openFile(file.id));
    };
    page.addComponent(list);
    final buttons:HBox = EditorUI.row();
    countLabel = EditorUI.label('');
    countLabel.percentWidth = 100;
    countLabel.verticalAlign = 'center';
    countLabel.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    buttons.addComponent(countLabel);
    buttons.addComponent(EditorUI.button('Refresh', refreshFiles));
    page.addComponent(buttons);

    final built = EditorUI.panel(100, 100);
    final create:VBox = built.content;
    create.addComponent(EditorUI.title('New script'));
    templateDropDown = EditorUI.dropDown(ScriptTemplates.NAMES);
    templateDropDown.onChange = _ -> showPath();
    create.addComponent(templateDropDown);
    create.addComponent(EditorUI.wrapLabel('Id of the song, stage or character'));
    idField = EditorUI.textField('my-song', 'my-song');
    idField.onChange = _ -> showPath();
    create.addComponent(idField);
    create.addComponent(EditorUI.wrapLabel('Mod'));
    modDropDown = EditorUI.dropDown([NO_MOD]);
    modDropDown.onChange = _ -> showPath();
    create.addComponent(modDropDown);
    pathLabel = EditorUI.wrapLabel('');
    pathLabel.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    create.addComponent(pathLabel);
    final createButton:Button = EditorUI.button('Create', createFromTemplate);
    createButton.width = innerWidth;
    create.addComponent(createButton);

    final asked = EditorUI.panel(100, 100);
    final ai:VBox = asked.content;
    ai.addComponent(EditorUI.title(SliceAI.NAME));
    ai.addComponent(EditorUI.wrapLabel('Say what the script should do, in English or Portuguese. Put the names of images, sounds, texts and characters in quotes.'));
    prompt = new TextArea();
    prompt.percentWidth = 100;
    prompt.height = 120;
    prompt.placeholder = 'Every 2 beats zoom the camera...';
    ai.addComponent(prompt);
    aiLanguage = EditorUI.dropDown([SAME].concat([for (language in LANGUAGES) if (language != PYTHON && language != JAVASCRIPT) (language : String)]));
    ai.addComponent(aiLanguage);
    final examples:DropDown = EditorUI.dropDown(['Examples'].concat(SliceAI.EXAMPLES));
    examples.onChange = _ -> if (examples.selectedIndex > 0) prompt.text = SliceAI.EXAMPLES[examples.selectedIndex - 1];
    ai.addComponent(examples);
    final generateButton:Button = EditorUI.button('Write the Script', generate);
    generateButton.width = innerWidth;
    ai.addComponent(generateButton);

    dock = new EditorDock([
      {title: 'Files', icon: 'open', content: page},
      {title: 'New', icon: 'new', content: built.scroll},
      {title: 'AI', icon: 'wave', content: asked.scroll}
    ], width);
  }

  public function refreshFiles():Void
  {
    ScriptCompletion.forget();
    files = ScriptFiles.list();
    targets = ScriptFiles.mods();
    final owners:Array<String> = [EVERYWHERE];
    for (file in files) if (owners.indexOf(file.owner) < 0) owners.push(file.owner);
    syncing = true;
    EditorUI.setItems(ownerDropDown, owners, EditorUI.selectedId(ownerDropDown, EVERYWHERE));
    EditorUI.setItems(modDropDown, [NO_MOD].concat([for (target in targets) target.id]), listed ? EditorUI.selectedId(modDropDown, NO_MOD) : (targets.length > 0 ? targets[0].id : NO_MOD));
    listed = true;
    syncing = false;
    refreshList();
    showPath();
  }

  function refreshList():Void
  {
    final query:String = StringTools.trim(search.text ?? '').toLowerCase();
    final owner:String = EditorUI.selectedId(ownerDropDown, EVERYWHERE);
    final type:String = EditorUI.selectedId(typeDropDown, ANY);
    shown = [
      for (file in files)
        if ((owner == EVERYWHERE || file.owner == owner)
          && (type == ANY || (ScriptLanguage.fromPath(file.name) : String) == type)
          && (query.length == 0 || '${file.folder}/${file.name}'.toLowerCase().contains(query))) file
    ];
    syncing = true;
    list.dataSource.clear();
    for (file in shown) list.dataSource.add({text: labelOf(file)});
    list.selectedIndex = -1;
    syncing = false;
    countLabel.text = '${shown.length} files';
  }

  static function labelOf(file:ScriptFile):String
  {
    final parts:Array<String> = file.folder.split('/');
    final plain:String = haxe.io.Path.withoutExtension(file.name).toLowerCase();
    while (parts.length > 1 && (parts[parts.length - 1].toLowerCase() == plain || parts[parts.length - 1] == 'scripts')) parts.pop();
    final folder:String = parts[parts.length - 1];
    return folder.length == 0 || folder == 'scripts' ? file.name : '${file.name}   $folder';
  }

  function template():String
  {
    return EditorUI.selectedId(templateDropDown, ScriptTemplates.NAMES[0]);
  }

  function targetPath():{name:String, folder:String, path:Null<String>}
  {
    final chosen:String = template();
    final language:ScriptLanguage = ScriptTemplates.language(chosen);
    final written:String = ~/[^\w\-.]+/g.replace(StringTools.trim(idField.text ?? ''), '-');
    final id:String = written.length > 0 ? written : 'my-song';
    final name:String = (language == HSCRIPT ? ScriptTemplates.toClassName(id) : id) + '.' + ScriptTemplates.extensionOf(chosen);
    final folder:String = ScriptFiles.folderFor(chosen, language, id);
    final mod:String = EditorUI.selectedId(modDropDown, NO_MOD);
    for (target in targets) if (target.id == mod) return {name: name, folder: folder, path: haxe.io.Path.join([target.path, folder, name])};
    return {name: name, folder: folder, path: null};
  }

  function showPath():Void
  {
    if (syncing) return;
    final target = targetPath();
    pathLabel.text = '${target.folder}/${target.name}';
  }

  function createFromTemplate():Void
  {
    final target = targetPath();
    final written:String = StringTools.trim(idField.text ?? '');
    editor.newDocument(target.name, ScriptTemplates.get(template(), written.length > 0 ? written : 'my-song'), target.path, '${target.folder}/${target.name}');
  }

  function generate():Void
  {
    final text:String = StringTools.trim(prompt.text ?? '');
    if (text.length == 0)
    {
      editor.setStatus('Write what the script should do first.');
      return;
    }
    final chosen:String = EditorUI.selectedId(aiLanguage, SAME);
    var language:ScriptLanguage = editor.current.language;
    for (item in LANGUAGES) if ((item : String) == chosen) language = item;
    final id:String = StringTools.trim(idField.text ?? '');
    final result = SliceAI.generate(text, language, id.length > 0 ? id : 'ai-script');
    if (!result.understood)
    {
      editor.log('${SliceAI.NAME} found nothing to do in that text. Use words like zoom, shake, flash, sprite, text, move, fade, health, sound, wave or spin, with a moment like every beat, on note hit or when the song starts.', true);
      return;
    }
    editor.newDocument(result.fileName, result.code, null, null);
    editor.log('${SliceAI.NAME} wrote ${result.fileName}:');
    for (line in result.summary) editor.log('  - $line');
  }
}
#end
