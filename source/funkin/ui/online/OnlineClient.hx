package funkin.ui.online;

#if sys
import flixel.FlxG;
import flixel.util.FlxSave;
import flixel.util.FlxSignal.FlxTypedSignal;
import funkin.util.mobile.DeviceSupport;
import haxe.Json;
import sys.net.Host;
import sys.net.Socket;
import sys.thread.Deque;
import sys.thread.Mutex;
import sys.thread.Thread;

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
  finished:Bool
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
  players:Array<OnlinePlayer>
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
  ?host:String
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

private typedef ConnectToken =
{
  cancelled:Bool,
  queue:Deque<Dynamic>
}

class OnlineClient
{
  public static final PROTOCOL:Int = 2;

  public static final DEFAULT_PORT:Int = 7777;

  public static final DISCOVERY_PORT:Int = 7778;

  static final MAX_CHAT_LINES:Int = 120;

  static final RECONNECT_DELAYS:Array<Float> = [1, 2, 4, 8, 15, 30];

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
  }

  public final onMessage:FlxTypedSignal<Dynamic->Void> = new FlxTypedSignal<Dynamic->Void>();

  public var status(default, null):OnlineStatus = Disconnected;

  public var id(default, null):Int = -1;

  public var name(default, null):String = '';

  public var motd(default, null):String = '';

  public var serverName(default, null):String = '';

  public var address(default, null):String = '';

  public var room(default, null):Null<OnlineRoom> = null;

  public var rooms(default, null):Array<OnlineRoomSummary> = [];

  public var playersOnline(default, null):Int = 0;

  public var lastResults(default, null):Array<OnlineRanking> = [];

  public var latency(default, null):Int = -1;

  public var maxPlayersLimit(default, null):Int = 8;

  public final chatHistory:Array<String> = [];

  public var lastChat(default, null):String = '';

  public var reconnecting(default, null):Bool = false;

  public var reconnectIn(default, null):Float = 0;

  public var discovered(default, null):Array<OnlineServerEntry> = [];

  public var discovering(default, null):Bool = false;

  public var connected(get, never):Bool;

  function get_connected():Bool
  {
    return status == Connected;
  }

  public var isHost(get, never):Bool;

  function get_isHost():Bool
  {
    return room != null && room.hostId == id;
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

  var socket:Null<Socket> = null;

  var token:Null<ConnectToken> = null;

  var sessionToken:String = '';

  final writeLock:Mutex = new Mutex();

  var pingTimer:Float = 0;

  var silence:Float = 0;

  var userClosed:Bool = false;

  var reconnectAttempt:Int = 0;

  var discoveryQueue:Null<Deque<Dynamic>> = null;

  var lastHost:String = '';

  var lastPort:Int = DEFAULT_PORT;

  final save:FlxSave = new FlxSave();

  function new()
  {
    save.bind('online', 'MultiSlice');
    sessionToken = setting('token', '');
    FlxG.signals.preUpdate.add(poll);
    DeviceSupport.onNetworkChange.add(online ->
    {
      if (online)
      {
        if (status == Disconnected && !userClosed && (reconnecting || autoConnect) && targetHost().length > 0) reconnectNow();
      }
      else if (status != Disconnected)
      {
        dropConnection('No internet connection.', true);
      }
    });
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
    cancelReconnect();
    if (host != lastHost || port != lastPort) sessionToken = '';
    lastHost = host;
    lastPort = port;
    open(host, port, playerName);
  }

  function tryAutoConnect():Void
  {
    if (status != Disconnected || !DeviceSupport.online) return;
    userClosed = false;
    lastHost = savedHost;
    lastPort = savedPort;
    open(lastHost, lastPort, targetName());
  }

  function open(host:String, port:Int, playerName:String):Void
  {
    closeSocket();
    status = Connecting;
    name = playerName;
    address = '$host:$port';
    final current:ConnectToken = {cancelled: false, queue: new Deque<Dynamic>()};
    token = current;
    Thread.create(() -> readLoop(current, host, port));
    onMessage.dispatch({type: 'connecting'});
  }

  static function readLoop(current:ConnectToken, host:String, port:Int):Void
  {
    final client:Socket = new Socket();
    try
    {
      client.setTimeout(8);
      client.connect(new Host(host), port);
      client.setTimeout(100000);
      client.setFastSend(true);
    }
    catch (e:Dynamic)
    {
      current.queue.add({type: '_failed', message: Std.string(e)});
      return;
    }
    if (current.cancelled)
    {
      closeQuietly(client);
      return;
    }
    current.queue.add({type: '_connected', socket: client});
    while (!current.cancelled)
    {
      var line:String;
      try
      {
        line = client.input.readLine();
      }
      catch (e:Dynamic)
      {
        current.queue.add({type: '_closed', message: 'Connection lost.'});
        return;
      }
      if (line.length == 0) continue;
      try
      {
        current.queue.add(Json.parse(line));
      }
      catch (e:Dynamic) {}
    }
  }

  static function closeQuietly(target:Socket):Void
  {
    try
    {
      target.close();
    }
    catch (e:Dynamic) {}
  }

  function closeSocket():Void
  {
    if (token != null) token.cancelled = true;
    token = null;
    if (socket != null) closeQuietly(socket);
    socket = null;
  }

  public function disconnect(?reason:String):Void
  {
    if (status == Connected) send({type: 'bye'});
    userClosed = true;
    sessionToken = '';
    store('token', '');
    cancelReconnect();
    dropConnection(reason ?? 'Disconnected.', false);
  }

  function dropConnection(reason:String, allowReconnect:Bool):Void
  {
    closeSocket();
    final wasActive:Bool = status != Disconnected;
    status = Disconnected;
    latency = -1;
    if (!allowReconnect)
    {
      room = null;
      rooms = [];
      id = -1;
      clearChat();
      OnlineMatch.reset();
    }
    if (wasActive) onMessage.dispatch({type: 'disconnected', message: reason});
    if (allowReconnect && !userClosed && targetHost().length > 0) scheduleReconnect();
  }

  function scheduleReconnect():Void
  {
    reconnecting = true;
    reconnectIn = RECONNECT_DELAYS[Std.int(Math.min(reconnectAttempt, RECONNECT_DELAYS.length - 1))];
    reconnectAttempt++;
    onMessage.dispatch({type: 'reconnecting', delay: reconnectIn});
  }

  function reconnectNow():Void
  {
    reconnectIn = 0;
    reconnecting = true;
  }

  public function cancelReconnect():Void
  {
    reconnecting = false;
    reconnectIn = 0;
    reconnectAttempt = 0;
  }

  public function send(message:Dynamic):Void
  {
    if (socket == null || status != Connected) return;
    var failed:Null<String> = null;
    writeLock.acquire();
    try
    {
      socket.output.writeString(Json.stringify(message) + '\n');
      socket.output.flush();
    }
    catch (e:Dynamic)
    {
      failed = Std.string(e);
    }
    writeLock.release();
    if (failed != null) dropConnection('Connection lost.', true);
  }

  public function listRooms():Void
  {
    send({type: 'list_rooms'});
  }

  public function createRoom(roomName:String, ?password:String, isPrivate:Bool = false, maxPlayers:Int = 4, autoStart:Bool = false):Void
  {
    final message:Dynamic = {
      type: 'create_room',
      name: roomName,
      password: password ?? '',
      maxPlayers: maxPlayers,
      autoStart: autoStart
    };
    Reflect.setField(message, 'private', isPrivate);
    send(message);
  }

  public function joinRoom(code:String, ?password:String):Void
  {
    send({type: 'join_room', code: code, password: password ?? ''});
  }

  public function quickJoin():Void
  {
    send({type: 'quick_join'});
  }

  public function leaveRoom():Void
  {
    send({type: 'leave_room'});
  }

  public function chat(text:String):Void
  {
    send({type: 'chat', text: text});
  }

  public function setReady(ready:Bool):Void
  {
    send({type: 'ready', ready: ready});
  }

  public function kick(playerId:Int):Void
  {
    send({type: 'kick', id: playerId});
  }

  public function transferHost(playerId:Int):Void
  {
    send({type: 'transfer_host', id: playerId});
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

  public function findPlayer(playerId:Int):Null<OnlinePlayer>
  {
    if (room == null) return null;
    for (player in room.players)
    {
      if (player.id == playerId) return player;
    }
    return null;
  }

  public function discover():Void
  {
    if (discovering) return;
    discovering = true;
    discovered = [];
    final queue:Deque<Dynamic> = new Deque<Dynamic>();
    discoveryQueue = queue;
    Thread.create(() -> discoveryLoop(queue));
  }

  static function discoveryLoop(queue:Deque<Dynamic>):Void
  {
    try
    {
      final udp:sys.net.UdpSocket = new sys.net.UdpSocket();
      udp.setBroadcast(true);
      udp.setBlocking(false);
      final request:haxe.io.Bytes = haxe.io.Bytes.ofString('MULTISLICE_DISCOVER');
      for (target in ['255.255.255.255', '127.0.0.1'])
      {
        try
        {
          final address:sys.net.Address = new sys.net.Address();
          address.host = new Host(target).ip;
          address.port = DISCOVERY_PORT;
          udp.sendTo(request, 0, request.length, address);
        }
        catch (e:Dynamic) {}
      }
      final buffer:haxe.io.Bytes = haxe.io.Bytes.alloc(2048);
      final sender:sys.net.Address = new sys.net.Address();
      final until:Float = haxe.Timer.stamp() + 1.5;
      while (haxe.Timer.stamp() < until)
      {
        var read:Int = 0;
        try
        {
          read = udp.readFrom(buffer, 0, buffer.length, sender);
        }
        catch (e:Dynamic)
        {
          Sys.sleep(0.05);
          continue;
        }
        if (read <= 0) continue;
        try
        {
          final data:Dynamic = Json.parse(buffer.getString(0, read));
          if (data.type == 'multislice') queue.add({data: data, host: sender.getHost().toString()});
        }
        catch (e:Dynamic) {}
      }
      udp.close();
    }
    catch (e:Dynamic) {}
    queue.add({done: true});
  }

  function pollDiscovery():Void
  {
    if (discoveryQueue == null) return;
    var item:Dynamic = discoveryQueue.pop(false);
    while (item != null)
    {
      if (item.done == true)
      {
        discoveryQueue = null;
        discovering = false;
        onMessage.dispatch({type: 'discovered'});
        return;
      }
      final data:Dynamic = item.data;
      final host:String = Std.string(item.host);
      final port:Int = Std.int(data.port);
      if (!discovered.exists(entry -> entry.host == host && entry.port == port))
      {
        discovered.push({
          name: Std.string(data.name),
          host: host,
          port: port,
          players: Std.int(data.players),
          rooms: Std.int(data.rooms),
          motd: Std.string(data.motd ?? '')
        });
      }
      item = discoveryQueue.pop(false);
    }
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
    final elapsed:Float = FlxG.elapsed;
    pollDiscovery();
    if (reconnecting && status == Disconnected)
    {
      reconnectIn -= elapsed;
      if (reconnectIn <= 0 && DeviceSupport.online)
      {
        reconnecting = false;
        open(targetHost(), targetPort(), targetName());
      }
    }
    if (status == Connected)
    {
      pingTimer += elapsed;
      silence += elapsed;
      if (pingTimer >= 5)
      {
        pingTimer = 0;
        send({type: 'ping', t: haxe.Timer.stamp() * 1000});
      }
      if (silence > 20) dropConnection('The server stopped answering.', true);
    }
    if (token == null) return;
    final current:ConnectToken = token;
    var message:Dynamic = current.queue.pop(false);
    while (message != null)
    {
      silence = 0;
      handle(message);
      if (token != current) return;
      message = current.queue.pop(false);
    }
  }

  function handle(message:Dynamic):Void
  {
    final type:String = Std.string(message.type);
    switch (type)
    {
      case '_connected':
        socket = message.socket;
        status = Connected;
        pingTimer = 0;
        silence = 0;
        send({type: 'hello', name: name, protocol: PROTOCOL, token: sessionToken});
        onMessage.dispatch({type: 'connected'});
        return;
      case '_failed':
        token = null;
        status = Disconnected;
        onMessage.dispatch({type: 'disconnected', message: 'Could not connect: ${message.message}'});
        if (!userClosed) scheduleReconnect();
        return;
      case '_closed':
        dropConnection(Std.string(message.message), true);
        return;
      case 'welcome':
        id = Std.int(message.id);
        name = message.name;
        motd = message.motd ?? '';
        serverName = message.server ?? '';
        maxPlayersLimit = message.maxPlayersLimit ?? 8;
        sessionToken = message.token ?? '';
        store('token', sessionToken);
        cancelReconnect();
        if (message.resumed != true)
        {
          room = null;
          clearChat();
        }
        DeviceSupport.toast(message.resumed == true ? 'Reconnected to $serverName' : 'Connected to $serverName');
      case 'rooms':
        rooms = cast(message.rooms ?? []);
        playersOnline = message.online ?? playersOnline;
      case 'room':
        final next:Null<OnlineRoom> = message.room;
        if (room != null && (next == null || room.code != next.code)) clearChat();
        room = next;
      case 'left':
        room = null;
        clearChat();
      case 'kicked':
        DeviceSupport.toast('You were removed from the room');
      case 'chat':
        pushChat(message.system == true ? '* ${message.text}' : '${message.from}: ${message.text}');
      case 'score':
        final player:Null<OnlinePlayer> = findPlayer(Std.int(message.id));
        if (player != null)
        {
          player.score = message.score;
          player.accuracy = message.accuracy;
          player.misses = message.misses;
          player.finished = message.finished;
        }
      case 'results':
        lastResults = cast(message.ranking ?? []);
        pushChat('* Results:');
        for (entry in lastResults)
        {
          pushChat('*  ${entry.place}. ${entry.name}  ${Std.int(entry.score)}  ${entry.accuracy}%  ${entry.misses} misses');
        }
      case 'error':
        if (message.code == 'protocol')
        {
          userClosed = true;
          cancelReconnect();
        }
      case 'ping':
        send({type: 'pong', t: message.t});
      case 'pong':
        latency = Std.int(haxe.Timer.stamp() * 1000 - message.t);
      default:
    }
    OnlineMatch.handle(type, message);
    onMessage.dispatch(message);
  }
}
#end
