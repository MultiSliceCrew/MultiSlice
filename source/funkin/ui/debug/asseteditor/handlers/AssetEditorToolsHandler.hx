package funkin.ui.debug.asseteditor.handlers;

#if FEATURE_ASSET_EDITOR
import flixel.FlxSprite;
import flixel.addons.display.FlxBackdrop;
import flixel.graphics.FlxGraphic;
import flixel.math.FlxRect;
import funkin.data.stage.StageData;
import funkin.graphics.FunkinCamera;
import funkin.graphics.FunkinSprite;
import funkin.graphics.shaders.GalaxyShader;
import funkin.play.stage.Stage;
import funkin.play.stage.StageProp;
import funkin.save.Save;
import funkin.ui.debug.asseteditor.AssetEditorObject;
import funkin.ui.debug.asseteditor.commands.EditStageDataCommand;
import funkin.ui.debug.asseteditor.commands.EditStagePropCommand;
import funkin.ui.debug.asseteditor.components.AssetEditor3DPanel;
import funkin.ui.debug.asseteditor.components.AssetEditorTouchToolbar;
import funkin.ui.debug.asseteditor.toolboxes.AssetEditorPropertiesToolbox;
import funkin.ui.haxeui.components.editors.camera.CameraViewportEvent;
import haxe.ui.containers.menus.MenuCheckBox;
import haxe.ui.events.UIEvent;
import haxe.ui.notifications.NotificationManager;
import haxe.ui.notifications.NotificationType;
import openfl.display.BitmapData;
import openfl.geom.Rectangle;

enum abstract AssetEditorAlign(String) to String
{
  var LEFT = 'Left';
  var CENTER = 'Center';
  var RIGHT = 'Right';
  var TOP = 'Top';
  var MIDDLE = 'Middle';
  var BOTTOM = 'Bottom';
}

enum abstract AssetEditorArrange(String) to String
{
  var FRONT = 'Bring to Front';
  var FORWARD = 'Bring Forward';
  var BACKWARD = 'Send Backward';
  var BACK = 'Send to Back';
}

/**
 * MultiSlice tools for the Asset Editor: grid snapping, alignment, arrangement, the galaxy background, the 3D panel and touch controls.
 */
@:access(funkin.ui.debug.asseteditor.AssetEditorState)
@:access(funkin.ui.debug.asseteditor.toolboxes.AssetEditorPropertiesToolbox)
class AssetEditorToolsHandler
{
  public static final GRID_SIZES:Array<Int> = [8, 16, 32, 64, 128, 256];

  static final GRID_LINE_COLOR:Int = 0x70B48CFF;
  static final GRID_MAJOR_LINE_COLOR:Int = 0xB0D2B4FF;
  static final GRID_MAJOR_EVERY:Int = 4;
  static final GRID_TILE_SIZE:Int = 512;
  static final GRID_MIN_CELL_PIXELS:Float = 5;
  static final GRID_Z_INDEX:Int = 5;

  static final TOUCH_OWNER:String = 'assetEditor';
  static final TOUCH_ZOOM_STEP:Float = 1.2;

  public static function setupTools(state:AssetEditorState):Void
  {
    state.gridSize = Save.instance.stageEditorGridSize.value;
    state.snapToGrid = Save.instance.stageEditorSnapToGrid.value;
    state.showGrid = Save.instance.stageEditorShowGrid.value;

    var grid:FlxBackdrop = new FlxBackdrop();
    grid.cameras = [state.camView];
    grid.zIndex = GRID_Z_INDEX;
    grid.antialiasing = false;
    grid.visible = false;
    state.gridOverlay = grid;
    state.add(grid);

    var background:FunkinCamera = new FunkinCamera('assetEditorBackground');
    background.bgColor = 0xFF05030C;
    FlxG.cameras.insert(background, 0, false);
    background.flashSprite.mouseEnabled = false;
    background.flashSprite.mouseChildren = false;
    state.camBackground = background;

    var space:FunkinSprite = new FunkinSprite();
    space.makeGraphic(FlxG.width, FlxG.height, 0xFFFFFFFF, false, 'asset-editor-galaxy');
    space.scrollFactor.set();
    space.cameras = [background];
    space.zIndex = -2000;
    state.galaxy = new GalaxyShader(space.width, space.height);
    space.shader = state.galaxy;
    state.galaxySprite = space;
    state.add(space);

    bindMenu(state);
    setGalaxyBackground(state, Save.instance.stageEditorGalaxyBackground.value);

    #if FEATURE_TOUCH_CONTROLS
    AssetEditorTouchToolbar.showToolbar(state);
    #end
  }

