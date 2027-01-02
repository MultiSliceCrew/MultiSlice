package funkin.chess;

#if sys
import funkin.chess.ChessGame.ChessRecord;
import funkin.chess.ChessGame.ChessResult;
import network.Client;
import network.Room;
import network.RoomBrowser;
import network.Types.NetworkError;
import network.Types.PlayerInfo;
import network.Types.RoomSummary;

typedef ChessRoomInfo =
{
  var id:String;
  var name:String;
  var host:String;
  var players:Int;
  var locked:Bool;
  var minutes:Float;
}

class ChessOnline
{
  public static final MODE:String = 'chess';

  static final EVENT:String = 'chess';

  static final CLAIM_DELAY:Float = 4;

  public final network:Client;

  public var game(default, null):Null<ChessGame> = null;

  public var number(default, null):Int = 0;

  public final seats:Array<Int> = [-1, -1];

  public final names:Array<String> = ['', ''];

  public var minutes:Float = 10;

  public var hostColor:Int = -1;

  public var drawFrom(default, null):Int = -1;

  public final rematchFrom:Array<Int> = [];

  public var opponentAway(default, null):Bool = false;

  public var onStart:Null<Void->Void> = null;

  public var onMoves:Null<Array<ChessMove>->Void> = null;

  public var onEnd:Null<Void->Void> = null;

  public var onNotice:Null<String->Void> = null;

  public var onRoom:Null<Void->Void> = null;

  public var side(get, never):Int;

  function get_side():Int
  {
    return seats[0] == network.id ? ChessBoard.WHITE : (seats[1] == network.id ? ChessBoard.BLACK : -1);
  }

  public var myTurn(get, never):Bool;

  function get_myTurn():Bool
  {
    final current:Null<ChessGame> = game;
    return current != null && !current.over && side >= 0 && current.board.turn == side;
  }

  public var room(get, never):Null<Room>;

  inline function get_room():Null<Room>
  {
    return network.room;
  }

  public var inRoom(get, never):Bool;

  function get_inRoom():Bool
  {
    final current:Null<Room> = network.room;
    return current != null && isChess(current.meta);
  }

  var overtime:Float = 0;

  var active:Bool = false;

  var vacated:Bool = false;

  var seeking:Bool = false;

  var quickName:Null<String> = null;

  final browser:RoomBrowser;

  public function new(network:Client)
  {
    this.network = network;
    browser = new RoomBrowser(network);
  }

  public static function isChess(meta:Dynamic):Bool
  {
    return meta != null && Reflect.field(meta, 'mode') == MODE;
  }

  public function attach():Void
  {
    if (active) return;
    active = true;
    network.on(EVENT, receive);
    network.onJoin = joined;
    network.onPeerJoin = peerJoined;
    network.onPeerLeave = peerLeft;
    network.onPeerAway = peer -> peerAway(peer, true);
    network.onPeerBack = peer -> peerAway(peer, false);
    network.onHostChanged = _ -> {
      startIfReady();
      roomChanged();
    };
    network.onRoomChanged = _ -> roomChanged();
    if (inRoom) joined(cast network.room);
  }

  public function detach():Void
  {
    if (!active) return;
    active = false;
    network.off(EVENT, receive);
    network.onJoin = null;
    network.onPeerJoin = null;
    network.onPeerLeave = null;
    network.onPeerAway = null;
    network.onPeerBack = null;
    network.onHostChanged = null;
    network.onRoomChanged = null;
  }

  function meta():Dynamic
  {
    return {mode: MODE, minutes: minutes};
  }

  public function create(name:String, isPrivate:Bool, ?password:String, ?done:Null<String>->Void):Void
  {
    network.createRoom({
      name: name,
      maxPlayers: 2,
      meta: meta(),
      isPrivate: isPrivate,
      password: password != null && password.length > 0 ? password : null
    }, (_, error) -> finish(error, done));
  }

  public function join(id:String, ?password:String, spectate:Bool = false, ?done:Null<String>->Void):Void
  {
    quickName = null;
    network.joinRoom(StringTools.trim(id).toUpperCase(), password != null && password.length > 0 ? password : null, (_, error) -> finish(error, done), spectate);
  }

  public function quick(name:String, ?done:Null<String>->Void):Void
  {
    network.listRooms(rooms ->
    {
      final open:Array<RoomSummary> = [for (entry in rooms ?? []) if (isChess(entry.meta) && RoomBrowser.isOpen(entry) && entry.players == 1) entry];
      seeking = true;
      browser.joinBest(found ->
      {
        seeking = false;
        quickName = name;
        if (found == null)
        {
          create(name, false, null, done);
          return;
        }
        joined(found);
        finish(null, done);
      }, open);
    });
  }

