package funkin.ui.online;

#if sys
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxMath;
import flixel.math.FlxPoint;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.ui.FlxVirtualList;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import funkin.assets.Assets.AssetType;
import funkin.assets.Paths;
import funkin.assets.Paths.AssetPath;
import funkin.audio.FunkinSound;
import funkin.data.song.SongRegistry;
import funkin.graphics.shaders.StrokeShader;
import funkin.play.song.Song;
import funkin.ui.MusicBeatState;
import funkin.ui.freeplay.SongMenuItem;
import funkin.ui.freeplay.components.DifficultySprite;
import funkin.ui.online.OnlineCapsule.OnlineCapsuleSpot;
import funkin.ui.online.OnlineClient.OnlineAccount;
import funkin.ui.online.OnlineClient.OnlinePlayer;
import funkin.ui.online.OnlineClient.OnlineRoomSummary;
import funkin.ui.online.OnlineClient.OnlineUser;
import funkin.ui.online.OnlinePanel.OnlinePanelContent;
import funkin.ui.scaling.FullScreenScaleMode;
import funkin.ui.transition.Transition;
import funkin.util.input.TouchUtil;

using StringTools;

enum OnlinePage
{
  Server;
  Lobby;
  Create;
  Players;
  Account;
  Room;
}

enum abstract OnlineFilter(Int) from Int to Int
{
  var ALL = 0;
  var SONGS = 1;
  var CHESS = 2;
}

typedef OnlineEntry =
{
  id:String,
  label:String,
  ?value:String,
  ?accept:Void->Void,
  ?change:Int->Void,
  ?flicker:Bool,
  ?disabled:Bool,
  ?hint:String,
  ?accent:FlxColor,
  ?badge:String,
  ?tag:String,
  ?count:Int,
  ?icon:String
}

class OnlineState extends MusicBeatState
{
  public static final TEXT_DIM:FlxColor = 0xFFB4B4C8;

  public static final GOOD:FlxColor = 0xFF5BE08A;

  public static final WARN:FlxColor = 0xFFFFC857;

  public static final BAD:FlxColor = 0xFFFF5C7A;

  static inline final BAR_HEIGHT:Float = 64;

  static inline final HINT_WIDTH:Float = 620;

  static final EMOTES:Array<String> = ['GG', 'NICE', 'LOL', 'HYPE', 'OOF', 'GL HF', 'WOW', 'AGAIN'];

  static final FILTER_NAMES:Array<String> = ['ALL', 'SONGS', 'CHESS'];

  static final PAGE_COLORS:Map<OnlinePage, FlxColor> = [
    Server => 0xFF8E63E8,
    Lobby => 0xFF4F8CF0,
    Create => 0xFF3FBF8A,
    Players => 0xFFF0A24F,
    Account => 0xFFE85FB4,
    Room => 0xFFE8647A
  ];

  static final TABS:Array<OnlinePage> = [Lobby, Players, Account];

  static var lastSelected:Map<OnlinePage, String> = new Map();

  static var lastTab:OnlinePage = Lobby;

  static var lastFilter:Int = 0;

  public static function queryAssets(type:AssetType):Array<AssetPath>
  {
    final results:Array<AssetPath> = OnlineStage.queryAssets(type);
    results.appendUnique(SongMenuItem.queryAssets(type, OnlineStage.findStyle(OnlineStage.findCharacter())));
    results.appendUnique(DifficultySprite.queryAssets(type, Constants.DEFAULT_DIFFICULTY_LIST_FULL));
    switch (type)
    {
      case IMAGE:
        results.appendUnique([
          Paths.image('ui/freeplay/interface/mini-arrow'),
          Paths.image('ui/freeplay/interface/separator')
        ]);
      case FONT:
        results.appendUnique([
          Paths.file('ui/fonts/VCR OSD Mono', 'ttf'),
          Paths.file('ui/fonts/YoureGone-Regular', 'otf'),
          Paths.file('ui/fonts/5by7', 'ttf')
        ]);
      case SHADER:
        results.appendUnique([Paths.frag('ui/shaders/gaussian-blur')]);
      default:
    }
    return results;
  }

  final intro:Bool;

  var client:OnlineClient;

  var stage:OnlineStage;

  var list:FlxVirtualList<OnlineCapsule>;

  var selector:OnlineSelector;

  var tabs:OnlineTabs;

  var board:OnlineScoreboard;

  var panel:OnlinePanel;

  var popups:FlxSpriteGroup;

  var bar:FlxSprite;

  var barOffset:Float = -BAR_HEIGHT;

  var titleText:FlxText;

  var serverText:FlxText;

  var hintText:FlxText;

  var entries:Array<OnlineEntry> = [];

  var selected(get, never):Int;

  function get_selected():Int
  {
    return list.selected;
  }

  var page:OnlinePage = Server;

  var tab:OnlinePage = Lobby;

  var roomFilter:OnlineFilter = ALL;

  var hostField:String = '';

  var portField:Int = OnlineClient.DEFAULT_PORT;

  var nameField:String = '';

  var accountNameField:String = '';

  var accountPassword:String = '';

  var accountConfirm:String = '';

  var creating:Bool = false;

  var roomName:String = '';

  var roomPassword:String = '';

  var roomPlayers:Int = 4;

  var roomPrivate:Bool = false;

  var roomAutoStart:Bool = false;

  var songIds:Array<String> = [];

  var songIndex:Int = 0;

  var difficultyIndex:Int = 0;

  var songPushTimer:Float = -1;

  var emoteIndex:Int = 0;

  var targetIndex:Int = 0;

  var notice:String = '';

  var noticeTime:Float = 0;

  var inputCooldown:Float = 0;

  var busy:Bool = false;

  var leaving:Bool = false;

  var liveRefresh:Float = 0;

  var usersRefresh:Float = 0;

  var profileName:String = '';

  var profile:Null<OnlineAccount> = null;

  final songsByTitle:Map<String, Null<Song>> = new Map();

  public function new(intro:Bool = false)
  {
    super();
    this.intro = intro;
  }

  override public function create():Void
  {
    super.create();
    persistentUpdate = false;

    client = OnlineClient.instance;
    hostField = client.savedHost;
    portField = client.savedPort;
    nameField = client.savedName.length > 0 ? client.savedName : 'Player' + FlxG.random.int(1000, 9999);
    accountNameField = client.savedAccountName.length > 0 ? client.savedAccountName : (client.savedName.length > 0 ? client.savedName : '');
    roomName = '$nameField\'s room';
    roomPlayers = Std.int(Math.min(4, client.maxPlayersLimit));
    tab = lastTab;
    songIds = [for (id in SongRegistry.instance.listEntryIds()) id];
    songIds.sort((a, b) -> Reflect.compare(a.toLowerCase(), b.toLowerCase()));
    client.loadServers();
    pickBestServer();

    build();

    #if FEATURE_TOUCH_CONTROLS
    addBackButton(FlxG.width - 230, FlxG.height - 200, FlxColor.WHITE, goBack, 0.3, true);
    #end

    if (FlxG.sound.music == null || !FlxG.sound.music.playing)
    {
      FunkinSound.playMusic('ui/main-menu/freaky-menu/freaky-menu', {
        overrideExisting: true,
        restartTrack: false,
        persist: true
      });
    }

    client.onMessage.add(onMessage);
    setFilter(lastFilter);
    client.browser.start();
    page = currentPage();
    enterPage();
    refreshAll(true);
    stage.begin(intro);
    if (client.connected) client.listPlayers();
    if (!client.connected && hostField.length > 0) client.probe(hostField, portField);
  }

