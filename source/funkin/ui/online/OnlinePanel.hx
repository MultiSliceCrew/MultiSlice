package funkin.ui.online;

#if sys
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.assets.Paths;
import funkin.play.components.HealthIcon;
import funkin.ui.online.OnlineClient.OnlinePlayer;
import funkin.ui.online.OnlineClient.OnlineRoom;
import funkin.ui.text.AtlasText.AtlasFont;

typedef OnlinePanelContent =
{
  title:String,
  subtitle:String,
  text:String,
  accent:FlxColor,
  ?stats:Array<Array<String>>,
  ?room:OnlineRoom,
  ?chat:Array<String>,
  ?me:Int
}

class OnlinePanel extends FlxSpriteGroup
{
  static inline final PADDING:Float = 16;

  static inline final BODY:Float = 84;

  static inline final TITLE_SCALE:Float = 0.46;

  static inline final CHAT_HEIGHT:Float = 104;

  static inline final CARD_GAP:Float = 6;

  final panelWidth:Float;

  final panelHeight:Float;

  final accent:FlxSprite;

  final title:OnlineAtlasText;

  final subtitle:FlxText;

  final body:FlxText;

  final chat:FlxText;

  var stats:Array<OnlineStat> = [];

  var cards:Array<OnlinePlayerCard> = [];

  var cardHeight:Float = 0;

  var titleKey:String = '';

  var chatKey:String = '';

  public function new(x:Float, y:Float, width:Float, height:Float)
  {
    super();
    panelWidth = width;
    panelHeight = height;
    add(OnlineShapes.roundRect(width, height, 16, 0xD80B0B14));
    accent = OnlineShapes.roundRect(width, 6, 3, FlxColor.WHITE);
    add(accent);
    title = new OnlineAtlasText(PADDING, 16, '', AtlasFont.BOLD, TITLE_SCALE, width - PADDING * 2);
    add(title);
    subtitle = OnlineShapes.text(PADDING, 54, width - PADDING * 2, 14, LEFT, OnlineState.TEXT_DIM);
    add(subtitle);
    add(OnlineShapes.box(PADDING, 76, width - PADDING * 2, 2, 0x33FFFFFF));
    body = OnlineShapes.text(PADDING, BODY + 4, width - PADDING * 2, 17, LEFT, 0xFFE6E6F0);
    add(body);
    chat = OnlineShapes.text(PADDING, 0, width - PADDING * 2, 14, LEFT, 0xFFDDDDFF);
    add(chat);
    this.x = x;
    this.y = y;
  }

  public function show(content:OnlinePanelContent):Void
  {
    accent.color = content.accent;
    fitTitle(content.title);
    setText(subtitle, clip(content.subtitle, Std.int((panelWidth - PADDING * 2) / 8.5)));
    setText(body, content.text);
    showStats(content.stats ?? []);
    showRoom(content.room, content.me ?? -1);
    showChat(content.chat ?? []);
  }

  function fitTitle(next:String):Void
  {
    if (titleKey == next) return;
    titleKey = next;
    final most:Float = panelWidth - PADDING * 2;
    title.maxWidth = 0;
    title.textScale = TITLE_SCALE;
    title.text = next;
    if (title.width > most) title.textScale = Math.max(TITLE_SCALE * 0.68, TITLE_SCALE * most / title.width);
    title.maxWidth = most;
    title.y = y + 32 - title.height / 2;
  }

  static function setText(text:FlxText, next:String):Void
  {
    if (text.text != next) text.text = next;
    text.visible = next.length > 0;
  }

  static function clip(text:String, most:Int):String
  {
    return text.length > most ? text.substr(0, most - 2) + '..' : text;
  }

  function showStats(list:Array<Array<String>>):Void
  {
    if (stats.length != list.length)
    {
      for (stat in stats)
      {
        remove(stat, true);
        stat.destroy();
      }
      final width:Float = (panelWidth - PADDING * 2 - CARD_GAP) / 2;
      stats = [
        for (i in 0...list.length)
        {
          final stat:OnlineStat = new OnlineStat(width, 58);
          add(stat);
          stat;
        }
      ];
    }
    final top:Float = y + BODY + 8 + (body.visible ? body.height + 8 : 0);
    for (i in 0...stats.length)
    {
      stats[i].set(list[i][0], list[i][1]);
      stats[i].x = x + PADDING + (i % 2) * ((panelWidth - PADDING * 2 + CARD_GAP) / 2);
      stats[i].y = top + Std.int(i / 2) * (58 + CARD_GAP);
      stats[i].visible = stats[i].y + 58 <= y + panelHeight - 8;
    }
  }

  function showRoom(room:Null<OnlineRoom>, me:Int):Void
  {
    final slots:Int = room == null ? 0 : Std.int(Math.max(room.maxPlayers, room.players.length));
    final top:Float = BODY + 50;
    final available:Float = panelHeight - top - CHAT_HEIGHT - 12;
    final height:Float = slots == 0 ? 0 : Std.int(Math.min(60, available / slots - CARD_GAP));
    if (slots != cards.length || height != cardHeight)
    {
      for (card in cards)
      {
        remove(card, true);
        card.destroy();
      }
      cardHeight = height;
      cards = [
        for (i in 0...slots)
        {
          final card:OnlinePlayerCard = new OnlinePlayerCard(i, panelWidth - PADDING * 2, height);
          card.x = PADDING;
          card.y = top + i * (height + CARD_GAP);
          add(card);
          card;
        }
      ];
    }
    if (room == null) return;
    for (i in 0...cards.length) cards[i].set(i < room.players.length ? room.players[i] : null, room.state, me);
  }

