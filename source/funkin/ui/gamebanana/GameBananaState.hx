package funkin.ui.gamebanana;

#if (FEATURE_ONE_CLICK_INSTALL && sys)
import flixel.FlxSprite;
import flixel.effects.FlxBurst;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxMath;
import flixel.math.FlxRect;
import flixel.system.FlxAssets.FlxGraphicAsset;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import funkin.assets.Paths;
import funkin.audio.FunkinSound;
import funkin.input.Cursor;
import funkin.modding.install.ModInstallQueue;
import funkin.modding.install.ModInstaller.OneClickRequest;
import funkin.ui.AtlasText;
import funkin.ui.MusicBeatState;
import funkin.ui.gamebanana.GameBananaAPI;
import funkin.ui.online.OnlineTextInput;
import funkin.ui.transition.Transition;
import funkin.util.TouchUtil;
import funkin.util.mobile.DeviceSupport;
import openfl.display.BitmapData;

using StringTools;

typedef GameBananaCard =
{
  mod:GameBananaMod,
  group:FlxSpriteGroup,
  frame:FlxSprite,
  thumbnail:FlxSprite,
  badge:FlxText,
  barBack:FlxSprite,
  bar:FlxSprite,
  x:Float,
  y:Float,
  width:Int,
  height:Int
}

typedef GameBananaChip =
{
  id:String,
  back:FlxSprite,
  text:FlxText
}

typedef GameBananaAction =
{
  id:String,
  label:AtlasText
}

typedef GalleryItem =
{
  image:String,
  caption:String,
  url:Null<String>
}

class GameBananaState extends MusicBeatState
{
  static final ICONS:String = 'multi/images/gamebanana/';

  static final FONT:String = 'ui/fonts/VCR OSD Mono';

  static final YELLOW:FlxColor = 0xFFFFD232;

  static final COLUMNS:Int = 5;

  static final ROWS:Int = 3;

  static final GAP:Int = 14;

  static final MARGIN:Int = 28;

  static final GRID_TOP:Float = 184;

  static final GRID_BOTTOM:Float = 684;

  static final SWIPE_DISTANCE:Float = 120;

  static final TAB_BROWSE:Int = 0;

  static final TAB_FAVORITES:Int = 1;

  static final TAB_INSTALLED:Int = 2;

  static final TAB_UPDATES:Int = 3;

  static final TAB_QUEUE:Int = 4;

  static final TAB_NAMES:Array<String> = ['BROWSE', 'FAVORITES', 'INSTALLED', 'UPDATES', 'DOWNLOADS'];

  static final TAB_COLORS:Array<FlxColor> = [0xFFE0B13A, 0xFFE86F9A, 0xFF4FBF7A, 0xFFF08A3C, 0xFF4F8CF0];

  static final QUEUE_ROW_HEIGHT:Int = 70;

  static final QUEUE_ROWS:Int = 7;

  static final PREVIEW_X:Float = 40;

  static final PREVIEW_Y:Float = 130;

  static final PREVIEW_WIDTH:Int = 640;

  static final PREVIEW_HEIGHT:Int = 360;

  static final DESCRIPTION_Y:Float = 512;

  static final DESCRIPTION_HEIGHT:Int = 180;

  static final SIDE_X:Float = 720;

  static final SIDE_WIDTH:Int = 520;

  static var lastQuery:String = '';

  static var lastSort:GameBananaSort = Featured;

  static var lastCategory:Int = 0;

  static var lastPage:Int = 1;

  static var lastTab:Int = TAB_BROWSE;

  static var lastMature:Bool = false;

  public static function queryAssets(type:funkin.assets.Assets.AssetType):Array<funkin.assets.Paths.AssetPath>
  {
    return [];
  }

  var bg:FlxSprite;

  var tabText:AtlasText;

  var tabLeft:FlxSprite;

  var tabRight:FlxSprite;

  var queueInfo:FlxText;

  var statusText:FlxText;

  var hintText:FlxText;

  var chips:Array<GameBananaChip> = [];

  var chipGroup:FlxSpriteGroup;

  var gridGroup:FlxSpriteGroup;

  var cards:Array<GameBananaCard> = [];

  var queueGroup:FlxSpriteGroup;

  var detailGroup:FlxSpriteGroup;

  var preview:FlxSprite;

  var previewArrowLeft:FlxSprite;

  var previewArrowRight:FlxSprite;

  var previewCounter:FlxText;

  var descriptionText:FlxText;

  var nameText:FlxText;

  var statsText:FlxText;

  var fileText:FlxText;

  var actions:Array<GameBananaAction> = [];

  var actionIndex:Int = 0;

  var detailOpen:Bool = false;

  var previewImages:Array<String> = [];

  var previewIndex:Int = 0;

  var descriptionScroll:Float = 0;

  var fileIndex:Int = 0;

  var tab:Int = TAB_BROWSE;

  var page:Int = 1;

  var query:String = '';

  var sortMode:GameBananaSort = Featured;

  var category:Int = 0;

  var showMature:Bool = false;

  var tagIds:Array<Int> = [0];

  var tagNames:Array<String> = ['All'];

  var loadedMods:Array<GameBananaMod> = [];

  var totalResults:Int = 0;

  var hasMore:Bool = false;

  var loading:Bool = false;

  var requestId:Int = 0;

  var selectedIndex:Int = 0;

  var selected:Null<GameBananaMod> = null;

  var details:Null<GameBananaDetails> = null;

  var queueIndex:Int = 0;

  var queueDirty:Bool = true;

  var queueRefresh:Float = 0;

  var refreshedInstalled:Bool = false;

  var touchStartX:Float = 0;

  var touchStartY:Float = 0;

  var touchTime:Float = 0;

  var touchMoved:Bool = false;

  var touchHandled:Bool = true;

  var pointerX:Float = 0;

  var pointerY:Float = 0;

  var dragScroll:Float = 0;

  var gallery:Null<FlxSpriteGroup> = null;

  var galleryImage:Null<FlxSprite> = null;

  var galleryText:Null<FlxText> = null;

  var galleryItems:Array<GalleryItem> = [];

  var galleryIndex:Int = 0;

  var busy:Bool = false;

  var downloadIcon:FlxSprite;

  var downloadIconY:Float = 0;

  var downloadBarBack:FlxSprite;

  var downloadBar:FlxSprite;

  var burst:FlxBurst;

  var effects:FlxSpriteGroup;

  var shownProgress:Map<ModInstallTask, Float> = [];

  var lastStages:Map<ModInstallTask, ModInstallStage> = [];

  var queueBars:Array<{task:ModInstallTask, bar:FlxSprite}> = [];

  var animTime:Float = 0;

  override public function create():Void
  {
    super.create();
    persistentUpdate = false;

    query = lastQuery;
    sortMode = lastSort;
    category = lastCategory;
    page = lastPage;
    tab = lastTab;
    showMature = lastMature;

    bg = new FlxSprite().loadGraphic(Paths.image('ui/main-menu/menu-desat').toFlxGraphicAsset());
    bg.setGraphicSize(Std.int(FlxG.width * 1.1));
    bg.updateHitbox();
    bg.screenCenter();
    bg.scrollFactor.set();
    bg.color = TAB_COLORS[tab];
    add(bg);

    final shade:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0x55000000);
    shade.scrollFactor.set();
    add(shade);

    gridGroup = new FlxSpriteGroup();
    add(gridGroup);
    queueGroup = new FlxSpriteGroup();
    add(queueGroup);

    buildHeader();
    buildDetails();

    effects = new FlxSpriteGroup();
    effects.scrollFactor.set();
    add(effects);
    burst = new FlxBurst(120);
    add(burst);

    for (task in ModInstallQueue.tasks)
    {
      lastStages.set(task, task.stage);
      shownProgress.set(task, task.progress);
    }

    if (FlxG.sound.music == null || !FlxG.sound.music.playing)
    {
      FunkinSound.playMusic('ui/main-menu/freaky-menu/freaky-menu', {
        overrideExisting: true,
        restartTrack: false,
        persist: true
      });
    }

    #if FEATURE_TOUCH_CONTROLS
    addBackButton(FlxG.width - 230, FlxG.height - 160, FlxColor.WHITE, goBack, 0.5);
    #end

    Cursor.show();

    GameBananaAPI.categories(tags ->
    {
      if (destroyed) return;
      if (tabText == null) return;
      for (tag in tags)
      {
        tagIds.push(tag.id);
        tagNames.push(tag.name);
      }
      buildChips();
    });

    ModInstallQueue.onChange.add(onQueueChange);
    ModInstallQueue.onInstalled.add(onQueueInstalled);

