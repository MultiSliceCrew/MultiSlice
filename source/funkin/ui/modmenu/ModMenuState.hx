package funkin.ui.modmenu;

import flixel.FlxSprite;

import flixel.FlxG;
import flixel.addons.transition.FlxTransitionableState;
import flixel.FlxCamera;
import flixel.FlxObject;
import flixel.math.FlxPoint;
import flixel.math.FlxRect;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxDirection;
import funkin.assets.Paths;
import funkin.audio.FunkinSound;
import funkin.graphics.FunkinCamera;
import funkin.graphics.FunkinSprite;
import funkin.graphics.framebuffer.DropShadowLayer;
import funkin.input.Cursor;
import funkin.modding.PolymodHandler;
import funkin.ui.scaling.FullScreenScaleMode;
import funkin.ui.MusicBeatState;
import funkin.ui.UIStateMachine;
import funkin.ui.mainmenu.MainMenuState;
import funkin.ui.transition.Transition;
import funkin.ui.transition.preload.hotreload.HotReloadState;
import funkin.util.file.FileUtil;
import funkin.util.animation.PropertyAnimator;
import funkin.util.stateMachine.StateMachine;
import haxe.io.Path;
#if android
import funkin.external.android.DataFolderUtil;
#elseif ios
import lime.system.System;
#end
#if FEATURE_ONE_CLICK_INSTALL
import funkin.modding.install.ModInstaller.OneClickRequest;
#end
#if FEATURE_TOUCH_CONTROLS
import funkin.util.input.TouchUtil;
import funkin.util.input.SwipeUtil;
import funkin.touch.input.ControlsHandler;
#end

#if FEATURE_AUTO_INSTALL
import automodinstaller.FoundMod;
import automodinstaller.InstallMode;
import automodinstaller.InstallResult;
import funkin.modding.install.AutoInstall;
import funkin.ui.gamebanana.GameBananaButton;
import funkin.ui.gamebanana.GameBananaTheme;
#end

/**
 * The user interface for the mod menu.
 */
class ModMenuState extends MusicBeatState
{
  /**
   * The currently active ModMenuState.
   * There should be only one ModMenuState in existence at a time, we can use a singleton.
   */
  public static var instance:Null<ModMenuState> = null;

  /**
   * The mod ID for base game.
   */
  public static inline final BASE_GAME_MOD_ID:String = '__base_game__';

  /**
   * The base path for the base game.
   */
  public static inline final BASE_GAME_MOD_ICON_PATH:String = 'ui/mods/base-icon';

  /**
   * The full mod menu scene with bf gf and such.
   */
  public var scene:ModMenuScene;

  /**
   * BF in the mod menu.
   */
  public var bf(get, never):ModMenuCharacter;

  inline function get_bf():ModMenuCharacter return scene.bf;

  /**
   * GF in the mod menu.
   */
  public var gf(get, never):ModMenuCharacter;

  inline function get_gf():ModMenuCharacter return scene.gf;

  /**
   * The ambience in the mod menu.
   */
  public var ambience:ModMenuAmbience;

  /**
   * The drop shadow layer instance for UI elements.
   */
  public var dropShadowUI:DropShadowLayer;

  /**
   * The drop shadow layer instance for characters.
   * Slightly weaker than the UI one.
   */
  public var dropShadowCharacters:DropShadowLayer;

  /**
   * The camera that houses the characters in the mod menu.
   * Required for a weaker drop shadow effect on the characters specifically.
   */
  public var camCharacters:FunkinCamera;

  /**
   * The camera that houses some UI elements in the mod menu.
   * Yes, really. This is needed for layering.
   */
  public var camHUD:FunkinCamera;

  /**
   * The camera that houses literally everything else.
   */
  public var camOther:FunkinCamera;

  /**
   * The camera of the action sheet, above every other camera of the menu.
   */
  public var camSheet:FunkinCamera;

  var actionSheet:Null<ModMenuActionSheet> = null;

  var leftRectangle:FunkinSprite = new FunkinSprite();
  var rightRectangle:FunkinSprite = new FunkinSprite();
  var buttonBackToMenu:ModMenuButton = new ModMenuButton();
  var buttonOpenFolder:ModMenuButton = new ModMenuButton();
  var buttonDone:ModMenuButton = new ModMenuButton();

  /**
   * For some reason back to menu button's hitbox is bigger than the graphics.
   */
  var hitboxOpenFolder:FunkinSprite;

  var buttonGameBanana:Null<FlxSprite> = null;

  var gameBananaSelected:Bool = false;

  #if FEATURE_AUTO_INSTALL
  var buttonAuto:Null<GameBananaButton> = null;

  var autoCard:Null<AutoInstallCard> = null;
  #end

  /**
   * Handles the overall state of the menu, and so what can be interacted with.
   */
  var uiState:UIStateMachine;

  /**
   * Delay between navigation steps.
   */
  static final NAV_DELAY:Float = 0.6;

  /**
   * Initial value of the multiplier for accelerating the delay timer.
   */
  static final NAV_ACCELERATION_INITIAL:Float = 2.5;

  /**
   * Limit of the multiplier for accelerating the delay timer.
   */
  static final NAV_ACCELERATION_LIMIT:Float = 7.5;

  /**
   * Array of directions used for navigation handling.
   */
  static final NAV_DIRECTIONS:Array<FlxDirection> = [FlxDirection.UP, FlxDirection.DOWN, FlxDirection.LEFT, FlxDirection.RIGHT];

  /**
   * Currently used direction when holding a key.
   */
  var heldDirection(default, set):Null<FlxDirection> = null;

  function set_heldDirection(value:Null<FlxDirection>):Null<FlxDirection>
  {
    heldDirection = value;

    navDelayTimer = 0;
    navSpeed = NAV_ACCELERATION_INITIAL;

    return value;
  }

  /**
   * Timer of the delay between steps.
   */
  var navDelayTimer:Float = 0;

  /**
   * Current speed of the delay timer.
   */
  var navSpeed:Float = NAV_ACCELERATION_INITIAL;

  /**
   * Whether the last thing selected was in the left column (the disabled list and the open folder button)
   * or the right column (the enabled list and the done button). The back button uses this to know where to return to.
   */
  var lastColumnLeft:Bool = true;

  var disabledModItems:ModMenuItemList = new ModMenuItemList();
  var enabledModItems:ModMenuItemList = new ModMenuItemList();

  /**
   * The dependency rules, disk sync and apply logic for both the enabled and disabled mod lists.
   */
  var lists:ModListManager;

  /**
   * Drag and drop, and one-click installs handler.
   */
  public var installer:ModMenuInstaller;

  /**
   * Mod archives to install once the menu opens, like a `.fnfmod` the game was launched with.
   */
  public static var pendingArchivePaths:Array<String> = [];

  var selection:ModMenuSelection = DisabledModList;
  var openFolderAnimator:PropertyAnimator;
  var doneButtonAnimator:PropertyAnimator;
  var lastSelectDir:Null<FlxDirection> = null;
  var menuBG:FunkinSprite;

  public function new()
  {
    super();

    ambience = new ModMenuAmbience({
      baseAmbiencePath: 'ui/mods/mod-menu-ambience',
      randomSoundPath: 'ui/mods/sounds',
      randomSoundWait: 7.0,
      randomTimeRange: FlxPoint.get(6.0, 10.0),
      fadeInTime: 4.0
    });

    ModMenuScene.cacheAssets();

    camCharacters = new FunkinCamera('modMenuCharacters');
    camHUD = new FunkinCamera('modMenuHUD');
    camOther = new FunkinCamera('modMenuOther');
    camSheet = new FunkinCamera('modMenuSheet');
    lists = new ModListManager(disabledModItems, enabledModItems, (newSelection) ->
    {
      selection = newSelection;
    });

    // uiState
    uiState = new UIStateMachine();
    uiState.onStateChange.add(onUIStateChange);
  }

