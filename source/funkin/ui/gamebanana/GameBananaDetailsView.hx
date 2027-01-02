package funkin.ui.gamebanana;

#if (FEATURE_ONE_CLICK_INSTALL && sys)
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.group.FlxGroup;
import flixel.group.FlxSpriteGroup;
import flixel.input.FlxDragScroll;
import flixel.input.FlxPointers;
import flixel.math.FlxMath;
import flixel.math.FlxRect;
import flixel.text.FlxText;
import flixel.tweens.FlxTween;
import flixel.ui.FlxFocusGroup;
import flixel.ui.FlxPanel;
import flixel.ui.FlxScrollBar;
import flixel.util.FlxColor;
import flixel.util.FlxDirection;
import flixel.util.FlxSpriteUtil;
import funkin.modding.install.ModInstallQueue;
import funkin.ui.gamebanana.GameBananaAPI;
import funkin.util.mobile.DeviceSupport;

using StringTools;

class GameBananaDetailsView extends FlxGroup
{
  static final SIDE_WIDTH:Float = 372;

  static final STRIP_HEIGHT:Float = 52;

  static final FILE_HEIGHT:Float = 48;

  static final MAX_DESCRIPTION:Int = 6000;

  public var mod(default, null):Null<GameBananaMod> = null;

  public var details(default, null):Null<GameBananaDetails> = null;

  public final focus:FlxFocusGroup<FlxObject> = new FlxFocusGroup();

  public var onAction:Null<String->Void> = null;

  public var onPicture:Null<Int->Void> = null;

  public var enabled:Bool = true;

  public final preview:FlxSprite;

  public var pictures(default, null):Array<String> = [];

  public var pictureIndex(default, null):Int = 0;

  public var installButton(default, null):GameBananaButton;

  final thumbs:GameBananaThumbs;

  final x:Float;

  final y:Float;

  final mainWidth:Float;

  final bottom:Float;

  final sideX:Float;

  final previewHeight:Float;

  final previewPanel:FlxPanel;

  final counterPanel:FlxPanel;

  final counterText:FlxText;

  final strip:FlxSpriteGroup;

  final description:FlxText;

  final descriptionCamera:FlxCamera;

  final descriptionView:FlxRect;

  final scroller:FlxDragScroll;

  final scrollBar:FlxScrollBar;

  final nameText:FlxText;

  final infoText:FlxText;

  final noteText:FlxText;

  final stats:Array<{icon:FlxSprite, text:FlxText}> = [];

  final filesTitle:FlxText;

  final fileLayer:FlxTypedGroup<GameBananaButton>;

  final buttons:Array<GameBananaButton> = [];

  var fileIndex:Int = 0;

  var fileFirst:Int = 0;

  var fileRows:Int = 1;

  var filesY:Float = 0;

  var stripItems:Array<{index:Int, frame:FlxPanel}> = [];