  static function bindMenu(state:AssetEditorState):Void
  {
    state.menubarItemSnapToGrid.selected = state.snapToGrid;
    state.menubarItemSnapToGrid.onChange = event -> setSnapToGrid(state, event.value);
    state.menubarItemShowGrid.selected = state.showGrid;
    state.menubarItemShowGrid.onChange = event -> setShowGrid(state, event.value);
    state.menubarItemGalaxyBackground.selected = Save.instance.stageEditorGalaxyBackground.value;
    state.menubarItemGalaxyBackground.onChange = event -> setGalaxyBackground(state, event.value);
    state.menubarItem3DPanel.onChange = event -> set3DPanelShown(state, event.value);

    for (size in GRID_SIZES)
    {
      var item:MenuCheckBox = new MenuCheckBox();
      item.text = '$size px';
      item.percentWidth = 100;
      item.selected = size == state.gridSize;
      item.onChange = function(event:UIEvent):Void
      {
        if (item.selected) setGridSize(state, size);
        else if (state.gridSize == size) item.selected = true;
      };
      state.menubarMenuGridSize.addComponent(item);
    }

    state.menubarItemAlignLeft.onClick = _ -> alignSelectedProp(state, LEFT);
    state.menubarItemAlignCenter.onClick = _ -> alignSelectedProp(state, CENTER);
    state.menubarItemAlignRight.onClick = _ -> alignSelectedProp(state, RIGHT);
    state.menubarItemAlignTop.onClick = _ -> alignSelectedProp(state, TOP);
    state.menubarItemAlignMiddle.onClick = _ -> alignSelectedProp(state, MIDDLE);
    state.menubarItemAlignBottom.onClick = _ -> alignSelectedProp(state, BOTTOM);
    state.menubarItemBringToFront.onClick = _ -> arrangeSelectedProp(state, FRONT);
    state.menubarItemBringForward.onClick = _ -> arrangeSelectedProp(state, FORWARD);
    state.menubarItemSendBackward.onClick = _ -> arrangeSelectedProp(state, BACKWARD);
    state.menubarItemSendToBack.onClick = _ -> arrangeSelectedProp(state, BACK);
    state.menubarItemSnapSelection.onClick = _ -> snapSelectedProp(state);
    state.menubarItemDuplicateProp.onClick = _ -> duplicateSelectedProp(state);
  }

  public static function updateTools(state:AssetEditorState, elapsed:Float):Void
  {
    if (state.galaxy != null && state.galaxySprite != null && state.galaxySprite.visible) state.galaxy.update(elapsed);
    updateGridOverlay(state);
    handleToolKeybinds(state);
    state.panel3D?.sync();
    #if FEATURE_TOUCH_CONTROLS
    updateTouchGestures(state);
    AssetEditorTouchToolbar.instance?.refreshInfo();
    #end
  }

  public static function cleanupTools(state:AssetEditorState):Void
  {
    #if FEATURE_TOUCH_CONTROLS
    AssetEditorTouchToolbar.hideToolbar();
    funkin.util.input.TouchUtil.release(TOUCH_OWNER);
    #end
    set3DPanelShown(state, false);
    if (state.camBackground != null && FlxG.cameras.list.contains(state.camBackground)) FlxG.cameras.remove(state.camBackground);
  }

