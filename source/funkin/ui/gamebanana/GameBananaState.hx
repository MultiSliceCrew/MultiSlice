package funkin.ui.gamebanana;

#if (FEATURE_ONE_CLICK_INSTALL && sys)
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.effects.FlxBurst;
import flixel.group.FlxSpriteGroup;
import flixel.input.FlxPointers;
import flixel.input.gamepad.FlxGamepad;
import flixel.input.gamepad.FlxGamepadInputID;
import flixel.math.FlxMath;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.ui.FlxFocusGroup;
import flixel.util.FlxColor;
import flixel.util.FlxDirection;
import funkin.assets.Paths;
import funkin.audio.FunkinSound;
import funkin.input.Cursor;
import funkin.input.gamepad.GamepadSupport;
#if FEATURE_AUTO_INSTALL
import automodinstaller.FoundMod;
import automodinstaller.InstallMode;
import funkin.modding.install.AutoInstall;
import funkin.ui.modmenu.AutoInstallCard;
#end
import funkin.modding.install.ModInstallQueue;
import funkin.ui.MusicBeatState;
import funkin.ui.gamebanana.GameBananaAPI;
import funkin.ui.gamebanana.GameBananaGallery.GameBananaGalleryItem;
import funkin.ui.online.OnlineTextInput;
import funkin.ui.scaling.FullScreenScaleMode;
import funkin.ui.transition.Transition;
import funkin.util.mobile.DeviceSupport;
import funkin.util.system.WindowUtil;

using StringTools;

enum abstract GameBananaTab(Int) from Int to Int
{
  var BROWSE = 0;
  var FAVORITES = 1;
  var INSTALLED = 2;
  var UPDATES = 3;
  var DOWNLOADS = 4;
}

enum GameBananaZone
{
  Buttons;
  List;
}

class GameBananaState extends MusicBeatState
{
  static final SIDE_WIDTH:Float = 232;

  static final TOP:Float = 24;

  static final LIST_TOP:Float = 116;

  static final TABS:Array<{id:String, name:String, icon:String, color:FlxColor}> = [
    {id: 'browse', name: 'Browse', icon: 'browse', color: 0xFFFFD232},
    {id: 'favorites', name: 'Favorites', icon: 'heart', color: 0xFFFF7FB0},
    {id: 'installed', name: 'Installed', icon: 'check', color: 0xFF5BE08F},
    {id: 'updates', name: 'Updates', icon: 'update', color: 0xFFFFA04A},
    {id: 'downloads', name: 'Downloads', icon: 'download', color: 0xFF5CC8FF}
  ];

  static final BACKDROPS:Array<FlxColor> = [0xFF8A6A1E, 0xFF8E3F5F, 0xFF2D7A4D, 0xFF96552A, 0xFF2F5A9E];

  static var lastTab:Int = BROWSE;

  static var lastQuery:String = '';

  static var lastSort:GameBananaSort = Featured;

  static var lastCategory:Int = 0;

  static var lastMature:Bool = false;

  public static function queryAssets(type:funkin.assets.Assets.AssetType):Array<funkin.assets.Paths.AssetPath>
  {
    return [];
  }

  final thumbs:GameBananaThumbs = new GameBananaThumbs();

  final focus:FlxFocusGroup<GameBananaButton> = new FlxFocusGroup();

  var background:FlxSprite;

  var sidebar:GameBananaSidebar;

  var searchButton:GameBananaButton;

  var clearButton:GameBananaButton;

  var sortButton:GameBananaButton;

  var categoryButton:GameBananaButton;

  var matureButton:GameBananaButton;

  var queueButtons:Array<GameBananaButton> = [];

  var allButton:GameBananaButton;

  #if FEATURE_AUTO_INSTALL
  var autoButton:GameBananaButton;

  var autoCard:AutoInstallCard;
  #end

  var titleText:FlxText;

  var statusText:FlxText;

  var hintText:FlxText;

  var grid:GameBananaGrid;

  var downloads:GameBananaDownloads;

  var detailsView:GameBananaDetailsView;

  var topCamera:FlxCamera;

  var picker:Null<GameBananaPicker> = null;

  var gallery:Null<GameBananaGallery> = null;

  var effects:FlxSpriteGroup;

  var burst:FlxBurst;

  var contentX:Float = 0;

  var contentWidth:Float = 0;

  var listBottom:Float = 0;

  var tab:Int = BROWSE;

  var zone:GameBananaZone = List;

  var query:String = '';

  var sortMode:GameBananaSort = Featured;

  var category:Int = 0;

  var showMature:Bool = false;

  var tagIds:Array<Int> = [0];

  var tagNames:Array<String> = ['Everything'];

  var page:Int = 0;

  var total:Int = 0;

  var hasMore:Bool = false;

  var requestId:Int = 0;

  var known:Map<Int, Bool> = [];

  var loaded:Array<GameBananaMod> = [];

  var retryAt:Float = -1;

  var refreshedInstalled:Bool = false;

  var typing:Bool = false;

  var queueDirty:Bool = true;

  var queueWait:Float = 0;

  var stages:Map<ModInstallTask, ModInstallStage> = [];

  var detailOpen(get, never):Bool;

  inline function get_detailOpen():Bool
  {
    return detailsView.visible;
  }