  public function new(x:Float, y:Float, width:Float, bottom:Float, thumbs:GameBananaThumbs)
  {
    super();
    this.x = x;
    this.y = y;
    this.bottom = bottom;
    this.thumbs = thumbs;
    mainWidth = width - SIDE_WIDTH - 20;
    sideX = x + mainWidth + 20;
    previewHeight = Math.min(Math.ffloor(mainWidth * 9 / 16), (bottom - y) * 0.6);

    previewPanel = new FlxPanel(x, y, mainWidth, previewHeight, 12, 0xFF0A0D14);
    previewPanel.setBorder(3, FlxColor.TRANSPARENT).setShadow(14, 0x70000000, 0, 5);
    previewPanel.scrollFactor.set();
    add(previewPanel);
    preview = new FlxSprite(x, y);
    preview.scrollFactor.set();
    add(preview);
    counterPanel = new FlxPanel(x + 12, y + previewHeight - 38, 60, 26, 13, 0xD0101420);
    counterPanel.scrollFactor.set();
    add(counterPanel);
    counterText = GameBananaTheme.text(x + 24, y + previewHeight - 34, 0, 13, GameBananaTheme.TEXT, true);
    add(counterText);
    strip = new FlxSpriteGroup();
    strip.scrollFactor.set();
    add(strip);

    final textY:Float = y + previewHeight + STRIP_HEIGHT + 22;
    final textPanel:FlxPanel = new FlxPanel(x, textY, mainWidth, bottom - textY, 12, GameBananaTheme.PANEL);
    textPanel.scrollFactor.set();
    add(textPanel);
    descriptionView = FlxRect.get(x + 16, textY + 10, mainWidth - 32, bottom - textY - 20);
    descriptionCamera = new FlxCamera(descriptionView.x, descriptionView.y, Std.int(descriptionView.width), Std.int(descriptionView.height));
    descriptionCamera.bgColor = FlxColor.TRANSPARENT;
    FlxG.cameras.add(descriptionCamera, false);
    description = GameBananaTheme.text(0, 0, descriptionView.width - 18, 15, 0xFFDCE1EE);
    description.scrollFactor.set(1, 1);
    description.cameras = [descriptionCamera];
    add(description);
    scroller = new FlxDragScroll(Y, FlxRect.get(x, textY, mainWidth, bottom - textY), descriptionCamera);
    scroller.wheelStep = 90;
    add(scroller);
    scrollBar = new FlxScrollBar(x + mainWidth - 14, textY + 12, bottom - textY - 24, descriptionView.height, scroller, 6, true, GameBananaTheme.MUTED);
    scroller.canDrag = state -> state.x < scrollBar.track.x - scrollBar.padding;
    add(scrollBar);

    final sidePanel:FlxPanel = new FlxPanel(sideX, y, SIDE_WIDTH, bottom - y, 12, GameBananaTheme.PANEL);
    sidePanel.setShadow(14, 0x70000000, 0, 5);
    sidePanel.scrollFactor.set();
    add(sidePanel);
    nameText = GameBananaTheme.text(sideX + 18, y + 14, SIDE_WIDTH - 36, 24, GameBananaTheme.TEXT, true);
    add(nameText);
    infoText = GameBananaTheme.text(sideX + 18, 0, SIDE_WIDTH - 36, 14, GameBananaTheme.MUTED);
    add(infoText);
    noteText = GameBananaTheme.text(sideX + 18, 0, SIDE_WIDTH - 36, 13, GameBananaTheme.YELLOW);
    add(noteText);
    for (name in ['download', 'like', 'eye'])
    {
      final icon:FlxSprite = GameBananaTheme.icon(name, 0, 0, 18, name == 'like' ? GameBananaTheme.YELLOW : GameBananaTheme.MUTED);
      final text:FlxText = GameBananaTheme.text(0, 0, 0, 14, GameBananaTheme.TEXT, true);
      add(icon);
      add(text);
      stats.push({icon: icon, text: text});
    }
    installButton = new GameBananaButton('install', sideX + 16, 0, SIDE_WIDTH - 32, 54, 'Install', 'download', true, 20, GameBananaTheme.GREEN);
    installButton.scrollFactor.set();
    installButton.strong = true;
    installButton.onPress = () -> run(installButton.enabled ? installState() : '');
    add(installButton);
    filesTitle = GameBananaTheme.text(sideX + 18, 0, SIDE_WIDTH - 36, 14, GameBananaTheme.MUTED, true);
    add(filesTitle);
    fileLayer = new FlxTypedGroup<GameBananaButton>();
    add(fileLayer);

    final half:Float = (SIDE_WIDTH - 32 - 8) / 2;
    final entries:Array<{id:String, name:String, icon:String}> = [
      {id: 'favorite', name: 'Favorite', icon: 'heart'},
      {id: 'videos', name: 'Videos', icon: 'video'},
      {id: 'author', name: 'Author', icon: 'person'},
      {id: 'website', name: 'Web page', icon: 'globe'},
      {id: 'pictures', name: 'Pictures', icon: 'eye'},
      {id: 'mirror', name: 'Mirror', icon: 'link'}
    ];
    for (index in 0...entries.length)
    {
      final entry = entries[index];
      final button:GameBananaButton = new GameBananaButton(entry.id, sideX + 16 + (index % 2) * (half + 8), bottom - 154 + Std.int(index / 2) * 48, half, 42,
        entry.name, entry.icon, true, 14);
      button.scrollFactor.set();
      button.onPress = () -> run(entry.id);
      buttons.push(button);
      add(button);
    }

    focus.onFocus.add((next, previous) ->
    {
      mark(previous, false);
      mark(next, true);
    });
    focus.filter = item -> item.exists && item.visible && (!(item is GameBananaButton) || (cast item : GameBananaButton).enabled);
    show(false);
  }

