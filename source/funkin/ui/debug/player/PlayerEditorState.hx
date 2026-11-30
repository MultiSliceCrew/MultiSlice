package funkin.ui.debug.player;

#if FEATURE_HAXEUI
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.data.freeplay.player.PlayerRegistry;
import funkin.graphics.FunkinCamera;
import funkin.input.Cursor;
import funkin.ui.PixelatedIcon;
import funkin.ui.debug.EditorUI;
import funkin.util.FileUtil;
import haxe.Json;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.NumberStepper;
import haxe.ui.components.TextField;
import haxe.ui.containers.HBox;
import haxe.ui.containers.ScrollView;
import haxe.ui.containers.VBox;
import haxe.ui.focus.FocusManager;

class PlayerEditorState extends UIState
{
  static final PANEL_WIDTH:Int = 440;

  static final SLOTS_PER_PAGE:Int = 9;

  static final SLOT_SIZE:Int = 128;

  static final SLOT_GAP:Int = 44;

  static final PLAYER_PATH:String = 'gameplay/playable-characters/';

  static final RESULT_RANKS:Array<String> = ['PERFECT_GOLD', 'PERFECT', 'EXCELLENT', 'GREAT', 'GOOD', 'SHIT'];

  var data:Dynamic;

  var playerId:String = 'bf';

  var camPreview:FunkinCamera;

  var camUI:FunkinCamera;

  var slotBoxes:Array<FlxSprite> = [];

  var slotIcons:Array<PixelatedIcon> = [];

  var slotLabels:Array<FlxText> = [];

  var pageText:FlxText;

  var nameText:FlxText;

  var infoText:FlxText;

  var currentPage:Int = 0;

  var resolvedPosition:Int = 0;

  var occupants:Map<Int, String> = [];

  var syncing:Bool = false;

  var refreshTimer:Float = -1;

  var playerDropDown:DropDown;

  var idField:TextField;

  var nameField:TextField;

  var ownedField:TextField;

  var unlockedCheck:CheckBox;

  var showUnownedCheck:CheckBox;

  var stickerField:TextField;

  var styleField:TextField;

  var charSelectCheck:CheckBox;

  var positionStepper:NumberStepper;

  var assetField:TextField;

  var iconXStepper:NumberStepper;

  var iconYStepper:NumberStepper;

  var gfAssetField:TextField;

  var visualizerCheck:CheckBox;

  var djAssetField:TextField;

  var djText1Field:TextField;

  var djText2Field:TextField;

  var djText3Field:TextField;

  var djDelayStepper:NumberStepper;

  var musicFields:Map<String, TextField> = [];

  var statusLabel:Label;

  public function new(?initialPlayer:String)
  {
    super();
    if (initialPlayer != null) playerId = initialPlayer;
  }

  override public function create():Void
  {
    FlxG.sound.music?.stop();

    final camBackground:FunkinCamera = new FunkinCamera('playerEditorBackground');
    camBackground.bgColor = 0xFF101018;
    camPreview = new FunkinCamera('playerEditorPreview', PANEL_WIDTH, 0, FlxG.width - PANEL_WIDTH, FlxG.height);
    camPreview.bgColor = 0xFF2A2140;
    camUI = new FunkinCamera('playerEditorUI');
    camUI.bgColor.alpha = 0;

    FlxG.cameras.reset(camBackground);
    FlxG.cameras.add(camPreview, true);
    FlxG.cameras.add(camUI, false);
    FlxG.cameras.setDefaultDrawTarget(camBackground, false);
    FlxG.cameras.setDefaultDrawTarget(camPreview, true);

    super.create();

    root.cameras = [camUI];
    root.scrollFactor.set();

    buildPreview();
    buildPanel();

    if (!loadPlayer(playerId)) newPlayer();

    #if FEATURE_TOUCH_CONTROLS
    addBackButton(FlxG.width - 230, FlxG.height - 160, FlxColor.WHITE, exitEditor, 0.5);
    #end

    Cursor.show();
  }