  override public function create():Void
  {
    super.create();
    persistentUpdate = false;
    tab = lastTab;
    query = lastQuery;
    sortMode = lastSort;
    category = lastCategory;
    showMature = lastMature;

    background = new FlxSprite().loadGraphic(Paths.image('ui/main-menu/menu-desat').toFlxGraphicAsset());
    background.setGraphicSize(Std.int(FlxG.width * 1.1));
    background.updateHitbox();
    background.screenCenter();
    background.scrollFactor.set();
    background.color = BACKDROPS[tab];
    add(background);
    final shade:FlxSprite = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
    shade.setGraphicSize(FlxG.width, FlxG.height);
    shade.updateHitbox();
    shade.scrollFactor.set();
    shade.alpha = 0.42;
    add(shade);

    final left:Float = FullScreenScaleMode.gameNotchSize.x;
    contentX = left + SIDE_WIDTH + 24;
    contentWidth = FlxG.width - contentX - 24;
    listBottom = FlxG.height - 36;

    sidebar = new GameBananaSidebar(left, SIDE_WIDTH, TABS, index -> switchTab(index), goBack);
    add(sidebar);
    buildBar();

    grid = new GameBananaGrid(contentX, LIST_TOP, contentWidth, listBottom - LIST_TOP, thumbs);
    grid.onOpen = openDetails;
    grid.onHold = toggleFavorite;
    grid.onNearEnd = loadMore;
    grid.onLeave = leaveList;
    grid.onTouched = () -> zone = List;
    add(grid);

    downloads = new GameBananaDownloads(contentX, LIST_TOP, contentWidth, listBottom - LIST_TOP);
    downloads.onLeave = leaveList;
    downloads.onTouched = () -> zone = List;
    add(downloads);

    detailsView = new GameBananaDetailsView(contentX, TOP, contentWidth, listBottom, thumbs);
    detailsView.onAction = runAction;
    detailsView.onPicture = openPictures;
    add(detailsView);

    topCamera = new FlxCamera();
    topCamera.bgColor = FlxColor.TRANSPARENT;
    FlxG.cameras.add(topCamera, false);
    effects = new FlxSpriteGroup();
    effects.scrollFactor.set();
    effects.cameras = [topCamera];
    add(effects);
    burst = new FlxBurst(120);
    burst.cameras = [topCamera];
    add(burst);
    #if FEATURE_AUTO_INSTALL
    autoCard = new AutoInstallCard(contentX + contentWidth - AutoInstallCard.WIDTH - 12, listBottom - AutoInstallCard.HEIGHT - 14);
    autoCard.cameras = [topCamera];
    add(autoCard);
    AutoInstall.onChange.add(autoChanged);
    #end

    for (button in sidebar.tabs)
      focus.add(button);
    focus.add(sidebar.backButton);
    for (button in barButtons())
      focus.add(button);
    focus.filter = button -> button.exists && button.visible && button.enabled;
    focus.onEdge.add(direction -> if (direction == RIGHT || direction == DOWN) enterList());

    for (task in ModInstallQueue.tasks)
      stages.set(task, task.stage);
    ModInstallQueue.onChange.add(onQueueChange);
    ModInstallQueue.onInstalled.add(onQueueInstalled);

    if (FlxG.sound.music == null || !FlxG.sound.music.playing)
    {
      FunkinSound.playMusic('ui/main-menu/freaky-menu/freaky-menu', {
        overrideExisting: true,
        restartTrack: false,
        persist: true
      });
    }
    Cursor.show();

    GameBananaAPI.categories(tags ->
    {
      if (destroyed || grid == null) return;
      for (tag in tags)
      {
        tagIds.push(tag.id);
        tagNames.push(tag.name);
      }
      refreshBar();
    });
    switchTab(tab, true);
  }

  function buildBar():Void
  {
    final height:Float = 46;
    final matureWidth:Float = 84;
    final optionWidth:Float = 196;
    final searchWidth:Float = contentWidth - matureWidth - optionWidth * 2 - 30 #if FEATURE_AUTO_INSTALL - 56 #end;
    searchButton = new GameBananaButton('search', contentX, TOP, searchWidth, height, 'Search mods', 'search', false, 17);
    searchButton.onPress = openSearch;
    clearButton = new GameBananaButton('clear', contentX + searchWidth - 42, TOP + 6, 34, height - 12, '', 'close');
    clearButton.onPress = () -> runSearch('');
    sortButton = new GameBananaButton('sort', contentX + searchWidth + 10, TOP, optionWidth, height, '', 'sort', false, 15);
    sortButton.onPress = pickSort;
    categoryButton = new GameBananaButton('category', sortButton.x + optionWidth + 10, TOP, optionWidth, height, '', 'tag', false, 15);
    categoryButton.onPress = pickCategory;
    matureButton = new GameBananaButton('mature', categoryButton.x + optionWidth + 10, TOP, matureWidth, height, '18+', null, true, 15, GameBananaTheme.RED);
    matureButton.onPress = toggleMature;

    var x:Float = contentX;
    for (entry in [
      {id: 'finished', name: 'Clear finished', icon: 'check'},
      {id: 'retry', name: 'Retry failed', icon: 'update'},
      {id: 'stop', name: 'Cancel all', icon: 'close'}
    ])
    {
      final button:GameBananaButton = new GameBananaButton(entry.id, x, TOP, 204, height, entry.name, entry.icon, true, 15, GameBananaTheme.BLUE);
      button.onPress = () -> runQueue(entry.id);
      queueButtons.push(button);
      x += 214;
    }
    allButton = new GameBananaButton('all', contentX, TOP, 230, height, '', 'download', true, 15, GameBananaTheme.GREEN);
    allButton.onPress = installAll;
    #if FEATURE_AUTO_INSTALL
    autoButton = new GameBananaButton('auto', contentX + contentWidth - 46, TOP, 46, height, '', 'auto', true, 15);
    autoButton.onPress = pickAuto;
    matureButton.x -= 56;
    #end
    for (button in barButtons())
    {
      button.scrollFactor.set();
      add(button);
    }

    titleText = GameBananaTheme.text(contentX + 2, TOP + 56, contentWidth * 0.6, 18, GameBananaTheme.TEXT, true);
    add(titleText);
    statusText = GameBananaTheme.text(contentX + contentWidth * 0.4, TOP + 58, contentWidth * 0.6 - 24, 14, GameBananaTheme.MUTED, false, RIGHT);
    add(statusText);
    hintText = GameBananaTheme.text(contentX, FlxG.height - 27, contentWidth, 13, 0xFFC4CBDC, false, CENTER);
    add(hintText);
  }

