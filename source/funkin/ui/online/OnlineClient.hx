package funkin.ui.online;

#if sys
import flixel.FlxG;
import flixel.util.FlxSave;
import flixel.util.FlxSignal.FlxTypedSignal;
import funkin.util.mobile.DeviceSupport;
import network.Client;
import network.Discovery;
import network.Probe;
import network.Probe.ProbeResult;
import network.Http as NetHttp;
import network.RoomBrowser;
import network.ServerList;
import network.WebSocket;
import network.ServerList.ServerListEntry;
import network.Types.DiscoveredServer;
import network.Types.NetworkError;
import network.Types.RoomSummary;

using StringTools;

enum OnlineStatus
{
  Disconnected;
  Connecting;
  Connected;
}

typedef OnlinePlayer =
{
  id:Int,
  name:String,
  ready:Bool,
  host:Bool,
  connected:Bool,
  hasSong:Bool,
  loaded:Bool,
  ping:Int,
  score:Float,
  accuracy:Float,
  misses:Int,
  finished:Bool,
  ?spectator:Bool,
  ?account:Bool
}

typedef OnlineAccount =
{
  name:String,
  created:Float,
  matches:Int,
  wins:Int,
  bestScore:Float,
  totalScore:Float,
  bestAccuracy:Float
}

typedef OnlineUser =
{
  id:Int,
  name:String,
  account:Bool,
  wins:Int,
  matches:Int,
  state:String,
  ?room:String,
  ?roomName:String,
  inRoom:Bool,
  ping:Int,
  away:Bool,
  spectator:Bool
}

typedef OnlineSong =
{
  song:String,
  title:String,
  difficulty:String,
  variation:String
}

typedef OnlineRoom =
{
  code:String,
  name:String,
  state:String,
  hostId:Int,
  maxPlayers:Int,
  locked:Bool,
  autoStart:Bool,
  matchId:Int,
  ?song:OnlineSong,
  players:Array<OnlinePlayer>,
  ?spectators:Array<OnlinePlayer>
}

typedef OnlineRoomSummary =
{
  code:String,
  name:String,
  players:Int,
  maxPlayers:Int,
  state:String,
  locked:Bool,
  ?song:String,
  ?host:String,
  ?mode:String
}

typedef OnlineRanking =
{
  place:Int,
  id:Int,
  name:String,
  score:Float,
  accuracy:Float,
  misses:Int
}

typedef OnlineServerEntry =
{
  name:String,
  host:String,
  port:Int,
  players:Int,
  rooms:Int,
  motd:String
}

class OnlineClient
{
  public static final PROTOCOL:Int = 3;

  public static final GAME:String = 'multislice';

  public static final DEFAULT_PORT:Int = 7777;

  public static final DISCOVERY_PORT:Int = 7778;

  static final DISCOVERY_REQUEST:String = 'MULTISLICE_DISCOVER';

  static final MAX_CHAT_LINES:Int = 120;

  /**
   * The public server list in the repository, so new servers show up without an update.
   */
  public static final SERVER_LIST_URL:String = 'https://raw.githubusercontent.com/MultiSliceCrew/MultiSlice/dev/server/servers.json';

  /**
   * Seconds before the public servers are checked again.
   */
  static final SERVER_CHECK_AGE:Float = 45;

  static final WAKE_TIMEOUT:Float = 90;

  static final GAME_TYPES:Map<String, String> = [
    'ready' => 'ms_ready',
    'song_status' => 'ms_song_status',
    'select_song' => 'ms_select_song',
    'room_settings' => 'ms_settings',
    'start' => 'ms_start',
    'loaded' => 'ms_loaded',
    'score' => 'ms_score',
    'finish' => 'ms_finish',
    'chat' => 'chat',
    'kick' => 'kick',
    'transfer_host' => 'host',
    'leave_room' => 'leave',
    'bye' => 'bye'
  ];

