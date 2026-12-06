package funkin.ui.debug.anim;

#if FEATURE_ANIMATION_EDITOR
import flixel.addons.display.FlxBackdrop;
import flixel.addons.display.FlxGridOverlay;
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.graphics.frames.FlxFrame;
import flixel.group.FlxGroup;
import flixel.math.FlxPoint;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.input.Cursor;
import funkin.play.character.BaseCharacter;
import funkin.play.stage.Stage;
import funkin.data.stage.StageRegistry;
import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import funkin.data.character.CharacterData;
import funkin.data.character.CharacterRegistry;
import funkin.ui.mainmenu.MainMenuState;
import funkin.util.MouseUtil;
import funkin.util.SerializerUtil;
import funkin.util.SortUtil;
import funkin.util.WindowUtil;
import funkin.audio.FunkinSound;
import haxe.ui.components.DropDown;
import haxe.ui.containers.dialogs.CollapsibleDialog;
import haxe.ui.core.Screen;
import haxe.ui.events.UIEvent;
import haxe.ui.RuntimeComponentBuilder;
import lime.utils.Assets as LimeAssets;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.geom.Rectangle;
import openfl.net.FileReference;

using flixel.util.FlxSpriteUtil;

class DebugBoundingState extends FlxState
{
  var bg:FlxBackdrop;
  var txtGrp:FlxTypedGroup<FlxText>;
  var hudCam:FlxCamera;
  var curView:ANIMDEBUGVIEW = SPRITESHEET;
  var spriteSheetView:FlxGroup;
  var offsetView:FlxGroup;
  var dropDownSetup:Bool = false;
  var onionSkinChar:BaseCharacter;
  var txtOffsetShit:FlxText;
  var offsetEditorDialog:CollapsibleDialog;
  var offsetAnimationDropdown:DropDown;
  var haxeUIFocused(get, default):Bool = false;

  static final EDITOR_STAGE_ID:String = 'mainStage';

  var editorStage:Null<Stage> = null;

  var showStage:Bool = true;

  var offsetBox:FlxSprite;

  var stageCheckBox:Null<haxe.ui.components.CheckBox> = null;

  var onionCheckBox:Null<haxe.ui.components.CheckBox> = null;

  var flipCheckBox:Null<haxe.ui.components.CheckBox> = null;
  var currentAnimationName(get, never):String;

  function get_currentAnimationName():String
  {
    return offsetAnimationDropdown?.value?.id ?? "idle";
  }

  function get_haxeUIFocused():Bool
  {
    // get the screen position, according to the HUD camera, temp default to FlxG.camera juuust in case?
    var hudMousePos:FlxPoint = FlxG.mouse.getViewPosition(hudCam ?? FlxG.camera);
    return Screen.instance.hasSolidComponentUnderPoint(hudMousePos.x, hudMousePos.y);
  }

  override function create():Void
  {
    FlxG.sound.music?.stop();

    Cursor.show();
    FunkinSound.playMusic('ui/editors/chart-editor/artistic-expression/artistic-expression', {
      startingVolume: 0.0
    });
    FlxG.sound.music.fadeIn(10, 0, 1);

    WindowUtil.setWindowTitle("MultiSlice Animation Editor");

    hudCam = new FlxCamera();
    hudCam.bgColor.alpha = 0;

    bg = new FlxBackdrop(FlxGridOverlay.createGrid(10, 10, FlxG.width, FlxG.height, true, 0xffe7e6e6, 0xffd9d5d5));
    add(bg);

    loadEditorStage();

    // we are setting this as the default draw camera only temporarily, to trick haxeui
    FlxG.cameras.add(hudCam);

    var str = Paths.xml('ui/editors/animation-editor/offset-editor-view');
    offsetEditorDialog = cast RuntimeComponentBuilder.fromAsset(str);

    if (offsetEditorDialog == null) throw "Could not build editor UI, check the layout file.";

    // offsetEditorDialog.findComponent("btnViewSpriteSheet").onClick = _ -> curView = SPRITESHEET;
    var viewDropdown:DropDown = offsetEditorDialog.findComponent("swapper", DropDown);
    viewDropdown.onChange = function(e:UIEvent)
    {
      curView = cast e?.data?.curView;
    };

    offsetAnimationDropdown = offsetEditorDialog.findComponent("animationDropdown", DropDown);

    addSaveButtons();
    addViewControls();

    offsetEditorDialog.cameras = [hudCam];
    offsetEditorDialog.closable = false;

    add(offsetEditorDialog);
    offsetEditorDialog.showDialog(false);

    // Anchor to the left side by default
    offsetEditorDialog.x = 16;
    offsetEditorDialog.y = Preferences.debugDisplay == funkin.ui.debug.FunkinDebugDisplay.DebugDisplayMode.Off ? 16 : 110;

    // sets the default camera back to FlxG.camera, since we set it to hudCamera for haxeui stuf
    FlxG.cameras.setDefaultDrawTarget(FlxG.camera, true);
    FlxG.cameras.setDefaultDrawTarget(hudCam, false);

    initSpritesheetView();
    initOffsetView();

    Cursor.show();

    super.create();

    #if FEATURE_TOUCH_CONTROLS
    final controlsCamera:funkin.graphics.FunkinCamera = new funkin.graphics.FunkinCamera('camControls');
    controlsCamera.bgColor = 0x0;
    FlxG.cameras.add(controlsCamera, false);
    final backButton:funkin.touch.ui.FunkinBackButton = new funkin.touch.ui.FunkinBackButton(FlxG.width - 230, FlxG.height - 200, flixel.util.FlxColor.WHITE,
      exitToDebugMenu, 0.3);
    backButton.cameras = [controlsCamera];
    add(backButton);
    #end
  }

  var bf:FlxSprite;
  var swagOutlines:FlxSprite;

  function initSpritesheetView():Void
  {
    spriteSheetView = new FlxGroup();
    add(spriteSheetView);

    var tex = Paths.getSparrowAtlas('gameplay/characters/bf-pixel/bf-pixel');
    // tex.frames[0].uv

    bf = new FlxSprite();
    bf.loadGraphic(tex.parent);
    spriteSheetView.add(bf);

    swagOutlines = new FlxSprite().makeGraphic(tex.parent.width, tex.parent.height, FlxColor.TRANSPARENT);

    generateOutlines(tex.frames);

    txtGrp = new FlxTypedGroup<FlxText>();
    txtGrp.cameras = [hudCam];
    spriteSheetView.add(txtGrp);

    addInfo('boyfriend.xml', "");
    addInfo('Width', bf.width);
    addInfo('Height', bf.height);

    spriteSheetView.add(swagOutlines);
  }

