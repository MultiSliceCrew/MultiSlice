package funkin.ui.online;

#if sys
import flixel.FlxSprite;
import flixel.effects.FlxFlicker;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxMath;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.system.FlxAssets.FlxGraphicAsset;
import funkin.assets.Assets.AssetType;
import funkin.assets.Paths;
import funkin.assets.Paths.AssetPath;
import funkin.audio.FunkinSound;
import funkin.data.song.SongRegistry;
import funkin.play.components.HealthIcon;
import funkin.play.song.Song;
import funkin.ui.AtlasText;
import funkin.ui.MusicBeatState;
import funkin.ui.online.OnlineClient.OnlinePlayer;
import funkin.ui.online.OnlineClient.OnlineRoomSummary;
import funkin.ui.transition.Transition;
import funkin.util.TouchUtil;

using StringTools;

enum OnlinePage
{
  Server;
  Lobby;
  Create;
  Room;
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
  ?hint:String
}

class OnlineState extends MusicBeatState
{
  static final ICON_PATH:String = 'multi/images/online/';

  static final FONT:String = 'ui/fonts/VCR OSD Mono';

  static final LIST_X:Float = 80;

  static final ROW_SPACING:Float = 105;

  static final PANEL_X:Float = 790;

  static final PANEL_WIDTH:Int = 450;

  static final EMOTES:Array<String> = ['GG', 'NICE', 'LOL', 'HYPE', 'OOF', 'GL HF', 'WOW', 'AGAIN'];

  static final ICONS:Array<String> = ['bf', 'pico', 'dad', 'mom', 'spooky', 'monster', 'senpai', 'tankman'];

  static final PAGE_COLORS:Map<OnlinePage, FlxColor> = [Server => 0xFF8E63E8, Lobby => 0xFF4F8CF0, Create => 0xFF3FBF8A, Room => 0xFFE8647A];

  static var lastSelected:Map<OnlinePage, Int> = new Map();

  public static function queryAssets(type:AssetType):Array<AssetPath>
  {
    return [];
  }

  var client:OnlineClient;

  var bg:FlxSprite;

  var rows:FlxTypedSpriteGroup<OnlineRow>;

  var entries:Array<OnlineEntry> = [];

  var selected:Int = 0;

  var page:OnlinePage = Server;

  var panel:FlxSpriteGroup;

  var cards:FlxSpriteGroup;

  var popups:FlxSpriteGroup;

  var topText:FlxText;

  var topRight:FlxText;

  var bottomText:FlxText;

  var chatText:FlxText;

  var panelTitle:FlxText;

  var panelInfo:FlxText;

  var logo:FlxSprite;

  var hostField:String = '';

  var portField:Int = OnlineClient.DEFAULT_PORT;

  var nameField:String = '';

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

  var cardSignature:String = '';

  var liveRefresh:Float = 0;

  override public function create():Void
  {
    super.create();
    persistentUpdate = false;

    client = OnlineClient.instance;
    hostField = client.savedHost;
    client.loadServers();
    pickBestServer();
    portField = client.savedPort;
    nameField = client.savedName.length > 0 ? client.savedName : 'Player' + FlxG.random.int(1000, 9999);
    roomName = '$nameField\'s room';
    roomPlayers = Std.int(Math.min(4, client.maxPlayersLimit));
    songIds = [for (id in SongRegistry.instance.listEntryIds()) id];
    songIds.sort((a, b) -> Reflect.compare(a.toLowerCase(), b.toLowerCase()));

    bg = new FlxSprite().loadGraphic(Paths.image('ui/main-menu/menu-desat').toFlxGraphicAsset());
    bg.setGraphicSize(Std.int(FlxG.width * 1.1));
    bg.updateHitbox();
    bg.screenCenter();
    bg.scrollFactor.set();
    bg.color = PAGE_COLORS.get(Server);
    add(bg);

    rows = new FlxTypedSpriteGroup<OnlineRow>();
    add(rows);

    buildPanel();
    buildBars();

    #if FEATURE_TOUCH_CONTROLS
    addBackButton(FlxG.width - 230, FlxG.height - 200, FlxColor.WHITE, goBack, 0.5);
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
    refreshAll(true);
    if (!client.connected && hostField.length > 0) client.probe(hostField, portField);
  }