  static var _instance:Null<OnlineClient> = null;

  public static var instance(get, never):OnlineClient;

  static function get_instance():OnlineClient
  {
    if (_instance == null) _instance = new OnlineClient();
    return _instance;
  }

  public static var exists(get, never):Bool;

  static function get_exists():Bool
  {
    return _instance != null;
  }

  public static function startAutoConnect():Void
  {
    final client:OnlineClient = instance;
    if (client.autoConnect && client.savedHost.length > 0) client.tryAutoConnect();
    else if (client.autoConnect) client.loadServers();
  }

  public static function buildUrl(host:String, port:Int):String
  {
    final trimmed:String = host.trim();
    if (trimmed.startsWith('ws://') || trimmed.startsWith('wss://')) return trimmed;
    if (trimmed.startsWith('http://')) return 'ws://' + trimmed.substr(7);
    if (trimmed.startsWith('https://')) return 'wss://' + trimmed.substr(8);
    final hasPort:Bool = trimmed.indexOf(':') > 0 && trimmed.indexOf(']') < 0 && trimmed.split(':').length == 2;
    return 'ws://' + (hasPort ? trimmed : '$trimmed:$port') + '/';
  }

  public final onMessage:FlxTypedSignal<Dynamic->Void> = new FlxTypedSignal<Dynamic->Void>();

  public final network:Client = new Client();

  public var status(get, never):OnlineStatus;

  function get_status():OnlineStatus
  {
    if (network.connected) return Connected;
    if (network.connecting || network.waking) return Connecting;
    return Disconnected;
  }

  public var waking(get, never):Bool;

  function get_waking():Bool
  {
    return network.waking;
  }

  public var wakingFor(get, never):Float;

  function get_wakingFor():Float
  {
    return network.wakingFor;
  }

  public final browser:RoomBrowser;

  public var seeking(default, null):Bool = false;

  final held:Array<Dynamic> = [];

  var ignoredLeaves:Int = 0;

  public var id(get, never):Int;

  function get_id():Int
  {
    return network.id;
  }

  public var name(default, null):String = '';

  public var motd(default, null):String = '';

  public var serverName(default, null):String = '';

  public var address(default, null):String = '';

  public var room(default, null):Null<OnlineRoom> = null;

  public var rooms(default, null):Array<OnlineRoomSummary> = [];

  public var playersOnline(default, null):Int = 0;

  public var lastResults(default, null):Array<OnlineRanking> = [];

  /**
   * The MultiSlice account you are logged in with, null for guests.
   */
  public var account(default, null):Null<OnlineAccount> = null;

  public var accountBusy(default, null):Bool = false;

  /**
   * Everyone on the server, filled by `listPlayers`.
   */
  public var users(default, null):Array<OnlineUser> = [];

  public var usersTotal(default, null):Int = 0;

  public var loadingUsers(default, null):Bool = false;

  public var hasSavedLogin(get, never):Bool;

  function get_hasSavedLogin():Bool
  {
    return setting('accountToken', '').length > 0;
  }

  public var savedAccountName(get, never):String;

  function get_savedAccountName():String
  {
    return setting('accountName', '');
  }

  public var latency(get, never):Int;

  function get_latency():Int
  {
    return network.connected ? Math.round(network.latency) : -1;
  }

  public var maxPlayersLimit(default, null):Int = 8;

  public final chatHistory:Array<String> = [];

  public var lastChat(default, null):String = '';

  public var reconnecting(get, never):Bool;

  function get_reconnecting():Bool
  {
    return network.reconnecting;
  }

  public var reconnectIn(get, never):Float;

  function get_reconnectIn():Float
  {
    return network.reconnectIn;
  }

  public var discovered(default, null):Array<OnlineServerEntry> = [];

  /**
   * Public servers from the repository, the game assets and mods, with their ping and players.
   */
  public final servers:ServerList = new ServerList(GAME, Std.string(PROTOCOL));