  override public function create():Void
  {
    if (instance != null)
    {
      FlxG.log.warn('WARNING: ModMenuState instance already exists. This should not happen.');
    }

    instance = this;

    #if (FLX_MOUSE && !mobile)
    Cursor.show();
    #end

    camCharacters.bgColor.alpha = 0;
    camHUD.bgColor.alpha = 0;
    camOther.bgColor.alpha = 0;
    camSheet.bgColor.alpha = 0;

    FlxG.cameras.reset(camOther);
    FlxG.cameras.add(camCharacters, false);
    FlxG.cameras.add(camHUD, false);
    FlxG.cameras.add(camSheet, false);

    transIn = FlxTransitionableState.defaultTransIn;
    transOut = FlxTransitionableState.defaultTransOut;

    // Needs to come AFTER the cameras are added so the transition is layered properly
    super.create();

    enabledModItems.pinnedTopModId = BASE_GAME_MOD_ID;

    menuBG = new FunkinSprite().loadTexture('ui/mods/bg');
    menuBG.scale.set(0.66, 0.67);
    menuBG.updateHitbox();
    menuBG.screenCenter();
    menuBG.scrollFactor.set(0, 0);
    menuBG.zIndex = 0;
    add(menuBG);

    dropShadowUI = new DropShadowLayer(cast FlxG.camera, 0xA91E1E1E, 2, 2);
    dropShadowUI.zIndex = 5;
    add(dropShadowUI);

    dropShadowCharacters = new DropShadowLayer(camCharacters, 0xA91E1E1E, 2, 1);
    dropShadowCharacters.zIndex = 0;
    dropShadowCharacters.camera = camCharacters;
    add(dropShadowCharacters);

    var topText:FunkinSprite = new FunkinSprite().loadTexture('ui/mods/top-text');
    topText.scale.set(0.66, 0.67);
    topText.updateHitbox();
    topText.screenCenter(X);
    topText.y = FlxG.height * 0.035;
    topText.zIndex = 10;
    add(topText);

    leftRectangle.x = FlxG.width * 0.047 + FullScreenScaleMode.gameCutoutSize.x / 2.5;
    leftRectangle.y = FlxG.height * 0.19;
    leftRectangle.scale.set(0.64, 0.67);
    leftRectangle.loadTexture('ui/mods/box');
    leftRectangle.updateHitbox();
    leftRectangle.zIndex = 10;
    add(leftRectangle);

    var distanceBetweenRectangles:Int = 35;
    rightRectangle.x = leftRectangle.x + leftRectangle.width + distanceBetweenRectangles;
    rightRectangle.y = leftRectangle.y;
    rightRectangle.scale.set(0.64, 0.67);
    rightRectangle.loadTexture('ui/mods/box');
    rightRectangle.updateHitbox();
    rightRectangle.zIndex = 10;
    add(rightRectangle);

    var dragTextWidth:Float = leftRectangle.width + rightRectangle.width + distanceBetweenRectangles;
    var dragText:FlxText = new FlxText(leftRectangle.x, FlxG.height * 0.13, dragTextWidth, 'Drag packs onto this window to add new stuff');
    #if FEATURE_TOUCH_CONTROLS
    dragText.text = 'Tap to move, hold for options, drag to reorder';
    #end
    dragText.setFormat(Paths.font('ui/fonts/FunkinLingLong', 'otf'), 32, FlxColor.WHITE, FlxTextAlign.CENTER);
    dragText.scale.set(1, 0.8);
    dragText.letterSpacing = 5;
    dragText.zIndex = 10;
    add(dragText);

    refreshModList(false);

    enabledModItems.zIndex = 15;
    enabledModItems.addElements();
    add(enabledModItems);

    disabledModItems.zIndex = 15;
    disabledModItems.addElements();
    add(disabledModItems);

    lists.attachTransitionLayer(20);

    enabledModItems.titleText.x = rightRectangle.x + (rightRectangle.width / 2) - (enabledModItems.titleText.width / 2);
    enabledModItems.titleText.y = rightRectangle.y + 14;
    disabledModItems.titleText.x = leftRectangle.x + (leftRectangle.width / 2) - (disabledModItems.titleText.width / 2);
    disabledModItems.titleText.y = leftRectangle.y + 14;

    enabledModItems.clipRect = FlxRect.get(rightRectangle.x, rightRectangle.y + 60, rightRectangle.width, rightRectangle.height - 75);
    disabledModItems.clipRect = FlxRect.get(leftRectangle.x, leftRectangle.y + 60, leftRectangle.width, leftRectangle.height - 75);

    refreshModList(false);

    buttonBackToMenu.loadTextureAtlas('ui/mods/back-arrow');
    buttonBackToMenu.scale.set(0.7, 0.7);
    buttonBackToMenu.updateHitbox();

    buttonBackToMenu.x = disabledModItems.x - 50 - FullScreenScaleMode.gameCutoutSize.x / 10;
    buttonBackToMenu.y = topText.y + (topText.height / 2) - (buttonBackToMenu.height / 2) + 3;

    buttonBackToMenu.anim.addByFrameLabel('idle', 'default', 24);
    buttonBackToMenu.anim.addByFrameLabel('press', 'press hold', 24, false);
    buttonBackToMenu.anim.addByFrameLabel('hover', 'highlighted', 24);
    buttonBackToMenu.anim.addByFrameLabel('confirm', 'confirm', 24, false);

    playBackButtonAnimation('idle', true);
    buttonBackToMenu.animation.onFinish.add((name:String) ->
    {
      switch (backPressStage)
      {
        case 1:
          trace(' MOD MENU '.bold().bg_orange() + ' Back button pressed, confirming exit...');
          backPressStage = 2;
          playBackButtonAnimation('confirm', true);
        case 2:
          trace(' MOD MENU '.bold().bg_orange() + ' Back button confirm finished, returning to main menu...');
          backPressStage = 3;
        default:
      }
    });

    buttonBackToMenu.zIndex = 10;
    add(buttonBackToMenu);

    scene = new ModMenuScene(instance, camCharacters, dropShadowCharacters, lists.getEnabledModIdsWithBaseGame);
    scene.build(rightRectangle.x);

    buttonDone.x = scene.carBattery.x - 100;
    buttonDone.y = FlxG.height * 0.89;
    buttonDone.scale.set(0.65, 0.65);
    buttonDone.loadTexture('ui/mods/done');
    buttonDone.updateHitbox();
    buttonDone.zIndex = 1000;
    buttonDone.camera = camHUD;
    buttonDone.graphicName = 'done';
    add(buttonDone);

    var openFolderGraphic = #if sys 'open-folder' #else 'import-folder' #end;
    buttonOpenFolder.x = leftRectangle.x + 180;
    buttonOpenFolder.y = FlxG.height * 0.89;
    buttonOpenFolder.scale.set(0.65, 0.65);
    buttonOpenFolder.loadTexture('ui/mods/$openFolderGraphic');
    buttonOpenFolder.updateHitbox();
    buttonOpenFolder.zIndex = 1000;
    buttonOpenFolder.camera = camHUD;
    buttonOpenFolder.graphicName = openFolderGraphic;
    add(buttonOpenFolder);

    hitboxOpenFolder = new FunkinSprite(
      buttonOpenFolder.x,
      buttonOpenFolder.y
    ).makeSolidColor(Std.int(buttonOpenFolder.width), Std.int(buttonOpenFolder.height), FlxColor.GREEN);
    hitboxOpenFolder.updateHitbox();
    hitboxOpenFolder.camera = camHUD;

    openFolderAnimator = buttonOpenFolder.createPressAnimator(0.65, 0.72);
    doneButtonAnimator = buttonDone.createPressAnimator(0.65, 0.72);

    #if (FEATURE_ONE_CLICK_INSTALL && sys)
    final gameBanana:FlxSprite = new FlxSprite().loadGraphic(funkin.assets.Paths.file('ui/gamebanana/button', 'png').toFlxGraphicAsset());
    gameBanana.scale.set(0.75, 0.75);
    gameBanana.updateHitbox();
    final rowLeft:Float = buttonOpenFolder.x + buttonOpenFolder.width;
    final rowRight:Float = buttonDone.x;
    if (rowRight - rowLeft > gameBanana.width + 20)
    {
      gameBanana.x = rowLeft + (rowRight - rowLeft - gameBanana.width) / 2;
      gameBanana.y = buttonOpenFolder.y + (buttonOpenFolder.height - gameBanana.height) / 2;
    }
    else
    {
      final space:Float = FlxG.width - FullScreenScaleMode.gameCutoutSize.x / 2.5 - (topText.x + topText.width);
      if (space < gameBanana.width + 40)
      {
        final fit:Float = Math.max(0.45, 0.75 * (space - 40) / gameBanana.width);
        gameBanana.scale.set(fit, fit);
        gameBanana.updateHitbox();
      }
      gameBanana.x = topText.x + topText.width + (space - gameBanana.width) / 2;
      gameBanana.y = topText.y + (topText.height - gameBanana.height) / 2;
    }
    gameBanana.camera = camHUD;
    gameBanana.zIndex = 1000;
    add(gameBanana);
    buttonGameBanana = gameBanana;
    #end

    #if FEATURE_AUTO_INSTALL
    if (AutoInstall.installer != null)
    {
      final autoWidth:Float = 232;
      final auto:GameBananaButton = new GameBananaButton('auto', 0, 0, autoWidth, 38, '', 'auto', true, 15);
      final underBanana:Bool = gameBanana.y < FlxG.height / 2;
      auto.x = underBanana ? gameBanana.x + (gameBanana.width - autoWidth) / 2 : FlxG.width - FullScreenScaleMode.gameCutoutSize.x / 2.5 - autoWidth - 30;
      auto.y = underBanana ? gameBanana.y + gameBanana.height + 6 : topText.y + (topText.height - 38) / 2;
      auto.x = Math.min(auto.x, FlxG.width - autoWidth - 8);
      auto.camera = camHUD;
      auto.zIndex = 1000;
      add(auto);
      buttonAuto = auto;
      final card:AutoInstallCard = new AutoInstallCard(FlxG.width - AutoInstallCard.WIDTH - 20 - FullScreenScaleMode.gameCutoutSize.x / 2.5, buttonDone.y - AutoInstallCard.HEIGHT - 14);
      card.camera = camHUD;
      card.zIndex = 1200;
      add(card);
      autoCard = card;
      AutoInstall.onChange.add(refreshAuto);
      AutoInstall.onInstalled.add(onAutoInstalled);
      refreshAuto();
    }
    #end

    actionSheet = new ModMenuActionSheet(camSheet);
    actionSheet.zIndex = 5000;
    add(actionSheet);

    installer = new ModMenuInstaller(highlightNewMod, (enabled) ->
    {
      uiState.transition((enabled) ? Idle : Disabled);
    });

    installer.build(camHUD);
    #if (FEATURE_ONE_CLICK_INSTALL && sys)
    funkin.modding.install.ModInstallQueue.onInstalled.add(onQueueInstalled);
    #end
    #if ios
    importInbox();
    #end

    var pendingArchivePath:Null<String> = pendingArchivePaths.shift();
    if (pendingArchivePath != null) installer.installZip(pendingArchivePath);

    enabledModItems.repositionItems();
    disabledModItems.repositionItems();

    var usingTouch:Bool = false;

    #if FEATURE_TOUCH_CONTROLS
    if (!ControlsHandler.usingExternalInputDevice)
    {
      usingTouch = true;
    }
    #end

    if (disabledModItems.modItems.length > 0)
    {
      if (!usingTouch)
      {
        disabledModItems.selectFirstItem();
      }
      selection = DisabledModList;
      enabledModItems.deselectAll();
    }
    else
    {
      if (!usingTouch)
      {
        enabledModItems.selectFirstItem();
      }
      selection = EnabledModList;
      disabledModItems.deselectAll();
    }

    #if ((sys && !mobile) || (js && html5))
    FlxG.stage.window.onDropFile.add(onDropFile);
    FlxG.stage.window.onDropBegin.add(startFileDropHover);
    FlxG.stage.window.onDropComplete.add(hideFileDropHover);
    #end

    FlxG.autoPause = false;

    // Adding the dropshadow blacklist here since everything is initialized by this point
    dropShadowUI.blacklistSprite(menuBG);
    scene.blacklistFromShadow(dropShadowUI);

    scene.changeCharacters();

    ambience.initialize();

    disabledModItems.snapScroll();
    enabledModItems.snapScroll();

    this.refresh();
  }

