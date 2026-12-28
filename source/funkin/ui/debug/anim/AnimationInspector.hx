package funkin.ui.debug.anim;

#if FEATURE_ANIMATION_EDITOR
import funkin.data.animation.AnimationData;
import haxe.ui.components.Button;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.components.TextField;
import haxe.ui.containers.HBox;
import haxe.ui.containers.VBox;

/**
 * The panel at the right of the Animation Editor: the chosen animation and the character.
 */
class AnimationInspector
{
  static inline final LABEL_WIDTH:Float = 82;

  public final dock:EditorDock;

  final editor:AnimationEditorState;
  final innerWidth:Float;
  final fields:VBox;
  final hint:Label;
  final nameField:TextField;
  final prefixDropDown:DropDown;
  final framesField:TextField;
  final rateStepper:NumberStepper;
  final loopCheck:CheckBox;
  final flipXCheck:CheckBox;
  final flipYCheck:CheckBox;
  final offsetX:NumberStepper;
  final offsetY:NumberStepper;

  final characterName:TextField;
  final scaleStepper:NumberStepper;
  final pixelCheck:CheckBox;
  final flipCheck:CheckBox;
  final singStepper:NumberStepper;
  final danceStepper:NumberStepper;
  final placeX:NumberStepper;
  final placeY:NumberStepper;
  final cameraX:NumberStepper;
  final cameraY:NumberStepper;
  final startDropDown:DropDown;
  final sheetLabel:Label;

  final shown:Map<NumberStepper, Float> = [];
  var syncing:Bool = false;
  var shownPrefixes:Null<Array<String>> = null;

