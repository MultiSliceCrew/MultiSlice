package funkin.ui.debug.asseteditor.components;

#if FEATURE_ASSET_EDITOR
import flixel.FlxCamera;
import flixel.animation.FlxAnimation;
import flixel.group.FlxGroup;
import flixel.util.FlxColor;
import funkin.data.animation.AnimationData;
import funkin.data.character.CharacterData;
import funkin.play.character.BaseCharacter;
import funkin.ui.debug.EditorCanvas;
import funkin.ui.debug.EditorLabels;
import funkin.ui.debug.EditorPrompt;
import funkin.ui.debug.EditorToolbar;
import funkin.ui.debug.EditorUI;
import funkin.ui.debug.asseteditor.commands.EditCharacterDataCommand;
import funkin.ui.debug.asseteditor.handlers.AssetEditorCharacterDataHandler;
import funkin.ui.debug.asseteditor.handlers.AssetEditorCommandHandler;
import funkin.ui.debug.asseteditor.handlers.AssetEditorToolboxHandler;
import funkin.ui.debug.asseteditor.handlers.AssetEditorToolsHandler;
import funkin.ui.debug.asseteditor.toolboxes.AssetEditorPropertiesToolbox;
import funkin.util.file.FileUtil;
import funkin.util.input.InputUtil;
import funkin.util.input.TouchGestureUtil;
import haxe.ui.components.Label;
import haxe.ui.containers.Box;
import haxe.ui.containers.HBox;
import haxe.ui.containers.VBox;
import haxe.ui.containers.dialogs.Dialog;
import haxe.ui.containers.menus.MenuItem;
import haxe.ui.core.Component;

@:access(funkin.ui.debug.asseteditor.AssetEditorState)
@:access(funkin.ui.debug.asseteditor.toolboxes.AssetEditorPropertiesToolbox)
class AssetEditorAnimationDock extends FlxGroup
{
  static inline final STRIP_HEIGHT:Float = #if FEATURE_TOUCH_CONTROLS 112 #else 100 #end;

  static inline final BAR_HEIGHT:Float = EditorToolbar.HEIGHT;

  static inline final MIN_ZOOM:Float = 0.05;

  static inline final MAX_ZOOM:Float = 12;

  static final SPEEDS:Array<Float> = [0.1, 0.25, 0.5, 1, 1.5, 2];

  static var copiedOffset:Null<Array<Float>> = null;

  public var shown(default, set):Bool = true;

  public var sheetShown(default, null):Bool = false;

  final state:AssetEditorState;

  final strip:AssetEditorFrameStrip;

  final panel:VBox;

  final bar:EditorToolbar;

  final info:Label;

  final sheet:AssetEditorSheetView;

  final sheetCamera:FlxCamera;

  final marksCamera:FlxCamera;

  final sheetCatcher:Box;

  final marks:EditorCanvas = new EditorCanvas();

  final labels:EditorLabels = new EditorLabels();

  final prompt:EditorPrompt;

  var held:Bool = false;

  var heldAnimation:Null<FlxAnimation> = null;

  var heldFrame:Int = 0;

  var speedIndex:Int = 3;

  var figure:Null<BaseCharacter> = null;

  var animationName:Null<String> = null;

  var open:Bool = false;

  var note:String = '';

  var noteTime:Float = 0;

  var dragging:Bool = false;

  var moved:Bool = false;

  var pinched:Bool = false;

  var lastX:Float = 0;

  var lastY:Float = 0;

  var lastTap:Float = -1;

