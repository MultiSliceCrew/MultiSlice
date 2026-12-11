package funkin.ui.debug;

import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.util.FlxColor;
import flixel.util.typeLimit.NextState;
import funkin.assets.Paths;
import funkin.audio.FunkinSound;
import funkin.graphics.shaders.HSVShader;
import funkin.ui.MusicBeatState;
import funkin.ui.TextMenuList;
import funkin.ui.TextMenuList.TextMenuItem;
import funkin.ui.mainmenu.MainMenuState;
import funkin.ui.transition.Transition;

class DebugMenuState extends MusicBeatState
{
  static final CAMERA_MARGIN:Int = 150;

  static var rememberedSelectedIndex:Int = 0;

  var items:TextMenuList;
  var camFocusPoint:FlxObject;
  var leaving:Bool = false;

  public function new()
  {
    super();
  }

  override function create():Void
  {
    persistentUpdate = true;

    var menuBG:FlxSprite = new FlxSprite().loadGraphic(Paths.image('ui/main-menu/menu-bg').toFlxGraphicAsset());
    menuBG.shader = new HSVShader(0.4, 0.6, 1.2);
    menuBG.setGraphicSize(Std.int(FlxG.width * 1.1));
    menuBG.updateHitbox();
    menuBG.screenCenter();
    menuBG.scrollFactor.set(0, 0);
    add(menuBG);

    add(items = new TextMenuList());

    #if FEATURE_CHART_EDITOR
    createItem('CHART EDITOR', () -> openEditor(() -> new funkin.ui.debug.charting.ChartEditorState(), funkin.ui.debug.charting.ChartEditorState.queryAssets.bind(_, null)));
    #end
    #if FEATURE_ANIMATION_EDITOR
    createItem('ANIMATION EDITOR', () -> openEditor(() -> new funkin.ui.debug.anim.DebugBoundingState(), queryAnimationEditorAssets));
    #end
    #if FEATURE_STAGE_EDITOR
    createItem('STAGE EDITOR', () -> openEditor(() -> new funkin.ui.debug.stageeditor.StageEditorState(), Transition.NO_ASSETS));
    #end
    #if FEATURE_HAXEUI
    createItem('SHADER EDITOR', () -> openEditor(() -> new funkin.ui.debug.shader.ShaderEditorState(), funkin.ui.debug.shader.ShaderEditorState.queryAssets));
    createItem('MUSIC EDITOR', () -> openEditor(() -> new funkin.ui.debug.music.MusicEditorState(), funkin.ui.debug.music.MusicEditorState.queryAssets));
    createItem('SCRIPT EDITOR', () -> openEditor(() -> new funkin.ui.debug.script.ScriptEditorState(), Transition.NO_ASSETS));
    createItem('MODCHART EDITOR', () -> openEditor(() -> new funkin.ui.debug.modchart.ModchartEditorState(), Transition.NO_ASSETS));
    createItem('CUTSCENE EDITOR', () -> openEditor(() -> new funkin.ui.debug.cutscene.CutsceneEditorState(), Transition.NO_ASSETS));
    createItem('NOTE SKIN EDITOR', () -> openEditor(() -> new funkin.ui.debug.noteskin.NoteSkinEditorState(), Transition.NO_ASSETS));
    createItem('PLAYER EDITOR', () -> openEditor(() -> new funkin.ui.debug.player.PlayerEditorState(), funkin.ui.PixelatedIcon.queryAssets));
    createItem('MENU EDITOR', () -> openEditor(() -> new funkin.ui.debug.menu.MenuEditorState(), Transition.NO_ASSETS));
    #end
    #if (FEATURE_HAXEUI && FEATURE_FOXLITE)
    createItem('3D EDITOR', () -> openEditor(() -> new funkin.ui.debug.scene3d.Scene3DEditorState(), Transition.NO_ASSETS));
    #end
    #if FEATURE_CAMERA_EDITOR
    createItem('CAMERA EDITOR', () -> openEditor(() -> new funkin.ui.debug.cameraeditor.CameraEditorState(), Transition.NO_ASSETS));
    #end
    #if FEATURE_ASSET_EDITOR
    createItem('ASSET EDITOR', () -> openEditor(() -> new funkin.ui.debug.asseteditor.AssetEditorState(), Transition.NO_ASSETS));
    #end
    #if !FEATURE_TOUCH_CONTROLS
    createItem('EXIT', exit);
    #end

    camFocusPoint = new FlxObject(0, 0, 140, 70);
    add(camFocusPoint);

    FlxG.camera.follow(camFocusPoint, null, 0.085);
    FlxG.camera.deadzone.set(0, CAMERA_MARGIN / 2, FlxG.camera.width, FlxG.camera.height - CAMERA_MARGIN + 40);
    FlxG.camera.minScrollY = -CAMERA_MARGIN / 2;

    items.onChange.add(onMenuChange);
    if (items.length > 0)
    {
      items.selectItem(Std.int(Math.min(rememberedSelectedIndex, items.length - 1)));
      onMenuChange(items.selectedItem);
    }

    super.create();

    #if FEATURE_TOUCH_CONTROLS
    addBackButton(FlxG.width - 230, FlxG.height - 200, FlxColor.WHITE, exit, 1.0);
    backButton?.onConfirmStart.add(() ->
    {
      items.busy = true;
      leaving = true;
    });
    #end
  }

  function createItem(name:String, callback:Void->Void):TextMenuItem
  {
    var item:TextMenuItem = items.createItem(0, 100 + items.length * 100, name, BOLD, callback);
    item.screenCenter(X);
    return item;
  }

  function onMenuChange(selected:TextMenuItem):Void
  {
    camFocusPoint.y = selected.y;
  }

  static function queryAnimationEditorAssets(type:funkin.assets.Assets.AssetType):Array<funkin.assets.Paths.AssetPath>
  {
    try
    {
      return funkin.data.stage.StageRegistry.instance.queryAssets(type, 'mainStage', {});
    }
    catch (e:Dynamic)
    {
      return [];
    }
  }

  function openEditor(state:NextState, assetQuery:(funkin.assets.Assets.AssetType) -> Array<funkin.assets.Paths.AssetPath>):Void
  {
    if (leaving) return;
    leaving = true;
    items.busy = true;
    rememberedSelectedIndex = items.selectedIndex;

    funkin.ui.quickpanel.QuickPanelState.stopMusic();
    Transition.switchState(state, {
      transition: Throbber,
      assetQuery: assetQuery
    });
  }

  public static function leaveEditor():Void
  {
    Transition.switchState(() -> new MainMenuState(), {
      assetQuery: MainMenuState.queryAssets,
      transition: BlackScreen(None, None)
    });
  }

  function exit():Void
  {
    leaving = true;
    items.busy = true;
    rememberedSelectedIndex = items.selectedIndex;

    Transition.switchState(() -> new MainMenuState(), {
      transition: BlackScreen(Fade(North), Fade(South)),
      assetQuery: MainMenuState.queryAssets
    });
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (leaving) return;

    var androidBack:Bool = #if android FlxG.android.justReleased.BACK #else false #end;
    if (controls.BACK || androidBack)
    {
      FunkinSound.playOnce(funkin.assets.ValidatedPaths.sound('ui/main-menu/cancel-menu').toString());
      exit();
    }
  }
}
