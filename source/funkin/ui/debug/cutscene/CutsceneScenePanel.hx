package funkin.ui.debug.cutscene;

#if FEATURE_HAXEUI
import funkin.data.character.CharacterRegistry;
import funkin.data.song.SongRegistry;
import funkin.data.stage.StageRegistry;
import funkin.play.cutscene.custom.CutsceneData;
import funkin.play.cutscene.custom.CutsceneData.CutsceneFileData;
import funkin.play.song.Song;
import haxe.ui.components.Button;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.components.TextField;
import haxe.ui.containers.HBox;
import haxe.ui.containers.VBox;

class CutsceneScenePanel
{
  static inline final LABEL_WIDTH:Float = 74;

  public final dock:EditorDock;

  final editor:CutsceneEditorState;
  final songDropDown:DropDown;
  final variationDropDown:DropDown;
  final triggerDropDown:DropDown;
  final nameField:TextField;
  final lengthStepper:NumberStepper;
  final storyCheck:CheckBox;
  final skipCheck:CheckBox;
  final hudCheck:CheckBox;
  final stageDropDown:DropDown;
  final characterDropDowns:Map<String, DropDown> = [];
  final fileLabel:Label;
  var syncing:Bool = true;
  var shownVersion:Int = -1;
  var variationsOf:String = '';

  public function new(editor:CutsceneEditorState, width:Float)
  {
    this.editor = editor;
    final inner:Float = width - 32;

    final adding = EditorUI.panel(100, 100);
    adding.content.customStyle.verticalSpacing = 6;
    for (group in CutsceneEvents.GROUPS)
    {
      adding.content.addComponent(EditorUI.title(group.name));
      var row:Null<HBox> = null;
      for (index => type in group.types)
      {
        if (index % 2 == 0)
        {
          row = EditorUI.row();
          adding.content.addComponent(row);
        }
        final view = CutsceneEvents.view(type);
        final button:Button = EditorUI.button(view.name, () -> editor.addEvent(type));
        button.width = Math.floor((inner - 5) / 2);
        button.tooltip = view.hint;
        row?.addComponent(button);
      }
    }

    final about = EditorUI.panel(100, 100);
    final content:VBox = about.content;
    content.customStyle.verticalSpacing = 6;
    content.addComponent(EditorUI.title('When It Plays'));
    songDropDown = new DropDown();
    songDropDown.percentWidth = 100;
    songDropDown.searchable = true;
    songDropDown.dataSource.add({id: '', text: 'Choose a song'});
    for (id in EditorUI.sorted(SongRegistry.instance.listEntryIds())) songDropDown.dataSource.add({id: id, text: id});
    EditorUI.select(songDropDown, editor.data.song);
    funkin.ui.haxeui.HaxeUITouch.applyTouchSize(songDropDown);
    songDropDown.onChange = _ -> set('song', () -> editor.data.song = EditorUI.selectedId(songDropDown, editor.data.song));
    content.addComponent(EditorUI.labeled('Song', songDropDown, LABEL_WIDTH));
    variationDropDown = EditorUI.dropDown([editor.data.variation]);
    variationDropDown.onChange = _ -> set('variation', () -> editor.data.variation = EditorUI.selectedId(variationDropDown, Constants.DEFAULT_VARIATION));
    content.addComponent(EditorUI.labeled('Variation', variationDropDown, LABEL_WIDTH));
    triggerDropDown = new DropDown();
    triggerDropDown.percentWidth = 100;
    for (trigger in CutsceneData.TRIGGERS) triggerDropDown.dataSource.add({id: trigger, text: trigger == 'start' ? 'Before the song' : 'After the song'});
    EditorUI.select(triggerDropDown, editor.data.trigger);
    funkin.ui.haxeui.HaxeUITouch.applyTouchSize(triggerDropDown);
    triggerDropDown.onChange = _ -> set('trigger', () -> editor.data.trigger = EditorUI.selectedId(triggerDropDown, 'start'));
    content.addComponent(EditorUI.labeled('When', triggerDropDown, LABEL_WIDTH));
    final songRow:HBox = EditorUI.row();
    final songButtons:Array<Button> = [
      EditorUI.button('Open Its Cutscene', editor.openFromSong),
      EditorUI.button('Use Its Stage', editor.useSongSetup)
    ];
    for (button in songButtons)
    {
      button.customStyle.fontSize = 12;
      songRow.addComponent(button);
    }
    EditorUI.shareWidth(songButtons, inner);
    content.addComponent(songRow);

    storyCheck = EditorUI.check('Only in Story Mode', editor.data.storyOnly, value -> set('story', () -> editor.data.storyOnly = value));
    content.addComponent(storyCheck);
    skipCheck = EditorUI.check('It can be skipped', editor.data.skippable, value -> set('skip', () -> editor.data.skippable = value));
    content.addComponent(skipCheck);
    hudCheck = EditorUI.check('Hide the arrows and health', editor.data.hideHUD, value -> set('hud', () -> editor.data.hideHUD = value));
    content.addComponent(hudCheck);

    content.addComponent(EditorUI.title('Scene'));
    stageDropDown = EditorUI.dropDown(EditorUI.sorted(StageRegistry.instance.listEntryIds()), true, editor.data.stage);
    stageDropDown.onChange = _ -> set('stage', () -> editor.data.stage = EditorUI.selectedId(stageDropDown, editor.data.stage), true);
    content.addComponent(EditorUI.labeled('Stage', stageDropDown, LABEL_WIDTH));
    final characters:Array<String> = EditorUI.sorted(CharacterRegistry.instance.listEntryIds());
    characters.unshift('none');
    for (part in [{field: 'player', name: 'Player'}, {field: 'opponent', name: 'Opponent'}, {field: 'girlfriend', name: 'Girlfriend'}])
    {
      final input:DropDown = EditorUI.dropDown(characters, true, Reflect.field(editor.data.characters, part.field) ?? 'none');
      input.onChange = _ -> set(part.field, () -> Reflect.setField(editor.data.characters, part.field, EditorUI.selectedId(input, 'none')), true);
      characterDropDowns.set(part.field, input);
      content.addComponent(EditorUI.labeled(part.name, input, LABEL_WIDTH));
    }

    content.addComponent(EditorUI.title('File'));
    nameField = EditorUI.textField(editor.data.name, 'New Cutscene');
    nameField.onChange = _ -> set('name', () -> editor.data.name = nameField.text ?? '');
    content.addComponent(EditorUI.labeled('Name', nameField, LABEL_WIDTH));
    lengthStepper = EditorUI.stepper(editor.data.length, 0.1, 3600, 0.5, 3);
    lengthStepper.onChange = _ -> if (!syncing) editor.setLength(EditorUI.stepperValue(lengthStepper, editor.data.length));
    content.addComponent(EditorUI.labeled('Seconds', lengthStepper, LABEL_WIDTH));
    fileLabel = EditorUI.wrapLabel('');
    fileLabel.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    content.addComponent(fileLabel);

    dock = new EditorDock([
      {title: 'Add', icon: 'plus', content: adding.scroll},
      {title: 'Cutscene', icon: 'song', content: about.scroll}
    ], width);
  }

