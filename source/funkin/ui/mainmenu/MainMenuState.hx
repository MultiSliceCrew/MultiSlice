package funkin.ui.mainmenu;

import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.FlxSubState;
import flixel.addons.display.FlxBackdrop;
import flixel.addons.display.FlxGridOverlay;
import flixel.text.FlxText;
import flixel.util.FlxGradient;
import flixel.addons.transition.FlxTransitionableState;
import flixel.effects.FlxFlicker;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;
import flixel.math.FlxPoint;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import flixel.util.typeLimit.NextState;
import funkin.graphics.shaders.UniverseWarpShader;
import openfl.filters.ShaderFilter;
import funkin.api.newgrounds.Referral;
import funkin.assets.cache.FunkinAssetCache;
import funkin.audio.FunkinSound;
import funkin.graphics.FunkinCamera;
import funkin.touch.ui.FunkinButton;
import funkin.ui.menu.AtlasMenuList.AtlasMenuItem;
import funkin.ui.menu.MenuList.MenuListItem;
import funkin.ui.menu.MenuList.MenuTypedList;
import funkin.ui.MusicBeatState;
import funkin.ui.menu.Prompt;
import funkin.ui.UIStateMachine.UIState;
import funkin.ui.UIStateMachine;
import funkin.ui.freeplay.FreeplayState;
import funkin.ui.mainmenu.UpgradeSparkle;
import funkin.data.menu.MenuData;
import funkin.ui.quickpanel.QuickPanelState;
import funkin.ui.story.StoryMenuState;
import funkin.ui.title.TitleState;
import funkin.util.input.InputUtil;
import funkin.util.input.SwipeUtil;
import funkin.util.input.TouchUtil;
import funkin.util.system.WindowUtil;
import funkin.ui.transition.Transition;
import funkin.ui.transition.Transition.FlxTransition;
#if FEATURE_DISCORD_RPC
import funkin.api.discord.DiscordClient;
#end
#if FEATURE_NEWGROUNDS
import funkin.api.newgrounds.NewgroundsClient;
#end
#if mobile
import funkin.touch.input.ControlsHandler;
import funkin.util.mobile.InAppPurchasesUtil;
#end
//
// ~PATHS~
//
import funkin.assets.Assets as Assets;
import funkin.assets.Assets.AssetType;
import funkin.assets.Paths.AssetPath;
import funkin.assets.Paths.AnimateAtlasAssetPathBuilder;
import funkin.assets.Paths.MusicAssetPathBuilder;
import funkin.assets.paths.ValidatedPaths as Paths;
import funkin.assets.Paths as NewPaths;

@:nullSafety
class MainMenuState extends MusicBeatState
{
  var menuItems:Null<MenuTypedList<AtlasMenuItem>>;
  var bg:Null<FlxSprite>;
  var magenta:Null<FlxSprite>;
  var galaxy:Null<funkin.graphics.shaders.GalaxyShader> = null;
  var warp:Null<UniverseWarpShader> = null;
  var warpTween:Null<FlxTween> = null;
  var warpReversing:Bool = false;
  var warpEnabled:Bool = true;
  var itemActions:Map<String, String> = [];
  var camFollow:FlxObject;
  #if mobile
  var gyroPan:Null<FlxPoint>;
  #end
  #if (mobile && (FEATURE_CHART_EDITOR || FEATURE_ANIMATION_EDITOR || FEATURE_ASSET_EDITOR || FEATURE_CAMERA_EDITOR))
  var debugButton:Null<FlxSprite>;
  var debugButtonText:Null<flixel.text.FlxText>;
  #end
  var overrideMusic:Bool = false;
  var menuScripts:Null<funkin.modding.menu.MenuScripts> = null;
  final customItems:Array<{id:String, image:String}> = [];
  var uiStateMachine:UIStateMachine = new UIStateMachine();
  var canInteract(get, never):Bool;
  // Temp bandaid
  var ignoreFrames:Int = 0;
  var modernMenu:Bool = true;
  var gridBackdrop:Null<FlxBackdrop> = null;
  var descriptionText:Null<FlxText> = null;
  var accentLine:Null<FlxSprite> = null;
  final itemBaseX:Array<Float> = [];
  final itemDescriptions:Array<String> = [];
  var itemBaseScale:Float = 1;
  var introDone:Bool = false;
  var itemBump:Float = 0;
  var cameraBump:Float = 0;
  public static final DEFAULT_DESCRIPTIONS:Map<String, String> = [
    'storymode' => 'Play through the weeks and follow the story',
    'freeplay' => 'Pick any song and play it your way',
    'online' => 'Play with people from around the world',
    'versus' => 'Battle a friend on the same device',
    'upgrade' => 'Remove ads and support the game',
    'options' => 'Controls, gameplay, graphics and more',
    'credits' => 'Meet the people behind the game',
    'mods' => 'Browse, enable and manage your mods'
  ];

  // this menu sucks dude

  function samplePanelOpen():Void
  {
    if (QuickPanelState.instance?.isOpen ?? false) ignoreFrames = 3;
    else if (ignoreFrames > 0) ignoreFrames--;
  }

  function get_canInteract():Bool
  {
    return uiStateMachine.canInteract();
  }

  static var rememberedSelectedIndex:Int = 0;

  // this should never be false on non-mobile targets.
  var hasUpgraded:Bool = false;
  var upgradeSparkles:FlxTypedSpriteGroup<UpgradeSparkle>;

  /**
   * Opens Freeplay right after the menu appears. Used when the engine starts in Freeplay.
   */
  public static var openFreeplayOnStart:Bool = false;

  public function new(_overrideMusic:Bool = false)
  {
    super();
    overrideMusic = _overrideMusic;

    // Start in Entering state during screen fade in
    uiStateMachine.transition(EnteringMainMenu);

    upgradeSparkles = new FlxTypedSpriteGroup<UpgradeSparkle>();
    camFollow = new FlxObject(0, 0, 1, 1);

    // TODO: enabling and disabling keys is a lil quirky,
    // we should move towards unifying the UI and it's inputs into this UIStateMachine managed system
    FlxG.keys.enabled = true;
  }