  function barButtons():Array<GameBananaButton>
  {
    final result:Array<GameBananaButton> = [searchButton, clearButton, sortButton, categoryButton, allButton].concat(queueButtons);
    result.push(matureButton);
    #if FEATURE_AUTO_INSTALL
    result.push(autoButton);
    #end
    return result;
  }

  function installable():Array<GameBananaMod>
  {
    if (tab == UPDATES) return allowed(loaded);
    if (tab != FAVORITES) return [];
    return [for (mod in allowed(loaded)) if (!GameBananaLibrary.isInstalled(mod.id)) mod];
  }

  function refreshAll():Void
  {
    final list:Array<GameBananaMod> = detailOpen ? [] : [for (mod in installable()) if (ModInstallQueue.forGameBanana(mod.id)?.finished ?? true) mod];
    allButton.visible = list.length > 0;
    if (list.length > 0) allButton.setText('${tab == UPDATES ? 'Update' : 'Install'} ${list.length == 1 ? '' : 'all '}(${list.length})');
  }

  function installAll():Void
  {
    final list:Array<GameBananaMod> = installable();
    if (list.length == 0) return;
    GameBananaTheme.playConfirm(1);
    DeviceSupport.haptic(CONFIRM);
    for (mod in list)
      GameBananaInstall.byId(mod.id, mod.name, reason -> if (!destroyed) popText('${GameBananaTheme.shorten(mod.name, 24)}: $reason', GameBananaTheme.RED), _ -> queueDirty = true);
    sidebar.bump();
  }

  function installHere(mod:GameBananaMod):Void
  {
    final known:Null<ModInstallTask> = ModInstallQueue.forGameBanana(mod.id);
    if (known != null && !known.finished) return;
    if (GameBananaLibrary.isInstalled(mod.id) && !GameBananaLibrary.hasUpdate(mod))
    {
      popText('${GameBananaTheme.shorten(mod.name, 30)} is already installed', GameBananaTheme.MUTED);
      return;
    }
    GameBananaTheme.playConfirm(0.6);
    GameBananaInstall.byId(mod.id, mod.name, reason -> if (!destroyed) popText('${GameBananaTheme.shorten(mod.name, 24)}: $reason', GameBananaTheme.RED), _ -> queueDirty = true);
    sidebar.bump();
  }

  #if FEATURE_AUTO_INSTALL
  function pickAuto():Void
  {
    final modes:Array<{name:String, mode:InstallMode, favorites:Bool}> = [
      {name: 'Off', mode: OFF, favorites: false},
      {name: 'Ask me first', mode: ASK, favorites: false},
      {name: 'Automatic: my downloads and updates', mode: AUTO, favorites: false},
      {name: 'Automatic, and every mod I favorite', mode: AUTO, favorites: true}
    ];
    var chosen:Int = 0;
    for (index in 0...modes.length)
      if (modes[index].mode == AutoInstall.mode && (modes[index].mode != AUTO || modes[index].favorites == AutoInstall.favorites)) chosen = index;
    AutoInstall.markAsked();
    openPicker('Install mods by itself', [for (entry in modes) entry.name], AutoInstall.chosen ? chosen : -1, index ->
    {
      AutoInstall.choose(modes[index].mode, modes[index].favorites);
      refreshBar();
    }, 'The game looks for mods in your Downloads folder, and keeps the ones from GameBanana updated.');
  }

  function autoChanged():Void
  {
    if (destroyed) return;
    refreshBar();
  }

  function offerMods():Void
  {
    if (picker != null || gallery != null || typing || subState != null || detailOpen) return;
    if (!AutoInstall.wasAsked())
    {
      pickAuto();
      return;
    }
    if (AutoInstall.mode == OFF) return;
    final list:Array<FoundMod> = AutoInstall.offers();
    if (list.length == 0) return;
    final options:Array<String> = [AutoInstall.verb(list)];
    if (AutoInstall.mode != AUTO && !AutoInstall.needsCare(list[0])) options.push('Always by itself');
    options.push('Leave ${list.length == 1 ? 'it' : 'them'}');
    openPicker(AutoInstall.heading(list), options, -1, index ->
      {
        if (index == options.length - 1)
        {
          AutoInstall.refuse(list);
          return;
        }
        if (index == 1) AutoInstall.choose(AUTO);
        AutoInstall.accept(list);
      }, AutoInstall.describe(list), () -> AutoInstall.postpone(list));
  }
  #end

  function refreshBar():Void
  {
    final browsing:Bool = tab == BROWSE && !detailOpen;
    final listing:Bool = tab != DOWNLOADS && !detailOpen;
    final queueing:Bool = tab == DOWNLOADS && !detailOpen;
    searchButton.visible = sortButton.visible = categoryButton.visible = browsing;
    clearButton.visible = browsing && query.length > 0;
    matureButton.visible = listing;
    for (button in queueButtons)
      button.visible = queueing;
    refreshAll();
    #if FEATURE_AUTO_INSTALL
    autoButton.visible = !detailOpen;
    autoButton.chosen = AutoInstall.mode != OFF;
    autoButton.resize(browsing ? 46 : 230, 46);
    autoButton.setText(browsing ? '' : 'By itself: ${AutoInstall.modeName()}');
    autoButton.x = contentX + contentWidth - autoButton.width;
    matureButton.x = autoButton.x - 10 - matureButton.width;
    #end
    titleText.visible = statusText.visible = !detailOpen;

    searchButton.setText(query.length > 0 ? query : 'Search mods');
    searchButton.chosen = query.length > 0;
    sortButton.setText(GameBananaAPI.sortName(sortMode));
    sortButton.enabled = query.length == 0;
    categoryButton.setText(categoryName());
    categoryButton.chosen = category != 0;
    categoryButton.enabled = query.length == 0;
    matureButton.chosen = showMature;
    titleText.text = switch (tab)
    {
      case 0: query.length > 0 ? 'Results for "${GameBananaTheme.shorten(query, 28)}"' : (category != 0 ? categoryName() : GameBananaAPI.sortName(sortMode));
      default: TABS[tab].name;
    };
    refreshCounters();
  }