    switchTab(tab, true);
    if (!DeviceSupport.online) setStatus('No internet connection, showing saved pages.');
  }

  function icon(name:String):FlxGraphicAsset
  {
    return Paths.file(ICONS + name, 'png').toFlxGraphicAsset();
  }

  function makeText(x:Float, y:Float, width:Float, size:Int, color:FlxColor = FlxColor.WHITE, align:FlxTextAlign = LEFT):FlxText
  {
    final text:FlxText = new FlxText(x, y, width, '', size);
    text.setFormat(Paths.font(FONT), size, color, align, OUTLINE, FlxColor.BLACK);
    text.borderSize = size >= 18 ? 2 : 1;
    text.scrollFactor.set();
    return text;
  }

  function makeSelector(flipped:Bool):FlxSprite
  {
    final arrow:FlxSprite = new FlxSprite();
    arrow.frames = Paths.getSparrowAtlas('ui/freeplay/interface/difficulty-selector');
    arrow.animation.addByPrefix('shine', 'arrow pointer loop', 24);
    arrow.animation.play('shine');
    arrow.flipX = flipped;
    arrow.scrollFactor.set();
    return arrow;
  }

  function buildHeader():Void
  {
    final band:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, 112, 0xAA000000);
    band.scrollFactor.set();
    add(band);

    final logo:FlxSprite = new FlxSprite(22, 16).loadGraphic(icon('button'));
    logo.setGraphicSize(195);
    logo.updateHitbox();
    logo.antialiasing = true;
    logo.scrollFactor.set();
    add(logo);

    tabText = new AtlasText(0, 24, TAB_NAMES[tab], AtlasFont.BOLD);
    tabText.scrollFactor.set();
    add(tabText);

    tabLeft = makeSelector(false);
    add(tabLeft);
    tabRight = makeSelector(true);
    add(tabRight);

    queueInfo = makeText(FlxG.width - 352, 22, 280, 18, FlxColor.WHITE, RIGHT);
    add(queueInfo);

    downloadIcon = new FlxSprite(0, 0).loadGraphic(icon('download'));
    downloadIcon.setGraphicSize(44, 44);
    downloadIcon.updateHitbox();
    downloadIcon.antialiasing = true;
    downloadIcon.scrollFactor.set();
    downloadIcon.setPosition(FlxG.width - 64, 16);
    downloadIconY = downloadIcon.y;
    add(downloadIcon);

    downloadBarBack = new FlxSprite(FlxG.width - 66, 66).makeGraphic(48, 6, 0xFF000000);
    downloadBarBack.scrollFactor.set();
    add(downloadBarBack);
    downloadBar = new FlxSprite(downloadBarBack.x, downloadBarBack.y).makeGraphic(48, 6, 0xFF5CC8FF);
    downloadBar.origin.set(0, 0);
    downloadBar.scrollFactor.set();
    add(downloadBar);

    statusText = makeText(FlxG.width - 420, 70, 400, 16, 0xFFFFE08A, RIGHT);
    add(statusText);

    chipGroup = new FlxSpriteGroup();
    add(chipGroup);

    hintText = makeText(MARGIN, FlxG.height - 30, FlxG.width - MARGIN * 2, 14, 0xFFDDDDDD, CENTER);
    add(hintText);

    layoutTab();
  }

  function layoutTab():Void
  {
    tabText.text = TAB_NAMES[tab];
    final center:Float = FlxG.width / 2 + 40;
    tabText.x = center - tabText.width / 2;
    tabLeft.setPosition(tabText.x - tabLeft.width - 18, 12);
    tabRight.setPosition(tabText.x + tabText.width + 18, 12);
  }

  function chipLabel(id:String):String
  {
    return switch (id)
    {
      case 'search': query.length > 0 ? 'SEARCH: ${query.length > 18 ? query.substr(0, 17) + '~' : query}' : 'SEARCH';
      case 'sort': 'SORT: ${GameBananaAPI.sortName(sortMode)}';
      case 'tag':
        final name:String = tagNames[Std.int(Math.max(0, tagIds.indexOf(category)))] ?? 'All';
        'TAG: ${name.length > 16 ? name.substr(0, 15) + '~' : name}';
      case 'mature': '18+: ${showMature ? 'ON' : 'OFF'}';
      case 'page': '< PAGE $page${totalPages() > 0 ? '/' + totalPages() : ''} >';
      case 'clear': 'CLEAR FINISHED';
      case 'cancel': 'CANCEL ALL';
      case 'retry': 'RETRY FAILED';
      default: id.toUpperCase();
    }
  }

  function totalPages():Int
  {
    if (tab == TAB_BROWSE) return totalResults > 0 ? Math.ceil(totalResults / GameBananaAPI.PER_PAGE) : 0;
    return Std.int(Math.max(1, Math.ceil(totalResults / (COLUMNS * ROWS))));
  }

  function buildChips():Void
  {
    for (sprite in chipGroup.members.copy())
      if (sprite != null) sprite.destroy();
    chipGroup.clear();
    chips = [];
    final ids:Array<String> = if (detailOpen) [] else if (tab == TAB_QUEUE) ['clear', 'retry', 'cancel'] else if (tab == TAB_BROWSE) ['search', 'sort', 'tag', 'mature', 'page'] else ['mature', 'page'];
    var x:Float = MARGIN;
    for (id in ids)
    {
      final text:FlxText = makeText(x + 12, 132, 0, 20);
      text.text = chipLabel(id);
      final back:FlxSprite = new FlxSprite(x, 124).makeGraphic(Std.int(text.width + 24), 40, 0xB0000000);
      back.scrollFactor.set();
      chipGroup.add(back);
      chipGroup.add(text);
      chips.push({id: id, back: back, text: text});
      x += back.width + 10;
    }
  }

  function refreshChips():Void
  {
    buildChips();
  }

  function setStatus(text:String):Void
  {
    statusText.text = text;
  }

  function updateHint():Void
  {
    #if mobile
    hintText.text = detailOpen ? 'Tap an option. Tap the picture sides to see more.' : (tab == TAB_QUEUE ? 'Tap a download to cancel or retry it.' : 'Tap a mod, tap it again to open it. Swipe to change pages, hold to favorite.');
    #else
    hintText.text = detailOpen ? 'UP/DOWN choose  ENTER confirm  LEFT/RIGHT file  Z/X pictures  G gallery  ESC back' : (tab == TAB_QUEUE ? 'UP/DOWN choose  ENTER cancel or retry  DELETE remove  Q/E tabs  ESC back' : 'ARROWS select  ENTER open  Q/E tabs  [ ] pages  / search  TAB sort  T tag  F favorite  ESC back');
    #end
  }

  function updateQueueInfo():Void
  {
    final pending:Int = ModInstallQueue.pending();
    var running:Null<ModInstallTask> = null;
    for (task in ModInstallQueue.tasks)
      if (task.running) running = task;
    if (running != null) queueInfo.text = '${running.name.length > 22 ? running.name.substr(0, 21) + '~' : running.name}\n${running.message}${pending > 1 ? '  +${pending - 1}' : ''}';
    else
      queueInfo.text = pending > 0 ? '$pending waiting' : '';
  }

  function switchTab(next:Int, initial:Bool = false):Void
  {
    final count:Int = TAB_NAMES.length;
    tab = ((next % count) + count) % count;
    lastTab = tab;
    layoutTab();
    FlxTween.cancelTweensOf(bg);
    FlxTween.color(bg, initial ? 0.01 : 0.4, bg.color, TAB_COLORS[tab]);
    if (!initial)
    {
      FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), 0.6);
      DeviceSupport.haptic(TICK);
      page = 1;
    }
    selectedIndex = 0;
    queueIndex = 0;
    gridGroup.visible = tab != TAB_QUEUE;
    queueGroup.visible = tab == TAB_QUEUE;
    if (tab == TAB_QUEUE)
    {
      clearCards();
      queueDirty = true;
      setStatus('${ModInstallQueue.tasks.length} in the list');
      buildChips();
      buildQueue();
    }
    else
      load();
    updateHint();
  }

  function load():Void
  {
    final current:Int = ++requestId;
    lastQuery = query;
    lastSort = sortMode;
    lastCategory = category;
    lastPage = page;
    lastMature = showMature;
    GameBananaAPI.cancelImages();
    buildChips();

    if (tab != TAB_BROWSE)
    {
      if (tab != TAB_FAVORITES) refreshInstalled();
      final all:Array<GameBananaMod> = switch (tab)
      {
        case 1: GameBananaLibrary.favorites();
        case 3: GameBananaLibrary.updatesAvailable();
        default: GameBananaLibrary.installed();
      };
      final perPage:Int = COLUMNS * ROWS;
      totalResults = all.length;
      if ((page - 1) * perPage >= all.length && page > 1) page = Std.int(Math.max(1, Math.ceil(all.length / perPage)));
      loadedMods = all.slice((page - 1) * perPage, page * perPage);
      hasMore = page * perPage < all.length;
      loading = false;
      setStatus(all.length == 0 ? (tab == TAB_FAVORITES ? 'Hold a mod or press F to favorite it.' : (tab == TAB_UPDATES ? 'Everything is up to date.' : 'Mods you install from here show up here.')) : '${all.length} saved');
      buildChips();
      buildCards();
      return;
    }

    loading = true;
    setStatus('Loading page $page...');
    clearCards();
    final onPage = (result:GameBananaPage) ->
    {
      if (destroyed) return;
      if (current != requestId) return;
      loading = false;
      loadedMods = result.mods;
      totalResults = result.total;
      hasMore = !result.complete || page * GameBananaAPI.PER_PAGE < result.total;
      if (result.mods.length < GameBananaAPI.PER_PAGE && result.complete) hasMore = false;
      setStatus(result.mods.length == 0 ? 'Nothing found here.' : (result.total > 0 ? '${GameBananaAPI.formatCount(result.total)} mods' : GameBananaAPI.sortName(sortMode)));
      buildChips();
      buildCards();
      if (hasMore) GameBananaAPI.prefetchPage(page + 1, sortMode, category, query);
      for (index in 0...Std.int(Math.min(4, result.mods.length)))
        GameBananaAPI.prefetchDetails(result.mods[index].id);
    };
    final onError = (reason:String) ->
    {
      if (destroyed) return;
      if (current != requestId) return;
      loading = false;
      setStatus(DeviceSupport.online ? reason : 'No internet connection.');
      loadedMods = [];
      buildCards();
    };
    if (query.length > 0) GameBananaAPI.search(query, page, onPage, onError);
    else
      GameBananaAPI.browse(page, sortMode, category, onPage, onError);
  }

  function refreshInstalled():Void
  {
    if (refreshedInstalled) return;
    refreshedInstalled = true;
    final mods:Array<GameBananaMod> = GameBananaLibrary.installed();
    var remaining:Int = mods.length;
    for (mod in mods)
    {
      GameBananaAPI.details(mod.id, result ->
      {
        if (destroyed) return;
        GameBananaLibrary.refresh(result);
        remaining--;
        if (remaining == 0 && (tab == TAB_INSTALLED || tab == TAB_UPDATES) && !detailOpen) load();
      }, _ -> remaining--);
    }
  }

  function visibleMods():Array<GameBananaMod>
  {
    return [for (mod in loadedMods) if (showMature || !mod.mature) mod];
  }

  function clearCards():Void
  {
    for (sprite in gridGroup.members.copy())
      if (sprite != null) sprite.destroy();
    gridGroup.clear();
    cards = [];
  }

  function buildCards():Void
  {
    clearCards();
    final mods:Array<GameBananaMod> = visibleMods();
    final areaWidth:Float = FlxG.width - MARGIN * 2;
    final areaHeight:Float = GRID_BOTTOM - GRID_TOP;
    final cardWidth:Int = Std.int((areaWidth - GAP * (COLUMNS - 1)) / COLUMNS);
    final cardHeight:Int = Std.int((areaHeight - GAP * (ROWS - 1)) / ROWS);
    final current:Int = requestId;

    for (index in 0...Std.int(Math.min(mods.length, COLUMNS * ROWS)))
    {
      final mod:GameBananaMod = mods[index];
      final x:Float = MARGIN + (index % COLUMNS) * (cardWidth + GAP);
      final y:Float = GRID_TOP + Std.int(index / COLUMNS) * (cardHeight + GAP);
      final group:FlxSpriteGroup = new FlxSpriteGroup(x, y);
      group.scrollFactor.set();

      final frame:FlxSprite = new FlxSprite(-4, -4).makeGraphic(cardWidth + 8, cardHeight + 8, YELLOW);
      frame.visible = false;
      group.add(frame);

      group.add(new FlxSprite(0, 0).makeGraphic(cardWidth, cardHeight, 0xF0161616));

      final thumbnail:FlxSprite = new FlxSprite(0, 0).loadGraphic(icon('no-preview'));
      group.add(thumbnail);
      coverThumbnail(thumbnail, x, y, cardWidth, cardHeight - 44);

      group.add(new FlxSprite(0, cardHeight - 44).makeGraphic(cardWidth, 44, 0xE0000000));

      final title:FlxText = makeText(6, cardHeight - 42, cardWidth - 12, 14);
      title.text = mod.name;
      if (title.textField.numLines > 1)
      {
        var shortened:String = mod.name;
        while (shortened.length > 4 && title.textField.numLines > 1)
        {
          shortened = shortened.substr(0, shortened.length - 2);
          title.text = shortened.trim() + '...';
        }
      }
      group.add(title);

      final like:FlxSprite = new FlxSprite(6, cardHeight - 21).loadGraphic(icon('like'));
      like.setGraphicSize(16, 16);
      like.updateHitbox();
      group.add(like);
      final author:FlxText = makeText(26, cardHeight - 22, cardWidth - 32, 12, 0xFFFFE08A);
      author.text = '${GameBananaAPI.formatCount(mod.likes)}  ${mod.author}';
      group.add(author);

      if (mod.mature)
      {
        final badge:FlxSprite = new FlxSprite(cardWidth - 30, 4).loadGraphic(icon('mature'));
        badge.setGraphicSize(26, 26);
        badge.updateHitbox();
        group.add(badge);
      }
      if (GameBananaLibrary.isFavorite(mod.id))
      {
        final star:FlxText = makeText(cardWidth - 26, cardHeight - 72, 0, 24, YELLOW);
        star.text = '*';
        group.add(star);
      }

      final badge:FlxText = makeText(6, 6, 0, 12);
      group.add(badge);
      final barBack:FlxSprite = new FlxSprite(0, cardHeight - 50).makeGraphic(cardWidth, 6, 0xFF000000);
      group.add(barBack);
      final bar:FlxSprite = new FlxSprite(0, cardHeight - 50).makeGraphic(cardWidth, 6, 0xFF5CC8FF);
      bar.origin.set(0, 0);
      group.add(bar);

      gridGroup.add(group);
      final card:GameBananaCard = {
        mod: mod,
        group: group,
        frame: frame,
        thumbnail: thumbnail,
        badge: badge,
        barBack: barBack,
        bar: bar,
        x: x,
        y: y,
        width: cardWidth,
        height: cardHeight
      };
      cards.push(card);
      updateCardStatus(card);

      group.alpha = 0;
      group.y = y + 20;
      FlxTween.tween(group, {alpha: 1, y: y}, 0.25, {ease: FlxEase.quartOut, startDelay: index * 0.02});

      if (mod.thumbnail != null)
      {
        GameBananaAPI.image(mod.thumbnail, bytes ->
        {
          if (destroyed) return;
          if (current != requestId || !cards.contains(card)) return;
          try
          {
            final bitmap:Null<BitmapData> = BitmapData.fromBytes(bytes);
            if (bitmap == null) return;
            thumbnail.loadGraphic(bitmap);
            coverThumbnail(thumbnail, card.x, group.y, cardWidth, cardHeight - 44);
          }
          catch (e:Dynamic) {}
        });
      }
    }

    if (cards.length == 0 && !loading)
    {
      final empty:AtlasText = new AtlasText(0, 360, tab == TAB_BROWSE ? 'NO MODS HERE' : 'NOTHING YET', AtlasFont.BOLD);
      empty.scrollFactor.set();
      empty.screenCenter(X);
      empty.alpha = 0.7;
      gridGroup.add(empty);
    }

    selectedIndex = Std.int(FlxMath.bound(selectedIndex, 0, Math.max(0, cards.length - 1)));
    highlight(selectedIndex, false);
  }

  function coverThumbnail(sprite:FlxSprite, x:Float, y:Float, width:Int, height:Int):Void
  {
    final scale:Float = Math.max(width / sprite.frameWidth, height / sprite.frameHeight);
    final visibleWidth:Float = width / scale;
    final visibleHeight:Float = height / scale;
    sprite.clipRect = FlxRect.get((sprite.frameWidth - visibleWidth) / 2, (sprite.frameHeight - visibleHeight) / 2, visibleWidth, visibleHeight);
    sprite.scale.set(scale, scale);
    sprite.updateHitbox();
    sprite.x = x + (width - sprite.width) / 2;
    sprite.y = y + (height - sprite.height) / 2;
    sprite.antialiasing = true;
  }

  function containThumbnail(sprite:FlxSprite, x:Float, y:Float, width:Int, height:Int):Void
  {
    sprite.clipRect = null;
    final scale:Float = Math.min(width / sprite.frameWidth, height / sprite.frameHeight);
    sprite.scale.set(scale, scale);
    sprite.updateHitbox();
    sprite.x = x + (width - sprite.width) / 2;
    sprite.y = y + (height - sprite.height) / 2;
    sprite.antialiasing = true;
  }

  function updateCardStatus(card:GameBananaCard):Void
  {
    final task:Null<ModInstallTask> = ModInstallQueue.forGameBanana(card.mod.id);
    var label:String = '';
    var color:FlxColor = FlxColor.WHITE;
    var progress:Float = -1;
    if (task != null && !task.finished)
    {
      label = task.stage == Waiting ? 'QUEUED' : (task.stage == LookingUp ? 'STARTING' : '${task.stage == Installing ? 'INSTALLING' : 'DOWNLOADING'} ${Math.round(task.progress * 100)}%');
      color = 0xFF5CC8FF;
      progress = task.progress;
    }
    else if (task != null && task.stage == Failed)
    {
      label = 'FAILED';
      color = 0xFFFF6B6B;
    }
    else if (GameBananaLibrary.hasUpdate(card.mod))
    {
      label = 'UPDATE';
      color = YELLOW;
    }
    else if (GameBananaLibrary.isInstalled(card.mod.id) || GameBananaLibrary.linkedFolders(card.mod.id).length > 0)
    {
      label = 'INSTALLED';
      color = 0xFF7CFF9A;
    }
    card.badge.text = label;
    card.badge.color = color;
    card.badge.visible = label.length > 0;
    card.barBack.visible = progress >= 0;
    card.bar.visible = progress >= 0;
    card.bar.scale.x = Math.max(0.001, progress);
  }

  function highlight(index:Int, sound:Bool = true):Void
  {
    if (cards.length == 0) return;
    index = Std.int(FlxMath.bound(index, 0, cards.length - 1));
    final changed:Bool = index != selectedIndex;
    selectedIndex = index;
    for (i in 0...cards.length)
    {
      final card:GameBananaCard = cards[i];
      card.frame.visible = i == index;
      FlxTween.cancelTweensOf(card.group, ['y']);
      FlxTween.tween(card.group, {y: card.y - (i == index ? 6 : 0)}, 0.12, {ease: FlxEase.quadOut});
    }
    if (sound && changed)
    {
      FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), 0.4);
      DeviceSupport.haptic(TICK);
    }
    if (index + 1 < cards.length) GameBananaAPI.prefetchDetails(cards[index + 1].mod.id);
  }

  function moveSelection(dx:Int, dy:Int):Void
  {
    if (cards.length == 0)
    {
      if (dx != 0) changePage(dx);
      return;
    }
    final column:Int = selectedIndex % COLUMNS;
    if (dx > 0 && (column == COLUMNS - 1 || selectedIndex == cards.length - 1))
    {
      if (hasMore)
      {
        selectedIndex = selectedIndex - column;
        changePage(1);
      }
      return;
    }
    if (dx < 0 && column == 0)
    {
      if (page > 1)
      {
        selectedIndex = selectedIndex + COLUMNS - 1;
        changePage(-1);
      }
      return;
    }
    var next:Int = selectedIndex + dx + dy * COLUMNS;
    if (next < 0 || next >= cards.length) next = dy != 0 ? selectedIndex : Std.int(FlxMath.bound(next, 0, cards.length - 1));
    highlight(next);
  }

  function changePage(delta:Int):Void
  {
    if (delta > 0 && !hasMore) return;
    if (delta < 0 && page <= 1) return;
    page += delta;
    DeviceSupport.haptic(TICK);
    FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), 0.6);
    load();
  }

  function runSearch(text:String):Void
  {
    query = text.trim();
    tab = TAB_BROWSE;
    page = 1;
    selectedIndex = 0;
    switchTab(TAB_BROWSE, true);
  }

  function openSearch():Void
  {
    if (busy) return;
    busy = true;
    openSubState(new OnlineTextInput('SEARCH', query, result ->
    {
      busy = false;
      if (result != null) runSearch(result);
    }, 60));
  }

  function cycleSort(delta:Int):Void
  {
    final sorts:Array<GameBananaSort> = GameBananaAPI.allSorts();
    final index:Int = sorts.indexOf(sortMode);
    sortMode = sorts[((index + delta) % sorts.length + sorts.length) % sorts.length];
    query = '';
    page = 1;
    load();
  }

  function cycleTag(delta:Int):Void
  {
    final index:Int = Std.int(Math.max(0, tagIds.indexOf(category)));
    category = tagIds[((index + delta) % tagIds.length + tagIds.length) % tagIds.length];
    query = '';
    page = 1;
    load();
  }

  function toggleMature():Void
  {
    showMature = !showMature;
    lastMature = showMature;
    buildChips();
    buildCards();
  }

  function pressChip(id:String, delta:Int = 1):Void
  {
    FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), 0.5);
    switch (id)
    {
      case 'search':
        openSearch();
      case 'sort':
        cycleSort(delta);
      case 'tag':
        cycleTag(delta);
      case 'mature':
        toggleMature();
      case 'page':
        changePage(delta);
      case 'clear':
        ModInstallQueue.clearFinished();
        queueIndex = 0;
      case 'cancel':
        ModInstallQueue.cancelAll();
      case 'retry':
        for (task in ModInstallQueue.tasks)
          if (task.stage == Failed || task.stage == Cancelled) ModInstallQueue.retry(task);
      default:
    }
  }

  function buildQueue():Void
  {
    for (sprite in queueGroup.members.copy())
      if (sprite != null) sprite.destroy();
    queueGroup.clear();
    queueBars = [];
    final tasks:Array<ModInstallTask> = ModInstallQueue.tasks;
    if (tasks.length == 0)
    {
      final empty:AtlasText = new AtlasText(0, 330, 'NO DOWNLOADS', AtlasFont.BOLD);
      empty.scrollFactor.set();
      empty.screenCenter(X);
      empty.alpha = 0.7;
      queueGroup.add(empty);
      return;
    }
    queueIndex = Std.int(FlxMath.bound(queueIndex, 0, tasks.length - 1));
    final first:Int = Std.int(FlxMath.bound(queueIndex - Std.int(QUEUE_ROWS / 2), 0, Math.max(0, tasks.length - QUEUE_ROWS)));
    final width:Int = FlxG.width - MARGIN * 2;
    for (row in 0...Std.int(Math.min(QUEUE_ROWS, tasks.length - first)))
    {
      final index:Int = first + row;
      final task:ModInstallTask = tasks[index];
      final y:Float = GRID_TOP + row * QUEUE_ROW_HEIGHT;
      final active:Bool = index == queueIndex;
      final back:FlxSprite = new FlxSprite(MARGIN, y).makeGraphic(width, QUEUE_ROW_HEIGHT - 8, active ? 0xE0302810 : 0xC0101010);
      back.scrollFactor.set();
      queueGroup.add(back);
      if (active)
      {
        final edge:FlxSprite = new FlxSprite(MARGIN, y).makeGraphic(6, QUEUE_ROW_HEIGHT - 8, YELLOW);
        edge.scrollFactor.set();
        queueGroup.add(edge);
      }
      final name:FlxText = makeText(MARGIN + 18, y + 6, width * 0.55, 20);
      name.text = '${task.requirement ? '[needed] ' : ''}${task.name}';
      queueGroup.add(name);
      final message:FlxText = makeText(MARGIN + 18, y + 34, width * 0.6, 14, stageColor(task.stage));
      message.text = task.message;
      queueGroup.add(message);
      final right:FlxText = makeText(MARGIN + width * 0.6, y + 8, width * 0.4 - 18, 16, 0xFFDDDDDD, RIGHT);
      final parts:Array<String> = [];
      if (task.total > 0) parts.push('${GameBananaAPI.formatSize(task.loaded)} / ${GameBananaAPI.formatSize(task.total)}');
      if (task.stage == Downloading && task.speed > 0) parts.push('${GameBananaAPI.formatSize(task.speed)}/s');
      final eta:String = task.estimate();
      if (eta.length > 0) parts.push(eta);
      right.text = parts.join('  ');
      queueGroup.add(right);
      if (task.running || task.stage == Done)
      {
        final barBack:FlxSprite = new FlxSprite(MARGIN + width * 0.6, y + 38).makeGraphic(Std.int(width * 0.4 - 18), 10, 0xFF000000);
        barBack.scrollFactor.set();
        queueGroup.add(barBack);
        final bar:FlxSprite = new FlxSprite(barBack.x, barBack.y).makeGraphic(Std.int(barBack.width), 10, stageColor(task.stage));
        bar.origin.set(0, 0);
        bar.scale.x = Math.max(0.001, shownProgress.get(task) ?? task.progress);
        bar.scrollFactor.set();
        queueGroup.add(bar);
        queueBars.push({task: task, bar: bar});
      }
    }
    updateQueueInfo();
  }

  function stageColor(stage:ModInstallStage):FlxColor
  {
    return switch (stage)
    {
      case Done: 0xFF7CFF9A;
      case Failed: 0xFFFF6B6B;
      case Cancelled: 0xFFAAAAAA;
      case Waiting: 0xFFFFE08A;
      default: 0xFF5CC8FF;
    }
  }

  function queueAction(remove:Bool):Void
  {
    final task:Null<ModInstallTask> = ModInstallQueue.tasks[queueIndex];
    if (task == null) return;
    if (remove) ModInstallQueue.remove(task);
    else if (task.finished) ModInstallQueue.retry(task);
    else
      ModInstallQueue.cancel(task);
    FunkinSound.playOnce(Paths.sound(remove || !task.finished ? 'ui/main-menu/cancel-menu' : 'ui/main-menu/confirm-menu').toFlxSoundAsset(), 0.6);
    DeviceSupport.haptic(TAP);
  }

  function onQueueChange(task:Null<ModInstallTask>):Void
  {
    queueDirty = true;
    if (task == null || destroyed) return;
    final previous:Null<ModInstallStage> = lastStages.get(task);
    lastStages.set(task, task.stage);
    if (previous == task.stage) return;
    switch (task.stage)
    {
      case Failed:
        downloadFailed(task);
      case Downloading if (previous == LookingUp):
        FlxTween.punch(downloadIcon, 0.2, 0.3);
      case Waiting if (previous == null):
        shownProgress.set(task, 0);
      default:
    }
  }

  function onQueueInstalled(task:ModInstallTask):Void
  {
    if (destroyed) return;
    queueDirty = true;
    FunkinSound.playOnce(Paths.sound('ui/main-menu/confirm-menu').toFlxSoundAsset(), 0.5);
    setStatus('${task.message} ${task.name}');
    if (detailOpen) refreshActions();
    downloadFinished(task);
  }

  function iconCenterX():Float
  {
    return downloadIcon.x + downloadIcon.width / 2;
  }

  function iconCenterY():Float
  {
    return downloadIconY + downloadIcon.height / 2;
  }

  function popText(text:String, color:FlxColor):Void
  {
    final label:FlxText = makeText(FlxG.width - 330, downloadIconY + 50, 310, 22, color, RIGHT);
    label.text = text;
    effects.add(label);
    FlxTween.punch(label, 0.35, 0.4);
    FlxTween.tween(label, {y: label.y + 24, alpha: 0}, 0.6, {
      startDelay: 1.1,
      ease: FlxEase.quadIn,
      owner: label,
      onComplete: _ ->
      {
        effects.remove(label, true);
        label.destroy();
      }
    });
  }

  function downloadFinished(task:ModInstallTask):Void
  {
    shownProgress.set(task, 1);
    FlxTween.cancelTweensOf(downloadIcon, ['color']);
    FlxTween.color(downloadIcon, 0.8, 0xFF7CFF9A, FlxColor.WHITE, {owner: downloadIcon});
    FlxTween.punch(downloadIcon, 0.45, 0.5);
    burst.burst(iconCenterX(), iconCenterY(), 26, [YELLOW, 0xFF7CFF9A, FlxColor.WHITE, 0xFF5CC8FF], 330, 0.9, 9);
    DeviceSupport.haptic(CONFIRM);
    popText(task.replace.length > 0 ? 'UPDATED!' : 'INSTALLED!', 0xFF7CFF9A);
    for (card in cards)
    {
      if (card.mod.id != task.gameBananaId) continue;
      card.frame.color = 0xFF7CFF9A;
      card.frame.visible = true;
      FlxTween.punch(card.badge, 0.5, 0.45);
      burst.burst(card.x + card.width / 2, card.y + card.height / 2, 16, [YELLOW, 0xFF7CFF9A, FlxColor.WHITE], 240, 0.7, 7);
      final frame:FlxSprite = card.frame;
      new flixel.util.FlxTimer().start(0.6, _ ->
      {
        if (frame.destroyed) return;
        frame.color = FlxColor.WHITE;
        frame.visible = cards.indexOf(card) == selectedIndex;
      }).setOwner(frame);
    }
  }

  function downloadFailed(task:ModInstallTask):Void
  {
    FlxTween.cancelTweensOf(downloadIcon, ['color']);
    FlxTween.color(downloadIcon, 0.9, 0xFFFF6B6B, FlxColor.WHITE, {owner: downloadIcon});
    FlxTween.shake(downloadIcon, 0.12, 0.35, flixel.util.FlxAxes.X, {owner: downloadIcon});
    DeviceSupport.haptic(TICK);
    popText('FAILED', 0xFFFF6B6B);
  }

  function flyToDownloads():Void
  {
    if (preview == null || preview.graphic == null) return;
    final ghost:FlxSprite = new FlxSprite(preview.x, preview.y).loadGraphic(preview.graphic);
    ghost.scale.set(preview.scale.x, preview.scale.y);
    ghost.updateHitbox();
    ghost.setPosition(preview.x, preview.y);
    ghost.antialiasing = true;
    ghost.scrollFactor.set();
    effects.add(ghost);
    final endScale:Float = Math.max(0.05, 40 / Math.max(1, ghost.width));
    final targetX:Float = iconCenterX() - ghost.width / 2;
    final targetY:Float = iconCenterY() - ghost.height / 2;
    FlxTween.flyTo(ghost, targetX, targetY, 0.65, endScale, 160, 0.6, {
      onComplete: _ ->
      {
        effects.remove(ghost, true);
        ghost.destroy();
        if (destroyed) return;
        FlxTween.punch(downloadIcon, 0.4, 0.4);
        burst.burst(iconCenterX(), iconCenterY(), 10, [YELLOW, FlxColor.WHITE], 200, 0.5, 6);
      }
    });
  }

  function animateDownloads(elapsed:Float):Void
  {
    animTime += elapsed;
    var running:Null<ModInstallTask> = null;
    var pending:Int = 0;
    for (task in ModInstallQueue.tasks)
    {
      final target:Float = task.stage == Done ? 1 : task.progress;
      final current:Float = shownProgress.get(task) ?? target;
      shownProgress.set(task, target < current ? target : current + (target - current) * Math.min(1, elapsed * 8));
      if (task.running) running = task;
      if (!task.finished) pending++;
    }

    final active:Bool = pending > 0;
    final iconAlpha:Float = active ? 1 : 0.45;
    downloadIcon.alpha += (iconAlpha - downloadIcon.alpha) * Math.min(1, elapsed * 6);
    if (running != null && running.stage == Downloading) downloadIcon.y = downloadIconY + Math.sin(animTime * 7) * 4;
    else
      downloadIcon.y += (downloadIconY - downloadIcon.y) * Math.min(1, elapsed * 10);
    if (running != null && (running.stage == LookingUp || running.stage == Installing)) downloadIcon.angle = Math.sin(animTime * 10) * 12;
    else
      downloadIcon.angle *= Math.max(0, 1 - elapsed * 10);

    downloadBarBack.visible = running != null;
    downloadBar.visible = running != null;
    if (running != null)
    {
      downloadBar.scale.x = Math.max(0.001, shownProgress.get(running) ?? running.progress);
      downloadBar.color = stageColor(running.stage);
      downloadBar.alpha = 0.75 + Math.sin(animTime * 6) * 0.25;
    }

    for (card in cards)
    {
      if (!card.bar.visible) continue;
      final task:Null<ModInstallTask> = ModInstallQueue.forGameBanana(card.mod.id);
      if (task == null) continue;
      card.bar.scale.x = Math.max(0.001, shownProgress.get(task) ?? task.progress);
      card.bar.alpha = 0.75 + Math.sin(animTime * 6 + card.x * 0.01) * 0.25;
      card.badge.alpha = task.running ? 0.7 + Math.sin(animTime * 5) * 0.3 : 1;
    }

    for (entry in queueBars)
    {
      if (entry.bar.destroyed) continue;
      entry.bar.scale.x = Math.max(0.001, shownProgress.get(entry.task) ?? entry.task.progress);
      if (entry.task.running) entry.bar.alpha = 0.75 + Math.sin(animTime * 6) * 0.25;
    }
  }

  function flushQueue(elapsed:Float):Void
  {
    queueRefresh -= elapsed;
    if (!queueDirty || queueRefresh > 0) return;
    queueDirty = false;
    queueRefresh = 0.1;
    updateQueueInfo();
    for (card in cards)
      updateCardStatus(card);
    if (tab == TAB_QUEUE && !detailOpen) buildQueue();
    if (detailOpen) refreshInstallLabel();
  }

  function buildDetails():Void
  {
    detailGroup = new FlxSpriteGroup();
    detailGroup.scrollFactor.set();
    detailGroup.visible = false;
    add(detailGroup);

    final previewBack:FlxSprite = new FlxSprite(PREVIEW_X - 6, PREVIEW_Y - 6).makeGraphic(PREVIEW_WIDTH + 12, PREVIEW_HEIGHT + 12, 0xE0000000);
    detailGroup.add(previewBack);
    preview = new FlxSprite(PREVIEW_X, PREVIEW_Y).loadGraphic(icon('no-preview'));
    detailGroup.add(preview);
    previewArrowLeft = makeSelector(false);
    previewArrowLeft.scale.set(0.6, 0.6);
    previewArrowLeft.updateHitbox();
    previewArrowLeft.setPosition(PREVIEW_X + 8, PREVIEW_Y + PREVIEW_HEIGHT / 2 - previewArrowLeft.height / 2);
    detailGroup.add(previewArrowLeft);
    previewArrowRight = makeSelector(true);
    previewArrowRight.scale.set(0.6, 0.6);
    previewArrowRight.updateHitbox();
    previewArrowRight.setPosition(PREVIEW_X + PREVIEW_WIDTH - previewArrowRight.width - 8, previewArrowLeft.y);
    detailGroup.add(previewArrowRight);
    previewCounter = makeText(PREVIEW_X, PREVIEW_Y + PREVIEW_HEIGHT + 8, PREVIEW_WIDTH, 16, 0xFFDDDDDD, CENTER);
    detailGroup.add(previewCounter);

    final descriptionBack:FlxSprite = new FlxSprite(PREVIEW_X - 6, DESCRIPTION_Y - 6).makeGraphic(PREVIEW_WIDTH + 12, DESCRIPTION_HEIGHT + 12, 0xC0000000);
    detailGroup.add(descriptionBack);
    descriptionText = makeText(PREVIEW_X + 8, DESCRIPTION_Y, PREVIEW_WIDTH - 16, 16);
    detailGroup.add(descriptionText);

    final sideBack:FlxSprite = new FlxSprite(SIDE_X - 16, 124).makeGraphic(SIDE_WIDTH + 32, Std.int(FlxG.height - 160), 0xC0000000);
    detailGroup.add(sideBack);
    nameText = makeText(SIDE_X, 134, SIDE_WIDTH, 30, YELLOW);
    detailGroup.add(nameText);
    statsText = makeText(SIDE_X, 214, SIDE_WIDTH, 16);
    detailGroup.add(statsText);
    fileText = makeText(SIDE_X, 330, SIDE_WIDTH, 16, 0xFFFFE08A);
    detailGroup.add(fileText);
  }

  function openDetails():Void
  {
    if (cards.length == 0 || detailOpen) return;
    final card:Null<GameBananaCard> = cards[selectedIndex];
    if (card == null) return;
    final mod:GameBananaMod = card.mod;
    detailOpen = true;
    selected = mod;
    details = null;
    fileIndex = 0;
    actionIndex = 0;
    descriptionScroll = 0;
    previewImages = mod.thumbnail != null ? [mod.thumbnail] : [];
    previewIndex = 0;
    FunkinSound.playOnce(Paths.sound('ui/main-menu/confirm-menu').toFlxSoundAsset(), 0.6);
    DeviceSupport.haptic(TAP);

    gridGroup.visible = false;
    detailGroup.visible = true;
    buildChips();
    updateHint();

    nameText.text = mod.name;
    fitName();
    statsText.text = 'by ${mod.author}\n${mod.category}${mod.subCategory.length > 0 ? ' / ' + mod.subCategory : ''}\nLoading...';
    descriptionText.text = 'Loading...';
    fileText.text = '';
    showPreview();
    refreshActions();

    GameBananaAPI.details(mod.id, result ->
    {
      if (destroyed) return;
      if (!detailOpen || selected == null || selected.id != mod.id) return;
      details = result;
      GameBananaLibrary.refresh(result);
      previewImages = (mod.thumbnail != null ? [mod.thumbnail] : []).concat([for (shot in result.screenshots) if (shot != mod.thumbnail) shot]);
      fileIndex = 0;
      for (index in 0...result.files.length)
      {
        if (result.files[index].installable && !result.files[index].archived)
        {
          fileIndex = index;
          break;
        }
      }
      final lines:Array<String> = [
        'by ${mod.author}  -  ${mod.category}${mod.subCategory.length > 0 ? ' / ' + mod.subCategory : ''}',
        '${GameBananaAPI.formatCount(result.downloads)} downloads  ${GameBananaAPI.formatCount(mod.likes)} likes  ${GameBananaAPI.formatCount(mod.views)} views'
      ];
      final extra:Array<String> = [];
      if (result.version.length > 0) extra.push('Version ${result.version}');
      if (result.updates > 0) extra.push('${result.updates} update${result.updates == 1 ? '' : 's'}');
      if (result.mod.mature) extra.push('18+');
      if (extra.length > 0) lines.push(extra.join('  '));
      if (GameBananaLibrary.hasUpdate(result.mod)) lines.push('An update is available!');
      else if (GameBananaLibrary.linkedFolders(mod.id).length > 0) lines.push('Installed: ${GameBananaLibrary.linkedFolders(mod.id).join(', ')}');
      statsText.text = lines.join('\n');
      var text:String = result.description.length > 0 ? result.description : 'No description.';
      if (result.requirements.length > 0) text = 'Needs: ${result.requirements.join(', ')}\n\n$text';
      if (result.credits.length > 0) text += '\n\nCredits\n${result.credits.join('\n')}';
      if (result.license.length > 0) text += '\n\nLicense\n${GameBananaAPI.htmlToText(result.license)}';
      descriptionText.text = text;
      descriptionScroll = 0;
      applyDescriptionScroll();
      showPreview();
      refreshActions();
    }, reason ->
    {
      if (!detailOpen || selected == null || selected.id != mod.id) return;
      descriptionText.text = reason;
      applyDescriptionScroll();
    });
    applyDescriptionScroll();
  }

  function fitName():Void
  {
    nameText.size = 30;
    while (nameText.size > 16 && nameText.textField.numLines > 2)
      nameText.size -= 2;
  }

  function closeDetails():Void
  {
    if (!detailOpen) return;
    detailOpen = false;
    selected = null;
    details = null;
    detailGroup.visible = false;
    for (action in actions)
    {
      detailGroup.remove(action.label, true);
      action.label.destroy();
    }
    actions = [];
    gridGroup.visible = tab != TAB_QUEUE;
    FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu').toFlxSoundAsset(), 0.6);
    buildChips();
    updateHint();
    for (card in cards)
      updateCardStatus(card);
  }

  function installState():String
  {
    final mod:Null<GameBananaMod> = selected;
    if (mod == null) return 'install';
    final task:Null<ModInstallTask> = ModInstallQueue.forGameBanana(mod.id);
    if (task != null && !task.finished) return 'cancel';
    if (GameBananaLibrary.hasUpdate(mod)) return 'update';
    if (GameBananaLibrary.linkedFolders(mod.id).length > 0) return 'reinstall';
    return 'install';
  }

  function refreshActions():Void
  {
    final ids:Array<String> = [installState(), 'favorite', 'videos', 'author', 'website'];
    if (details != null && details.alternateSources.length > 0) ids.push('mirror');
    final keep:Null<String> = actions[actionIndex]?.id;
    for (action in actions)
    {
      detailGroup.remove(action.label, true);
      action.label.destroy();
    }
    actions = [];
    for (index in 0...ids.length)
    {
      final label:AtlasText = new AtlasText(SIDE_X, 390 + index * 50, actionLabel(ids[index]), AtlasFont.DEFAULT);
      label.scrollFactor.set();
      detailGroup.add(label);
      actions.push({id: ids[index], label: label});
    }
    if (keep != null)
    {
      for (index in 0...actions.length)
        if (actions[index].id == keep || (index == 0 && ['install', 'update', 'reinstall', 'cancel'].contains(keep))) actionIndex = index;
    }
    actionIndex = Std.int(FlxMath.bound(actionIndex, 0, actions.length - 1));
    selectAction(actionIndex, false);
    refreshInstallLabel();
  }

  function actionLabel(id:String):String
  {
    return switch (id)
    {
      case 'install': 'INSTALL';
      case 'update': 'UPDATE';
      case 'reinstall': 'REINSTALL';
      case 'cancel': 'CANCEL DOWNLOAD';
      case 'favorite': selected != null && GameBananaLibrary.isFavorite(selected.id) ? 'UNFAVORITE' : 'FAVORITE';
      case 'videos': 'VIDEOS';
      case 'author': 'MORE BY AUTHOR';
      case 'website': 'OPEN PAGE';
      case 'mirror': 'MIRROR';
      default: id.toUpperCase();
    }
  }

  function refreshInstallLabel():Void
  {
    if (actions.length == 0) return;
    final state:String = installState();
    if (actions[0].id != state)
    {
      actions[0].id = state;
      actions[0].label.text = actionLabel(state);
    }
    final lines:Array<String> = [];
    final mod:Null<GameBananaMod> = selected;
    final task:Null<ModInstallTask> = mod == null ? null : ModInstallQueue.forGameBanana(mod.id);
    final file:Null<GameBananaFile> = selectedFile();
    if (details == null) lines.push('Loading files...');
    else if (file == null) lines.push('This mod has no files to download.');
    else
    {
      lines.push('${details.files.length > 1 ? '< ' : ''}File ${fileIndex + 1}/${details.files.length}: ${file.name} (${GameBananaAPI.formatSize(file.size)})${details.files.length > 1 ? ' >' : ''}');
      if (file.archived) lines.push('Older file, marked as archived.');
      if (file.problem != null) lines.push(file.problem);
      else if (DeviceSupport.metered && file.size > 50 * 1024 * 1024) lines.push('Big file and you are on mobile data.');
    }
    if (task != null) lines.push(task.message);
    fileText.text = lines.join('\n');
  }

  function selectAction(index:Int, sound:Bool = true):Void
  {
    if (actions.length == 0) return;
    final count:Int = actions.length;
    index = ((index % count) + count) % count;
    if (sound && index != actionIndex)
    {
      FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), 0.4);
      DeviceSupport.haptic(TICK);
    }
    actionIndex = index;
    for (i in 0...actions.length)
    {
      final label:AtlasText = actions[i].label;
      final disabled:Bool = isDisabled(actions[i].id);
      label.alpha = i == index ? (disabled ? 0.5 : 1) : (disabled ? 0.2 : 0.55);
      FlxTween.cancelTweensOf(label, ['x']);
      FlxTween.tween(label, {x: SIDE_X + (i == index ? 24 : 0)}, 0.12, {ease: FlxEase.quadOut});
    }
  }

  function isDisabled(id:String):Bool
  {
    if (['install', 'update', 'reinstall'].contains(id))
    {
      final file:Null<GameBananaFile> = selectedFile();
      return file == null || !file.installable;
    }
    return false;
  }

  function selectedFile():Null<GameBananaFile>
  {
    if (details == null || details.files.length == 0) return null;
    return details.files[Std.int(FlxMath.bound(fileIndex, 0, details.files.length - 1))];
  }

  function changeFile(delta:Int):Void
  {
    if (details == null || details.files.length < 2) return;
    fileIndex = ((fileIndex + delta) % details.files.length + details.files.length) % details.files.length;
    FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), 0.4);
    refreshInstallLabel();
    selectAction(actionIndex, false);
  }

  function runAction():Void
  {
    final action:Null<GameBananaAction> = actions[actionIndex];
    final mod:Null<GameBananaMod> = selected;
    if (action == null || mod == null || isDisabled(action.id)) return;
    switch (action.id)
    {
      case 'install' | 'update' | 'reinstall':
        installSelected();
      case 'cancel':
        final task:Null<ModInstallTask> = ModInstallQueue.forGameBanana(mod.id);
        if (task != null) ModInstallQueue.cancel(task);
        FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu').toFlxSoundAsset(), 0.6);
        refreshActions();
      case 'favorite':
        toggleFavorite(mod);
        action.label.text = actionLabel('favorite');
      case 'videos':
        openVideos();
      case 'author':
        final author:String = mod.author;
        closeDetails();
        runSearch(author);
      case 'website':
        funkin.util.WindowUtil.openURL(mod.url);
      case 'mirror':
        if (details != null && details.alternateSources.length > 0) funkin.util.WindowUtil.openURL(details.alternateSources[0]);
      default:
    }
  }

  function installSelected():Void
  {
    final mod:Null<GameBananaMod> = selected;
    final file:Null<GameBananaFile> = selectedFile();
    if (mod == null || file == null || !file.installable) return;
    final request:OneClickRequest = {
      downloadUrl: file.downloadUrl,
      modelName: 'Mod',
      itemId: Std.string(mod.id),
      fileId: Std.string(file.id),
      enforceCategory: false
    };
    final known:GameBananaMod = details != null ? details.mod : mod;
    final latest:Float = details != null ? details.latestFile : 0;
    final fileId:Int = file.id;
    final task:ModInstallTask = ModInstallQueue.add(request, mod.name);
    task.onDone = done -> GameBananaLibrary.markInstalled(known, fileId, latest);
    DeviceSupport.haptic(CONFIRM);
    FunkinSound.playOnce(Paths.sound('ui/main-menu/confirm-menu').toFlxSoundAsset());
    final label:Null<AtlasText> = actions[actionIndex]?.label;
    if (label != null) flixel.effects.FlxFlicker.flicker(label, 0.6, 0.06, true);
    flyToDownloads();
    setStatus('${mod.name} added to downloads');
    refreshActions();
  }

  function toggleFavorite(mod:GameBananaMod):Void
  {
    final added:Bool = GameBananaLibrary.toggleFavorite(mod);
    DeviceSupport.haptic(added ? CONFIRM : TICK);
    FunkinSound.playOnce(Paths.sound(added ? 'ui/main-menu/confirm-menu' : 'ui/main-menu/cancel-menu').toFlxSoundAsset(), 0.5);
    setStatus(added ? '${mod.name} added to favorites' : '${mod.name} removed from favorites');
    if (!detailOpen)
    {
      if (tab == TAB_FAVORITES) load();
      else
        buildCards();
    }
  }

  function showPreview():Void
  {
    final count:Int = previewImages.length;
    previewArrowLeft.visible = count > 1;
    previewArrowRight.visible = count > 1;
    if (count == 0)
    {
      preview.loadGraphic(icon('no-preview'));
      containThumbnail(preview, PREVIEW_X, PREVIEW_Y, PREVIEW_WIDTH, PREVIEW_HEIGHT);
      previewCounter.text = '';
      return;
    }
    previewIndex = ((previewIndex % count) + count) % count;
    final index:Int = previewIndex;
    previewCounter.text = count > 1 ? '${index + 1} / $count' : '';
    final mod:Null<GameBananaMod> = selected;
    GameBananaAPI.image(previewImages[index], bytes ->
    {
      if (destroyed) return;
      if (!detailOpen || selected != mod || previewIndex != index) return;
      try
      {
        final bitmap:Null<BitmapData> = BitmapData.fromBytes(bytes);
        if (bitmap == null) return;
        preview.loadGraphic(bitmap);
        containThumbnail(preview, PREVIEW_X, PREVIEW_Y, PREVIEW_WIDTH, PREVIEW_HEIGHT);
        preview.alpha = 0.3;
        FlxTween.cancelTweensOf(preview);
        FlxTween.tween(preview, {alpha: 1}, 0.15);
      }
      catch (e:Dynamic) {}
    });
  }

  function changePreview(delta:Int):Void
  {
    if (previewImages.length < 2) return;
    previewIndex += delta;
    FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), 0.4);
    showPreview();
  }

  function applyDescriptionScroll():Void
  {
    final maxScroll:Float = Math.max(0, descriptionText.height - DESCRIPTION_HEIGHT);
    descriptionScroll = FlxMath.bound(descriptionScroll, 0, maxScroll);
    descriptionText.y = DESCRIPTION_Y - descriptionScroll;
    descriptionText.clipRect = FlxRect.get(0, descriptionScroll, descriptionText.width, DESCRIPTION_HEIGHT);
  }

  function openVideos():Void
  {
    final mod:Null<GameBananaMod> = selected;
    if (mod == null || gallery != null) return;
    final embedded:Array<String> = details != null ? details.videos : [];
    if (embedded.length == 0 && !YouTubeAPI.hasKey)
    {
      funkin.util.WindowUtil.openURL(YouTubeAPI.searchPageUrl(YouTubeAPI.modQuery(mod.name)));
      return;
    }
    setStatus('Looking for videos...');
    YouTubeAPI.videosForMod(mod.name, embedded, videos ->
    {
      if (destroyed) return;
      if (selected == null || selected.id != mod.id) return;
      if (videos.length == 0)
      {
        setStatus('No videos found, opening YouTube.');
        funkin.util.WindowUtil.openURL(YouTubeAPI.searchPageUrl(YouTubeAPI.modQuery(mod.name)));
        return;
      }
      setStatus('${videos.length} video${videos.length == 1 ? '' : 's'} found');
      showGallery([
        for (video in videos)
          {
            image: video.thumbnail,
            caption: '${video.fromMod ? '[From the mod page] ' : ''}${video.title}${video.channel.length > 0 ? '\n' + video.channel : ''}',
            url: video.url
          }
      ]);
    });
  }

  function openScreenshots():Void
  {
    if (previewImages.length == 0) return;
    showGallery([for (shot in previewImages) {image: shot, caption: '', url: null}]);
    galleryIndex = previewIndex;
    showGalleryItem();
  }

  function showGallery(items:Array<GalleryItem>):Void
  {
    if (items.length == 0 || gallery != null) return;
    galleryItems = items;
    final group:FlxSpriteGroup = new FlxSpriteGroup();
    group.scrollFactor.set();
    group.add(new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xE8000000));
    final image:FlxSprite = new FlxSprite().makeGraphic(4, 4, FlxColor.TRANSPARENT);
    group.add(image);
    final text:FlxText = makeText(0, FlxG.height - 92, FlxG.width, 18, FlxColor.WHITE, CENTER);
    group.add(text);
    add(group);
    gallery = group;
    galleryImage = image;
    galleryText = text;
    galleryIndex = 0;
    showGalleryItem();
  }

  function showGalleryItem():Void
  {
    final image:Null<FlxSprite> = galleryImage;
    final text:Null<FlxText> = galleryText;
    if (image == null || text == null || galleryItems.length == 0) return;
    galleryIndex = (galleryIndex % galleryItems.length + galleryItems.length) % galleryItems.length;
    final index:Int = galleryIndex;
    final item:GalleryItem = galleryItems[index];
    final hint:String = item.url != null ? 'tap the video to watch it, tap outside to close' : 'swipe or use the arrows, tap to close';
    text.text = '${item.caption.length > 0 ? item.caption + '\n' : ''}${index + 1} / ${galleryItems.length}   $hint';
    text.y = FlxG.height - text.height - 12;
    GameBananaAPI.image(item.image, bytes ->
    {
      if (destroyed) return;
      if (gallery == null || galleryIndex != index) return;
      try
      {
        final bitmap:Null<BitmapData> = BitmapData.fromBytes(bytes);
        if (bitmap == null) return;
        image.loadGraphic(bitmap);
        containThumbnail(image, 40, 30, FlxG.width - 80, FlxG.height - 160);
      }
      catch (e:Dynamic) {}
    });
  }

  function tapGallery(x:Float, y:Float):Void
  {
    final item:Null<GalleryItem> = galleryItems[galleryIndex];
    final image:Null<FlxSprite> = galleryImage;
    if (item != null && item.url != null && image != null && inside(image, x, y))
    {
      funkin.util.WindowUtil.openURL(item.url);
      return;
    }
    closeGallery();
  }

  function closeGallery():Void
  {
    final group:Null<FlxSpriteGroup> = gallery;
    if (group == null) return;
    remove(group, true);
    group.destroy();
    gallery = null;
    galleryImage = null;
    galleryText = null;
  }

  function inside(sprite:FlxSprite, x:Float, y:Float):Bool
  {
    return sprite.visible && x >= sprite.x && x <= sprite.x + sprite.width && y >= sprite.y && y <= sprite.y + sprite.height;
  }

  function insideRect(left:Float, top:Float, width:Float, height:Float, x:Float, y:Float):Bool
  {
    return x >= left && x <= left + width && y >= top && y <= top + height;
  }

  function cardAt(x:Float, y:Float):Int
  {
    for (i in 0...cards.length)
    {
      final card:GameBananaCard = cards[i];
      if (insideRect(card.x, card.y, card.width, card.height, x, y)) return i;
    }
    return -1;
  }

  function trackPointer():Void
  {
    final current = TouchUtil.touch;
    if (current == null) return;
    final point = current.getScreenPosition(FlxG.camera);
    pointerX = point.x;
    pointerY = point.y;
    point.put();
  }

  function handlePointer(elapsed:Float):Void
  {
    trackPointer();
    if (TouchUtil.justPressed)
    {
      touchStartX = pointerX;
      touchStartY = pointerY;
      touchTime = 0;
      touchMoved = false;
      touchHandled = false;
      dragScroll = descriptionScroll;
    }
    if (touchHandled) return;
    final dx:Float = pointerX - touchStartX;
    final dy:Float = pointerY - touchStartY;
    if (TouchUtil.pressed)
    {
      touchTime += elapsed;
      if (Math.abs(dx) > 18 || Math.abs(dy) > 18) touchMoved = true;
      if (detailOpen && gallery == null && insideRect(PREVIEW_X, DESCRIPTION_Y, PREVIEW_WIDTH, DESCRIPTION_HEIGHT, touchStartX, touchStartY))
      {
        descriptionScroll = dragScroll - dy;
        applyDescriptionScroll();
      }
      if (!touchMoved && touchTime >= 0.5 && gallery == null && !detailOpen && tab != TAB_QUEUE)
      {
        touchHandled = true;
        final index:Int = cardAt(touchStartX, touchStartY);
        if (index >= 0)
        {
          highlight(index);
          DeviceSupport.haptic(LONG_PRESS);
          toggleFavorite(cards[index].mod);
        }
      }
      return;
    }
    if (!TouchUtil.justReleased) return;
    touchHandled = true;
    if (Math.abs(dx) >= SWIPE_DISTANCE && Math.abs(dx) > Math.abs(dy) * 1.5)
    {
      swipe(dx < 0 ? 1 : -1);
      return;
    }
    if (touchMoved) return;
    tap(pointerX, pointerY);
  }

  function swipe(direction:Int):Void
  {
    if (gallery != null)
    {
      galleryIndex += direction;
      showGalleryItem();
    }
    else if (detailOpen) changePreview(direction);
    else if (tab != TAB_QUEUE) changePage(direction);
  }

  function tap(x:Float, y:Float):Void
  {
    if (gallery != null)
    {
      tapGallery(x, y);
      return;
    }
    if (y < 112)
    {
      if (x > downloadIcon.x - 12 && y < 80)
      {
        if (detailOpen) closeDetails();
        switchTab(TAB_QUEUE);
        return;
      }
      if (inside(tabLeft, x, y) || x < tabText.x && x > tabLeft.x - 40) switchTab(tab - 1);
      else if (inside(tabRight, x, y) || x > tabText.x + tabText.width && x < tabRight.x + tabRight.width + 40) switchTab(tab + 1);
      return;
    }
    for (chip in chips)
    {
      if (inside(chip.back, x, y))
      {
        final delta:Int = chip.id == 'page' && x < chip.back.x + chip.back.width / 2 ? -1 : 1;
        pressChip(chip.id, delta);
        return;
      }
    }
    if (detailOpen)
    {
      if (insideRect(PREVIEW_X, PREVIEW_Y, PREVIEW_WIDTH, PREVIEW_HEIGHT, x, y))
      {
        if (x < PREVIEW_X + PREVIEW_WIDTH * 0.25) changePreview(-1);
        else if (x > PREVIEW_X + PREVIEW_WIDTH * 0.75) changePreview(1);
        else
          openScreenshots();
        return;
      }
      if (insideRect(SIDE_X, 330, SIDE_WIDTH, 50, x, y))
      {
        changeFile(x < SIDE_X + SIDE_WIDTH / 2 ? -1 : 1);
        return;
      }
      for (index in 0...actions.length)
      {
        final label:AtlasText = actions[index].label;
        if (insideRect(SIDE_X, label.y - 4, SIDE_WIDTH, 50, x, y))
        {
          if (index == actionIndex) runAction();
          else
          {
            selectAction(index);
            runAction();
          }
          return;
        }
      }
      return;
    }
    if (tab == TAB_QUEUE)
    {
      final first:Int = Std.int(FlxMath.bound(queueIndex - Std.int(QUEUE_ROWS / 2), 0, Math.max(0, ModInstallQueue.tasks.length - QUEUE_ROWS)));
      if (y >= GRID_TOP && y < GRID_TOP + QUEUE_ROWS * QUEUE_ROW_HEIGHT)
      {
        final index:Int = first + Std.int((y - GRID_TOP) / QUEUE_ROW_HEIGHT);
        if (index < ModInstallQueue.tasks.length)
        {
          if (index == queueIndex) queueAction(false);
          else
          {
            queueIndex = index;
            queueDirty = true;
          }
        }
      }
      return;
    }
    final index:Int = cardAt(x, y);
    if (index < 0) return;
    if (index == selectedIndex) openDetails();
    else
      highlight(index);
  }

  function goBack():Void
  {
    if (gallery != null) closeGallery();
    else if (detailOpen) closeDetails();
    else
      leave();
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    flushQueue(elapsed);
    animateDownloads(elapsed);
    if (busy || subState != null) return;

    handlePointer(elapsed);

    #if FLX_MOUSE
    if (detailOpen && FlxG.mouse.wheel != 0 && gallery == null)
    {
      descriptionScroll -= FlxG.mouse.wheel * 40;
      applyDescriptionScroll();
    }
    #end

    if (gallery != null)
    {
      if (controls.UI_RIGHT_P) swipe(1);
      if (controls.UI_LEFT_P) swipe(-1);
      if (controls.ACCEPT_P && galleryItems[galleryIndex]?.url != null) funkin.util.WindowUtil.openURL(galleryItems[galleryIndex].url);
      else if (controls.BACK_P || controls.ACCEPT_P) closeGallery();
      return;
    }

    if (controls.BACK_P)
    {
      goBack();
      return;
    }

    if (detailOpen)
    {
      if (controls.UI_UP_P) selectAction(actionIndex - 1);
      if (controls.UI_DOWN_P) selectAction(actionIndex + 1);
      if (controls.UI_LEFT_P) changeFile(-1);
      if (controls.UI_RIGHT_P) changeFile(1);
      if (FlxG.keys.justPressed.Z) changePreview(-1);
      if (FlxG.keys.justPressed.X) changePreview(1);
      if (FlxG.keys.justPressed.G) openScreenshots();
      if (FlxG.keys.justPressed.PAGEDOWN)
      {
        descriptionScroll += DESCRIPTION_HEIGHT * 0.8;
        applyDescriptionScroll();
      }
      if (FlxG.keys.justPressed.PAGEUP)
      {
        descriptionScroll -= DESCRIPTION_HEIGHT * 0.8;
        applyDescriptionScroll();
      }
      if (controls.ACCEPT_P) runAction();
      return;
    }

    if (FlxG.keys.justPressed.Q) switchTab(tab - 1);
    if (FlxG.keys.justPressed.E) switchTab(tab + 1);

    if (tab == TAB_QUEUE)
    {
      final count:Int = ModInstallQueue.tasks.length;
      if (count > 0)
      {
        if (controls.UI_UP_P)
        {
          queueIndex = (queueIndex - 1 + count) % count;
          queueDirty = true;
        }
        if (controls.UI_DOWN_P)
        {
          queueIndex = (queueIndex + 1) % count;
          queueDirty = true;
        }
        if (controls.ACCEPT_P) queueAction(false);
        if (FlxG.keys.justPressed.DELETE || FlxG.keys.justPressed.BACKSPACE) queueAction(true);
      }
      if (FlxG.keys.justPressed.C) pressChip('clear');
      return;
    }

    if (controls.UI_RIGHT_P) moveSelection(1, 0);
    if (controls.UI_LEFT_P) moveSelection(-1, 0);
    if (controls.UI_DOWN_P) moveSelection(0, 1);
    if (controls.UI_UP_P) moveSelection(0, -1);
    if (controls.ACCEPT_P) openDetails();
    if (FlxG.keys.justPressed.LBRACKET) changePage(-1);
    if (FlxG.keys.justPressed.RBRACKET) changePage(1);
    if (FlxG.keys.justPressed.F && cards[selectedIndex] != null) toggleFavorite(cards[selectedIndex].mod);
    if (FlxG.keys.justPressed.M) toggleMature();
    if (tab == TAB_BROWSE)
    {
      if (FlxG.keys.justPressed.SLASH || (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.F)) openSearch();
      if (FlxG.keys.justPressed.TAB) cycleSort(FlxG.keys.pressed.SHIFT ? -1 : 1);
      if (FlxG.keys.justPressed.T) cycleTag(FlxG.keys.pressed.SHIFT ? -1 : 1);
    }
  }

  function leave():Void
  {
    GameBananaAPI.cancelImages();
    closeGallery();
    FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu').toFlxSoundAsset());
    Transition.switchState(() -> new funkin.ui.modmenu.ModMenuState(), {
      assetQuery: funkin.ui.modmenu.ModMenuState.queryAssets,
      transition: None
    });
  }

  override public function destroy():Void
  {
    ModInstallQueue.onChange.remove(onQueueChange);
    ModInstallQueue.onInstalled.remove(onQueueInstalled);
    super.destroy();
  }
}
#end