  function buildPreview():Void
  {
    final width:Float = FlxG.width - PANEL_WIDTH;
    final gridWidth:Float = SLOT_SIZE * 3 + SLOT_GAP * 2;
    final startX:Float = (width - gridWidth) / 2;
    final startY:Float = 150;

    nameText = new FlxText(0, 30, width, '', 40);
    nameText.alignment = CENTER;
    nameText.setBorderStyle(OUTLINE, FlxColor.BLACK, 3);
    nameText.cameras = [camPreview];
    add(nameText);

    pageText = new FlxText(0, 90, width, '', 20);
    pageText.alignment = CENTER;
    pageText.color = 0xFFBBBBDD;
    pageText.cameras = [camPreview];
    add(pageText);

    for (i in 0...SLOTS_PER_PAGE)
    {
      final column:Int = i % 3;
      final line:Int = Std.int(i / 3);
      final x:Float = startX + column * (SLOT_SIZE + SLOT_GAP);
      final y:Float = startY + line * (SLOT_SIZE + SLOT_GAP);

      final box:FlxSprite = new FlxSprite(x, y).makeGraphic(SLOT_SIZE, SLOT_SIZE, FlxColor.WHITE);
      box.cameras = [camPreview];
      add(box);
      slotBoxes.push(box);

      final icon:PixelatedIcon = new PixelatedIcon(x, y);
      icon.cameras = [camPreview];
      icon.visible = false;
      add(icon);
      slotIcons.push(icon);

      final label:FlxText = new FlxText(x - SLOT_GAP / 2, y + SLOT_SIZE + 2, SLOT_SIZE + SLOT_GAP, '', 14);
      label.alignment = CENTER;
      label.cameras = [camPreview];
      add(label);
      slotLabels.push(label);
    }

    infoText = new FlxText(20, startY + 3 * (SLOT_SIZE + SLOT_GAP) + 10, width - 40, '', 16);
    infoText.alignment = CENTER;
    infoText.color = 0xFFEEEEEE;
    infoText.cameras = [camPreview];
    add(infoText);
  }