  function categoryName():String
  {
    return tagNames[Std.int(Math.max(0, tagIds.indexOf(category)))] ?? 'Everything';
  }

  function refreshCounters():Void
  {
    final favorites:Int = GameBananaLibrary.favorites().length;
    final installed:Int = GameBananaLibrary.installed().length;
    final updates:Int = GameBananaLibrary.updatesAvailable().length;
    final pending:Int = ModInstallQueue.pending();
    final values:Array<Int> = [0, favorites, installed, updates, pending];
    for (index in 0...values.length)
      sidebar.tabs[index].setCounter(values[index] > 0 ? Std.string(values[index]) : '');
  }

  function setStatus(text:String):Void
  {
    refreshAll();
    if (statusText.text != text) statusText.text = text;
  }

  var padHint:Bool = false;

  function refreshHint():Void
  {
    padHint = GamepadSupport.usingGamepad;
    if (padHint)
    {
      hintText.text = gamepadHint();
      return;
    }
    #if mobile
    hintText.text = detailOpen ? 'Swipe the picture to see more' : (tab == DOWNLOADS ? '' : 'Tap a mod to open it, hold it to favorite');
    #else
    hintText.text = if (detailOpen) 'ARROWS choose   ENTER confirm   Q/E pictures   PAGE UP/DOWN read   ESC back'; else if (tab == DOWNLOADS)
      'ARROWS choose   ENTER confirm   Q/E lists   ESC back'; else 'ARROWS choose   ENTER open   Q/E lists   / search   TAB order   C category   F favorite   I install   ESC back';
    #end
  }

  function gamepadHint():String
  {
    final pad:Null<FlxGamepad> = GamepadSupport.current;
    if (pad == null) return '';
    final accept:String = GamepadSupport.buttonName(ACCEPT, 'A');
    final back:String = GamepadSupport.buttonName(BACK, 'B');
    final shoulders:String = '${pad.buttonName(LEFT_SHOULDER)}/${pad.buttonName(RIGHT_SHOULDER)}';
    if (detailOpen) return '$accept confirm   $shoulders pictures   RIGHT STICK read   ${pad.buttonName(X)} favorite   $back back';
    if (tab == DOWNLOADS) return '$accept confirm   $shoulders lists   $back back';
    final search:String = tab == BROWSE ? '   ${pad.buttonName(Y)} search' : '';
    return '$accept open   $shoulders lists$search   ${pad.buttonName(X)} favorite   ${pad.buttonName(START)} install   RIGHT STICK pages   $back back';
  }

  function switchTab(next:Int, initial:Bool = false):Void
  {
    closeDetails(false);
    tab = ((next % TABS.length) + TABS.length) % TABS.length;
    lastTab = tab;
    sidebar.choose(tab);
    FlxTween.cancelTweensOf(background);
    FlxTween.color(background, initial ? 0.01 : 0.4, background.color, BACKDROPS[tab]);
    if (!initial) GameBananaTheme.playMove();
    grid.show(tab != DOWNLOADS);
    downloads.show(tab == DOWNLOADS);
    refreshBar();
    refreshHint();
    if (tab == DOWNLOADS)
    {
      refreshQueue();
      return;
    }
    reload();
  }

  function reload():Void
  {
    requestId++;
    lastQuery = query;
    lastSort = sortMode;
    lastCategory = category;
    lastMature = showMature;
    GameBananaAPI.cancelImages();
    thumbs.forgetWaiting();
    page = 0;
    total = 0;
    hasMore = false;
    retryAt = -1;
    known = [];
    loaded = [];
    grid.loading = false;
    grid.setNotice('');
    grid.setMods([]);
    refreshBar();
    if (tab == BROWSE)
    {
      hasMore = true;
      setStatus('');
      loadMore();
      return;
    }
    if (tab != FAVORITES) checkInstalled();
    loaded = switch (tab)
    {
      case 1: GameBananaLibrary.favorites();
      case 3: GameBananaLibrary.updatesAvailable();
      default: GameBananaLibrary.installed();
    };
    showLocal(false);
  }

  function showLocal(keepPlace:Bool):Void
  {
    final mods:Array<GameBananaMod> = allowed(loaded);
    grid.setMods(mods, keepPlace);
    setStatus(mods.length == 0 ? '' : '${mods.length} mod${mods.length == 1 ? '' : 's'}');
    grid.setNotice(mods.length > 0 ? '' : switch (tab)
    {
      case 1: #if mobile 'Hold a mod to add it to your favorites.' #else 'Press F on a mod to add it to your favorites.' #end;
      case 3: 'Everything is up to date.';
      default: 'Mods you install from here show up here.';
    });
  }

  function allowed(mods:Array<GameBananaMod>):Array<GameBananaMod>
  {
    return showMature ? mods : mods.filter(mod -> !mod.mature);
  }

