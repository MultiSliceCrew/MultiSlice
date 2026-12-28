package funkin.ui.debug.anim;

#if FEATURE_ANIMATION_EDITOR
import funkin.data.character.CharacterRegistry;
import funkin.data.stage.StageRegistry;
import funkin.ui.debug.anim.AnimationEditorState.AnimationEditorSide;
import haxe.ui.components.Button;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.HorizontalSlider;
import haxe.ui.components.TextField;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ListView;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.VBox;

/**
 * The panel at the left of the Animation Editor: the animations of the character and how everything is shown.
 */
class AnimationListPanel
{
  static inline final LABEL_WIDTH:Float = 74;

  static inline final NAME_LETTERS:Int = 17;

  public final dock:EditorDock;

  final editor:AnimationEditorState;
  final innerWidth:Float;
  final characterDropDown:DropDown;
  final search:TextField;
  final list:ListView;
  final listed:Array<String> = [];
  final shownTexts:Array<String> = [];
  final onionCheck:CheckBox;
  final onionDropDown:DropDown;
  final stageCheck:CheckBox;
  final guidesCheck:CheckBox;
  final flipCheck:CheckBox;
  final sideButtons:Map<AnimationEditorSide, Button> = [];
  var syncing:Bool = false;

  public function new(editor:AnimationEditorState, width:Float)
  {
    this.editor = editor;
    innerWidth = width - 32;

    final page:VBox = new VBox();
    page.customStyle.padding = 8;
    page.customStyle.verticalSpacing = 6;
    characterDropDown = EditorUI.dropDown(EditorUI.sorted(CharacterRegistry.instance.listEntryIds()), true);
    characterDropDown.onChange = _ -> if (!syncing) haxe.ui.Toolkit.callLater(() -> editor.askCharacter(EditorUI.selectedId(characterDropDown, 'bf')));
    page.addComponent(characterDropDown);
    search = EditorUI.textField('', 'Search animations');
    search.onChange = _ -> refresh(true);
    page.addComponent(search);

    list = new ListView();
    list.percentWidth = 100;
    list.percentHeight = 100;
    if (funkin.ui.haxeui.HaxeUITouch.enabled) list.scrollMode = haxe.ui.constants.ScrollMode.INERTIAL;
    list.onChange = _ ->
    {
      final name:Null<String> = listed[list.selectedIndex];
      if (!syncing && name != null && name != editor.currentName) haxe.ui.Toolkit.callLater(() -> editor.choose(name));
    };
    page.addComponent(list);

    final first:Array<Button> = [
      EditorUI.button('Add', () -> editor.openAddMenu(width, 200)),
      EditorUI.button('Double', editor.duplicateAnimation),
      EditorUI.button('Delete', editor.deleteAnimation)
    ];
    final second:Array<Button> = [EditorUI.button('Move Up', () -> editor.moveAnimation(-1)), EditorUI.button('Move Down', () -> editor.moveAnimation(1))];
    for (buttons in [first, second])
    {
      final row:HBox = EditorUI.row();
      for (button in buttons) row.addComponent(button);
      EditorUI.shareWidth(buttons, width - 16);
      page.addComponent(row);
    }

    final built = EditorUI.panel(100, 100);
    final view:VBox = built.content;
    view.addComponent(EditorUI.title('Ghost'));
    onionCheck = EditorUI.check('Show a ghost behind', true, value -> editor.setGhost(value));
    view.addComponent(onionCheck);
    onionDropDown = EditorUI.dropDown([]);
    onionDropDown.onChange = _ -> if (!syncing) editor.setGhostAnimation(EditorUI.selectedId(onionDropDown, ''));
    view.addComponent(EditorUI.labeled('Pose', onionDropDown, LABEL_WIDTH));
    view.addComponent(EditorUI.check('It moves too', false, value -> editor.ghostMoves = value));
    view.addComponent(EditorUI.check('In front', false, value -> editor.setGhostInFront(value)));
    final alphaSlider:HorizontalSlider = new HorizontalSlider();
    alphaSlider.percentWidth = 100;
    alphaSlider.min = 5;
    alphaSlider.max = 100;
    alphaSlider.pos = 45;
    alphaSlider.onChange = _ -> editor.setGhostAlpha(alphaSlider.pos / 100);
    view.addComponent(EditorUI.labeled('Opacity', alphaSlider, LABEL_WIDTH));
    final keepButton:Button = EditorUI.button('Use This Frame as the Ghost', editor.freezeGhost);
    keepButton.width = innerWidth;
    keepButton.height = 34;
    view.addComponent(keepButton);

    view.addComponent(EditorUI.title('Stage'));
    stageCheck = EditorUI.check('Show the stage (B)', true, value -> editor.setStageVisible(value));
    view.addComponent(stageCheck);
    final stageDropDown:DropDown = EditorUI.dropDown(EditorUI.sorted(StageRegistry.instance.listEntryIds()), true);
    EditorUI.select(stageDropDown, AnimationEditorState.DEFAULT_STAGE);
    stageDropDown.onChange = _ -> haxe.ui.Toolkit.callLater(() -> editor.loadStage(EditorUI.selectedId(stageDropDown, AnimationEditorState.DEFAULT_STAGE)));
    view.addComponent(stageDropDown);
    final sideRow:HBox = EditorUI.row();
    final sides:Array<Button> = [];
    for (item in [{text: 'Opponent', side: OPPONENT}, {text: 'GF', side: GIRLFRIEND}, {text: 'Player', side: PLAYER}])
    {
      final button:Button = EditorUI.toggle(item.text, () -> editor.setSide(item.side));
      button.customStyle.fontSize = 12;
      sideButtons.set(item.side, button);
      sides.push(button);
      sideRow.addComponent(button);
    }
    EditorUI.shareWidth(sides, innerWidth);
    view.addComponent(sideRow);
    flipCheck = EditorUI.check('Flip (F)', false, value -> editor.setFlipped(value));
    view.addComponent(flipCheck);

    view.addComponent(EditorUI.title('Guides'));
    guidesCheck = EditorUI.check('Box, feet and camera (G)', true, value -> editor.showGuides = value);
    view.addComponent(guidesCheck);
    final backgrounds:HBox = EditorUI.row();
    final colors:Array<Button> = [
      for (item in [{text: 'Dark', color: 0xFF262B36}, {text: 'Gray', color: 0xFF7A8290}, {text: 'Light', color: 0xFFE4E6EA}, {text: 'Green', color: 0xFF2FBF4F}])
        EditorUI.button(item.text, () -> editor.setBackground(item.color))
    ];
    for (button in colors)
    {
      button.customStyle.fontSize = 12;
      backgrounds.addComponent(button);
    }
    EditorUI.shareWidth(colors, innerWidth);
    view.addComponent(EditorUI.label('Color without the stage'));
    view.addComponent(backgrounds);

    dock = new EditorDock([
      {title: 'Animations', icon: 'list', content: page},
      {title: 'View', icon: 'stage', content: built.scroll}
    ], width);
  }