  var serversLoaded:Bool = false;

  public var discovering(default, null):Bool = false;

  public var probing(default, null):Bool = false;

  public var lastProbe(default, null):Null<ProbeResult> = null;

  public var connected(get, never):Bool;

  function get_connected():Bool
  {
    return network.connected;
  }

  public var isHost(get, never):Bool;

  function get_isHost():Bool
  {
    return room != null && room.hostId == id;
  }

  public var isSpectator(get, never):Bool;

  function get_isSpectator():Bool
  {
    if (room == null || room.spectators == null) return false;
    for (player in room.spectators)
    {
      if (player.id == id) return true;
    }
    return false;
  }

  public var savedHost(get, never):String;

  function get_savedHost():String
  {
    return setting('host', '');
  }

  public var savedPort(get, never):Int;

  function get_savedPort():Int
  {
    return Std.parseInt(setting('port', Std.string(DEFAULT_PORT))) ?? DEFAULT_PORT;
  }

  public var savedName(get, never):String;

  function get_savedName():String
  {
    return setting('name', '');
  }

  public var autoConnect(get, set):Bool;

  function get_autoConnect():Bool
  {
    return setting('autoConnect', 'true') == 'true';
  }

  function set_autoConnect(value:Bool):Bool
  {
    store('autoConnect', value ? 'true' : 'false');
    if (!value && status == Disconnected) cancelReconnect();
    return value;
  }

  var userClosed:Bool = false;

  var everConnected:Bool = false;

  var lastHost:String = '';

  var lastPort:Int = DEFAULT_PORT;

  var discovery:Null<Discovery> = null;

  final save:FlxSave = new FlxSave();

  function new()
  {
    save.bind('online', 'MultiSlice');
    network.game = GAME;
    network.protocol = PROTOCOL;
    network.autoReconnect = true;
    network.reconnectDelay = 1;
    network.maxReconnectDelay = 30;
    network.pingInterval = 2;
    network.timeout = 12;
    network.queueWhileOffline = true;
    network.firstReconnectDelay = 0.25;
    network.wakeTimeout = WAKE_TIMEOUT;
    network.onWaking = () -> onMessage.dispatch({type: 'waking'});
    network.onRaw = receive;
    browser = new RoomBrowser(network);
    browser.onChange = () ->
    {
      rooms = [for (entry in browser.rooms) summarize(entry)];
      onMessage.dispatch({type: 'rooms', rooms: rooms});
    };
    network.onConnect = onConnected;
    network.onDisconnect = onDisconnected;
    network.onReconnecting = onReconnecting;
    network.onError = onNetworkError;
    network.onRenamed = newName ->
    {
      name = newName;
      onMessage.dispatch({type: 'renamed', name: newName});
    };
    servers.defaultPort = DEFAULT_PORT;
    servers.onChange = () -> onMessage.dispatch({type: 'servers'});
    FlxG.signals.preUpdate.add(poll);
    DeviceSupport.onNetworkChange.add(online -> if (online) comeBack());
    DeviceSupport.onNetworkAvailable.add(available ->
    {
      if (available) comeBack();
      else if (network.socket != null && (network.connected || network.connecting)) network.socket.close(4002, 'No internet connection.');
    });
    lime.app.Application.current.onExit.add(_ -> network.disconnect('The game was closed'));
  }

  function comeBack():Void
  {
    if (userClosed) return;
    if (network.reconnecting) network.reconnectNow();
    else if (status == Disconnected && autoConnect && targetHost().length > 0) tryAutoConnect();
  }

  function setting(key:String, fallback:String):String
  {
    final value:Dynamic = Reflect.field(save.data, key);
    return value == null ? fallback : Std.string(value);
  }

  function store(key:String, value:String):Void
  {
    Reflect.setField(save.data, key, value);
    save.flush();
  }