  function buildPanel():Void
  {
    final scroll:ScrollView = new ScrollView();
    scroll.width = PANEL_WIDTH;
    scroll.height = FlxG.height;
    scroll.percentContentWidth = 100;
    if (funkin.ui.haxeui.HaxeUITouch.enabled) scroll.scrollMode = haxe.ui.constants.ScrollMode.INERTIAL;
    scroll.cameras = [camUI];
    scroll.scrollFactor.set();
    add(scroll);

    final panel:VBox = new VBox();
    panel.percentWidth = 100;
    panel.customStyle.paddingLeft = 8;
    panel.customStyle.paddingRight = 8;
    panel.customStyle.paddingTop = 8;
    panel.customStyle.paddingBottom = 8;
    scroll.addComponent(panel);

    panel.addComponent(EditorUI.title('Player Editor'));

    final fileRow:HBox = EditorUI.row();
    fileRow.addComponent(EditorUI.button('New', newPlayer));
    fileRow.addComponent(EditorUI.button('Open', openFile));
    fileRow.addComponent(EditorUI.button('Save', saveFile));
    fileRow.addComponent(EditorUI.button('Validate', () -> validate(true)));
    panel.addComponent(fileRow);

    playerDropDown = EditorUI.dropDown(listPlayers(), true);
    panel.addComponent(EditorUI.labeled('Player', playerDropDown));
    final loadRow:HBox = EditorUI.row();
    loadRow.addComponent(EditorUI.button('Load Player', () -> loadPlayer(EditorUI.selectedId(playerDropDown, playerId))));
    loadRow.addComponent(EditorUI.button('Duplicate', duplicatePlayer));
    panel.addComponent(loadRow);

    panel.addComponent(EditorUI.title('Info'));
    idField = EditorUI.textField('', 'my-player');
    idField.onChange = _ -> if (!syncing)
    {
      playerId = cleanId(idField.text);
      queueRefresh();
    };
    panel.addComponent(EditorUI.labeled('ID', idField));
    nameField = EditorUI.textField('');
    nameField.onChange = _ -> if (!syncing)
    {
      data.name = nameField.text;
      queueRefresh();
    };
    panel.addComponent(EditorUI.labeled('Name', nameField));
    ownedField = EditorUI.textField('', 'bf, bf-pixel, bf-holding-gf');
    ownedField.onChange = _ -> if (!syncing) data.ownedChars = splitList(ownedField.text);
    panel.addComponent(EditorUI.labeled('Owned Characters', ownedField));
    panel.addComponent(EditorUI.wrapLabel('Stage characters that count as this player, separated by commas.'));
    final flagRow:HBox = EditorUI.row();
    unlockedCheck = EditorUI.check('Unlocked', true, value -> if (!syncing) data.unlocked = value);
    showUnownedCheck = EditorUI.check('Show Unowned Songs', false, value -> if (!syncing) data.showUnownedChars = value);
    flagRow.addComponent(unlockedCheck);
    flagRow.addComponent(showUnownedCheck);
    panel.addComponent(flagRow);
    stickerField = EditorUI.textField('', funkin.util.Constants.DEFAULT_STICKER_PACK);
    stickerField.onChange = _ -> if (!syncing) setOrDelete(data, 'stickerPack', stickerField.text);
    panel.addComponent(EditorUI.labeled('Sticker Pack', stickerField));
    styleField = EditorUI.textField('', funkin.util.Constants.DEFAULT_FREEPLAY_STYLE);
    styleField.onChange = _ -> if (!syncing) setOrDelete(data, 'freeplayStyle', styleField.text);
    panel.addComponent(EditorUI.labeled('Freeplay Style', styleField));

    panel.addComponent(EditorUI.title('Character Select'));
    charSelectCheck = EditorUI.check('Show in Character Select', true, value -> if (!syncing) toggleCharSelect(value));
    panel.addComponent(charSelectCheck);
    positionStepper = EditorUI.stepper(0, 0, 98, 1, 0);
    positionStepper.onChange = _ -> if (!syncing)
    {
      charSelect().position = Std.int(EditorUI.stepperValue(positionStepper, 0));
      queueRefresh();
    };
    panel.addComponent(EditorUI.labeled('Position', positionStepper));
    panel.addComponent(EditorUI.wrapLabel('Click a slot in the grid or use the arrow keys to move the player. Q and E change the page.'));
    assetField = EditorUI.textField('', 'charSelect/bfChill');
    assetField.onChange = _ -> if (!syncing) setOrDelete(charSelect(), 'assetPath', assetField.text);
    panel.addComponent(EditorUI.labeled('Character Asset', assetField));
    iconXStepper = EditorUI.stepper(0, -512, 512, 1, 1);
    iconXStepper.onChange = _ -> applyIconOffsets();
    panel.addComponent(EditorUI.labeled('Icon Offset X', iconXStepper));
    iconYStepper = EditorUI.stepper(0, -512, 512, 1, 1);
    iconYStepper.onChange = _ -> applyIconOffsets();
    panel.addComponent(EditorUI.labeled('Icon Offset Y', iconYStepper));
    gfAssetField = EditorUI.textField('', 'charSelect/gfChill');
    gfAssetField.onChange = _ -> if (!syncing) setOrDelete(partner(), 'assetPath', gfAssetField.text);
    panel.addComponent(EditorUI.labeled('Partner Asset', gfAssetField));
    visualizerCheck = EditorUI.check('Partner Visualizer', false, value -> if (!syncing) partner().visualizer = value);
    panel.addComponent(visualizerCheck);

    panel.addComponent(EditorUI.title('Freeplay DJ'));
    djAssetField = EditorUI.textField('', 'freeplay/freeplay-boyfriend');
    djAssetField.onChange = _ -> if (!syncing) applyDJField('assetPath', djAssetField.text);
    panel.addComponent(EditorUI.labeled('DJ Asset', djAssetField));
    djText1Field = EditorUI.textField('', 'BOYFRIEND');
    djText1Field.onChange = _ -> if (!syncing) applyDJField('text1', djText1Field.text);
    panel.addComponent(EditorUI.labeled('Text 1', djText1Field));
    djText2Field = EditorUI.textField('', 'HOT BLOODED IN MORE WAYS THAN ONE');
    djText2Field.onChange = _ -> if (!syncing) applyDJField('text2', djText2Field.text);
    panel.addComponent(EditorUI.labeled('Text 2', djText2Field));
    djText3Field = EditorUI.textField('', 'PROTECT YO NUTS');
    djText3Field.onChange = _ -> if (!syncing) applyDJField('text3', djText3Field.text);
    panel.addComponent(EditorUI.labeled('Text 3', djText3Field));
    djDelayStepper = EditorUI.stepper(0.25, 0, 10, 0.05, 2);
    djDelayStepper.onChange = _ -> if (!syncing) applyDJDelay();
    panel.addComponent(EditorUI.labeled('Select Delay', djDelayStepper));

    panel.addComponent(EditorUI.title('Results Music'));
    for (rank in RESULT_RANKS)
    {
      final field:TextField = EditorUI.textField('', 'resultsNORMAL');
      field.onChange = _ -> if (!syncing) applyMusic(rank, field.text);
      musicFields.set(rank, field);
      panel.addComponent(EditorUI.labeled(rank, field));
    }

    panel.addComponent(EditorUI.wrapLabel('Ctrl+S saves, Esc leaves.'));
    statusLabel = EditorUI.wrapLabel('');
    statusLabel.customStyle.marginTop = 6;
    panel.addComponent(statusLabel);
  }