  public function refreshView():Void
  {
    for (side => button in sideButtons) EditorUI.setOn(button, side == editor.side);
    if (onionCheck.selected != editor.ghostVisible) onionCheck.selected = editor.ghostVisible;
    if (stageCheck.selected != editor.stageVisible) stageCheck.selected = editor.stageVisible;
    if (guidesCheck.selected != editor.showGuides) guidesCheck.selected = editor.showGuides;
    if (flipCheck.selected != editor.flipped) flipCheck.selected = editor.flipped;
  }

  /**
   * Shows the animations of the character again.
   */
  public function refresh(force:Bool = false):Void
  {
    final document:Null<CharacterDocument> = editor.document;
    if (document == null) return;
    syncing = true;
    if (EditorUI.selectedId(characterDropDown, '') != document.id) EditorUI.select(characterDropDown, document.id);
    final wanted:String = StringTools.trim(search.text ?? '').toLowerCase();
    final names:Array<String> = [];
    final texts:Array<String> = [];
    final missing:Array<Bool> = [];
    for (animation in document.animations)
    {
      if (wanted != '' && animation.name.toLowerCase().indexOf(wanted) < 0) continue;
      names.push(animation.name);
      missing.push(editor.isMissing(animation.name));
      final x:String = EditorUI.formatNumber(animation.offsets[0], 1);
      final y:String = EditorUI.formatNumber(animation.offsets[1], 1);
      final short:String = animation.name.length > NAME_LETTERS ? animation.name.substr(0, NAME_LETTERS - 1) + '…' : animation.name;
      texts.push('${StringTools.rpad(short, ' ', NAME_LETTERS)} $x, $y');
    }
    if (force || names.join('|') != listed.join('|') || texts.join('|') != shownTexts.join('|'))
    {
      final sameNames:Bool = names.join('|') == listed.join('|');
      listed.resize(0);
      shownTexts.resize(0);
      if (!sameNames || force)
      {
        list.dataSource.allowCallbacks = false;
        list.dataSource.clear();
      }
      for (index => name in names)
      {
        listed.push(name);
        shownTexts.push(texts[index]);
        final item = {text: texts[index], color: missing[index] ? '#FF7A7A' : '#E8ECF6'};
        if (!sameNames || force) list.dataSource.add(item);
        else if (list.dataSource.get(index).text != texts[index]) list.dataSource.update(index, item);
      }
      if (!sameNames || force)
      {
        list.dataSource.allowCallbacks = true;
        EditorUI.setItems(onionDropDown, [for (animation in document.animations) animation.name], editor.ghostName);
      }
    }
    final index:Int = listed.indexOf(editor.currentName);
    if (list.selectedIndex != index) list.selectedIndex = index;
    if (EditorUI.selectedId(onionDropDown, '') != editor.ghostName) EditorUI.select(onionDropDown, editor.ghostName);
    syncing = false;
    refreshView();
  }
}
#end
