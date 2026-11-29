package funkin.ui.online;

#if sys
import flixel.FlxG;
import flixel.util.FlxSignal.FlxTypedSignal;
import haxe.Json;
import sys.net.Host;
import sys.net.Socket;
import sys.thread.Deque;
import sys.thread.Mutex;
import sys.thread.Thread;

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
  ?song:String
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

private typedef ConnectToken =
{
  cancelled:Bool,
  queue:Deque<Dynamic>
}

class OnlineClient
{
  public static final PROTOCOL:Int = 1;

  public static final DEFAULT_PORT:Int = 7777;

  static final MAX_CHAT_LINES:Int = 120;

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

  public final onMessage:FlxTypedSignal<Dynamic->Void> = new FlxTypedSignal<Dynamic->Void>();

  public var status(default, null):OnlineStatus = Disconnected;

  public var id(default, null):Int = -1;

  public var name(default, null):String = '';

  public var motd(default, null):String = '';

  public var address(default, null):String = '';

  public var room(default, null):Null<OnlineRoom> = null;

  public var rooms(default, null):Array<OnlineRoomSummary> = [];

  public var lastResults(default, null):Array<OnlineRanking> = [];

  public var latency(default, null):Int = -1;

  public final chatHistory:Array<String> = [];

  public var lastChat(default, null):String = '';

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

  var socket:Null<Socket> = null;

  var token:Null<ConnectToken> = null;

  final writeLock:Mutex = new Mutex();

  var pingTimer:Float = 0;

  function new()
  {
    FlxG.signals.preUpdate.add(poll);
  }

  public function connect(host:String, port:Int, playerName:String):Void
  {
    disconnect();
    status = Connecting;
    name = playerName;
    address = '$host:$port';
    final current:ConnectToken = {cancelled: false, queue: new Deque<Dynamic>()};
    token = current;
    Thread.create(() -> readLoop(current, host, port));
  }

  static function readLoop(current:ConnectToken, host:String, port:Int):Void
  {
    final client:Socket = new Socket();
    try
    {
      client.connect(new Host(host), port);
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

  public function disconnect(?reason:String):Void
  {
    if (token != null) token.cancelled = true;
    token = null;
    if (socket != null) closeQuietly(socket);
    socket = null;
    final wasActive:Bool = status != Disconnected;
    status = Disconnected;
    room = null;
    rooms = [];
    id = -1;
    clearChat();
    latency = -1;
    OnlineMatch.reset();
    if (wasActive) onMessage.dispatch({type: 'disconnected', message: reason ?? 'Disconnected.'});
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
    if (failed != null) disconnect('Connection lost: $failed');
  }

  public function listRooms():Void
  {
    send({type: 'list_rooms'});
  }

  public function createRoom(roomName:String):Void
  {
    send({type: 'create_room', name: roomName});
  }

  public function joinRoom(code:String):Void
  {
    send({type: 'join_room', code: code});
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

  public function findPlayer(playerId:Int):Null<OnlinePlayer>
  {
    if (room == null) return null;
    for (player in room.players)
    {
      if (player.id == playerId) return player;
    }
    return null;
  }

  function poll():Void
  {
    if (status == Connected)
    {
      pingTimer += FlxG.elapsed;
      if (pingTimer >= 5)
      {
        pingTimer = 0;
        send({type: 'ping', t: haxe.Timer.stamp() * 1000});
      }
    }
    if (token == null) return;
    final current:ConnectToken = token;
    var message:Dynamic = current.queue.pop(false);
    while (message != null)
    {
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
        send({type: 'hello', name: name, protocol: PROTOCOL});
        onMessage.dispatch({type: 'connected'});
        return;
      case '_failed':
        token = null;
        status = Disconnected;
        onMessage.dispatch({type: 'disconnected', message: 'Could not connect: ${message.message}'});
        return;
      case '_closed':
        disconnect(message.message);
        return;
      case 'welcome':
        id = Std.int(message.id);
        name = message.name;
        motd = message.motd ?? '';
      case 'rooms':
        rooms = cast(message.rooms ?? []);
      case 'room':
        final next:Null<OnlineRoom> = message.room;
        if (room != null && (next == null || room.code != next.code)) clearChat();
        room = next;
      case 'left':
        room = null;
        clearChat();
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