  public function new(state:AssetEditorState)
  {
    super();
    this.state = state;

    sheetCamera = new FlxCamera(0, 0, 100, 100);
    sheetCamera.bgColor = 0xFF1B1F28;
    sheetCamera.visible = false;
    FlxG.cameras.insert(sheetCamera, FlxG.cameras.list.indexOf(state.camHUD), false);
    marksCamera = new FlxCamera(0, 0, 100, 100);
    marksCamera.bgColor = FlxColor.TRANSPARENT;
    marksCamera.visible = false;
    FlxG.cameras.insert(marksCamera, FlxG.cameras.list.indexOf(state.camHUD), false);
    sheet = new AssetEditorSheetView(this);
    sheet.cameras = [sheetCamera];
    sheet.visible = false;
    add(sheet);

    strip = new AssetEditorFrameStrip(this, state.camHUD);
    strip.visible = strip.active = false;
    add(strip);
    marks.cameras = labels.cameras = [marksCamera];
    add(marks);
    add(labels);

    sheetCatcher = new Box();
    sheetCatcher.customStyle.backgroundColor = 0x000000;
    sheetCatcher.customStyle.backgroundOpacity = 0.004;
    sheetCatcher.hidden = true;
    place(sheetCatcher);

    panel = new VBox();
    panel.customStyle.verticalSpacing = 0;
    final row:HBox = new HBox();
    row.percentWidth = 100;
    row.height = BAR_HEIGHT;
    row.customStyle.backgroundColor = 0x1D212B;
    row.customStyle.horizontalSpacing = 8;
    row.customStyle.paddingRight = 10;
    bar = new EditorToolbar(false);
    bar.verticalAlign = 'center';
    buildBar();
    row.addComponent(bar);
    info = EditorUI.label('');
    info.percentWidth = 100;
    info.verticalAlign = 'center';
    info.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    row.addComponent(info);
    panel.addComponent(row);
    final space:Box = new Box();
    space.percentWidth = 100;
    space.height = STRIP_HEIGHT;
    space.customStyle.backgroundColor = 0x000000;
    space.customStyle.backgroundOpacity = 0.004;
    panel.addComponent(space);
    panel.height = BAR_HEIGHT + STRIP_HEIGHT;
    panel.hidden = true;
    place(panel);

    prompt = new EditorPrompt();
    place(prompt);
    bindMenu();
  }

  function place(component:Component):Void
  {
    component.includeInLayout = false;
    EditorUI.releaseKeys(component);
    EditorUI.withoutFocus(() -> state.root.addComponent(component));
  }

  function buildBar():Void
  {
    bar.addButton('restart', 'From the start (Enter)', replay, hasAnimation);
    bar.addButton('left', 'Previous frame (,)', () -> stepFrame(-1), hasAnimation);
    bar.addChanging(() -> held ? 'play' : 'pause', 'Play or pause (K)', togglePlaying);
    bar.addButton('right', 'Next frame (.)', () -> stepFrame(1), hasAnimation);
    bar.addStepper('clock', 'Speed. Click to go back to 1x.', () -> '${SPEEDS[speedIndex]}x', () -> changeSpeed(-1), () -> changeSpeed(1), () -> changeSpeed(3 - speedIndex));
    bar.addRule();
    bar.addButton('copy', 'Copy the offset (Ctrl+C)', copyOffset, hasAnimation);
    bar.addButton('paste', 'Paste the offset (Ctrl+V)', pasteOffset, () -> hasAnimation() && copiedOffset != null);
    bar.addButton('duplicate', 'Duplicate the animation', duplicateAnimation, hasAnimation);
    bar.addRule();
    bar.addToggle('onion', 'Onion skin (F)', () -> state.onionSkinEnabled, setOnionSkin);
    bar.addToggle('sheet', 'See the whole sheet', () -> sheetShown, setSheet);
  }

  function bindMenu():Void
  {
    final bind = (item:MenuItem, action:Void->Void) -> item.onClick = _ -> action();
    bind(state.menubarItemAnimPlay, togglePlaying);
    bind(state.menubarItemAnimPrevious, () -> stepFrame(-1));
    bind(state.menubarItemAnimNext, () -> stepFrame(1));
    bind(state.menubarItemAnimCopy, copyOffset);
    bind(state.menubarItemAnimPaste, pasteOffset);
    bind(state.menubarItemAnimPasteAll, pasteOffsetEverywhere);
    bind(state.menubarItemAnimMiss, offsetToMiss);
    bind(state.menubarItemAnimExport, exportOffsets);
    bind(state.menubarItemAnimDuplicate, duplicateAnimation);
    bind(state.menubarItemAnimRename, askName);
    bind(state.menubarItemAnimUp, () -> moveAnimation(-1));
    bind(state.menubarItemAnimDown, () -> moveAnimation(1));
    bind(state.menubarItemAnimOnionFrame, () -> useFrameAsOnion(currentPlaying()?.curFrame ?? 0));
    bind(state.menubarItemAnimCut, cutImage);
    bind(state.menubarItemAnimSaveXml, () -> sheet.saveXml(say));
    state.menubarItemAnimOnionFront.onChange = event -> state.onionSkinInFront = event.value;
    state.menubarItemAnimDock.selected = shown;
    state.menubarItemAnimDock.onChange = event -> shown = event.value;
  }

