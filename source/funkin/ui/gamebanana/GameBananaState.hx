package funkin.ui.gamebanana;

#if (FEATURE_HAXEUI && FEATURE_ONE_CLICK_INSTALL && sys)
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.system.FlxAssets.FlxGraphicAsset;
import flixel.text.FlxText;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import funkin.assets.Paths;
import funkin.audio.FunkinSound;
import funkin.graphics.FunkinCamera;
import funkin.input.Cursor;
import funkin.modding.install.ModInstaller.OneClickRequest;
import funkin.modding.install.OneClickInstallHandler;
import funkin.ui.debug.EditorUI;
import funkin.ui.gamebanana.GameBananaAPI;
import funkin.ui.transition.Transition;
import funkin.util.TouchUtil;
import funkin.util.mobile.DeviceSupport;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.Button;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.TextArea;
import haxe.ui.components.TextField;
import haxe.ui.containers.VBox;
import haxe.ui.focus.FocusManager;
import openfl.display.BitmapData;

using StringTools;

typedef GameBananaCard =
{
  mod:GameBananaMod,
  background:FlxSprite,
  outline:FlxSprite,
  thumbnail:FlxSprite
}

class GameBananaState extends UIState
{
  static final PANEL_WIDTH:Int = 400;

  static final COLUMNS:Int = 5;

  static final ROWS:Int = 3;

  static final GAP:Int = 10;

  static final ICONS:String = 'multi/images/gamebanana/';

  static final FAVORITES:Int = -1;

  static final INSTALLED:Int = -2;

  static final UPDATES:Int = -3;

  static final SWIPE_DISTANCE:Float = 120;

  static var lastQuery:String = '';

  static var lastSort:GameBananaSort = Featured;

  static var lastCategory:Int = 0;

  static var lastPage:Int = 1;

  public static function queryAssets(type:funkin.assets.Assets.AssetType):Array<funkin.assets.Paths.AssetPath>
  {
    return [];
  }

  var camBG:FunkinCamera;

  var camUI:FunkinCamera;

  var camOverlay:FunkinCamera;

  var cards:Array<GameBananaCard> = [];

  var cardGroup:FlxSpriteGroup;

  var headerText:FlxText;

  var infoText:FlxText;

  var statusLabel:Label;

  var searchField:TextField;

  var categoryDropDown:DropDown;

  var sortDropDown:DropDown;

  var matureCheck:CheckBox;

  var pageLabel:Label;

  var queueLabel:Label;

  var detailsBox:VBox;

  var nameLabel:Label;

  var statsLabel:Label;

  var tagDropDown:DropDown;

  var fileDropDown:DropDown;

  var fileLabel:Label;

  var installButton:Button;

  var queueButton:Button;

  var favoriteButton:Button;

  var screenshotButton:Button;

  var videoButton:Button;

  var mirrorButton:Button;

  var galleryItems:Array<GalleryItem> = [];

  var refreshedInstalled:Bool = false;

  var descriptionArea:TextArea;

  var categoryIds:Array<Int> = [0, FAVORITES, INSTALLED, UPDATES];

  var categoryNames:Array<String> = ['All of Friday Night Funkin\'', 'My favorites', 'Installed from here', 'Updates available'];

  var page:Int = 1;

  var query:String = '';

  var sortMode:GameBananaSort = Featured;

  var category:Int = 0;

  var showMature:Bool = false;

  var loadedMods:Array<GameBananaMod> = [];

  var hasMore:Bool = false;

  var requestId:Int = 0;

  var selected:Null<GameBananaMod> = null;

  var details:Null<GameBananaDetails> = null;

  var selectedIndex:Int = -1;

  var updatingControls:Bool = false;

  var queued:Int = 0;

  var gridLeft:Float = 0;

  var touchStartX:Float = 0;

  var touchStartY:Float = 0;

  var touchTime:Float = 0;

  var touchMoved:Bool = false;

  var touchHandled:Bool = true;

  var touchCard:Int = -1;

  var gallery:Null<FlxSpriteGroup> = null;

  var galleryImage:Null<FlxSprite> = null;

  var galleryText:Null<FlxText> = null;

  var galleryIndex:Int = 0;