  function listPlayers():Array<String>
  {
    return EditorUI.sorted(PlayerRegistry.instance.listEntryIds());
  }

  function cleanId(text:String):String
  {
    final trimmed:String = StringTools.trim(text ?? '');
    return trimmed == '' ? 'player' : ~/[^A-Za-z0-9_\-]/g.replace(trimmed, '-');
  }

  function readRawPlayer(id:String):Null<Dynamic>
  {
    if (id == null || id == '') return null;
    try
    {
      final file = funkin.modding.compat.RegistryData.loadEntryData(id, '', PLAYER_PATH, true);
      return Json.parse(file.contents);
    }
    catch (_:Dynamic)
    {
      return null;
    }
  }

  function loadPlayer(id:String):Bool
  {
    final raw:Null<Dynamic> = readRawPlayer(id);
    if (raw == null)
    {
      setStatus('Could not read player "$id".');
      return false;
    }
    playerId = id;
    setData(raw);
    setStatus('Loaded "$id".');
    return true;
  }

  function newPlayer():Void
  {
    playerId = 'new-player';
    setData({
      version: Std.string(PlayerRegistry.PLAYER_DATA_VERSION),
      name: 'New Player',
      ownedChars: [],
      showUnownedChars: false,
      unlocked: true,
      stickerPack: funkin.util.Constants.DEFAULT_STICKER_PACK,
      freeplayStyle: funkin.util.Constants.DEFAULT_FREEPLAY_STYLE,
      charSelect: {
        position: firstFreePosition(),
        pixelIconOffsets: [0, 0]
      }
    });
    setStatus('New player. It takes the first free slot of Character Select.');
  }

  function duplicatePlayer():Void
  {
    final source:String = EditorUI.selectedId(playerDropDown, playerId);
    if (!loadPlayer(source)) return;
    playerId = '$source-copy';
    data.name = '${data.name ?? source} Copy';
    if (data.charSelect != null) data.charSelect.position = firstFreePosition();
    refreshFields();
    queueRefresh();
    setStatus('Duplicated "$source" into a free slot.');
  }

  function setData(value:Dynamic):Void
  {
    data = value;
    if (data.ownedChars == null) data.ownedChars = [];
    refreshFields();
    refreshPreview();
    centerOnPlayer();
  }