  public function new(editor:AnimationEditorState, width:Float)
  {
    this.editor = editor;
    innerWidth = width - 32;

    final built = EditorUI.panel(100, 100);
    final content:VBox = built.content;
    hint = EditorUI.wrapLabel('');
    hint.customStyle.color = 0xFF7A7A;
    content.addComponent(hint);
    fields = new VBox();
    fields.percentWidth = 100;
    fields.customStyle.verticalSpacing = 6;
    content.addComponent(fields);

    nameField = EditorUI.textField('');
    nameField.onChange = _ -> if (!syncing) editor.renameAnimation(StringTools.trim(nameField.text ?? ''));
    fields.addComponent(EditorUI.labeled('Name', nameField, LABEL_WIDTH));

    fields.addComponent(EditorUI.title('Position'));
    offsetX = numberField(-10000, 10000, 1, 1, value -> editor.setOffset(value, null));
    offsetY = numberField(-10000, 10000, 1, 1, value -> editor.setOffset(null, value));
    fields.addComponent(EditorUI.labeled('Offset X', offsetX, LABEL_WIDTH));
    fields.addComponent(EditorUI.labeled('Offset Y', offsetY, LABEL_WIDTH));
    final arrows:Array<Button> = [];
    final arrowRow:HBox = EditorUI.row();
    for (item in [{icon: 'left', x: -1, y: 0}, {icon: 'up', x: 0, y: -1}, {icon: 'down', x: 0, y: 1}, {icon: 'right', x: 1, y: 0}])
    {
      final button:Button = EditorUI.button('', () -> {});
      button.icon = EditorToolbar.picture(item.icon);
      button.onClick = null;
      haxe.ui.util.RepeatPress.attach(button, count -> editor.nudge(item.x, item.y, count == 0));
      arrows.push(button);
      arrowRow.addComponent(button);
    }
    EditorUI.shareWidth(arrows, innerWidth);
    fields.addComponent(arrowRow);
    final offsetButtons:Array<Button> = [
      EditorUI.button('Copy', editor.copyOffset),
      EditorUI.button('Paste', editor.pasteOffset),
      EditorUI.button('Zero', () -> editor.setOffset(0, 0))
    ];
    final offsetRow:HBox = EditorUI.row();
    for (button in offsetButtons) offsetRow.addComponent(button);
    EditorUI.shareWidth(offsetButtons, innerWidth);
    fields.addComponent(offsetRow);

    fields.addComponent(EditorUI.title('Frames'));
    prefixDropDown = EditorUI.dropDown([], true);
    prefixDropDown.onChange = _ -> if (!syncing) editor.setPrefix(EditorUI.selectedId(prefixDropDown, ''));
    fields.addComponent(EditorUI.labeled('In the sheet', prefixDropDown, LABEL_WIDTH));
    framesField = EditorUI.textField('', 'All of them');
    framesField.onChange = _ -> if (!syncing) editor.setIndices(framesField.text ?? '');
    fields.addComponent(EditorUI.labeled('Only these', framesField, LABEL_WIDTH));
    rateStepper = numberField(1, 240, 1, 0, value -> editor.edit(animation -> animation.frameRate = Std.int(value)));
    fields.addComponent(EditorUI.labeled('Speed', rateStepper, LABEL_WIDTH));
    loopCheck = EditorUI.check('Repeats', false, value -> if (!syncing) editor.edit(animation -> animation.looped = value));
    flipXCheck = EditorUI.check('Flipped sideways', false, value -> if (!syncing) editor.edit(animation -> animation.flipX = value));
    flipYCheck = EditorUI.check('Upside down', false, value -> if (!syncing) editor.edit(animation -> animation.flipY = value));
    for (check in [loopCheck, flipXCheck, flipYCheck]) fields.addComponent(check);

    final other = EditorUI.panel(100, 100);
    final character:VBox = other.content;
    sheetLabel = EditorUI.wrapLabel('');
    sheetLabel.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    character.addComponent(sheetLabel);
    characterName = EditorUI.textField('');
    characterName.onChange = _ -> if (!syncing) editor.editCharacter(data -> data.name = characterName.text ?? '');
    character.addComponent(EditorUI.labeled('Name', characterName, LABEL_WIDTH));
    startDropDown = EditorUI.dropDown([]);
    startDropDown.onChange = _ -> if (!syncing) editor.editCharacter(data -> data.startingAnimation = EditorUI.selectedId(startDropDown, 'idle'));
    character.addComponent(EditorUI.labeled('Starts with', startDropDown, LABEL_WIDTH));
    scaleStepper = numberField(0.05, 20, 0.05, 3, value -> editor.editCharacter(data -> data.scale = value));
    character.addComponent(EditorUI.labeled('Size', scaleStepper, LABEL_WIDTH));
    pixelCheck = EditorUI.check('Pixel art', false, value -> if (!syncing) editor.editCharacter(data -> data.isPixel = value));
    flipCheck = EditorUI.check('Drawn looking left', false, value -> if (!syncing) editor.editCharacter(data -> data.flipX = value));
    character.addComponent(pixelCheck);
    character.addComponent(flipCheck);

    character.addComponent(EditorUI.title('Rhythm'));
    singStepper = numberField(0, 128, 1, 1, value -> editor.editCharacter(data -> data.singTime = value));
    character.addComponent(EditorUI.labeled('Sings for', singStepper, LABEL_WIDTH));
    danceStepper = numberField(0, 16, 0.5, 2, value -> editor.editCharacter(data -> data.danceEvery = value));
    character.addComponent(EditorUI.labeled('Dances every', danceStepper, LABEL_WIDTH));
    final rhythmHint:Label = EditorUI.wrapLabel('Sings for: steps before going back to idle. Dances every: beats.');
    rhythmHint.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    character.addComponent(rhythmHint);

    character.addComponent(EditorUI.title('Position on the stage'));
    placeX = numberField(-10000, 10000, 5, 1, value -> editor.editCharacter(data -> data.offsets = [value, data.offsets[1]]));
    placeY = numberField(-10000, 10000, 5, 1, value -> editor.editCharacter(data -> data.offsets = [data.offsets[0], value]));
    character.addComponent(EditorUI.labeled('X', placeX, LABEL_WIDTH));
    character.addComponent(EditorUI.labeled('Y', placeY, LABEL_WIDTH));

    character.addComponent(EditorUI.title('Camera'));
    cameraX = numberField(-10000, 10000, 5, 1, value -> editor.editCharacter(data -> data.cameraOffsets = [value, data.cameraOffsets[1]]));
    cameraY = numberField(-10000, 10000, 5, 1, value -> editor.editCharacter(data -> data.cameraOffsets = [data.cameraOffsets[0], value]));
    character.addComponent(EditorUI.labeled('X', cameraX, LABEL_WIDTH));
    character.addComponent(EditorUI.labeled('Y', cameraY, LABEL_WIDTH));

    dock = new EditorDock([
      {title: 'Animation', icon: 'keys', content: built.scroll},
      {title: 'Character', icon: 'user', content: other.scroll}
    ], width);
  }