  public static function onResize(state:AssetEditorState):Void
  {
    var space:Null<FunkinSprite> = state.galaxySprite;
    if (space == null || state.camBackground == null) return;
    state.camBackground.setSize(FlxG.width, FlxG.height);
    space.setGraphicSize(FlxG.width, FlxG.height);
    space.updateHitbox();
    state.galaxy?.setFloatArray('uResolution', [FlxG.width, FlxG.height]);
  }

  static function handleToolKeybinds(state:AssetEditorState):Void
  {
    if (state.isTextInputFocused || state.isModalDialogOpen) return;
    var keys = FlxG.keys;
    var ctrl:Bool = funkin.util.input.InputUtil.pressedControlOrCommand();
    if (ctrl && keys.justPressed.D) duplicateSelectedProp(state);
    else if (!ctrl && keys.justPressed.QUOTE) setSnapToGrid(state, !state.snapToGrid);
    else if (ctrl && keys.justPressed.QUOTE) setShowGrid(state, !state.showGrid);
    else if (ctrl && keys.justPressed.RBRACKET) arrangeSelectedProp(state, keys.pressed.SHIFT ? FRONT : FORWARD);
    else if (ctrl && keys.justPressed.LBRACKET) arrangeSelectedProp(state, keys.pressed.SHIFT ? BACK : BACKWARD);
  }

  // ==============================
  // GRID
  // ==============================

  public static function setSnapToGrid(state:AssetEditorState, value:Bool):Void
  {
    state.snapToGrid = value;
    Save.instance.stageEditorSnapToGrid.value = value;
    if (state.menubarItemSnapToGrid.selected != value) state.menubarItemSnapToGrid.selected = value;
  }

  public static function setShowGrid(state:AssetEditorState, value:Bool):Void
  {
    state.showGrid = value;
    Save.instance.stageEditorShowGrid.value = value;
    if (state.menubarItemShowGrid.selected != value) state.menubarItemShowGrid.selected = value;
  }

  public static function setGridSize(state:AssetEditorState, value:Int):Void
  {
    state.gridSize = value;
    Save.instance.stageEditorGridSize.value = value;
    state.gridCellPixels = 0;
    for (component in state.menubarMenuGridSize.findComponents(null, MenuCheckBox))
    {
      var selected:Bool = component.text == '$value px';
      if (component.selected != selected) component.selected = selected;
    }
  }

  public static function cycleGridSize(state:AssetEditorState, direction:Int):Void
  {
    var index:Int = GRID_SIZES.indexOf(state.gridSize);
    if (index < 0) index = 2;
    index = Std.int(Math.max(0, Math.min(GRID_SIZES.length - 1, index + direction)));
    setGridSize(state, GRID_SIZES[index]);
  }

  /**
   * Snap a dragged position to the grid, unless snapping is off or Alt is held.
   */
  public static function snapDragPosition(state:AssetEditorState, x:Float, y:Float):Array<Float>
  {
    if (!state.snapToGrid || FlxG.keys.pressed.ALT) return [x, y];
    return [snapValue(state, x), snapValue(state, y)];
  }

  static inline function snapValue(state:AssetEditorState, value:Float):Float
  {
    var size:Int = state.gridSize <= 0 ? 1 : state.gridSize;
    return Math.round(value / size) * size;
  }

  static function updateGridOverlay(state:AssetEditorState):Void
  {
    var grid:Null<FlxBackdrop> = state.gridOverlay;
    if (grid == null) return;

    var zoom:Float = state.camView.zoom;
    var cellPixels:Int = Std.int(Math.round(state.gridSize * zoom));
    grid.visible = state.showGrid && cellPixels >= GRID_MIN_CELL_PIXELS;
    if (!grid.visible || cellPixels == state.gridCellPixels) return;
    state.gridCellPixels = cellPixels;

    var cellsPerTile:Int = Std.int(Math.max(GRID_MAJOR_EVERY, Math.floor(GRID_TILE_SIZE / cellPixels / GRID_MAJOR_EVERY) * GRID_MAJOR_EVERY));
    var tilePixels:Int = cellPixels * cellsPerTile;
    var tile:BitmapData = new BitmapData(tilePixels, tilePixels, true, 0x00000000);
    var rect:Rectangle = new Rectangle();
    for (i in 0...cellsPerTile)
    {
      var color:Int = i % GRID_MAJOR_EVERY == 0 ? GRID_MAJOR_LINE_COLOR : GRID_LINE_COLOR;
      rect.setTo(i * cellPixels, 0, 1, tilePixels);
      tile.fillRect(rect, color);
      rect.setTo(0, i * cellPixels, tilePixels, 1);
      tile.fillRect(rect, color);
    }

    var oldGraphic:Null<FlxGraphic> = grid.graphic;
    grid.loadGraphic(tile);
    if (oldGraphic != null) FlxG.bitmap.remove(oldGraphic);

    var textureScale:Float = state.gridSize / cellPixels;
    grid.scale.set(textureScale, textureScale);
    grid.origin.set(0, 0);
  }