  var backPressStage:Int = 0;

  function playBackButtonAnimation(name:String, force:Bool = false):Void
  {
    if (buttonBackToMenu == null || buttonBackToMenu.animation == null) return;
    if (!force && buttonBackToMenu.getCurrentAnimation() == name) return;

    buttonBackToMenu.animation.play(name, force);
  }

  function pressBackButton():Void
  {
    if (uiState.is(Exiting) || !uiState.transition(UIState.Exiting)) return;
    backPressStage = 1;
    playBackButtonAnimation('press', true);
  }

  function startFileDropHover():Void
  {
    if (!canDropFiles()) return;

    installer.showDropOverlay();
  }

  function hideFileDropHover(x:Float, y:Float):Void
  {
    installer.hideDropOverlay();
  }

  function rescanFolder(everything:Bool = false):Void
  {
    if (lists.hasFolderChanged(everything))
    {
      trace(' MOD MENU '.bold().bg_orange() + ' Mod folder changed, refreshing list.');
      refreshModList();
    }
  }

  // OVERRIDES //

  override public function destroy():Void
  {
    super.destroy();

    // Stops in-flight downloads, and drops the queue.
    installer?.destroy();
    #if (FEATURE_ONE_CLICK_INSTALL && sys)
    funkin.modding.install.ModInstallQueue.onInstalled.remove(onQueueInstalled);
    #end
    #if FEATURE_AUTO_INSTALL
    AutoInstall.onChange.remove(refreshAuto);
    AutoInstall.onInstalled.remove(onAutoInstalled);
    #end

    FlxG.autoPause = Preferences.autoPause;
    #if ((sys && !mobile) || (js && html5))
    FlxG.stage.window.onDropFile.remove(onDropFile);
    FlxG.stage.window.onDropBegin.remove(startFileDropHover);
    FlxG.stage.window.onDropComplete.remove(hideFileDropHover);
    #end

    ambience.destroy();

    instance = null;
  }

  /**
   * Callback ran when a file is dropped onto the window.
   * @param file The file that was dropped.
   * @param state The state that was dropped.
   * @param x The x position of the dropped file.
   * @param y The y position of the dropped file.
   */
  public function onDropFile(file:lime.utils.DroppedFile, state:String, x:Float, y:Float):Void
  {
    if (!canDropFiles()) return;

    installer.installDropped(file);
  }

  /**
   * Rebuilds the list after something landed in the mods folder, then flashes whatever showed up.
   * Shared by drag and drop and by one-click installs.
   */
  #if (FEATURE_ONE_CLICK_INSTALL && sys)
  function onQueueInstalled(_):Void
  {
    highlightNewMod();
  }
  #end

  #if FEATURE_AUTO_INSTALL
  function refreshAuto():Void
  {
    final button:Null<GameBananaButton> = buttonAuto;
    if (button == null) return;
    button.chosen = AutoInstall.mode != OFF;
    button.setText('Auto install: ${AutoInstall.modeName()}');
  }

  function onAutoInstalled(result:Null<InstallResult>):Void
  {
    if (result == null) refreshModList();
    else
      highlightNewMod();
  }

  function openAutoInstall():Void
  {
    if (actionSheet == null || !uiState.canInteract()) return;
    AutoInstall.markAsked();
    FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/scroll-menu'), {volume: 0.4});
    final pick = (label:String, detail:String, mode:InstallMode) -> ({
      label: AutoInstall.chosen && AutoInstall.mode == mode ? '$label (now)' : label,
      detail: detail,
      action: () -> AutoInstall.choose(mode)
    } : ModMenuActionSheet.ModMenuSheetOption);
    final options:Array<ModMenuActionSheet.ModMenuSheetOption> = [
      pick('Yes, by itself', 'You can stop or undo each one', AUTO),
      pick('Ask me first', 'Nothing is installed without your answer', ASK),
      pick('No', 'Only what you choose here or on GameBanana', OFF)
    ];
    #if android
    if (AutoInstall.mode != OFF && !AutoInstall.readable) options.unshift({
      label: 'Allow access to your downloads',
      detail: 'Without it the game can not see them',
      action: AutoInstall.askForAccess
    });
    #end
    actionSheet.open('Install mods by itself?', options,
      'The game finds the mods that you download in your Downloads folder and puts them here, and keeps the ones from GameBanana updated.', 'Close');
  }

  function offerMods():Void
  {
    if (actionSheet == null || actionSheet.isOpen || !uiState.canInteract() || lists.hasTransitions || installer.isInstalling()) return;
    if (!AutoInstall.wasAsked())
    {
      openAutoInstall();
      return;
    }
    if (AutoInstall.mode == OFF) return;
    final found:Array<FoundMod> = AutoInstall.offers();
    if (found.length > 0)
    {
      final one:Bool = found.length == 1;
      final options:Array<ModMenuActionSheet.ModMenuSheetOption> = [
        {label: AutoInstall.verb(found), action: () -> AutoInstall.accept(found)}
      ];
      if (AutoInstall.mode != AUTO && !AutoInstall.needsCare(found[0])) options.push({
        label: 'Always by itself',
        detail: one ? 'This one and the next ones' : 'These and the next ones',
        action: () ->
        {
          AutoInstall.choose(AUTO);
          AutoInstall.accept(found);
        }
      });
      options.push({
        label: one ? 'Leave it' : 'Leave them',
        detail: 'The game does not ask about ${one ? 'it' : 'them'} again',
        action: () -> AutoInstall.refuse(found)
      });
      actionSheet.open(AutoInstall.heading(found), options, AutoInstall.describe(found), 'Not now');
      AutoInstall.postpone(found);
      return;
    }
    final updates = AutoInstall.updates;
    if (updates.length == 0) return;
    actionSheet.open(updates.length == 1 ? 'Update "${updates[0].name}"?' : 'Update ${updates.length} mods?', [
      {label: updates.length == 1 ? 'Update' : 'Update all', action: () -> AutoInstall.queueUpdates(updates)},
      {label: 'Always by itself', action: () ->
        {
          AutoInstall.choose(AUTO);
        }}
    ], updates.length == 1 ? 'There is a new version on GameBanana.' : [for (info in updates) info.name].join('\n'), 'Not now');
    AutoInstall.skipUpdates();
  }
  #end

  function highlightNewMod():Void
  {
    var newItems = refreshModList();
    for (item in newItems)
    {
      if (item.mod != null)
      {
        item.flashBackground();
        break;
      }
    }

    handleSelection();
  }

  #if FEATURE_ONE_CLICK_INSTALL
  /**
   * Begins one click install of a mod from GameBanana. This will fetch the metadata, download the icon, and start the download.
   * @param request The parsed link.
   */
  public function beginOneClickInstall(request:OneClickRequest):Void
  {
    if (installer == null) return;

    installer.beginOneClick(request);
  }

  /**
   * Tells the card how many more mods are lined up behind the one it's showing.
   * @param count The number of mods.
   */
  public function setInstallQueueCount(count:Int):Void
  {
    if (installer == null) return;

    installer.setQueueCount(count);
  }

  #end