  public function remember(host:String, port:Int, playerName:String):Void
  {
    store('host', host);
    store('port', Std.string(port));
    store('name', playerName);
  }

  function targetHost():String
  {
    return lastHost.length > 0 ? lastHost : savedHost;
  }

  function targetPort():Int
  {
    return lastHost.length > 0 ? lastPort : savedPort;
  }

  function targetName():String
  {
    if (name.length > 0) return name;
    final saved:String = savedName;
    return saved.length > 0 ? saved : 'Player' + FlxG.random.int(1000, 9999);
  }

  public function connect(host:String, port:Int, playerName:String):Void
  {
    userClosed = false;
    final sameServer:Bool = host == setting('sessionHost', '') && port == Std.parseInt(setting('sessionPort', '0'));
    lastHost = host;
    lastPort = port;
    open(host, port, playerName, sameServer ? setting('token', '') : '');
  }

  function tryAutoConnect():Void
  {
    if (status != Disconnected || !DeviceSupport.networkAvailable) return;
    userClosed = false;
    lastHost = savedHost;
    lastPort = savedPort;
    final sameServer:Bool = lastHost == setting('sessionHost', '') && lastPort == Std.parseInt(setting('sessionPort', '0'));
    open(lastHost, lastPort, targetName(), sameServer ? setting('token', '') : '');
  }

  function open(host:String, port:Int, playerName:String, session:String):Void
  {
    name = playerName;
    address = host.startsWith('ws') ? host : '$host:$port';
    everConnected = false;
    network.session = session;
    network.connect(buildUrl(host, port), playerName, null, session);
    onMessage.dispatch({type: 'connecting'});
  }

  public function disconnect(?reason:String):Void
  {
    userClosed = true;
    final wasActive:Bool = status != Disconnected || network.reconnecting;
    network.disconnect(reason ?? 'Disconnected.');
    network.cancelReconnect();
    store('token', '');
    resetSession();
    if (wasActive) onMessage.dispatch({type: 'disconnected', message: reason ?? 'Disconnected.'});
  }

  function resetSession():Void
  {
    room = null;
    rooms = [];
    clearChat();
    OnlineMatch.reset();
  }

  public function cancelReconnect():Void
  {
    network.cancelReconnect();
  }

  function onConnected():Void
  {
    #if android
    androidmanager.net.LocalNetwork.acquireWifiLock(true);
    #end
    everConnected = true;
    name = network.name;
    motd = network.motd;
    serverName = network.serverName;
    maxPlayersLimit = network.limits.maxPlayers ?? 8;
    store('token', network.session);
    store('sessionHost', lastHost.length > 0 ? lastHost : savedHost);
    store('sessionPort', Std.string(lastHost.length > 0 ? lastPort : savedPort));
    if (!network.resumed) resetSession();
    onMessage.dispatch({type: 'connected'});
    DeviceSupport.toast(network.resumed ? 'Reconnected to $serverName' : 'Connected to $serverName');
    onMessage.dispatch({type: 'welcome', id: id, name: name, resumed: network.resumed, server: serverName, motd: motd});
    if (!network.resumed) listRooms();
    if (account == null && hasSavedLogin) resumeAccount();
  }

  function onDisconnected(code:Int, reason:String):Void
  {
    #if android
    androidmanager.net.LocalNetwork.releaseWifiLock();
    #end
    account = null;
    accountBusy = false;
    users = [];
    seeking = false;
    ignoredLeaves = 0;
    held.resize(0);
    onMessage.dispatch({type: 'disconnected', message: reason.length > 0 ? reason : 'Connection lost.'});
  }

  function onReconnecting(delay:Float, attempt:Int):Void
  {
    if (userClosed)
    {
      network.cancelReconnect();
      return;
    }
    if (!everConnected && attempt == 1) onMessage.dispatch({type: 'disconnected', message: 'Could not connect to $address.'});
    onMessage.dispatch({type: 'reconnecting', delay: delay});
  }