  // ==============================
  // BACKGROUND
  // ==============================

  public static function setGalaxyBackground(state:AssetEditorState, value:Bool):Void
  {
    Save.instance.stageEditorGalaxyBackground.value = value;
    if (state.menubarItemGalaxyBackground.selected != value) state.menubarItemGalaxyBackground.selected = value;
    if (state.camBackground != null) state.camBackground.visible = value;
    if (state.galaxySprite != null) state.galaxySprite.visible = value;
    state.checkerboard.visible = !value;
    state.camView.bgColor = value ? 0x00000000 : 0xFF000000;
  }

  // ==============================
  // PROPS
  // ==============================

  static function getBuildTab(state:AssetEditorState):Null<AssetEditorPropertiesToolbox>
  {
    var toolbox:Null<AssetEditorPropertiesToolbox> = AssetEditorToolboxHandler.getPropertiesToolbox(state);
    return toolbox != null && toolbox.isBuildTabActive() ? toolbox : null;
  }

  static function getSelectedPropContext(state:AssetEditorState):Null<{toolbox:AssetEditorPropertiesToolbox, stage:AssetEditorObject, index:Int, prop:StageDataProp}>
  {
    var toolbox:Null<AssetEditorPropertiesToolbox> = getBuildTab(state);
    if (toolbox == null || toolbox.selectedPropIndex < 0)
    {
      notify(state, 'Select a prop in the Build tab first.', Warning);
      return null;
    }
    var stage:Null<AssetEditorObject> = toolbox.getSelectedStage();
    var prop:Null<StageDataProp> = toolbox.getLiveProp(toolbox.selectedPropIndex);
    if (stage == null || prop == null) return null;
    return {toolbox: toolbox, stage: stage, index: toolbox.selectedPropIndex, prop: prop};
  }

  static function commitProp(state:AssetEditorState, stage:AssetEditorObject, index:Int, before:StageDataProp, after:StageDataProp, description:String):Void
  {
    if (EditStagePropCommand.describeProp(before) == EditStagePropCommand.describeProp(after)) return;
    state.performCommand(new EditStagePropCommand(stage, index, EditStagePropCommand.copyProp(before), after, description));
    AssetEditorToolboxHandler.getPropertiesToolbox(state)?.refresh();
  }

  /**
   * Line the selected prop up with the edges or middle of the rest of the stage.
   */
  public static function alignSelectedProp(state:AssetEditorState, mode:AssetEditorAlign):Void
  {
    var context = getSelectedPropContext(state);
    if (context == null) return;

    var stage:Stage = cast context.stage.sprite;
    var sprite:Null<StageProp> = stage.dataPropSprites[context.index];
    if (sprite == null) return;

    var bounds:Null<FlxRect> = null;
    for (i => other in stage.dataPropSprites)
    {
      if (i == context.index || other == null || !other.visible) continue;
      var rect:FlxRect = FlxRect.get(other.x, other.y, other.width, other.height);
      if (bounds == null) bounds = rect;
      else
      {
        bounds.union(rect);
        rect.put();
      }
    }
    if (bounds == null)
    {
      notify(state, 'There is nothing else on the stage to align to.', Warning);
      return;
    }

    var dx:Float = 0;
    var dy:Float = 0;
    switch (mode)
    {
      case LEFT:
        dx = bounds.left - sprite.x;
      case CENTER:
        dx = (bounds.x + bounds.width / 2) - (sprite.x + sprite.width / 2);
      case RIGHT:
        dx = bounds.right - (sprite.x + sprite.width);
      case TOP:
        dy = bounds.top - sprite.y;
      case MIDDLE:
        dy = (bounds.y + bounds.height / 2) - (sprite.y + sprite.height / 2);
      case BOTTOM:
        dy = bounds.bottom - (sprite.y + sprite.height);
    }
    bounds.put();

    var edited:StageDataProp = EditStagePropCommand.copyProp(context.prop);
    edited.position = [Math.round(context.prop.position[0] + dx), Math.round(context.prop.position[1] + dy)];
    commitProp(state, context.stage, context.index, context.prop, edited, 'Align Prop $mode');
  }