  function set_shown(value:Bool):Bool
  {
    if (!value && sheetShown) setSheet(false);
    return shown = value;
  }

  inline function properties():Null<AssetEditorPropertiesToolbox>
  {
    return AssetEditorToolboxHandler.getPropertiesToolbox(state);
  }

  public function character():Null<BaseCharacter>
  {
    final toolbox:Null<AssetEditorPropertiesToolbox> = properties();
    if (toolbox == null || toolbox.currentCharId == null) return null;
    final result:Null<BaseCharacter> = toolbox.getPrimaryCharacter();
    return result == null || result.animation == null || result.characterId != toolbox.currentCharId ? null : result;
  }

  public function currentPlaying():Null<FlxAnimation>
  {
    final target:Null<BaseCharacter> = character();
    final name:Null<String> = properties()?.currentAnimName;
    return target == null || name == null ? null : target.animation.getByName(name);
  }

  function hasAnimation():Bool
  {
    return currentPlaying() != null;
  }

  public function emptyReason():String
  {
    if (character() == null) return 'Select a character to see its frames';
    if (properties()?.currentAnimName == null) return 'This character has no animations';
    return 'This animation has no frames. Check its prefix.';
  }

  public function busy(x:Float, y:Float):Bool
  {
    return EditorUI.popupOpen || prompt.opened || state.isModalDialogOpen || state.viewportPanning || state.isDraggingOffset;
  }

  public function canEdit():Bool
  {
    return open && !state.isModalDialogOpen;
  }

  public function takenHeight():Float
  {
    return open ? BAR_HEIGHT + STRIP_HEIGHT : 0;
  }

  public function isHeld():Bool
  {
    return open && held;
  }

  function say(text:String):Void
  {
    if (!sheetShown)
    {
      AssetEditorToolsHandler.notify(state, text);
      return;
    }
    note = text;
    noteTime = 6;
  }

  function play(name:String):Void
  {
    final target:Null<BaseCharacter> = character();
    if (target != null) AssetEditorCharacterDataHandler.playCharacterAnimation(target, name);
  }

  function replay():Void
  {
    final name:Null<String> = properties()?.currentAnimName;
    if (name == null) return;
    held = false;
    play(name);
  }

  function togglePlaying():Void
  {
    final animation:Null<FlxAnimation> = currentPlaying();
    final target:Null<BaseCharacter> = character();
    if (animation == null || target == null) return;
    held = !held;
    if (target.animation.curAnim != animation || !held && animation.finished) play(animation.name);
    animation.paused = held;
    heldAnimation = animation;
    heldFrame = animation.curFrame;
  }

  function keepHeld():Void
  {
    if (!held) return;
    final animation:Null<FlxAnimation> = currentPlaying();
    if (animation == null) held = false;
    else if (animation != heldAnimation) goToFrame(heldFrame);
    else if (!animation.paused) held = false;
  }

  function stepFrame(by:Int):Void
  {
    final animation:Null<FlxAnimation> = currentPlaying();
    if (animation == null || animation.numFrames == 0) return;
    goToFrame((animation.curFrame + by + animation.numFrames) % animation.numFrames);
  }