  function onNetworkError(error:NetworkError):Void
  {
    if (error.code == 'protocol' || error.code == 'wrong_game' || error.code == 'refused')
    {
      userClosed = true;
      network.cancelReconnect();
    }
    if (error.code == 'socket' && everConnected) return;
    dispatch({type: 'error', code: error.code, message: error.message});
  }

  function report(reply:Dynamic, error:Null<NetworkError>):Void
  {
    if (error != null) onNetworkError(error);
  }

  public function send(message:Dynamic):Void
  {
    final type:String = Std.string(message.type);
    final mapped:Null<String> = GAME_TYPES.get(type);
    final packet:Dynamic = Reflect.copy(message);
    Reflect.deleteField(packet, 'type');
    packet.t = mapped ?? type;
    if (type == 'leave_room')
    {
      network.leaveRoom();
      return;
    }
    network.raw(packet);
  }

  public function register(accountName:String, password:String):Void
  {
    accountRequest({t: 'ms_register', name: accountName.trim(), password: password});
  }

  public function login(accountName:String, password:String):Void
  {
    accountRequest({t: 'ms_login', name: accountName.trim(), password: password});
  }

  function resumeAccount():Void
  {
    accountRequest({t: 'ms_login', token: setting('accountToken', '')});
  }

  public function logout():Void
  {
    store('accountToken', '');
    account = null;
    network.request({t: 'ms_logout'}, report);
    onMessage.dispatch({type: 'account'});
  }

  public function changePassword(oldPassword:String, newPassword:String):Void
  {
    accountBusy = true;
    network.request({t: 'ms_password', old: oldPassword, password: newPassword}, (reply, error) ->
    {
      accountBusy = false;
      if (error != null) onNetworkError(error);
      else
        onMessage.dispatch({type: 'password_changed'});
    });
  }

  public function requestProfile(playerName:String, done:Null<OnlineAccount>->Void):Void
  {
    network.request({t: 'ms_profile', name: playerName}, (reply, error) -> done(error == null && reply != null ? reply.profile : null));
  }

  public function listPlayers():Void
  {
    if (!connected || loadingUsers) return;
    loadingUsers = true;
    network.listPlayers((list, total) ->
    {
      loadingUsers = false;
      usersTotal = total;
      users = [
        for (entry in list)
          {
            id: entry.id,
            name: entry.name,
            account: entry.extra.account == true,
            wins: Std.int(entry.extra.wins ?? 0),
            matches: Std.int(entry.extra.matches ?? 0),
            state: Std.string(entry.extra.state ?? 'menu'),
            room: entry.room,
            roomName: entry.roomName,
            inRoom: entry.inRoom,
            ping: entry.ping,
            away: entry.away,
            spectator: entry.spectator
          }
      ];
      users.sort((a, b) ->
      {
        if (a.id == id) return -1;
        if (b.id == id) return 1;
        if (a.account != b.account) return a.account ? -1 : 1;
        return Reflect.compare(a.name.toLowerCase(), b.name.toLowerCase());
      });
      playersOnline = total;
      onMessage.dispatch({type: 'users'});
    });
  }

  function accountRequest(message:Dynamic):Void
  {
    if (!connected) return;
    accountBusy = true;
    onMessage.dispatch({type: 'account'});
    network.request(message, (reply, error) ->
    {
      accountBusy = false;
      if (error != null)
      {
        if (error.code == 'account_expired') store('accountToken', '');
        onNetworkError(error);
        onMessage.dispatch({type: 'account'});
        return;
      }
      applyAccount(reply.account);
      store('accountToken', Std.string(reply.token));
      store('accountName', account.name);
      store('name', account.name);
      onMessage.dispatch({type: 'account', loggedIn: true});
    });
  }