  function generateOutlines(frameShit:Array<FlxFrame>):Void
  {
    // swagOutlines.width = frameShit[0].parent.width;
    // swagOutlines.height = frameShit[0].parent.height;
    swagOutlines.pixels.fillRect(new Rectangle(0, 0, swagOutlines.width, swagOutlines.height), 0x00000000);

    for (i in frameShit)
    {
      var lineStyle:LineStyle = {
        color: FlxColor.RED,
        thickness: 2
      };

      var uvW:Float = (i.uv.right * i.parent.width) - (i.uv.left * i.parent.width);
      var uvH:Float = (i.uv.bottom * i.parent.height) - (i.uv.top * i.parent.height);

      // trace(Std.int(i.uv.right * i.parent.width));
      swagOutlines.drawRect(i.uv.left * i.parent.width, i.uv.top * i.parent.height, uvW, uvH, FlxColor.TRANSPARENT, lineStyle);
      // swagGraphic.setPosition(, );
      // trace(uvH);
    }
  }

  function updateOnionSkin():Void
  {
    if (swagChar == null) return;

    onionSkinChar.alpha = 0.6;
    onionSkinChar.flipX = swagChar.flipX;

    if (onionSkinChar.hasAnimation("idle"))
    {
      onionSkinChar.playAnimation("idle", true);
    }
    else if (onionSkinChar.hasAnimation("danceLeft"))
    {
      onionSkinChar.playAnimation("danceLeft", true);
    }
    else if (onionSkinChar.hasAnimation("danceRight"))
    {
      onionSkinChar.playAnimation("danceRight", true);
    }
    else
    {
      onionSkinChar.playAnimation(currentAnimationName, true);
    }
  }