  function showChat(lines:Array<String>):Void
  {
    if (lines.length == 0)
    {
      chat.visible = false;
      return;
    }
    final all:String = lines.join('\n');
    if (chatKey != all)
    {
      chatKey = all;
      var start:Int = Std.int(Math.max(0, lines.length - 6));
      do
        chat.text = lines.slice(start).join('\n')
      while (chat.height > CHAT_HEIGHT && ++start < lines.length);
    }
    chat.visible = true;
    chat.y = y + panelHeight - 10 - chat.height;
  }

  public function playerPosition(room:Null<OnlineRoom>, id:Int):Null<Float>
  {
    if (room == null) return null;
    for (i in 0...room.players.length)
      if (room.players[i].id == id && i < cards.length) return cards[i].y;
    return null;
  }
}

class OnlineStat extends FlxSpriteGroup
{
  final label:FlxText;

  final value:FlxText;

  public function new(width:Float, height:Float)
  {
    super();
    add(OnlineShapes.roundRect(width, height, 10, 0xFF22223A));
    label = OnlineShapes.text(10, 8, width - 16, 12, LEFT, OnlineState.TEXT_DIM);
    add(label);
    value = OnlineShapes.text(10, 26, width - 16, 22);
    add(value);
  }

  public function set(name:String, amount:String):Void
  {
    if (label.text != name) label.text = name;
    if (value.text != amount) value.text = amount;
  }
}

class OnlinePlayerCard extends FlxSpriteGroup
{
  static final ICONS:Array<String> = ['bf', 'pico', 'dad', 'mom', 'spooky', 'monster', 'senpai', 'tankman'];

  final back:FlxSprite;

  final face:HealthIcon;

  final nameText:FlxText;

  final info:FlxText;

  final badge:OnlineCapsule.OnlineBadge;

  final crown:FlxSprite;

  final ready:FlxSprite;

  final waiting:FlxSprite;

  public function new(index:Int, width:Float, height:Float)
  {
    super();
    back = OnlineShapes.roundRect(width, height, 12, 0xFF22223A);
    add(back);
    face = new HealthIcon(ICONS[index % ICONS.length], 0);
    face.autoUpdate = false;
    face.configure({id: ICONS[index % ICONS.length], scale: height / 160});
    face.x = 2;
    face.y = (height - face.height) * 0.5;
    add(face);
    final left:Float = height + 8;
    nameText = OnlineShapes.text(left, height * 0.12, 0, Std.int(Math.min(18, height * 0.38)));
    add(nameText);
    info = OnlineShapes.text(left, height * 0.56, width - left - 8, Std.int(Math.min(13, height * 0.3)));
    info.wordWrap = false;
    add(info);
    badge = new OnlineCapsule.OnlineBadge('MS', 0, 0);
    add(badge);
    crown = mark('host', height - 20, -6, 24);
    final size:Int = Std.int(height * 0.46);
    ready = mark('ready', width - size - 8, height * 0.1, size);
    waiting = mark('waiting', width - size - 8, height * 0.1, size);
  }

  function mark(name:String, x:Float, y:Float, size:Int):FlxSprite
  {
    final sprite:FlxSprite = new FlxSprite(x, y).loadGraphic(Paths.file('ui/online/$name', 'png').toFlxGraphicAsset());
    sprite.setGraphicSize(size, size);
    sprite.updateHitbox();
    sprite.antialiasing = true;
    sprite.visible = false;
    add(sprite);
    return sprite;
  }

  public function set(player:Null<OnlinePlayer>, state:String, me:Int):Void
  {
    final present:Bool = player != null;
    back.alpha = present ? 1 : 0.45;
    face.visible = present;
    badge.visible = present && player.account == true;
    crown.visible = present && player.host;
    ready.visible = present && state == 'lobby' && (player.host || player.ready);
    waiting.visible = present && state == 'lobby' && !ready.visible;
    if (!present)
    {
      write(nameText, '');
      write(info, 'Waiting for a player...');
      info.color = OnlineState.TEXT_DIM;
      return;
    }
    face.alpha = player.connected ? 1 : 0.4;
    final own:Bool = player.id == me;
    write(nameText, player.name.length > 14 ? player.name.substr(0, 12) + '..' : player.name);
    nameText.color = own ? 0xFFFFE08A : FlxColor.WHITE;
    badge.x = nameText.x + nameText.width + 6;
    badge.y = nameText.y - 1;

    var text:String;
    var color:FlxColor = OnlineState.TEXT_DIM;
    if (!player.connected)
    {
      text = 'Reconnecting...';
      color = OnlineState.BAD;
    }
    else if (state == 'playing')
      text = '${Std.int(player.score)}  ${player.accuracy}%' + (player.finished ? '  done' : '');
    else if (state == 'loading') text = player.loaded ? 'Loaded' : 'Loading...';
    else if (player.host)
    {
      text = 'Host';
      color = OnlineState.WARN;
    }
    else
    {
      text = player.ready ? 'Ready' : 'Not ready';
      if (player.ready) color = OnlineState.GOOD;
    }
    if (player.connected && !player.hasSong) text += '  no song';
    if (player.ping > 0) text += '  ${player.ping}ms';
    write(info, text);
    info.color = color;
  }

  static function write(text:FlxText, next:String):Void
  {
    if (text.text != next) text.text = next;
  }
}
#end