  public function goToFrame(index:Int):Void
  {
    final animation:Null<FlxAnimation> = currentPlaying();
    final target:Null<BaseCharacter> = character();
    if (animation == null || target == null || animation.numFrames == 0) return;
    if (target.animation.curAnim != animation || animation.finished) play(animation.name);
    held = true;
    animation.paused = true;
    final frame:Int = Std.int(Math.max(0, Math.min(index, animation.numFrames - 1)));
    if (animation.curFrame != frame) animation.curFrame = frame;
    heldAnimation = animation;
    heldFrame = frame;
  }

  function changeSpeed(by:Int):Void
  {
    speedIndex = Std.int(Math.max(0, Math.min(SPEEDS.length - 1, speedIndex + by)));
  }

  function setOnionSkin(value:Bool):Void
  {
    final toolbox:Null<AssetEditorPropertiesToolbox> = properties();
    if (toolbox == null) return;
    toolbox.setCheckbox(toolbox.animOnionSkin, value);
    state.onionSkinEnabled = value;
  }

  function useFrameAsOnion(frame:Int):Void
  {
    final toolbox:Null<AssetEditorPropertiesToolbox> = properties();
    if (toolbox == null || !hasAnimation()) return;
    toolbox.useAsOnionSkin();
    state.onionSkinFrame = frame;
    AssetEditorCharacterDataHandler.resetOnionSkin(state);
    say('Frame $frame of ${toolbox.currentAnimName} is the onion skin.');
  }

  function change(property:String, edit:AnimationData->Void, ?mergeKey:String):Void
  {
    final toolbox:Null<AssetEditorPropertiesToolbox> = properties();
    if (toolbox == null || toolbox.currentAnimName == null) return;
    toolbox.editAnimation(property, mergeKey, edit);
    toolbox.refreshAnimationDetails();
  }

  function changeCharacter(description:String, edit:CharacterData->Void, ?animAfter:String):Void
  {
    final toolbox:Null<AssetEditorPropertiesToolbox> = properties();
    final data:Null<CharacterData> = toolbox?.editData();
    if (toolbox == null || data == null || toolbox.currentCharId == null) return;
    final charId:String = toolbox.currentCharId;
    final edited:Null<CharacterData> = AssetEditorCharacterDataHandler.cloneCharacterData(data, charId);
    if (edited == null) return;
    edit(edited);
    final before:Null<String> = toolbox.currentAnimName;
    if (animAfter != null) toolbox.currentAnimName = animAfter;
    AssetEditorCommandHandler.performCommand(state, new EditCharacterDataCommand(charId, data, edited, description, null, before, animAfter ?? before));
    toolbox.refreshAnimations(data);
    toolbox.refreshStartingAnimations(data);
  }

  function offsetsOf(animation:Null<AnimationData>):Array<Float>
  {
    final offsets:Null<Array<Float>> = animation?.offsets;
    return offsets == null || offsets.length < 2 ? [0, 0] : [offsets[0], offsets[1]];
  }

  function copyOffset():Void
  {
    final animation:Null<AnimationData> = properties()?.getCurrentAnimation();
    if (animation == null) return;
    final offset:Array<Float> = offsetsOf(animation);
    copiedOffset = offset;
    say('Copied ${EditorUI.formatNumber(offset[0], 1)}, ${EditorUI.formatNumber(offset[1], 1)}');
  }

  function pasteOffset():Void
  {
    final offset:Null<Array<Float>> = copiedOffset;
    if (offset != null) change('Offsets', animation -> animation.offsets = offset.copy());
  }

  function pasteOffsetEverywhere():Void
  {
    final offset:Null<Array<Float>> = copiedOffset;
    if (offset == null)
    {
      say('Copy an offset first.');
      return;
    }
    changeCharacter('Paste the Offset Everywhere', data -> for (animation in data.animations) animation.offsets = offset.copy());
    say('Every animation has the same offset now.');
  }

  function offsetToMiss():Void
  {
    final toolbox:Null<AssetEditorPropertiesToolbox> = properties();
    final animation:Null<AnimationData> = toolbox?.getCurrentAnimation();
    if (toolbox == null || animation == null) return;
    final name:String = '${animation.name}miss';
    if (toolbox.getAnimation(toolbox.getCharacterData(), name) == null)
    {
      say('This animation has no miss.');
      return;
    }
    final offset:Array<Float> = offsetsOf(animation);
    changeCharacter('Same Offset for the Miss', data ->
    {
      for (other in data.animations)
        if (other.name == name) other.offsets = offset;
    });
    say('$name has the same offset now.');
  }