  #if (FEATURE_ONE_CLICK_INSTALL || android)
  /**
   * Handles input while the install overlay is up, and swallows everything else.
   */
  function handleInstallPopupInput():Void
  {
    switch (installer.popup.state)
    {
      case Downloading:
        #if FEATURE_ONE_CLICK_INSTALL
        if (controls.BACK_P #if FEATURE_TOUCH_CONTROLS || installer.popup.wasTapped() #end) installer.cancelOneClick();
        #end

      case Result:
        // The card clears itself, this is only here for a player who doesn't want to wait on it.
        if (FlxG.keys.justPressed.ANY || controls.ACCEPT_P || controls.BACK_P #if FEATURE_TOUCH_CONTROLS || TouchUtil.justPressed #end)
        {
          installer.popup.hide();
        }

      default:
        // Busy and Hidden take no input.
    }
  }
  #end

  var secondCounter:Float = 0;
  var backTimer:Float = 0;

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (backPressStage == 3)
    {
      backTimer += elapsed;
      if (backTimer >= 0.35) backToMainMenu();
    }

    secondCounter += elapsed;
    if (secondCounter >= 2)
    {
      secondCounter = 0;
      rescanFolder();
    }

    if (!uiState.is(Exiting)) scene.updateBlink(elapsed);

    syncInteractionState();

    handleInput(elapsed);

    if (scene.updateAftermath(elapsed)) applyModlist();

    if (fadingItems.length > 0)
    {
      // Iterating backwards so finished fades can be removed in place, super micro optimization
      var i:Int = fadingItems.length;
      while (i-- > 0)
      {
        var fade = fadingItems[i];
        fade.elapsed += elapsed;
        var t = Math.min(1, fade.elapsed / fade.duration);
        fade.item.localAlpha = FlxEase.quadOut(t);
        if (t >= 1) fadingItems.splice(i, 1);
      }
    }

    #if android
    if (uiState.canInteract()) funkin.util.mobile.IncomingFilesHandler.installNext(installer);
    #end

    installer.update(elapsed);
    #if FEATURE_AUTO_INSTALL
    if (buttonAuto != null) offerMods();
    #end
  }

  override public function onFocus():Void
  {
    super.onFocus();
    rescanFolder(true);
  }

  // INPUT //

  function handleInput(elapsed:Float):Void
  {
    #if android
    final androidBack:Bool = FlxG.android.justReleased.BACK;
    #else
    final androidBack:Bool = false;
    #end

    if (actionSheet != null && actionSheet.isOpen)
    {
      if (androidBack) actionSheet.cancel();
      else
        actionSheet.handleInput(controls);
      return;
    }

    if (androidBack && uiState.canInteract() && #if (FEATURE_ONE_CLICK_INSTALL || android) !installer.popup.isBlocking() #else true #end)
    {
      FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/cancel-menu'), {volume: 0.4});
      pressBackButton();
      return;
    }

    #if (FEATURE_ONE_CLICK_INSTALL || android)
    // The install overlay is modal, so it gets first refusal on every input.
    if (installer.popup != null && installer.popup.isBlocking())
    {
      handleInstallPopupInput();
      return;
    }
    #end

    if (uiState.canInteract())
    {
      #if FEATURE_AUTO_INSTALL
      if (autoCard != null && autoCard.overPointer())
      {
        handleKeyboard(elapsed);
        return;
      }
      #end

      #if FEATURE_TOUCH_CONTROLS
      if (ControlsHandler.lastInputTouch)
      {
        handleTouch(elapsed);

        return;
      }
      #end

      #if (FLX_MOUSE && !mobile)
      handleMouse(elapsed);
      if (mouseList != null || mouseButton != null) return;
      #end

      handleKeyboard(elapsed);
    }
    else if (uiState.is(Exiting) && scene.isShocking && (controls.ACCEPT_P #if FEATURE_TOUCH_CONTROLS || TouchUtil.justPressed #end))
    {
      scene.skipShock();
    }
  }

  #if (FLX_MOUSE && !mobile)
  final mouseDragThreshold:Float = 8;
  var mouseList:Null<ModMenuItemList> = null;
  var mouseItem:Null<ModMenuItem> = null;
  var mouseStartY:Float = 0;
  var mouseLastY:Float = 0;
  var mouseScrolling:Bool = false;
  var mouseReordering:Bool = false;
  var mouseReorderSlot:Int = -1;
  var mouseActive:Bool = false;
  var mouseButton:Null<ModMenuSelection> = null;

  function mouseOver(object:Null<FlxObject>, ?camera:FlxCamera):Bool
  {
    if (object == null || !object.visible || !object.exists) return false;
    final cam:FlxCamera = camera ?? object.cameras[0];
    final point:FlxPoint = FlxG.mouse.getWorldPosition(cam);
    final result:Bool = object.overlapsPoint(point, true, cam);
    point.put();
    return result;
  }

  function mouseItemIn(itemList:ModMenuItemList, box:FunkinSprite):Null<ModMenuItem>
  {
    if (!mouseOver(box)) return null;
    final point:FlxPoint = FlxG.mouse.getWorldPosition(box.cameras[0]);
    final inView:Bool = point.y >= box.y + 60 && point.y <= box.y + box.height - 15;
    point.put();
    if (!inView) return null;
    for (item in itemList.modItems)
    {
      if (mouseOver(item)) return item;
    }
    return null;
  }

  function mouseButtonAt():Null<ModMenuSelection>
  {
    if (mouseOver(hitboxOpenFolder)) return OpenModsFolder;
    if (mouseOver(buttonDone)) return Done;
    if (mouseOver(buttonBackToMenu)) return BackToMenu;
    if (buttonGameBanana != null && buttonGameBanana.visible && mouseOver(buttonGameBanana, camHUD)) return GameBanana;
    #if FEATURE_AUTO_INSTALL
    if (buttonAuto != null && buttonAuto.contains(FlxG.mouse.viewX, FlxG.mouse.viewY)) return AutoInstalls;
    #end
    return null;
  }

  function mouseSelect(target:ModMenuSelection, ?item:ModMenuItem):Void
  {
    if (selection != target)
    {
      oldSelection = selection;
      selection = target;
      handleSelection();
    }
    if (item == null) return;
    final list:ModMenuItemList = target == DisabledModList ? disabledModItems : enabledModItems;
    if (list.selectedModItem != item)
    {
      list.selectModItem(item, false);
      FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/scroll-menu'), {volume: 0.4});
    }
  }

  function resetMouse():Void
  {
    if (mouseReordering) enabledModItems.deselect();
    mouseList = null;
    mouseItem = null;
    mouseScrolling = false;
    mouseReordering = false;
    mouseReorderSlot = -1;
    mouseButton = null;
  }

  function handleMouseReorder():Void
  {
    if (mouseItem == null) return;
    final itemCount:Int = enabledModItems.modItems.length;
    final point:FlxPoint = FlxG.mouse.getWorldPosition(rightRectangle.cameras[0]);
    final localY:Float = point.y - enabledModItems.y - enabledModItems.scrollOffset - ModMenuItemList.ITEM_Y_OFFSET + 8;
    point.put();

    var slot:Int = itemCount - 1 - Math.floor(localY / 112);
    if (slot < 0) slot = 0;
    if (slot > itemCount - 1) slot = itemCount - 1;
    if (slot == mouseReorderSlot) return;

    final index:Int = enabledModItems.modItems.indexOf(mouseItem);
    if (slot == index)
    {
      mouseReorderSlot = slot;
      return;
    }

    lists.reorder(mouseItem, slot > index);
    if (enabledModItems.modItems.indexOf(mouseItem) == index) mouseReorderSlot = slot;
    else
      FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/scroll-menu'), {volume: 0.4});
  }

  function pressMouseButton(target:ModMenuSelection):Void
  {
    switch (target)
    {
      case OpenModsFolder:
        FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/scroll-menu'), {volume: 0.4});
        openFolderAnimator.playAnimation('accept');
        openFolderAnimator.onFinish = () ->
        {
          openModsFolder();
          openFolderAnimator.playAnimation('deselect');
        };
      case GameBanana:
        openGameBanana();
      case AutoInstalls:
        openAutoInstalls();
      case Done:
        FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/scroll-menu'), {volume: 0.4});
        playElectrocutionSequence();
      case BackToMenu:
        FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/cancel-menu'), {volume: 0.4});
        pressBackButton();
      default:
    }
  }

  function handleMouse(elapsed:Float):Bool
  {
    if (!FlxG.mouse.visible && !FlxG.mouse.justMoved && !FlxG.mouse.justPressed && FlxG.mouse.wheel == 0) return mouseActive;
    if (FlxG.mouse.justMoved || FlxG.mouse.justPressed || FlxG.mouse.justPressedRight || FlxG.mouse.wheel != 0) mouseActive = true;
    if (!mouseActive) return false;

    if (lists.hasTransitions || uiState.is(Exiting) || backPressStage > 0)
    {
      resetMouse();
      Cursor.cursorMode = Default;
      return true;
    }

    final hoverDisabled:Null<ModMenuItem> = mouseItemIn(disabledModItems, leftRectangle);
    final hoverEnabled:Null<ModMenuItem> = hoverDisabled == null ? mouseItemIn(enabledModItems, rightRectangle) : null;
    final hoverButton:Null<ModMenuSelection> = hoverDisabled == null && hoverEnabled == null ? mouseButtonAt() : null;

    if (FlxG.mouse.wheel != 0)
    {
      if (mouseOver(leftRectangle)) disabledModItems.scrollBy(FlxG.mouse.wheel * 60);
      else if (mouseOver(rightRectangle)) enabledModItems.scrollBy(FlxG.mouse.wheel * 60);
    }

    if (FlxG.mouse.justPressed)
    {
      resetMouse();
      if (hoverDisabled != null)
      {
        mouseList = disabledModItems;
        mouseItem = hoverDisabled;
      }
      else if (hoverEnabled != null)
      {
        mouseList = enabledModItems;
        mouseItem = hoverEnabled;
      }
      else if (mouseOver(leftRectangle))
        mouseList = disabledModItems;
      else if (mouseOver(rightRectangle))
        mouseList = enabledModItems;
      else
        mouseButton = hoverButton;

      if (mouseButton == BackToMenu) playBackButtonAnimation('press', true);
      mouseStartY = FlxG.mouse.viewY;
      mouseLastY = mouseStartY;
    }
    else if (FlxG.mouse.pressed && mouseList != null)
    {
      final y:Float = FlxG.mouse.viewY;
      if (mouseReordering)
      {
        handleMouseReorder();
      }
      else if (!mouseScrolling && Math.abs(y - mouseStartY) >= mouseDragThreshold)
      {
        if (mouseList == enabledModItems && mouseItem != null && !mouseItem.locked && !enabledModItems.isPinnedItem(mouseItem))
        {
          mouseReordering = true;
          mouseReorderSlot = enabledModItems.modItems.indexOf(mouseItem);
          enabledModItems.selectModItem(mouseItem, false);
          FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/scroll-menu'), {volume: 0.4});
        }
        else
          mouseScrolling = true;
      }
      if (mouseScrolling) mouseList.scrollBy(y - mouseLastY);
      mouseLastY = y;
    }
    else if (FlxG.mouse.justReleased)
    {
      if (mouseItem != null && !mouseScrolling && !mouseReordering && !mouseItem.locked && mouseOver(mouseItem))
      {
        FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/scroll-menu'), {volume: 0.4});
        enabledModItems.repositionItems();
        disabledModItems.repositionItems();
        if (mouseList == disabledModItems) lists.enable(mouseItem, false);
        else
          lists.disable(mouseItem, false);
        selection = mouseList == disabledModItems ? DisabledModList : EnabledModList;
      }
      else if (mouseButton != null)
      {
        if (mouseButtonAt() == mouseButton) pressMouseButton(mouseButton);
        else if (mouseButton == BackToMenu) playBackButtonAnimation('idle', true);
      }
      resetMouse();
    }
    else if (!FlxG.mouse.pressed && mouseList == null && mouseButton == null)
    {
      if (FlxG.mouse.justMoved)
      {
        if (hoverDisabled != null) mouseSelect(DisabledModList, hoverDisabled);
        else if (hoverEnabled != null) mouseSelect(EnabledModList, hoverEnabled);
        else if (hoverButton != null) mouseSelect(hoverButton);
      }
    }

    if (FlxG.mouse.justPressedRight && (hoverDisabled != null || hoverEnabled != null))
    {
      mouseSelect(hoverDisabled != null ? DisabledModList : EnabledModList, hoverDisabled ?? hoverEnabled);
      toggleSelectedTrust();
    }

    Cursor.cursorMode = mouseReordering ? Grabbing : (mouseScrolling ? Scroll : ((hoverDisabled != null || hoverEnabled != null || hoverButton != null) ? Pointer : Default));
    return true;
  }
  #end

  var acceptDelay:Float = 0;
  var oldSelection:ModMenuSelection = DisabledModList;
  var playingElectrocution:Bool = false;

  /**
   * Starts the electrocution sequence.
   */
  function playElectrocutionSequence():Void
  {
    var bgColor:FlxColor = menuBG.color;

    scene.playElectrocutionSequence(() ->
    {
      buttonDone.visible = false;
      buttonOpenFolder.visible = false;
    }, () ->
      {
        FlxTween.color(menuBG, 1, 0xFF232327, bgColor);

        buttonDone.visible = true;
        buttonOpenFolder.visible = true;
      });

    doneButtonAnimator.playAnimation('accept');
    uiState.transition(UIState.Exiting);
  }

  // NAVIGATION //

  /**
   * Where each direction leads from each part of the menu, in the order they should be tried.
   * The first one that can be selected gets prioritized.
   * Up and down move through any of the lists first, so for the lists this is only used once you run off the end of one
   * Going down from the bottom row wraps around to the back button, and going up from it wraps around to the bottom row.
   * @param from Which selection we're moving from.
   * @param direction The direction we want to move to.
   * @return Array<ModMenuSelection> An array containing the list of selections possible
   */
  function getNavTargets(from:ModMenuSelection, direction:FlxDirection):Array<ModMenuSelection>
  {
    return switch ([from, direction])
    {
      case [DisabledModList, FlxDirection.UP]:
        [BackToMenu];
      case [DisabledModList, FlxDirection.DOWN]:
        [OpenModsFolder];
      case [DisabledModList, FlxDirection.LEFT]:
        [Done];
      case [DisabledModList, FlxDirection.RIGHT]:
        [EnabledModList];

      case [EnabledModList, FlxDirection.UP]:
        [BackToMenu];
      case [EnabledModList, FlxDirection.DOWN]:
        [Done];
      case [EnabledModList, FlxDirection.LEFT]:
        [DisabledModList, OpenModsFolder];
      case [EnabledModList, FlxDirection.RIGHT]:
        [OpenModsFolder];

      case [OpenModsFolder, FlxDirection.UP]:
        [DisabledModList, EnabledModList, BackToMenu];
      case [OpenModsFolder, FlxDirection.DOWN]:
        [BackToMenu];
      case [OpenModsFolder, FlxDirection.LEFT]:
        [EnabledModList, DisabledModList];
      case [OpenModsFolder, FlxDirection.RIGHT]:
        [GameBanana, Done];

      case [GameBanana, FlxDirection.UP]:
        [EnabledModList, DisabledModList, BackToMenu];
      case [GameBanana, FlxDirection.DOWN]:
        [AutoInstalls, BackToMenu];
      case [GameBanana, FlxDirection.LEFT]:
        [OpenModsFolder];
      case [GameBanana, FlxDirection.RIGHT]:
        [Done];

      case [AutoInstalls, FlxDirection.UP]:
        [GameBanana, BackToMenu];
      case [AutoInstalls, FlxDirection.DOWN]:
        [Done];
      case [AutoInstalls, FlxDirection.LEFT]:
        [EnabledModList, BackToMenu];
      case [AutoInstalls, FlxDirection.RIGHT]:
        [Done];

      case [Done, FlxDirection.UP]:
        [EnabledModList, DisabledModList, BackToMenu];
      case [Done, FlxDirection.DOWN]:
        [BackToMenu];
      case [Done, FlxDirection.LEFT]:
        [GameBanana, OpenModsFolder];
      case [Done, FlxDirection.RIGHT]:
        [DisabledModList, EnabledModList];

      // The back button remembers which column you came from, so its jiffy
      case [BackToMenu, FlxDirection.DOWN]:
        lastColumnLeft ? [DisabledModList, EnabledModList] : [EnabledModList, DisabledModList];
      case [BackToMenu, FlxDirection.RIGHT]:
        [AutoInstalls, GameBanana];
      case [BackToMenu, FlxDirection.UP]:
        lastColumnLeft ? [OpenModsFolder, Done] : [Done, OpenModsFolder];
      default:
        [];
    }
  }

  /**
   * Whether the selection can be selected right now.
   * gable? Who's gable? *pukes
   * @param target the selection to check.
   */
  function isNavigable(target:ModMenuSelection):Bool
  {
    return switch (target)
    {
      case DisabledModList:
        disabledModItems.modItems.length > 0;
      case EnabledModList:
        enabledModItems.modItems.length > 0;
      case GameBanana:
        buttonGameBanana != null;
      case AutoInstalls:
        #if FEATURE_AUTO_INSTALL buttonAuto != null #else false #end;
      default:
        true;
    }
  }

  /**
   * Checks if the UI key for the passed direction was just pressed.
   * @param direction The direction to check
   */
  function isDirectionPressed(direction:FlxDirection):Bool
  {
    return switch (direction)
    {
      case FlxDirection.UP:
        controls.UI_UP_P;
      case FlxDirection.DOWN:
        controls.UI_DOWN_P;
      case FlxDirection.LEFT:
        controls.UI_LEFT_P;
      case FlxDirection.RIGHT:
        controls.UI_RIGHT_P;
    }
  }

  /**
   * Checks if the UI key for the passed direction is being held.
   * @param direction The direction to check
   */
  function isDirectionHeld(direction:FlxDirection):Bool
  {
    return switch (direction)
    {
      case FlxDirection.UP:
        controls.UI_UP;
      case FlxDirection.DOWN:
        controls.UI_DOWN;
      case FlxDirection.LEFT:
        controls.UI_LEFT;
      case FlxDirection.RIGHT:
        controls.UI_RIGHT;
    }
  }

  /**
   * The direction the highlight slides in from. -1 up, 1 down, -2 left, 2 right.
   * @param direction The direction to go towards.
   */
  function getSlideDirection(direction:FlxDirection):Int
  {
    return switch (direction)
    {
      case FlxDirection.UP:
        -1;
      case FlxDirection.DOWN:
        1;
      case FlxDirection.LEFT:
        -2;
      case FlxDirection.RIGHT:
        2;
    }
  }

  /**
   * Reads the direction keys.
   * @param elapsed Elapsed
   */
  function handleNavigation(elapsed:Float):Void
  {
    for (direction in NAV_DIRECTIONS)
    {
      if (isDirectionPressed(direction))
      {
        heldDirection = direction;
        navigate(direction, false);

        navDelayTimer = NAV_DELAY;
        return;
      }
    }

    if (heldDirection == null) return;

    // Checks that the key is still down, instead of waiting for a release event,
    // so letting go while the menu wasn't listening can't leave it repeating forever.
    if (!isDirectionHeld(heldDirection))
    {
      heldDirection = null;

      // Another direction may still be held.
      for (direction in NAV_DIRECTIONS)
      {
        if (isDirectionHeld(direction))
        {
          heldDirection = direction;
          navDelayTimer = NAV_DELAY;
          return;
        }
      }

      return;
    }

    navDelayTimer -= elapsed * navSpeed;

    if (navSpeed < NAV_ACCELERATION_LIMIT) navSpeed += elapsed;

    if (navDelayTimer <= 0)
    {
      navigate(heldDirection, true);

      navDelayTimer = NAV_DELAY;
    }
  }

  /**
   * Moves the selection one step in a direction.
   *
   * @param direction Which way to go.
   * @param isRepeat `true` if the key is being held, keep scrolling inside a list but stop at the end.
   */
  function navigate(direction:FlxDirection, isRepeat:Bool):Void
  {
    var list:Null<ModMenuItemList> = switch (selection)
    {
      case DisabledModList:
        disabledModItems;
      case EnabledModList:
        enabledModItems;
      default:
        null;
    };

    var movingUp:Bool = direction == FlxDirection.UP;

    if (list != null && (movingUp || direction == FlxDirection.DOWN))
    {
      // Holding control moves the mod itself instead of the selection.
      if (selection == EnabledModList && FlxG.keys.pressed.CONTROL)
      {
        if (!isRepeat) lists.reorder(enabledModItems.selectedModItem, movingUp);
        return;
      }

      if (movingUp ? list.moveSelectionBy(1, false) : list.moveSelectionBy(-1, false)) return;

      if (isRepeat) return;
    }

    for (target in getNavTargets(selection, direction))
    {
      if (!isNavigable(target)) continue;

      lastSelectDir = direction;
      selection = target;
      return;
    }
  }

  function handleKeyboard(elapsed:Float):Void
  {
    if (controls.BACK_P)
    {
      FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/cancel-menu'), {
        volume: 0.4
      });
      pressBackButton();
      return;
    }

    oldSelection = selection;

    handleNavigation(elapsed);

    if (controls.ACCEPT_P && acceptDelay <= 0)
    {
      heldDirection = null;

      FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/scroll-menu'), {
        volume: 0.4
      });
      enabledModItems.repositionItems();
      disabledModItems.repositionItems();

      switch (selection)
      {
        case DisabledModList:
          lists.enable(disabledModItems.selectedModItem);
        case EnabledModList:
          lists.disable(enabledModItems.selectedModItem);
        case OpenModsFolder:
          openFolderAnimator.playAnimation('accept');
          openFolderAnimator.onFinish = openModsFolder;
        case GameBanana:
          openGameBanana();
        case AutoInstalls:
          openAutoInstalls();
        case Done:
          playElectrocutionSequence();
        case BackToMenu:
          pressBackButton();
      }

      oldSelection = selection;

      acceptDelay = 0.02;
    }

    if (FlxG.keys.justPressed.T) toggleSelectedTrust();
    if (FlxG.keys.justPressed.G) openGameBanana();
    if (FlxG.keys.justPressed.I) openAutoInstalls();

    if (acceptDelay > 0) acceptDelay -= elapsed;
    if (oldSelection != selection) handleSelection();
  }