  override public function create():Void
  {
    camBG = new FunkinCamera('gamebananaBG');
    FlxG.cameras.reset(camBG);
    camUI = new FunkinCamera('gamebananaUI');
    camUI.bgColor = FlxColor.TRANSPARENT;
    FlxG.cameras.add(camUI, false);
    camOverlay = new FunkinCamera('gamebananaOverlay');
    camOverlay.bgColor = FlxColor.TRANSPARENT;
    FlxG.cameras.add(camOverlay, false);

    super.create();
    root.cameras = [camUI];

    query = lastQuery;
    sortMode = lastSort;
    category = lastCategory;
    page = lastPage;

    buildBackground();
    buildPanel();

    #if FEATURE_TOUCH_CONTROLS
    addBackButton(FlxG.width - 230, FlxG.height - 160, FlxColor.WHITE, leave, 0.5);
    #end

    Cursor.show();

    GameBananaAPI.categories(tags ->
    {
      if (categoryDropDown == null) return;
      for (tag in tags)
      {
        categoryIds.push(tag.id);
        categoryNames.push(tag.name);
      }
      updatingControls = true;
      EditorUI.setItems(categoryDropDown, categoryNames, categoryNames[Std.int(Math.max(0, categoryIds.indexOf(category)))]);
      updatingControls = false;
    });

    load();
    if (!DeviceSupport.online) setStatus('No internet connection, showing saved pages.');
  }

  function icon(name:String):FlxGraphicAsset
  {
    return Paths.file(ICONS + name, 'png').toFlxGraphicAsset();
  }

  function buildBackground():Void
  {
    final bg:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF1B1408);
    bg.cameras = [camBG];
    add(bg);
    for (i in 0...12)
    {
      final stripe:FlxSprite = new FlxSprite(PANEL_WIDTH + i * 140 - 200, 0).makeGraphic(40, FlxG.height * 2, 0x10FFD232);
      stripe.angle = 25;
      stripe.cameras = [camBG];
      add(stripe);
    }
    final shade:FlxSprite = new FlxSprite().makeGraphic(PANEL_WIDTH, FlxG.height, 0xD0100C06);
    shade.cameras = [camBG];
    add(shade);

    final logo:FlxSprite = new FlxSprite(PANEL_WIDTH + 20, 14).loadGraphic(icon('button'));
    logo.scale.set(0.6, 0.6);
    logo.updateHitbox();
    logo.cameras = [camBG];
    add(logo);

    headerText = makeText(logo.x + logo.width + 14, 18, 26, '', FlxColor.WHITE);
    infoText = makeText(logo.x + logo.width + 14, 50, 14, '', 0xFFFFE08A);

