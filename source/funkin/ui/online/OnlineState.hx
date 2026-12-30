package funkin.ui.online;

#if sys
import flixel.FlxSprite;
import flixel.addons.display.FlxBackdrop;
import flixel.addons.display.FlxGridOverlay;
import flixel.effects.FlxFlicker;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxMath;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxSpriteUtil;
import flixel.system.FlxAssets.FlxGraphicAsset;
import funkin.assets.Assets.AssetType;
import funkin.assets.Paths;
import funkin.assets.Paths.AssetPath;
import funkin.audio.FunkinSound;
import funkin.data.song.SongRegistry;
import funkin.play.components.HealthIcon;
import funkin.play.song.Song;
import funkin.ui.MusicBeatState;
import funkin.ui.online.OnlineClient.OnlineAccount;
import funkin.ui.online.OnlineClient.OnlinePlayer;
import funkin.ui.online.OnlineClient.OnlineRoomSummary;
import funkin.ui.online.OnlineClient.OnlineUser;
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
  ?badge:String
}

class OnlineState extends MusicBeatState
{
  static final ICON_PATH:String = 'ui/online/';

  static final FONT:String = 'ui/fonts/VCR OSD Mono';

  static final MARGIN:Float = 36;

  static final TOP_HEIGHT:Float = 72;

  static final TAB_Y:Float = 88;

  static final LIST_TOP:Float = 146;

  static final BOTTOM_HEIGHT:Float = 48;

  public static final ROW_HEIGHT:Int = 58;

  static final ROW_SPACING:Float = 68;

  static final CARD_COLOR:FlxColor = 0xD8141420;

  static final LINE_COLOR:FlxColor = 0x33FFFFFF;

  static final TEXT_DIM:FlxColor = 0xFFB4B4C8;

  static final GOOD:FlxColor = 0xFF5BE08A;

  static final WARN:FlxColor = 0xFFFFC857;

  static final BAD:FlxColor = 0xFFFF5C7A;

  static final EMOTES:Array<String> = ['GG', 'NICE', 'LOL', 'HYPE', 'OOF', 'GL HF', 'WOW', 'AGAIN'];

  static final ICONS:Array<String> = ['bf', 'pico', 'dad', 'mom', 'spooky', 'monster', 'senpai', 'tankman'];

  static final PAGE_COLORS:Map<OnlinePage, FlxColor> = [
    Server => 0xFF8E63E8,
    Lobby => 0xFF4F8CF0,
    Create => 0xFF3FBF8A,
    Players => 0xFFF0A24F,
    Account => 0xFFE85FB4,
    Room => 0xFFE8647A
  ];

  static final TABS:Array<OnlinePage> = [Lobby, Players, Account];

  static var lastSelected:Map<OnlinePage, Int> = new Map();

  static var lastTab:OnlinePage = Lobby;

  public static function queryAssets(type:AssetType):Array<AssetPath>
  {
    return [];
  }

  var client:OnlineClient;

  var bg:FlxSprite;

  var grid:FlxBackdrop;

  var rows:FlxTypedSpriteGroup<OnlineRow>;

  var tabs:FlxTypedSpriteGroup<OnlineTab>;

  var entries:Array<OnlineEntry> = [];

  var selected:Int = 0;

  var page:OnlinePage = Server;

  var tab:OnlinePage = Lobby;

  var panel:FlxSpriteGroup;

  var panelBack:FlxSprite;

  var accent:FlxSprite;

  var cards:FlxSpriteGroup;

  var popups:FlxSpriteGroup;

  var titleText:OnlineAtlasText;

  var statusDot:FlxSprite;

  var statusText:FlxText;

  var accountChip:FlxSprite;

  var accountText:FlxText;

  var bottomText:FlxText;

  var chatText:FlxText;

  var panelTitle:OnlineAtlasText;

  var highlight:FlxSprite;

  var panelSub:FlxText;

  var panelInfo:FlxText;

  var logo:FlxSprite;

  var listWidth:Float;

  var panelX:Float;

  var panelWidth:Float;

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

  var cardSignature:String = '';

  var liveRefresh:Float = 0;

  var usersRefresh:Float = 0;

  var profileName:String = '';

  var profile:Null<OnlineAccount> = null;

  var pulse:Float = 0;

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

    listWidth = Math.min(660, FlxG.width * 0.52);
    panelX = MARGIN + listWidth + 28;
    panelWidth = FlxG.width - panelX - MARGIN;

    buildBackground();