  override function create():Void
  {
    #if FEATURE_DISCORD_RPC
    DiscordClient.instance.setPresence({
      state: "In the Menus",
      details: null
    });
    #end

    FlxG.cameras.reset(new FunkinCamera('mainMenu'));

    transIn = FlxTransitionableState.defaultTransIn;
    transOut = FlxTransitionableState.defaultTransOut;

    #if FEATURE_MOBILE_IAP
    trace("hasInitialized: " + InAppPurchasesUtil.hasInitialized);
    if (InAppPurchasesUtil.hasInitialized) Preferences.noAds = InAppPurchasesUtil.isPurchased(InAppPurchasesUtil.UPGRADE_PRODUCT_ID);
    // If the user is faster than their shit wifi, it gets the saved noAds instead.
    hasUpgraded = Preferences.noAds;
    #else
    // just to make sure its never accidentally turned off
    hasUpgraded = true;
    #end

    if (!overrideMusic) playMenuMusic();

    // We want the state to always be able to begin with being able to accept inputs and show the anims of the menu items.
    persistentUpdate = true;
    persistentDraw = true;

    final menu:Dynamic = MenuData.get('main-menu');
    final useGalaxy:Bool = MenuData.galaxy(menu);
    if (useGalaxy)
    {
      final space:FlxSprite = new FlxSprite().makeGraphic(FlxG.width + 2, FlxG.height + 2, FlxColor.WHITE);
      space.scrollFactor.set();
      space.screenCenter();
      galaxy = new funkin.graphics.shaders.GalaxyShader(space.width, space.height);
      space.shader = galaxy;
      add(space);
    }
    bg = new FlxSprite(menuImage(MenuData.string(menu, 'background', ''), 'ui/main-menu/menu-bg').toFlxGraphicAsset());
    bg.scrollFactor.x = #if !mobile 0 #else 0.17 #end; // we want a lil x scroll on mobile
    bg.scrollFactor.y = 0.17;
    bg.setGraphicSize(Std.int(FlxG.width * 1.2));
    bg.updateHitbox();
    bg.screenCenter();
    bg.alpha = useGalaxy ? MenuData.float(menu, 'backgroundAlpha', 0.4) : 1;
    add(bg);

    add(camFollow);

    magenta = new FlxSprite(menuImage(MenuData.string(menu, 'flashBackground', ''), 'ui/main-menu/menu-bg-magenta').toFlxGraphicAsset());
    magenta.scrollFactor.copyFrom(bg.scrollFactor);
    magenta.setGraphicSize(Std.int(bg.width));
    magenta.updateHitbox();
    magenta.x = bg.x;
    magenta.y = bg.y;
    magenta.alpha = useGalaxy ? Math.min(1, bg.alpha + 0.2) : 1;
    if (magenta != null) magenta.visible = false;

    if (Preferences.flashingLights && MenuData.bool(menu, 'flashing', true)) add(magenta);

    modernMenu = MenuData.bool(menu, 'modern', true);
    if (modernMenu) createModernBackground(menu);

    menuItems = new MenuTypedList<AtlasMenuItem>();
    add(menuItems);

    menuItems.onChange.add(onMenuItemChange);
    warpEnabled = useGalaxy && MenuData.bool(menu, 'warpTransition', true);
    menuItems.onAcceptPress.add(item ->
    {
      if (magenta != null) FlxFlicker.flicker(magenta, 1.1, 0.15, false, true);
      uiStateMachine.transition(Interacting);
      startWarp(item);
    });

    menuItems.enabled = true; // can move on intro
    initMenuScripts();
    var upgradeItem:Null<AtlasMenuItem> = null;
    for (entry in MenuData.array(menu, 'items'))
    {
      final itemId:String = MenuData.string(entry, 'id', 'item');
      final itemImage:String = MenuData.string(entry, 'image', '');
      final action:String = MenuData.string(entry, 'action', 'none');
      final value:String = MenuData.string(entry, 'value', '');
      if (itemImage.length == 0 || !Assets.exists(NewPaths.image(itemImage, false).toString())) continue;
      itemActions.set(itemId, action);
      switch (action)
      {
        case 'upgrade':
          if (hasUpgraded) continue;
          if (upgradeItem == null) add(upgradeSparkles);
          createMenuItem(itemId, itemImage, function()
          {
            #if FEATURE_MOBILE_IAP
            InAppPurchasesUtil.purchase(InAppPurchasesUtil.UPGRADE_PRODUCT_ID, FlxG.resetState);
            uiStateMachine.transition(Idle);
            #end
          });
          if (upgradeItem == null) upgradeItem = menuItems.members[menuItems.length - 1];
        case 'options':
          if (#if mobile !ControlsHandler.usingExternalInputDevice #else false #end) continue;
          createMenuItem(itemId, itemImage, goOptions);
        default:
          createMenuItem(itemId, itemImage, menuAction(action, value));
      }
      if (menuItems.length > itemDescriptions.length) itemDescriptions.push(MenuData.string(entry, 'description', DEFAULT_DESCRIPTIONS.get(itemId) ?? ''));
    }

    for (custom in customItems)
    {
      final customId:String = custom.id;
      createMenuItem(customId, custom.image, function()
      {
        if (menuScripts?.hook('onCustomItem', [customId]) != true) uiStateMachine.transition(Idle);
      });
      itemDescriptions.push('');
    }

    // Reset position of menu items.
    final spacing:Float = MenuData.float(menu, 'spacing', 160);
    final top:Float = (FlxG.height - (spacing * (menuItems.length - 1))) / 2;
    final itemScale:Float = MenuData.float(menu, 'scale', 1);
    final scrollY:Float = MenuData.float(menu, 'scrollY', 0.4);

    for (index => menuItem in menuItems)
    {
      if (itemScale > 0 && itemScale != 1) menuItem.scale.set(itemScale, itemScale);
      menuItem.x = MenuData.float(menu, 'x', FlxG.width / 2) + (FlxG.width - FlxG.initialWidth) / 2;
      menuItem.y = top + spacing * index;
      menuItem.scrollFactor.x = #if !mobile 0.0 #else scrollY #end;
      menuItem.scrollFactor.y = scrollY;

      #if mobile
      if (index == 1) camFollow.setPosition(menuItem.getGraphicMidpoint().x, menuItem.getGraphicMidpoint().y);
      #end
    }

    itemBaseScale = itemScale > 0 ? itemScale : 1;
    for (_ => menuItem in menuItems) itemBaseX.push(menuItem.x);

    menuItems.selectItem(rememberedSelectedIndex);

    if (!hasUpgraded && upgradeItem != null)
    {
      var targetItem = upgradeItem;
      for (_ in 0...8)
      {
        var sparkle:UpgradeSparkle = new UpgradeSparkle(
          targetItem.x - (targetItem.width / 2),
          targetItem.y - (targetItem.height / 2),
          targetItem.width,
          targetItem.height,
          FlxG.random.bool(80)
        );
        upgradeSparkles.add(sparkle);

        sparkle.scrollFactor.x = 0.0;
        sparkle.scrollFactor.y = 0.4;
      }

      subStateClosed.add(_ ->
      {
        for (i in 0...upgradeSparkles.length)
        {
          upgradeSparkles.members[i].restartSparkle();
        }
      });
    }

    resetCamStuff();
    if (modernMenu) playIntro();
    else
      introDone = true;

    // reset camera when debug menu is closed
    subStateClosed.add(_ -> resetCamStuff(false));

    subStateOpened.add((sub:FlxSubState) ->
    {
      if (Std.isOfType(sub, FreeplayState))
      {
        FlxTimer.wait(0.5, () ->
        {
          if (magenta != null) magenta.visible = false;
        });
      }
    });

    // FlxG.camera.setScrollBounds(bg.x, bg.x + bg.width, bg.y, bg.y + bg.height * 1.2);

    #if mobile
    gyroPan = new FlxPoint();

    camFollow.y = bg.getGraphicMidpoint().y;

    // TODO: This is absolutely disgusting but what the hell sure, fix it later -Zack
    addBackButton(FlxG.width - 230, FlxG.height - 200, FlxColor.WHITE, goBack, 1.0);

    if (!ControlsHandler.usingExternalInputDevice)
    {
      addOptionsButton(35, FlxG.height - 210, goOptions);
    }

    #if (FEATURE_CHART_EDITOR || FEATURE_ANIMATION_EDITOR || FEATURE_ASSET_EDITOR || FEATURE_CAMERA_EDITOR)
    if (funkin.util.debug.DevMode.enabled) createDebugButton();
    #end

    backButton?.onConfirmStart.add(() ->
    {
      #if (FEATURE_DEBUG_MENU || mobile)
      if (QuickPanelState.instance != null) QuickPanelState.instance.allowOpen = false;
      #end
      uiStateMachine.transition(Interacting);
      trace('BACK: Interact Start');
    });

    optionsButton?.onConfirmStart.add(() ->
    {
      #if (FEATURE_DEBUG_MENU || mobile)
      if (QuickPanelState.instance != null) QuickPanelState.instance.allowOpen = false;
      #end
      uiStateMachine.transition(Interacting);
      trace('OPTIONS: Interact Start');
    });
    #end

    super.create();

    #if (FEATURE_DEBUG_MENU || mobile)
    funkin.util.plugins.SidePanelPlugin.requestPanel('mainmenu', false);
    #end

    FlxG.signals.postUpdate.add(samplePanelOpen);

    // This has to come AFTER!
    initLeftWatermarkText();

    menuScripts?.hook('onCreatePost');

    if (openFreeplayOnStart)
    {
      openFreeplayOnStart = false;
      new FlxTimer().start(0.3, _ -> openFreeplay());
    }

    funkin.util.updates.UpdateManager.checkIfDue(release -> new FlxTimer().start(0.8, _ -> offerUpdate(release)));
  }

  function createModernBackground(menu:Dynamic):Void
  {
    final grid:FlxBackdrop = new FlxBackdrop(FlxGridOverlay.createGrid(80, 80, 160, 160, true, 0x18FFFFFF, 0x00000000));
    grid.velocity.set(22, 16);
    grid.scrollFactor.set(0.05, 0.05);
    grid.alpha = MenuData.float(menu, 'gridAlpha', galaxy != null ? 0.5 : 1);
    add(grid);
    gridBackdrop = grid;

    final edgeWidth:Int = Std.int(FlxG.width * 0.3);
    final edge:FlxColor = galaxy != null ? 0xAA12052C : 0x99000000;
    final left:FlxSprite = FlxGradient.createGradientFlxSprite(edgeWidth, FlxG.height, [edge, 0x00000000], 1, 0);
    left.scrollFactor.set();
    add(left);

    final right:FlxSprite = FlxGradient.createGradientFlxSprite(edgeWidth, FlxG.height, [0x00000000, edge], 1, 0);
    right.x = FlxG.width - edgeWidth;
    right.scrollFactor.set();
    add(right);
  }

  function createDescriptionBar(menu:Dynamic):Void
  {
    final barHeight:Int = 64;
    final accent:FlxColor = FlxColor.fromString(MenuData.string(menu, 'accentColor', '#FD719B')) ?? FlxColor.PINK;

    final bar:FlxSprite = FlxGradient.createGradientFlxSprite(FlxG.width, barHeight, [0x00000000, 0xB0000000, 0xD0000000], 1, 90);
    bar.y = FlxG.height - barHeight;
    bar.scrollFactor.set();
    add(bar);

    final line:FlxSprite = new FlxSprite(0, FlxG.height - barHeight + 18).makeGraphic(1, 2, accent);
    line.scale.x = FlxG.width * 0.4;
    line.updateHitbox();
    line.screenCenter(X);
    line.scrollFactor.set();
    line.alpha = 0.8;
    add(line);
    accentLine = line;

    final text:FlxText = new FlxText(0, FlxG.height - barHeight + 24, FlxG.width * 0.6, '', 20);
    text.setFormat(funkin.assets.Paths.font('ui/fonts/VCR OSD Mono'), 20, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
    text.borderSize = 1.5;
    text.screenCenter(X);
    text.scrollFactor.set();
    add(text);
    descriptionText = text;

    refreshDescription(false);
  }

  function refreshDescription(animate:Bool = true):Void
  {
    final text:Null<FlxText> = descriptionText;
    if (text == null || menuItems == null) return;
    final index:Int = menuItems.selectedIndex;
    final description:String = index >= 0 && index < itemDescriptions.length ? itemDescriptions[index] : '';
    text.text = description;
    final line:Null<FlxSprite> = accentLine;
    if (line != null) line.visible = description.length > 0;
    if (!animate) return;
    FlxTween.cancelTweensOf(text);
    final baseY:Float = FlxG.height - 64 + 24;
    text.alpha = 0;
    text.y = baseY + 8;
    FlxTween.tween(text, {alpha: 1, y: baseY}, 0.25, {ease: FlxEase.quadOut});
    if (line != null)
    {
      FlxTween.cancelTweensOf(line.scale);
      line.scale.x = FlxG.width * 0.25;
      FlxTween.tween(line.scale, {x: FlxG.width * 0.4}, 0.3, {ease: FlxEase.quartOut});
    }
  }

  function playIntro():Void
  {
    final items:Null<MenuTypedList<AtlasMenuItem>> = menuItems;
    if (items == null || items.length == 0)
    {
      introDone = true;
      return;
    }
    var remaining:Int = items.length;
    for (index => item in items)
    {
      final baseX:Float = itemBaseX[index];
      final selected:Bool = index == items.selectedIndex;
      item.x = baseX + FlxG.width * 0.35 + index * 40;
      item.alpha = 0;
      FlxTween.tween(item, {x: baseX, alpha: selected ? 1 : 0.55}, 0.55,
        {
          ease: FlxEase.backOut,
          startDelay: 0.04 * index,
          onComplete: _ ->
          {
            remaining--;
            if (remaining <= 0) introDone = true;
          }
        });
    }
  }

  function updateModernMenu(elapsed:Float):Void
  {
    final items:Null<MenuTypedList<AtlasMenuItem>> = menuItems;
    if (items == null) return;
    final blend:Float = 1 - Math.exp(-12 * elapsed);
    itemBump += (0 - itemBump) * (1 - Math.exp(-8 * elapsed));
    cameraBump += (0 - cameraBump) * (1 - Math.exp(-5 * elapsed));
    if (!uiStateMachine.is(Exiting)) FlxG.camera.zoom = 1 + cameraBump;
    if (!introDone || uiStateMachine.is(Exiting)) return;
    for (index => item in items)
    {
      final selected:Bool = index == items.selectedIndex;
      final targetScale:Float = itemBaseScale * (selected ? 1.05 + itemBump : 0.88);
      final scale:Float = item.scale.x + (targetScale - item.scale.x) * blend;
      item.scale.set(scale, scale);
      final targetAlpha:Float = selected ? 1 : 0.55;
      item.alpha += (targetAlpha - item.alpha) * blend;
      item.x += (itemBaseX[index] - item.x) * blend;
    }
  }

  function offerUpdate(release:funkin.util.updates.UpdateManager.GameRelease):Void
  {
    if (FlxG.state != this || subState != null) return;
    if (!canInteract)
    {
      new FlxTimer().start(0.5, _ -> offerUpdate(release));
      return;
    }
    final popup = new funkin.ui.updates.UpdatePopup(release);
    persistentDraw = true;
    openSubState(popup);
  }

  function initMenuScripts():Void
  {
    final scripts:funkin.modding.menu.MenuScripts = new funkin.modding.menu.MenuScripts('MainMenuState', this);
    scripts.addFunction('addMenuItem', function(args:Array<Dynamic>):Dynamic
    {
      if (args[0] == null || args[1] == null) return false;
      customItems.push({id: Std.string(args[0]), image: Std.string(args[1])});
      return true;
    });
    scripts.addFunction('getSelected', _ -> menuItems?.selectedIndex ?? -1);
    scripts.addFunction('getSelectedId', function(_):Dynamic
    {
      final items:Null<MenuTypedList<AtlasMenuItem>> = menuItems;
      return items == null ? null : items.selectedItem.name;
    });
    scripts.addFunction('getItemCount', _ -> menuItems?.length ?? 0);
    scripts.addFunction('selectItem', function(args:Array<Dynamic>):Dynamic
    {
      final items:Null<MenuTypedList<AtlasMenuItem>> = menuItems;
      final parsed:Null<Int> = Std.parseInt(Std.string(args[0]));
      final index:Int = parsed ?? -1;
      if (items == null || index < 0 || index >= items.length) return false;
      items.selectItem(index);
      return true;
    });
    scripts.addFunction('getMenuItem', function(args:Array<Dynamic>):Dynamic
    {
      final items:Null<MenuTypedList<AtlasMenuItem>> = menuItems;
      final parsed:Null<Int> = Std.parseInt(Std.string(args[0]));
      final index:Int = parsed ?? -1;
      if (items == null || index < 0 || index >= items.length) return null;
      return items.members[index];
    });
    scripts.addFunction('openFreeplay', function(_):Dynamic
    {
      openFreeplay();
      return null;
    });
    scripts.addFunction('setInteractable', function(args:Array<Dynamic>):Dynamic
    {
      uiStateMachine.transition(args[0] == false ? Interacting : Idle);
      return null;
    });
    menuScripts = scripts;
    scripts.load();
    scripts.hook('onCreate');
  }

  override function beatHit():Bool
  {
    final result:Bool = super.beatHit();
    if (galaxy != null) galaxy.pulse = Conductor.instance.currentBeat % 4 == 0 ? 1 : 0.5;
    if (modernMenu && canInteract)
    {
      itemBump = 0.05;
      if (Conductor.instance.currentBeat % 2 == 0) cameraBump = 0.012;
    }
    menuScripts?.hook('onBeatHit', [Conductor.instance.currentBeat]);
    return result;
  }

  override function stepHit():Bool
  {
    final result:Bool = super.stepHit();
    menuScripts?.hook('onStepHit', [Conductor.instance.currentStep]);
    return result;
  }

  function initLeftWatermarkText():Void
  {
    if (rightWatermarkText != null) rightWatermarkText.text = '';
    if (leftWatermarkText == null) return;

    leftWatermarkText.text = funkin.engine.EngineConfig.formatIdentity(funkin.engine.EngineConfig.versionText);
  }

  function playMenuMusic():Void
  {
    FunkinSound.playMusicTrack(funkin.data.menu.MenuData.music(funkin.data.menu.MenuData.get('main-menu')), {
      overrideExisting: true,
      forceRestart: false,
      // Continue playing this music between states, until a different music track gets played.
      persist: true,
      stream: true
    });
  }

  function resetCamStuff(snap:Bool = true):Void
  {
    FlxG.camera.follow(camFollow, null, 0.06);

    if (snap) FlxG.camera.snapToTarget();
  }

  function menuImage(key:String, fallback:String):funkin.assets.Paths.AssetPath
  {
    if (key.length > 0 && Assets.exists(NewPaths.image(key, false).toString())) return Paths.image(key);
    return Paths.image(fallback);
  }

  function menuAction(action:String, value:String):Void->Void
  {
    return switch (action)
    {
      case 'storymode': () ->
        {
          FlxG.signals.preStateSwitch.addOnce(() -> FunkinAssetCache.instance.preparePurgeCache());
          FlxG.signals.postStateSwitch.addOnce(() ->
          {
            funkin.memory.FunkinMemory.clearFreeplay();
            FunkinAssetCache.instance.purgeCache(true);
          });
          startExitState(() -> new StoryMenuState(), StoryMenuState.queryAssets);
        };
      case 'freeplay': openFreeplay;
      case 'versus': () ->
        {
          funkin.play.versus.VersusMatch.armed = true;
          openFreeplay();
        };
      case 'online': selectOnline;
      case 'credits': () -> startExitState(() -> new funkin.ui.credits.CreditsState(), funkin.ui.credits.CreditsState.queryAssets);
      case 'mods': () -> startExitState(() -> new funkin.ui.modmenu.ModMenuState(), funkin.ui.modmenu.ModMenuState.queryAssets);
      case 'url': () ->
        {
          #if FEATURE_OPEN_URL
          if (value.startsWith('http://') || value.startsWith('https://')) WindowUtil.openURL(value);
          #end
          uiStateMachine.transition(Idle);
        };
      case 'state': () ->
        {
          final isCompiled:Bool = funkin.modding.core.CppiaScripts.exists(value);
          final state:Null<MusicBeatState> = isCompiled ? cast funkin.modding.core.CppiaScripts.create(value) : MusicBeatState.scriptInit(value);
          if (state != null) startExitState(() -> state);
          else
            uiStateMachine.transition(Idle);
        };
      default: () -> uiStateMachine.transition(Idle);
    }
  }

  function openFreeplay():Void
  {
    persistentDraw = true;
    persistentUpdate = false;
    rememberedSelectedIndex = menuItems?.selectedIndex ?? 0;
    FlxTransitionableState.skipNextTransIn = true;
    FlxTransitionableState.skipNextTransOut = true;

    FreeplayState.CUTOUT_WIDTH = funkin.ui.scaling.FullScreenScaleMode.gameCutoutSize.x / 1.5;

    #if FEATURE_DEBUG_FUNCTIONS
    var targetCharacter:Null<String> = FlxG.keys.pressed.SHIFT ? (FreeplayState.rememberedCharacterId == "pico" ? "bf" : "pico") : FreeplayState.rememberedCharacterId;
    #else
    var targetCharacter:Null<String> = FreeplayState.rememberedCharacterId;
    #end

    reverseWarp(0.45);

    if (!hasUpgraded)
    {
      for (i in 0...upgradeSparkles.length)
      {
        upgradeSparkles.members[i].cancelSparkle();
      }
    }

    var params = {
      character: targetCharacter
    };

    Transition.openSubState(() -> new FreeplayState(params), {
      assetQuery: FreeplayState.queryAssets.bind(_, params, params.character),
      transition: Throbber,
      shouldPurgeCache: false
    });
  }

  function createMenuItem(name:String, atlas:String, callback:Void->Void, fireInstantly:Bool = false):Void
  {
    if (menuItems == null) return;

    final index:Int = menuItems.length;
    final scripted:Void->Void = function()
    {
      if (menuScripts?.hook('onAcceptItem', [index, name]) == true)
      {
        uiStateMachine.transition(Idle);
        return;
      }
      callback();
    };
    var item:AtlasMenuItem = new AtlasMenuItem(0, 0, name, Assets.getSparrowAtlas(Paths.image(atlas)), scripted);
    item.fireInstantly = fireInstantly;
    item.ID = menuItems.length;
    item.scrollFactor.set();

    // Set the offset of the item so the sprite is centered on the origin.
    item.centered = true;
    item.changeAnim('idle');
    menuItems.addItem(name, item);
  }

  var buttonGrp:Array<FlxSprite> = [];

  function createMenuButtion(name:String, atlas:String, callback:Void->Void):Void
  {
    var item:FunkinButton = new FunkinButton(Math.round(FlxG.width * 0.8), Math.round(FlxG.height * 0.7));
    item.makeGraphic(250, 250, FlxColor.BLUE);
    item.onDown.add(callback);
    buttonGrp.push(item);
  }

  override function closeSubState():Void
  {
    if (magenta != null) magenta.visible = false;
    if (!(subState is flixel.addons.transition.Transition)) clearWarp();

    // when we are in Transition (fade in on new FlxState) we don't really care about substate closing
    // this fixes issue when Entering w/ fade -> interacting -> fade ends, so it transitions to Idle on our substate end here
    if (!(subState is flixel.addons.transition.Transition))
    {
      uiStateMachine.transition(Idle);

      #if FEATURE_TOUCH_CONTROLS
      // we want to reset our backButton + optionsButton if we are returning to the main menu from a substate like freeplay
      // however, we dont want to trigger these resets if we are entering the state

      backButton?.animation.play('idle');
      backButton?.resetCallbacks();

      optionsButton?.animation.play('idle');
      optionsButton?.resetCallbacks();
      #end

      #if (FEATURE_DEBUG_MENU || mobile)
      if (QuickPanelState.instance != null) QuickPanelState.instance.allowOpen = true;
      #end
    }

    super.closeSubState();
  }

  function onMenuItemChange(selected:MenuListItem)
  {
    if (modernMenu) refreshDescription();
    menuScripts?.hook('onSelectItem', [selected.ID, selected.name]);
    if (#if mobile ControlsHandler.usingExternalInputDevice #else true #end) camFollow.setPosition(
      selected.getGraphicMidpoint().x,
      selected.getGraphicMidpoint().y
    );
  }

  #if FEATURE_OPEN_URL
  function selectDonate()
  {
    WindowUtil.openURL(Constants.URL_ITCH);
    #if (FEATURE_DEBUG_MENU || mobile)
    if (QuickPanelState.instance != null) QuickPanelState.instance.allowOpen = true;
    #end
  }

  #end

  function selectOnline():Void
  {
    #if (FEATURE_HAXEUI && sys)
    finishWarp(0.3, () -> FlxG.switchState(() -> new funkin.ui.online.OnlineState()));
    #else
    uiStateMachine.transition(Idle);
    #end
  }

  public function openPrompt(prompt:Prompt, onClose:Void->Void):Void
  {
    uiStateMachine.transition(Interacting);
    persistentUpdate = false;

    prompt.closeCallback = function()
    {
      // in our closeSubstate override, we set the uiStateMachine, so no need to set here
      if (onClose != null) onClose();
    }

    openSubState(prompt);
  }

  function startExitState(state:NextState,
    ?queryAssetsFunc:(funkin.assets.Assets.AssetType) -> Array<funkin.assets.Paths.AssetPath>):Void
  {
    if (menuItems == null) return;

    uiStateMachine.transition(Exiting); // Start fade out
    rememberedSelectedIndex = menuItems.selectedIndex;

    // the fadeout duration for the initial alpha tweens, not the screen wipe fadeout!
    var fadeOutDuration:Float = 0.4;
    menuItems.forEach(item ->
    {
      if (rememberedSelectedIndex != item.ID) FlxTween.tween(item, {
        alpha: 0
      }, fadeOutDuration, {
        ease: FlxEase.quadOut
      });
      else
        item.visible = false;
    });

    if (descriptionText != null) FlxTween.tween(descriptionText, {alpha: 0}, fadeOutDuration, {ease: FlxEase.quadOut});
    if (accentLine != null) FlxTween.tween(accentLine, {alpha: 0}, fadeOutDuration, {ease: FlxEase.quadOut});

    #if mobile
    if (optionsButton != null) FlxTween.tween(optionsButton, {
      alpha: 0
    }, fadeOutDuration, {
      ease: FlxEase.quadOut
    });
    if (backButton != null) FlxTween.tween(backButton, {
      alpha: 0
    }, fadeOutDuration, {
      ease: FlxEase.quadOut
    });
    #if (FEATURE_CHART_EDITOR || FEATURE_ANIMATION_EDITOR || FEATURE_ASSET_EDITOR || FEATURE_CAMERA_EDITOR)
    if (debugButton != null) FlxTween.tween(debugButton, {
      alpha: 0
    }, fadeOutDuration, {
      ease: FlxEase.quadOut
    });
    if (debugButtonText != null) FlxTween.tween(debugButtonText, {
      alpha: 0
    }, fadeOutDuration, {
      ease: FlxEase.quadOut
    });
    #end
    #end

    finishWarp(fadeOutDuration);

    FlxTimer.wait(fadeOutDuration, () ->
    {
      trace('Exiting MainMenuState...');
      funkin.ui.transition.Transition.switchState(state, {
        transition: BlackScreen(Fade(North), Fade(South)),
        assetQuery: queryAssetsFunc,
        shouldPurgeCache: false
      });
    });
  }

  override function update(elapsed:Float):Void
  {
    menuScripts?.hook('onUpdate', [elapsed]);

    super.update(elapsed);

    galaxy?.update(elapsed * (1 + (warp?.progress ?? 0) * 6));
    updateWarp(elapsed);
    Conductor.instance.update();
    if (modernMenu) updateModernMenu(elapsed);

    #if mobile
    if (gyroPan != null && bg != null && !ControlsHandler.usingExternalInputDevice)
    {
      gyroPan.add(FlxG.gyroscope.pitch * -1.25, FlxG.gyroscope.roll * -1.25);

      // our pseudo damping
      gyroPan.smoothLerpTo(0, 0, elapsed, 2.5);

      // how far away from bg mid do we want to pan via gyroPan
      camFollow.x = bg.getGraphicMidpoint().x - gyroPan.x;
      camFollow.y = bg.getGraphicMidpoint().y - gyroPan.y;
    }
    #end

    if ((FlxG.sound.music?.volume ?? 1.0) < 0.8)
    {
      FlxG.sound.music.volume += 0.5 * elapsed;
    }
    handleInputs();

    if (menuItems != null) menuItems.busy = !canInteract;

    #if mobile
    if (optionsButton != null)
    {
      optionsButton.active = canInteract || optionsButton.confirming;
      optionsButton.enabled = optionsButton.active;
    }
    if (backButton != null)
    {
      backButton.active = canInteract || backButton.confirming;
      backButton.enabled = backButton.active;
    }
    #if (FEATURE_CHART_EDITOR || FEATURE_ANIMATION_EDITOR || FEATURE_ASSET_EDITOR || FEATURE_CAMERA_EDITOR)
    handleDebugButton();
    #end
    #end

    menuScripts?.hook('onUpdatePost', [elapsed]);
  }

  #if (mobile && (FEATURE_CHART_EDITOR || FEATURE_ANIMATION_EDITOR || FEATURE_ASSET_EDITOR || FEATURE_CAMERA_EDITOR))
  static final EDITOR_BUTTON:String = 'assets/ui/main-menu/editor-button.png';

  static final EDITOR_ATLAS:String = 'ui/main-menu/editors-button';

  static final EDITOR_BUTTON_WIDTH:Float = 210;

  var debugButtonAnimated:Bool = false;

  var debugButtonHeld:Bool = false;

  function createAnimatedDebugButton():Bool
  {
    final frames:Null<flixel.graphics.frames.FlxAtlasFrames> = try
    {
      Assets.exists(NewPaths.xml(EDITOR_ATLAS, false).toString()) ? Assets.getSparrowAtlas(Paths.image(EDITOR_ATLAS)) : null;
    }
    catch (e:Dynamic) null;
    if (frames == null) return false;

    final button:FlxSprite = new FlxSprite();
    button.frames = frames;
    button.animation.addByPrefix('idle', 'idle0', 24, false);
    button.animation.addByPrefix('hold', 'idle-hold', 24, false);
    button.animation.addByPrefix('confirm', 'pressed', 24, false);
    button.animation.play('idle');
    button.antialiasing = true;
    button.setGraphicSize(Std.int(EDITOR_BUTTON_WIDTH));
    button.updateHitbox();
    button.x = FlxG.width - button.width - 24;
    button.y = (FlxG.height - button.height) / 2;
    button.scrollFactor.set();
    button.animation.onFinish.add(name -> if (name == 'confirm') button.animation.play(debugButtonHeld ? 'hold' : 'idle'));
    if (camControls != null) button.cameras = [camControls];
    add(button);
    debugButton = button;
    debugButtonAnimated = true;
    return true;
  }

  function createDebugButton():Void
  {
    if (createAnimatedDebugButton()) return;

    final icon:Null<openfl.display.BitmapData> = openfl.utils.Assets.exists(EDITOR_BUTTON) ? openfl.utils.Assets.getBitmapData(EDITOR_BUTTON) : null;
    if (icon != null)
    {
      final width:Float = 190;
      final button:FlxSprite = new FlxSprite().loadGraphic(icon);
      button.antialiasing = true;
      button.setGraphicSize(Std.int(width));
      button.updateHitbox();
      button.x = FlxG.width - button.width - 30;
      button.y = (FlxG.height - button.height) / 2;
      button.scrollFactor.set();
      if (camControls != null) button.cameras = [camControls];
      add(button);
      debugButton = button;
      return;
    }

    final size:Int = 140;
    final shape:openfl.display.Shape = new openfl.display.Shape();
    shape.graphics.lineStyle(5, 0xFFFFFF, 0.9);
    shape.graphics.beginFill(0x000000, 0.55);
    shape.graphics.drawRoundRect(3, 3, size - 6, size - 6, 40, 40);
    shape.graphics.endFill();

    final bitmap:openfl.display.BitmapData = new openfl.display.BitmapData(size, size, true, 0);
    bitmap.draw(shape);

    final button:FlxSprite = new FlxSprite(FlxG.width - size - 35, (FlxG.height - size) / 2).loadGraphic(bitmap);
    button.scrollFactor.set();
    if (camControls != null) button.cameras = [camControls];
    add(button);
    debugButton = button;

    final label:flixel.text.FlxText = new flixel.text.FlxText(button.x, button.y, size, 'DEBUG', 30);
    label.setFormat(funkin.assets.Paths.font('ui/fonts/VCR OSD Mono'), 30, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
    label.borderSize = 2;
    label.y = button.y + (size - label.height) / 2;
    label.scrollFactor.set();
    if (camControls != null) label.cameras = [camControls];
    add(label);
    debugButtonText = label;
  }

  function handleDebugButton():Void
  {
    final button:Null<FlxSprite> = debugButton;
    if (button == null || !canInteract) return;

    final camera = camControls ?? FlxG.camera;
    final held:Bool = TouchUtil.pressed && TouchUtil.overlapsComplex(button, camera);
    if (debugButtonAnimated)
    {
      final playing:String = button.animation.name ?? 'idle';
      if (held && !debugButtonHeld && playing != 'confirm') button.animation.play('hold', true);
      else if (!held && debugButtonHeld && playing == 'hold') button.animation.play('idle', true);
      debugButtonHeld = held;
    }
    else
      button.alpha = held ? 0.6 : 1;
    if (debugButtonText == null && !debugButtonAnimated)
    {
      final target:Float = held ? 0.92 : 1;
      final base:Float = button.frameWidth > 0 ? 190 / button.frameWidth : 1;
      button.scale.set(base * target, base * target);
    }

    if (QuickPanelState.instance?.isOpen ?? false) return;

    if (TouchUtil.pressAction(button, camera))
    {
      final panel:Null<QuickPanelState> = QuickPanelState.instance;
      if (panel != null && !panel.isOpen && panel.canOpen())
      {
        if (debugButtonAnimated) button.animation.play('confirm', true);
        panel.openPanel();
        FunkinSound.playOnce(Paths.sound('ui/quick-panel/sounds/open-tab-click').toFlxSoundAsset());
      }
    }
  }
  #end

  function handleInputs():Void
  {
    if (!canInteract) return;

    #if FEATURE_DEBUG_FUNCTIONS
    // Ctrl+Alt+Shift+P = Character Unlock screen
    // Ctrl+Alt+Shift+W = Meet requirements for Pico Unlock
    // Ctrl+Alt+Shift+M = Revoke requirements for Pico Unlock
    // Ctrl+Alt+Shift+R = Score/Rank conflict test
    // Ctrl+Alt+Shift+N = Mark all characters as not seen
    // Ctrl+Alt+Shift+E = Dump save data
    // Ctrl+Alt+Shift+L = Force crash and create a log dump

    if (InputUtil.allPressedWithDebounce([CONTROL, ALT, SHIFT, P]))
    {
      var charID = 'pico';
      Transition.switchState(() -> new funkin.ui.charSelect.CharacterUnlockState(charID), {
        assetQuery: funkin.ui.charSelect.CharacterUnlockState.queryAssets.bind(_, charID),
        transition: None,
      });
    }

    if (InputUtil.allPressedWithDebounce([CONTROL, ALT, SHIFT, W]))
    {
      FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/confirm-menu'));
      // Give the user a score of 1 point on Weekend 1 story mode (Easy difficulty).
      // This makes the level count as cleared and displays the songs in Freeplay.
      funkin.save.Save.instance.setLevelScore('weekend1', 'easy', {
        score: 1,
        tallies: {
          sick: 0,
          good: 0,
          bad: 0,
          shit: 0,
          missed: 0,
          combo: 0,
          maxCombo: 0,
          totalNotesHit: 0,
          totalNotes: 0,
        }
      });
    }

    if (InputUtil.allPressedWithDebounce([CONTROL, ALT, SHIFT, M]))
    {
      FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/confirm-menu'));
      // Give the user a score of 0 points on Weekend 1 story mode (all difficulties).
      // This makes the level count as uncleared and no longer displays the songs in Freeplay.
      for (diff in ['easy', 'normal', 'hard'])
      {
        funkin.save.Save.instance.setLevelScore('weekend1', diff, {
          score: 0,
          tallies: {
            sick: 0,
            good: 0,
            bad: 0,
            shit: 0,
            missed: 0,
            combo: 0,
            maxCombo: 0,
            totalNotesHit: 0,
            totalNotes: 0,
          }
        });
      }
    }

    if (InputUtil.allPressedWithDebounce([CONTROL, ALT, SHIFT, R]))
    {
      // Give the user a hypothetical overridden score,
      // and see if we can maintain that golden P rank.
      funkin.save.Save.instance.setSongScore('tutorial', 'easy', {
        score: 1234567,
        tallies: {
          sick: 0,
          good: 0,
          bad: 0,
          shit: 1,
          missed: 0,
          combo: 0,
          maxCombo: 0,
          totalNotesHit: 1,
          totalNotes: 10,
        }
      });
    }

    if (InputUtil.allPressedWithDebounce([CONTROL, ALT, SHIFT, N]))
    {
      @:privateAccess
      {
        funkin.save.Save.instance.data.unlocks.charactersSeen = ["bf"];
        funkin.save.Save.instance.oldChar.value = false;
      }
    }

    if (InputUtil.allPressedWithDebounce([CONTROL, ALT, SHIFT, E]))
    {
      funkin.save.Save.instance.debug_dumpSaveJsonSave();
    }
    #end

    if (controls.BACK_P) trace('MENU back, ignoreFrames=$ignoreFrames');
    if (controls.BACK_P && ignoreFrames == 0) goBack();
  }

  function goOptions():Void
  {
    trace("OPTIONS: Interact complete.");
    startExitState(() -> new funkin.ui.options.OptionsState(), funkin.ui.options.OptionsState.queryAssets);
  }

  function goBack():Void
  {
    if (MenuData.checkTestExit(true)) return;
    if (menuScripts?.hook('onBack') == true) return;
    uiStateMachine.transition(Exiting);
    rememberedSelectedIndex = menuItems?.selectedIndex ?? 0;
    FunkinSound.playSoundOnce(Paths.sound('ui/main-menu/cancel-menu'));

    funkin.ui.transition.Transition.switchState(() -> new TitleState(), {
      assetQuery: TitleState.queryAssets,
      transition: BlackScreen(Fade(North), Fade(South)),
    });
  }

  /**
   * Return a list of all AssetPaths that this state depends on to load.
   * @param type The type of AssetPath to return a list of paths for.
   * @return The list of asset paths of that type.
   */
  static function customMenuImages():Array<String>
  {
    final result:Array<String> = [];
    for (entry in MenuData.array(MenuData.get('main-menu'), 'items'))
    {
      final image:String = MenuData.string(entry, 'image', '');
      if (image.length > 0 && !result.contains(image) && Assets.exists(NewPaths.image(image, false).toString())) result.push(image);
    }
    return result;
  }

  public static function queryAssets(type:funkin.assets.Assets.AssetType):Array<funkin.assets.Paths.AssetPath>
  {
    var results:Array<funkin.assets.Paths.AssetPath> = [];

    var menuItems:Array<String> = [
      'story-mode',
      'freeplay',
      #if FEATURE_MOBILE_IAP 'upgrade', #end
      'options',
      'credits'
    ];

    switch (type)
    {
      case JSON:
        results.appendUnique([Paths.music('ui/main-menu/freaky-menu').metadata()]);

      case IMAGE:
        results.appendUnique([
          Paths.image('ui/main-menu/menu-bg'),
          Paths.image('ui/main-menu/menu-bg-magenta'),
          Paths.image('ui/main-menu/menu-desat'),
          #if FEATURE_MOBILE_IAP
          Paths.image('ui/main-menu/items/upgrade-shine-big'), Paths.image('ui/main-menu/items/upgrade-shine-small'),
          #end
        ]);

        for (item in menuItems)
        {
          results.appendUnique([Paths.image('ui/main-menu/items/$item')]);
        }
        results.appendUnique([Paths.image('ui/main-menu/items/online')]);
        for (image in customMenuImages()) results.appendUnique([Paths.image(image)]);

      case XML:
        for (item in menuItems)
        {
          results.appendUnique([Paths.xml('ui/main-menu/items/$item')]);
        }
        results.appendUnique([Paths.xml('ui/main-menu/items/online')]);
        for (image in customMenuImages())
          if (Assets.exists(NewPaths.xml(image, false).toString())) results.appendUnique([Paths.xml(image)]);

      case MUSIC:
        results.appendUnique([Paths.music('ui/main-menu/freaky-menu').audio()]);

      default:
    }
    return results;
  }

  function startWarp(item:AtlasMenuItem):Void
  {
    if (!warpEnabled) return;
    final action:Null<String> = itemActions.get(item.name);
    if (action == null || action == 'url' || action == 'none' || action == 'upgrade') return;
    warpTween?.cancel();
    warpReversing = false;
    var shader:Null<UniverseWarpShader> = warp;
    if (shader == null)
    {
      shader = new UniverseWarpShader(FlxG.width, FlxG.height);
      warp = shader;
      FlxG.camera.filters = [new ShaderFilter(shader)];
    }
    final screen:FlxPoint = item.getScreenPosition(null, FlxG.camera);
    shader.setCenter(screen.x / FlxG.width, screen.y / FlxG.height);
    screen.put();
    final from:Float = shader.progress;
    warpTween = FlxTween.num(from, 0.62, 1.0, {ease: FlxEase.quadIn}, v -> shader.progress = v);
  }

  function finishWarp(duration:Float, ?onComplete:Void->Void):Void
  {
    final shader:Null<UniverseWarpShader> = warp;
    if (shader == null)
    {
      if (onComplete != null) onComplete();
      return;
    }
    warpTween?.cancel();
    warpReversing = false;
    warpTween = FlxTween.num(shader.progress, 1, duration, {
      ease: FlxEase.quadIn,
      onComplete: _ -> if (onComplete != null) onComplete()
    }, v -> shader.progress = v);
  }

  function reverseWarp(duration:Float):Void
  {
    final shader:Null<UniverseWarpShader> = warp;
    if (shader == null || warpReversing) return;
    warpTween?.cancel();
    warpReversing = true;
    warpTween = FlxTween.num(shader.progress, 0, duration, {
      ease: FlxEase.quadOut,
      onComplete: _ -> clearWarp()
    }, v -> shader.progress = v);
  }

  function updateWarp(elapsed:Float):Void
  {
    final shader:Null<UniverseWarpShader> = warp;
    if (shader == null) return;
    shader.update(elapsed);
    if (uiStateMachine.is(Idle) && !warpReversing) reverseWarp(0.35);
  }

  function clearWarp():Void
  {
    warpTween?.cancel();
    warpTween = null;
    warpReversing = false;
    if (warp != null) FlxG.camera.filters = null;
    warp = null;
  }

  override function destroy():Void
  {
    clearWarp();
    FlxG.signals.postUpdate.remove(samplePanelOpen);
    menuScripts?.destroy();
    menuScripts = null;
    super.destroy();
  }
}
