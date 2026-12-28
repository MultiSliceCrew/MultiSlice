package funkin.ui.debug.modchart;

#if FEATURE_HAXEUI
import funkin.play.modchart.ModchartData;
import funkin.play.modchart.ModchartManager;
import haxe.ui.components.Button;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.TextField;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ListView;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.VBox;

/**
 * The panel at the left of the Modchart Editor: every effect, the presets and the song.
 */
class ModchartLibrary
{
  public final dock:EditorDock;

  public var songDropDown(default, null):DropDown;
  public var chartDropDown(default, null):DropDown;

  final editor:ModchartEditorState;
  final innerWidth:Float;
  final search:TextField;
  final effectList:ListView;
  final effectHint:Label;
  final presetList:ListView;
  final presetHint:Label;
  final targetButtons:Map<String, Array<Button>> = [];
  final effects:Array<Null<String>> = [];
  final presets:Array<Null<String>> = [];
  var effect:String = 'x';
  var preset:String = '';
  var syncing:Bool = false;

  public function new(editor:ModchartEditorState, width:Float)
  {
    this.editor = editor;
    innerWidth = width - 16;

    final effectPage:VBox = page();
    search = EditorUI.textField('', 'Search effects');
    search.onChange = _ -> fillEffects();
    effectPage.addComponent(search);
    effectList = list();
    effectList.onChange = _ -> if (!syncing) pickEffect(effects[effectList.selectedIndex]);
    effectPage.addComponent(effectList);
    effectHint = EditorUI.wrapLabel('');
    effectHint.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    effectPage.addComponent(effectHint);
    effectPage.addComponent(targetRow());
    final addButton:Button = EditorUI.button('Add at Playhead', () -> editor.addAt(effect, editor.snapBeat(editor.currentBeat())));
    addButton.percentWidth = 100;
    addButton.height = 38;
    addButton.icon = EditorToolbar.picture('plus');
    effectPage.addComponent(addButton);

    final presetPage:VBox = page();
    presetList = list();
    presetList.onChange = _ -> if (!syncing) pickPreset(presets[presetList.selectedIndex]);
    presetPage.addComponent(presetList);
    presetHint = EditorUI.wrapLabel('Choose a preset to see what it does.');
    presetHint.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    presetPage.addComponent(presetHint);
    presetPage.addComponent(targetRow());
    final insertButton:Button = EditorUI.button('Insert at Playhead', () -> if (preset != '') editor.insertPreset(preset));
    insertButton.percentWidth = 100;
    insertButton.height = 38;
    insertButton.icon = EditorToolbar.picture('preset');
    presetPage.addComponent(insertButton);

    dock = new EditorDock([
      {title: 'Effects', icon: 'wave', content: effectPage},
      {title: 'Presets', icon: 'preset', content: presetPage},
      {title: 'Song', icon: 'song', content: songPage()}
    ], width);

    fillEffects();
    fillPresets();
    pickEffect(effect);
    refreshTarget();
  }

  function page():VBox
  {
    final result:VBox = new VBox();
    result.customStyle.padding = 8;
    result.customStyle.verticalSpacing = 6;
    return result;
  }

  function list():ListView
  {
    final result:ListView = new ListView();
    result.percentWidth = 100;
    result.percentHeight = 100;
    if (funkin.ui.haxeui.HaxeUITouch.enabled) result.scrollMode = haxe.ui.constants.ScrollMode.INERTIAL;
    return result;
  }

  function targetRow():HBox
  {
    final row:HBox = EditorUI.row();
    final made:Array<Button> = [];
    for (target in ModchartData.TARGETS)
    {
      final button:Button = EditorUI.toggle(ModchartInspector.targetName(target), () -> editor.setNewTarget(target));
      made.push(button);
      row.addComponent(button);
      if (!targetButtons.exists(target)) targetButtons.set(target, []);
      targetButtons.get(target).push(button);
    }
    EditorUI.shareWidth(made, innerWidth);
    return row;
  }

  public function refreshTarget():Void
  {
    for (target => buttons in targetButtons)
      for (button in buttons)
        EditorUI.setOn(button, target == editor.newTarget);
  }