  function toggleSelectedTrust():Void
  {
    toggleTrust(switch (selection)
    {
      case DisabledModList: disabledModItems.selectedModItem;
      case EnabledModList: enabledModItems.selectedModItem;
      default: null;
    });
  }

  function isTrustBlocked(item:Null<ModMenuItem>):Bool
  {
    final modId:Null<String> = item?.getModId();
    return modId != null && funkin.modding.security.ModSecurity.getTrust(modId) == BLOCKED;
  }

  function toggleTrust(item:Null<ModMenuItem>):Void
  {
    if (item == null) return;
    final modId:Null<String> = item.getModId();
    if (modId == null || funkin.modding.security.ModSecurity.getTrust(modId) != BLOCKED) return;
    final trusted:Bool = !funkin.modding.security.ModSecurity.isUserTrusted(modId);
    funkin.modding.security.ModSecurity.setUserTrusted(modId, trusted);
    item.refreshSecurity();
    funkin.util.logging.AntiCrash.notify(trusted ? 'You allowed $modId to run. Only do this if you trust whoever made it.' : '$modId is blocked again.');
  }

  // UI STATE //

  /**
   * Checks if we can drop files in this menu currently.
   * @return Bool Whether files dropped onto the window should be listened to.
   */
  function canDropFiles():Bool
  {
    return uiState.is(Idle) || uiState.is(Interacting);
  }