    highlight = roundRect(listWidth + 12, ROW_HEIGHT, 16, FlxColor.WHITE);
    highlight.alpha = 0;
    add(highlight);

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
    if (client.connected) client.listPlayers();
    if (!client.connected && hostField.length > 0) client.probe(hostField, portField);
  }

  function icon(name:String):FlxGraphicAsset
  {
    return Paths.file(ICON_PATH + name, 'png').toFlxGraphicAsset();
  }

  function makeText(x:Float, y:Float, width:Float, size:Int, align:FlxTextAlign = LEFT, outline:Bool = false):FlxText
  {
    final text:FlxText = new FlxText(x, y, width, '', size);
    text.setFormat(Paths.font(FONT), size, FlxColor.WHITE, align, outline ? OUTLINE : NONE, FlxColor.BLACK);
    if (outline) text.borderSize = 2;
    text.scrollFactor.set();
    return text;
  }

  public static function roundRect(width:Float, height:Float, radius:Float, color:FlxColor, x:Float = 0, y:Float = 0):FlxSprite
  {
    final sprite:FlxSprite = new FlxSprite(x, y);
    sprite.makeGraphic(Std.int(Math.max(2, width)), Std.int(Math.max(2, height)), FlxColor.TRANSPARENT, true);
    FlxSpriteUtil.drawRoundRect(sprite, 0, 0, sprite.width, sprite.height, radius * 2, radius * 2, color);
    sprite.scrollFactor.set();
    sprite.antialiasing = true;
    return sprite;
  }

  function buildBackground():Void
  {
    bg = new FlxSprite().loadGraphic(Paths.image('ui/main-menu/menu-desat').toFlxGraphicAsset());
    bg.setGraphicSize(Std.int(Math.max(FlxG.width, FlxG.height * bg.frameWidth / bg.frameHeight) * 1.1));
    bg.updateHitbox();
    bg.screenCenter();
    bg.scrollFactor.set();
    bg.color = PAGE_COLORS.get(Server);
    add(bg);

    final shade:FlxSprite = new FlxSprite().makeGraphic(1, 1, 0xA0080812);
    shade.scale.set(FlxG.width, FlxG.height);
    shade.updateHitbox();
    shade.scrollFactor.set();
    add(shade);

    grid = new FlxBackdrop(FlxGridOverlay.createGrid(64, 64, 128, 128, true, 0x14FFFFFF, 0x00000000));
    grid.velocity.set(18, 12);
    grid.scrollFactor.set();
    grid.alpha = 0.8;
    add(grid);
  }

  function buildPanel():Void
  {
    panel = new FlxSpriteGroup();
    add(panel);

    final height:Float = FlxG.height - TAB_Y - BOTTOM_HEIGHT - 16;
    panelBack = roundRect(panelWidth, height, 18, CARD_COLOR, panelX, TAB_Y);
    panel.add(panelBack);

    accent = roundRect(panelWidth, 6, 3, FlxColor.WHITE, panelX, TAB_Y);
    accent.color = PAGE_COLORS.get(Server);
    panel.add(accent);

    logo = new FlxSprite(panelX + panelWidth - 84, TAB_Y + 18).loadGraphic(icon('logo'));
    logo.setGraphicSize(64, 64);
    logo.updateHitbox();
    logo.antialiasing = true;
    panel.add(logo);
    FlxTween.angle(logo, -5, 5, 2.4, {type: PINGPONG, ease: FlxEase.sineInOut});

    panelTitle = new OnlineAtlasText(panelX + 24, TAB_Y + 24, '', BOLD, 0.5, panelWidth - 130);
    panel.add(panelTitle);
    panelSub = makeText(panelX + 24, TAB_Y + 60, panelWidth - 120, 16);
    panelSub.color = TEXT_DIM;
    panel.add(panelSub);

    final line:FlxSprite = new FlxSprite(panelX + 24, TAB_Y + 94).makeGraphic(1, 1, LINE_COLOR);
    line.scale.set(panelWidth - 48, 2);
    line.updateHitbox();
    line.scrollFactor.set();
    panel.add(line);

    panelInfo = makeText(panelX + 24, TAB_Y + 108, panelWidth - 48, 18);
    panelInfo.color = 0xFFE6E6F0;
    panel.add(panelInfo);

    cards = new FlxSpriteGroup();
    add(cards);
    popups = new FlxSpriteGroup();
    add(popups);

    chatText = makeText(panelX + 24, FlxG.height - 190, panelWidth - 48, 16);
    chatText.color = 0xFFDDDDFF;
    add(chatText);
  }

  function buildBars():Void
  {
    final top:FlxSprite = new FlxSprite().makeGraphic(1, 1, 0xCC0B0B14);
    top.scale.set(FlxG.width, TOP_HEIGHT);
    top.updateHitbox();
    top.scrollFactor.set();
    add(top);
    final topLine:FlxSprite = new FlxSprite(0, TOP_HEIGHT - 2).makeGraphic(1, 1, LINE_COLOR);
    topLine.scale.set(FlxG.width, 2);
    topLine.updateHitbox();
    topLine.scrollFactor.set();
    add(topLine);

    final smallLogo:FlxSprite = new FlxSprite(MARGIN - 6, 10).loadGraphic(icon('logo'));
    smallLogo.setGraphicSize(52, 52);
    smallLogo.updateHitbox();
    smallLogo.antialiasing = true;
    smallLogo.scrollFactor.set();
    add(smallLogo);

    titleText = new OnlineAtlasText(MARGIN + 58, 8, 'MULTISLICE ONLINE', BOLD, 0.44, 560);
    add(titleText);

    statusDot = roundRect(12, 12, 6, FlxColor.WHITE, MARGIN + 60, 52);
    add(statusDot);
    statusText = makeText(MARGIN + 78, 48, 560, 14);
    statusText.color = TEXT_DIM;
    add(statusText);

    accountChip = roundRect(300, 44, 22, 0xFF22223A, FlxG.width - MARGIN - 300, 14);
    add(accountChip);
    accountText = makeText(accountChip.x + 16, 26, 268, 18, CENTER);
    add(accountText);

    tabs = new FlxTypedSpriteGroup<OnlineTab>();
    add(tabs);
    var x:Float = MARGIN;
    for (page in TABS)
    {
      final item:OnlineTab = new OnlineTab(page, tabName(page), x, TAB_Y);
      tabs.add(item);
      x += item.width + 10;
    }

    final bottom:FlxSprite = new FlxSprite(0, FlxG.height - BOTTOM_HEIGHT).makeGraphic(1, 1, 0xCC0B0B14);
    bottom.scale.set(FlxG.width, BOTTOM_HEIGHT);
    bottom.updateHitbox();
    bottom.scrollFactor.set();
    add(bottom);
    bottomText = makeText(MARGIN, FlxG.height - BOTTOM_HEIGHT + 14, FlxG.width - MARGIN * 2, 18, CENTER);
    bottomText.color = 0xFFE6E6F0;
    add(bottomText);
  }

  function tabName(page:OnlinePage):String
  {
    return switch (page)
    {
      case Lobby: 'ROOMS';
      case Players: 'PLAYERS';
      case Account: 'ACCOUNT';
      default: '';
    }
  }

  function currentPage():OnlinePage
  {
    if (!client.connected) return tab == Account ? Account : Server;
    if (client.room != null) return Room;
    if (tab == Lobby && creating) return Create;
    return tab;
  }

  function switchTab(dir:Int):Void
  {
    if (client.room != null) return;
    var index:Int = TABS.indexOf(tab);
    if (index < 0) index = 0;
    setTab(TABS[FlxMath.wrap(index + dir, 0, TABS.length - 1)]);
  }

  function setTab(next:OnlinePage):Void
  {
    if (client.room != null || next == tab) return;
    if (!client.connected && next != Account && next != Lobby) next = Lobby;
    tab = next;
    lastTab = next;
    creating = false;
    if (tab == Players) client.listPlayers();
    FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), 0.5);
    refreshAll(true);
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

  function playerEntries():Array<OnlineEntry>
  {
    final list:Array<OnlineEntry> = [];
    list.push({
      id: 'refresh_players',
      label: 'REFRESH',
      value: client.loadingUsers ? 'loading...' : '${client.usersTotal} online',
      accept: () -> client.listPlayers(),
      hint: 'Everyone connected to this server'
    });
    for (user in client.users)
    {
      final me:Bool = user.id == client.id;
      final joinable:Bool = !me && user.room != null && (client.room == null || client.room.code != user.room);
      list.push({
        id: 'user:${user.id}',
        label: user.name + (me ? ' (YOU)' : ''),
        value: describeUser(user),
        badge: user.account ? 'MS' : null,
        accent: user.away ? WARN : (user.inRoom ? 0xFF4F8CF0 : GOOD),
        accept: () ->
        {
          if (joinable) joinRoom(user.room, false);
          else
            showProfile(user.name, user.account);
        },
        hint: joinable ? 'Join ${user.name} in ${user.roomName}' : (user.account ? 'See ${user.name}\'s profile' : '${user.name} plays as a guest')
      });
    }
    list.push({id: 'disconnect', label: 'DISCONNECT', accept: () -> client.disconnect('You left the server.')});
    list.push({id: 'back', label: 'MAIN MENU', accept: leave});
    return list;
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
      cardSignature = '';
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
        label: 'CONNECT FIRST',
        value: client.hasSavedLogin ? 'logs in by itself' : '',
        accept: () -> setTab(Lobby),
        hint: 'Accounts live on the server, connect to one first'
      });
      list.push({id: 'back', label: 'MAIN MENU', accept: leave});
      return list;
    }
    if (account != null)
    {
      list.push({
        id: 'profile',
        label: 'PROFILE',
        value: account.name,
        badge: 'MS',
        accent: GOOD,
        accept: () -> showProfile(account.name, true),
        hint: 'Your MultiSlice account'
      });
      list.push({
        id: 'change_password',
        label: 'CHANGE PASSWORD',
        accept: () -> askText('Current password', '', 64, true, null, old ->
          askText('New password', '', 64, true, null, next -> client.changePassword(old, next))),
        disabled: client.accountBusy
      });
      list.push({
        id: 'logout',
        label: 'LOG OUT',
        accept: () ->
        {
          client.logout();
          setNotice('Logged out. You keep playing as a guest.');
        },
        hint: 'Play as a guest on this device'
      });
      list.push({id: 'back', label: 'MAIN MENU', accept: leave});
      return list;
    }
    final hidden:String->String = value -> value.length > 0 ? [for (_ in 0...value.length) '*'].join('') : 'empty';
    list.push({
      id: 'acc_name',
      label: 'NAME',
      value: accountNameField.length > 0 ? accountNameField : 'empty',
      accept: () -> askText('Account name', accountNameField, 20, false, ~/[A-Za-z0-9_]/, value -> accountNameField = value),
      hint: '3 to 20 letters, numbers or _'
    });
    list.push({
      id: 'acc_password',
      label: 'PASSWORD',
      value: hidden(accountPassword),
      accept: () -> askText('Password', '', 64, true, null, value -> accountPassword = value),
      hint: 'At least 6 characters'
    });
    list.push({
      id: 'acc_confirm',
      label: 'CONFIRM',
      value: hidden(accountConfirm),
      accept: () -> askText('Type the password again', '', 64, true, null, value -> accountConfirm = value),
      hint: 'Only needed to create an account'
    });
    list.push({
      id: 'acc_create',
      label: 'CREATE MULTISLICE ACCOUNT',
      accept: createAccount,
      flicker: true,
      accent: 0xFFE85FB4,
      disabled: client.accountBusy,
      hint: 'Keep your name and track your wins'
    });
    list.push({
      id: 'acc_login',
      label: 'LOG IN',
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
    list.push({id: 'back', label: 'MAIN MENU', accept: leave});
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
        if (message.system != true) FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), 0.4);
      case 'react':
        showReaction(Std.int(message.id), Std.string(message.name), Std.string(message.emote));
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

  function refreshAll(force:Bool):Void
  {
    final next:OnlinePage = currentPage();
    final changed:Bool = next != page;
    if (changed)
    {
      lastSelected.set(page, selected);
      page = next;
      selected = lastSelected.exists(page) ? lastSelected.get(page) : 0;
      final color:FlxColor = PAGE_COLORS.get(page);
      FlxTween.cancelTweensOf(bg, ['color']);
      FlxTween.color(bg, 0.5, bg.color, color, {ease: FlxEase.quadOut});
      FlxTween.cancelTweensOf(accent, ['color']);
      FlxTween.color(accent, 0.5, accent.color, color, {ease: FlxEase.quadOut});
      if (page == Room) syncHostSong();
      if (page == Players) client.listPlayers();
      profileName = '';
      profile = null;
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
    for (i in 0...rows.length) rows.members[i].setSelected(i == selected);
    refreshTabs();
    refreshPanel();
  }

  function refreshTabs():Void
  {
    final visible:Bool = client.room == null;
    for (item in tabs.members)
    {
      item.visible = visible;
      item.setActive(item.page == tab && (page == tab || (page == Create && tab == Lobby) || (page == Server && tab == Lobby)),
        PAGE_COLORS.get(item.page), client.connected || item.page != Players);
    }
  }

  function rebuildRows(animate:Bool):Void
  {
    for (row in rows.members) row.destroy();
    rows.clear();
    for (i in 0...entries.length)
    {
      final row:OnlineRow = new OnlineRow(entries[i], listWidth);
      final offset:Int = i - selected;
      row.x = MARGIN - (animate ? 60 : 0);
      row.y = rowY(offset) + (animate ? offset * 16 : 0);
      if (animate) row.alpha = 0;
      rows.add(row);
    }
  }

  inline function listTop():Float
  {
    return client.room == null ? LIST_TOP : TAB_Y;
  }

  function rowY(offset:Int):Float
  {
    final top:Float = listTop();
    final bottom:Float = FlxG.height - BOTTOM_HEIGHT - 16;
    final visibleRows:Int = Std.int((bottom - top) / ROW_SPACING);
    final first:Int = Std.int(FlxMath.bound(selected - Std.int(visibleRows / 2), 0, Math.max(0, entries.length - visibleRows)));
    return top + (selected + offset - first) * ROW_SPACING;
  }

  function statusColor():FlxColor
  {
    return switch (client.status)
    {
      case Connected: GOOD;
      case Connecting: WARN;
      case Disconnected: client.reconnecting ? WARN : BAD;
    }
  }

  function refreshPanel():Void
  {
    final room = client.room;
    final ping:String = client.latency >= 0 ? '  •  ${client.latency} ms' : '';
    statusDot.color = statusColor();
    statusText.text = switch (client.status)
    {
      case Disconnected: client.reconnecting ? 'Reconnecting...' : 'Offline';
      case Connecting: 'Connecting to ${client.address}...';
      case Connected: '${client.serverName.length > 0 ? client.serverName : client.address}  •  ${client.playersOnline} online$ping';
    };

    final account:Null<OnlineAccount> = client.account;
    accountText.text = account != null ? '${account.name}  •  ${account.wins} wins' : (client.accountBusy ? 'Logging in...' : (client.connected ? 'Guest: ${client.name}' : 'Not logged in'));
    accountChip.color = account != null ? 0xFFE85FB4 : 0xFF3A3A5A;

    final selectedEntry:Null<OnlineEntry> = entries[selected];
    switch (page)
    {
      case Server:
        panelTitle.text = 'Play together';
        panelSub.text = hostField.length > 0 ? hostField : 'No server picked yet';
        final probe = client.lastProbe;
        var info:String = 'Pick a public server or type an address, choose a name and connect.\n\n';
        if (client.probing) info += 'Checking the server...';
        else if (probe != null && probe.online && probe.info != null)
          info += 'Online  •  ${Std.int(probe.ping)} ms\n${probe.info.clients} playing  •  ${probe.info.rooms} rooms' + (probe.info.motd.length > 0 ? '\n\n${probe.info.motd}' : '');
        else if (probe != null) info += 'This server is not answering.';
        if (client.hasSavedLogin) info += '\n\nYour account logs in by itself after connecting.';
        panelInfo.text = info;
      case Lobby:
        panelTitle.text = 'Rooms';
        panelSub.text = client.rooms.length == 1 ? '1 open room' : '${client.rooms.length} open rooms';
        var info:String = client.rooms.length == 0 ? 'No rooms yet.\nCreate one or quick join!' : 'Pick a room to see it here.';
        if (selectedEntry != null && selectedEntry.id.startsWith('room:'))
        {
          final code:String = selectedEntry.id.substr(5);
          for (summary in client.rooms)
            if (summary.code == code) info = '${summary.name}\n\nCode  ${summary.code}\nPlayers  ${summary.players}/${summary.maxPlayers}\nState  ${summary.state}' + (summary.song != null ? '\nSong  ${summary.song}' : '') + (summary.host != null ? '\nHost  ${summary.host}' : '') + (summary.locked ? '\n\nNeeds a password' : '');
        }
        panelInfo.text = info;
      case Create:
        panelTitle.text = 'New room';
        panelSub.text = roomName;
        panelInfo.text = '$roomPlayers players' + (roomPrivate ? '  •  private' : '') + (roomPassword.length > 0 ? '  •  locked' : '') + (roomAutoStart ? '\nStarts when everyone is ready' : '');
      case Players:
        panelTitle.text = 'Players online';
        final accounts:Int = [for (user in client.users) if (user.account) user].length;
        panelSub.text = '${client.usersTotal} connected  •  $accounts with accounts';
        var info:String = '';
        if (selectedEntry != null && selectedEntry.id.startsWith('user:'))
        {
          final id:Int = Std.parseInt(selectedEntry.id.substr(5)) ?? -1;
          for (user in client.users)
            if (user.id == id)
              info = '${user.name}${user.account ? '  [MultiSlice account]' : '  [guest]'}\n\n${describeUser(user)}' + (user.account ? '\n${user.wins} wins in ${user.matches} matches' : '') + (user.roomName != null && user.id != client.id ? '\n\nAccept to join their room.' : '');
        }
        panelInfo.text = info.length > 0 ? info : 'Accept on a player to join their room or see their profile.';
      case Account:
        if (account != null)
        {
          panelTitle.text = account.name;
          panelSub.text = 'MultiSlice account  •  since ${formatDate(account.created)}';
          panelInfo.text = '';
        }
        else
        {
          panelTitle.text = 'MultiSlice Account';
          panelSub.text = client.accountBusy ? 'Please wait...' : 'Optional, guests can play too';
          panelInfo.text = 'With an account:\n\n•  Your name is reserved for you\n•  Wins, matches and best scores are saved\n•  It logs in by itself on this device\n•  Other players see the MS badge';
        }
      case Room:
        panelTitle.text = room.name;
        panelSub.text = 'Code ${room.code}  •  ${room.players.length}/${room.maxPlayers} players' + (room.locked ? '  •  locked' : '');
        panelInfo.text = room.song == null ? 'Waiting for the host to pick a song' : '${room.song.title}  (${room.song.difficulty.toUpperCase()})';
    }

    logo.visible = page != Room;
    refreshCards();

    final lines:Array<String> = client.chatHistory.slice(-5);
    chatText.text = page == Room ? lines.join('\n') : '';
    chatText.y = FlxG.height - BOTTOM_HEIGHT - 20 - chatText.height;
  }

  function formatDate(time:Float):String
  {
    if (time <= 0) return 'today';
    final date:Date = Date.fromTime(time);
    final months:Array<String> = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[date.getMonth()]} ${date.getDate()}, ${date.getFullYear()}';
  }

  function refreshCards():Void
  {
    final signature:String = switch (page)
    {
      case Room: haxe.Json.stringify(['room', client.room.state, client.room.maxPlayers, client.room.hostId, [for (p in client.room.players) [p.id, p.name, p.ready, p.connected, p.hasSong, p.loaded, p.ping, p.finished, Std.int(p.score), p.account]]]);
      case Account: client.account != null ? haxe.Json.stringify(['account', client.account]) : '';
      case Players: profile != null ? haxe.Json.stringify(['profile', profileName, profile]) : '';
      default: '';
    }
    if (signature == cardSignature) return;
    cardSignature = signature;
    clearCards();
    switch (page)
    {
      case Room:
        buildRoomCards();
      case Account if (client.account != null):
        buildStatCards(client.account, TAB_Y + 112);
      case Players if (profile != null):
        buildStatCards(profile, panelInfo.y + panelInfo.height + 16);
      default:
    }
  }

  function buildStatCards(account:OnlineAccount, top:Float):Void
  {
    final rate:Int = account.matches > 0 ? Math.round(account.wins / account.matches * 100) : 0;
    final stats:Array<Array<String>> = [
      ['MATCHES', Std.string(account.matches)],
      ['WINS', Std.string(account.wins)],
      ['WIN RATE', '$rate%'],
      ['BEST SCORE', Std.string(Std.int(account.bestScore))],
      ['BEST ACCURACY', '${Math.round(account.bestAccuracy * 100) / 100}%'],
      ['TOTAL SCORE', Std.string(Std.int(account.totalScore))]
    ];
    final columns:Int = 2;
    final gap:Float = 12;
    final width:Float = (panelWidth - 48 - gap * (columns - 1)) / columns;
    final height:Float = 74;
    for (index in 0...stats.length)
    {
      final x:Float = panelX + 24 + (index % columns) * (width + gap);
      final y:Float = top + Std.int(index / columns) * (height + gap);
      if (y + height > FlxG.height - BOTTOM_HEIGHT - 24) break;
      cards.add(roundRect(width, height, 12, 0xFF22223A, x, y));
      final label:FlxText = makeText(x + 14, y + 10, width - 28, 14);
      label.text = stats[index][0];
      label.color = TEXT_DIM;
      cards.add(label);
      final value:FlxText = makeText(x + 14, y + 32, width - 28, 28);
      value.text = stats[index][1];
      cards.add(value);
    }
  }

  function buildRoomCards():Void
  {
    final room = client.room;
    final slots:Int = Std.int(Math.max(room.maxPlayers, room.players.length));
    final top:Float = TAB_Y + 150;
    final available:Float = FlxG.height - BOTTOM_HEIGHT - 150 - top;
    final height:Float = Math.min(78, available / Math.max(1, slots) - 8);
    for (index in 0...slots)
    {
      final y:Float = top + index * (height + 8);
      final card:FlxSprite = roundRect(panelWidth - 48, height, 14, 0xFF22223A, panelX + 24, y);
      cards.add(card);
      if (index >= room.players.length)
      {
        card.alpha = 0.4;
        final empty:FlxText = makeText(panelX + 44, y + height * 0.5 - 10, panelWidth - 88, 18);
        empty.text = 'Waiting for a player...';
        empty.color = TEXT_DIM;
        cards.add(empty);
        continue;
      }
      final player:OnlinePlayer = room.players[index];
      final healthIcon:HealthIcon = new HealthIcon(ICONS[index % ICONS.length], 0);
      healthIcon.autoUpdate = false;
      healthIcon.size.set(height / 160, height / 160);
      healthIcon.x = panelX + 30;
      healthIcon.y = y + (height - healthIcon.height) * 0.5;
      if (!player.connected) healthIcon.alpha = 0.4;
      cards.add(healthIcon);

      final nameText:FlxText = makeText(panelX + 30 + height + 6, y + height * 0.14, panelWidth - height - 150, Std.int(Math.min(24, height * 0.32)));
      nameText.text = player.name + (player.id == client.id ? ' (you)' : '');
      if (player.id == client.id) nameText.color = 0xFFFFE08A;
      cards.add(nameText);
      if (player.account == true)
      {
        final badge:OnlineBadge = new OnlineBadge('MS', nameText.x + Math.min(nameText.textField.textWidth, nameText.fieldWidth) + 10, nameText.y + 2);
        cards.add(badge);
      }

      var info:String;
      var color:FlxColor = TEXT_DIM;
      if (room.state == 'playing') info = '${Std.int(player.score)}  •  ${player.accuracy}%  •  ${player.misses} miss' + (player.finished ? '  •  done' : '');
      else if (room.state == 'loading') info = player.loaded ? 'Loaded' : 'Loading...';
      else if (player.host)
      {
        info = 'Host';
        color = WARN;
      }
      else
      {
        info = player.ready ? 'Ready' : 'Not ready';
        color = player.ready ? GOOD : TEXT_DIM;
      }
      if (!player.connected)
      {
        info = 'Reconnecting...';
        color = BAD;
      }
      else if (!player.hasSong) info += '  •  no song';
      if (player.ping > 0) info += '  •  ${player.ping}ms';
      final infoText:FlxText = makeText(nameText.x, y + height * 0.56, panelWidth - height - 100, Std.int(Math.min(16, height * 0.24)));
      infoText.text = info;
      infoText.color = color;
      cards.add(infoText);

      if (player.host) addCardIcon('host', panelX + 24 + height - 18, y - 6, 28);
      if (room.state == 'lobby') addCardIcon(player.host || player.ready ? 'ready' : 'waiting', panelX + panelWidth - 24 - height * 0.62 - 12, y + height * 0.19, Std.int(height * 0.62));
    }
  }

  function addCardIcon(name:String, x:Float, y:Float, size:Int):Void
  {
    final sprite:FlxSprite = new FlxSprite(x, y).loadGraphic(icon(name));
    sprite.setGraphicSize(size, size);
    sprite.updateHitbox();
    sprite.antialiasing = true;
    sprite.scrollFactor.set();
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
    var x:Float = panelX + panelWidth * 0.5;
    if (room != null && page == Room)
    {
      final slots:Int = Std.int(Math.max(room.maxPlayers, room.players.length));
      final top:Float = TAB_Y + 150;
      final height:Float = Math.min(78, (FlxG.height - BOTTOM_HEIGHT - 150 - top) / Math.max(1, slots) - 8);
      for (index in 0...room.players.length)
        if (room.players[index].id == playerId) y = top + index * (height + 8);
      x = panelX + panelWidth - 220;
    }
    final text:FlxText = makeText(x + FlxG.random.float(-30, 30), y, 200, 34, CENTER, true);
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
    for (i in 0...rows.length) rows.members[i].setSelected(i == selected);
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
      FlxFlicker.flicker(rows.members[selected], 0.4, 0.06, true, true, _ ->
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
    bottomText.text = noticeTime > 0 ? notice : (entry != null && entry.hint != null ? entry.hint : (client.lastChat.length > 0 && page != Room ? client.lastChat : 'Q / E to switch tabs'));

    pulse += elapsed;
    statusDot.alpha = client.status == Connected ? 1 : 0.45 + 0.55 * Math.abs(Math.sin(pulse * 4));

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

    for (i in 0...rows.length)
    {
      final row:OnlineRow = rows.members[i];
      final offset:Int = i - selected;
      row.x = funkin.util.math.MathUtil.smoothLerpPrecision(row.x, MARGIN + (offset == 0 ? 12 : 0), elapsed, 0.08);
      row.y = funkin.util.math.MathUtil.smoothLerpPrecision(row.y, rowY(offset), elapsed, 0.08);
      if (!FlxFlicker.isFlickering(row))
      {
        final y:Float = rowY(offset);
        final inside:Bool = y >= listTop() - 4 && y + ROW_HEIGHT <= FlxG.height - BOTTOM_HEIGHT - 8;
        final target:Float = !inside ? 0 : (offset == 0 ? 1 : 0.6);
        row.alpha = funkin.util.math.MathUtil.smoothLerpPrecision(row.alpha, entries[i].disabled == true ? target * 0.45 : target, elapsed, 0.06);
      }
    }

    final current:Null<OnlineRow> = selected < rows.length ? rows.members[selected] : null;
    if (current != null)
    {
      highlight.x = funkin.util.math.MathUtil.smoothLerpPrecision(highlight.x, current.x - 10, elapsed, 0.05);
      highlight.y = funkin.util.math.MathUtil.smoothLerpPrecision(highlight.y, current.y, elapsed, 0.05);
      highlight.color = current.accentColor;
      highlight.alpha = funkin.util.math.MathUtil.smoothLerpPrecision(highlight.alpha, entries[selected].disabled == true ? 0.12 : 0.26, elapsed, 0.08);
    }
    else
      highlight.alpha = funkin.util.math.MathUtil.smoothLerpPrecision(highlight.alpha, 0, elapsed, 0.08);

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
    #if FLX_KEYBOARD
    if (FlxG.keys.justPressed.Q) switchTab(-1);
    if (FlxG.keys.justPressed.E) switchTab(1);
    #end
    if (FlxG.gamepads.anyJustPressed(LEFT_SHOULDER)) switchTab(-1);
    if (FlxG.gamepads.anyJustPressed(RIGHT_SHOULDER)) switchTab(1);
    if (controls.ACCEPT_P) acceptSelected();
    else if (controls.BACK_P) goBack();

    if (TouchUtil.justReleased && TouchUtil.pressAction())
    {
      if (client.room == null)
      {
        for (item in tabs.members)
        {
          if (item.visible && TouchUtil.overlaps(item))
          {
            setTab(item.page);
            return;
          }
        }
      }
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

  var bar:FlxSprite;

  var label:OnlineAtlasText;

  var value:OnlineAtlasText;

  var badge:Null<OnlineBadge>;

  var rowWidth:Float;

  var rawValue:String = '';

  var changeable:Bool = false;

  var selected:Bool = false;

  public var accentColor(default, null):FlxColor = FlxColor.WHITE;

  public function new(entry:OnlineEntry, width:Float)
  {
    super();
    id = entry.id;
    rowWidth = width;
    scrollFactor.set();
    bar = OnlineState.roundRect(6, 34, 3, FlxColor.WHITE, 8, 12);
    add(bar);
    label = new OnlineAtlasText(26, 0, '', BOLD, 0.5, width * 0.6);
    add(label);
    value = new OnlineAtlasText(0, 0, '', DEFAULT, 0.4, width * 0.4 - 24);
    add(value);
    apply(entry);
  }

  public function apply(entry:OnlineEntry):Void
  {
    accentColor = entry.accent ?? 0xFF8E8EB4;
    bar.color = accentColor;
    label.text = entry.label;
    label.x = x + 26;
    label.y = y + (OnlineState.ROW_HEIGHT - label.height) * 0.5;
    rawValue = entry.value ?? '';
    changeable = entry.change != null && entry.disabled != true;
    value.tint = entry.disabled == true ? 0xFF8A8A9A : 0xFFFFE08A;
    layoutValue();
    if (entry.badge != null && badge == null)
    {
      badge = new OnlineBadge(entry.badge, 0, 0);
      add(badge);
    }
    if (badge != null)
    {
      badge.visible = entry.badge != null;
      badge.x = label.x + label.width + 12;
      badge.y = y + (OnlineState.ROW_HEIGHT - badge.height) * 0.5;
    }
  }

  function layoutValue():Void
  {
    value.text = rawValue.length == 0 ? '' : (selected && changeable ? '< $rawValue >' : rawValue);
    value.x = x + rowWidth - 16 - value.width;
    value.y = y + (OnlineState.ROW_HEIGHT - value.height) * 0.5;
  }

  public function setSelected(value:Bool):Void
  {
    selected = value;
    bar.scale.y = value ? 1 : 0.5;
    label.tint = value ? FlxColor.WHITE : 0xFFD6D6E6;
    layoutValue();
  }

  public function overlapsValue():Bool
  {
    return rawValue.length > 0 && TouchUtil.overlaps(value);
  }
}

class OnlineTab extends FlxSpriteGroup
{
  public var page(default, null):OnlinePage;

  var back:FlxSprite;

  var text:OnlineAtlasText;

  public function new(page:OnlinePage, name:String, x:Float, y:Float)
  {
    super();
    this.page = page;
    scrollFactor.set();
    text = new OnlineAtlasText(0, 0, name, BOLD, 0.36);
    final width:Float = text.width + 40;
    back = OnlineState.roundRect(width, 42, 21, FlxColor.WHITE);
    add(back);
    text.x = (width - text.width) * 0.5;
    text.y = (42 - text.height) * 0.5;
    add(text);
    this.x = x;
    this.y = y;
  }

  public function setActive(active:Bool, color:FlxColor, enabled:Bool):Void
  {
    back.color = active ? color : 0xFF22223A;
    text.tint = active ? FlxColor.WHITE : (enabled ? 0xFFC8C8DC : 0xFF6A6A80);
    alpha = enabled ? 1 : 0.6;
  }
}

class OnlineBadge extends FlxSpriteGroup
{
  public function new(label:String, x:Float, y:Float)
  {
    super();
    scrollFactor.set();
    final text:FlxText = new FlxText(0, 0, 0, label, 14);
    text.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), 14, FlxColor.WHITE, CENTER);
    final back:FlxSprite = OnlineState.roundRect(text.width + 14, 22, 11, 0xFFE85FB4);
    add(back);
    text.x = 7;
    text.y = (22 - text.height) * 0.5;
    add(text);
    this.x = x;
    this.y = y;
  }
}
#end