  function refreshFields():Void
  {
    syncing = true;
    idField.text = playerId;
    nameField.text = data.name ?? '';
    ownedField.text = (data.ownedChars : Array<String>).join(', ');
    unlockedCheck.selected = data.unlocked != false;
    showUnownedCheck.selected = data.showUnownedChars == true;
    stickerField.text = data.stickerPack ?? '';
    styleField.text = data.freeplayStyle ?? '';

    final select:Null<Dynamic> = data.charSelect;
    charSelectCheck.selected = select != null;
    positionStepper.pos = select?.position ?? 0;
    assetField.text = select?.assetPath ?? '';
    final offsets:Array<Float> = pair(select?.pixelIconOffsets);
    iconXStepper.pos = offsets[0];
    iconYStepper.pos = offsets[1];
    gfAssetField.text = select?.gf?.assetPath ?? '';
    visualizerCheck.selected = select?.gf?.visualizer == true;

    final dj:Null<Dynamic> = data.freeplayDJ;
    djAssetField.text = dj?.assetPath ?? '';
    djText1Field.text = dj?.text1 ?? '';
    djText2Field.text = dj?.text2 ?? '';
    djText3Field.text = dj?.text3 ?? '';
    djDelayStepper.pos = number(dj?.charSelect?.transitionDelay, 0.25);

    final music:Null<Dynamic> = data.results?.music;
    for (rank => field in musicFields)
      field.text = music == null ? '' : (Reflect.field(music, rank) ?? '');

    EditorUI.select(playerDropDown, playerId);
    syncing = false;
  }

  function charSelect():Dynamic
  {
    if (data.charSelect == null) data.charSelect = {position: firstFreePosition(), pixelIconOffsets: [0, 0]};
    return data.charSelect;
  }

  function partner():Dynamic
  {
    final select:Dynamic = charSelect();
    if (select.gf == null) select.gf = {};
    return select.gf;
  }

  function toggleCharSelect(enabled:Bool):Void
  {
    if (enabled) charSelect();
    else
      Reflect.deleteField(data, 'charSelect');
    refreshFields();
    queueRefresh();
  }

  function applyIconOffsets():Void
  {
    if (syncing) return;
    charSelect().pixelIconOffsets = [EditorUI.stepperValue(iconXStepper, 0), EditorUI.stepperValue(iconYStepper, 0)];
    queueRefresh();
  }

  function applyDJField(field:String, value:String):Void
  {
    final trimmed:String = StringTools.trim(value);
    if (data.freeplayDJ == null)
    {
      if (trimmed == '') return;
      data.freeplayDJ = {assetPath: '', animations: []};
    }
    setOrDelete(data.freeplayDJ, field, trimmed);
    if (field == 'assetPath' && trimmed == '' && Reflect.fields(data.freeplayDJ).length <= 2) Reflect.deleteField(data, 'freeplayDJ');
  }

  function applyDJDelay():Void
  {
    if (data.freeplayDJ == null) data.freeplayDJ = {assetPath: '', animations: []};
    data.freeplayDJ.charSelect = {transitionDelay: EditorUI.stepperValue(djDelayStepper, 0.25)};
  }

  function applyMusic(rank:String, value:String):Void
  {
    final trimmed:String = StringTools.trim(value);
    if (data.results == null)
    {
      if (trimmed == '') return;
      data.results = {
        music: {},
        perfectGold: [],
        perfect: [],
        excellent: [],
        great: [],
        good: [],
        loss: []
      };
    }
    if (data.results.music == null) data.results.music = {};
    setOrDelete(data.results.music, rank, trimmed);
  }

  function setOrDelete(target:Dynamic, field:String, value:String):Void
  {
    final trimmed:String = StringTools.trim(value ?? '');
    if (trimmed == '') Reflect.deleteField(target, field);
    else
      Reflect.setField(target, field, trimmed);
  }

  function splitList(text:String):Array<String>
  {
    return [for (part in (text ?? '').split(',')) if (StringTools.trim(part) != '') StringTools.trim(part)];
  }

  function pair(value:Dynamic):Array<Float>
  {
    if (!Std.isOfType(value, Array)) return [0, 0];
    final list:Array<Dynamic> = value;
    return [number(list[0], 0), number(list[1], 0)];
  }