  public function list(done:Array<ChessRoomInfo>->Void):Void
  {
    network.listRooms(rooms -> {
      final found:Array<ChessRoomInfo> = [];
      final summaries:Array<RoomSummary> = rooms ?? [];
      for (entry in summaries)
      {
        if (!isChess(entry.meta)) continue;
        found.push({
          id: entry.id,
          name: entry.name,
          host: entry.host ?? '',
          players: entry.players,
          locked: entry.locked == true,
          minutes: Std.parseFloat(Std.string(Reflect.field(entry.meta, 'minutes') ?? 0))
        });
      }
      done(found);
    });
  }

  public function leave():Void
  {
    quickName = null;
    network.leaveRoom();
    clear();
  }

  public function clear():Void
  {
    game = null;
    number = 0;
    seats[0] = seats[1] = -1;
    names[0] = names[1] = '';
    drawFrom = -1;
    rematchFrom.resize(0);
    opponentAway = false;
    vacated = false;
  }

  function finish(error:Null<NetworkError>, done:Null<Null<String>->Void>):Void
  {
    if (error == null && network.room != null && !inRoom)
    {
      network.leaveRoom();
      if (done != null) done('That room is not a chess room.');
      return;
    }
    if (done != null) done(error == null ? null : error.message);
  }

  function roomChanged():Void
  {
    if (seeking) return;
    if (onRoom != null) onRoom();
  }

  function notice(text:String):Void
  {
    if (onNotice != null) onNotice(text);
  }

  function joined(room:Room):Void
  {
    if (seeking || !isChess(room.meta)) return;
    if (game != null && !game.over) sendSync();
    if (!network.isHost || game != null) network.send(EVENT, {k: 'ask'});
    startIfReady();
    roomChanged();
  }

  function peerJoined(peer:PlayerInfo):Void
  {
    if (!inRoom) return;
    notice(peer.spectator ? '${peer.name} is watching' : '${peer.name} joined');
    startIfReady();
    if (side >= 0 && game != null) sendSync(peer.id);
    roomChanged();
  }

  function peerLeft(peer:PlayerInfo, reason:String):Void
  {
    if (!inRoom) return;
    final seat:Int = seats.indexOf(peer.id);
    rematchFrom.remove(peer.id);
    notice(reason == 'timeout' ? '${peer.name} lost the connection' : '${peer.name} left');
    if (seat >= 0)
    {
      opponentAway = false;
      vacated = true;
      if (game != null && !game.over)
      {
        game.end(LEFT, (seat ^ 1) << 3);
        ended();
      }
    }
    startIfReady();
    roomChanged();
  }

  function peerAway(peer:PlayerInfo, away:Bool):Void
  {
    final again:Null<String> = quickName;
    if (away && again != null && inRoom && game == null && players().length == 2)
    {
      notice('${peer.name} is not there, looking for another player');
      network.leaveRoom();
      quick(again);
      return;
    }
    if (!inRoom || seats.indexOf(peer.id) < 0) return;
    opponentAway = away;
    notice(away ? '${peer.name} lost the connection, waiting...' : '${peer.name} is back');
    if (!away && side >= 0) sendSync(peer.id);
    roomChanged();
  }

  public function players():Array<PlayerInfo>
  {
    final current:Null<Room> = network.room;
    if (current == null) return [];
    final list:Array<PlayerInfo> = [for (player in current.players) if (!player.spectator) player];
    list.sort((a, b) -> a.id - b.id);
    return list;
  }

  function leads():Bool
  {
    final current:Null<Room> = network.room;
    if (current == null) return false;
    final host:Null<PlayerInfo> = current.players.get(current.host);
    if (host != null && !host.spectator) return host.id == network.id;
    final list:Array<PlayerInfo> = players();
    return list.length > 0 && list[0].id == network.id;
  }

  function startIfReady():Void
  {
    if (!inRoom || !leads()) return;
    final list:Array<PlayerInfo> = players();
    if (list.length < 2) return;
    if (game != null)
    {
      final same:Bool = !vacated && current(seats[0], list) && current(seats[1], list);
      if (same && (!game.over || rematchFrom.indexOf(seats[0]) < 0 || rematchFrom.indexOf(seats[1]) < 0)) return;
      if (same)
      {
        begin(seats[1], seats[0]);
        return;
      }
    }
    final me:Int = network.id;
    var other:Int = list[0].id == me ? list[1].id : list[0].id;
    final white:Bool = hostColor < 0 ? Math.random() < 0.5 : hostColor == ChessBoard.WHITE;
    begin(white ? me : other, white ? other : me);
  }

  static function current(id:Int, list:Array<PlayerInfo>):Bool
  {
    for (player in list) if (player.id == id) return true;
    return false;
  }

  function begin(white:Int, black:Int):Void
  {
    open(number + 1, white, black, [nameOf(white), nameOf(black)], minutes);
    sendSync();
    started();
  }