  function applyAccount(data:Dynamic):Void
  {
    if (data == null) return;
    account = {
      name: Std.string(data.name),
      created: data.created ?? 0,
      matches: Std.int(data.matches ?? 0),
      wins: Std.int(data.wins ?? 0),
      bestScore: data.bestScore ?? 0,
      totalScore: data.totalScore ?? 0,
      bestAccuracy: data.bestAccuracy ?? 0
    };
  }

  public function listRooms():Void
  {
    network.listRooms();
    network.info((info, error) -> {
      if (info == null) return;
      playersOnline = info.clients;
      onMessage.dispatch({type: 'server_info', players: info.clients, rooms: info.rooms});
    });
  }

  public function createRoom(roomName:String, ?password:String, isPrivate:Bool = false, maxPlayers:Int = 4, autoStart:Bool = false):Void
  {
    final message:Dynamic = {
      t: 'create',
      name: roomName,
      password: (password ?? '').length > 0 ? password : null,
      maxPlayers: maxPlayers,
      autoStart: autoStart
    };
    Reflect.setField(message, 'private', isPrivate);
    network.request(message, report);
  }

  public function joinRoom(code:String, ?password:String, spectate:Bool = false):Void
  {
    network.joinRoom(code.trim().toUpperCase(), (password ?? '').length > 0 ? password : null, (joined, error) -> report(null, error), spectate);
  }

  public function spectateRoom(code:String, ?password:String):Void
  {
    joinRoom(code, password, true);
  }

  public function setSpectator(value:Bool):Void
  {
    chat(value ? '/watch' : '/play');
  }

  public function quickJoin():Void
  {
    if (seeking) return;
    network.listRooms(list ->
    {
      final open:Array<RoomSummary> = [
        for (entry in list ?? []) if (RoomBrowser.isOpen(entry) && entry.meta?.mode == null && (entry.meta?.state ?? 'lobby') == 'lobby') entry
      ];
      seek(open, found -> if (!found) createRoom('$name\'s room'));
    });
  }

  public function seek(list:Array<RoomSummary>, done:Bool->Void):Void
  {
    list.sort((a, b) -> RoomBrowser.activeOf(b) - RoomBrowser.activeOf(a));
    seeking = true;
    held.resize(0);
    browser.joinBest(joined ->
    {
      seeking = false;
      final messages:Array<Dynamic> = held.copy();
      held.resize(0);
      ignoredLeaves = 0;
      if (joined == null)
      {
        for (message in messages)
        {
          if (message.t == 'joined') ignoredLeaves++;
          else if (message.t == 'left') ignoredLeaves--;
        }
      }
      else
      {
        var start:Int = messages.length;
        while (start > 0 && messages[start - 1].t != 'joined') start--;
        for (index => message in messages)
          if (index >= start - 1 || message.t == 'ms_room' && message.room?.code == joined.id) handle(message);
      }
      done(joined != null);
    }, list);
  }

  public function stopBrowsing():Void
  {
    browser.stop();
    if (!seeking) return;
    seeking = false;
    held.resize(0);
    network.leaveRoom();
  }

  function receive(message:Dynamic):Void
  {
    if (seeking)
    {
      switch (Std.string(message.t))
      {
        case 'joined' | 'left' | 'ms_room' | 'chat' | 'peer_away' | 'peer_back' | 'pings':
          held.push(message);
          return;
        default:
      }
    }
    else if (ignoredLeaves > 0 && message.t == 'left')
    {
      ignoredLeaves--;
      return;
    }
    handle(message);
  }

  public function leaveRoom():Void
  {
    network.leaveRoom();
  }

  public function chat(text:String):Void
  {
    network.chat(text);
  }

  public function setReady(ready:Bool):Void
  {
    send({type: 'ready', ready: ready});
  }

  public function kick(playerId:Int):Void
  {
    network.kick(playerId);
  }

  public function transferHost(playerId:Int):Void
  {
    network.transferHost(playerId);
  }

  public function updateRoom(settings:Dynamic):Void
  {
    Reflect.setField(settings, 'type', 'room_settings');
    send(settings);
  }