  /**
   * Keeps the UI state in step with the items transitioning between the lists.
   */
  function syncInteractionState():Void
  {
    if (uiState.is(Idle) && lists.hasTransitions)
    {
      uiState.transition(UIState.Interacting);
    }
    else if (uiState.is(Interacting) && !lists.hasTransitions)
    {
      uiState.transition(UIState.Idle);
    }
  }

  /**
   * Calls when the ui state changes.
   * @param previous The previous state we were in.
   * @param current The current state we have now.
   */
  function onUIStateChange(result:StateTransitionResult):Void
  {
    heldDirection = null;
  }

  #if FEATURE_TOUCH_CONTROLS
  final touchScrollThreshold:Float = 10;
  var touchList:ModMenuItemList = null;
  var touchItem:ModMenuItem = null;
  var touchStartY:Float = 0;
  var touchLastY:Float = 0;
  var touchScrolling:Bool = false;
  final touchReorderHoldTime:Float = 0.1;
  final touchMenuHoldTime:Float = 0.6;
  final touchFlingFriction:Float = 0.04;
  var touchHoldTimer:Float = 0;
  var touchMenuTimer:Float = 0;
  var touchReordering:Bool = false;
  var touchReorderMoved:Bool = false;
  var touchReorderSlot:Int = -1;
  var touchVelocity:Float = 0;
  var flingList:Null<ModMenuItemList> = null;
  var flingVelocity:Float = 0;

  function updateFling(elapsed:Float):Void
  {
    if (flingList == null) return;
    if (TouchUtil.justPressed || Math.abs(flingVelocity) < 30)
    {
      flingList = null;
      flingVelocity = 0;
      return;
    }
    flingList.scrollBy(flingVelocity * elapsed);
    flingVelocity *= Math.pow(touchFlingFriction, elapsed);
  }