  function nameOf(id:Int):String
  {
    final current:Null<Room> = network.room;
    final player:Null<PlayerInfo> = current == null ? null : current.players.get(id);
    return player != null ? player.name : (id == network.id ? network.name : '?');
  }

  function open(number:Int, white:Int, black:Int, names:Array<String>, minutes:Float):Void
  {
    this.number = number;
    seats[0] = white;
    seats[1] = black;
    this.names[0] = names[0];
    this.names[1] = names[1];
    this.minutes = minutes;
    game = new ChessGame(minutes * 60);
    drawFrom = -1;
    rematchFrom.resize(0);
    overtime = 0;
    opponentAway = false;
    vacated = false;
  }

  function started():Void
  {
    if (onStart != null) onStart();
  }

  function ended():Void
  {
    drawFrom = -1;
    if (onEnd != null) onEnd();
  }

  function sendSync(?to:Int):Void
  {
    final current:Null<ChessGame> = game;
    if (current == null) return;
    network.send(EVENT, {
      k: 'sync',
      n: number,
      w: seats[0],
      b: seats[1],
      names: names,
      m: minutes,
      u: current.uciList().join(' '),
      c: [Math.round(current.clocks[0] * 10) / 10, Math.round(current.clocks[1] * 10) / 10],
      r: (current.result : String),
      v: current.winner
    }, to == null ? null : [to]);
  }

  function tell(kind:String, ?extra:Dynamic):Void
  {
    final message:Dynamic = extra ?? {};
    message.k = kind;
    message.n = number;
    network.send(EVENT, message);
  }

  function receive(from:Int, data:Dynamic):Void
  {
    if (!inRoom || data == null) return;
    final kind:String = Std.string(data.k);
    if (kind == 'ask')
    {
      if (side >= 0) sendSync(from);
      return;
    }
    if (kind == 'sync')
    {
      sync(from, data);
      return;
    }
    final current:Null<ChessGame> = game;
    final seat:Int = seats.indexOf(from);
    if (current == null || seat < 0 || data.n != number) return;
    if (kind == 'again')
    {
      if (rematchFrom.indexOf(from) < 0) rematchFrom.push(from);
      notice('${names[seat]} wants a rematch');
      startIfReady();
      roomChanged();
      return;
    }
    if (current.over) return;
    switch (kind)
    {
      case 'resign':
        current.end(RESIGNED, (seat ^ 1) << 3);
        ended();
      case 'flag':
        final color:Int = data.c == 1 ? ChessBoard.BLACK : ChessBoard.WHITE;
        if (color >> 3 != seat && current.clocks[color >> 3] > 2)
        {
          sendSync(from);
          return;
        }
        current.clocks[color >> 3] = 0;
        current.flag(color);
        ended();
      case 'draw':
        if (drawFrom >= 0 && drawFrom != from)
        {
          current.end(AGREED, -1);
          ended();
          return;
        }
        drawFrom = from;
        notice('${names[seat]} offers a draw');
        roomChanged();
      case 'nodraw':
        if (drawFrom < 0) return;
        drawFrom = -1;
        notice('${names[seat]} declined the draw');
        roomChanged();
      default:
    }
  }

  function trusted(from:Int):Bool
  {
    final current:Null<Room> = network.room;
    return current != null && (from == current.host || seats.indexOf(from) >= 0 || seats[0] < 0);
  }

  function sync(from:Int, data:Dynamic):Void
  {
    final n:Int = Std.int(data.n);
    final white:Int = Std.int(data.w);
    final black:Int = Std.int(data.b);
    if (n < number)
    {
      if (side >= 0 && seats.indexOf(from) >= 0) sendSync(from);
      return;
    }
    if (from != white && from != black && !trusted(from)) return;
    var fresh:Bool = false;
    if (n > number || game == null)
    {
      if (!trusted(from)) return;
      fresh = true;
    }
    else if (white != seats[0] || black != seats[1])
    {
      final current:Null<Room> = network.room;
      if (current == null || from != current.host || side >= 0 && game != null && game.records.length > 0) return;
      fresh = true;
    }
    final text:String = Std.string(data.u ?? '');
    final moves:Array<String> = text.length == 0 ? [] : text.split(' ');
    if (fresh)
    {
      rebuild(n, white, black, data, moves);
      started();
      if (game != null && game.over) ended();
      return;
    }
    final current:ChessGame = cast game;
    final mine:Array<String> = current.uciList();
    var same:Int = 0;
    while (same < mine.length && same < moves.length && mine[same] == moves[same]) same++;
    if (same < mine.length)
    {
      if (same == moves.length)
      {
        if (side >= 0) sendSync(from);
        return;
      }
      final room:Null<Room> = network.room;
      if (room == null || from != room.host)
      {
        if (side >= 0) sendSync(from);
        return;
      }
      rebuild(n, white, black, data, moves);
      started();
      return;
    }
    if (moves.length == mine.length)
    {
      adoptResult(from, data);
      return;
    }
    if (current.over)
    {
      if (current.result != TIMEOUT) return;
      rebuild(n, white, black, data, moves);
      started();
      return;
    }
    final played:Array<ChessMove> = [];
    for (i in mine.length...moves.length)
    {
      if (side >= 0 && i % 2 == side >> 3)
      {
        sendSync(from);
        break;
      }
      final record:Null<ChessRecord> = current.playUci(moves[i]);
      if (record == null) break;
      played.push(record.move);
    }
    if (played.length == 0) return;
    if (drawFrom >= 0 && drawFrom != from) drawFrom = -1;
    overtime = 0;
    readClocks(data, side);
    if (onMoves != null) onMoves(played);
    if (current.over) ended();
    else
      adoptResult(from, data);
  }