  function number(value:Dynamic, fallback:Float):Float
  {
    if (value == null) return fallback;
    final parsed:Float = Std.parseFloat(Std.string(value));
    return Math.isNaN(parsed) ? fallback : parsed;
  }

  function otherPlayers():Map<Int, String>
  {
    final taken:Map<Int, String> = [];
    for (id in PlayerRegistry.instance.listEntryIds())
    {
      if (id == playerId) continue;
      final player = PlayerRegistry.instance.fetchEntry(id);
      final select = player?.getCharSelectData();
      if (select == null) continue;
      var target:Int = select.position ?? 0;
      while (taken.exists(target))
        target++;
      taken.set(target, id);
    }
    return taken;
  }

  function firstFreePosition():Int
  {
    final taken:Map<Int, String> = otherPlayers();
    var position:Int = 0;
    while (taken.exists(position))
      position++;
    return position;
  }

  function queueRefresh():Void
  {
    refreshTimer = 0.1;
  }

  function refreshPreview():Void
  {
    occupants = otherPlayers();
    final hasSlot:Bool = data.charSelect != null;
    final wanted:Int = hasSlot ? Std.int(number(data.charSelect.position, 0)) : -1;
    resolvedPosition = wanted;
    if (hasSlot)
    {
      while (occupants.exists(resolvedPosition))
        resolvedPosition++;
    }

    final displayName:String = StringTools.trim(data.name ?? '') == '' ? playerId : data.name;
    nameText.text = displayName;
    pageText.text = 'Page ${currentPage + 1}';

    final offsets:Array<Float> = pair(data.charSelect?.pixelIconOffsets);
    for (i in 0...SLOTS_PER_PAGE)
    {
      final slot:Int = currentPage * SLOTS_PER_PAGE + i;
      final mine:Bool = hasSlot && slot == resolvedPosition;
      final other:Null<String> = occupants.get(slot);
      final box:FlxSprite = slotBoxes[i];
      box.color = mine ? 0xFFFFD84A : (other != null ? 0xFF55506E : 0xFF35304A);
      box.alpha = mine ? 0.9 : 0.75;

      final icon:PixelatedIcon = slotIcons[i];
      final iconId:Null<String> = mine ? playerId : other;
      if (iconId == null)
      {
        icon.visible = false;
      }
      else
      {
        icon.char = '';
        icon.setCharacter(iconId);
        if (icon.visible)
        {
          icon.setGraphicSize(SLOT_SIZE, SLOT_SIZE);
          icon.updateHitbox();
          icon.x = box.x;
          icon.y = box.y;
          if (mine)
          {
            icon.offset.x -= offsets[0];
            icon.offset.y -= offsets[1];
          }
          else
          {
            final otherOffsets:Array<Float> = PlayerRegistry.instance.fetchEntry(iconId)?.getCharSelectData()?.pixelIconOffsets ?? [0, 0];
            icon.offset.x -= otherOffsets[0];
            icon.offset.y -= otherOffsets[1];
          }
        }
      }

      final label:FlxText = slotLabels[i];
      label.text = '#$slot ' + (mine ? playerId : (other ?? ''));
      label.color = mine ? 0xFFFFE680 : 0xFFCCCCDD;
    }

    if (!hasSlot)
    {
      infoText.text = 'This player does not show up in Character Select.';
    }
    else if (resolvedPosition != wanted)
    {
      infoText.text = 'Slot #$wanted is taken by "${occupants.get(wanted)}", so the game moves this player to #$resolvedPosition.';
    }
    else
    {
      infoText.text = 'Slot #$resolvedPosition on page ${Std.int(resolvedPosition / SLOTS_PER_PAGE) + 1}.';
    }
  }

  function centerOnPlayer():Void
  {
    if (data.charSelect == null) return;
    currentPage = Std.int(Math.max(0, resolvedPosition) / SLOTS_PER_PAGE);
    refreshPreview();
  }

  function changePage(step:Int):Void
  {
    currentPage = Std.int(Math.max(0, currentPage + step));
    refreshPreview();
  }

