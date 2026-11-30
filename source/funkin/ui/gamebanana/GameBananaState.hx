package funkin.ui.gamebanana;

#if (FEATURE_HAXEUI && FEATURE_ONE_CLICK_INSTALL && sys)
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.system.FlxAssets.FlxGraphicAsset;
import flixel.text.FlxText;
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

  var detailsBox:VBox;

  var nameLabel:Label;

  var statsLabel:Label;

  var tagDropDown:DropDown;

  var fileDropDown:DropDown;

  var fileLabel:Label;

  var installButton:Button;

  var descriptionArea:TextArea;

  var categoryIds:Array<Int> = [0];

  var categoryNames:Array<String> = ['All of Friday Night Funkin\''];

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

  override public function create():Void
  {
    camBG = new FunkinCamera('gamebananaBG');
    FlxG.cameras.reset(camBG);
    camUI = new FunkinCamera('gamebananaUI');
    camUI.bgColor = FlxColor.TRANSPARENT;
    FlxG.cameras.add(camUI, false);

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
    searchField.placeholder = 'Search mods or tags...';
    searchField.text = query;
    searchRow.addComponent(searchField);
    searchRow.addComponent(EditorUI.button('Search', () -> runSearch(searchField.text ?? '')));
    panel.addComponent(searchRow);

    categoryDropDown = EditorUI.dropDown(categoryNames, true);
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

    detailsBox = new VBox();
    detailsBox.percentWidth = 100;
    detailsBox.hidden = true;
    nameLabel = EditorUI.title('');
    detailsBox.addComponent(nameLabel);
    statsLabel = EditorUI.wrapLabel('');
    detailsBox.addComponent(statsLabel);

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
    installButton = EditorUI.button('Install', installSelected);
    actionRow.addComponent(installButton);
    actionRow.addComponent(EditorUI.button('Open Page', () ->
    {
      if (selected != null) funkin.util.WindowUtil.openURL(selected.url);
    }));
    detailsBox.addComponent(actionRow);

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
    page = 1;
    load();
  }

  function changePage(delta:Int):Void
  {
    if (delta > 0 && !hasMore) return;
    if (delta < 0 && page <= 1) return;
    page += delta;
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
    headerText.text = query.length > 0 ? 'Search: $query' : (category > 0 ? categoryNames[categoryIds.indexOf(category)] ?? 'GameBanana' : 'Friday Night Funkin\' mods');
    infoText.text = 'Loading...';
    setStatus('Loading page $page...');
    final onPage = (result:GameBananaPage) ->
    {
      if (current != requestId) return;
      loadedMods = result.mods;
      hasMore = !result.complete || page * GameBananaAPI.PER_PAGE < result.total;
      if (result.mods.length < GameBananaAPI.PER_PAGE && result.complete) hasMore = false;
      infoText.text = result.total > 0 ? '${GameBananaAPI.formatCount(result.total)} results - ${GameBananaAPI.sortName(sortMode)}' : GameBananaAPI.sortName(sortMode);
      setStatus(result.mods.length == 0 ? 'Nothing found here.' : 'Tap a mod to see its files.');
      buildCards();
    };
    final onError = (reason:String) ->
    {
      if (current != requestId) return;
      infoText.text = 'Could not load';
      setStatus(reason);
      loadedMods = [];
      buildCards();
    };
    if (query.length > 0) GameBananaAPI.search(query, page, onPage, onError);
    else
      GameBananaAPI.browse(page, sortMode, category, onPage, onError);
  }

  function visibleMods():Array<GameBananaMod>
  {
    return [for (mod in loadedMods) if (showMature || !mod.mature) mod];
  }

  function buildCards():Void
  {
    cardGroup.forEach(sprite -> sprite.destroy());
    cardGroup.clear();
    cards = [];
    selectedIndex = -1;

    final left:Float = PANEL_WIDTH + 20;
    final top:Float = 84;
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

      final title:FlxText = new FlxText(x + 6, y + thumbHeight + 4, cardWidth - 12, mod.name, 13);
      title.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), 13, FlxColor.WHITE, LEFT, OUTLINE, 0xFF000000);
      title.borderSize = 1;
      if (title.textField.numLines > 2)
      {
        var shortened:String = mod.name;
        while (shortened.length > 4 && title.textField.numLines > 2)
        {
          shortened = shortened.substr(0, shortened.length - 4);
          title.text = shortened + '...';
        }
      }
      cardGroup.add(title);

      final like:FlxSprite = new FlxSprite(x + 6, y + cardHeight - 20).loadGraphic(icon('like'));
      like.setGraphicSize(16, 16);
      like.updateHitbox();
      cardGroup.add(like);
      final meta:FlxText = new FlxText(x + 25, y + cardHeight - 21, cardWidth - 30, '${GameBananaAPI.formatCount(mod.likes)}  ${mod.author}', 11);
      meta.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), 11, 0xFFFFE08A, LEFT, OUTLINE, 0xFF000000);
      meta.borderSize = 1;
      cardGroup.add(meta);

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
          }
          catch (e:Dynamic) {}
        });
      }

      if (selected != null && selected.id == mod.id) highlight(index);
    }

    if (cards.length == 0)
    {
      final empty:FlxText = new FlxText(left, top + 40, areaWidth, 'No mods to show.', 22);
      empty.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), 22, FlxColor.WHITE, CENTER, OUTLINE, 0xFF000000);
      cardGroup.add(empty);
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
    FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), 0.5);
    detailsBox.hidden = false;
    nameLabel.text = mod.name;
    statsLabel.text = 'by ${mod.author}\n${mod.category}${mod.subCategory.length > 0 ? ' / ' + mod.subCategory : ''}';
    descriptionArea.text = 'Loading...';
    fileLabel.text = '';
    installButton.disabled = true;
    updatingControls = true;
    EditorUI.setItems(tagDropDown, mod.tags);
    EditorUI.setItems(fileDropDown, []);
    updatingControls = false;
    GameBananaAPI.details(mod.id, result ->
    {
      if (selected == null || selected.id != mod.id) return;
      details = result;
      final tags:Array<String> = mod.tags.concat([for (tag in result.mod.tags) if (!mod.tags.contains(tag)) tag]);
      if (mod.subCategory.length > 0 && !tags.contains(mod.subCategory)) tags.push(mod.subCategory);
      statsLabel.text = 'by ${mod.author}\n${mod.category}${mod.subCategory.length > 0 ? ' / ' + mod.subCategory : ''}\n'
        + '${GameBananaAPI.formatCount(result.downloads)} downloads  ${GameBananaAPI.formatCount(mod.likes)} likes  ${GameBananaAPI.formatCount(mod.views)} views';
      var text:String = result.description.length > 0 ? result.description : 'No description.';
      if (result.requirements.length > 0) text = 'Requires: ${result.requirements.join(', ')}\n\n$text';
      descriptionArea.text = text;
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

  function fileTitle(file:GameBananaFile):String
  {
    return '${file.name} (${GameBananaAPI.formatSize(file.size)})';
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
      return;
    }
    final lines:Array<String> = ['${GameBananaAPI.formatCount(file.downloads)} downloads'];
    if (file.description.length > 0) lines.push(file.description);
    if (!file.installable) lines.push('This file type cannot be installed here, use Open Page.');
    fileLabel.text = lines.join('\n');
    installButton.disabled = !file.installable;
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
    OneClickInstallHandler.enqueue(request);
    FunkinSound.playOnce(Paths.sound('ui/main-menu/confirm-menu').toFlxSoundAsset());
    leave();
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

    if (TouchUtil.justPressed)
    {
      for (i in 0...cards.length)
      {
        if (TouchUtil.overlapsComplex(cards[i].background, camBG))
        {
          selectCard(i);
          break;
        }
      }
    }

    if (cards.length > 0)
    {
      if (controls.UI_RIGHT_P) selectCard(selectedIndex < 0 ? 0 : (selectedIndex + 1) % cards.length);
      if (controls.UI_LEFT_P) selectCard(selectedIndex <= 0 ? cards.length - 1 : selectedIndex - 1);
      if (controls.UI_DOWN_P) selectCard(selectedIndex < 0 ? 0 : Std.int(Math.min(cards.length - 1, selectedIndex + COLUMNS)));
      if (controls.UI_UP_P) selectCard(selectedIndex < 0 ? 0 : Std.int(Math.max(0, selectedIndex - COLUMNS)));
      if (controls.ACCEPT_P && details != null) installSelected();
    }
    if (FlxG.keys.justPressed.Q) changePage(-1);
    if (FlxG.keys.justPressed.E) changePage(1);
    if (controls.BACK_P) leave();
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
}
#end