  function numberField(min:Float, max:Float, step:Float, precision:Int, onChange:Float->Void):NumberStepper
  {
    final result:NumberStepper = EditorUI.stepper(Math.max(0, min), min, max, step, precision);
    result.onChange = _ ->
    {
      if (syncing) return;
      final value:Null<Float> = result.pos;
      if (value == null || Math.isNaN(value)) return;
      final last:Null<Float> = shown.get(result);
      if (last != null && Math.abs(last - value) < Math.pow(10, -precision) * 0.51) return;
      onChange(value);
    };
    return result;
  }

  function show(stepper:NumberStepper, value:Float):Void
  {
    shown.set(stepper, value);
    if (stepper.pos != value) stepper.pos = value;
  }

  static function write(field:TextField, value:String):Void
  {
    if (!field.focus && field.text != value) field.text = value;
  }

  public function refresh():Void
  {
    final document:Null<CharacterDocument> = editor.document;
    if (document == null) return;
    syncing = true;
    final animation:Null<AnimationData> = document.find(editor.currentName);
    fields.hidden = animation == null;
    hint.text = editor.problem();
    hint.hidden = hint.text == '';
    if (animation != null)
    {
      write(nameField, animation.name);
      show(offsetX, animation.offsets[0]);
      show(offsetY, animation.offsets[1]);
      final prefixes:Array<String> = editor.prefixes;
      if (shownPrefixes != prefixes)
      {
        shownPrefixes = prefixes;
        EditorUI.setItems(prefixDropDown, prefixes);
      }
      final prefix:String = animation.prefix ?? '';
      if (EditorUI.selectedId(prefixDropDown, '') != prefix && !EditorUI.select(prefixDropDown, prefix))
      {
        prefixDropDown.dataSource.add({id: prefix, text: prefix});
        EditorUI.select(prefixDropDown, prefix);
      }
      write(framesField, CharacterDocument.formatIndices(animation.frameIndices));
      show(rateStepper, animation.frameRate ?? 24);
      loopCheck.selected = animation.looped == true;
      flipXCheck.selected = animation.flipX == true;
      flipYCheck.selected = animation.flipY == true;
    }

    final data = document.data;
    write(characterName, data.name ?? document.id);
    final names:Array<String> = [for (entry in document.animations) entry.name];
    if (startDropDown.dataSource.size != names.length || EditorUI.selectedId(startDropDown, '') != (data.startingAnimation ?? 'idle')) EditorUI.setItems(startDropDown,
      names, data.startingAnimation ?? 'idle');
    show(scaleStepper, data.scale ?? 1);
    pixelCheck.selected = data.isPixel == true;
    flipCheck.selected = data.flipX == true;
    show(singStepper, data.singTime ?? 8);
    show(danceStepper, data.danceEvery ?? 1);
    show(placeX, data.offsets[0]);
    show(placeY, data.offsets[1]);
    show(cameraX, data.cameraOffsets[0]);
    show(cameraY, data.cameraOffsets[1]);
    sheetLabel.text = '${document.id}: ${data.assetPath} (${data.renderType})';
    syncing = false;
  }
}
#end