  function loadMore():Void
  {
    if (tab != BROWSE || !hasMore || grid.loading) return;
    final current:Int = requestId;
    final wanted:Int = page + 1;
    grid.loading = true;
    grid.setNotice('');
    if (page == 0) setStatus('Loading...');
    final onPage = (result:GameBananaPage) ->
    {
      if (destroyed || current != requestId) return;
      page = wanted;
      total = result.total;
      final fresh:Array<GameBananaMod> = result.mods.filter(mod -> !known.exists(mod.id));
      for (mod in fresh)
      {
        known.set(mod.id, true);
        loaded.push(mod);
      }
      hasMore = result.mods.length > 0 && !result.complete && (total <= 0 || page * GameBananaAPI.PER_PAGE < total);
      final visible:Array<GameBananaMod> = allowed(fresh);
      grid.loading = false;
      grid.append(visible);
      setStatus(total > 0 ? '${GameBananaAPI.formatCount(total)} mods' : '');
      if (hasMore)
      {
        GameBananaAPI.prefetchPage(page + 1, sortMode, category, query);
        if (visible.length == 0) loadMore();
      }
      else if (grid.mods.length == 0) grid.setNotice('Nothing found here.');
    };
    final onError = (reason:String) ->
    {
      if (destroyed || current != requestId) return;
      grid.loading = false;
      final text:String = DeviceSupport.online ? reason : 'No internet connection.';
      if (grid.mods.length == 0) grid.setNotice('$text\n${#if mobile 'Tap here to try again.' #else 'Press ENTER to try again.' #end}');
      setStatus(grid.mods.length == 0 ? '' : text);
      retryAt = grid.mods.length == 0 ? -1 : 4;
    };
    if (query.length > 0) GameBananaAPI.search(query, wanted, onPage, onError);
    else
      GameBananaAPI.browse(wanted, sortMode, category, onPage, onError);
  }

  function checkInstalled():Void
  {
    if (refreshedInstalled) return;
    refreshedInstalled = true;
    final mods:Array<GameBananaMod> = GameBananaLibrary.installed();
    var remaining:Int = mods.length;
    if (remaining > 0) setStatus('Looking for updates...');
    final finish = () ->
    {
      remaining--;
      if (remaining > 0 || destroyed) return;
      refreshCounters();
      if (tab != INSTALLED && tab != UPDATES) return;
      loaded = tab == UPDATES ? GameBananaLibrary.updatesAvailable() : GameBananaLibrary.installed();
      showLocal(true);
    };
    for (mod in mods)
    {
      GameBananaAPI.details(mod.id, result ->
      {
        if (!destroyed) GameBananaLibrary.refresh(result);
        finish();
      }, _ -> finish());
    }
  }

  function openSearch():Void
  {
    if (typing) return;
    typing = true;
    openSubState(new OnlineTextInput('SEARCH', query, result ->
    {
      typing = false;
      if (result != null) runSearch(result);
    }, 60));
  }

  function runSearch(text:String):Void
  {
    query = text.trim();
    zone = List;
    switchTab(BROWSE);
  }

  function pickSort():Void
  {
    final sorts:Array<GameBananaSort> = GameBananaAPI.allSorts();
    openPicker('Order', [for (sort in sorts) GameBananaAPI.sortName(sort)], sorts.indexOf(sortMode), index ->
    {
      sortMode = sorts[index];
      reload();
    });
  }

  function pickCategory():Void
  {
    openPicker('Category', tagNames, Std.int(Math.max(0, tagIds.indexOf(category))), index ->
    {
      category = tagIds[index];
      reload();
    });
  }

  function openPicker(title:String, names:Array<String>, chosen:Int, onPick:Int->Void, message:String = '', ?onCancel:Void->Void):Void
  {
    if (picker != null) return;
    GameBananaTheme.playConfirm(0.4);
    final window:GameBananaPicker = new GameBananaPicker(title, names, chosen, TABS[tab].color, index ->
    {
      closePicker();
      if (index == null)
      {
        GameBananaTheme.playCancel(0.4);
        if (onCancel != null) onCancel();
      }
      else
      {
        GameBananaTheme.playConfirm(0.5);
        if (index != chosen) onPick(index);
      }
    }, message);
    window.cameras = [topCamera];
    picker = window;
    add(window);
  }

  function closePicker():Void
  {
    final window:Null<GameBananaPicker> = picker;
    if (window == null) return;
    picker = null;
    remove(window, true);
    new flixel.util.FlxTimer().start(0.01, _ -> window.destroy());
  }

  function toggleMature():Void
  {
    showMature = !showMature;
    lastMature = showMature;
    GameBananaTheme.playMove();
    refreshBar();
    if (tab == BROWSE) grid.setMods(allowed(loaded));
    else
      showLocal(false);
  }

  function toggleFavorite(mod:GameBananaMod):Void
  {
    final added:Bool = GameBananaLibrary.toggleFavorite(mod);
    DeviceSupport.haptic(added ? CONFIRM : TICK);
    if (added) GameBananaTheme.playConfirm(0.5);
    else
      GameBananaTheme.playCancel(0.5);
    #if FEATURE_AUTO_INSTALL
    if (added) AutoInstall.favored(mod);
    #end
    grid.refreshStatus();
    refreshCounters();
    if (detailOpen) detailsView.refreshInstall();
    else if (added)
    {
      final card:Null<GameBananaCard> = grid.cardFor(mod.id);
      if (card != null) card.celebrate(0xFFFF7FB0);
    }
    if (tab == FAVORITES)
    {
      loaded = GameBananaLibrary.favorites();
      showLocal(true);
    }
  }

  function openDetails(mod:GameBananaMod):Void
  {
    if (detailOpen) return;
    justOpened = true;
    GameBananaTheme.playConfirm();
    grid.show(false);
    detailsView.open(mod);
    refreshBar();
    refreshHint();
  }