  function build():Void
  {
    final notch:Float = FullScreenScaleMode.gameNotchSize.x;
    final right:Float = FlxG.width - notch;

    stage = new OnlineStage(intro);
    add(stage);

    selector = new OnlineSelector(OnlineStage.cutout() * 0.44, stage.style);
    add(selector);

    final left:Float = OnlineStage.cutout() * 0.75;
    list = new FlxVirtualList<OnlineCapsule>(left + 290, BAR_HEIGHT, 560, FlxG.height - BAR_HEIGHT, OnlineCapsule.STEP, () -> new OnlineCapsule(stage.style),
      (capsule, index) -> capsule.apply(entries[index]));
    list.anchor = (OnlineCapsule.STEP * 1.5 + 120 - BAR_HEIGHT) / list.viewport.height;
    list.wrap = false;
    list.lerpSpeed = 20;
    list.followDrag = true;
    list.mouseWheel = false;
    list.keyOf = index -> entries[index].id;
    list.path = (distance, place) ->
    {
      final row:Float = distance + 1;
      place.x = left + 270 + 60 * Math.sin(row);
      place.y -= 100 * FlxMath.bound(-row, 0, 1);
    };
    list.style = (capsule, index, _) -> capsule.setSelected(index == list.selected);
    list.hitTest = (capsule, point) -> capsule.spotAt(point) != Outside;
    list.onPress = pressCapsule;
    list.onSelect.add(_ -> acceptSelected());
    list.onChange.add(_ -> selectionChanged());
    add(list);

    tabs = new OnlineTabs(left + 400, 75, ['ROOMS', 'PLAYERS', 'ACCOUNT']);
    add(tabs);

    board = new OnlineScoreboard(right, stage.style);
    add(board);

    final panelWidth:Float = 340;
    final bottom:Float = #if FEATURE_TOUCH_CONTROLS 150 #else 14 #end;
    panel = new OnlinePanel(right - panelWidth - 12, 204, panelWidth, FlxG.height - 204 - bottom);
    add(panel);

    popups = new FlxSpriteGroup();
    add(popups);

    bar = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
    bar.scale.set(FlxG.width, BAR_HEIGHT);
    bar.updateHitbox();
    add(bar);

    titleText = OnlineShapes.text(Math.max(notch, 8), 8, 0, 48);
    titleText.text = 'ONLINE';
    titleText.shader = new StrokeShader(0xFFFFFFFF, 2, 2);
    add(titleText);

    serverText = OnlineShapes.text(right - 8 - 420, 0, 420, 48, RIGHT);
    serverText.wordWrap = false;
    add(serverText);

    hintText = new FlxText(0, 0, HINT_WIDTH, '', 24);
    hintText.setFormat(Paths.font('ui/fonts/5by7'), 24, 0xFF8A8A8A, CENTER);
    add(hintText);

    FlxTween.tween(this, {barOffset: 0}, 0.3, {ease: FlxEase.quartOut});
    FlxTween.num(2, 0, 0.5, {startDelay: 0.3}, value ->
    {
      final stroke:StrokeShader = cast titleText.shader;
      stroke.width = stroke.height = Std.int(value);
    });
    final restX:Float = panel.x;
    panel.x = FlxG.width + 20;
    FlxTween.tween(panel, {x: restX}, 0.55, {ease: FlxEase.quartOut, startDelay: 0.1});
  }

  function currentPage():OnlinePage
  {
    if (!client.connected) return tab == Account ? Account : Server;
    if (client.room != null) return Room;
    if (tab == Lobby && creating) return Create;
    return tab;
  }

  function tabOpen(page:OnlinePage):Bool
  {
    return client.connected || page != Players;
  }

  function switchTab(dir:Int):Void
  {
    if (client.room != null) return;
    var index:Int = Std.int(Math.max(0, TABS.indexOf(tab)));
    do
      index = FlxMath.wrap(index + dir, 0, TABS.length - 1)
    while (!tabOpen(TABS[index]));
    setTab(TABS[index]);
  }

  function setTab(next:OnlinePage):Void
  {
    if (client.room != null || (next == tab && !creating) || !tabOpen(next)) return;
    tab = next;
    lastTab = next;
    creating = false;
    if (tab == Players) client.listPlayers();
    playScroll(0.5);
    refreshAll(true);
  }

  function setFilter(next:Int):Void
  {
    roomFilter = FlxMath.wrap(next, 0, FILTER_NAMES.length - 1);
    lastFilter = roomFilter;
    client.browser.filter = switch (roomFilter)
    {
      case SONGS: room -> room.meta?.mode == null;
      case CHESS: room -> room.meta?.mode == funkin.chess.ChessOnline.MODE;
      default: null;
    };
  }

  function turnSelector(dir:Int):Void
  {
    if (!selector.enabled) return;
    switch (page)
    {
      case Lobby:
        setFilter(roomFilter + dir);
      case Room:
        changeDifficulty(dir);
      default:
        return;
    }
    selector.press(dir);
    playScroll(0.4);
    refreshAll(false);
  }