  public function selectSong(song:OnlineSong):Void
  {
    send({
      type: 'select_song',
      song: song.song,
      title: song.title,
      difficulty: song.difficulty,
      variation: song.variation
    });
  }

  public function startMatch():Void
  {
    send({type: 'start'});
  }

  public function react(emote:String):Void
  {
    network.react(emote);
  }

  public function probe(host:String, port:Int):Void
  {
    probing = true;
    WebSocket.prewarm(buildUrl(host, port));
    Probe.server(buildUrl(host, port), result ->
    {
      probing = false;
      lastProbe = result;
      onMessage.dispatch({type: 'probe', online: result.online, ping: result.ping, error: result.error});
    });
  }

  public function findPlayer(playerId:Int):Null<OnlinePlayer>
  {
    if (room == null) return null;
    for (player in room.players)
    {
      if (player.id == playerId) return player;
    }
    if (room.spectators != null)
    {
      for (player in room.spectators)
      {
        if (player.id == playerId) return player;
      }
    }
    return null;
  }

  /**
   * Loads the public servers once and checks them. Later calls only check servers that were not checked recently.
   */
  public function loadServers():Void
  {
    if (serversLoaded)
    {
      servers.refresh(SERVER_CHECK_AGE);
      return;
    }
    serversLoaded = true;
    final bundled:Null<String> = funkin.Paths.getText('data/online/servers.json');
    if (bundled != null) servers.load(bundled, true);
    final cached:String = setting('serverListCache', '');
    if (cached.length > 0) servers.load(cached);
    servers.refresh();
    if (!DeviceSupport.online) return;
    NetHttp.getJson(SERVER_LIST_URL, data ->
    {
      if (data == null) return;
      store('serverListCache', haxe.Json.stringify(data));
      servers.loadData(data, true);
      servers.refresh(SERVER_CHECK_AGE);
    });
  }

  /**
   * The best public server to offer when no address was typed yet.
   */
  public function bestServer():Null<ServerListEntry>
  {
    return servers.best();
  }

  public function discover():Void
  {
    if (discovering) return;
    discovering = true;
    discovered = [];
    #if android
    androidmanager.net.LocalNetwork.acquireMulticastLock();
    #elseif ios
    ios.net.LocalNetwork.requestAccess(DISCOVERY_PORT);
    #end
    final search:Discovery = new Discovery(DISCOVERY_PORT, DISCOVERY_REQUEST, GAME);
    search.onDone = servers -> {
      #if android
      androidmanager.net.LocalNetwork.releaseMulticastLock();
      #end
      discovery = null;
      discovering = false;
      discovered = [
        for (server in servers)
          {
            name: server.name,
            host: server.host,
            port: server.port,
            players: server.clients,
            rooms: server.rooms,
            motd: server.motd
          }
      ];
      onMessage.dispatch({type: 'discovered'});
    };
    discovery = search;
    search.start();
  }

  function pushChat(line:String):Void
  {
    chatHistory.push(line);
    while (chatHistory.length > MAX_CHAT_LINES) chatHistory.shift();
    lastChat = line;
  }

  function clearChat():Void
  {
    chatHistory.resize(0);
    lastChat = '';
  }

  function poll():Void
  {
    network.update();
    servers.update();
    if (probing) Probe.update();
    if (discovery != null) discovery.update();
  }

  function dispatch(message:Dynamic):Void
  {
    OnlineMatch.handle(Std.string(message.type), message);
    onMessage.dispatch(message);
  }

  function updatePings(pings:Dynamic):Void
  {
    if (room == null) return;
    for (field in Reflect.fields(pings))
    {
      final player:Null<OnlinePlayer> = findPlayer(Std.parseInt(field) ?? -1);
      if (player != null) player.ping = Std.int(Reflect.field(pings, field));
    }
  }