  /**
   * Move the selected prop onto the nearest grid point.
   */
  public static function snapSelectedProp(state:AssetEditorState):Void
  {
    var context = getSelectedPropContext(state);
    if (context == null) return;
    var edited:StageDataProp = EditStagePropCommand.copyProp(context.prop);
    edited.position = [snapValue(state, context.prop.position[0]), snapValue(state, context.prop.position[1])];
    commitProp(state, context.stage, context.index, context.prop, edited, 'Snap Prop to Grid');
  }

  /**
   * Move the selected prop in front of or behind the other props.
   */
  public static function arrangeSelectedProp(state:AssetEditorState, mode:AssetEditorArrange):Void
  {
    var context = getSelectedPropContext(state);
    if (context == null) return;

    var data:Null<StageData> = (cast context.stage.sprite : Stage)._data;
    if (data == null) return;

    var current:Int = context.prop.zIndex ?? 0;
    var others:Array<Int> = [for (i => prop in data.props) if (i != context.index) prop.zIndex ?? 0];
    if (data.characters != null)
    {
      for (character in [data.characters.bf, data.characters.dad, data.characters.gf])
      {
        if (character != null) others.push(character.zIndex ?? 0);
      }
    }
    if (others.length == 0) return;

    var target:Int = current;
    switch (mode)
    {
      case FRONT:
        var highest:Int = current;
        for (z in others) if (z >= highest) highest = z + 1;
        target = highest;
      case BACK:
        var lowest:Int = current;
        for (z in others) if (z <= lowest) lowest = z - 1;
        target = lowest;
      case FORWARD:
        var next:Null<Int> = null;
        for (z in others) if (z >= current && (next == null || z < next)) next = z;
        target = next == null ? current : next + 1;
      case BACKWARD:
        var previous:Null<Int> = null;
        for (z in others) if (z <= current && (previous == null || z > previous)) previous = z;
        target = previous == null ? current : previous - 1;
    }
    if (target == current) return;

    var edited:StageDataProp = EditStagePropCommand.copyProp(context.prop);
    edited.zIndex = target;
    commitProp(state, context.stage, context.index, context.prop, edited, mode);
  }

  /**
   * Add a copy of the selected prop, next to it.
   */
  public static function duplicateSelectedProp(state:AssetEditorState):Void
  {
    var context = getSelectedPropContext(state);
    if (context == null) return;
    var copied:Null<StageDataProp> = state.copiedStageProp;
    state.copiedStageProp = EditStagePropCommand.copyProp(context.prop);
    context.toolbox.pasteProp();
    state.copiedStageProp = copied;
  }

  /**
   * Move the selected prop or stage character by a number of grid cells, or pixels when snapping is off.
   */
  public static function nudgeSelection(state:AssetEditorState, x:Int, y:Int):Void
  {
    var toolbox:Null<AssetEditorPropertiesToolbox> = getBuildTab(state);
    if (toolbox == null) return;
    var step:Float = state.snapToGrid ? state.gridSize : state.nudgeStep;
    toolbox.nudgeBuildPosition(x * step, y * step);
  }