  function mark(item:Null<FlxObject>, on:Bool):Void
  {
    if (item == null || item.destroyed) return;
    if (item is GameBananaButton) (cast item : GameBananaButton).focused = on;
    else if (item == previewPanel) previewPanel.borderColor = on ? GameBananaTheme.YELLOW : FlxColor.TRANSPARENT;
  }

  function run(id:String):Void
  {
    if (id == 'pictures')
    {
      if (onPicture != null && pictures.length > 0) onPicture(pictureIndex);
      return;
    }
    if (id.length > 0 && onAction != null) onAction(id);
  }

  public function show(value:Bool):Void
  {
    visible = value;
    active = value;
    descriptionCamera.visible = value;
    if (!value)
    {
      mod = null;
      details = null;
    }
  }

  public function open(mod:GameBananaMod):Void
  {
    this.mod = mod;
    details = null;
    fileIndex = 0;
    fileFirst = 0;
    pictures = mod.thumbnail != null ? [mod.thumbnail] : [];
    pictureIndex = 0;
    show(true);
    preview.visible = false;
    noteText.text = '';
    setDescription('Loading...');
    layoutSide();
    buildStrip();
    showPicture();
    rebuildFocus();
    focus.focus(null);
    focus.focus(installButton);
    GameBananaAPI.details(mod.id, result ->
    {
      if (destroyed || this.mod != mod) return;
      receive(result);
    }, reason ->
    {
      if (destroyed || this.mod != mod) return;
      setDescription(DeviceSupport.online ? reason : 'No internet connection.');
      filesTitle.text = 'Files could not be loaded';
    });
  }

  function receive(result:GameBananaDetails):Void
  {
    final mod:Null<GameBananaMod> = this.mod;
    if (mod == null) return;
    details = result;
    GameBananaLibrary.refresh(result);
    pictures = (mod.thumbnail != null && result.screenshots.length == 0 ? [mod.thumbnail] : []).concat(result.screenshots);
    final best:Null<GameBananaFile> = GameBananaInstall.bestFile(result.files);
    if (best != null) fileIndex = result.files.indexOf(best);
    var text:String = result.description.length > 0 ? result.description : 'No description.';
    if (result.requirements.length > 0) text = 'Needs: ${result.requirements.join(', ')}\n\n$text';
    if (result.credits.length > 0) text += '\n\nCredits\n${result.credits.join('\n')}';
    if (result.license.length > 0) text += '\n\nLicense\n${GameBananaAPI.htmlToText(result.license)}';
    setDescription(text);
    pictureIndex = 0;
    layoutSide();
    buildStrip();
    showPicture();
    rebuildFocus();
    focus.focus(installButton.enabled ? installButton : buttons[0]);
  }

  function setDescription(text:String):Void
  {
    description.text = text.length > MAX_DESCRIPTION ? text.substr(0, MAX_DESCRIPTION).rtrim() + '…\n\nRead the rest on the web page.' : text;
    scroller.setContentSize(descriptionView.width, description.height + 6, descriptionView.width, descriptionView.height);
    scroller.scrollTo(0, 0, 0);
  }

  public function scrollText(pages:Float):Void
  {
    scroller.scrollTo(0, scroller.scrollY + descriptionView.height * pages, 0.2);
  }

  public function installState():String
  {
    final mod:Null<GameBananaMod> = this.mod;
    if (mod == null) return 'install';
    final task:Null<ModInstallTask> = ModInstallQueue.forGameBanana(mod.id);
    if (task != null && !task.finished) return 'cancel';
    if (GameBananaLibrary.hasUpdate(mod)) return 'update';
    if (GameBananaLibrary.linkedFolders(mod.id).length > 0) return 'reinstall';
    return 'install';
  }

  public function selectedFile():Null<GameBananaFile>
  {
    final details:Null<GameBananaDetails> = this.details;
    if (details == null || details.files.length == 0) return null;
    return details.files[Std.int(FlxMath.bound(fileIndex, 0, details.files.length - 1))];
  }