  function exportOffsets():Void
  {
    final data:Null<CharacterData> = properties()?.getCharacterData();
    final charId:Null<String> = properties()?.currentCharId;
    if (data == null || charId == null) return;
    final lines:Array<String> = [
      for (animation in data.animations)
      {
        final offset:Array<Float> = offsetsOf(animation);
        '${animation.name} ${offset[0]} ${offset[1]}';
      }
    ];
    FileUtil.saveFile('Save Offsets', haxe.io.Bytes.ofString(lines.join('\n')), null, path -> say('Saved to $path'), null, '${charId}Offsets.txt');
  }

  static function freeName(data:CharacterData, name:String):String
  {
    var result:String = name;
    var number:Int = 2;
    while (Lambda.exists(data.animations, animation -> animation.name == result))
      result = '$name${number++}';
    return result;
  }

  function duplicateAnimation():Void
  {
    final toolbox:Null<AssetEditorPropertiesToolbox> = properties();
    final data:Null<CharacterData> = toolbox?.getCharacterData();
    final animation:Null<AnimationData> = toolbox?.getCurrentAnimation();
    if (toolbox == null || data == null || animation == null) return;
    final source:String = animation.name;
    final name:String = freeName(data, '$source-alt');
    changeCharacter('Duplicate "$source"', edited ->
    {
      for (index in 0...edited.animations.length)
      {
        if (edited.animations[index].name != source) continue;
        final copy:AnimationData = AssetEditorPropertiesToolbox.copyAnimation(edited.animations[index]);
        copy.name = name;
        edited.animations.insert(index + 1, copy);
        break;
      }
    }, name);
    say('Made $name.');
  }

  function askName():Void
  {
    final toolbox:Null<AssetEditorPropertiesToolbox> = properties();
    final data:Null<CharacterData> = toolbox?.getCharacterData();
    final source:Null<String> = toolbox?.currentAnimName;
    if (toolbox == null || data == null || source == null) return;
    prompt.open('New name for $source', null, text ->
    {
      final name:String = StringTools.trim(text);
      if (name.length == 0 || name == source) return;
      if (toolbox.getAnimation(data, name) != null)
      {
        say('There is already an animation called "$name".');
        return;
      }
      changeCharacter('Rename "$source"', edited ->
      {
        for (animation in edited.animations)
          if (animation.name == source) animation.name = name;
        if (edited.startingAnimation == source) edited.startingAnimation = name;
      }, name);
      say('Renamed to $name.');
    });
  }

  function moveAnimation(by:Int):Void
  {
    final toolbox:Null<AssetEditorPropertiesToolbox> = properties();
    final data:Null<CharacterData> = toolbox?.getCharacterData();
    final animation:Null<AnimationData> = toolbox?.getCurrentAnimation();
    if (toolbox == null || data == null || animation == null) return;
    final index:Int = data.animations.indexOf(animation);
    final target:Int = index + by;
    if (target < 0 || target >= data.animations.length) return;
    changeCharacter('Move "${animation.name}"', edited ->
    {
      final moving:AnimationData = edited.animations[index];
      edited.animations.splice(index, 1);
      edited.animations.insert(target, moving);
    });
  }

  function usedIndices():Array<Int>
  {
    final animation:Null<AnimationData> = properties()?.getCurrentAnimation();
    final indices:Null<Array<Int>> = animation?.frameIndices;
    if (indices != null && indices.length > 0) return indices.copy();
    return [for (index in 0...currentPlaying()?.numFrames ?? 0) index];
  }

  function changeFrames(next:Array<Int>, shownFrame:Int):Void
  {
    change('Frames', animation -> animation.frameIndices = next);
    goToFrame(shownFrame);
  }