  public static function changeNudgeStep(state:AssetEditorState, direction:Int):Void
  {
    var steps:Array<Int> = [1, 5, 10, 25, 50, 100];
    var index:Int = steps.indexOf(state.nudgeStep);
    if (index < 0) index = 1;
    index = Std.int(Math.max(0, Math.min(steps.length - 1, index + direction)));
    state.nudgeStep = steps[index];
  }

  public static function zoomView(state:AssetEditorState, ratio:Float):Void
  {
    var event:CameraViewportEvent = new CameraViewportEvent(CameraViewportEvent.ZOOM);
    event.zoomDelta = Math.log(ratio) * 10;
    state.onViewportZoom(event);
  }

  // ==============================
  // 3D
  // ==============================

  public static function set3DPanelShown(state:AssetEditorState, shown:Bool):Void
  {
    if (state.menubarItem3DPanel.selected != shown) state.menubarItem3DPanel.selected = shown;
    if (shown)
    {
      if (state.panel3D != null) return;
      var panel:AssetEditor3DPanel = new AssetEditor3DPanel(state);
      panel.onDialogClosed = _ ->
      {
        state.panel3D = null;
        if (state.menubarItem3DPanel.selected) state.menubarItem3DPanel.selected = false;
      };
      panel.showDialog(false);
      state.panel3D = panel;
    }
    else
    {
      var panel:Null<AssetEditor3DPanel> = state.panel3D;
      state.panel3D = null;
      panel?.hideDialog(haxe.ui.containers.dialogs.Dialog.DialogButton.CANCEL);
    }
  }

  /**
   * Change the selected stage's data, with undo.
   */
  public static function editStageData(state:AssetEditorState, stage:AssetEditorObject, description:String, mergeKey:Null<String>, change:StageData->Void):Void
  {
    var data:Null<StageData> = (cast stage.sprite : Stage)._data;
    if (data == null) return;
    var edited:Null<StageData> = AssetEditorStageHandler.cloneStageData(data, stage.id);
    if (edited == null) return;
    change(edited);
    state.performCommand(new EditStageDataCommand(stage, data, edited, description, mergeKey));
  }

  // ==============================
  // TOUCH
  // ==============================

  #if FEATURE_TOUCH_CONTROLS
  static function updateTouchGestures(state:AssetEditorState):Void
  {
    if (funkin.util.input.TouchGestureUtil.update())
    {
      if (state.isModalDialogOpen || funkin.util.input.TouchGestureUtil.startedOverUI) return;
      if (!funkin.util.input.TouchUtil.claim(TOUCH_OWNER) && !funkin.util.input.TouchUtil.ownedBy(TOUCH_OWNER)) return;
      state.mainView?.handleTouchGesture(funkin.util.input.TouchGestureUtil.panX, funkin.util.input.TouchGestureUtil.panY, funkin.util.input.TouchGestureUtil.zoomRatio,
        funkin.util.input.TouchGestureUtil.centerX, funkin.util.input.TouchGestureUtil.centerY);
      return;
    }

    if (funkin.util.input.TouchUtil.ownedBy(TOUCH_OWNER) && funkin.util.input.TouchUtil.touchCount == 0) funkin.util.input.TouchUtil.release(TOUCH_OWNER);

    if (!state.isModalDialogOpen && funkin.util.input.TouchUtil.justDoubleTapped && !funkin.util.input.TouchUtil.startedOverUI && state.mainView != null
      && state.mainView.isFreeGamePoint(funkin.util.input.TouchUtil.startGameX, funkin.util.input.TouchUtil.startGameY)
      && state.getObjectAtPoint(funkin.util.input.TouchUtil.startGameX, funkin.util.input.TouchUtil.startGameY) == null)
    {
      state.onResetCameraZoom(null);
      state.onResetCameraScroll(null);
    }
  }
  #end

  public static function notify(state:AssetEditorState, text:String, type:NotificationType = Info):Void
  {
    NotificationManager.instance.addNotification({
      title: 'Asset Editor',
      body: text,
      type: type,
      expiryMs: 2500
    });
  }
}
#end