  function layoutSide():Void
  {
    final mod:Null<GameBananaMod> = this.mod;
    if (mod == null) return;
    final details:Null<GameBananaDetails> = this.details;
    nameText.size = 24;
    nameText.text = mod.name;
    while (nameText.size > 15 && nameText.textField.numLines > 2)
      nameText.size -= 2;
    var line:Float = nameText.y + nameText.height + 2;

    final info:Array<String> = ['by ${mod.author}'];
    final kind:Array<String> = [];
    if (mod.category.length > 0) kind.push(mod.subCategory.length > 0 ? '${mod.category} / ${mod.subCategory}' : mod.category);
    if (details != null && details.version.length > 0) kind.push('v${details.version.replace('v', '')}');
    if (mod.mature) kind.push('18+');
    if (kind.length > 0) info.push(kind.join('  ·  '));
    final date:String = GameBananaTheme.ago(Math.max(mod.dateModified, mod.dateAdded));
    if (date.length > 0) info.push('Updated $date');
    infoText.text = info.join('\n');
    infoText.y = line;
    line += infoText.height + 8;

    final values:Array<Int> = [details == null ? 0 : details.downloads, mod.likes, mod.views];
    var statX:Float = sideX + 18;
    for (index in 0...stats.length)
    {
      final stat = stats[index];
      stat.icon.visible = stat.text.visible = values[index] > 0;
      if (values[index] <= 0) continue;
      stat.text.text = GameBananaAPI.formatCount(values[index]);
      stat.icon.setPosition(statX, line);
      stat.text.setPosition(statX + 24, line);
      statX += 24 + stat.text.width + 18;
    }
    line += 28;

    noteText.y = line;
    refreshInstall();
    line += noteText.text.length > 0 ? noteText.height + 6 : 0;
    installButton.setPosition(sideX + 16, line);
    line += 66;
    filesTitle.y = line;
    filesY = line + 24;
    fileRows = Std.int(Math.max(1, Math.floor((bottom - 162 - filesY) / FILE_HEIGHT)));
    buildFiles();
  }

  public function refreshInstall():Void
  {
    final mod:Null<GameBananaMod> = this.mod;
    if (mod == null) return;
    final state:String = installState();
    final file:Null<GameBananaFile> = selectedFile();
    final task:Null<ModInstallTask> = ModInstallQueue.forGameBanana(mod.id);
    final notes:Array<String> = [];
    installButton.accent = switch (state)
    {
      case 'cancel': GameBananaTheme.RED;
      case 'update': GameBananaTheme.YELLOW;
      case 'reinstall': GameBananaTheme.BLUE;
      default: GameBananaTheme.GREEN;
    };
    installButton.setIcon(state == 'cancel' ? 'close' : (state == 'update' || state == 'reinstall' ? 'update' : 'download'));
    installButton.enabled = state == 'cancel' || file != null && file.installable;
    installButton.setText(switch (state)
    {
      case 'cancel': 'Cancel';
      case 'update': 'Update';
      case 'reinstall': 'Install again';
      default: details == null ? 'Loading...' : 'Install';
    });
    installButton.repaint();
    if (state == 'update') notes.push('There is an update for this mod.');
    else if (state == 'reinstall') notes.push('Installed: ${GameBananaLibrary.linkedFolders(mod.id).join(', ')}');
    if (task != null) notes.push(task.message);
    if (details != null && file == null) notes.push('This mod has no files to download.');
    if (file != null)
    {
      if (file.problem != null) notes.push(file.problem);
      else if (file.archived) notes.push('This is an older file.');
      else if (DeviceSupport.metered && file.size > 50 * 1024 * 1024) notes.push('Big file and you are on mobile data.');
    }
    final text:String = notes.join('\n');
    final before:Float = noteText.text.length > 0 ? noteText.height : 0;
    if (noteText.text != text) noteText.text = text;
    final after:Float = text.length > 0 ? noteText.height : 0;
    if (before != after && installButton.y > 0) shiftSide(noteText.y + (after > 0 ? after + 6 : 0));
    final favorite:Bool = GameBananaLibrary.isFavorite(mod.id);
    buttons[0].setIcon(favorite ? 'heart-full' : 'heart');
    buttons[0].setText(favorite ? 'Favorited' : 'Favorite');
    buttons[0].chosen = favorite;
    buttons[4].enabled = pictures.length > 0;
    buttons[5].enabled = details != null && details.alternateSources.length > 0;
  }