  public function openFrameMenu(index:Int, x:Float, y:Float):Void
  {
    final used:Array<Int> = usedIndices();
    if (index < 0 || index >= used.length) return;
    final apply = (edit:Array<Int>->Void) -> () ->
    {
      final next:Array<Int> = used.copy();
      edit(next);
      if (next.length > 0) changeFrames(next, Std.int(Math.min(index, next.length - 1)));
    };
    final swap = (frames:Array<Int>, a:Int, b:Int) ->
    {
      final kept:Int = frames[a];
      frames[a] = frames[b];
      frames[b] = kept;
    };
    final cut:Bool = (properties()?.getCurrentAnimation()?.frameIndices?.length ?? 0) > 0;
    EditorUI.popup([
      {text: 'Repeat This Frame', action: apply(frames -> frames.insert(index, used[index]))},
      {text: 'Remove This Frame', action: used.length > 1 ? apply(frames -> frames.splice(index, 1)) : null},
      null,
      {text: 'Move Before', action: index > 0 ? apply(frames -> swap(frames, index, index - 1)) : null},
      {text: 'Move After', action: index < used.length - 1 ? apply(frames -> swap(frames, index, index + 1)) : null},
      null,
      {text: 'Start Here', action: index > 0 ? apply(frames -> frames.splice(0, index)) : null},
      {text: 'End Here', action: index < used.length - 1 ? apply(frames -> frames.splice(index + 1, frames.length)) : null},
      {text: 'Use Every Frame Again', action: cut ? () -> changeFrames([], index) : null},
      null,
      {text: 'Use as the Onion Skin', action: () -> useFrameAsOnion(index)}
    ], x, Math.min(y, FlxG.height - 330)).cameras = [state.camHUD];
  }

  function usePrefix(prefix:String):Void
  {
    final target:Null<BaseCharacter> = character();
    if (target == null || prefix.length == 0) return;
    change('Prefix', animation ->
    {
      animation.prefix = prefix;
      animation.frameIndices = [];
      if (target.isAnimate && animation.renderType != 'sparrow') animation.animType = target.anim.hasFrameLabel(prefix) ? 'framelabel' : 'symbol';
    });
    replay();
    say('${properties()?.currentAnimName} uses "$prefix" now.');
  }

  function cutImage():Void
  {
    sheet.importImage(text ->
    {
      shown = true;
      state.menubarItemAnimDock.selected = true;
      if (!sheetShown) setSheet(true);
      say(text);
      fitSheet();
    });
  }

  public function setSheet(value:Bool):Void
  {
    if (value == sheetShown) return;
    final target:Null<BaseCharacter> = character();
    if (value && target != null) sheet.showCharacter(target);
    sheetShown = value;
    sheet.setOpen(value);
    sheetCamera.visible = marksCamera.visible = value;
    sheetCatcher.hidden = !value;
    dragging = false;
    if (!value) return;
    layout();
    fitSheet();
  }

  function fitSheet():Void
  {
    sheetCamera.zoom = sheet.fittingZoom(sheetCamera.width, sheetCamera.height);
    sheetCamera.scroll.set(sheet.centerX() - sheetCamera.width / 2, sheet.centerY() - sheetCamera.height / 2);
  }

  public function sheetX(x:Float):Float
  {
    return (x - sheetCamera.scroll.x - sheetCamera.width / 2) * sheetCamera.zoom + sheetCamera.width / 2;
  }

  public function sheetY(y:Float):Float
  {
    return (y - sheetCamera.scroll.y - sheetCamera.height / 2) * sheetCamera.zoom + sheetCamera.height / 2;
  }

  function fromSheetX(x:Float):Float
  {
    return (x - sheetCamera.x - sheetCamera.width / 2) / sheetCamera.zoom + sheetCamera.scroll.x + sheetCamera.width / 2;
  }

  function fromSheetY(y:Float):Float
  {
    return (y - sheetCamera.y - sheetCamera.height / 2) / sheetCamera.zoom + sheetCamera.scroll.y + sheetCamera.height / 2;
  }