  function handleTouchReorder():Void
  {
    final itemCount:Int = enabledModItems.modItems.length;
    final touchPos = TouchUtil.touch.getWorldPosition(rightRectangle.cameras[0]);
    final localY:Float = touchPos.y - enabledModItems.y - enabledModItems.scrollOffset - ModMenuItemList.ITEM_Y_OFFSET + 8;
    touchPos.put();

    var slot:Int = itemCount - 1 - Math.floor(localY / 112);
    if (slot < 0) slot = 0;
    if (slot > itemCount - 1) slot = itemCount - 1;

    if (slot == touchReorderSlot) return;

    final index:Int = enabledModItems.modItems.indexOf(touchItem);

    if (slot == index)
    {
      touchReorderSlot = slot;
      return;
    }

    lists.reorder(touchItem, slot > index);
    touchReorderMoved = true;
    funkin.util.mobile.DeviceSupport.haptic(funkin.util.mobile.DeviceSupport.UIHaptic.TICK);

    if (enabledModItems.modItems.indexOf(touchItem) == index) touchReorderSlot = slot;
    else
    {
      FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/scroll-menu'), {
        volume: 0.4
      });
    }
  }

  function getTouchedItem(itemList:ModMenuItemList, box:FunkinSprite):Null<ModMenuItem>
  {
    // Items scrolled outside of the box are clipped, so they can't be tapped.
    final touchPos = TouchUtil.touch.getWorldPosition(box.cameras[0]);
    final inView:Bool = touchPos.y >= box.y + 60 && touchPos.y <= box.y + box.height - 15;
    touchPos.put();

    if (!inView) return null;

    for (item in itemList.modItems)
    {
      if (TouchUtil.overlapsComplex(item)) return item;
    }

    return null;
  }

  function resetTouch():Void
  {
    if (touchReordering) enabledModItems.deselect();

    touchReordering = false;
    touchReorderMoved = false;
    touchReorderSlot = -1;
    touchHoldTimer = 0;
    touchMenuTimer = 0;
    touchVelocity = 0;
    touchList = null;
    touchItem = null;
    touchScrolling = false;
  }

  function handleTouch(elapsed:Float):Void
  {
    updateFling(elapsed);

    if (lists.hasTransitions || uiState.is(Exiting) || backPressStage > 0 || TouchUtil.touch == null)
    {
      resetTouch();
      return;
    }

    if (TouchUtil.justPressed)
    {
      resetTouch();

      if (TouchUtil.overlapsComplex(leftRectangle))
      {
        touchList = disabledModItems;
        touchItem = getTouchedItem(disabledModItems, leftRectangle);
      }
      else if (TouchUtil.overlapsComplex(rightRectangle))
      {
        touchList = enabledModItems;
        touchItem = getTouchedItem(enabledModItems, rightRectangle);
      }

      touchStartY = TouchUtil.touch.viewY;
      touchLastY = touchStartY;
    }
    else if (touchReordering && TouchUtil.pressed)
    {
      handleTouchReorder();
    }
    else if (touchList != null && TouchUtil.pressed)
    {
      final touchY:Float = TouchUtil.touch.viewY;

      if (!touchScrolling && touchList == enabledModItems && touchItem != null && !touchItem.locked && !enabledModItems.isPinnedItem(touchItem))
      {
        touchHoldTimer += elapsed;

        if (touchHoldTimer >= touchReorderHoldTime)
        {
          FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/scroll-menu'), {
            volume: 0.4
          });

          touchReordering = true;
          touchReorderSlot = enabledModItems.modItems.indexOf(touchItem);
          enabledModItems.selectModItem(touchItem, false);
          funkin.util.mobile.DeviceSupport.haptic(funkin.util.mobile.DeviceSupport.UIHaptic.DRAG);

          return;
        }
      }

      if (!touchScrolling && Math.abs(touchY - touchStartY) >= touchScrollThreshold)
      {
        touchScrolling = true;
        touchLastY = touchY;
      }

      if (touchScrolling)
      {
        touchList.scrollBy(touchY - touchLastY);
        if (elapsed > 0) touchVelocity = touchVelocity * 0.6 + ((touchY - touchLastY) / elapsed) * 0.4;
      }

      if (!touchScrolling && touchItem != null && !touchReorderMoved && Math.abs(touchY - touchStartY) < touchScrollThreshold)
      {
        touchMenuTimer += elapsed;
        if (touchMenuTimer >= touchMenuHoldTime)
        {
          final item:ModMenuItem = touchItem;
          final fromEnabled:Bool = touchList == enabledModItems;
          resetTouch();
          openModActions(item, fromEnabled);
          return;
        }
      }

      touchLastY = touchY;
    }
    else if (touchList != null)
    {
      if (!touchScrolling && !touchReordering && touchItem != null && !touchItem.locked && TouchUtil.justReleased && TouchUtil.overlapsComplex(touchItem))
      {
        FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/scroll-menu'), {
          volume: 0.4
        });

        funkin.util.mobile.DeviceSupport.haptic(funkin.util.mobile.DeviceSupport.UIHaptic.TAP);
        if (touchList == disabledModItems)
        {
          lists.enable(touchItem, false);
        }
        else
        {
          lists.disable(touchItem, false);
        }

        selection = (touchList == disabledModItems) ? DisabledModList : EnabledModList;
      }

      if (touchScrolling && Math.abs(touchVelocity) > 120)
      {
        flingList = touchList;
        flingVelocity = touchVelocity;
      }

      resetTouch();
    }

    if (TouchUtil.overlapsComplex(hitboxOpenFolder) && selection != OpenModsFolder)
    {
      selection = OpenModsFolder;
    }
    else if (TouchUtil.overlapsComplex(buttonDone) && selection != Done)
    {
      selection = Done;
    }
    else if (TouchUtil.overlapsComplex(buttonBackToMenu) && selection != BackToMenu)
    {
      selection = BackToMenu;
    }

    if (TouchUtil.pressAction(hitboxOpenFolder))
    {
      FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/scroll-menu'), {
        volume: 0.4
      });

      openFolderAnimator.playAnimation('accept');
      openFolderAnimator.onFinish = () ->
      {
        openModsFolder();
        openFolderAnimator.playAnimation('deselect');
      };
    }

    if (buttonGameBanana != null && buttonGameBanana.visible && TouchUtil.pressAction(buttonGameBanana))
    {
      openGameBanana();
    }

    #if FEATURE_AUTO_INSTALL
    if (buttonAuto != null && TouchUtil.pressAction(buttonAuto)) openAutoInstall();
    #end

    if (TouchUtil.pressAction(buttonDone))
    {
      FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/scroll-menu'), {
        volume: 0.4
      });

      playElectrocutionSequence();
    }

    if (TouchUtil.overlapsComplex(buttonBackToMenu) && TouchUtil.justPressed)
    {
      playBackButtonAnimation('press', true);
    }

    if (buttonBackToMenu.animation.name == 'press' && !TouchUtil.pressed)
    {
      if (TouchUtil.justReleased && TouchUtil.overlapsComplex(buttonBackToMenu))
      {
        uiState.transition(UIState.Exiting);

        backPressStage = 2;

        playBackButtonAnimation('confirm', true);
      }
      else
      {
        playBackButtonAnimation('idle', true);
      }
    }
  }
  #end

  var lastModIndex:Int = 0;

  function handleSelection():Void
  {
    FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/scroll-menu'), {
      volume: 0.4
    });

    switch (selection)
    {
      case DisabledModList | OpenModsFolder:
        lastColumnLeft = true;
      case EnabledModList | Done:
        lastColumnLeft = false;
      default:
        // nothing.
    }

    switch (selection)
    {
      case DisabledModList:
        lastModIndex = enabledModItems.selectedItemIndex;
      case EnabledModList:
        lastModIndex = disabledModItems.selectedItemIndex;
      default:
        // nothing.
    }

    if (selection != BackToMenu) playBackButtonAnimation('idle');
    disabledModItems.deselect();
    enabledModItems.deselect();

    if (openFolderAnimator.curAnim == 'select' && selection != OpenModsFolder) openFolderAnimator.playAnimation('deselect');
    if (selection != GameBanana) setGameBananaSelected(false);
    #if FEATURE_AUTO_INSTALL
    if (buttonAuto != null) buttonAuto.focused = selection == AutoInstalls;
    #end
    if (doneButtonAnimator.curAnim == 'select' && selection != Done) doneButtonAnimator.playAnimation('deselect');

    if (disabledModItems.modItems.length == 0 && selection == DisabledModList) selection = EnabledModList;

    switch (selection)
    {
      case DisabledModList:
        switch (oldSelection)
        {
          case OpenModsFolder | Done:
            disabledModItems.selectLastItem(lastSelectDir);
          case EnabledModList:
            var offset = (disabledModItems.length - 1) - (enabledModItems.length - 1);

            if (disabledModItems.modItems.indexOf(disabledModItems.modItems[lastModIndex + offset]) == -1)
            {
              disabledModItems.selectLastItem(lastSelectDir);
            }
            else
            {
              disabledModItems.selectItem(lastModIndex + offset, lastSelectDir);
            }
          default:
            disabledModItems.selectFirstItem(lastSelectDir);
        }
      case EnabledModList:
        switch (oldSelection)
        {
          case OpenModsFolder | Done:
            enabledModItems.selectLastItem(lastSelectDir);
          case DisabledModList:
            var offset:Int = (enabledModItems.length - 1) - (disabledModItems.length - 1);
            if (enabledModItems.modItems.indexOf(enabledModItems.modItems[lastModIndex + offset]) == -1)
            {
              enabledModItems.selectLastItem(lastSelectDir);
            }
            else
            {
              enabledModItems.selectItem(lastModIndex + offset, lastSelectDir);
            }
          default:
            enabledModItems.selectFirstItem(lastSelectDir);
        }
      case OpenModsFolder:
        openFolderAnimator.playAnimation('select');
      case GameBanana:
        setGameBananaSelected(true);
      case AutoInstalls:
      case Done:
        doneButtonAnimator.playAnimation('select');
      case BackToMenu:
        playBackButtonAnimation('hover');
    }

    lastSelectDir = null;
  }

  // MOD LIST BUILDING //

  function animateNewItemsIn(list:ModMenuItemList, newItems:Array<ModMenuItem>):Void
  {
    list.animateItemsToLayout(0.28, FlxEase.linear);

    for (item in newItems)
    {
      fadeItemIn(item);
    }
  }

  var fadingItems:Array<
    {item:ModMenuItem, elapsed:Float, duration:Float}> = [];

  function fadeItemIn(item:ModMenuItem, duration:Float = 0.5):Void
  {
    item.localAlpha = 0;
    fadingItems.push({
      item: item,
      elapsed: 0,
      duration: duration
    });
  }

  function refreshModList(doFade:Bool = true):Array<ModMenuItem>
  {
    var oldSelectedId:Null<String> = null;
    if (selection == DisabledModList && disabledModItems.selectedModItem != null)
    {
      oldSelectedId = disabledModItems.selectedModItem.getModId();
    }
    else if (selection == EnabledModList && enabledModItems.selectedModItem != null)
    {
      oldSelectedId = enabledModItems.selectedModItem.getModId();
    }

    disabledModItems.title = 'DISABLED';
    disabledModItems.x = leftRectangle.x;
    disabledModItems.y = leftRectangle.y;

    enabledModItems.title = 'ENABLED';
    enabledModItems.x = rightRectangle.x;
    enabledModItems.y = rightRectangle.y;

    var synced = lists.syncWithDisk();
    var newDisabledItems:Array<ModMenuItem> = synced.newDisabled;
    var newEnabledItems:Array<ModMenuItem> = synced.newEnabled;

    var usingTouch:Bool = false;

    #if FEATURE_TOUCH_CONTROLS
    if (!ControlsHandler.usingExternalInputDevice)
    {
      usingTouch = true;
    }
    #end

    if (!usingTouch)
    {
      // reselect items if possible, otherwise select first item in the list
      if (oldSelectedId != null)
      {
        if (selection == DisabledModList)
        {
          var itemToSelect = disabledModItems.modItems.find((item) -> item.getModId() == oldSelectedId);
          if (itemToSelect != null)
          {
            disabledModItems.selectModItem(itemToSelect);
          }
          else
          {
            disabledModItems.selectFirstItem();
          }
        }
        else if (selection == EnabledModList)
        {
          var itemToSelect = enabledModItems.modItems.find((item) -> item.getModId() == oldSelectedId);
          if (itemToSelect != null)
          {
            enabledModItems.selectModItem(itemToSelect);
          }
          else
          {
            enabledModItems.selectFirstItem();
          }
        }
      }
      else
      {
        if (selection == DisabledModList)
        {
          disabledModItems.selectFirstItem();
        }
        else if (selection == EnabledModList)
        {
          enabledModItems.selectFirstItem();
        }
      }
    }

    if (newDisabledItems.length > 0 && doFade)
    {
      animateNewItemsIn(disabledModItems, newDisabledItems);
    }
    else
    {
      disabledModItems.repositionItems();
    }

    if (newEnabledItems.length > 0 && doFade)
    {
      animateNewItemsIn(enabledModItems, newEnabledItems);
    }
    else
    {
      enabledModItems.repositionItems();
    }

    if (!doFade)
    {
      for (item in newDisabledItems) item.localAlpha = 1;
      for (item in newEnabledItems) item.localAlpha = 1;
    }

    return newDisabledItems;
  }

  function applyModlist():Void
  {
    warnIfRestartNeeded();
    lists.applyToPolymod();

    buttonDone.visible = false;
    buttonOpenFolder.visible = false;

    var blackScreen:FunkinSprite = new FunkinSprite().makeSolidColor(FlxG.width, FlxG.height, FlxColor.BLACK);
    blackScreen.scrollFactor.set(0, 0);
    blackScreen.camera = camHUD;
    blackScreen.zIndex = 1000;
    add(blackScreen);
    refresh();

    FlxTransitionableState.skipNextTransIn = true;

    // Directly switch to HotReloadState; we don't need Transition since HotReloadState handles asset loading.
    Transition.switchState(() -> new HotReloadState({incremental: true}), {
      transition: None,
      shouldPurgeCache: false
    });
  }

  function warnIfRestartNeeded():Void
  {
    final before:Array<String> = [for (mod in PolymodHandler.getEnabledMods()) mod.id];
    final after:Array<String> = lists.getEnabledModIds();
    final plan:polymod.mods.ModResolver.ModPlan = {
      enabled: after,
      added: [for (id in after) if (!before.contains(id)) id],
      removed: [for (id in before) if (!after.contains(id)) id],
      problems: [],
      ok: true
    };

    final result = polymod.mods.ModLiveSwitch.check(plan, PolymodHandler.getAllModsIncludingIncompatible());
    if (result.live) return;

    funkin.util.logging.AntiCrash.notifyLater('Restart the game to finish turning these mods on or off:\n' + result.reasons.join('\n'));
  }

  // HELPERS //

  function distanceToPoint(point1:FlxPoint, point2:FlxPoint):Float
  {
    var dx = point1.x - point2.x;
    var dy = point1.y - point2.y;
    return Math.sqrt(dx * dx + dy * dy);
  }

  function setGameBananaSelected(value:Bool):Void
  {
    final button:Null<FlxSprite> = buttonGameBanana;
    if (button == null || gameBananaSelected == value) return;
    gameBananaSelected = value;
    final graphic:String = value ? 'button-highlighted' : 'button';
    button.loadGraphic(funkin.assets.Paths.file('ui/gamebanana/$graphic', 'png').toFlxGraphicAsset());
    final scale:Float = value ? 0.82 : 0.75;
    final centerX:Float = button.x + button.width / 2;
    final centerY:Float = button.y + button.height / 2;
    button.scale.set(scale, scale);
    button.updateHitbox();
    button.x = centerX - button.width / 2;
    button.y = centerY - button.height / 2;
  }

  function openAutoInstalls():Void
  {
    #if FEATURE_AUTO_INSTALL
    openAutoInstall();
    #end
  }

  function openGameBanana():Void
  {
    #if (FEATURE_ONE_CLICK_INSTALL && sys)
    if (!uiState.canInteract() || installer.isInstalling()) return;
    FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/confirm-menu'), {volume: 0.6});
    Transition.switchState(() -> new funkin.ui.gamebanana.GameBananaState(), {
      assetQuery: funkin.ui.gamebanana.GameBananaState.queryAssets,
      transition: None
    });
    #end
  }

  function openModActions(item:Null<ModMenuItem>, fromEnabled:Bool):Void
  {
    if (item == null || actionSheet == null) return;
    funkin.util.mobile.DeviceSupport.haptic(funkin.util.mobile.DeviceSupport.UIHaptic.LONG_PRESS);
    final actions:Array<ModMenuActionSheet.ModMenuSheetOption> = [];
    actions.push({
      label: fromEnabled ? 'Disable' : 'Enable',
      disabled: item.locked,
      action: () ->
      {
        if (fromEnabled) lists.disable(item, false);
        else
          lists.enable(item, false);
        selection = fromEnabled ? EnabledModList : DisabledModList;
      }
    });
    if (isTrustBlocked(item))
    {
      final trusted:Bool = funkin.modding.security.ModSecurity.isUserTrusted(item.getModId());
      actions.push({
        label: trusted ? 'Block scripts again' : 'Allow scripts',
        detail: trusted ? null : 'Only for mods you trust',
        destructive: !trusted,
        action: () -> toggleTrust(item)
      });
    }
    actions.push({label: 'Details', action: () -> showModDetails(item)});
    #if sys
    final path:Null<String> = item.mod?.modPath;
    if (path != null && sys.FileSystem.exists(path))
    {
      if (polymod.mods.ModLayout.isNested(path)) actions.push({
        label: 'Fix folder layout',
        detail: 'The files are inside an extra folder',
        action: () ->
        {
          polymod.mods.ModLayout.repair(path);
          refreshModList();
        }
      });
      actions.push({
        label: 'Delete',
        destructive: true,
        disabled: item.locked,
        action: () -> confirmDeleteMod(item, path)
      });
    }
    #end
    actionSheet.open(item.getModTitle() ?? item.getModId(), actions);
  }

  function showModDetails(item:ModMenuItem):Void
  {
    final lines:Array<String> = ['ID: ${item.getModId()}'];
    final version:Dynamic = item.getModVersion();
    if (version != null) lines.push('Version: ${Std.string(version)}');
    if (item.mod != null)
    {
      final authors:String = polymod.mods.ModSearch.authorsOf(item.mod);
      if (authors.length > 0) lines.push('By: $authors');
    }
    #if sys
    final path:Null<String> = item.mod?.modPath;
    if (path != null && sys.FileSystem.exists(path))
    {
      final assets = polymod.mods.ModAssets.scan(path, openfl.utils.TextureFit.limit());
      lines.push('Size: ${formatSize(assets.diskBytes)}');
      lines.push('Images: ${assets.images}, texture memory: ${formatSize(assets.textureBytes)}');
      if (assets.largest != null) lines.push('Largest image: ${assets.largest.width}x${assets.largest.height}');
      if (assets.oversized.length > 0) lines.push('${assets.oversized.length} image(s) will be scaled down to fit this device');
      final budget:Float = openfl.utils.TextureFit.memoryBudget;
      if (budget > 0 && assets.textureBytes > budget) lines.push('Heavy mod: its images need more memory than this device gives to textures');
      final issues:Array<String> = [
        for (issue in polymod.mods.ModLayout.check(path, false))
          if (!issue.match(polymod.mods.ModLayout.ModLayoutIssue.MissingIcon(_))) polymod.mods.ModLayout.describe(issue)
      ];
      if (issues.length > 0) lines.push('Problems:\n- ' + issues.join('\n- '));
    }
    #end
    final description:Null<String> = item.getModDescription();
    if (description != null && description.length > 0) lines.push('\n$description');
    actionSheet?.open(item.getModTitle() ?? item.getModId(), [], lines.join('\n'), 'Close');
  }

  static function formatSize(bytes:Float):String
  {
    if (bytes >= 1024 * 1024 * 1024) return '${Math.round(bytes / (1024 * 1024 * 1024) * 10) / 10} GB';
    if (bytes >= 1024 * 1024) return '${Math.round(bytes / (1024 * 1024) * 10) / 10} MB';
    if (bytes >= 1024) return '${Math.round(bytes / 1024)} KB';
    return '${Math.round(bytes)} B';
  }

  #if sys
  function confirmDeleteMod(item:ModMenuItem, path:String):Void
  {
    final title:String = item.getModTitle() ?? item.getModId();
    actionSheet?.open('Delete Mod', [
      {
        label: 'Delete "$title"',
        destructive: true,
        action: () ->
        {
          try
          {
            polymod.mods.ModLayout.removeTree(path);
            funkin.util.mobile.DeviceSupport.toast('$title deleted');
            funkin.util.mobile.DeviceSupport.haptic(funkin.util.mobile.DeviceSupport.UIHaptic.CONFIRM);
          }
          catch (e:Dynamic)
          {
            funkin.util.logging.AntiCrash.notify('Could not delete $title: $e');
          }
          refreshModList();
        }
      }
    ], 'Its files will be removed from the device. This can not be undone.');
  }
  #end

  #if ios
  function importFromFiles():Void
  {
    ios.app.Documents.pick(['zip', 'rar', '7z'], true, null, result ->
    {
      if (result.error.length > 0) funkin.util.mobile.DeviceSupport.toast(result.error, true);
      for (file in result.files) installer.installFile(file.path);
    });
  }

  function importInbox():Void
  {
    for (path in ios.app.Documents.inbox())
    {
      final extension:String = haxe.io.Path.extension(path).toLowerCase();
      if (extension != 'zip' && extension != 'rar' && extension != '7z') continue;
      final target:String = haxe.io.Path.join([ios.app.Paths.temporary, haxe.io.Path.withoutDirectory(path)]);
      try
      {
        if (sys.FileSystem.exists(target)) sys.FileSystem.deleteFile(target);
        sys.FileSystem.rename(path, target);
        installer.installFile(target);
      }
      catch (e:Dynamic) {}
    }
  }
  #end

  /**
   * Open the folder where the user's mods are stored.
   */
  function openModsFolder():Void
  {
    #if android
    actionSheet?.open('Mods', [
      {label: 'Import mod (.zip)', detail: 'Pick a zip from your files', action: () -> installer.importZip()},
      {label: 'Open mods folder', action: DataFolderUtil.openDataFolder},
      {label: 'Refresh list', detail: 'Look for new or removed mods', action: () -> refreshModList()}
    ]);
    #elseif ios
    actionSheet?.open('Mods', [
      {label: 'Import mod (.zip)', detail: 'Pick a zip from the Files app', action: importFromFiles},
      {label: 'Open mods folder', action: () -> System.openURL('shareddocuments://')},
      {label: 'Refresh list', detail: 'Look for new or removed mods', action: () -> refreshModList()}
    ]);
    #elseif js
    PolymodHandler.loadModFromFileDialog(() -> highlightNewMod());
    #elseif sys
    FileUtil.openFolder(Path.join([FileUtil.gameDirectory, PolymodHandler.MOD_FOLDER]));
    #else
    FileUtil.openFolder(PolymodHandler.MOD_FOLDER);
    #end
    openFolderAnimator.playAnimation('select');
  }

  /**
   * FUCK.
   */
  public static function queryAssets(type:funkin.assets.Assets.AssetType):Array<funkin.assets.Paths.AssetPath>
  {
    var results:Array<funkin.assets.Paths.AssetPath> = [];

    results.appendUnique(ModMenuButton.queryAssets(type, 'done'));
    results.appendUnique(ModMenuButton.queryAssets(type, 'open-folder'));
    results.appendUnique(ModMenuButton.queryAssets(type, 'import-folder'));

    switch (type)
    {
      case JSON:
        results.push(Paths.music('ui/mods/mod-menu-ambience').metadata());

        results.append(Paths.animateAtlas('ui/mods/smoke-cloud').json());
        results.append(Paths.animateAtlas('ui/mods/back-arrow').json());
        results.append(Paths.animateAtlas('ui/mods/foreground-wires-bottom').json());
        results.append(Paths.animateAtlas('ui/mods/foreground-wires-top').json());
        results.append(Paths.animateAtlas('ui/mods/sparks').json());
        results.append(Paths.animateAtlas('ui/mods/characters/bf').json());
        results.append(Paths.animateAtlas('ui/mods/characters/gf').json());
        results.append(Paths.animateAtlas('ui/mods/characters/empty-chair').json());
        results.append(Paths.animateAtlas('ui/mods/characters/pinhead').json());

        results.appendUnique(funkin.assets.Assets.listInPath('ui/mods/characters/', JSON));

      case IMAGE:
        results.push(Paths.image('ui/mods/smoke'));
        results.push(Paths.image('ui/mods/bg'));
        results.push(Paths.image('ui/mods/top-text'));
        results.push(Paths.image('ui/mods/carbattery'));
        results.push(Paths.image('ui/mods/gfwire'));
        results.push(Paths.image('ui/mods/box'));
        results.push(Paths.image('ui/mods/base-icon'));
        results.push(Paths.image('ui/mods/fallback-icon'));
        results.push(Paths.image('ui/mods/bgwires'));
        results.push(Paths.image('ui/mods/drop-hover'));
        results.append(Paths.animateAtlas('ui/mods/smoke-cloud').image());
        results.append(Paths.animateAtlas('ui/mods/back-arrow').image());
        results.append(Paths.animateAtlas('ui/mods/foreground-wires-bottom').image());
        results.append(Paths.animateAtlas('ui/mods/foreground-wires-top').image());
        results.append(Paths.animateAtlas('ui/mods/sparks').image());
        results.append(Paths.animateAtlas('ui/mods/characters/bf').image());
        results.append(Paths.animateAtlas('ui/mods/characters/gf').image());
        results.append(Paths.animateAtlas('ui/mods/characters/empty-chair').image());
        results.append(Paths.animateAtlas('ui/mods/characters/pinhead').image());

      case XML:
        results.push(Paths.xml('ui/mods/smoke'));
        results.push(Paths.xml('ui/mods/carbattery'));
        results.push(Paths.xml('ui/mods/gfwire'));

      case MUSIC:
        results.push(Paths.music('ui/mods/mod-menu-ambience').audio());
      case SOUND:
        results.append(funkin.assets.Assets.listInPath('ui/mods/sounds/', SOUND));

      case FONT:
        results.push(Paths.file('ui/fonts/FunkinLingLong', 'otf'));

      case SHADER:
        results.push(Paths.frag('ui/shaders/replace-color'));

      default:
    }
    return results;
  }

  /**
   * Return to the main menu.
   */
  function backToMainMenu():Void
  {
    uiState.transition(UIState.Exiting);
    FlxG.keys.enabled = false;
    Cursor.hide();
    Transition.switchState(() -> new MainMenuState(), {
      assetQuery: MainMenuState.queryAssets,
      transition: BlackScreen(Fade(North), Fade(South))
    });
    FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/cancel-menu'));
  }
}

/**
 * The different selections the mod menu can have.
 */
enum ModMenuSelection
{
  DisabledModList;
  EnabledModList;
  BackToMenu;
  OpenModsFolder;
  GameBanana;
  AutoInstalls;
  Done;
}