    cardGroup = new FlxSpriteGroup();
    cardGroup.cameras = [camBG];
    add(cardGroup);
  }

  function makeText(x:Float, y:Float, size:Int, text:String, color:FlxColor):FlxText
  {
    final result:FlxText = new FlxText(x, y, 0, text, size);
    result.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), size, color, LEFT, OUTLINE, 0xFF1A1000);
    result.borderSize = 2;
    result.cameras = [camBG];
    add(result);
    return result;
  }

  function buildPanel():Void
  {
    final built = EditorUI.panel(PANEL_WIDTH, FlxG.height);
    built.scroll.cameras = [camUI];
    add(built.scroll);
    final panel:VBox = built.content;

    panel.addComponent(EditorUI.title('GameBanana'));
    statusLabel = EditorUI.wrapLabel('');
    panel.addComponent(statusLabel);

    final searchRow = EditorUI.row();
    searchField = new TextField();
    searchField.width = PANEL_WIDTH - 120;
    searchField.placeholder = 'Search mods, tags or authors...';
    searchField.text = query;
    funkin.ui.haxeui.HaxeUITouch.applyTouchSize(searchField);
    searchRow.addComponent(searchField);
    searchRow.addComponent(EditorUI.button('Search', () -> runSearch(searchField.text ?? '')));
    panel.addComponent(searchRow);

    categoryDropDown = EditorUI.dropDown(categoryNames, true);
    EditorUI.select(categoryDropDown, categoryNames[Std.int(Math.max(0, categoryIds.indexOf(category)))]);
    categoryDropDown.onChange = _ ->
    {
      if (updatingControls) return;
      final index:Int = categoryNames.indexOf(EditorUI.selectedId(categoryDropDown, categoryNames[0]));
      category = index < 0 ? 0 : categoryIds[index];
      query = '';
      searchField.text = '';
      page = 1;
      load();
    };
    panel.addComponent(EditorUI.labeled('Tag', categoryDropDown, 70));

    final sortNames:Array<String> = [for (entry in GameBananaAPI.allSorts()) GameBananaAPI.sortName(entry)];
    sortDropDown = EditorUI.dropDown(sortNames);
    EditorUI.select(sortDropDown, GameBananaAPI.sortName(sortMode));
    sortDropDown.onChange = _ ->
    {
      if (updatingControls) return;
      final index:Int = sortNames.indexOf(EditorUI.selectedId(sortDropDown, sortNames[0]));
      sortMode = GameBananaAPI.allSorts()[Std.int(Math.max(0, index))];
      page = 1;
      load();
    };
    panel.addComponent(EditorUI.labeled('Sort', sortDropDown, 70));

    matureCheck = EditorUI.check('Show 18+ mods', false, value ->
    {
      showMature = value;
      buildCards();
    });
    panel.addComponent(matureCheck);

    final pageRow = EditorUI.row();
    pageRow.addComponent(EditorUI.button('< Prev', () -> changePage(-1)));
    pageLabel = EditorUI.label('Page 1', 90);
    pageRow.addComponent(pageLabel);
    pageRow.addComponent(EditorUI.button('Next >', () -> changePage(1)));
    panel.addComponent(pageRow);
    queueLabel = EditorUI.wrapLabel('');
    panel.addComponent(queueLabel);

    detailsBox = new VBox();
    detailsBox.percentWidth = 100;
    detailsBox.hidden = true;
    nameLabel = EditorUI.title('');
    detailsBox.addComponent(nameLabel);
    statsLabel = EditorUI.wrapLabel('');
    detailsBox.addComponent(statsLabel);

    final socialRow = EditorUI.row();
    favoriteButton = EditorUI.button('Favorite', toggleFavorite);
    socialRow.addComponent(favoriteButton);
    socialRow.addComponent(EditorUI.button('More by author', () ->
    {
      if (selected != null) runSearch(selected.author);
    }));
    detailsBox.addComponent(socialRow);

    tagDropDown = EditorUI.dropDown([]);
    final tagRow = EditorUI.row();
    tagRow.addComponent(tagDropDown);
    tagRow.addComponent(EditorUI.button('Find', () ->
    {
      final tag:String = EditorUI.selectedId(tagDropDown, '');
      if (tag.length > 0) runSearch(tag);
    }));
    detailsBox.addComponent(EditorUI.labeled('Tags', tagRow, 70));

    fileDropDown = EditorUI.dropDown([]);
    fileDropDown.onChange = _ -> updateFileInfo();
    detailsBox.addComponent(EditorUI.labeled('File', fileDropDown, 70));
    fileLabel = EditorUI.wrapLabel('');
    detailsBox.addComponent(fileLabel);

    final actionRow = EditorUI.row();
    installButton = EditorUI.button('Install', () -> installSelected(true));
    actionRow.addComponent(installButton);
    queueButton = EditorUI.button('Add to Queue', () -> installSelected(false));
    actionRow.addComponent(queueButton);
    detailsBox.addComponent(actionRow);

    final viewRow = EditorUI.row();
    screenshotButton = EditorUI.button('Screenshots', openGallery);
    viewRow.addComponent(screenshotButton);
    videoButton = EditorUI.button('Videos', openVideos);
    viewRow.addComponent(videoButton);
    detailsBox.addComponent(viewRow);

    final linkRow = EditorUI.row();
    linkRow.addComponent(EditorUI.button('Open Page', () ->
    {
      if (selected != null) funkin.util.WindowUtil.openURL(selected.url);
    }));
    mirrorButton = EditorUI.button('Mirror', () ->
    {
      if (details != null && details.alternateSources.length > 0) funkin.util.WindowUtil.openURL(details.alternateSources[0]);
    });
    mirrorButton.disabled = true;
    linkRow.addComponent(mirrorButton);
    detailsBox.addComponent(linkRow);

    descriptionArea = new TextArea();
    descriptionArea.percentWidth = 100;
    descriptionArea.height = 220;
    descriptionArea.wrap = true;
    detailsBox.addComponent(descriptionArea);
    panel.addComponent(detailsBox);

    panel.addComponent(EditorUI.button('Back to Mods', leave));
  }

  function setStatus(text:String):Void
  {
    if (statusLabel != null) statusLabel.text = text;
  }

  function runSearch(text:String):Void
  {
    query = text.trim();
    searchField.text = query;
    if (category < 0) category = 0;
    page = 1;
    load();
  }

  function changePage(delta:Int):Void
  {
    if (delta > 0 && !hasMore) return;
    if (delta < 0 && page <= 1) return;
    page += delta;
    DeviceSupport.haptic(TICK);
    load();
  }

  function load():Void
  {
    final current:Int = ++requestId;
    lastQuery = query;
    lastSort = sortMode;
    lastCategory = category;
    lastPage = page;
    GameBananaAPI.cancelImages();
    pageLabel.text = 'Page $page';
    final categoryName:String = categoryNames[categoryIds.indexOf(category)] ?? 'GameBanana';
    headerText.text = query.length > 0 ? 'Search: $query' : (category != 0 ? categoryName : 'Friday Night Funkin\' mods');

    if (category < 0)
    {
      if (category != FAVORITES) refreshInstalled();
      final all:Array<GameBananaMod> = category == FAVORITES ? GameBananaLibrary.favorites() : (category == UPDATES ? GameBananaLibrary.updatesAvailable() : GameBananaLibrary.installed());
      final perPage:Int = COLUMNS * ROWS;
      loadedMods = all.slice((page - 1) * perPage, page * perPage);
      hasMore = page * perPage < all.length;
      infoText.text = '${all.length} saved';
      if (all.length == 0)
        setStatus(category == FAVORITES ? 'Long press a mod to add it to your favorites.' : (category == UPDATES ? 'Everything you installed from here is up to date.' : 'Mods you install from here show up here.'));
      else
        setStatus('Tap a mod to see its files.');
      buildCards();
      return;
    }

    infoText.text = 'Loading...';
    setStatus('Loading page $page...');
    final onPage = (result:GameBananaPage) ->
    {
      if (current != requestId) return;
      loadedMods = result.mods;
      hasMore = !result.complete || page * GameBananaAPI.PER_PAGE < result.total;
      if (result.mods.length < GameBananaAPI.PER_PAGE && result.complete) hasMore = false;
      infoText.text = result.total > 0 ? '${GameBananaAPI.formatCount(result.total)} results - ${GameBananaAPI.sortName(sortMode)}' : GameBananaAPI.sortName(sortMode);
      setStatus(result.mods.length == 0 ? 'Nothing found here.' : 'Tap a mod to see its files. Swipe the grid to change pages.');
      buildCards();
      if (hasMore) GameBananaAPI.prefetchPage(page + 1, sortMode, category, query);
      for (index in 0...Std.int(Math.min(4, result.mods.length))) GameBananaAPI.prefetchDetails(result.mods[index].id);
    };
    final onError = (reason:String) ->
    {
      if (current != requestId) return;
      infoText.text = 'Could not load';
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
        GameBananaLibrary.refresh(result);
        remaining--;
        if (remaining == 0 && (category == INSTALLED || category == UPDATES)) load();
      }, _ -> remaining--);
    }
  }

  function visibleMods():Array<GameBananaMod>
  {
    return [for (mod in loadedMods) if (showMature || !mod.mature) mod];
  }

  function addLabel(x:Float, y:Float, width:Float, text:String, size:Int, color:FlxColor):FlxText
  {
    final label:FlxText = new FlxText(x, y, width, text, size);
    label.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), size, color, LEFT, OUTLINE, 0xFF000000);
    label.borderSize = size >= 16 ? 2 : 1;
    cardGroup.add(label);
    return label;
  }

  function buildCards():Void
  {
    cardGroup.forEach(sprite -> sprite.destroy());
    cardGroup.clear();
    cards = [];
    selectedIndex = -1;

    final left:Float = PANEL_WIDTH + 20;
    final top:Float = 84;
    gridLeft = left;
    final areaWidth:Float = FlxG.width - left - 20;
    final areaHeight:Float = FlxG.height - top - 20;
    final cardWidth:Int = Std.int((areaWidth - GAP * (COLUMNS - 1)) / COLUMNS);
    final cardHeight:Int = Std.int((areaHeight - GAP * (ROWS - 1)) / ROWS);
    final thumbHeight:Int = Std.int(Math.min(cardHeight - 56, cardWidth * 9 / 16));
    final mods:Array<GameBananaMod> = visibleMods();
    final current:Int = requestId;

    for (index in 0...Std.int(Math.min(mods.length, COLUMNS * ROWS)))
    {
      final mod:GameBananaMod = mods[index];
      final x:Float = left + (index % COLUMNS) * (cardWidth + GAP);
      final y:Float = top + Std.int(index / COLUMNS) * (cardHeight + GAP);

      final outline:FlxSprite = new FlxSprite(x - 3, y - 3).makeGraphic(cardWidth + 6, cardHeight + 6, 0xFFFFD232);
      outline.visible = false;
      cardGroup.add(outline);

      final background:FlxSprite = new FlxSprite(x, y).makeGraphic(cardWidth, cardHeight, 0xE0221A0C);
      cardGroup.add(background);

      final thumbnail:FlxSprite = new FlxSprite(x, y).loadGraphic(icon('no-preview'));
      fitThumbnail(thumbnail, x, y, cardWidth, thumbHeight);
      cardGroup.add(thumbnail);

      if (mod.mature)
      {
        final badge:FlxSprite = new FlxSprite(x + cardWidth - 30, y + 4).loadGraphic(icon('mature'));
        badge.setGraphicSize(26, 26);
        badge.updateHitbox();
        cardGroup.add(badge);
      }

      final status:String = GameBananaLibrary.hasUpdate(mod) ? 'UPDATE' : (GameBananaLibrary.isInstalled(mod.id) ? 'INSTALLED' : '');
      if (status.length > 0) addLabel(x + 4, y + 4, 0, status, 11, status == 'UPDATE' ? 0xFFFFD232 : 0xFF7CFF9A);
      if (GameBananaLibrary.isFavorite(mod.id)) addLabel(x + cardWidth - 22, y + thumbHeight - 24, 0, '*', 22, 0xFFFFD232);

      final title:FlxText = addLabel(x + 6, y + thumbHeight + 4, cardWidth - 12, mod.name, 13, FlxColor.WHITE);
      if (title.textField.numLines > 2)
      {
        var shortened:String = mod.name;
        while (shortened.length > 4 && title.textField.numLines > 2)
        {
          shortened = shortened.substr(0, shortened.length - 4);
          title.text = shortened + '...';
        }
      }

      final like:FlxSprite = new FlxSprite(x + 6, y + cardHeight - 20).loadGraphic(icon('like'));
      like.setGraphicSize(16, 16);
      like.updateHitbox();
      cardGroup.add(like);
      addLabel(x + 25, y + cardHeight - 21, cardWidth - 30, '${GameBananaAPI.formatCount(mod.likes)}  ${mod.author}', 11, 0xFFFFE08A);

      final card:GameBananaCard = {
        mod: mod,
        background: background,
        outline: outline,
        thumbnail: thumbnail
      };
      cards.push(card);

      if (mod.thumbnail != null)
      {
        GameBananaAPI.image(mod.thumbnail, bytes ->
        {
          if (current != requestId || !cards.contains(card)) return;
          try
          {
            final bitmap:Null<BitmapData> = BitmapData.fromBytes(bytes);
            if (bitmap == null) return;
            thumbnail.loadGraphic(bitmap);
            fitThumbnail(thumbnail, x, y, cardWidth, thumbHeight);
            thumbnail.alpha = 0;
            FlxTween.tween(thumbnail, {alpha: 1}, 0.2);
          }
          catch (e:Dynamic) {}
        });
      }

      if (selected != null && selected.id == mod.id) highlight(index);
    }

    if (cards.length == 0)
    {
      final empty:FlxText = addLabel(left, top + 40, areaWidth, 'No mods to show.', 22, FlxColor.WHITE);
      empty.alignment = CENTER;
    }
  }

  function fitThumbnail(sprite:FlxSprite, x:Float, y:Float, width:Int, height:Int):Void
  {
    final scale:Float = Math.min(width / sprite.frameWidth, height / sprite.frameHeight);
    sprite.scale.set(scale, scale);
    sprite.updateHitbox();
    sprite.x = x + (width - sprite.width) / 2;
    sprite.y = y + (height - sprite.height) / 2;
    sprite.antialiasing = true;
  }

  function highlight(index:Int):Void
  {
    for (i in 0...cards.length) cards[i].outline.visible = i == index;
    selectedIndex = index;
  }

  function selectCard(index:Int):Void
  {
    if (index < 0 || index >= cards.length) return;
    highlight(index);
    final mod:GameBananaMod = cards[index].mod;
    if (selected != null && selected.id == mod.id && details != null) return;
    selected = mod;
    details = null;
    DeviceSupport.haptic(TAP);
    FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), 0.5);
    detailsBox.hidden = false;
    nameLabel.text = mod.name;
    statsLabel.text = 'by ${mod.author}\n${mod.category}${mod.subCategory.length > 0 ? ' / ' + mod.subCategory : ''}';
    descriptionArea.text = 'Loading...';
    fileLabel.text = '';
    installButton.disabled = true;
    queueButton.disabled = true;
    screenshotButton.disabled = true;
    mirrorButton.disabled = true;
    updateFavoriteButton();
    updatingControls = true;
    EditorUI.setItems(tagDropDown, mod.tags);
    EditorUI.setItems(fileDropDown, []);
    updatingControls = false;
    if (index + 1 < cards.length) GameBananaAPI.prefetchDetails(cards[index + 1].mod.id);
    GameBananaAPI.details(mod.id, result ->
    {
      if (selected == null || selected.id != mod.id) return;
      details = result;
      GameBananaLibrary.refresh(result);
      final tags:Array<String> = mod.tags.concat([for (tag in result.mod.tags) if (!mod.tags.contains(tag)) tag]);
      if (mod.subCategory.length > 0 && !tags.contains(mod.subCategory)) tags.push(mod.subCategory);
      final lines:Array<String> = [
        'by ${mod.author}',
        '${mod.category}${mod.subCategory.length > 0 ? ' / ' + mod.subCategory : ''}',
        '${GameBananaAPI.formatCount(result.downloads)} downloads  ${GameBananaAPI.formatCount(mod.likes)} likes  ${GameBananaAPI.formatCount(mod.views)} views'
      ];
      final extra:Array<String> = [];
      if (result.version.length > 0) extra.push('Version ${result.version}');
      if (result.updates > 0) extra.push('${result.updates} update${result.updates == 1 ? '' : 's'}');
      if (extra.length > 0) lines.push(extra.join('  '));
      if (GameBananaLibrary.hasUpdate(result.mod)) lines.push('An update is available!');
      else if (GameBananaLibrary.isInstalled(mod.id)) lines.push('Installed from GameBanana');
      if (result.mod.mature) lines.push('Has content ratings (18+)');
      statsLabel.text = lines.join('\n');
      var text:String = result.description.length > 0 ? result.description : 'No description.';
      if (result.requirements.length > 0) text = 'Requires: ${result.requirements.join(', ')}\n\n$text';
      if (result.credits.length > 0) text += '\n\nCredits\n${result.credits.join('\n')}';
      if (result.license.length > 0) text += '\n\nLicense\n${GameBananaAPI.htmlToText(result.license)}';
      descriptionArea.text = text;
      screenshotButton.disabled = result.screenshots.length == 0;
      mirrorButton.disabled = result.alternateSources.length == 0;
      videoButton.text = result.videos.length > 0 ? 'Videos (${result.videos.length})' : 'Videos';
      updatingControls = true;
      EditorUI.setItems(tagDropDown, tags);
      EditorUI.setItems(fileDropDown, [for (file in result.files) fileTitle(file)]);
      updatingControls = false;
      updateFileInfo();
    }, reason ->
    {
      if (selected == null || selected.id != mod.id) return;
      descriptionArea.text = reason;
    });
  }

  function updateFavoriteButton():Void
  {
    favoriteButton.text = selected != null && GameBananaLibrary.isFavorite(selected.id) ? 'Unfavorite' : 'Favorite';
  }

  function toggleFavorite():Void
  {
    final mod:Null<GameBananaMod> = selected;
    if (mod == null) return;
    final added:Bool = GameBananaLibrary.toggleFavorite(mod);
    DeviceSupport.haptic(added ? CONFIRM : TICK);
    setStatus(added ? '${mod.name} added to your favorites.' : '${mod.name} removed from your favorites.');
    updateFavoriteButton();
    if (category == FAVORITES) load();
    else
      buildCards();
  }

  function fileTitle(file:GameBananaFile):String
  {
    return '${file.archived ? '[old] ' : ''}${file.name} (${GameBananaAPI.formatSize(file.size)})';
  }

  function selectedFile():Null<GameBananaFile>
  {
    if (details == null) return null;
    final title:String = EditorUI.selectedId(fileDropDown, '');
    for (file in details.files) if (fileTitle(file) == title) return file;
    return details.files.length > 0 ? details.files[0] : null;
  }

  function updateFileInfo():Void
  {
    final file:Null<GameBananaFile> = selectedFile();
    if (file == null)
    {
      fileLabel.text = details == null ? '' : 'This mod has no files to download.';
      installButton.disabled = true;
      queueButton.disabled = true;
      return;
    }
    final lines:Array<String> = ['${GameBananaAPI.formatCount(file.downloads)} downloads'];
    if (file.dateAdded > 0) lines[0] += '  added ${DateTools.format(Date.fromTime(file.dateAdded * 1000), '%Y-%m-%d')}';
    if (file.archived) lines.push('This is an older file, the author marked it as archived.');
    if (file.description.length > 0) lines.push(file.description);
    if (file.problem != null) lines.push(file.problem);
    if (DeviceSupport.metered && file.size > 50 * 1024 * 1024) lines.push('This is a big file and you are on mobile data.');
    fileLabel.text = lines.join('\n');
    installButton.disabled = !file.installable;
    queueButton.disabled = !file.installable;
    installButton.text = selected != null && GameBananaLibrary.hasUpdate(selected) ? 'Update' : 'Install';
  }

  function installSelected(goNow:Bool):Void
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
    OneClickInstallHandler.enqueue(request);
    GameBananaLibrary.markInstalled(details != null ? details.mod : mod, file.id, details != null ? details.latestFile : 0);
    DeviceSupport.haptic(CONFIRM);
    FunkinSound.playOnce(Paths.sound('ui/main-menu/confirm-menu').toFlxSoundAsset());
    queued++;
    if (goNow)
    {
      leave();
      return;
    }
    queueLabel.text = '$queued mod(s) waiting to install. They start when you go back to the Mod Menu.';
    setStatus('${mod.name} added to the install queue.');
    buildCards();
  }

  function openGallery():Void
  {
    if (details == null || details.screenshots.length == 0 || gallery != null) return;
    showGallery([for (shot in details.screenshots) {image: shot, caption: '', url: null}]);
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
    videoButton.disabled = true;
    setStatus('Looking for videos of ${mod.name}...');
    YouTubeAPI.videosForMod(mod.name, embedded, videos ->
    {
      videoButton.disabled = false;
      if (selected == null || selected.id != mod.id) return;
      if (videos.length == 0)
      {
        setStatus('No videos found, opening YouTube.');
        funkin.util.WindowUtil.openURL(YouTubeAPI.searchPageUrl(YouTubeAPI.modQuery(mod.name)));
        return;
      }
      setStatus('${videos.length} video${videos.length == 1 ? '' : 's'} found.');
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

  function showGallery(items:Array<GalleryItem>):Void
  {
    if (items.length == 0 || gallery != null) return;
    galleryItems = items;
    final group:FlxSpriteGroup = new FlxSpriteGroup();
    group.cameras = [camOverlay];
    group.add(new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xE0000000));
    final image:FlxSprite = new FlxSprite().makeGraphic(4, 4, FlxColor.TRANSPARENT);
    group.add(image);
    final text:FlxText = new FlxText(0, FlxG.height - 92, FlxG.width, '', 18);
    text.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), 18, FlxColor.WHITE, CENTER, OUTLINE, 0xFF000000);
    group.add(text);
    add(group);
    gallery = group;
    galleryImage = image;
    galleryText = text;
    galleryIndex = 0;
    showScreenshot();
  }

  function showScreenshot():Void
  {
    final image:Null<FlxSprite> = galleryImage;
    if (image == null || galleryText == null || galleryItems.length == 0) return;
    galleryIndex = (galleryIndex + galleryItems.length) % galleryItems.length;
    final index:Int = galleryIndex;
    final item:GalleryItem = galleryItems[index];
    final hint:String = item.url != null ? 'tap the video to watch it, tap outside to close' : 'swipe or use the arrows, tap to close';
    galleryText.text = '${item.caption.length > 0 ? item.caption + '\n' : ''}${index + 1} / ${galleryItems.length}   $hint';
    galleryText.y = FlxG.height - galleryText.height - 12;
    GameBananaAPI.image(item.image, bytes ->
    {
      if (gallery == null || galleryIndex != index) return;
      try
      {
        final bitmap:Null<BitmapData> = BitmapData.fromBytes(bytes);
        if (bitmap == null) return;
        image.loadGraphic(bitmap);
        final scale:Float = Math.min((FlxG.width - 80) / image.frameWidth, (FlxG.height - 160) / image.frameHeight);
        image.scale.set(scale, scale);
        image.updateHitbox();
        image.screenCenter();
        image.y -= 30;
        image.antialiasing = true;
      }
      catch (e:Dynamic) {}
    });
  }

  function activateGalleryItem(x:Float, y:Float):Void
  {
    final item:Null<GalleryItem> = galleryItems[galleryIndex];
    final image:Null<FlxSprite> = galleryImage;
    if (item != null && item.url != null && image != null && x >= image.x && x <= image.x + image.width && y >= image.y && y <= image.y + image.height)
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
    remove(group);
    group.destroy();
    gallery = null;
    galleryImage = null;
    galleryText = null;
  }

  function cardAt(x:Float, y:Float):Int
  {
    for (i in 0...cards.length)
    {
      final background:FlxSprite = cards[i].background;
      if (x >= background.x && x <= background.x + background.width && y >= background.y && y <= background.y + background.height) return i;
    }
    return -1;
  }

  var lastPointerX:Float = 0;

  var lastPointerY:Float = 0;

  function trackPointer():Void
  {
    final current = TouchUtil.touch;
    if (current == null) return;
    final point = current.getScreenPosition(camBG);
    lastPointerX = point.x;
    lastPointerY = point.y;
    point.put();
  }

  function pointerX():Float
  {
    return lastPointerX;
  }

  function pointerY():Float
  {
    return lastPointerY;
  }

  function handlePointer(elapsed:Float):Void
  {
    trackPointer();
    if (TouchUtil.justPressed)
    {
      touchStartX = pointerX();
      touchStartY = pointerY();
      touchTime = 0;
      touchMoved = false;
      touchHandled = gallery == null && touchStartX < gridLeft;
      touchCard = touchHandled ? -1 : cardAt(touchStartX, touchStartY);
    }
    if (touchHandled) return;
    final dx:Float = pointerX() - touchStartX;
    final dy:Float = pointerY() - touchStartY;
    if (TouchUtil.pressed)
    {
      touchTime += elapsed;
      if (Math.abs(dx) > 18 || Math.abs(dy) > 18) touchMoved = true;
      if (!touchMoved && touchCard >= 0 && touchTime >= 0.5 && gallery == null)
      {
        touchHandled = true;
        selectCard(touchCard);
        DeviceSupport.haptic(LONG_PRESS);
        toggleFavorite();
      }
      return;
    }
    if (!TouchUtil.justReleased) return;
    touchHandled = true;
    if (Math.abs(dx) >= SWIPE_DISTANCE && Math.abs(dx) > Math.abs(dy) * 1.5)
    {
      if (gallery != null)
      {
        galleryIndex += dx < 0 ? 1 : -1;
        showScreenshot();
      }
      else
        changePage(dx < 0 ? 1 : -1);
      return;
    }
    if (touchMoved) return;
    if (gallery != null)
    {
      activateGalleryItem(pointerX(), pointerY());
      return;
    }
    if (touchCard >= 0) selectCard(touchCard);
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    final typing:Bool = FocusManager.instance.focus != null;
    if (typing)
    {
      if (FlxG.keys.justPressed.ENTER && FocusManager.instance.focus == searchField) runSearch(searchField.text ?? '');
      return;
    }

    handlePointer(elapsed);

    if (gallery != null)
    {
      if (controls.UI_RIGHT_P)
      {
        galleryIndex++;
        showScreenshot();
      }
      if (controls.UI_LEFT_P)
      {
        galleryIndex--;
        showScreenshot();
      }
      if (controls.ACCEPT_P && galleryItems[galleryIndex]?.url != null) funkin.util.WindowUtil.openURL(galleryItems[galleryIndex].url);
      else if (controls.BACK_P || controls.ACCEPT_P) closeGallery();
      return;
    }

    if (cards.length > 0)
    {
      if (controls.UI_RIGHT_P) selectCard(selectedIndex < 0 ? 0 : (selectedIndex + 1) % cards.length);
      if (controls.UI_LEFT_P) selectCard(selectedIndex <= 0 ? cards.length - 1 : selectedIndex - 1);
      if (controls.UI_DOWN_P) selectCard(selectedIndex < 0 ? 0 : Std.int(Math.min(cards.length - 1, selectedIndex + COLUMNS)));
      if (controls.UI_UP_P) selectCard(selectedIndex < 0 ? 0 : Std.int(Math.max(0, selectedIndex - COLUMNS)));
      if (controls.ACCEPT_P && details != null) installSelected(true);
    }
    if (FlxG.keys.justPressed.Q) changePage(-1);
    if (FlxG.keys.justPressed.E) changePage(1);
    if (FlxG.keys.justPressed.F) toggleFavorite();
    if (FlxG.keys.justPressed.V && selected != null) openVideos();
    if (controls.BACK_P) leave();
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
}

typedef GalleryItem =
{
  image:String,
  caption:String,
  url:Null<String>
}
#end