  function movePosition(step:Int):Void
  {
    if (data.charSelect == null) return;
    var target:Int = Std.int(number(data.charSelect.position, 0)) + step;
    if (target < 0) target = 0;
    data.charSelect.position = target;
    syncing = true;
    positionStepper.pos = target;
    syncing = false;
    refreshPreview();
    centerOnPlayer();
  }

  function clickSlot():Void
  {
    if (!FlxG.mouse.justPressed || data.charSelect == null) return;
    final mouse = FlxG.mouse.getWorldPosition(camPreview);
    for (i in 0...SLOTS_PER_PAGE)
    {
      final box:FlxSprite = slotBoxes[i];
      if (mouse.x >= box.x && mouse.x <= box.x + SLOT_SIZE && mouse.y >= box.y && mouse.y <= box.y + SLOT_SIZE)
      {
        final slot:Int = currentPage * SLOTS_PER_PAGE + i;
        data.charSelect.position = slot;
        syncing = true;
        positionStepper.pos = slot;
        syncing = false;
        refreshPreview();
        if (occupants.exists(slot)) setStatus('Slot #$slot belongs to "${occupants.get(slot)}". The game will push this player forward.');
        break;
      }
    }
    mouse.put();
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (refreshTimer >= 0)
    {
      refreshTimer -= elapsed;
      if (refreshTimer < 0) refreshPreview();
    }

    clickSlot();

    if (FocusManager.instance.focus != null) return;
    if (FlxG.keys.justPressed.LEFT) movePosition(-1);
    if (FlxG.keys.justPressed.RIGHT) movePosition(1);
    if (FlxG.keys.justPressed.UP) movePosition(-3);
    if (FlxG.keys.justPressed.DOWN) movePosition(3);
    if (FlxG.keys.justPressed.Q) changePage(-1);
    if (FlxG.keys.justPressed.E) changePage(1);
    if (FlxG.keys.pressed.CONTROL && FlxG.keys.justPressed.S) saveFile();
    if (FlxG.keys.justPressed.ESCAPE) exitEditor();
  }

  function serialize():String
  {
    if (data.version == null) data.version = Std.string(PlayerRegistry.PLAYER_DATA_VERSION);
    return Json.stringify(data, null, '  ');
  }

  function validate(report:Bool):Bool
  {
    final parsed = PlayerRegistry.instance.parseEntryDataRaw(serialize(), '$playerId.json');
    if (report) setStatus(parsed != null ? 'The player is valid.' : 'The player has errors. Check the log for details.');
    return parsed != null;
  }

  function saveFile():Void
  {
    playerId = cleanId(idField.text);
    final valid:Bool = validate(false);
    final bytes:haxe.io.Bytes = haxe.io.Bytes.ofString(serialize());
    FileUtil.saveFile('Save Player', bytes, [FileUtil.FILE_FILTER_JSON], function(path:String):Void {
      final hint:String = 'Put it in data/$PLAYER_PATH$playerId/ of your mod.';
      setStatus(valid ? 'Saved to $path. $hint' : 'Saved to $path, but it has errors. $hint');
    }, null, '$playerId.json');
  }

  function openFile():Void
  {
    FileUtil.browseForFile('Open Player', [FileUtil.FILE_FILTER_JSON], function(file:funkin.util.FileUtil.SelectedFileData):Void {
      var parsed:Null<Dynamic> = null;
      try
      {
        parsed = Json.parse(file?.bytes?.toString() ?? '');
      }
      catch (_:Dynamic)
      {
        parsed = null;
      }
      if (parsed == null || parsed.name == null)
      {
        setStatus('That file is not a player.');
        return;
      }
      playerId = cleanId(haxe.io.Path.withoutExtension(file.name));
      setData(parsed);
      setStatus('Opened ${file.name}.');
    });
  }

  function exitEditor():Void
  {
    funkin.ui.debug.DebugMenuState.leaveEditor();
  }

  function setStatus(text:String):Void
  {
    if (statusLabel != null) statusLabel.text = text;
  }
}
#end