  function set(key:String, change:Void->Void, rebuild:Bool = false):Void
  {
    if (!syncing) editor.changeFile(key, change, rebuild);
  }

  public function refresh():Void
  {
    if (shownVersion == editor.version) return;
    shownVersion = editor.version;
    final data:CutsceneFileData = editor.data;
    syncing = true;
    if (!EditorUI.select(songDropDown, data.song)) songDropDown.selectedIndex = 0;
    if (variationsOf != data.song)
    {
      variationsOf = data.song;
      final song:Null<Song> = data.song == '' ? null : SongRegistry.instance.fetchEntry(data.song);
      EditorUI.setItems(variationDropDown, song != null && song.variations.length > 0 ? song.variations.copy() : [Constants.DEFAULT_VARIATION]);
    }
    EditorUI.select(variationDropDown, data.variation);
    EditorUI.select(triggerDropDown, data.trigger);
    if (nameField.text != data.name) nameField.text = data.name;
    lengthStepper.pos = data.length;
    storyCheck.selected = data.storyOnly;
    skipCheck.selected = data.skippable;
    hudCheck.selected = data.hideHUD;
    EditorUI.select(stageDropDown, data.stage);
    for (field => input in characterDropDowns) EditorUI.select(input, Reflect.field(data.characters, field) ?? 'none');
    fileLabel.text = data.song == '' ? 'Choose the song that plays it.' : 'It goes in ${editor.location()} of a mod.';
    syncing = false;
  }

  public function openScene():Void
  {
    dock.open(1);
  }
}
#end