  function icon(name:String):FlxGraphicAsset
  {
    return Paths.file(ICON_PATH + name, 'png').toFlxGraphicAsset();
  }

  function makeText(x:Float, y:Float, width:Float, size:Int, align:FlxTextAlign = LEFT):FlxText
  {
    final text:FlxText = new FlxText(x, y, width, '', size);
    text.setFormat(Paths.font(FONT), size, FlxColor.WHITE, align, OUTLINE, FlxColor.BLACK);
    text.borderSize = 2;
    text.scrollFactor.set();
    return text;
  }

  function buildPanel():Void
  {
    panel = new FlxSpriteGroup();
    add(panel);

    final back:FlxSprite = new FlxSprite(PANEL_X - 20, 70).makeGraphic(PANEL_WIDTH + 40, FlxG.height - 140, 0x99000000);
    panel.add(back);

    logo = new FlxSprite(PANEL_X + PANEL_WIDTH - 90, 84).loadGraphic(icon('logo'));
    logo.setGraphicSize(80, 80);
    logo.updateHitbox();
    logo.antialiasing = true;
    panel.add(logo);
    FlxTween.angle(logo, -6, 6, 2.4, {type: PINGPONG, ease: FlxEase.sineInOut});

    panelTitle = makeText(PANEL_X, 90, PANEL_WIDTH - 100, 30);
    panel.add(panelTitle);
    panelInfo = makeText(PANEL_X, 160, PANEL_WIDTH, 20);
    panelInfo.color = 0xFFFFE08A;
    panel.add(panelInfo);

    cards = new FlxSpriteGroup();
    add(cards);
    popups = new FlxSpriteGroup();
    add(popups);

    chatText = makeText(PANEL_X, FlxG.height - 190, PANEL_WIDTH, 18);
    chatText.color = 0xFFDDDDFF;
    add(chatText);
  }

  function buildBars():Void
  {
    final top:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, 50, 0x99000000);
    top.scrollFactor.set();
    add(top);
    topText = makeText(16, 12, FlxG.width * 0.6, 24);
    add(topText);
    topRight = makeText(FlxG.width * 0.5, 12, FlxG.width * 0.5 - 16, 24, RIGHT);
    add(topRight);