  function readClocks(data:Dynamic, except:Int):Void
  {
    final current:Null<ChessGame> = game;
    final clocks:Array<Dynamic> = data.c;
    if (current == null || clocks == null || !current.hasClock) return;
    for (i in 0...2)
    {
      if (except >= 0 && except >> 3 == i) continue;
      final value:Float = Std.parseFloat(Std.string(clocks[i]));
      if (!Math.isNaN(value)) current.clocks[i] = Math.max(0, Math.min(current.clockSeconds, value));
    }
  }

  function adoptResult(from:Int, data:Dynamic):Void
  {
    final current:Null<ChessGame> = game;
    final result:String = Std.string(data.r);
    if (current == null || current.over || result == (ChessResult.PLAYING : String) || result == 'null') return;
    final winner:Int = Std.int(data.v);
    final seat:Int = seats.indexOf(from);
    if (side >= 0 && seat >= 0 && winner == seat << 3 && result != (ChessResult.TIMEOUT : String)) return;
    if (side >= 0 && result == (ChessResult.TIMEOUT : String) && winner >= 0 && current.clocks[(winner ^ 8) >> 3] > 2) return;
    current.end(result, winner);
    ended();
  }

  function rebuild(n:Int, white:Int, black:Int, data:Dynamic, moves:Array<String>):Void
  {
    final list:Array<Dynamic> = data.names ?? [];
    final time:Float = Std.parseFloat(Std.string(data.m ?? 0));
    open(n, white, black, [Std.string(list[0] ?? '?'), Std.string(list[1] ?? '?')], Math.isNaN(time) ? 0 : Math.max(0, Math.min(180, time)));
    final current:Null<ChessGame> = game;
    if (current == null) return;
    for (uci in moves) if (current.playUci(uci) == null) break;
    readClocks(data, -1);
    final result:String = Std.string(data.r);
    if (!current.over && result != (ChessResult.PLAYING : String) && result != 'null') current.end(result, Std.int(data.v));
  }

  public function play(move:ChessMove):Bool
  {
    final current:Null<ChessGame> = game;
    if (current == null || !myTurn || current.play(move) == null) return false;
    if (drawFrom >= 0 && drawFrom != network.id) drawFrom = -1;
    overtime = 0;
    sendSync();
    if (onMoves != null) onMoves([move]);
    if (current.over) ended();
    return true;
  }

  public function resign():Void
  {
    final current:Null<ChessGame> = game;
    if (current == null || current.over || side < 0) return;
    tell('resign');
    current.end(RESIGNED, side ^ 8);
    ended();
  }

  public function offerDraw():Void
  {
    final current:Null<ChessGame> = game;
    if (current == null || current.over || side < 0 || drawFrom == network.id) return;
    tell('draw');
    if (drawFrom >= 0)
    {
      current.end(AGREED, -1);
      ended();
      return;
    }
    drawFrom = network.id;
    roomChanged();
  }

  public function declineDraw():Void
  {
    if (drawFrom < 0 || drawFrom == network.id || side < 0) return;
    drawFrom = -1;
    tell('nodraw');
    roomChanged();
  }

  public function rematch():Void
  {
    if (game == null || !game.over || side < 0 || rematchFrom.indexOf(network.id) >= 0) return;
    rematchFrom.push(network.id);
    tell('again');
    startIfReady();
    roomChanged();
  }

  public function update(elapsed:Float):Void
  {
    final current:Null<ChessGame> = game;
    if (current == null || current.over || !current.tick(elapsed)) return;
    final turn:Int = current.board.turn;
    if (turn == side)
    {
      tell('flag', {c: turn >> 3});
      current.flag(turn);
      ended();
      return;
    }
    if (side < 0) return;
    overtime += elapsed;
    if (overtime < CLAIM_DELAY) return;
    tell('flag', {c: turn >> 3});
    current.flag(turn);
    ended();
  }
}
#end