  function initOffsetView():Void
  {
    offsetView = new FlxGroup();
    add(offsetView);

    offsetBox = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
    offsetBox.alpha = 0.55;
    offsetBox.cameras = [hudCam];
    offsetView.add(offsetBox);

    txtOffsetShit = new FlxText(20, 20, 0, "", 20);
    txtOffsetShit.setFormat(funkin.assets.Paths.font('ui/fonts/VCR OSD Mono'), 26, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
    txtOffsetShit.cameras = [hudCam];
    txtOffsetShit.y = FlxG.height - 20 - txtOffsetShit.height;
    offsetView.add(txtOffsetShit);

    var characters:Array<String> = CharacterRegistry.instance.listEntryIds();
    characters.sort(SortUtil.alphabetically);

    var charDropdown:DropDown = offsetEditorDialog.findComponent('characterDropdown', DropDown);
    for (char in characters)
    {
      charDropdown.dataSource.add({
        text: char
      });
    }

    charDropdown.onChange = function(e:UIEvent)
    {
      loadAnimShit(e.data.text);
    };
  }

  public var mouseOffset:FlxPoint = FlxPoint.get(0, 0);
  public var oldPos:FlxPoint = FlxPoint.get(0, 0);
  public var movingCharacter:Bool = false;

  function mouseOffsetMovement()
  {
    if (usingTouch()) return;
    if (swagChar != null)
    {
      if (FlxG.mouse.justPressed && !haxeUIFocused)
      {
        movingCharacter = true;
        pushOffsetUndo();
        mouseOffset.set(FlxG.mouse.x - -swagChar.animOffsets[0], FlxG.mouse.y - -swagChar.animOffsets[1]);
      }

      if (!movingCharacter) return;

      if (FlxG.mouse.pressed)
      {
        swagChar.animOffsets = [
          (FlxG.mouse.x - mouseOffset.x) * -1,
          (FlxG.mouse.y - mouseOffset.y) * -1
        ];

        swagChar.animationOffsets.set(swagChar.getCurrentAnimation(), swagChar.animOffsets);

        setOffsetText('Offset: ' + swagChar.animOffsets);
      }

      if (FlxG.mouse.justReleased)
      {
        movingCharacter = false;
      }

      if (FlxG.mouse.justReleased)
      {
        movingCharacter = false;
      }
    }
  }

  function addInfo(str:String, value:Dynamic)
  {
    var swagText:FlxText = new FlxText(10, FlxG.height - 32);
    swagText.setFormat(funkin.assets.Paths.font('ui/fonts/VCR OSD Mono'), 26, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
    swagText.scrollFactor.set();

    for (text in txtGrp.members)
    {
      text.y -= swagText.height;
    }
    txtGrp.add(swagText);

    swagText.text = str + ": " + Std.string(value);
  }

  function clearInfo()
  {
    txtGrp.clear();
  }

  override function update(elapsed:Float)
  {
    if (FlxG.keys.justPressed.ONE)
    {
      var lv:DropDown = offsetEditorDialog.findComponent("swapper", DropDown);
      lv.selectedIndex = 0;
      curView = SPRITESHEET;
    }

    if (FlxG.keys.justReleased.TWO)
    {
      var lv:DropDown = offsetEditorDialog.findComponent("swapper", DropDown);
      lv.selectedIndex = 1;
      curView = ANIMATIONS;
      focusCharacter();
    }

    if (FlxG.keys.justPressed.B) setShowStage(!showStage);

    final stageVisible:Bool = editorStage != null && showStage && curView == ANIMATIONS;
    if (editorStage != null) editorStage.visible = stageVisible;
    bg.visible = !stageVisible;

    switch (curView)
    {
      case SPRITESHEET:
        spriteSheetView.visible = true;
        offsetView.visible = false;
        offsetView.active = false;
        offsetAnimationDropdown.hide();
      case ANIMATIONS:
        spriteSheetView.visible = false;
        offsetView.visible = true;
        offsetView.active = true;
        offsetAnimationDropdown.show();
        offsetControls();
        mouseOffsetMovement();
    }

    if (FlxG.keys.justPressed.H) hudCam.visible = !hudCam.visible;

    if (FlxG.mouse.justPressed || FlxG.mouse.justPressedMiddle) FunkinSound.playOnce(Paths.sound('ui/editors/chart-editor/charting-sounds/click-down'));
    if (FlxG.mouse.justReleased || FlxG.mouse.justReleasedMiddle) FunkinSound.playOnce(Paths.sound('ui/editors/chart-editor/charting-sounds/click-up'));

    if (!usingTouch()) MouseUtil.mouseCamDrag();
    if (!haxeUIFocused) handleTrackpadScroll();
    if ((FlxG.keys.pressed.CONTROL || FlxG.keys.pressed.WINDOWS) && FlxG.keys.justPressed.Z) undoOffset();
    #if FLX_TOUCH
    handleTouch(elapsed);
    #end
    #if android
    if (FlxG.android.justReleased.BACK) exitToDebugMenu();
    #end

    // bg.scale.x = FlxG.camera.zoom;
    // bg.scale.y = FlxG.camera.zoom;

    bg.setGraphicSize(Std.int(bg.width / FlxG.camera.zoom));

    super.update(elapsed);
    MouseUtil.updateMiddleMouseDragCursor(FlxG.mouse.pressedMiddle);
  }

  function loadEditorStage():Void
  {
    try
    {
      editorStage = StageRegistry.instance.fetchEntry(EDITOR_STAGE_ID);
      if (editorStage == null) return;
      editorStage.revive();
      final event:ScriptEvent = ScriptEvent.get(CREATE);
      ScriptEventDispatcher.callEvent(editorStage, event);
      event.finish();
      add(editorStage);
    }
    catch (e:Dynamic)
    {
      editorStage = null;
    }
  }

  function placeCharacter(character:BaseCharacter):Void
  {
    character.x = 100;
    character.y = 100;
    if (editorStage == null) return;
    @:privateAccess
    final position:Null<Array<Float>> = editorStage._data?.characters?.bf?.position;
    if (position == null || position.length < 2) return;
    character.x = position[0] - character.characterOrigin.x;
    character.y = position[1] - character.characterOrigin.y;
  }

  function focusCharacter():Void
  {
    if (swagChar == null) return;
    FlxG.camera.focusOn(swagChar.getMidpoint());
    FlxG.camera.zoom = editorStage != null && showStage ? Math.min(0.95, editorStage.camZoom) : 0.95;
  }

  function setShowStage(value:Bool):Void
  {
    showStage = value;
    if (stageCheckBox != null && stageCheckBox.selected != value) stageCheckBox.selected = value;
  }

  function setOffsetText(text:String):Void
  {
    txtOffsetShit.text = text;
    txtOffsetShit.x = 20;
    txtOffsetShit.y = FlxG.height - 20 - txtOffsetShit.height;
    offsetBox.setGraphicSize(Std.int(txtOffsetShit.width + 20), Std.int(txtOffsetShit.height + 10));
    offsetBox.updateHitbox();
    offsetBox.setPosition(txtOffsetShit.x - 10, txtOffsetShit.y - 5);
    offsetBox.visible = text.length > 0;
  }

  function nudgeOffset(x:Float, y:Float, recordUndo:Bool = true):Void
  {
    if (swagChar == null) return;
    final animName:String = currentAnimationName;
    final current:Null<Array<Float>> = swagChar.animationOffsets.get(animName);
    if (current == null) return;
    if (recordUndo) pushOffsetUndo();
    final values:Array<Float> = current.copy();
    values[0] -= x;
    values[1] -= y;
    swagChar.animationOffsets.set(animName, values);
    swagChar.playAnimation(animName);
    setOffsetText('Offset: ' + values);
  }

  function addViewControls():Void
  {
    final anchor:Null<DropDown> = offsetEditorDialog.findComponent("characterDropdown", DropDown);
    final content:Null<haxe.ui.core.Component> = anchor?.parentComponent;
    if (content == null) return;

    final viewHeader:haxe.ui.components.SectionHeader = new haxe.ui.components.SectionHeader();
    viewHeader.text = 'View';

    final viewRow:haxe.ui.containers.HBox = new haxe.ui.containers.HBox();

    stageCheckBox = new haxe.ui.components.CheckBox();
    stageCheckBox.text = 'Stage';
    stageCheckBox.selected = showStage;
    stageCheckBox.disabled = editorStage == null;
    stageCheckBox.onChange = _ -> setShowStage(stageCheckBox.selected);
    viewRow.addComponent(stageCheckBox);

    onionCheckBox = new haxe.ui.components.CheckBox();
    onionCheckBox.text = 'Onion';
    onionCheckBox.selected = true;
    onionCheckBox.onChange = function(_):Void
    {
      if (onionSkinChar == null) return;
      onionSkinChar.visible = onionCheckBox.selected;
      if (onionSkinChar.visible) updateOnionSkin();
    };
    viewRow.addComponent(onionCheckBox);

    flipCheckBox = new haxe.ui.components.CheckBox();
    flipCheckBox.text = 'Flip';
    flipCheckBox.onChange = function(_):Void
    {
      if (swagChar == null) return;
      swagChar.flipX = flipCheckBox.selected;
      if (onionSkinChar != null && onionSkinChar.visible) updateOnionSkin();
    };
    viewRow.addComponent(flipCheckBox);

    final offsetHeader:haxe.ui.components.SectionHeader = new haxe.ui.components.SectionHeader();
    offsetHeader.text = 'Offset';

    final offsetRow:haxe.ui.containers.HBox = new haxe.ui.containers.HBox();
    for (entry in [
      {text: '<', x: -1.0, y: 0.0},
      {text: '>', x: 1.0, y: 0.0},
      {text: '^', x: 0.0, y: -1.0},
      {text: 'v', x: 0.0, y: 1.0}
    ])
    {
      final button:haxe.ui.components.Button = new haxe.ui.components.Button();
      button.text = entry.text;
      button.width = 40;
      haxe.ui.util.RepeatPress.attach(button, count -> nudgeOffset(entry.x * getNudgeStep(), entry.y * getNudgeStep(), count == 0));
      offsetRow.addComponent(button);
    }

    final replayButton:haxe.ui.components.Button = new haxe.ui.components.Button();
    replayButton.text = 'Replay';
    replayButton.onClick = _ -> if (swagChar != null) playCharacterAnimation(currentAnimationName, false);
    offsetRow.addComponent(replayButton);

    content.addComponentAt(viewHeader, 2);
    content.addComponentAt(viewRow, 3);
    content.addComponentAt(offsetHeader, 4);
    content.addComponentAt(offsetRow, 5);
    offsetEditorDialog.height += 140;
  }

  static inline final MAX_OFFSET_UNDO:Int = 100;

  final offsetUndo:Array<{anim:String, values:Array<Float>}> = [];

  function pushOffsetUndo():Void
  {
    if (swagChar == null) return;
    final anim:String = currentAnimationName;
    final current:Null<Array<Float>> = swagChar.animationOffsets.get(anim);
    if (current == null) return;
    final last = offsetUndo.length > 0 ? offsetUndo[offsetUndo.length - 1] : null;
    if (last != null && last.anim == anim && last.values[0] == current[0] && last.values[1] == current[1]) return;
    offsetUndo.push({anim: anim, values: current.copy()});
    if (offsetUndo.length > MAX_OFFSET_UNDO) offsetUndo.shift();
  }

  function undoOffset():Void
  {
    if (swagChar == null || offsetUndo.length == 0) return;
    final entry = offsetUndo.pop();
    if (!swagChar.animationOffsets.exists(entry.anim)) return;
    swagChar.animationOffsets.set(entry.anim, entry.values.copy());
    if (entry.anim != currentAnimationName)
    {
      offsetAnimationDropdown.value = {
        id: entry.anim,
        text: entry.anim
      };
    }
    swagChar.playAnimation(entry.anim, true);
    setOffsetText('Undo: ' + entry.values);
  }

  var lastTouchTime:Float = -1;

  function usingTouch():Bool
  {
    #if FLX_TOUCH
    return FlxG.touches.list.length > 0 || (lastTouchTime >= 0 && haxe.Timer.stamp() - lastTouchTime < 0.5);
    #else
    return false;
    #end
  }

  #if FLX_TOUCH
  static inline final TOUCH_SLOP:Float = 12;
  static inline final DOUBLE_TAP_TIME:Float = 0.3;
  static inline final DOUBLE_TAP_DISTANCE:Float = 48;
  static inline final TWO_FINGER_TAP_TIME:Float = 0.3;
  static inline final PAN_FRICTION:Float = 6;
  static inline final MIN_ZOOM:Float = 0.1;
  static inline final MAX_ZOOM:Float = 10;

  var touchId:Int = -1;
  var touchMode:TouchDragMode = NONE;
  var touchOnCharacter:Bool = false;
  var touchStartX:Float = 0;
  var touchStartY:Float = 0;
  var touchLastX:Float = 0;
  var touchLastY:Float = 0;
  var touchStartOffsets:Null<Array<Float>> = null;
  var panVelocityX:Float = 0;
  var panVelocityY:Float = 0;
  var lastTapTime:Float = -1;
  var lastTapX:Float = 0;
  var lastTapY:Float = 0;
  var twoFingerStart:Float = -1;
  var twoFingerTravel:Float = 0;

  function handleTouch(elapsed:Float):Void
  {
    final now:Float = haxe.Timer.stamp();
    final touches = [for (touch in FlxG.touches.list) if (touch.pressed) touch];
    if (FlxG.touches.list.length > 0) lastTouchTime = now;
    final pinching:Bool = funkin.util.TouchGestureUtil.update();

    if (touches.length >= 2)
    {
      endTouchDrag();
      touchMode = IGNORED;
      panVelocityX = panVelocityY = 0;
      if (twoFingerStart < 0)
      {
        twoFingerStart = now;
        twoFingerTravel = 0;
      }
      if (pinching)
      {
        final panX:Float = funkin.util.TouchGestureUtil.panX;
        final panY:Float = funkin.util.TouchGestureUtil.panY;
        final ratio:Float = funkin.util.TouchGestureUtil.zoomRatio;
        twoFingerTravel += Math.abs(panX) + Math.abs(panY) + Math.abs(ratio - 1) * 400;
        zoomCameraAt(funkin.util.TouchGestureUtil.centerX, funkin.util.TouchGestureUtil.centerY, ratio);
        FlxG.camera.scroll.x -= panX / FlxG.camera.zoom;
        FlxG.camera.scroll.y -= panY / FlxG.camera.zoom;
      }
      return;
    }

    if (twoFingerStart >= 0 && touches.length == 0)
    {
      if (twoFingerTravel < TOUCH_SLOP && now - twoFingerStart <= TWO_FINGER_TAP_TIME * 2) undoOffset();
      twoFingerStart = -1;
    }

    if (touches.length == 1)
    {
      final touch = touches[0];
      if (touch.justPressed || touch.touchPointID != touchId)
      {
        endTouchDrag();
        touchId = touch.touchPointID;
        touchStartX = touchLastX = touch.gameX;
        touchStartY = touchLastY = touch.gameY;
        panVelocityX = panVelocityY = 0;
        if (twoFingerStart >= 0 || touchOnUI(touch)) touchMode = IGNORED;
        else
        {
          touchMode = PENDING;
          touchOnCharacter = curView == ANIMATIONS && touchOverCharacter(touch);
        }
        return;
      }

      final dx:Float = touch.gameX - touchLastX;
      final dy:Float = touch.gameY - touchLastY;
      touchLastX = touch.gameX;
      touchLastY = touch.gameY;

      if (touchMode == PENDING)
      {
        final ox:Float = touch.gameX - touchStartX;
        final oy:Float = touch.gameY - touchStartY;
        if (ox * ox + oy * oy > TOUCH_SLOP * TOUCH_SLOP)
        {
          if (touchOnCharacter && swagChar != null && swagChar.animationOffsets.exists(currentAnimationName))
          {
            pushOffsetUndo();
            touchStartOffsets = swagChar.animationOffsets.get(currentAnimationName).copy();
            touchMode = OFFSET;
          }
          else
          {
            touchMode = PAN;
          }
        }
      }

      switch (touchMode)
      {
        case OFFSET:
          final zoom:Float = FlxG.camera.zoom <= 0 ? 1 : FlxG.camera.zoom;
          final values:Array<Float> = [
            touchStartOffsets[0] - (touch.gameX - touchStartX) / zoom,
            touchStartOffsets[1] - (touch.gameY - touchStartY) / zoom
          ];
          values[0] = Math.round(values[0]);
          values[1] = Math.round(values[1]);
          swagChar.animationOffsets.set(currentAnimationName, values);
          swagChar.animOffsets = values;
          setOffsetText('Offset: ' + values);
        case PAN:
          final zoom:Float = FlxG.camera.zoom <= 0 ? 1 : FlxG.camera.zoom;
          FlxG.camera.scroll.x -= dx / zoom;
          FlxG.camera.scroll.y -= dy / zoom;
          final step:Float = Math.max(0.0001, elapsed);
          panVelocityX = panVelocityX * 0.5 + dx / step * 0.5;
          panVelocityY = panVelocityY * 0.5 + dy / step * 0.5;
        default:
      }
      return;
    }

    if (touchId != -1)
    {
      if (touchMode == PENDING) handleTap(touchLastX, touchLastY, now);
      if (touchMode != PAN) panVelocityX = panVelocityY = 0;
      endTouchDrag();
    }

    if (panVelocityX != 0 || panVelocityY != 0)
    {
      final zoom:Float = FlxG.camera.zoom <= 0 ? 1 : FlxG.camera.zoom;
      FlxG.camera.scroll.x -= panVelocityX * elapsed / zoom;
      FlxG.camera.scroll.y -= panVelocityY * elapsed / zoom;
      final decay:Float = Math.max(0, 1 - PAN_FRICTION * elapsed);
      panVelocityX *= decay;
      panVelocityY *= decay;
      if (Math.abs(panVelocityX) < 5 && Math.abs(panVelocityY) < 5) panVelocityX = panVelocityY = 0;
    }
  }

  function endTouchDrag():Void
  {
    touchId = -1;
    touchMode = NONE;
    touchStartOffsets = null;
    touchOnCharacter = false;
  }

  function handleTap(x:Float, y:Float, now:Float):Void
  {
    final dx:Float = x - lastTapX;
    final dy:Float = y - lastTapY;
    if (lastTapTime >= 0 && now - lastTapTime <= DOUBLE_TAP_TIME && dx * dx + dy * dy <= DOUBLE_TAP_DISTANCE * DOUBLE_TAP_DISTANCE)
    {
      lastTapTime = -1;
      if (touchOnCharacter && swagChar != null) playCharacterAnimation(currentAnimationName, false);
      else if (curView == ANIMATIONS) focusCharacter();
      else
      {
        FlxG.camera.zoom = 1;
        FlxG.camera.scroll.set();
      }
      return;
    }
    lastTapTime = now;
    lastTapX = x;
    lastTapY = y;
  }

  function touchOnUI(touch:flixel.input.touch.FlxTouch):Bool
  {
    if (hudCam == null || !hudCam.visible) return false;
    final point:FlxPoint = touch.getViewPosition(hudCam);
    final result:Bool = Screen.instance.hasSolidComponentUnderPoint(point.x, point.y);
    point.put();
    return result;
  }

  function touchOverCharacter(touch:flixel.input.touch.FlxTouch):Bool
  {
    if (swagChar == null || !swagChar.visible) return false;
    final point:FlxPoint = touch.getWorldPosition(FlxG.camera);
    final result:Bool = swagChar.overlapsPoint(point);
    point.put();
    return result;
  }

  function zoomCameraAt(screenX:Float, screenY:Float, ratio:Float):Void
  {
    final camera:FlxCamera = FlxG.camera;
    final oldZoom:Float = camera.zoom <= 0 ? 1 : camera.zoom;
    final newZoom:Float = Math.min(MAX_ZOOM, Math.max(MIN_ZOOM, oldZoom * ratio));
    if (newZoom != oldZoom) camera.zoomAt(screenX, screenY, newZoom);
  }
  #end

  function getNudgeStep():Float
  {
    if (FlxG.keys.pressed.SHIFT) return 10;
    if (FlxG.keys.pressed.CONTROL) return 1;
    return 5;
  }

  function exitToDebugMenu():Void
  {
    Cursor.hide();
    funkin.ui.debug.DebugMenuState.leaveEditor();
  }

  static final TRACKPAD_PAN_SCALE:Float = 25.0;

  function handleTrackpadScroll():Void
  {
    var dx:Float = FlxG.mouse.deltaWheel.x;
    var dy:Float = FlxG.mouse.deltaWheel.y;
    if (dx == 0 && dy == 0) return;

    if (FlxG.keys.pressed.CONTROL)
    {
      if (dy == 0) return;
      var scaledDelta:Float = dy * 10.0;
      var rawScale:Float = Math.exp(scaledDelta / 100.0);
      rawScale = Math.min(1.25, Math.max(0.75, rawScale));
      FlxG.camera.zoom *= rawScale;
      if (FlxG.camera.zoom < 0.1) FlxG.camera.zoom = 0.1;
      if (FlxG.camera.zoom > 10.0) FlxG.camera.zoom = 10.0;
      return;
    }

    FlxG.camera.scroll.x -= (-dx * TRACKPAD_PAN_SCALE) / FlxG.camera.zoom;
    FlxG.camera.scroll.y -= (dy * TRACKPAD_PAN_SCALE) / FlxG.camera.zoom;
  }

  function addSaveButtons():Void
  {
    final anchor:Null<DropDown> = offsetEditorDialog.findComponent("characterDropdown", DropDown);
    final content:Null<haxe.ui.core.Component> = anchor?.parentComponent;
    if (content == null) return;

    final header:haxe.ui.components.SectionHeader = new haxe.ui.components.SectionHeader();
    header.text = 'File';

    final row:haxe.ui.containers.HBox = new haxe.ui.containers.HBox();

    final saveButton:haxe.ui.components.Button = new haxe.ui.components.Button();
    saveButton.text = 'Save';
    saveButton.width = 120;
    saveButton.onClick = _ -> saveCharacterData(false);
    row.addComponent(saveButton);

    final saveOffsetsButton:haxe.ui.components.Button = new haxe.ui.components.Button();
    saveOffsetsButton.text = 'Save Offsets';
    saveOffsetsButton.width = 120;
    saveOffsetsButton.onClick = _ -> saveCharacterData(true);
    row.addComponent(saveOffsetsButton);

    final importRow:haxe.ui.containers.HBox = new haxe.ui.containers.HBox();

    final importButton:haxe.ui.components.Button = new haxe.ui.components.Button();
    importButton.text = 'Import Sheet';
    importButton.width = 120;
    importButton.onClick = _ -> importSpritesheet();
    importRow.addComponent(importButton);

    final saveXmlButton:haxe.ui.components.Button = new haxe.ui.components.Button();
    saveXmlButton.text = 'Save XML';
    saveXmlButton.width = 120;
    saveXmlButton.onClick = _ -> saveGeneratedXml();
    importRow.addComponent(saveXmlButton);

    content.addComponentAt(header, 0);
    content.addComponentAt(row, 1);
    content.addComponentAt(importRow, 2);
    offsetEditorDialog.height += 110;
  }

  var generatedXml:Null<String> = null;

  var generatedXmlName:String = 'spritesheet.xml';

  function importSpritesheet():Void
  {
    funkin.util.FileUtil.browseForFile('Import Spritesheet', [funkin.util.FileUtil.FILE_FILTER_PNG], function(file:funkin.util.FileUtil.SelectedFileData):Void
    {
      if (file == null || file.bytes == null) return;
      final bitmap:Null<openfl.display.BitmapData> = openfl.display.BitmapData.fromBytes(file.bytes);
      if (bitmap == null)
      {
        showSheetInfo(file.name, ['Error' => 'Could not read the image']);
        return;
      }

      final baseName:String = file.name;
      var xml:Null<String> = null;
      var generated:Bool = false;

      #if sys
      if (file.fullPath != null && file.fullPath != '')
      {
        final xmlPath:String = haxe.io.Path.withExtension(haxe.io.Path.withoutExtension(file.fullPath), 'xml');
        try
        {
          if (sys.FileSystem.exists(xmlPath)) xml = sys.io.File.getContent(xmlPath);
        }
        catch (e:Dynamic) {}
      }
      #end

      if (xml == null)
      {
        final rects = funkin.util.SpritesheetSlicer.detectFrames(bitmap);
        if (rects.length == 0) rects.push(new openfl.geom.Rectangle(0, 0, bitmap.width, bitmap.height));
        xml = funkin.util.SpritesheetSlicer.buildSparrowXml('$baseName.png', '$baseName ', rects);
        generated = true;
      }

      generatedXml = xml;
      generatedXmlName = '$baseName.xml';

      var savedPath:Null<String> = null;
      #if sys
      if (generated && file.fullPath != null && file.fullPath != '')
      {
        final xmlPath:String = haxe.io.Path.withExtension(haxe.io.Path.withoutExtension(file.fullPath), 'xml');
        try
        {
          if (!sys.FileSystem.exists(xmlPath))
          {
            sys.io.File.saveContent(xmlPath, xml);
            savedPath = xmlPath;
          }
        }
        catch (e:Dynamic)
        {
          savedPath = null;
        }
      }
      #end

      final graphic:flixel.graphics.FlxGraphic = flixel.graphics.FlxGraphic.fromBitmapData(bitmap, false, null, false);
      final atlas:Null<flixel.graphics.frames.FlxAtlasFrames> = flixel.graphics.frames.FlxAtlasFrames.fromSparrow(graphic, xml);

      bf.loadGraphic(graphic);
      swagOutlines.makeGraphic(Std.int(Math.max(1, bitmap.width)), Std.int(Math.max(1, bitmap.height)), FlxColor.TRANSPARENT, true);
      if (atlas != null) generateOutlines(atlas.frames);

      final viewDropdown:Null<DropDown> = offsetEditorDialog.findComponent("swapper", DropDown);
      if (viewDropdown != null) viewDropdown.selectedIndex = 0;
      curView = SPRITESHEET;

      final info:Map<String, Dynamic> = [];
      info.set('Frames', atlas?.frames.length ?? 0);
      info.set('Width', bitmap.width);
      info.set('Height', bitmap.height);
      if (generated) info.set('XML', savedPath != null ? 'generated and saved next to the PNG' : 'generated, press Save XML');
      else
        info.set('XML', 'loaded from the existing file');
      showSheetInfo(generatedXmlName, info);
    });
  }

  function saveGeneratedXml():Void
  {
    if (generatedXml == null) return;
    funkin.util.FileUtil.saveFile('Save Spritesheet XML', haxe.io.Bytes.ofString(generatedXml), [funkin.util.FileUtil.FILE_FILTER_XML], null, null,
      generatedXmlName);
  }

  function showSheetInfo(title:String, values:Map<String, Dynamic>):Void
  {
    clearInfo();
    addInfo(title, '');
    for (key => value in values) addInfo(key, value);
  }

  function saveCharacterData(offsetsOnly:Bool):Void
  {
    if (swagChar == null || swagChar._data == null) return;

    var outputString:String = null;
    try
    {
      outputString = offsetsOnly ? buildOutputStringOld() : buildOutputStringNew();
    }
    catch (e)
    {
      lime.app.Application.current.window.alert('Could not build the character data: ' + Std.string(e), 'Could not save');
      return;
    }

    try
    {
      saveOffsets(outputString, offsetsOnly ? swagChar.characterId + "Offsets.txt" : swagChar.characterId + ".json");
    }
    catch (e)
    {
      lime.app.Application.current.window.alert('Could not open the file picker: ' + Std.string(e), 'Could not save');
    }
  }

  function resetWindowTitle():Void
  {
    WindowUtil.setWindowTitle('Friday Night Funkin\'');
  }

  override function destroy()
  {
    super.destroy();

    // Hide the mouse cursor on other states.
    Cursor.hide();

    // Reset the sounds used by some playables.
    funkin.play.GameOverSubState.reset();
    funkin.play.PauseSubState.reset();
    funkin.play.Countdown.reset();
  }

  function offsetControls():Void
  {
    // CTRL + S = Save Character Data
    // CTRL + SHIFT + S = Save Offsets
    // "WINDOWS" key code is the same keycode as COMMAND on mac
    if ((FlxG.keys.pressed.CONTROL || FlxG.keys.pressed.WINDOWS) && FlxG.keys.justPressed.S)
    {
      saveCharacterData(FlxG.keys.pressed.SHIFT);
      return;
    }

    if (FlxG.keys.justPressed.RBRACKET || FlxG.keys.justPressed.E)
    {
      if (offsetAnimationDropdown.selectedIndex + 1 <= offsetAnimationDropdown.dataSource.size)
      {
        offsetAnimationDropdown.selectedIndex += 1;
      }
      else
      {
        offsetAnimationDropdown.selectedIndex = 0;
      }
      trace(offsetAnimationDropdown.selectedIndex);
      trace(offsetAnimationDropdown.dataSource.size);
      trace(offsetAnimationDropdown.value);
      trace(currentAnimationName);
      playCharacterAnimation(currentAnimationName, true);
    }
    if (FlxG.keys.justPressed.LBRACKET || FlxG.keys.justPressed.Q)
    {
      if (offsetAnimationDropdown.selectedIndex - 1 >= 0)
      {
        offsetAnimationDropdown.selectedIndex -= 1;
      }
      else
      {
        offsetAnimationDropdown.selectedIndex = offsetAnimationDropdown.dataSource.size - 1;
      }
      playCharacterAnimation(currentAnimationName, true);
    }

    // Keyboards controls for general WASD "movement"
    // modifies the animDrooffsetAnimationDropdownpDownMenu so that it's properly updated and shit
    // and then it's just played and updated from the offsetAnimationDropdown callback, which is set in the loadAnimShit() function probably
    if (FlxG.keys.justPressed.W || FlxG.keys.justPressed.S || FlxG.keys.justPressed.D || FlxG.keys.justPressed.A)
    {
      var suffix:String = '';
      var targetLabel:String = '';

      if (FlxG.keys.pressed.SHIFT) suffix = 'miss';

      if (FlxG.keys.justPressed.W) targetLabel = 'singUP$suffix';
      if (FlxG.keys.justPressed.S) targetLabel = 'singDOWN$suffix';
      if (FlxG.keys.justPressed.A) targetLabel = 'singLEFT$suffix';
      if (FlxG.keys.justPressed.D) targetLabel = 'singRIGHT$suffix';

      if (targetLabel != currentAnimationName)
      {
        offsetAnimationDropdown.value = {
          id: targetLabel,
          text: targetLabel
        };

        // Play the new animation if the IDs are different.
        // Override the onion skin.
        playCharacterAnimation(currentAnimationName, true);
      }
      else
      {
        // Replay the current animation if the IDs are the same.
        // Don't override the onion skin.
        playCharacterAnimation(currentAnimationName, false);
      }
    }

    if (FlxG.keys.justPressed.F)
    {
      onionSkinChar.visible = !onionSkinChar.visible;
      if (onionCheckBox != null) onionCheckBox.selected = onionSkinChar.visible;
      if (onionSkinChar.visible) updateOnionSkin();
    }

    if (FlxG.keys.justPressed.G)
    {
      swagChar.flipX = !swagChar.flipX;
      if (flipCheckBox != null) flipCheckBox.selected = swagChar.flipX;
      if (onionSkinChar.visible) updateOnionSkin();
    }

    // Plays the idle animation
    if (FlxG.keys.justPressed.SPACE)
    {
      if (swagChar?.hasAnimation('danceLeft')) offsetAnimationDropdown.value = {
        id: 'danceLeft',
        text: 'danceLeft'
      };
      else
        offsetAnimationDropdown.value = {
          id: 'idle',
          text: 'idle'
        };

      playCharacterAnimation(currentAnimationName, true);
    }

    // Playback the animation
    if (FlxG.keys.justPressed.ENTER)
    {
      playCharacterAnimation(currentAnimationName, false);
    }

    if (FlxG.keys.justPressed.RIGHT || FlxG.keys.justPressed.LEFT || FlxG.keys.justPressed.UP || FlxG.keys.justPressed.DOWN)
    {
      var animName = currentAnimationName;
      pushOffsetUndo();
      var coolValues:Array<Float> = swagChar.animationOffsets.get(animName).copy();

      var multiplier:Int = 5;

      if (FlxG.keys.pressed.CONTROL) multiplier = 1;

      if (FlxG.keys.pressed.SHIFT) multiplier = 10;

      if (FlxG.keys.justPressed.RIGHT) coolValues[0] -= 1 * multiplier;
      else if (FlxG.keys.justPressed.LEFT) coolValues[0] += 1 * multiplier;
      else if (FlxG.keys.justPressed.UP) coolValues[1] += 1 * multiplier;
      else if (FlxG.keys.justPressed.DOWN) coolValues[1] -= 1 * multiplier;

      swagChar.animationOffsets.set(currentAnimationName, coolValues);
      swagChar.playAnimation(animName);

      setOffsetText('Offset: ' + coolValues);

      trace(animName);
    }
  }

  function buildOutputStringOld():String
  {
    var outputString:String = "";

    for (i in swagChar.animationOffsets.keys())
    {
      final offsets:Null<Array<Float>> = swagChar.animationOffsets.get(i);
      if (offsets == null || offsets.length < 2) continue;
      outputString += i + " " + offsets[0] + " " + offsets[1] + "\n";
    }

    outputString.trim();

    return outputString;
  }

  function buildOutputStringNew():String
  {
    final charData:Dynamic = deepCopy(swagChar._data);
    if (charData == null) throw 'The character has no data';

    removeIfSame(charData, 'renderType', CharacterData.DEFAULT_RENDERTYPE);
    removeIfSame(charData, 'offsets', CharacterData.DEFAULT_OFFSETS);
    removeIfSame(charData, 'cameraOffsets', CharacterData.DEFAULT_OFFSETS);

    final healthIcon:Dynamic = Reflect.field(charData, 'healthIcon');
    if (healthIcon != null)
    {
      removeIfSame(healthIcon, 'id', swagChar.characterId);
      removeIfSame(healthIcon, 'scale', CharacterData.DEFAULT_SCALE);
      removeIfSame(healthIcon, 'flipX', CharacterData.DEFAULT_FLIPX);
      removeIfSame(healthIcon, 'isPixel', CharacterData.DEFAULT_ISPIXEL);
      removeIfSame(healthIcon, 'offsets', CharacterData.DEFAULT_OFFSETS);
      if (Reflect.fields(healthIcon).length == 0) Reflect.deleteField(charData, 'healthIcon');
    }

    removeIfSame(charData, 'startingAnimation', CharacterData.DEFAULT_STARTINGANIM);
    removeIfSame(charData, 'scale', CharacterData.DEFAULT_SCALE);
    removeIfSame(charData, 'isPixel', CharacterData.DEFAULT_ISPIXEL);
    removeIfSame(charData, 'danceEvery', CharacterData.DEFAULT_DANCEEVERY);
    removeIfSame(charData, 'singTime', CharacterData.DEFAULT_SINGTIME);
    removeIfSame(charData, 'flipX', CharacterData.DEFAULT_FLIPX);
    removeIfSame(charData, 'atlasSettings', CharacterData.DEFAULT_ATLASSETTINGS);

    final animations:Dynamic = Reflect.field(charData, 'animations');
    if (Std.isOfType(animations, Array))
    {
      for (anim in (animations : Array<Dynamic>))
      {
        if (anim == null) continue;
        final animName:Null<String> = Reflect.field(anim, 'name');
        final live:Null<Array<Float>> = animName == null || swagChar.animationOffsets == null ? null : swagChar.animationOffsets.get(animName);
        final offsets:Dynamic = live != null ? live.copy() : Reflect.field(anim, 'offsets');
        Reflect.setField(anim, 'offsets', offsets);
        removeIfSame(anim, 'animType', CharacterData.DEFAULT_ANIMTYPE);
        removeIfSame(anim, 'frameRate', CharacterData.DEFAULT_FRAMERATE);
        if (!Std.isOfType(offsets, Array) || (offsets : Array<Dynamic>).length < 2 || ((offsets : Array<Dynamic>)[0] == 0 && (offsets : Array<Dynamic>)[1] == 0))
          Reflect.deleteField(anim, 'offsets');
        removeIfSame(anim, 'looped', CharacterData.DEFAULT_LOOP);
        removeIfSame(anim, 'flipX', CharacterData.DEFAULT_FLIPX);
        removeIfSame(anim, 'flipY', CharacterData.DEFAULT_FLIPY);
      }
    }

    return SerializerUtil.toJSON(charData, true);
  }

  static function removeIfSame(target:Dynamic, field:String, defaultValue:Dynamic):Void
  {
    if (target == null || !Reflect.hasField(target, field)) return;
    final value:Dynamic = Reflect.field(target, field);
    if (value == null || sameValue(value, defaultValue)) Reflect.deleteField(target, field);
  }

  static function sameValue(a:Dynamic, b:Dynamic):Bool
  {
    if (a == b) return true;
    if (Std.isOfType(a, Array) && Std.isOfType(b, Array))
    {
      final left:Array<Dynamic> = a;
      final right:Array<Dynamic> = b;
      if (left.length != right.length) return false;
      for (i in 0...left.length)
        if (!sameValue(left[i], right[i])) return false;
      return true;
    }
    if (a != null && b != null && Type.typeof(a) == TObject && Type.typeof(b) == TObject)
    {
      final fields:Array<String> = Reflect.fields(a);
      if (fields.length != Reflect.fields(b).length) return false;
      for (field in fields)
        if (!sameValue(Reflect.field(a, field), Reflect.field(b, field))) return false;
      return true;
    }
    return false;
  }

  static function deepCopy(value:Dynamic):Dynamic
  {
    if (value == null) return null;
    if (Std.isOfType(value, String) || Std.isOfType(value, Bool) || Std.isOfType(value, Int) || Std.isOfType(value, Float)) return value;
    if (Std.isOfType(value, Array)) return [for (item in (value : Array<Dynamic>)) deepCopy(item)];
    if (Reflect.isFunction(value)) return null;
    switch (Type.typeof(value))
    {
      case TObject:
        final result:Dynamic = {};
        for (field in Reflect.fields(value))
        {
          final item:Dynamic = Reflect.field(value, field);
          if (item == null || Reflect.isFunction(item)) continue;
          Reflect.setField(result, field, deepCopy(item));
        }
        return result;
      default:
        return value;
    }
  }

  var swagChar:BaseCharacter;

  /**
   * Called when animation dropdown is changed!
   */
  function loadAnimShit(char:String)
  {
    if (swagChar != null)
    {
      offsetView.remove(swagChar);
      swagChar.destroy();
    }

    if (onionSkinChar != null)
    {
      offsetView.remove(onionSkinChar);
      onionSkinChar.destroy();
    }

    swagChar = CharacterRegistry.instance.fetchEntry(char, {
      debug: true
    });
    placeCharacter(swagChar);

    onionSkinChar = CharacterRegistry.instance.fetchEntry(char, {
      debug: true
    });
    onionSkinChar.x = swagChar.x;
    onionSkinChar.y = swagChar.y;

    // Enable `useRenderTexture` for texture atlas sprites so the alpha renders properly for them.
    // This doesn't do anything for sparrows, don't worry!
    onionSkinChar.useRenderTexture = true;

    offsetView.add(onionSkinChar);
    offsetView.add(swagChar);

    if (swagChar == null || swagChar.frames == null)
    {
      trace('ERROR: Failed to load character ${char}!');
    }

    updateOnionSkin();
    generateOutlines(swagChar.frames.frames);
    bf.pixels = swagChar.pixels;

    clearInfo();
    addInfo(swagChar._data.assetPath, "");
    addInfo('Width', bf.width);
    addInfo('Height', bf.height);

    characterAnimNames = [];

    for (i in swagChar.animationOffsets.keys())
    {
      characterAnimNames.push(i);
    }

    offsetAnimationDropdown.dataSource.clear();

    for (charAnim in characterAnimNames)
    {
      offsetAnimationDropdown.dataSource.add({
        id: charAnim,
        text: charAnim
      });
    }

    offsetAnimationDropdown.selectedIndex = 0;

    trace('Added ${offsetAnimationDropdown.dataSource.size} animations to HaxeUI dropdown');

    offsetAnimationDropdown.onChange = function(event:UIEvent)
    {
      if (event.data != null)
      {
        trace('Selected animation ${event.data.id}');
        playCharacterAnimation(event.data.id, true);
      }
    }

    setOffsetText('Offset: ' + swagChar.animOffsets);
    dropDownSetup = true;
    if (onionCheckBox != null) onionCheckBox.selected = onionSkinChar.visible;
    if (flipCheckBox != null) flipCheckBox.selected = swagChar.flipX;
    if (curView == ANIMATIONS) focusCharacter();
  }

  private var characterAnimNames:Array<String>;

  function playCharacterAnimation(str:String, setOnionSkin:Bool = true)
  {
    if (setOnionSkin) updateOnionSkin();

    // var animName = characterAnimNames[Std.parseInt(str)];
    var animName = str;
    swagChar.playAnimation(animName, true); // trace();

    setOffsetText('Offset: ' + swagChar.animOffsets);
  }

  var _file:FileReference;

  function saveOffsets(saveString:String, fileName:String)
  {
    if ((saveString != null) && (saveString.length > 0))
    {
      #if android
      funkin.external.android.FileDialogUtil.saveBytes(fileName, haxe.io.Bytes.ofString(saveString), 'text/plain');
      return;
      #end
      _file = new FileReference();
      _file.addEventListener(Event.COMPLETE, onSaveComplete);
      _file.addEventListener(Event.CANCEL, onSaveCancel);
      _file.addEventListener(IOErrorEvent.IO_ERROR, onSaveError);
      _file.save(saveString, fileName);
    }
  }

  function onSaveComplete(_):Void
  {
    _file.removeEventListener(Event.COMPLETE, onSaveComplete);
    _file.removeEventListener(Event.CANCEL, onSaveCancel);
    _file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
    _file = null;
    FlxG.log.notice("Successfully saved LEVEL DATA.");
  }

  /**
   * Called when the save file dialog is cancelled.
   */
  function onSaveCancel(_):Void
  {
    _file.removeEventListener(Event.COMPLETE, onSaveComplete);
    _file.removeEventListener(Event.CANCEL, onSaveCancel);
    _file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
    _file = null;
  }

  /**
   * Called if there is an error while saving the gameplay recording.
   */
  function onSaveError(_):Void
  {
    _file.removeEventListener(Event.COMPLETE, onSaveComplete);
    _file.removeEventListener(Event.CANCEL, onSaveCancel);
    _file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
    _file = null;
    FlxG.log.error("Problem saving Level data");
  }
}

enum abstract ANIMDEBUGVIEW(String)
{
  var SPRITESHEET;
  var ANIMATIONS;
}
#if FLX_TOUCH
enum TouchDragMode
{
  NONE;
  PENDING;
  OFFSET;
  PAN;
  IGNORED;
}
#end
#end