    final bottom:FlxSprite = new FlxSprite(0, FlxG.height - 46).makeGraphic(FlxG.width, 46, 0x99000000);
    bottom.scrollFactor.set();
    add(bottom);
    bottomText = makeText(16, FlxG.height - 36, FlxG.width - 32, 22, CENTER);
    add(bottomText);
  }

  function currentPage():OnlinePage
  {
    if (!client.connected) return Server;
    if (client.room != null) return Room;
    return creating ? Create : Lobby;
  }

  function buildEntries():Array<OnlineEntry>
  {
    return switch (page)
    {
      case Server: serverEntries();
      case Lobby: lobbyEntries();
      case Create: createEntries();
      case Room: roomEntries();
    }
  }

  function serverEntries():Array<OnlineEntry>
  {
    final list:Array<OnlineEntry> = [];
    final connectLabel:String = switch (client.status)
    {
      case Connecting: 'CANCEL';
      case Connected: 'DISCONNECT';
      case Disconnected: client.reconnecting ? 'STOP' : 'CONNECT';
    };
    final connectValue:String = client.status == Connecting ? 'connecting...' : (client.reconnecting ? 'retry in ${Math.ceil(client.reconnectIn)}s' : '');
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
      label: 'NAME',
      value: nameField,
      accept: () -> askText('Your name', nameField, 24, false, ~/[^\n]/, value -> nameField = value),
      disabled: !idle,
      hint: 'The name other players see'
    });
    list.push({
      id: 'server',
      label: 'SERVER',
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
      label: 'PORT',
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
      label: 'AUTO CONNECT',
      value: onOff(client.autoConnect),
      accept: () -> client.autoConnect = !client.autoConnect,
      change: _ -> client.autoConnect = !client.autoConnect,
      hint: 'Connect by itself when the game is online'
    });
    list.push({
      id: 'check',
      label: 'CHECK SERVER',
      value: probeText(),
      accept: () -> client.probe(hostField, portField),
      hint: 'See if the server is online and its ping'
    });
    final publicServers = client.servers.sorted();
    list.push({
      id: 'public',
      label: 'PUBLIC SERVERS',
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
        label: entry.official ? 'OFFICIAL' : 'PUBLIC',
        value: describeServer(entry),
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
      label: 'FIND LAN',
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
        label: 'LAN',
        value: '${entry.name} ${entry.host}:${entry.port} (${entry.players})',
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
    list.push({id: 'back', label: 'BACK', accept: leave});
    return list;
  }

  function lobbyEntries():Array<OnlineEntry>
  {
    final list:Array<OnlineEntry> = [];
    list.push({
      id: 'quick',
      label: 'QUICK JOIN',
      accept: () -> client.quickJoin(),
      flicker: true,
      hint: 'Join any open room or make a new one'
    });
    list.push({
      id: 'create',
      label: 'CREATE ROOM',
      accept: () ->
      {
        creating = true;
        refreshAll(true);
      },
      hint: 'Make your own room'
    });
    list.push({
      id: 'code',
      label: 'JOIN CODE',
      accept: () -> askText('Room code', '', 8, false, ~/[A-Za-z0-9]/, value -> joinRoom(value.toUpperCase(), false)),
      hint: 'Type the code a friend gave you'
    });
    list.push({
      id: 'refresh',
      label: 'REFRESH',
      value: client.rooms.length == 1 ? '1 room' : '${client.rooms.length} rooms',
      accept: () -> client.listRooms()
    });
    for (summary in client.rooms)
    {
      list.push({
        id: 'room:${summary.code}',
        label: summary.locked ? 'LOCKED' : 'ROOM',
        value: '${summary.name} ${summary.players}/${summary.maxPlayers}',
        accept: () -> joinRoom(summary.code, summary.locked),
        flicker: !summary.locked,
        hint: describeRoom(summary)
      });
    }
    list.push({id: 'disconnect', label: 'DISCONNECT', accept: () -> client.disconnect('You left the server.')});
    list.push({id: 'back', label: 'MAIN MENU', accept: leave});
    return list;
  }

  function createEntries():Array<OnlineEntry>
  {
    final limit:Int = Std.int(Math.max(2, client.maxPlayersLimit));
    return [
      {
        id: 'roomname',
        label: 'NAME',
        value: roomName,
        accept: () -> askText('Room name', roomName, 40, false, null, value -> if (value.length > 0) roomName = value)
      },
      {
        id: 'password',
        label: 'PASSWORD',
        value: roomPassword.length > 0 ? [for (_ in 0...roomPassword.length) '*'].join('') : 'none',
        accept: () -> askText('Room password', roomPassword, 32, true, null, value -> roomPassword = value),
        hint: 'Leave it empty for an open room'
      },
      {
        id: 'players',
        label: 'PLAYERS',
        value: '< $roomPlayers >',
        change: dir -> roomPlayers = Std.int(FlxMath.bound(roomPlayers + dir, 2, limit)),
        hint: 'Left and right to change'
      },
      {
        id: 'private',
        label: 'PRIVATE',
        value: onOff(roomPrivate),
        accept: () -> roomPrivate = !roomPrivate,
        change: _ -> roomPrivate = !roomPrivate,
        hint: 'Hide the room from the list'
      },
      {
        id: 'autostart',
        label: 'AUTO START',
        value: onOff(roomAutoStart),
        accept: () -> roomAutoStart = !roomAutoStart,
        change: _ -> roomAutoStart = !roomAutoStart,
        hint: 'Start when everyone is ready'
      },
      {
        id: 'make',
        label: 'CREATE',
        accept: () -> client.createRoom(roomName, roomPassword, roomPrivate, roomPlayers, roomAutoStart),
        flicker: true
      },
      {
        id: 'back',
        label: 'BACK',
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
        label: 'SONG',
        value: '< ${song != null ? song.songName : 'none'} >',
        change: changeSong,
        disabled: !inLobby,
        hint: 'Left and right to pick a song'
      });
      list.push({
        id: 'difficulty',
        label: 'DIFFICULTY',
        value: '< ${hostDifficulty().toUpperCase()} >',
        change: changeDifficulty,
        disabled: !inLobby
      });
      list.push({
        id: 'start',
        label: 'START',
        accept: () -> client.startMatch(),
        flicker: true,
        disabled: !inLobby || room.song == null || songPushTimer >= 0,
        hint: 'Start the match for everyone'
      });
      list.push({
        id: 'autostart',
        label: 'AUTO START',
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
          label: 'KICK',
          value: '< ${target.name} >',
          change: cycle,
          accept: () -> client.kick(target.id)
        });
        list.push({
          id: 'makehost',
          label: 'MAKE HOST',
          value: '< ${target.name} >',
          change: cycle,
          accept: () -> client.transferHost(target.id)
        });
      }
      list.push({
        id: 'lock',
        label: 'LOCK',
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
        label: 'READY',
        value: onOff(ready),
        accept: () -> client.setReady(!ready),
        change: _ -> client.setReady(!ready),
        disabled: !inLobby,
        hint: 'Tell the host you are ready'
      });
    }
    list.push({
      id: 'chat',
      label: 'CHAT',
      accept: () -> askText('Say something', '', 200, false, null, value -> if (value.length > 0) client.chat(value)),
      hint: 'Send a message to the room'
    });
    list.push({
      id: 'react',
      label: 'REACT',
      value: '< ${EMOTES[emoteIndex]} >',
      change: dir -> emoteIndex = FlxMath.wrap(emoteIndex + dir, 0, EMOTES.length - 1),
      accept: () -> client.react(EMOTES[emoteIndex]),
      hint: 'Left and right to pick, accept to send'
    });
    list.push({id: 'leave', label: 'LEAVE ROOM', accept: () -> client.leaveRoom()});
    return list;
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
    final region:String = entry.region.length > 0 ? ' [${entry.region}]' : '';
    if (entry.checking) return '${entry.name}$region waking up...';
    if (!entry.compatible) return '${entry.name}$region other version';
    if (!entry.online) return '${entry.name}$region offline';
    return '${entry.name}$region ${Std.int(entry.ping)} ms, ${entry.players} online';
  }

  /**
   * Fill the address with the best public server when none was typed yet.
   */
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

  function describeRoom(summary:OnlineRoomSummary):String
  {
    final song:String = summary.song == null ? '' : ' - ${summary.song}';
    return 'Code ${summary.code}, ${summary.state}$song' + (summary.host != null ? ', host ${summary.host}' : '');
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
    final variation:String = song.getFirstValidVariation(difficulty, null, song.variations) ?? Constants.DEFAULT_VARIATION;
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
    final type:String = Std.string(message.type);
    switch (type)
    {
      case 'connected':
        setNotice('Connected to ${client.address}.');
        FunkinSound.playOnce(Paths.sound('ui/main-menu/confirm-menu').toFlxSoundAsset(), 0.5);
      case 'welcome' if (message.resumed == true):
        setNotice('Reconnected!');
      case 'welcome':
        if (client.motd.length > 0) setNotice(client.motd);
        nameField = client.name;
      case 'disconnected':
        setNotice(Std.string(message.message));
      case 'error':
        setNotice(Std.string(message.message));
        FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu').toFlxSoundAsset());
      case 'joined':
        creating = false;
        syncHostSong();
      case 'chat':
        if (message.system != true) FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), 0.4);
      case 'react':
        showReaction(Std.int(message.id), Std.string(message.name), Std.string(message.emote));
      case 'left':
        setNotice(message.reason == 'kicked' ? 'The host removed you from the room.' : 'You left the room.');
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

  function refreshAll(force:Bool):Void
  {
    final next:OnlinePage = currentPage();
    final changed:Bool = next != page;
    if (changed)
    {
      lastSelected.set(page, selected);
      page = next;
      selected = lastSelected.exists(page) ? lastSelected.get(page) : 0;
      FlxTween.cancelTweensOf(bg, ['color']);
      FlxTween.color(bg, 0.5, bg.color, PAGE_COLORS.get(page), {ease: FlxEase.quadOut});
      if (page == Room) syncHostSong();
    }

    final previousId:Null<String> = entries.length > 0 && selected < entries.length ? entries[selected].id : null;
    entries = buildEntries();
    final sameIds:Bool = !force && !changed && rows.length == entries.length && [for (i in 0...entries.length) rows.members[i].id == entries[i].id].indexOf(false) < 0;

    if (previousId != null && !changed)
    {
      for (i in 0...entries.length)
        if (entries[i].id == previousId) selected = i;
    }
    selected = Std.int(FlxMath.bound(selected, 0, entries.length - 1));

    if (sameIds)
    {
      for (i in 0...entries.length) rows.members[i].apply(entries[i]);
    }
    else
    {
      rebuildRows(changed);
    }
    refreshPanel();
  }

  function rebuildRows(animate:Bool):Void
  {
    for (row in rows.members) row.destroy();
    rows.clear();
    for (i in 0...entries.length)
    {
      final row:OnlineRow = new OnlineRow(entries[i]);
      final offset:Int = i - selected;
      row.x = LIST_X + offset * 20 - (animate ? 300 : 0);
      row.y = rowY(offset) + (animate ? offset * 30 : 0);
      if (animate) row.alpha = 0;
      rows.add(row);
    }
  }

  inline function rowY(offset:Int):Float
  {
    return FlxG.height * 0.46 - 30 + offset * ROW_SPACING;
  }

  function refreshPanel():Void
  {
    final room = client.room;
    final ping:String = client.latency >= 0 ? '  ${client.latency} ms' : '';
    topText.text = switch (client.status)
    {
      case Disconnected: client.reconnecting ? 'RECONNECTING...' : 'OFFLINE';
      case Connecting: 'CONNECTING TO ${client.address}';
      case Connected: '${client.name.toUpperCase()} @ ${client.serverName.length > 0 ? client.serverName : client.address}$ping';
    };
    topRight.text = switch (page)
    {
      case Server: 'ONLINE';
      case Lobby: 'ROOMS';
      case Create: 'NEW ROOM';
      case Room: 'ROOM ${room.code}';
    };

    switch (page)
    {
      case Server:
        panelTitle.text = 'MultiSlice Online';
        final probe = client.lastProbe;
        var info:String = 'Play songs with your friends.\n\nServer: $hostField:$portField\n';
        if (client.probing) info += 'Checking the server...';
        else if (probe != null && probe.online && probe.info != null)
          info += 'Online, ${Std.int(probe.ping)} ms\n${probe.info.clients} playing, ${probe.info.rooms} rooms' + (probe.info.motd.length > 0 ? '\n\n${probe.info.motd}' : '');
        else if (probe != null) info += 'Not answering.\nStart it with "node server/index.js".';
        panelInfo.text = info;
      case Lobby:
        panelTitle.text = 'Rooms';
        final entry:Null<OnlineEntry> = entries[selected];
        var info:String = client.rooms.length == 0 ? 'No rooms yet.\nCreate one or quick join!' : '${client.rooms.length} open.';
        if (entry != null && entry.id.startsWith('room:'))
        {
          final code:String = entry.id.substr(5);
          for (summary in client.rooms)
            if (summary.code == code) info = '${summary.name}\n\nCode ${summary.code}\n${summary.players}/${summary.maxPlayers} players, ${summary.state}' + (summary.song != null ? '\nSong: ${summary.song}' : '') + (summary.host != null ? '\nHost: ${summary.host}' : '') + (summary.locked ? '\nNeeds a password' : '');
        }
        panelInfo.text = info;
      case Create:
        panelTitle.text = 'New Room';
        panelInfo.text = '$roomName\n\n$roomPlayers players' + (roomPrivate ? ', private' : '') + (roomPassword.length > 0 ? ', locked' : '') + (roomAutoStart ? '\nStarts when everyone is ready' : '');
      case Room:
        panelTitle.text = room.name;
        panelInfo.text = room.song == null ? 'Waiting for the host to pick a song' : '${room.song.title} (${room.song.difficulty.toUpperCase()})';
    }

    logo.visible = page != Room;
    refreshCards();

    final lines:Array<String> = client.chatHistory.slice(-5);
    chatText.text = page == Room ? lines.join('\n') : '';
    chatText.y = FlxG.height - 70 - chatText.height;
  }

  function refreshCards():Void
  {
    final room = client.room;
    if (page != Room || room == null)
    {
      if (cardSignature != '')
      {
        cardSignature = '';
        clearCards();
      }
      return;
    }
    final signature:String = haxe.Json.stringify([room.state, room.maxPlayers, room.hostId, [for (p in room.players) [p.id, p.name, p.ready, p.connected, p.hasSong, p.loaded, p.ping, p.finished, Std.int(p.score)]]]);
    if (signature == cardSignature) return;
    cardSignature = signature;
    clearCards();

    final slots:Int = Std.int(Math.max(room.maxPlayers, room.players.length));
    final height:Float = Math.min(86, (FlxG.height - 420) / Math.max(1, slots) + 30);
    final top:Float = 200;
    for (index in 0...slots)
    {
      final y:Float = top + index * (height + 6);
      final card:FlxSprite = new FlxSprite(PANEL_X, y).makeGraphic(PANEL_WIDTH, Std.int(height), 0x80000000);
      cards.add(card);
      if (index >= room.players.length)
      {
        card.alpha = 0.35;
        final empty:FlxText = makeText(PANEL_X + 16, y + height * 0.5 - 12, PANEL_WIDTH - 32, 20);
        empty.text = 'Waiting for a player...';
        empty.alpha = 0.6;
        cards.add(empty);
        continue;
      }
      final player:OnlinePlayer = room.players[index];
      final healthIcon:HealthIcon = new HealthIcon(ICONS[index % ICONS.length], 0);
      healthIcon.autoUpdate = false;
      healthIcon.size.set(height / 150, height / 150);
      healthIcon.x = PANEL_X + 4;
      healthIcon.y = y + (height - healthIcon.height) * 0.5;
      if (!player.connected) healthIcon.alpha = 0.4;
      cards.add(healthIcon);

      final nameText:FlxText = makeText(PANEL_X + height + 10, y + 6, PANEL_WIDTH - height - 80, Std.int(Math.min(26, height * 0.32)));
      nameText.text = player.name + (player.id == client.id ? ' (you)' : '');
      if (player.id == client.id) nameText.color = 0xFFFFE08A;
      cards.add(nameText);

      var info:String;
      if (room.state == 'playing') info = '${Std.int(player.score)}  ${player.accuracy}%  ${player.misses} miss' + (player.finished ? '  done' : '');
      else if (room.state == 'loading') info = player.loaded ? 'Loaded' : 'Loading...';
      else if (player.host) info = 'Host';
      else
        info = player.ready ? 'Ready' : 'Not ready';
      if (!player.connected) info = 'Reconnecting...';
      else if (!player.hasSong) info += '  (no song)';
      if (player.ping > 0) info += '  ${player.ping}ms';
      final infoText:FlxText = makeText(nameText.x, y + height * 0.55, PANEL_WIDTH - height - 20, Std.int(Math.min(18, height * 0.24)));
      infoText.text = info;
      infoText.color = 0xFFCCCCCC;
      cards.add(infoText);

      if (player.host) addCardIcon('host', PANEL_X + height - 26, y - 4, 30);
      if (room.state == 'lobby') addCardIcon(player.host || player.ready ? 'ready' : 'waiting', PANEL_X + PANEL_WIDTH - height * 0.7 - 8, y + height * 0.15, Std.int(height * 0.7));
    }
  }

  function addCardIcon(name:String, x:Float, y:Float, size:Int):Void
  {
    final sprite:FlxSprite = new FlxSprite(x, y).loadGraphic(icon(name));
    sprite.setGraphicSize(size, size);
    sprite.updateHitbox();
    sprite.antialiasing = true;
    cards.add(sprite);
  }

  function clearCards():Void
  {
    for (member in cards.members)
      if (member != null) member.destroy();
    cards.clear();
  }

  function showReaction(playerId:Int, playerName:String, emote:String):Void
  {
    final room = client.room;
    var y:Float = FlxG.height * 0.5;
    var x:Float = PANEL_X + PANEL_WIDTH * 0.5;
    if (room != null && page == Room)
    {
      final slots:Int = Std.int(Math.max(room.maxPlayers, room.players.length));
      final height:Float = Math.min(86, (FlxG.height - 420) / Math.max(1, slots) + 30);
      for (index in 0...room.players.length)
        if (room.players[index].id == playerId) y = 200 + index * (height + 6);
      x = PANEL_X + PANEL_WIDTH - 200;
    }
    final text:FlxText = makeText(x + FlxG.random.float(-30, 30), y, 200, 34, CENTER);
    text.text = emote;
    text.color = FlxColor.fromHSB(FlxG.random.float(0, 360), 0.5, 1);
    text.angle = FlxG.random.float(-12, 12);
    text.scale.set(0.4, 0.4);
    popups.add(text);
    FlxTween.tween(text.scale, {x: 1, y: 1}, 0.25, {ease: FlxEase.backOut});
    FlxTween.tween(text, {y: y - 80, alpha: 0}, 1.4, {
      startDelay: 0.5,
      ease: FlxEase.quadIn,
      onComplete: _ ->
      {
        popups.remove(text, true);
        text.destroy();
      }
    });
    FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), 0.5);
  }

  function changeSelection(dir:Int):Void
  {
    if (entries.length == 0) return;
    selected = FlxMath.wrap(selected + dir, 0, entries.length - 1);
    FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), 0.4);
    refreshPanel();
  }

  function changeValue(dir:Int):Void
  {
    final entry:Null<OnlineEntry> = entries[selected];
    if (entry == null || entry.change == null || entry.disabled == true) return;
    entry.change(dir);
    FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), 0.4);
    refreshAll(false);
  }

  function acceptSelected():Void
  {
    final entry:Null<OnlineEntry> = entries[selected];
    if (entry == null) return;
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
      FlxFlicker.flicker(rows.members[selected], 0.5, 0.06, true, true, _ ->
      {
        busy = false;
        action();
        refreshAll(false);
      });
      return;
    }
    if (entry.change == null || entry.accept != null) FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), 0.5);
    action();
    refreshAll(false);
  }

  function goBack():Void
  {
    FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu').toFlxSoundAsset());
    switch (page)
    {
      case Create:
        creating = false;
        refreshAll(true);
      case Room:
        client.leaveRoom();
      default:
        leave();
    }
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);

    if (noticeTime > 0) noticeTime -= elapsed;
    final entry:Null<OnlineEntry> = entries[selected];
    bottomText.text = noticeTime > 0 ? notice : (entry != null && entry.hint != null ? entry.hint : (client.lastChat.length > 0 && page != Room ? client.lastChat : ''));

    if (songPushTimer >= 0)
    {
      songPushTimer -= elapsed;
      if (songPushTimer < 0) pushSongChoice();
    }

    if (client.status == Connecting || client.reconnecting || client.probing || client.discovering || client.servers.checking)
    {
      liveRefresh -= elapsed;
      if (liveRefresh <= 0)
      {
        liveRefresh = 0.25;
        refreshAll(false);
      }
    }

    for (i in 0...rows.length)
    {
      final row:OnlineRow = rows.members[i];
      final offset:Int = i - selected;
      row.x = funkin.util.MathUtil.smoothLerpPrecision(row.x, LIST_X + offset * 20, elapsed, 0.08);
      row.y = funkin.util.MathUtil.smoothLerpPrecision(row.y, rowY(offset), elapsed, 0.08);
      if (!FlxFlicker.isFlickering(row))
      {
        final target:Float = Math.abs(offset) > 4 ? 0 : (offset == 0 ? 1 : 0.55);
        row.alpha = funkin.util.MathUtil.smoothLerpPrecision(row.alpha, entries[i].disabled == true ? target * 0.45 : target, elapsed, 0.06);
      }
    }

    if (inputCooldown > 0)
    {
      inputCooldown -= elapsed;
      return;
    }
    if (busy || subState != null) return;

    if (controls.UI_UP_P) changeSelection(-1);
    if (controls.UI_DOWN_P) changeSelection(1);
    if (FlxG.mouse.wheel != 0) changeSelection(FlxG.mouse.wheel > 0 ? -1 : 1);
    if (controls.UI_LEFT_P) changeValue(-1);
    if (controls.UI_RIGHT_P) changeValue(1);
    if (controls.ACCEPT) acceptSelected();
    else if (controls.BACK) goBack();

    if (TouchUtil.justReleased && TouchUtil.pressAction())
    {
      for (i in 0...rows.length)
      {
        final row:OnlineRow = rows.members[i];
        if (row.alpha < 0.1 || !TouchUtil.overlaps(row)) continue;
        if (i == selected)
        {
          if (row.overlapsValue() && entries[i].change != null) changeValue(1);
          else
            acceptSelected();
        }
        else
          changeSelection(i - selected);
        break;
      }
    }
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
    lastSelected.set(page, selected);
    client.onMessage.remove(onMessage);
    super.destroy();
  }
}

class OnlineRow extends FlxSpriteGroup
{
  public var id(default, null):String;

  var label:AtlasText;

  var value:FlxText;

  public function new(entry:OnlineEntry)
  {
    super();
    id = entry.id;
    scrollFactor.set();
    label = new AtlasText(0, 0, entry.label, AtlasFont.BOLD);
    add(label);
    value = new FlxText(0, 0, 0, '', 32);
    value.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), 32, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
    value.borderSize = 3;
    add(value);
    apply(entry);
  }

  public function apply(entry:OnlineEntry):Void
  {
    if (label.text != entry.label) label.text = entry.label;
    var text:String = entry.value ?? '';
    if (text.length > 26) text = text.substr(0, 23) + '...';
    if (value.text != text) value.text = text;
    value.x = label.x + label.width + 24;
    value.y = label.y + (label.height - value.height) * 0.5;
    value.color = entry.disabled == true ? 0xFF9A9A9A : 0xFFFFE08A;
  }

  public function overlapsValue():Bool
  {
    return value.text.length > 0 && TouchUtil.overlaps(value);
  }
}
#end