  function closeDetails(sound:Bool = true):Void
  {
    if (!detailOpen) return;
    detailsView.show(false);
    if (sound) GameBananaTheme.playCancel();
    grid.show(tab != DOWNLOADS);
    grid.refreshStatus();
    if (tab == INSTALLED || tab == UPDATES)
    {
      loaded = tab == UPDATES ? GameBananaLibrary.updatesAvailable() : GameBananaLibrary.installed();
      showLocal(true);
    }
    refreshBar();
    refreshHint();
  }

  function runAction(id:String):Void
  {
    final mod:Null<GameBananaMod> = detailsView.mod;
    if (mod == null) return;
    final details:Null<GameBananaDetails> = detailsView.details;
    switch (id)
    {
      case 'install' | 'update' | 'reinstall':
        install(mod);
      case 'cancel':
        final task:Null<ModInstallTask> = ModInstallQueue.forGameBanana(mod.id);
        if (task != null) ModInstallQueue.cancel(task);
        GameBananaTheme.playCancel();
        detailsView.refreshInstall();
      case 'favorite':
        toggleFavorite(mod);
      case 'videos':
        openVideos(mod);
      case 'author':
        final author:String = mod.author;
        closeDetails(false);
        runSearch(author);
      case 'website':
        WindowUtil.openURL(mod.url);
      case 'mirror':
        if (details != null && details.alternateSources.length > 0) WindowUtil.openURL(details.alternateSources[0]);
      default:
    }
  }

  function install(mod:GameBananaMod):Void
  {
    final file:Null<GameBananaFile> = detailsView.selectedFile();
    final details:Null<GameBananaDetails> = detailsView.details;
    if (file == null || !file.installable) return;
    if (details == null) return;
    GameBananaInstall.queue(details, file);
    DeviceSupport.haptic(CONFIRM);
    GameBananaTheme.playConfirm(1);
    flyToDownloads();
    detailsView.refreshInstall();
    refreshCounters();
  }

  function flyToDownloads():Void
  {
    final preview:FlxSprite = detailsView.preview;
    if (!preview.visible || preview.graphic == null) return;
    final ghost:FlxSprite = new FlxSprite(preview.x, preview.y).loadGraphic(preview.graphic);
    ghost.scale.copyFrom(preview.scale);
    ghost.updateHitbox();
    ghost.setPosition(preview.x, preview.y);
    ghost.antialiasing = true;
    ghost.scrollFactor.set();
    effects.add(ghost);
    final endScale:Float = Math.max(0.05, 40 / Math.max(1, ghost.width));
    FlxTween.flyTo(ghost, sidebar.downloadsX() - ghost.width / 2, sidebar.downloadsY() - ghost.height / 2, 0.6, endScale, 120, 0.6, {
      onComplete: _ ->
      {
        effects.remove(ghost, true);
        ghost.destroy();
        if (destroyed) return;
        sidebar.bump();
        burst.burst(sidebar.downloadsX(), sidebar.downloadsY(), 10, [GameBananaTheme.BLUE, FlxColor.WHITE], 200, 0.5, 6);
      }
    });
  }

  function openPictures(index:Int):Void
  {
    openGallery([for (picture in detailsView.pictures) {image: picture, caption: '', url: null}], index);
  }

  function openVideos(mod:GameBananaMod):Void
  {
    final embedded:Array<String> = detailsView.details != null ? detailsView.details.videos : [];
    final searchPage:String = YouTubeAPI.searchPageUrl(YouTubeAPI.modQuery(mod.name));
    if (embedded.length == 0 && !YouTubeAPI.hasKey)
    {
      WindowUtil.openURL(searchPage);
      return;
    }
    YouTubeAPI.videosForMod(mod.name, embedded, videos ->
    {
      if (destroyed || detailsView.mod != mod) return;
      if (videos.length == 0)
      {
        WindowUtil.openURL(searchPage);
        return;
      }
      openGallery([
        for (video in videos)
          {
            image: video.thumbnail,
            caption: '${video.title}${video.channel.length > 0 ? '\n' + video.channel : ''}',
            url: video.url
          }
      ], 0);
    });
  }

  function openGallery(items:Array<GameBananaGalleryItem>, index:Int):Void
  {
    if (items.length == 0 || gallery != null) return;
    GameBananaTheme.playConfirm(0.4);
    final view:GameBananaGallery = new GameBananaGallery(items, index, thumbs, closeGallery);
    view.cameras = [topCamera];
    gallery = view;
    add(view);
  }

  function closeGallery():Void
  {
    final view:Null<GameBananaGallery> = gallery;
    if (view == null) return;
    gallery = null;
    remove(view, true);
    GameBananaTheme.playCancel(0.4);
    new flixel.util.FlxTimer().start(0.01, _ -> view.destroy());
  }

  function runQueue(id:String):Void
  {
    GameBananaTheme.playConfirm(0.5);
    switch (id)
    {
      case 'finished':
        ModInstallQueue.clearFinished();
      case 'stop':
        ModInstallQueue.cancelAll();
      default:
        for (task in ModInstallQueue.tasks.copy())
          if (task.stage == Failed || task.stage == Cancelled) ModInstallQueue.retry(task);
    }
    queueDirty = true;
  }

  function onQueueChange(task:Null<ModInstallTask>):Void
  {
    queueDirty = true;
    if (task == null || destroyed) return;
    final previous:Null<ModInstallStage> = stages.get(task);
    stages.set(task, task.stage);
    if (previous == task.stage || task.stage != Failed) return;
    popText('Could not install ${GameBananaTheme.shorten(task.name, 30)}', GameBananaTheme.RED);
    DeviceSupport.haptic(TICK);
    final card:Null<GameBananaCard> = grid.cardFor(task.gameBananaId ?? -1);
    if (card != null) card.celebrate(GameBananaTheme.RED);
  }

