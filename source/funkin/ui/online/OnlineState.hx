package funkin.ui.online;

#if (FEATURE_HAXEUI && sys)
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxSave;
import funkin.assets.Assets.AssetType;
import funkin.assets.Paths;
import funkin.assets.Paths.AssetPath;
import funkin.audio.FunkinSound;
import funkin.data.song.SongRegistry;
import funkin.graphics.FunkinCamera;
import funkin.input.Cursor;
import funkin.play.song.Song;
import funkin.ui.debug.EditorUI;
import funkin.ui.online.OnlineClient.OnlinePlayer;
import funkin.ui.online.OnlineClient.OnlineRoomSummary;
import funkin.ui.transition.Transition;
import flixel.system.FlxAssets.FlxGraphicAsset;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.Button;
import haxe.ui.components.CheckBox;
import haxe.ui.components.DropDown;
import haxe.ui.components.Label;
import haxe.ui.components.TextArea;
import haxe.ui.components.TextField;
import haxe.ui.containers.ListView;
import haxe.ui.containers.VBox;
import haxe.ui.focus.FocusManager;

class OnlineState extends UIState
{
  static final PANEL_WIDTH:Int = 400;

  static final CARD_HEIGHT:Int = 100;

  static final CARD_GAP:Int = 12;

  static final ICON_PATH:String = 'multi/images/online/';

  public static function queryAssets(type:AssetType):Array<AssetPath>
  {
    return [];
  }

  var client:OnlineClient;

  var camBG:FunkinCamera;

  var camUI:FunkinCamera;

  var board:FlxSpriteGroup;

  var titleText:FlxText;

  var subtitleText:FlxText;

  var roomText:FlxText;

  var songText:FlxText;

  var footerText:FlxText;

  var chatIcon:FlxSprite;

  var logo:FlxSprite;

  var connectBox:VBox;

  var lobbyBox:VBox;

  var roomBox:VBox;

  var statusLabel:Label;

  var hostField:TextField;

  var portField:TextField;

  var nameField:TextField;

  var connectButton:Button;

  var autoConnectCheck:CheckBox;

  var serverList:ListView;

  var joinPasswordField:TextField;

  var roomPasswordField:TextField;

  var maxPlayersStepper:haxe.ui.components.NumberStepper;

  var privateCheck:CheckBox;

  var autoStartCheck:CheckBox;

  var playerDropDown:DropDown;

  var roomAutoStartCheck:CheckBox;

  var lockField:TextField;

  var roomList:ListView;

  var roomNameField:TextField;

  var codeField:TextField;

  var roomLabel:Label;

  var songDropDown:DropDown;

  var difficultyDropDown:DropDown;

  var hostControls:VBox;

  var readyCheck:CheckBox;

  var startButton:Button;

  var chatLog:TextArea;

  var chatField:TextField;

  var songIds:Array<String> = [];

  var updatingControls:Bool = false;

  override public function create():Void
  {
    client = OnlineClient.instance;

    camBG = new FunkinCamera('onlineBG');
    FlxG.cameras.reset(camBG);
    camUI = new FunkinCamera('onlineUI');
    camUI.bgColor = FlxColor.TRANSPARENT;
    FlxG.cameras.add(camUI, false);

    super.create();
    root.cameras = [camUI];

    buildBackground();
    buildPanel();

    #if FEATURE_TOUCH_CONTROLS
    addBackButton(FlxG.width - 230, FlxG.height - 160, FlxColor.WHITE, leave, 0.5);
    #end

    Cursor.show();
    client.onMessage.add(onMessage);
    refreshAll();
  }

  function icon(name:String):FlxGraphicAsset
  {
    return Paths.file(ICON_PATH + name, 'png').toFlxGraphicAsset();
  }