  static function hex(color:flixel.util.FlxColor):String
  {
    return '#' + StringTools.hex((color : Int) & 0xFFFFFF, 6);
  }

  function fillEffects():Void
  {
    final wanted:String = StringTools.trim(search.text ?? '').toLowerCase();
    syncing = true;
    effects.resize(0);
    effectList.dataSource.allowCallbacks = false;
    effectList.dataSource.clear();
    for (category in ModchartData.CATEGORIES)
    {
      final all:Array<String> = category.name == 'Custom' ? category.modifiers.concat([for (name in ModchartManager.listCustomModifiers()) if (!category.modifiers.contains(name)) name]) : category.modifiers;
      final found:Array<String> = [
        for (modifier in all)
          if (wanted == '' || modifier.toLowerCase().indexOf(wanted) >= 0 || ModchartData.getModifierDescription(modifier).toLowerCase().indexOf(wanted) >= 0) modifier
      ];
      if (found.length == 0) continue;
      effectList.dataSource.add({text: category.name.toUpperCase(), color: hex(ModchartTimelineView.categoryColor(category.name))});
      effects.push(null);
      for (modifier in found)
      {
        effectList.dataSource.add({text: '   $modifier', color: '#E8ECF6'});
        effects.push(modifier);
      }
    }
    effectList.dataSource.allowCallbacks = true;
    effectList.selectedIndex = effects.indexOf(effect);
    syncing = false;
  }

  function fillPresets():Void
  {
    syncing = true;
    presetList.dataSource.allowCallbacks = false;
    var group:String = '';
    for (entry in ModchartPresets.LIST)
    {
      if (entry.group != group)
      {
        group = entry.group;
        presetList.dataSource.add({text: group.toUpperCase(), color: hex(ModchartTimelineView.categoryColor(group == 'Turn' ? 'Notes' : group))});
        presets.push(null);
      }
      presetList.dataSource.add({text: '   ${entry.name}', color: '#E8ECF6'});
      presets.push(entry.name);
    }
    presetList.dataSource.allowCallbacks = true;
    syncing = false;
  }

  function pickEffect(modifier:Null<String>):Void
  {
    if (modifier == null)
    {
      syncing = true;
      effectList.selectedIndex = effects.indexOf(effect);
      syncing = false;
      return;
    }
    effect = modifier;
    effectHint.text = '$modifier: ${ModchartData.getModifierDescription(modifier)}';
  }

  function pickPreset(name:Null<String>):Void
  {
    if (name == null)
    {
      syncing = true;
      presetList.selectedIndex = presets.indexOf(preset);
      syncing = false;
      return;
    }
    preset = name;
    presetHint.text = ModchartPresets.find(name)?.hint ?? '';
  }

  /**
   * The effect chosen in the list, which the add shortcuts use.
   */
  public function chosenEffect():String return effect;

  function songPage():ScrollView
  {
    final built = EditorUI.panel(100, 100);
    final content:VBox = built.content;
    content.addComponent(EditorUI.label('Song'));
    songDropDown = EditorUI.dropDown(EditorUI.sorted(funkin.data.song.SongRegistry.instance.listEntryIds()), true);
    songDropDown.onChange = _ -> editor.populateCharts();
    content.addComponent(songDropDown);
    content.addComponent(EditorUI.label('Chart'));
    chartDropDown = EditorUI.dropDown([]);
    content.addComponent(chartDropDown);
    for (item in [
      {text: 'Load Song and Modchart', action: () -> editor.loadSelectedSong(true)},
      {text: 'Load Only the Song', action: () -> editor.loadSelectedSong(false)},
      {text: 'Use the Demo Notes', action: editor.useDemo}
    ])
    {
      final button:Button = EditorUI.button(item.text, item.action);
      button.width = innerWidth - 16;
      button.height = 36;
      content.addComponent(button);
    }
    final hint:Label = EditorUI.wrapLabel('Save the modchart as SONG-modchart.json next to the chart, in gameplay/songs/SONG/ of your mod.');
    hint.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    content.addComponent(hint);
    return built.scroll;
  }
}
#end