  function onQueueInstalled(task:ModInstallTask):Void
  {
    if (destroyed) return;
    queueDirty = true;
    GameBananaTheme.playConfirm(0.5);
    popText('${GameBananaTheme.shorten(task.name, 30)} ${task.replace.length > 0 ? 'updated' : 'installed'}', GameBananaTheme.GREEN);
    sidebar.bump();
    burst.burst(sidebar.downloadsX(), sidebar.downloadsY(), 24, [GameBananaTheme.YELLOW, GameBananaTheme.GREEN, FlxColor.WHITE], 320, 0.9, 8);
    final card:Null<GameBananaCard> = grid.visible ? grid.cardFor(task.gameBananaId ?? -1) : null;
    if (card == null) return;
    card.celebrate(GameBananaTheme.GREEN);
    burst.burst(grid.screenX(card) + card.width / 2, grid.screenY(card) + card.height / 2, 14, [GameBananaTheme.YELLOW, GameBananaTheme.GREEN], 240, 0.7, 7);
  }

  function popText(text:String, color:FlxColor):Void
  {
    final note:GameBananaButton = new GameBananaButton('note', 0, 0, 100, 44, text, null, true, 16);
    note.resize(note.label.width + 48, 44);
    note.label.color = color;
    note.panel.borderColor = color;
    note.setPosition(contentX + (contentWidth - note.width) / 2, FlxG.height);
    effects.add(note);
    FlxTween.tween(note, {y: FlxG.height - 104}, 0.35, {
      ease: FlxEase.backOut,
      owner: note,
      onComplete: _ -> FlxTween.tween(note, {alpha: 0, y: FlxG.height - 84}, 0.35, {
        startDelay: 2,
        owner: note,
        onComplete: _ ->
        {
          effects.remove(note, true);
          note.destroy();
        }
      })
    });
  }

  function refreshQueue():Void
  {
    queueDirty = false;
    queueWait = 0.1;
    sidebar.refreshTask();
    refreshCounters();
    refreshAll();
    grid.refreshStatus();
    if (tab == DOWNLOADS)
    {
      downloads.sync();
      final count:Int = ModInstallQueue.tasks.length;
      setStatus(count == 0 ? '' : '$count in the list');
    }
    if (detailOpen) detailsView.refreshInstall();
  }

  function leaveList(direction:FlxDirection):Void
  {
    zone = Buttons;
    final wanted:GameBananaButton = direction == UP && firstBarButton() != null ? firstBarButton() : sidebar.tabs[tab];
    focus.focus(wanted);
    GameBananaTheme.playMove();
  }

  function firstBarButton():Null<GameBananaButton>
  {
    for (button in [searchButton, allButton].concat(queueButtons))
      if (button.visible) return button;
    #if FEATURE_AUTO_INSTALL
    if (autoButton.visible) return autoButton;
    #end
    if (matureButton.visible) return matureButton;
    return null;
  }

  function enterList():Void
  {
    zone = List;
    GameBananaTheme.playMove();
  }

  function goBack():Void
  {
    if (gallery != null) closeGallery();
    else if (picker != null) picker.cancel();
    else if (detailOpen) closeDetails();
    else if (query.length > 0 && tab == BROWSE)
    {
      GameBananaTheme.playCancel(0.4);
      query = '';
      reload();
    }
    else
      leave();
  }

  function leave():Void
  {
    GameBananaAPI.cancelImages();
    FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu').toFlxSoundAsset());
    Transition.switchState(() -> new funkin.ui.modmenu.ModMenuState(), {
      assetQuery: funkin.ui.modmenu.ModMenuState.queryAssets,
      transition: None
    });
  }

  function pressedDirection():Null<FlxDirection>
  {
    if (controls.UI_LEFT_P) return LEFT;
    if (controls.UI_RIGHT_P) return RIGHT;
    if (controls.UI_UP_P) return UP;
    if (controls.UI_DOWN_P) return DOWN;
    return repeatedDirection();
  }

  var heldDirection:Null<FlxDirection> = null;

  var heldTime:Float = 0;

  function repeatedDirection():Null<FlxDirection>
  {
    final held:Null<FlxDirection> = controls.UI_LEFT ? LEFT : (controls.UI_RIGHT ? RIGHT : (controls.UI_UP ? UP : (controls.UI_DOWN ? DOWN : null)));
    if (held != heldDirection || held == null)
    {
      heldDirection = held;
      heldTime = 0;
      return null;
    }
    heldTime += FlxG.elapsed;
    if (heldTime < 0.42) return null;
    heldTime -= 0.085;
    return held;
  }

  override public function update(elapsed:Float):Void
  {
    final blocked:Bool = typing || subState != null;
    final covered:Bool = blocked || picker != null || gallery != null;
    grid.enabled = !covered;
    grid.focused = zone == List;
    downloads.enabled = !covered;
    downloads.focused = zone == List;
    detailsView.enabled = !covered;
    super.update(elapsed);

    queueWait -= elapsed;
    if (queueDirty && queueWait <= 0) refreshQueue();
    if (retryAt > 0)
    {
      retryAt -= elapsed;
      if (retryAt <= 0) grid.askAgain();
    }
    for (button in focus.items)
      button.focused = zone == Buttons && !detailOpen && focus.current == button || detailOpen && button == hoveredSide;
    if (blocked) return;
    #if FEATURE_AUTO_INSTALL
    if (!covered) offerMods();
    final onCard:Bool = autoCard.overPointer();
    #else
    final onCard:Bool = false;
    #end
    if (justOpened) justOpened = false;
    else if (!onCard) handlePointer();
    handleKeys();
  }

  var hoveredSide:Null<GameBananaButton> = null;

  var justOpened:Bool = false;