  function summarize(data:Dynamic):OnlineRoomSummary
  {
    final meta:Dynamic = data.meta ?? {};
    return {
      code: data.id,
      name: data.name,
      players: Std.int(data.players ?? 0),
      maxPlayers: Std.int(data.maxPlayers ?? 0),
      state: meta.state ?? (data.started == true ? 'playing' : 'lobby'),
      locked: data.locked == true,
      song: meta.mode == 'chess' ? 'Chess' : meta.song,
      host: data.host,
      mode: meta.mode
    };
  }

  function handle(message:Dynamic):Void
  {
    final type:String = Std.string(message.t);
    switch (type)
    {
      case 'rooms' if (!browser.active):
        final list:Array<Dynamic> = message.rooms ?? [];
        rooms = [for (entry in list) summarize(entry)];
        dispatch({type: 'rooms', rooms: rooms});
      case 'ms_room':
        final next:Null<OnlineRoom> = message.room;
        if (room != null && next != null && room.code != next.code) clearChat();
        room = next;
        dispatch({type: 'room', room: room});
      case 'joined' | 'matched':
        clearChat();
        final history:Array<Dynamic> = message.room.history ?? [];
        for (entry in history)
          pushChat(entry.system == true ? '* ${entry.text}' : '${entry.name}: ${entry.text}');
        dispatch({
          type: 'joined',
          code: message.room.id,
          resumed: message.resumed == true,
          mode: message.room.meta?.mode
        });
      case 'left':
        room = null;
        clearChat();
        dispatch({type: 'left', reason: 'left'});
        listRooms();
      case 'kicked':
        room = null;
        clearChat();
        DeviceSupport.toast('You were removed from the room');
        dispatch({type: 'kicked', room: message.room});
        dispatch({type: 'left', reason: 'kicked'});
        listRooms();
      case 'chat':
        final system:Bool = message.system == true;
        pushChat(system ? '* ${message.text}' : '${message.name}: ${message.text}');
        dispatch({type: 'chat', from: message.name, id: message.from, text: message.text, system: system, time: message.time});
      case 'react':
        dispatch({type: 'react', id: message.from, name: message.name, emote: message.emote});
      case 'pings':
        updatePings(message.pings);
        dispatch({type: 'pings'});
      case 'peer_away' | 'peer_back':
        final player:Null<OnlinePlayer> = findPlayer(Std.int(message.id));
        if (player != null) player.connected = type == 'peer_back';
        dispatch({type: type, id: message.id});
      case 'ms_start':
        dispatch({
          type: 'start',
          matchId: message.matchId,
          song: message.song,
          title: message.title,
          difficulty: message.difficulty,
          variation: message.variation
        });
      case 'ms_go':
        final at:Null<Float> = message.at;
        final delay:Float = at != null ? Math.max(0, at - network.serverTime()) : (message.delay ?? 0);
        dispatch({type: 'go', matchId: message.matchId, delay: delay});
      case 'ms_score':
        final player:Null<OnlinePlayer> = findPlayer(Std.int(message.id));
        if (player != null)
        {
          player.score = message.score;
          player.accuracy = message.accuracy;
          player.misses = message.misses;
          player.finished = message.finished;
        }
        dispatch({
          type: 'score',
          id: message.id,
          score: message.score,
          accuracy: message.accuracy,
          misses: message.misses,
          combo: message.combo,
          finished: message.finished
        });
      case 'ms_stats':
        applyAccount(message.account);
        dispatch({type: 'account'});
      case 'ms_results':
        lastResults = cast(message.ranking ?? []);
        pushChat('* Results:');
        for (entry in lastResults)
        {
          pushChat('*  ${entry.place}. ${entry.name}  ${Std.int(entry.score)}  ${entry.accuracy}%  ${entry.misses} misses');
        }
        dispatch({type: 'results', matchId: message.matchId, song: message.song, ranking: lastResults});
      default:
    }
  }
}
#end