  function buildBackground():Void
  {
    final bg:FlxSprite = new FlxSprite().loadGraphic(icon('bg'));
    bg.setGraphicSize(FlxG.width, FlxG.height);
    bg.updateHitbox();
    bg.cameras = [camBG];
    add(bg);

    final left:Float = PANEL_WIDTH + 30;
    final shade:FlxSprite = new FlxSprite().makeGraphic(PANEL_WIDTH, FlxG.height, 0xC0101018);
    shade.cameras = [camBG];
    add(shade);

    logo = new FlxSprite(left, 20).loadGraphic(icon('logo'));
    logo.setGraphicSize(96, 96);
    logo.updateHitbox();
    logo.cameras = [camBG];
    add(logo);
    FlxTween.angle(logo, -6, 6, 2.4, {type: PINGPONG, ease: FlxEase.sineInOut});

    titleText = makeText(left + 112, 26, 40, 'MultiSlice Online');
    subtitleText = makeText(left + 114, 76, 18, '');
    subtitleText.color = 0xFFD8C8FF;
    roomText = makeText(left, 132, 28, '');
    songText = makeText(left, 168, 18, '');
    songText.color = 0xFFFFE08A;

    board = new FlxSpriteGroup();
    board.cameras = [camBG];
    add(board);

    chatIcon = new FlxSprite(left, FlxG.height - 70).loadGraphic(icon('chat'));
    chatIcon.setGraphicSize(44, 44);
    chatIcon.updateHitbox();
    chatIcon.cameras = [camBG];
    add(chatIcon);
    footerText = makeText(left + 56, FlxG.height - 60, 18, '');
    footerText.fieldWidth = FlxG.width - left - 90;
  }