  function handlePointer():Void
  {
    #if FLX_MOUSE
    if (FlxG.mouse.justMoved && FlxG.mouse.released) hover(FlxG.mouse.viewX, FlxG.mouse.viewY);
    #end
    for (state in FlxPointers.list)
    {
      if (!state.justReleased) continue;
      final dx:Float = state.x - state.startX;
      final dy:Float = state.y - state.startY;
      if (Math.abs(dx) > 70 && Math.abs(dx) > Math.abs(dy) * 1.5)
      {
        if (gallery != null) gallery.change(dx < 0 ? 1 : -1);
        else if (detailOpen && detailsView.overPreview(state.startX, state.startY)) detailsView.changePicture(dx < 0 ? 1 : -1);
        return;
      }
      if (state.maxDistance < 18) tap(state.x, state.y);
      return;
    }
  }

  function hover(x:Float, y:Float):Void
  {
    if (gallery != null)
    {
      gallery.hover(x, y);
      return;
    }
    if (picker != null)
    {
      picker.hover(x, y);
      return;
    }
    final button:Null<GameBananaButton> = focus.itemAt(x, y);
    hoveredSide = button;
    if (detailOpen)
    {
      detailsView.hover(x, y);
      return;
    }
    if (button == null) return;
    if (zone != Buttons || focus.current != button) GameBananaTheme.playMove();
    zone = Buttons;
    focus.focus(button);
  }

  function tap(x:Float, y:Float):Void
  {
    if (gallery != null)
    {
      gallery.tap(x, y);
      return;
    }
    if (picker != null)
    {
      picker.tap(x, y);
      return;
    }
    final button:Null<GameBananaButton> = focus.itemAt(x, y);
    if (button != null)
    {
      button.press();
      return;
    }
    if (detailOpen) detailsView.tap(x, y);
    else if (grid.visible && grid.mods.length == 0 && !grid.loading && hasMore && y > LIST_TOP) loadMore();
  }

  static function padPressed(button:FlxGamepadInputID):Bool
  {
    final pad:Null<FlxGamepad> = FlxG.gamepads.lastActive;
    return pad != null && pad.checkStatus(button, JUST_PRESSED);
  }

  function handleKeys():Void
  {
    if (GamepadSupport.usingGamepad != padHint) refreshHint();
    final direction:Null<FlxDirection> = pressedDirection();
    if (controls.BACK_P)
    {
      goBack();
      return;
    }
    if (gallery != null)
    {
      if (direction == LEFT) gallery.change(-1);
      if (direction == RIGHT) gallery.change(1);
      if (controls.ACCEPT_P) gallery.accept();
      return;
    }
    if (picker != null)
    {
      if (direction != null) picker.move(direction);
      if (controls.ACCEPT_P) picker.accept();
      return;
    }
    if (detailOpen)
    {
      if (FlxG.keys.justPressed.Q || padPressed(LEFT_SHOULDER)) detailsView.changePicture(-1);
      if (FlxG.keys.justPressed.E || padPressed(RIGHT_SHOULDER)) detailsView.changePicture(1);
      if (FlxG.keys.justPressed.PAGEDOWN || padPressed(RIGHT_STICK_DIGITAL_DOWN)) detailsView.scrollText(0.8);
      if (FlxG.keys.justPressed.PAGEUP || padPressed(RIGHT_STICK_DIGITAL_UP)) detailsView.scrollText(-0.8);
      if (FlxG.keys.justPressed.F || padPressed(X)) runAction('favorite');
      if (direction != null) detailsView.move(direction);
      if (controls.ACCEPT_P) detailsView.accept();
      return;
    }

    if (FlxG.keys.justPressed.Q || padPressed(LEFT_SHOULDER))
    {
      switchTab(tab - 1);
      return;
    }
    if (FlxG.keys.justPressed.E || padPressed(RIGHT_SHOULDER))
    {
      switchTab(tab + 1);
      return;
    }
    if (tab == BROWSE)
    {
      if (FlxG.keys.justPressed.SLASH || padPressed(Y) || FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.F)
      {
        openSearch();
        return;
      }
      if (query.length == 0 && FlxG.keys.justPressed.TAB)
      {
        pickSort();
        return;
      }
      if (query.length == 0 && FlxG.keys.justPressed.C)
      {
        pickCategory();
        return;
      }
    }

    if (zone == Buttons)
    {
      if (direction == DOWN && focus.current != null && barButtons().contains(focus.current)) enterList();
      else if (direction != null && focus.move(direction)) GameBananaTheme.playMove();
      if (controls.ACCEPT_P && focus.current != null) focus.current.press();
      return;
    }
    if (tab == DOWNLOADS)
    {
      if (direction != null) downloads.move(direction);
      if (controls.ACCEPT_P) downloads.accept();
      if (FlxG.keys.justPressed.DELETE) downloads.act(true);
      return;
    }
    if (direction != null) grid.move(direction);
    if (FlxG.keys.justPressed.PAGEDOWN || padPressed(RIGHT_STICK_DIGITAL_DOWN)) grid.page(1);
    if (FlxG.keys.justPressed.PAGEUP || padPressed(RIGHT_STICK_DIGITAL_UP)) grid.page(-1);
    if (controls.ACCEPT_P)
    {
      if (grid.mods.length > 0) grid.openSelected();
      else
        loadMore();
      return;
    }
    final mod:Null<GameBananaMod> = grid.current();
    if (mod == null) return;
    if (FlxG.keys.justPressed.F || padPressed(X)) toggleFavorite(mod);
    if (FlxG.keys.justPressed.I || padPressed(START)) installHere(mod);
  }

  override public function destroy():Void
  {
    ModInstallQueue.onChange.remove(onQueueChange);
    ModInstallQueue.onInstalled.remove(onQueueInstalled);
    #if FEATURE_AUTO_INSTALL
    AutoInstall.onChange.remove(autoChanged);
    #end
    requestId++;
    super.destroy();
    focus.destroy();
    thumbs.destroy();
  }
}
#end