  function shiftSide(top:Float):Void
  {
    installButton.setPosition(sideX + 16, top);
    filesTitle.y = top + 66;
    filesY = filesTitle.y + 24;
    fileRows = Std.int(Math.max(1, Math.floor((bottom - 162 - filesY) / FILE_HEIGHT)));
    buildFiles();
    rebuildFocus();
  }

  function buildFiles():Void
  {
    final wasFile:Bool = focus.current != null && focus.current is GameBananaButton && (cast focus.current : GameBananaButton).id.startsWith('file');
    for (button in fileLayer.members.copy())
      if (button != null)
      {
        focus.remove(button);
        button.destroy();
      }
    fileLayer.clear();
    final files:Array<GameBananaFile> = details == null ? [] : details.files;
    if (details == null)
    {
      filesTitle.text = 'Looking for files...';
      return;
    }
    fileFirst = Std.int(FlxMath.bound(fileFirst, Math.max(0, fileIndex - fileRows + 1), Math.min(fileIndex, Math.max(0, files.length - fileRows))));
    filesTitle.text = files.length == 0 ? '' : (files.length > fileRows ? 'Files  ${fileFirst + 1}-${Std.int(Math.min(files.length, fileFirst + fileRows))} of ${files.length}' : 'Files');
    for (row in 0...Std.int(Math.min(fileRows, files.length - fileFirst)))
    {
      final index:Int = fileFirst + row;
      final file:GameBananaFile = files[index];
      final button:GameBananaButton = new GameBananaButton('file$index', sideX + 16, filesY + row * FILE_HEIGHT, SIDE_WIDTH - 32, FILE_HEIGHT - 6,
        GameBananaTheme.shorten(file.name, 34), 'file', false, 13, GameBananaTheme.BLUE, true);
      button.scrollFactor.set();
      button.setCounter(GameBananaAPI.formatSize(file.size));
      button.chosen = index == fileIndex;
      button.enabled = true;
      button.onPress = () -> chooseFile(index);
      fileLayer.add(button);
      if (wasFile && index == fileIndex) focus.focus(button);
    }
  }

  public function chooseFile(index:Int):Void
  {
    final details:Null<GameBananaDetails> = this.details;
    if (details == null || details.files.length == 0) return;
    fileIndex = Std.int(FlxMath.bound(index, 0, details.files.length - 1));
    GameBananaTheme.playMove();
    refreshInstall();
    buildFiles();
    rebuildFocus();
    for (button in fileLayer.members)
      if (button != null && button.id == 'file$fileIndex') focus.focus(button);
  }

  function rebuildFocus():Void
  {
    focus.items.resize(0);
    focus.add(installButton);
    for (button in fileLayer.members)
      if (button != null) focus.add(button);
    for (button in buttons)
      focus.add(button);
    if (pictures.length > 0) focus.add(previewPanel);
  }

  public function move(direction:FlxDirection):Void
  {
    final current:Null<FlxObject> = focus.current;
    if (current is GameBananaButton && (cast current : GameBananaButton).id.startsWith('file') && details != null)
    {
      final index:Int = Std.parseInt((cast current : GameBananaButton).id.substr(4)) ?? 0;
      if (direction == DOWN && index == fileFirst + fileRows - 1 && index < details.files.length - 1)
      {
        chooseFile(index + 1);
        return;
      }
      if (direction == UP && index == fileFirst && index > 0)
      {
        chooseFile(index - 1);
        return;
      }
    }
    if (focus.move(direction)) GameBananaTheme.playMove();
  }

  public function accept():Void
  {
    final current:Null<FlxObject> = focus.current;
    if (current == null) return;
    if (current == previewPanel) run('pictures');
    else if (current is GameBananaButton) (cast current : GameBananaButton).press();
  }