  function makeText(x:Float, y:Float, size:Int, text:String):FlxText
  {
    final result:FlxText = new FlxText(x, y, 0, text, size);
    result.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), size, FlxColor.WHITE, LEFT, OUTLINE, 0xFF1A0A30);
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

    panel.addComponent(EditorUI.title('Online'));
    statusLabel = EditorUI.wrapLabel('');
    panel.addComponent(statusLabel);

    connectBox = section(panel);
    connectBox.addComponent(EditorUI.title('Server'));
    hostField = EditorUI.textField(client.savedHost.length > 0 ? client.savedHost : '127.0.0.1', 'Address');
    connectBox.addComponent(EditorUI.labeled('Address', hostField, 80));
    portField = EditorUI.textField(Std.string(client.savedPort), 'Port');
    connectBox.addComponent(EditorUI.labeled('Port', portField, 80));
    nameField = EditorUI.textField(client.savedName.length > 0 ? client.savedName : 'Player' + FlxG.random.int(1000, 9999), 'Your name');
    connectBox.addComponent(EditorUI.labeled('Name', nameField, 80));
    connectButton = EditorUI.button('Connect', toggleConnection);
    connectBox.addComponent(connectButton);
    autoConnectCheck = EditorUI.check('Connect automatically when online', client.autoConnect, value -> client.autoConnect = value);
    connectBox.addComponent(autoConnectCheck);
    connectBox.addComponent(EditorUI.button('Find Servers on this Network', () ->
    {
      client.discover();
      setStatus('Looking for servers...');
    }));
    serverList = new ListView();
    serverList.percentWidth = 100;
    serverList.height = 90;
    serverList.onChange = _ ->
    {
      final index:Int = serverList.selectedIndex;
      if (index < 0 || index >= client.discovered.length) return;
      final entry = client.discovered[index];
      hostField.text = entry.host;
      portField.text = Std.string(entry.port);
    };
    connectBox.addComponent(serverList);

    lobbyBox = section(panel);
    lobbyBox.addComponent(EditorUI.title('Rooms'));
    roomList = new ListView();
    roomList.percentWidth = 100;
    roomList.height = 200;
    lobbyBox.addComponent(roomList);
    final roomButtons = EditorUI.row();
    roomButtons.addComponent(EditorUI.button('Refresh', () -> client.listRooms()));
    roomButtons.addComponent(EditorUI.button('Join Selected', joinSelected));
    roomButtons.addComponent(EditorUI.button('Quick Join', () -> client.quickJoin()));
    lobbyBox.addComponent(roomButtons);
    joinPasswordField = EditorUI.textField('', 'Password (if locked)');
    lobbyBox.addComponent(EditorUI.labeled('Password', joinPasswordField, 80));
    codeField = EditorUI.textField('', 'Room code');
    lobbyBox.addComponent(EditorUI.labeled('Code', codeField, 80));
    lobbyBox.addComponent(EditorUI.button('Join by Code', () -> joinCode(codeField.text)));

    lobbyBox.addComponent(EditorUI.title('New Room'));
    roomNameField = EditorUI.textField('', 'Room name');
    lobbyBox.addComponent(EditorUI.labeled('Name', roomNameField, 80));
    roomPasswordField = EditorUI.textField('', 'Leave empty for none');
    lobbyBox.addComponent(EditorUI.labeled('Password', roomPasswordField, 80));
    maxPlayersStepper = EditorUI.stepper(4, 2, client.maxPlayersLimit, 1, 0);
    lobbyBox.addComponent(EditorUI.labeled('Players', maxPlayersStepper, 80));
    privateCheck = EditorUI.check('Hide from the room list', false);
    lobbyBox.addComponent(privateCheck);
    autoStartCheck = EditorUI.check('Start when everyone is ready', false);
    lobbyBox.addComponent(autoStartCheck);
    lobbyBox.addComponent(EditorUI.button('Create Room', () -> client.createRoom(roomNameField.text ?? '', roomPasswordField.text ?? '', privateCheck.selected,
      Std.int(EditorUI.stepperValue(maxPlayersStepper, 4)), autoStartCheck.selected)));

    roomBox = section(panel);
    roomLabel = EditorUI.title('');
    roomBox.addComponent(roomLabel);
    hostControls = new VBox();
    hostControls.percentWidth = 100;
    songIds = EditorUI.sorted(SongRegistry.instance.listEntryIds());
    songDropDown = EditorUI.dropDown(songIds, true);
    songDropDown.onChange = _ -> onSongChanged();
    hostControls.addComponent(EditorUI.labeled('Song', songDropDown, 80));
    difficultyDropDown = EditorUI.dropDown([]);
    difficultyDropDown.onChange = _ -> pushSongChoice();
    hostControls.addComponent(EditorUI.labeled('Difficulty', difficultyDropDown, 80));
    startButton = EditorUI.button('Start Match', () -> client.startMatch());
    hostControls.addComponent(startButton);
    playerDropDown = EditorUI.dropDown([]);
    hostControls.addComponent(EditorUI.labeled('Player', playerDropDown, 80));
    final playerButtons = EditorUI.row();
    playerButtons.addComponent(EditorUI.button('Make Host', () ->
    {
      final target = selectedPlayer();
      if (target != null) client.transferHost(target.id);
    }));
    playerButtons.addComponent(EditorUI.button('Kick', () ->
    {
      final target = selectedPlayer();
      if (target != null) client.kick(target.id);
    }));
    hostControls.addComponent(playerButtons);
    roomAutoStartCheck = EditorUI.check('Start when everyone is ready', false, value ->
    {
      if (!updatingControls) client.updateRoom({autoStart: value});
    });
    hostControls.addComponent(roomAutoStartCheck);
    final lockRow = EditorUI.row();
    lockField = new TextField();
    lockField.width = PANEL_WIDTH - 140;
    lockField.placeholder = 'Room password';
    lockRow.addComponent(lockField);
    lockRow.addComponent(EditorUI.button('Lock', () -> client.updateRoom({password: lockField.text ?? ''})));
    hostControls.addComponent(lockRow);
    roomBox.addComponent(hostControls);
    readyCheck = EditorUI.check('Ready', false, ready ->
    {
      if (!updatingControls) client.setReady(ready);
    });
    roomBox.addComponent(readyCheck);
    roomBox.addComponent(EditorUI.button('Leave Room', () -> client.leaveRoom()));

    roomBox.addComponent(EditorUI.title('Chat'));
    chatLog = new TextArea();
    chatLog.percentWidth = 100;
    chatLog.height = 180;
    chatLog.wrap = true;
    chatLog.autoScrollToBottom = true;
    roomBox.addComponent(chatLog);
    final chatRow = EditorUI.row();
    chatField = new TextField();
    chatField.width = PANEL_WIDTH - 110;
    chatField.placeholder = 'Say something...';
    chatRow.addComponent(chatField);
    chatRow.addComponent(EditorUI.button('Send', sendChat));
    roomBox.addComponent(chatRow);

    panel.addComponent(EditorUI.button('Back to Menu', leave));
  }

  function selectedPlayer():Null<OnlinePlayer>
  {
    if (client.room == null) return null;
    final label:String = EditorUI.selectedId(playerDropDown, '');
    for (player in client.room.players)
    {
      if (player.id != client.id && player.name == label) return player;
    }
    return null;
  }

  function section(panel:VBox):VBox
  {
    final box:VBox = new VBox();
    box.percentWidth = 100;
    panel.addComponent(box);
    return box;
  }

  function toggleConnection():Void
  {
    if (client.status != Disconnected || client.reconnecting)
    {
      client.disconnect('You left the server.');
      return;
    }
    final host:String = StringTools.trim(hostField.text ?? '');
    final port:Null<Int> = Std.parseInt(StringTools.trim(portField.text ?? ''));
    final playerName:String = StringTools.trim(nameField.text ?? '');
    if (host.length == 0 || port == null || port <= 0 || port > 65535)
    {
      setStatus('Type a valid address and port.');
      return;
    }
    if (playerName.length == 0)
    {
      setStatus('Pick a name first.');
      return;
    }
    client.remember(host, port, playerName);
    client.connect(host, port, playerName);
    refreshAll();
  }

  function joinSelected():Void
  {
    final index:Int = roomList.selectedIndex;
    if (index < 0 || index >= client.rooms.length)
    {
      setStatus('Select a room first.');
      return;
    }
    client.joinRoom(client.rooms[index].code, joinPasswordField.text ?? '');
  }

  function joinCode(code:Null<String>):Void
  {
    final clean:String = StringTools.trim(code ?? '').toUpperCase();
    if (clean.length == 0)
    {
      setStatus('Type a room code.');
      return;
    }
    client.joinRoom(clean, joinPasswordField.text ?? '');
  }

  function onSongChanged():Void
  {
    if (updatingControls) return;
    final song:Null<Song> = selectedSong();
    if (song == null) return;
    updatingControls = true;
    EditorUI.setItems(difficultyDropDown, song.listDifficulties(null, song.variations), Constants.DEFAULT_DIFFICULTY);
    updatingControls = false;
    pushSongChoice();
  }

  function selectedSong():Null<Song>
  {
    final id:String = EditorUI.selectedId(songDropDown, '');
    if (id.length == 0) return null;
    return SongRegistry.instance.fetchEntry(id);
  }

  function pushSongChoice():Void
  {
    if (updatingControls || !client.isHost) return;
    final song:Null<Song> = selectedSong();
    if (song == null) return;
    final difficulty:String = EditorUI.selectedId(difficultyDropDown, Constants.DEFAULT_DIFFICULTY);
    final variation:String = song.getFirstValidVariation(difficulty, null, song.variations) ?? Constants.DEFAULT_VARIATION;
    client.selectSong({
      song: song.id,
      title: song.songName,
      difficulty: difficulty,
      variation: variation
    });
  }

  function sendChat():Void
  {
    final text:String = StringTools.trim(chatField.text ?? '');
    if (text.length == 0) return;
    client.chat(text);
    chatField.text = '';
  }

  function onMessage(message:Dynamic):Void
  {
    final type:String = Std.string(message.type);
    switch (type)
    {
      case 'connected':
        setStatus('Connected to ${client.address}.');
      case 'welcome' if (message.resumed == true):
        setStatus('Reconnected!');
      case 'welcome':
        setStatus(client.motd);
        nameField.text = client.name;
      case 'disconnected':
        setStatus(Std.string(message.message));
      case 'error':
        setStatus(Std.string(message.message));
        FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu').toFlxSoundAsset());
      case 'chat':
        if (message.system != true) FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), 0.4);
      case 'left':
        setStatus(message.reason == 'kicked' ? 'The host removed you from the room.' : 'You left the room.');
      case 'reconnecting':
        setStatus('Connection lost, trying again in ${Std.int(message.delay)}s...');
      case 'discovered':
        setStatus(client.discovered.length == 0 ? 'No servers found on this network.' : 'Found ${client.discovered.length} server(s), tap one to use it.');
      default:
    }
    refreshAll();
    updateDiscord();
  }

  function updateDiscord():Void
  {
    #if FEATURE_DISCORD_RPC
    final room = client.room;
    if (room == null)
    {
      funkin.api.discord.DiscordClient.instance.setPresence({
        state: client.connected ? 'Browsing rooms' : 'Not connected',
        details: 'Online',
        showElapsed: true
      });
      return;
    }
    final song:String = room.song != null ? '${room.song.title} [${room.song.difficulty.toUpperCase()}]' : 'Choosing a song';
    funkin.api.discord.DiscordClient.instance.setPresence({
      state: song,
      details: 'Online: ${room.name}',
      showElapsed: true,
      partyId: room.code,
      partySize: room.players.length,
      partyMax: room.maxPlayers
    });
    #end
  }

  function setStatus(text:String):Void
  {
    statusLabel.text = text;
  }

  function refreshAll():Void
  {
    final connected:Bool = client.connected;
    final inRoom:Bool = connected && client.room != null;

    connectButton.text = switch (client.status)
    {
      case Disconnected: client.reconnecting ? 'Stop Reconnecting' : 'Connect';
      case Connecting: 'Cancel';
      case Connected: 'Disconnect';
    };
    hostField.disabled = client.status != Disconnected;
    portField.disabled = client.status != Disconnected;
    nameField.disabled = client.status != Disconnected;
    lobbyBox.hidden = !connected || inRoom;
    roomBox.hidden = !inRoom;
    if (client.status == Connecting) setStatus('Connecting to ${client.address}...');

    final history:String = client.chatHistory.join('\n');
    if (chatLog.text != history) chatLog.text = history;

    roomList.dataSource.clear();
    for (summary in client.rooms) roomList.dataSource.add({text: describeRoom(summary)});
    serverList.dataSource.clear();
    for (entry in client.discovered) serverList.dataSource.add({text: '${entry.name} - ${entry.host}:${entry.port} (${entry.players} online)'});
    serverList.hidden = client.discovered.length == 0 || client.status != Disconnected;

    updatingControls = true;
    if (inRoom)
    {
      final room = client.room;
      roomLabel.text = '${room.name} (${room.code})';
      hostControls.hidden = !client.isHost;
      final me:Null<OnlinePlayer> = client.findPlayer(client.id);
      readyCheck.hidden = client.isHost;
      readyCheck.selected = me != null && me.ready;
      readyCheck.disabled = room.state != 'lobby';
      startButton.disabled = room.state != 'lobby' || room.song == null;
      roomAutoStartCheck.selected = room.autoStart;
      final others:Array<String> = [for (player in room.players) if (player.id != client.id) player.name];
      final previous:String = EditorUI.selectedId(playerDropDown, '');
      EditorUI.setItems(playerDropDown, others, others.contains(previous) ? previous : null);
      if (room.song != null)
      {
        EditorUI.select(songDropDown, room.song.song);
        final song:Null<Song> = SongRegistry.instance.fetchEntry(room.song.song);
        if (song != null) EditorUI.setItems(difficultyDropDown, song.listDifficulties(null, song.variations), room.song.difficulty);
      }
    }
    updatingControls = false;

    if (inRoom && client.isHost && client.room.song == null) haxe.ui.Toolkit.callLater(onSongChanged);

    refreshBoard();
  }

  function describeRoom(summary:OnlineRoomSummary):String
  {
    final state:String = summary.state == 'playing' ? 'playing' : 'lobby';
    final song:String = summary.song == null ? '' : ' - ${summary.song}';
    final lock:String = summary.locked ? ' [locked]' : '';
    return '${summary.name}$lock [${summary.code}] ${summary.players}/${summary.maxPlayers} $state$song';
  }

  function refreshBoard():Void
  {
    board.forEach(sprite -> sprite.destroy());
    board.clear();

    final left:Float = PANEL_WIDTH + 30;
    final width:Float = FlxG.width - left - 30;
    footerText.text = client.lastChat;
    chatIcon.visible = client.lastChat.length > 0;

    switch (client.status)
    {
      case Disconnected:
        subtitleText.text = 'Play songs with your friends';
        roomText.text = 'Not connected';
        songText.text = 'Start the server with "node server/index.js" and connect.';
        return;
      case Connecting:
        subtitleText.text = 'Connecting...';
        roomText.text = client.address;
        songText.text = '';
        return;
      case Connected:
        subtitleText.text = '${client.name} @ ${client.address}' + (client.latency >= 0 ? ' (${client.latency} ms)' : '');
    }

    final room = client.room;
    if (room == null)
    {
      roomText.text = client.rooms.length == 1 ? '1 room open' : '${client.rooms.length} rooms open';
      songText.text = 'Create a room or join one with its code.';
      for (index in 0...Std.int(Math.min(client.rooms.length, 4)))
      {
        final summary:OnlineRoomSummary = client.rooms[index];
        final y:Float = 210 + index * (CARD_HEIGHT + CARD_GAP);
        addCard(left, y, width);
        addIcon('room', left + 14, y + 14, 72);
        addLabel(left + 100, y + 16, 26, summary.name);
        addLabel(left + 100, y + 54, 18, 'Code ${summary.code}  ${summary.players}/${summary.maxPlayers}  ${summary.state}');
      }
      return;
    }

    roomText.text = '${room.name}  -  code ${room.code}';
    songText.text = room.song == null ? 'Waiting for the host to pick a song' : '${room.song.title} (${room.song.difficulty})';
    for (index in 0...room.maxPlayers)
    {
      final y:Float = 210 + index * (CARD_HEIGHT + CARD_GAP);
      final card:FlxSprite = addCard(left, y, width);
      if (index >= room.players.length)
      {
        card.alpha = 0.25;
        addLabel(left + 100, y + 36, 22, 'Waiting for a player...').alpha = 0.6;
        continue;
      }
      final player:OnlinePlayer = room.players[index];
      addIcon('player', left + 14, y + 14, 72);
      if (player.host) addIcon('host', left + 4, y - 6, 36);
      final nameLabel:FlxText = addLabel(left + 100, y + 14, 28, player.name + (player.id == client.id ? ' (you)' : ''));
      if (player.id == client.id) nameLabel.color = 0xFFFFE08A;
      var info:String;
      if (room.state == 'playing') info = '${Std.int(player.score)} pts  ${player.accuracy}%  ${player.misses} misses' + (player.finished ? '  done' : '');
      else if (room.state == 'loading') info = player.loaded ? 'Loaded' : 'Loading...';
      else if (player.host) info = 'Host';
      else info = player.ready ? 'Ready' : 'Not ready';
      if (!player.connected) info = 'Reconnecting...';
      else if (!player.hasSong) info += '  (missing song)';
      if (player.ping >= 0) info += '  ${player.ping} ms';
      addLabel(left + 100, y + 56, 18, info);
      if (room.state == 'lobby') addIcon(player.host || player.ready ? 'ready' : 'waiting', left + width - 76, y + 18, 64);
    }
  }

  function addCard(x:Float, y:Float, width:Float):FlxSprite
  {
    final card:FlxSprite = new FlxSprite(x, y).makeGraphic(Std.int(width), CARD_HEIGHT, 0x80000000);
    board.add(card);
    return card;
  }

  function addIcon(name:String, x:Float, y:Float, size:Int):FlxSprite
  {
    final sprite:FlxSprite = new FlxSprite(x, y).loadGraphic(icon(name));
    sprite.setGraphicSize(size, size);
    sprite.updateHitbox();
    sprite.antialiasing = true;
    board.add(sprite);
    return sprite;
  }

  function addLabel(x:Float, y:Float, size:Int, text:String):FlxText
  {
    final label:FlxText = new FlxText(x, y, 0, text, size);
    label.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), size, FlxColor.WHITE, LEFT, OUTLINE, 0xFF1A0A30);
    label.borderSize = 2;
    board.add(label);
    return label;
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    final typing:Bool = FocusManager.instance.focus != null;
    if (!typing && controls.BACK) leave();
    if (typing && FlxG.keys.justPressed.ENTER && FocusManager.instance.focus == chatField) sendChat();
  }

  function leave():Void
  {
    if (client.room != null) client.leaveRoom();
    client.onMessage.remove(onMessage);
    FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu').toFlxSoundAsset());
    Transition.switchState(() -> new funkin.ui.mainmenu.MainMenuState(), {
      assetQuery: funkin.ui.mainmenu.MainMenuState.queryAssets,
      transition: None
    });
  }

  override public function destroy():Void
  {
    client.onMessage.remove(onMessage);
    super.destroy();
  }
}
#end