  function zoomSheet(x:Float, y:Float, ratio:Float):Void
  {
    final keptX:Float = fromSheetX(x);
    final keptY:Float = fromSheetY(y);
    sheetCamera.zoom = Math.max(MIN_ZOOM, Math.min(MAX_ZOOM, sheetCamera.zoom * ratio));
    sheetCamera.scroll.x += keptX - fromSheetX(x);
    sheetCamera.scroll.y += keptY - fromSheetY(y);
  }

  function insideSheet(x:Float, y:Float):Bool
  {
    return x >= sheetCamera.x && y >= sheetCamera.y && x < sheetCamera.x + sheetCamera.width && y < sheetCamera.y + sheetCamera.height;
  }

  function handleSheet():Void
  {
    final x:Float = FlxG.mouse.gameX;
    final y:Float = FlxG.mouse.gameY;
    #if FLX_TOUCH
    final gesture:Bool = TouchGestureUtil.update();
    if (FlxG.touches.list.length >= 2)
    {
      if (gesture)
      {
        pinched = true;
        zoomSheet(TouchGestureUtil.centerX, TouchGestureUtil.centerY, TouchGestureUtil.zoomRatio);
        sheetCamera.scroll.x -= TouchGestureUtil.panX / sheetCamera.zoom;
        sheetCamera.scroll.y -= TouchGestureUtil.panY / sheetCamera.zoom;
      }
      dragging = false;
      return;
    }
    if (pinched)
    {
      if (!FlxG.mouse.pressed) pinched = false;
      return;
    }
    #end
    if (!dragging)
    {
      if (busy(x, y) || !insideSheet(x, y)) return;
      #if FLX_MOUSE
      if (FlxG.mouse.wheel != 0) zoomSheet(x, y, FlxG.mouse.wheel > 0 ? 1.12 : 1 / 1.12);
      #end
      if (!FlxG.mouse.justPressed) return;
      dragging = true;
      moved = false;
      lastX = x;
      lastY = y;
      return;
    }
    if (FlxG.mouse.pressed)
    {
      if (!moved && Math.abs(x - lastX) + Math.abs(y - lastY) < #if FEATURE_TOUCH_CONTROLS 10 #else 3 #end) return;
      moved = true;
      sheetCamera.scroll.x -= (x - lastX) / sheetCamera.zoom;
      sheetCamera.scroll.y -= (y - lastY) / sheetCamera.zoom;
      lastX = x;
      lastY = y;
      return;
    }
    dragging = false;
    if (moved || (character()?.isAnimate ?? true)) return;
    final name:Null<String> = sheet.nameAt(fromSheetX(x), fromSheetY(y));
    if (name == null) return;
    final prefix:String = ~/\d{1,4}$/.replace(name, '');
    final now:Float = haxe.Timer.stamp();
    if (now - lastTap < 0.4)
    {
      lastTap = -1;
      usePrefix(prefix);
      return;
    }
    lastTap = now;
    final again:String = #if FEATURE_TOUCH_CONTROLS 'Double tap' #else 'Double click' #end;
    say('$name. $again to use "$prefix" in this animation.');
  }

  function handleKeys():Void
  {
    if (state.isTextInputFocused || state.textInputWasFocused || state.isModalDialogOpen || prompt.opened) return;
    final keys = FlxG.keys;
    if (InputUtil.pressedControlOrCommand())
    {
      if (keys.justPressed.C) copyOffset();
      else if (keys.justPressed.V) pasteOffset();
      return;
    }
    if (keys.justPressed.K) togglePlaying();
    else if (keys.justPressed.COMMA) stepFrame(-1);
    else if (keys.justPressed.PERIOD) stepFrame(1);
  }

  function layout():Void
  {
    var left:Float = 0;
    var right:Float = FlxG.width;
    final objects:Null<Dialog> = state.activeToolboxes.get(AssetEditorState.ASSET_EDITOR_TOOLBOX_OBJECTS);
    final side:Null<Dialog> = state.activeToolboxes.get(AssetEditorState.ASSET_EDITOR_TOOLBOX_PROPERTIES);
    if (objects != null && !objects.hidden) left = objects.left + objects.width;
    if (side != null && !side.hidden) right = side.left;
    final width:Float = Math.max(120, right - left);
    final top:Float = FlxG.height - BAR_HEIGHT - STRIP_HEIGHT;
    if (panel.left != left) panel.left = left;
    if (panel.width != width) panel.width = width;
    if (panel.top != top) panel.top = top;
    strip.x = left;
    strip.width = width;
    strip.y = top + BAR_HEIGHT;
    strip.height = STRIP_HEIGHT;
    if (!sheetShown) return;
    final bar:Float = state.menubar.height ?? 0;
    final tall:Int = Std.int(Math.max(50, top - bar));
    for (camera in [sheetCamera, marksCamera])
    {
      camera.setPosition(left, bar);
      if (camera.width != Std.int(width) || camera.height != tall) camera.setSize(Std.int(width), tall);
    }
    sheetCatcher.left = left;
    sheetCatcher.top = bar;
    sheetCatcher.width = width;
    sheetCatcher.height = tall;
  }

  function leaveFigure():Void
  {
    final old:Null<BaseCharacter> = figure;
    figure = null;
    held = false;
    heldAnimation = null;
    if (old == null || !old.exists || old.animation == null) return;
    old.animation.timeScale = 1;
    final animation:Null<FlxAnimation> = old.animation.curAnim;
    if (animation != null && animation.paused) animation.paused = false;
  }

  public function sync(elapsed:Float):Void
  {
    final target:Null<BaseCharacter> = character();
    final name:Null<String> = properties()?.currentAnimName;
    if (target != figure)
    {
      leaveFigure();
      figure = target;
      if (target != null && sheetShown)
      {
        sheet.showCharacter(target);
        fitSheet();
      }
      if (target == null && sheetShown) setSheet(false);
    }
    if (name != animationName)
    {
      animationName = name;
      held = false;
      if (sheetShown) sheet.focusFrames();
    }
    open = shown && (target != null || sheetShown);
    if (panel.hidden == open) panel.hidden = !open;
    strip.visible = strip.active = open;
    marks.visible = labels.visible = sheetShown;
    state.selectionSquares.visible = !sheetShown;
    for (item in [state.menubarItemAnimPlay, state.menubarItemAnimPrevious, state.menubarItemAnimNext, state.menubarItemAnimCopy, state.menubarItemAnimPaste,
      state.menubarItemAnimPasteAll, state.menubarItemAnimMiss, state.menubarItemAnimExport, state.menubarItemAnimDuplicate, state.menubarItemAnimRename,
      state.menubarItemAnimUp, state.menubarItemAnimDown, state.menubarItemAnimOnionFrame])
      if (item.disabled != (target == null)) item.disabled = target == null;
    if (!open && !sheetShown) return;

    layout();
    keepHeld();
    if (target != null) target.animation.timeScale = SPEEDS[speedIndex];
    if (sheetShown)
    {
      marks.begin();
      labels.begin();
      handleSheet();
      sheet.paint(marks, labels, fromSheetX(FlxG.mouse.gameX), fromSheetY(FlxG.mouse.gameY));
      if (noteTime > 0)
      {
        final middle:Float = sheetCamera.width / 2;
        final wide:Float = Math.min(sheetCamera.width, note.length * 7.5 + 24);
        final low:Float = sheetCamera.height - 30;
        marks.rect(middle - wide / 2, low, wide, 24, 0xE012151C);
        labels.put(note, middle, low + 5, FlxColor.WHITE, 12, 0.5);
      }
    }
    handleKeys();
    bar.sync();

    noteTime -= elapsed;
    final animation:Null<FlxAnimation> = currentPlaying();
    final text:String = animation == null || animation.numFrames == 0 ? '' : '${animation.curFrame + 1}/${animation.numFrames}';
    if (info.text != text) info.text = text;
  }

  override public function destroy():Void
  {
    leaveFigure();
    for (camera in [sheetCamera, marksCamera])
      if (FlxG.cameras.list.contains(camera)) FlxG.cameras.remove(camera);
    super.destroy();
  }
}
#end