  function buildStrip():Void
  {
    for (sprite in strip.members.copy())
      if (sprite != null) sprite.destroy();
    strip.clear();
    stripItems = [];
    final count:Int = pictures.length;
    counterPanel.visible = counterText.visible = count > 1;
    if (count < 2) return;
    final itemWidth:Float = STRIP_HEIGHT * 16 / 9;
    final fits:Int = Std.int(Math.max(1, Math.floor((mainWidth + 8) / (itemWidth + 8))));
    final first:Int = Std.int(FlxMath.bound(pictureIndex - Std.int(fits / 2), 0, Math.max(0, count - fits)));
    final top:Float = y + previewHeight + 11;
    for (slot in 0...Std.int(Math.min(fits, count)))
    {
      final index:Int = first + slot;
      final left:Float = x + slot * (itemWidth + 8);
      final frame:FlxPanel = new FlxPanel(left, top, itemWidth, STRIP_HEIGHT, 6, 0xFF0A0D14);
      frame.setBorder(2, index == pictureIndex ? GameBananaTheme.YELLOW : FlxColor.TRANSPARENT);
      strip.add(frame);
      stripItems.push({index: index, frame: frame});
      final picture:FlxSprite = new FlxSprite(left, top);
      picture.visible = false;
      strip.add(picture);
      thumbs.load(pictures[index], graphic ->
      {
        if (destroyed || picture.destroyed) return;
        picture.loadGraphic(graphic);
        FlxSpriteUtil.coverIn(picture, left + 3, top + 3, itemWidth - 6, STRIP_HEIGHT - 6);
        picture.antialiasing = true;
        picture.scrollFactor.set();
        picture.alpha = index == pictureIndex ? 1 : 0.65;
        picture.visible = true;
      });
    }
  }

  function showPicture():Void
  {
    final count:Int = pictures.length;
    if (count == 0)
    {
      preview.loadGraphic(GameBananaTheme.image('no-preview'));
      fitPreview();
      return;
    }
    final index:Int = pictureIndex;
    counterText.text = '${index + 1} / $count';
    counterPanel.resize(counterText.width + 24, 26);
    final current:Null<GameBananaMod> = mod;
    thumbs.load(pictures[index], graphic ->
    {
      if (destroyed || mod != current || pictureIndex != index) return;
      preview.loadGraphic(graphic);
      fitPreview();
      preview.alpha = 0.25;
      FlxTween.glide(preview, {alpha: 1}, 0.18);
    });
  }

  function fitPreview():Void
  {
    preview.clipRect = null;
    FlxSpriteUtil.containIn(preview, x + 5, y + 5, mainWidth - 10, previewHeight - 10);
    preview.antialiasing = true;
    preview.scrollFactor.set();
    preview.visible = true;
  }

  public function changePicture(amount:Int):Void
  {
    final count:Int = pictures.length;
    if (count < 2) return;
    pictureIndex = ((pictureIndex + amount) % count + count) % count;
    GameBananaTheme.playMove();
    buildStrip();
    showPicture();
  }

  override public function update(elapsed:Float):Void
  {
    scroller.active = enabled;
    super.update(elapsed);
  }

  public function hover(pointX:Float, pointY:Float):Void
  {
    final item:Null<FlxObject> = focus.itemAt(pointX, pointY);
    if (item != null && focus.focus(item)) GameBananaTheme.playMove();
  }

  public function tap(pointX:Float, pointY:Float):Void
  {
    for (entry in stripItems)
    {
      if (pointX < entry.frame.x || pointY < entry.frame.y || pointX > entry.frame.x + entry.frame.width || pointY > entry.frame.y + entry.frame.height) continue;
      if (entry.index != pictureIndex) changePicture(entry.index - pictureIndex);
      return;
    }
    final item:Null<FlxObject> = focus.itemAt(pointX, pointY);
    if (item == null) return;
    focus.focus(item);
    accept();
  }

  public function overPreview(pointX:Float, pointY:Float):Bool
  {
    return pointX >= previewPanel.x && pointY >= previewPanel.y && pointX <= previewPanel.x + previewPanel.width && pointY <= previewPanel.y + previewPanel.height;
  }

  override public function destroy():Void
  {
    focus.destroy();
    super.destroy();
  }
}
#end