  function playScroll(volume:Float):Void
  {
    FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), volume);
  }

  function buildEntries():Array<OnlineEntry>
  {
    return switch (page)
    {
      case Server: serverEntries();
      case Lobby: lobbyEntries();
      case Create: createEntries();
      case Players: playerEntries();
      case Account: accountEntries();
      case Room: roomEntries();
    }
  }

  function serverEntries():Array<OnlineEntry>
  {
    final list:Array<OnlineEntry> = [];
    final connectLabel:String = switch (client.status)
    {
      case Connecting: 'Cancel';
      case Connected: 'Disconnect';
      case Disconnected: client.reconnecting ? 'Stop' : 'Connect';
    };
    final connectValue:String = client.waking ? 'waking up, ${Std.int(client.wakingFor)}s' : client.status == Connecting ? 'connecting...' : (client.reconnecting ? 'retry in ${Math.ceil(client.reconnectIn)}s' : '');
    list.push({
      id: 'connect',
      label: connectLabel,
      value: connectValue,
      accept: toggleConnection,
      flicker: client.status == Disconnected && !client.reconnecting,
      hint: 'Connect to the server below'
    });
    final idle:Bool = client.status == Disconnected && !client.reconnecting;
    list.push({
      id: 'name',
      label: 'Name',
      value: nameField,
      accept: () -> askText('Your name', nameField, 24, false, ~/[^\n]/, value -> nameField = value),
      disabled: !idle,
      hint: 'The name other players see'
    });
    list.push({
      id: 'server',
      label: 'Server',
      value: hostField.length > 0 ? hostField : 'pick a public server',
      accept: () -> askText('Server address', hostField, 128, false, ~/[^ ]/, value ->
      {
        hostField = value;
        client.probe(hostField, portField);
      }),
      disabled: !idle,
      hint: 'IP or address of the server'
    });
    list.push({
      id: 'port',
      label: 'Port',
      value: Std.string(portField),
      accept: () -> askText('Port', Std.string(portField), 5, false, ~/[0-9]/, value ->
      {
        final parsed:Null<Int> = Std.parseInt(value);
        if (parsed != null && parsed > 0 && parsed <= 65535) portField = parsed;
        else
          setNotice('That port is not valid.');
        client.probe(hostField, portField);
      }),
      disabled: !idle
    });
    list.push({
      id: 'auto',
      label: 'Auto connect',
      value: onOff(client.autoConnect),
      accept: () -> client.autoConnect = !client.autoConnect,
      change: _ -> client.autoConnect = !client.autoConnect,
      hint: 'Connect by itself when the game is online'
    });
    list.push({
      id: 'check',
      label: 'Check server',
      value: probeText(),
      accept: () -> client.probe(hostField, portField),
      hint: 'See if the server is online and its ping'
    });
    final publicServers = client.servers.sorted();
    list.push({
      id: 'public',
      label: 'Public servers',
      value: client.servers.fetching || client.servers.checking ? 'checking...' : (publicServers.length > 0 ? '${countOnline(publicServers)}/${publicServers.length} online' : 'none yet'),
      accept: () ->
      {
        client.servers.refresh();
        setNotice('Checking the public servers...');
      },
      hint: 'Check the public servers again'
    });
    for (entry in publicServers)
    {
      list.push({
        id: 'public:${entry.url}',
        label: entry.name,
        tag: entry.official ? 'OFFICIAL' : 'PUBLIC',
        value: describeServer(entry),
        accent: entry.online && entry.compatible ? GOOD : TEXT_DIM,
        accept: () ->
        {
          if (!entry.compatible)
          {
            setNotice('${entry.name} is for another version of the game.');
            return;
          }
          hostField = entry.url;
          toggleConnection();
        },
        flicker: entry.online && entry.compatible && idle,
        disabled: !idle,
        hint: entry.description.length > 0 ? entry.description : (entry.motd.length > 0 ? entry.motd : entry.url)
      });
    }
    list.push({
      id: 'find',
      label: 'Find LAN',
      value: client.discovering ? 'searching...' : (client.discovered.length > 0 ? '${client.discovered.length} found' : ''),
      accept: () ->
      {
        client.discover();
        setNotice('Looking for servers on this network...');
      },
      hint: 'Find servers on the same Wi-Fi'
    });
    for (index in 0...client.discovered.length)
    {
      final entry = client.discovered[index];
      list.push({
        id: 'lan:${entry.host}:${entry.port}',
        label: entry.name,
        tag: 'LAN',
        value: '${entry.host}:${entry.port}',
        count: entry.players,
        accept: () ->
        {
          hostField = entry.host;
          portField = entry.port;
          toggleConnection();
        },
        flicker: true,
        disabled: !idle
      });
    }
    list.push({id: 'back', label: 'Back', accept: leave});
    return list;
  }

  function lobbyEntries():Array<OnlineEntry>
  {
    final list:Array<OnlineEntry> = [];
    list.push({
      id: 'quick',
      label: 'Quick join',
      value: client.seeking ? 'looking for a room...' : '',
      accept: () -> client.quickJoin(),
      flicker: true,
      disabled: client.seeking,
      hint: 'Join any open room or make a new one'
    });
    list.push({
      id: 'create',
      label: 'Create room',
      accept: () ->
      {
        creating = true;
        refreshAll(true);
      },
      hint: 'Make your own room'
    });
    list.push({
      id: 'code',
      label: 'Join code',
      accept: () -> askText('Room code', '', 8, false, ~/[A-Za-z0-9]/, value -> joinRoom(value.toUpperCase(), false)),
      hint: 'Type the code a friend gave you'
    });
    for (summary in client.rooms)
    {
      final chess:Bool = summary.mode == funkin.chess.ChessOnline.MODE;
      final song:Null<Song> = chess || summary.song == null ? null : songOf(summary.song);
      list.push({
        id: 'room:${summary.code}',
        label: summary.name,
        tag: summary.locked ? 'LOCKED' : (summary.state == 'lobby' ? 'OPEN' : 'PLAYING'),
        value: summary.song ?? 'choosing a song',
        count: summary.players,
        icon: song != null ? iconOf(song) : null,
        accept: () -> joinRoom(summary.code, summary.locked),
        flicker: !summary.locked,
        hint: 'Join ${summary.name}'
      });
    }
    list.push({
      id: 'refresh',
      label: 'Refresh',
      value: client.rooms.length == 1 ? '1 room' : '${client.rooms.length} rooms',
      accept: () -> client.listRooms(),
      hint: 'Ask the server for its rooms again'
    });
    list.push({id: 'disconnect', label: 'Disconnect', accept: () -> client.disconnect('You left the server.')});
    list.push({id: 'back', label: 'Main menu', accept: leave});
    return list;
  }

  function createEntries():Array<OnlineEntry>
  {
    final limit:Int = Std.int(Math.max(2, client.maxPlayersLimit));
    return [
      {
        id: 'roomname',
        label: 'Name',
        value: roomName,
        accept: () -> askText('Room name', roomName, 40, false, null, value -> if (value.length > 0) roomName = value)
      },
      {
        id: 'password',
        label: 'Password',
        value: roomPassword.length > 0 ? [for (_ in 0...roomPassword.length) '*'].join('') : 'none',
        accept: () -> askText('Room password', roomPassword, 32, true, null, value -> roomPassword = value),
        hint: 'Leave it empty for an open room'
      },
      {
        id: 'players',
        label: 'Players',
        value: Std.string(roomPlayers),
        change: dir -> roomPlayers = Std.int(FlxMath.bound(roomPlayers + dir, 2, limit)),
        hint: 'Left and right to change'
      },
      {
        id: 'private',
        label: 'Private',
        value: onOff(roomPrivate),
        accept: () -> roomPrivate = !roomPrivate,
        change: _ -> roomPrivate = !roomPrivate,
        hint: 'Hide the room from the list'
      },
      {
        id: 'autostart',
        label: 'Auto start',
        value: onOff(roomAutoStart),
        accept: () -> roomAutoStart = !roomAutoStart,
        change: _ -> roomAutoStart = !roomAutoStart,
        hint: 'Start when everyone is ready'
      },
      {
        id: 'make',
        label: 'Create',
        accept: () -> client.createRoom(roomName, roomPassword, roomPrivate, roomPlayers, roomAutoStart),
        flicker: true
      },
      {
        id: 'back',
        label: 'Back',
        accept: () ->
        {
          creating = false;
          refreshAll(true);
        }
      }
    ];
  }

  function roomEntries():Array<OnlineEntry>
  {
    final room = client.room;
    final list:Array<OnlineEntry> = [];
    final inLobby:Bool = room.state == 'lobby';
    if (client.isHost)
    {
      final song:Null<Song> = hostSong();
      list.push({
        id: 'song',
        label: song != null ? song.songName : 'No songs',
        tag: 'SONG',
        value: songIds.length > 0 ? '${songIndex + 1} of ${songIds.length}' : '',
        icon: song != null ? iconOf(song) : null,
        change: changeSong,
        disabled: !inLobby,
        hint: 'Left and right to pick a song'
      });
      list.push({
        id: 'difficulty',
        label: 'Difficulty',
        value: hostDifficulty().toUpperCase(),
        change: changeDifficulty,
        disabled: !inLobby
      });
      list.push({
        id: 'start',
        label: 'Start',
        accept: () -> client.startMatch(),
        flicker: true,
        disabled: !inLobby || room.song == null || songPushTimer >= 0,
        hint: 'Start the match for everyone'
      });
      list.push({
        id: 'autostart',
        label: 'Auto start',
        value: onOff(room.autoStart),
        accept: () -> client.updateRoom({autoStart: !room.autoStart}),
        change: _ -> client.updateRoom({autoStart: !room.autoStart})
      });
      final others:Array<OnlinePlayer> = [for (player in room.players) if (player.id != client.id) player];
      if (others.length > 0)
      {
        targetIndex = Std.int(FlxMath.bound(targetIndex, 0, others.length - 1));
        final target:OnlinePlayer = others[targetIndex];
        final cycle:Int->Void = dir -> targetIndex = FlxMath.wrap(targetIndex + dir, 0, others.length - 1);
        list.push({
          id: 'kick',
          label: 'Kick',
          value: target.name,
          change: cycle,
          accept: () -> client.kick(target.id)
        });
        list.push({
          id: 'makehost',
          label: 'Make host',
          value: target.name,
          change: cycle,
          accept: () -> client.transferHost(target.id)
        });
      }
      list.push({
        id: 'lock',
        label: 'Lock',
        value: room.locked ? 'locked' : 'open',
        accept: () -> askText('New password', '', 32, true, null, value -> client.updateRoom({password: value})),
        hint: 'Set a password, empty to unlock'
      });
    }
    else
    {
      final me:Null<OnlinePlayer> = client.findPlayer(client.id);
      final ready:Bool = me != null && me.ready;
      list.push({
        id: 'ready',
        label: 'Ready',
        value: onOff(ready),
        accept: () -> client.setReady(!ready),
        change: _ -> client.setReady(!ready),
        disabled: !inLobby,
        hint: 'Tell the host you are ready'
      });
    }
    list.push({
      id: 'chat',
      label: 'Chat',
      accept: () -> askText('Say something', '', 200, false, null, value -> if (value.length > 0) client.chat(value)),
      hint: 'Send a message to the room'
    });
    list.push({
      id: 'react',
      label: 'React',
      value: EMOTES[emoteIndex],
      change: dir -> emoteIndex = FlxMath.wrap(emoteIndex + dir, 0, EMOTES.length - 1),
      accept: () -> client.react(EMOTES[emoteIndex]),
      hint: 'Left and right to pick, accept to send'
    });
    list.push({id: 'leave', label: 'Leave room', accept: () -> client.leaveRoom()});
    return list;
  }

  function playerEntries():Array<OnlineEntry>
  {
    final list:Array<OnlineEntry> = [];
    for (user in client.users)
    {
      final me:Bool = user.id == client.id;
      final joinable:Bool = !me && user.room != null && (client.room == null || client.room.code != user.room);
      list.push({
        id: 'user:${user.id}',
        label: user.name,
        tag: me ? 'YOU' : (user.away ? 'AWAY' : (user.inRoom ? 'IN ROOM' : 'FREE')),
        value: whereIs(user),
        badge: user.account ? 'MS' : null,
        accent: user.away ? WARN : (user.inRoom ? 0xFF8FB8FF : GOOD),
        accept: () ->
        {
          if (joinable) joinRoom(user.room, false);
          else
            showProfile(user.name, user.account);
        },
        hint: joinable ? 'Join ${user.name} in ${user.roomName}' : (user.account ? 'See ${user.name}\'s profile' : '${user.name} plays as a guest')
      });
    }
    list.push({
      id: 'refresh_players',
      label: 'Refresh',
      value: client.loadingUsers ? 'loading...' : '${client.usersTotal} online',
      accept: () -> client.listPlayers(),
      hint: 'Everyone connected to this server'
    });
    list.push({id: 'disconnect', label: 'Disconnect', accept: () -> client.disconnect('You left the server.')});
    list.push({id: 'back', label: 'Main menu', accept: leave});
    return list;
  }

  function whereIs(user:OnlineUser):String
  {
    if (user.away) return 'lost the connection';
    if (user.room != null) return user.state == 'playing' ? 'playing in ${user.roomName}' : user.roomName;
    return user.inRoom ? 'in a private room' : 'in the lobby';
  }

  function describeUser(user:OnlineUser):String
  {
    final where:String = user.away ? 'away' : (user.room != null ? 'in ${user.roomName}' : (user.inRoom ? 'in a private room' : 'in the lobby'));
    final playing:String = user.state == 'playing' ? ', playing' : '';
    return '$where$playing  ${user.ping}ms';
  }

  function showProfile(name:String, hasAccount:Bool):Void
  {
    profileName = name;
    profile = null;
    if (!hasAccount)
    {
      refreshPanel();
      return;
    }
    client.requestProfile(name, result ->
    {
      if (profileName != name) return;
      profile = result;
      refreshPanel();
    });
    refreshPanel();
  }

  function accountEntries():Array<OnlineEntry>
  {
    final list:Array<OnlineEntry> = [];
    final account:Null<OnlineAccount> = client.account;
    if (!client.connected)
    {
      list.push({
        id: 'need_server',
        label: 'Connect first',
        value: client.hasSavedLogin ? 'logs in by itself' : '',
        accept: () -> setTab(Lobby),
        hint: 'Accounts live on the server, connect to one first'
      });
      list.push({id: 'back', label: 'Main menu', accept: leave});
      return list;
    }
    if (account != null)
    {
      list.push({
        id: 'profile',
        label: 'Profile',
        value: account.name,
        badge: 'MS',
        accent: GOOD,
        accept: () -> showProfile(account.name, true),
        hint: 'Your MultiSlice account'
      });
      list.push({
        id: 'change_password',
        label: 'Change password',
        accept: () -> askText('Current password', '', 64, true, null, old ->
          askText('New password', '', 64, true, null, next -> client.changePassword(old, next))),
        disabled: client.accountBusy
      });
      list.push({
        id: 'logout',
        label: 'Log out',
        accept: () ->
        {
          client.logout();
          setNotice('Logged out. You keep playing as a guest.');
        },
        hint: 'Play as a guest on this device'
      });
      list.push({id: 'back', label: 'Main menu', accept: leave});
      return list;
    }
    final hidden:String->String = value -> value.length > 0 ? [for (_ in 0...value.length) '*'].join('') : 'empty';
    list.push({
      id: 'acc_name',
      label: 'Name',
      value: accountNameField.length > 0 ? accountNameField : 'empty',
      accept: () -> askText('Account name', accountNameField, 20, false, ~/[A-Za-z0-9_]/, value -> accountNameField = value),
      hint: '3 to 20 letters, numbers or _'
    });
    list.push({
      id: 'acc_password',
      label: 'Password',
      value: hidden(accountPassword),
      accept: () -> askText('Password', '', 64, true, null, value -> accountPassword = value),
      hint: 'At least 6 characters'
    });
    list.push({
      id: 'acc_confirm',
      label: 'Confirm',
      value: hidden(accountConfirm),
      accept: () -> askText('Type the password again', '', 64, true, null, value -> accountConfirm = value),
      hint: 'Only needed to create an account'
    });
    list.push({
      id: 'acc_create',
      label: 'Create account',
      accept: createAccount,
      flicker: true,
      accent: 0xFFE85FB4,
      disabled: client.accountBusy,
      hint: 'Keep your name and track your wins'
    });
    list.push({
      id: 'acc_login',
      label: 'Log in',
      accept: () ->
      {
        if (accountNameField.length == 0 || accountPassword.length == 0)
        {
          setNotice('Type your name and password first.');
          return;
        }
        client.login(accountNameField, accountPassword);
      },
      disabled: client.accountBusy,
      hint: 'Already have an account'
    });
    list.push({id: 'back', label: 'Main menu', accept: leave});
    return list;
  }

  function createAccount():Void
  {
    if (!~/^[A-Za-z0-9_]{3,20}$/.match(accountNameField))
    {
      setNotice('Names use 3 to 20 letters, numbers or _.');
      return;
    }
    if (accountPassword.length < 6)
    {
      setNotice('Passwords need at least 6 characters.');
      return;
    }
    if (accountPassword != accountConfirm)
    {
      setNotice('The passwords do not match.');
      return;
    }
    client.register(accountNameField, accountPassword);
  }

  function onOff(value:Bool):String
  {
    return value ? 'on' : 'off';
  }

  function countOnline(list:Array<network.ServerList.ServerListEntry>):Int
  {
    var count:Int = 0;
    for (entry in list)
    {
      if (entry.online && entry.compatible) count++;
    }
    return count;
  }

  function describeServer(entry:network.ServerList.ServerListEntry):String
  {
    if (entry.checking) return 'waking up...';
    if (!entry.compatible) return 'other version';
    if (!entry.online) return 'offline';
    return '${Std.int(entry.ping)} ms, ${entry.players} online';
  }

  function pickBestServer():Void
  {
    if (hostField.trim().length > 0 && hostField != '127.0.0.1') return;
    final best = client.bestServer();
    if (best == null) return;
    hostField = best.url;
    if (!client.connected) client.probe(hostField, portField);
  }

  function probeText():String
  {
    if (client.probing) return 'checking...';
    final probe = client.lastProbe;
    if (probe == null) return '';
    if (!probe.online) return 'offline';
    return '${Std.int(probe.ping)} ms';
  }

  function songOf(title:String):Null<Song>
  {
    if (songsByTitle.exists(title)) return songsByTitle.get(title);
    var found:Null<Song> = null;
    for (id in songIds)
    {
      final song:Null<Song> = SongRegistry.instance.fetchEntry(id);
      if (song == null || song.songName != title) continue;
      found = song;
      break;
    }
    songsByTitle.set(title, found);
    return found;
  }

  function iconOf(song:Song):Null<String>
  {
    final list:Array<String> = song.listDifficulties(null, song.variations);
    final difficulty:String = list.indexOf(Constants.DEFAULT_DIFFICULTY) >= 0 || list.length == 0 ? Constants.DEFAULT_DIFFICULTY : list[0];
    return song.getDifficulty(difficulty, null, song.variations)?.characters?.opponent;
  }

  function levelOf(song:Null<Song>):Null<String>
  {
    if (song == null) return null;
    final levels = funkin.data.story.level.LevelRegistry.instance;
    for (id in levels.listSortedLevelIds())
    {
      if (levels.fetchEntry(id)?.getSongs().indexOf(song.id) >= 0) return id;
    }
    return null;
  }

  function hostSong():Null<Song>
  {
    if (songIds.length == 0) return null;
    songIndex = Std.int(FlxMath.bound(songIndex, 0, songIds.length - 1));
    return SongRegistry.instance.fetchEntry(songIds[songIndex]);
  }

  function hostDifficulties():Array<String>
  {
    final song:Null<Song> = hostSong();
    if (song == null) return [Constants.DEFAULT_DIFFICULTY];
    final list:Array<String> = song.listDifficulties(null, song.variations);
    return list.length > 0 ? list : [Constants.DEFAULT_DIFFICULTY];
  }

  function hostDifficulty():String
  {
    final list:Array<String> = hostDifficulties();
    difficultyIndex = Std.int(FlxMath.bound(difficultyIndex, 0, list.length - 1));
    return list[difficultyIndex];
  }

  function changeSong(dir:Int):Void
  {
    if (songIds.length == 0) return;
    songIndex = FlxMath.wrap(songIndex + dir, 0, songIds.length - 1);
    final list:Array<String> = hostDifficulties();
    final normal:Int = list.indexOf(Constants.DEFAULT_DIFFICULTY);
    difficultyIndex = normal >= 0 ? normal : 0;
    songPushTimer = 0.35;
  }

  function changeDifficulty(dir:Int):Void
  {
    final list:Array<String> = hostDifficulties();
    difficultyIndex = FlxMath.wrap(difficultyIndex + dir, 0, list.length - 1);
    songPushTimer = 0.2;
  }

  function pushSongChoice():Void
  {
    songPushTimer = -1;
    if (!client.isHost) return;
    final song:Null<Song> = hostSong();
    if (song == null) return;
    final difficulty:String = hostDifficulty();
    final variation:String = song.hasDifficulty(difficulty, Constants.DEFAULT_VARIATION) ? Constants.DEFAULT_VARIATION : song.getFirstValidVariation(difficulty, null, song.variations) ?? Constants.DEFAULT_VARIATION;
    client.selectSong({
      song: song.id,
      title: song.songName,
      difficulty: difficulty,
      variation: variation
    });
  }

  function syncHostSong():Void
  {
    final room = client.room;
    if (room == null || room.song == null || songPushTimer >= 0) return;
    final index:Int = songIds.indexOf(room.song.song);
    if (index < 0) return;
    songIndex = index;
    final difficulty:Int = hostDifficulties().indexOf(room.song.difficulty);
    if (difficulty >= 0) difficultyIndex = difficulty;
  }

  function askText(title:String, value:String, maxLength:Int, hidden:Bool, filter:Null<EReg>, done:String->Void):Void
  {
    FunkinSound.playOnce(Paths.sound('ui/main-menu/confirm-menu').toFlxSoundAsset(), 0.6);
    openSubState(new OnlineTextInput(title, value, result ->
    {
      inputCooldown = 0.15;
      if (result != null) done(result);
      refreshAll(false);
    }, maxLength, hidden, filter));
  }

  function joinRoom(code:String, locked:Bool):Void
  {
    final clean:String = code.trim().toUpperCase();
    if (clean.length == 0) return;
    if (locked)
    {
      askText('Password', '', 32, true, null, password -> client.joinRoom(clean, password));
      return;
    }
    client.joinRoom(clean, '');
  }

  function toggleConnection():Void
  {
    if (client.status != Disconnected || client.reconnecting)
    {
      client.disconnect('You left the server.');
      return;
    }
    final host:String = hostField.trim();
    final playerName:String = nameField.trim();
    if (host.length == 0)
    {
      setNotice(client.servers.checking ? 'Waiting for the public servers, try again in a moment.' : 'Type the server address or pick a public server.');
      return;
    }
    if (playerName.length == 0)
    {
      setNotice('Pick a name first.');
      return;
    }
    client.remember(host, portField, playerName);
    client.connect(host, portField, playerName);
    refreshAll(false);
  }

  function setNotice(text:String):Void
  {
    notice = text;
    noticeTime = 4;
  }

  function onMessage(message:Dynamic):Void
  {
    if (leaving) return;
    final type:String = Std.string(message.type);
    switch (type)
    {
      case 'connected':
        setNotice('Connected to ${client.address}.');
        FunkinSound.playOnce(Paths.sound('ui/main-menu/confirm-menu').toFlxSoundAsset(), 0.5);
        client.listPlayers();
      case 'welcome' if (message.resumed == true):
        setNotice('Reconnected!');
      case 'welcome':
        if (client.motd.length > 0) setNotice(client.motd);
        nameField = client.name;
      case 'renamed':
        nameField = client.name;
      case 'account' if (message.loggedIn == true):
        accountPassword = '';
        accountConfirm = '';
        setNotice('Welcome, ${client.account.name}!');
        FunkinSound.playOnce(Paths.sound('ui/main-menu/confirm-menu').toFlxSoundAsset(), 0.6);
        client.listPlayers();
      case 'password_changed':
        setNotice('Password changed.');
      case 'waking':
        setNotice('The server was asleep. It is waking up, this can take a minute.');
      case 'disconnected':
        setNotice(Std.string(message.message));
      case 'error':
        setNotice(Std.string(message.message));
        FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu').toFlxSoundAsset());
      case 'joined' if (message.mode == funkin.chess.ChessOnline.MODE):
        client.onMessage.remove(onMessage);
        busy = true;
        Transition.switchState(() -> new funkin.ui.chess.ChessState({online: true}), {assetQuery: funkin.ui.chess.ChessState.queryAssets});
        return;
      case 'joined':
        creating = false;
        syncHostSong();
      case 'chat':
        if (message.system != true) playScroll(0.4);
      case 'react':
        showReaction(Std.int(message.id), Std.string(message.emote));
      case 'left':
        setNotice(message.reason == 'kicked' ? 'The host removed you from the room.' : 'You left the room.');
        client.listPlayers();
      case 'reconnecting':
        setNotice('Connection lost, trying again in ${Std.int(message.delay)}s...');
      case 'servers':
        pickBestServer();
      case 'discovered':
        setNotice(client.discovered.length == 0 ? 'No servers found on this network.' : 'Found ${client.discovered.length} server(s).');
      case 'probe':
        if (message.online != true && !client.connected) setNotice('The server did not answer.');
      case 'room':
        syncHostSong();
      default:
    }
    refreshAll(false);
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

  function rememberSelection():Void
  {
    final id:Null<String> = entries[selected]?.id;
    if (id == null || id == 'back' || id == 'disconnect' || id == 'leave' || !client.connected) lastSelected.remove(page);
    else
      lastSelected.set(page, id);
  }

  function enterPage():Void
  {
    if (page == Room) syncHostSong();
    if (page == Players) client.listPlayers();
    profileName = '';
    profile = null;
  }

  function refreshAll(force:Bool):Void
  {
    final next:OnlinePage = currentPage();
    final changed:Bool = next != page;
    if (changed)
    {
      rememberSelection();
      page = next;
      enterPage();
    }

    entries = buildEntries();
    if (changed || list.itemCount == 0)
    {
      list.itemCount = 0;
      list.itemCount = entries.length;
      final last:Null<String> = lastSelected.get(page);
      var start:Int = 0;
      for (i in 0...entries.length) if (entries[i].id == last) start = i;
      list.select(start, true);
      list.enter(FlxG.width, 0, 0.45, 0.05);
    }
    else
    {
      list.sync(entries.length);
    }
    refreshHeader();
    refreshPanel();
  }

  function refreshHeader():Void
  {
    final room = client.room;
    final color:FlxColor = FlxColor.interpolate(PAGE_COLORS.get(page), FlxColor.WHITE, 0.25);
    switch (page)
    {
      case Server:
        switch (client.status)
        {
          case Connecting: selector.showWord(client.waking ? 'WAKING UP' : 'JOINING', WARN);
          case Connected: selector.showWord('ONLINE', GOOD);
          case Disconnected: selector.showWord(client.reconnecting ? 'JOINING' : 'OFFLINE', client.reconnecting ? WARN : BAD);
        }
        selector.setChoices(0, 0, false);
      case Lobby:
        selector.showWord(FILTER_NAMES[roomFilter], 0xFFFFE500);
        selector.setChoices(FILTER_NAMES.length, roomFilter, true);
      case Create:
        selector.showWord('NEW ROOM', color);
        selector.setChoices(0, 0, false);
      case Players:
        selector.showWord('PLAYERS', color);
        selector.setChoices(0, 0, false);
      case Account:
        selector.showWord(client.account != null ? 'ACCOUNT' : 'GUEST', color);
        selector.setChoices(0, 0, false);
      case Room:
        if (room.song == null && !client.isHost)
        {
          selector.showWord('WAITING', color);
          selector.setChoices(0, 0, false);
        }
        else
        {
          final own:Bool = client.isHost;
          selector.showDifficulty(own ? hostDifficulty() : room.song.difficulty);
          if (own) selector.setChoices(hostDifficulties().length, difficultyIndex, room.state == 'lobby');
          else
            selector.setChoices(0, 0, false);
        }
    }

    tabs.select(Std.int(Math.max(0, TABS.indexOf(tab))), [for (item in TABS) tabOpen(item)]);
    tabs.setCaption(room != null ? 'CODE ${room.code}' : null);

    final account:Null<OnlineAccount> = client.account;
    if (page == Account && account != null) board.show('BEST SCORE', account.bestScore, client.latency);
    else
      board.show('PLAYERS', client.connected ? client.playersOnline : 0, client.latency);

    final server:String = switch (client.status)
    {
      case Connected: client.serverName.length > 0 ? client.serverName : client.address;
      case Connecting: 'CONNECTING';
      case Disconnected: client.reconnecting ? 'RECONNECTING' : 'NO SERVER';
    };
    setServerText(server.toUpperCase());
    stage.showLevel(page == Room ? levelOf(client.isHost ? hostSong() : (room.song != null ? SongRegistry.instance.fetchEntry(room.song.song) : null)) : null);
  }

  function setServerText(text:String):Void
  {
    if (serverText.text == text) return;
    final size:Int = Std.int(FlxMath.bound(420 / Math.max(1, text.length) / 0.605, 20, 48));
    serverText.size = size;
    serverText.text = text;
    if (serverText.textField.textWidth > 420) serverText.text = text.substr(0, 32) + '..';
  }

  function refreshPanel():Void
  {
    final entry:Null<OnlineEntry> = entries[selected];
    final account:Null<OnlineAccount> = client.account;
    final content:OnlinePanelContent = {
      title: '',
      subtitle: '',
      text: '',
      accent: PAGE_COLORS.get(page),
      me: client.id
    };
    switch (page)
    {
      case Server:
        content.title = 'Play together';
        content.subtitle = hostField.length > 0 ? hostField : 'No server picked yet';
        final probe = client.lastProbe;
        var info:String = 'Pick a public server or type an address, choose a name and connect.\n\n';
        if (client.waking) info += 'The server was asleep.\nWaking up, ${Std.int(client.wakingFor)}s...';
        else if (client.probing) info += 'Checking the server...';
        else if (probe != null && probe.online && probe.info != null)
          info += 'Online  ${Std.int(probe.ping)} ms\n${probe.info.clients} playing, ${probe.info.rooms} rooms' + (probe.info.motd.length > 0 ? '\n\n${probe.info.motd}' : '');
        else if (probe != null) info += 'This server is not answering.';
        if (client.hasSavedLogin) info += '\n\nYour account logs in by itself after connecting.';
        content.text = info;
      case Lobby:
        content.title = 'Rooms';
        content.subtitle = client.rooms.length == 1 ? '1 room' : '${client.rooms.length} rooms';
        content.text = client.rooms.length == 0 ? 'No rooms yet.\n\nCreate one or quick join!' : 'Pick a room to see it here.';
        if (entry != null && entry.id.startsWith('room:'))
        {
          final code:String = entry.id.substr(5);
          for (summary in client.rooms)
            if (summary.code == code) describeRoom(summary, content);
        }
      case Create:
        content.title = 'New room';
        content.subtitle = roomName;
        final lines:Array<String> = ['$roomPlayers players'];
        if (roomPrivate) lines.push('Hidden from the list');
        if (roomPassword.length > 0) lines.push('Needs a password');
        if (roomAutoStart) lines.push('Starts when everyone is ready');
        content.text = lines.join('\n\n');
      case Players:
        final accounts:Int = [for (user in client.users) if (user.account) user].length;
        content.title = 'Players';
        content.subtitle = '${client.usersTotal} connected, $accounts with accounts';
        content.text = 'Accept on a player to join their room or see their profile.';
        if (entry != null && entry.id.startsWith('user:'))
        {
          final id:Int = Std.parseInt(entry.id.substr(5)) ?? -1;
          for (user in client.users)
            if (user.id == id) describePlayer(user, content);
        }
      case Account:
        if (account != null)
        {
          content.title = account.name;
          content.subtitle = 'MultiSlice account since ${formatDate(account.created)}';
          content.stats = statsOf(account);
        }
        else
        {
          content.title = 'MultiSlice account';
          content.subtitle = client.accountBusy ? 'Please wait...' : 'Optional, guests can play too';
          content.text = 'With an account:\n\nYour name is reserved for you.\n\nWins, matches and best scores are saved.\n\nIt logs in by itself on this device.\n\nOthers see the MS badge.';
        }
      case Room:
        final room = client.room;
        content.title = room.name;
        content.subtitle = '${room.players.length}/${room.maxPlayers} players' + (room.locked ? ', locked' : '');
        content.text = room.song == null ? 'Waiting for the host to pick a song' : '${room.song.title}\n${room.song.difficulty.toUpperCase()}';
        content.room = room;
        content.chat = client.chatHistory.slice(-6);
    }
    panel.show(content);
  }

  function describeRoom(summary:OnlineRoomSummary, content:OnlinePanelContent):Void
  {
    content.title = summary.name;
    content.subtitle = 'Code ${summary.code}';
    final lines:Array<String> = ['Players  ${summary.players}/${summary.maxPlayers}'];
    if (summary.host != null) lines.push('Host  ${summary.host}');
    if (summary.song != null) lines.push((summary.mode == funkin.chess.ChessOnline.MODE ? 'Game  ' : 'Song  ') + summary.song);
    lines.push(summary.state == 'lobby' ? 'In the lobby' : 'Playing now');
    if (summary.locked) lines.push('Needs a password');
    content.text = lines.join('\n\n');
  }

  function describePlayer(user:OnlineUser, content:OnlinePanelContent):Void
  {
    content.title = user.name;
    content.subtitle = user.account ? 'MultiSlice account' : 'Guest';
    content.text = describeUser(user);
    if (user.account && profile != null && profileName == user.name) content.stats = statsOf(profile);
    else if (user.account) content.text += '\n\n${user.wins} wins in ${user.matches} matches';
    if (user.room != null && user.id != client.id) content.text += '\n\nAccept to join their room.';
  }

  function statsOf(account:OnlineAccount):Array<Array<String>>
  {
    final rate:Int = account.matches > 0 ? Math.round(account.wins / account.matches * 100) : 0;
    return [
      ['MATCHES', Std.string(account.matches)],
      ['WINS', Std.string(account.wins)],
      ['WIN RATE', '$rate%'],
      ['BEST SCORE', Std.string(Std.int(account.bestScore))],
      ['BEST ACCURACY', '${Math.round(account.bestAccuracy * 100) / 100}%'],
      ['TOTAL SCORE', Std.string(Std.int(account.totalScore))]
    ];
  }

  function formatDate(time:Float):String
  {
    if (time <= 0) return 'today';
    final date:Date = Date.fromTime(time);
    final months:Array<String> = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[date.getMonth()]} ${date.getDate()}, ${date.getFullYear()}';
  }

  function showReaction(playerId:Int, emote:String):Void
  {
    final text:FlxText = new FlxText(panel.x - 150 + FlxG.random.float(-20, 20), (panel.playerPosition(client.room, playerId) ?? FlxG.height * 0.5) + 6, 200, emote, 34);
    text.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), 34, FlxColor.fromHSB(FlxG.random.float(0, 360), 0.5, 1), CENTER, OUTLINE, FlxColor.BLACK);
    text.borderSize = 3;
    text.angle = FlxG.random.float(-12, 12);
    text.scale.set(0.4, 0.4);
    popups.add(text);
    FlxTween.tween(text.scale, {x: 1, y: 1}, 0.25, {ease: FlxEase.backOut});
    FlxTween.tween(text, {y: text.y - 80, alpha: 0}, 1.4, {
      startDelay: 0.5,
      ease: FlxEase.quadIn,
      onComplete: _ ->
      {
        popups.remove(text, true);
        text.destroy();
      }
    });
    playScroll(0.5);
  }

  function changeSelection(dir:Int):Void
  {
    if (entries.length == 0) return;
    list.select(FlxMath.wrap(selected + dir, 0, entries.length - 1));
  }

  function selectionChanged():Void
  {
    playScroll(0.4);
    stage.dj?.onPlayerAction();
    refreshPanel();
  }

  function changeValue(dir:Int):Void
  {
    final entry:Null<OnlineEntry> = entries[selected];
    if (entry == null || entry.disabled == true || entry.change == null)
    {
      turnSelector(dir);
      return;
    }
    entry.change(dir);
    list.spriteFor(selected)?.nudge(dir);
    playScroll(0.4);
    refreshAll(false);
  }

  function pressCapsule(capsule:OnlineCapsule, index:Int, point:FlxPoint):Bool
  {
    if (index != selected) return false;
    switch (capsule.spotAt(point))
    {
      case Less:
        changeValue(-1);
      case More:
        changeValue(1);
      default:
        return false;
    }
    return true;
  }

  function acceptSelected():Void
  {
    final entry:Null<OnlineEntry> = entries[selected];
    if (entry == null || busy) return;
    if (entry.disabled == true)
    {
      FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu').toFlxSoundAsset(), 0.6);
      return;
    }
    final action:Null<Void->Void> = entry.accept != null ? entry.accept : (entry.change != null ? () -> entry.change(1) : null);
    if (action == null) return;
    if (entry.flicker == true)
    {
      busy = true;
      FunkinSound.playOnce(Paths.sound('ui/main-menu/confirm-menu').toFlxSoundAsset());
      list.spriteFor(selected)?.confirm();
      new FlxTimer().start(0.45, _ ->
      {
        busy = false;
        if (leaving) return;
        action();
        if (!leaving) refreshAll(false);
      });
      return;
    }
    if (entry.change == null || entry.accept != null) playScroll(0.5);
    action();
    if (!leaving) refreshAll(false);
  }

  function goBack():Void
  {
    if (busy || leaving) return;
    switch (page)
    {
      case Create:
        FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu').toFlxSoundAsset());
        creating = false;
        refreshAll(true);
      case Room:
        FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu').toFlxSoundAsset());
        client.leaveRoom();
      default:
        leave();
    }
  }

  override public function beatHit():Bool
  {
    if (!super.beatHit()) return false;
    stage.beat();
    return true;
  }

  function updateHint():Void
  {
    final entry:Null<OnlineEntry> = entries[selected];
    final urgent:Bool = noticeTime > 0;
    var text:String = entry?.hint ?? '';
    if (urgent) text = notice;
    else if (text.length == 0) text = client.lastChat.length > 0 && page != Room ? client.lastChat : 'Q / E to switch tabs';
    if (hintText.text != text)
    {
      hintText.text = text;
      hintText.size = text.length > 42 ? 20 : 24;
    }
    hintText.color = urgent ? 0xFFFFE08A : 0xFF8A8A8A;
    final left:Float = titleText.x + titleText.width + 12;
    final right:Float = serverText.x + serverText.fieldWidth - serverText.textField.textWidth - 12;
    final width:Float = Math.min(HINT_WIDTH, right - left);
    if (Math.abs(hintText.fieldWidth - width) > 1) hintText.fieldWidth = width;
    hintText.x = (left + right - width) / 2;
    placeBar();
  }

  function placeBar():Void
  {
    bar.y = barOffset;
    for (text in [titleText, serverText, hintText]) text.y = barOffset + (BAR_HEIGHT - text.height) / 2;
  }

  override public function update(elapsed:Float):Void
  {
    list.interactive = !leaving && !busy && subState == null && inputCooldown <= 0;
    super.update(elapsed);
    if (leaving)
    {
      placeBar();
      return;
    }

    if (noticeTime > 0) noticeTime -= elapsed;
    client.browser.update();
    updateHint();

    if (songPushTimer >= 0)
    {
      songPushTimer -= elapsed;
      if (songPushTimer < 0) pushSongChoice();
    }

    if (client.status == Connecting || client.reconnecting || client.probing || client.discovering || client.servers.checking || client.accountBusy)
    {
      liveRefresh -= elapsed;
      if (liveRefresh <= 0)
      {
        liveRefresh = 0.25;
        refreshAll(false);
      }
    }

    if (client.connected)
    {
      usersRefresh -= elapsed;
      if (usersRefresh <= 0)
      {
        usersRefresh = page == Players ? 4 : 15;
        client.listPlayers();
      }
    }

    if (inputCooldown > 0)
    {
      inputCooldown -= elapsed;
      return;
    }
    if (busy || subState != null) return;
    handleInput();
  }

  function handleInput():Void
  {
    if (controls.UI_UP_P) changeSelection(-1);
    if (controls.UI_DOWN_P) changeSelection(1);
    #if FLX_MOUSE
    if (FlxG.mouse.wheel != 0) changeSelection(FlxG.mouse.wheel > 0 ? -1 : 1);
    #end
    if (controls.UI_LEFT_P) changeValue(-1);
    if (controls.UI_RIGHT_P) changeValue(1);
    if (controls.FREEPLAY_LEFT) switchTab(-1);
    if (controls.FREEPLAY_RIGHT) switchTab(1);
    if (controls.ACCEPT_P) acceptSelected();
    else if (controls.BACK_P) goBack();
    if (busy || leaving || subState != null) return;

    for (pointer in flixel.input.FlxPointers.list)
    {
      if (!pointer.justReleased || pointer.maxDistance > 20 || list.viewport.containsXY(pointer.startX, pointer.startY) && pointer.startY > 140) continue;
      final point:FlxPoint = FlxPoint.get(pointer.x, pointer.y);
      final next:Int = tabs.tabAt(point);
      final arrow:Int = selector.arrowAt(point);
      point.put();
      if (next >= 0) setTab(TABS[next]);
      else if (arrow != 0) turnSelector(arrow);
    }
  }

  function leave():Void
  {
    if (leaving) return;
    leaving = true;
    if (client.room != null) client.leaveRoom();
    client.onMessage.remove(onMessage);
    FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu').toFlxSoundAsset());
    final time:Float = 0.4;
    stage.leave(time);
    list.path = null;
    for (sprite in list.members)
      if (sprite != null) FlxTween.tween(sprite, {x: FlxG.width + 60}, time * 0.8, {ease: FlxEase.expoIn});
    list.active = false;
    FlxTween.tween(this, {barOffset: -170}, time * 0.6, {ease: FlxEase.expoIn});
    FlxTween.tween(selector, {x: -460}, time * 0.7, {ease: FlxEase.expoIn});
    FlxTween.tween(tabs, {y: -120}, time * 0.7, {ease: FlxEase.expoIn});
    for (sprite in [(board : FlxSprite), panel]) FlxTween.tween(sprite, {x: sprite.x + 480}, time * 0.8, {ease: FlxEase.expoIn});
    new FlxTimer().start(time + 0.03, _ -> Transition.switchState(() -> new funkin.ui.mainmenu.MainMenuState(), {
      assetQuery: funkin.ui.mainmenu.MainMenuState.queryAssets,
      transition: None
    }));
  }

  override public function destroy():Void
  {
    rememberSelection();
    client.onMessage.remove(onMessage);
    client.stopBrowsing();
    super.destroy();
  }
}
#end
