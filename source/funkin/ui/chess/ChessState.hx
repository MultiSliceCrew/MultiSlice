package funkin.ui.chess;

import flixel.FlxSprite;
import flixel.addons.display.FlxBackdrop;
import flixel.addons.display.FlxGridOverlay;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxPoint;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.assets.Assets.AssetType;
import funkin.assets.Paths;
import funkin.assets.Paths.AssetPath;
import funkin.audio.FunkinSound;
import funkin.chess.ChessAI;
import funkin.chess.ChessBoard;
import funkin.chess.ChessGame;
import funkin.chess.ChessMove;
import funkin.input.Cursor;
import funkin.ui.MusicBeatState;
import funkin.ui.chess.ChessWidgets.ChessButton;
import funkin.ui.chess.ChessWidgets.ChessCard;
import funkin.ui.chess.ChessWidgets.ChessStyle;
import funkin.ui.freeplay.FreeplayState;
import funkin.ui.transition.Transition;
import funkin.util.input.TouchUtil;
#if sys
import funkin.chess.ChessOnline;
import funkin.ui.online.OnlineClient;
import funkin.ui.online.OnlineTextInput;
#end

enum ChessPage
{
  Main;
  Solo;
  Local;
  Online;
  Rooms;
  Waiting;
  Playing;
}

enum ChessMode
{
  Computer;
  Shared;
  Network;
}

typedef ChessEntry =
{
  var label:String;
  var ?value:Void->String;
  var ?accept:Void->Void;
  var ?change:Int->Void;
  var ?enabled:Bool;
}

typedef ChessStateParams =
{
  var ?online:Bool;
}

class ChessState extends MusicBeatState
{
  static final PANEL_WIDTH:Float = 376;

  static final PANEL_MARGIN:Float = 20;

  static final MENU_TOP:Float = 118;

  static final MENU_STEP:Float = 70;

  static final MENU_HEIGHT:Float = 60;

  static final ACTION_TOP:Float = 520;

  static final ACTION_STEP:Float = 62;

  static final MOVES_TOP:Float = 204;

  static final MOVES_HEIGHT:Float = 214;

  static final MOVE_ROWS:Int = 8;

  static final CLOCKS:Array<Float> = [0, 3, 5, 10, 15, 30];

  static final LEVELS:Array<ChessLevel> = [EASY, NORMAL, HARD];

  static final LEVEL_NAMES:Array<String> = ['Easy', 'Normal', 'Hard'];

  static final COLOR_NAMES:Array<String> = ['White', 'Black', 'Random'];

  static final RESULTS:Map<String, String> = [
    'checkmate' => 'Checkmate',
    'stalemate' => 'Stalemate',
    'repetition' => 'Draw by repetition',
    'fifty' => 'Draw by the 50 move rule',
    'material' => 'Not enough pieces to win',
    'resigned' => 'Resigned',
    'timeout' => 'Out of time',
    'agreed' => 'Draw agreed',
    'left' => 'The other player left'
  ];

  static var lastLevel:Int = 1;

  static var lastColor:Int = 0;

  static var lastClock:Int = 0;

  static var lastOnlineClock:Int = 3;

  static var turnBoard:Bool = false;

  public static function queryAssets(type:AssetType):Array<AssetPath>
  {
    return [];
  }

  final params:ChessStateParams;

  var page:ChessPage = Main;

  var mode:ChessMode = Computer;

  var game:ChessGame = new ChessGame();

  var side:Int = ChessBoard.WHITE;

  var viewSide:Int = ChessBoard.WHITE;

  #if FEATURE_FOXLITE
  var board:Null<ChessBoard3D> = null;
  #end

  var panelX:Float = 0;

  var buttons:FlxTypedSpriteGroup<ChessButton>;

  var entries:Array<ChessEntry> = [];

  var focus:Int = 0;

  var titleText:FlxText;

  var statusText:FlxText;

  var movesBox:FlxSprite;

  var movesText:FlxText;

  var movesSide:FlxText;

  var numbersText:FlxText;

  var topCard:ChessCard;

  var bottomCard:ChessCard;

  var bannerBox:FlxSprite;

  var bannerTitle:FlxText;

  var bannerInfo:FlxText;

  var bannerTime:Float = 0;

  var promotionBox:FlxSpriteGroup;

  var promotionButtons:Array<ChessButton> = [];

  var promotionMoves:Array<ChessMove> = [];

  var promotionFocus:Int = 0;

  var selected:Int = -1;

  var selectedMoves:Array<ChessMove> = [];

  var cursor:Int = -1;

  var usingKeys:Bool = false;

  var onBoard:Bool = false;

  var pressSquare:Int = -1;

  var pressWasSelected:Bool = false;

  var pressX:Float = 0;

  var pressY:Float = 0;

  var draggingPiece:Bool = false;

  var notice:String = '';

  var noticeTime:Float = 0;

  var confirmAction:String = '';

  var confirmTime:Float = 0;

  var leaving:Bool = false;

  var thinker:Null<ChessAI> = null;

  var thinkId:Int = 0;

  var thinkTime:Float = 0;

  var thought:Null<{id:Int, move:ChessMove}> = null;

  #if (target.threaded)
  final thoughts:sys.thread.Deque<{id:Int, move:ChessMove}> = new sys.thread.Deque();
  #end

  #if sys
  var online:Null<ChessOnline> = null;

  var client:Null<OnlineClient> = null;

  var rooms:Array<ChessRoomInfo> = [];

  var wantedConnection:Bool = false;

  var onlineBusy:Bool = false;

  var roomsTimer:Float = 0;
  #end

  var autoPauseBefore:Bool = true;

  final point:FlxPoint = FlxPoint.get();

  public function new(?params:ChessStateParams)
  {
    super();
    this.params = params ?? {};
  }

  override public function create():Void
  {
    super.create();
    persistentUpdate = false;
    persistentDraw = true;
    autoPauseBefore = FlxG.autoPause;
    #if !mobile
    Cursor.show();
    #end

    panelX = FlxG.width - PANEL_WIDTH - PANEL_MARGIN - Math.max(0, funkin.ui.scaling.FullScreenScaleMode.gameNotchSize.x);
    buildBackground();
    buildBoard();
    buildPanel();
    buildBanner();
    buildPromotion();

    FunkinSound.playMusic('ui/main-menu/freaky-menu/freaky-menu', {
      startingVolume: 0,
      overrideExisting: true,
      restartTrack: false,
      persist: true
    });
    FlxG.sound.music?.fadeIn(1.5, 0, 0.45);

    #if sys
    if (params.online == true) openOnline();
    else
    #end
    showPage(Main);
  }

  function buildBackground():Void
  {
    final back:FlxSprite = new FlxSprite().loadGraphic(Paths.image('ui/main-menu/menu-desat').toFlxGraphicAsset());
    back.setGraphicSize(Std.int(Math.max(FlxG.width, FlxG.height * back.frameWidth / Math.max(1, back.frameHeight)) * 1.05));
    back.updateHitbox();
    back.screenCenter();
    back.scrollFactor.set();
    back.color = 0xFF5B5E78;
    add(back);

    final shade:FlxSprite = new FlxSprite().makeGraphic(1, 1, 0x8815151C);
    shade.scale.set(FlxG.width, FlxG.height);
    shade.updateHitbox();
    shade.scrollFactor.set();
    add(shade);

    final grid:FlxBackdrop = new FlxBackdrop(FlxGridOverlay.createGrid(80, 80, 160, 160, true, 0x16FFFFFF, 0x00000000));
    grid.velocity.set(14, 10);
    grid.scrollFactor.set();
    add(grid);
  }

  function buildBoard():Void
  {
    #if FEATURE_FOXLITE
    funkin.play.stage.Stage3D.ensureRenderer();
    final low:Bool = Preferences.useLowQuality;
    final physical:Float = FlxG.height <= 0 ? 1 : FlxG.stage.stageHeight / FlxG.height;
    final quality:Float = low ? 1 : Math.max(1.5, Math.min(2, physical));
    final created:ChessBoard3D = new ChessBoard3D(Std.int(panelX - 8), FlxG.height, quality, FlxG.camera, low ? 16 : 24);
    created.shadows = !low;
    created.addLabels(Paths.font(ChessStyle.FONT));
    created.controls.canStart = startDrag;
    created.sync(game.board);
    created.lookFrom(ChessBoard.WHITE, true);
    board = created;
    add(created);
    #else
    final warning:FlxText = ChessStyle.text(20, FlxG.height / 2 - 20, panelX - 40, 24, CENTER);
    warning.text = '3D is not supported on this platform.';
    add(warning);
    #end
  }

  function buildPanel():Void
  {
    titleText = ChessStyle.text(panelX, 12, PANEL_WIDTH, 52, CENTER, ChessStyle.TEAL, 6);
    add(titleText);
    statusText = ChessStyle.text(panelX - 6, 74, PANEL_WIDTH + 12, 18, CENTER, ChessStyle.PALE);
    add(statusText);

    topCard = new ChessCard(panelX, 108, PANEL_WIDTH);
    bottomCard = new ChessCard(panelX, 426, PANEL_WIDTH);
    movesBox = ChessStyle.box(PANEL_WIDTH, MOVES_HEIGHT, 0xFF26272F);
    movesBox.setPosition(panelX, MOVES_TOP);
    numbersText = ChessStyle.text(panelX + 6, MOVES_TOP + 12, 64, 24, RIGHT, ChessStyle.DIM, 0);
    movesText = ChessStyle.text(panelX + 86, MOVES_TOP + 12, 136, 24, LEFT, FlxColor.WHITE, 0);
    movesSide = ChessStyle.text(panelX + 228, MOVES_TOP + 12, 140, 24, LEFT, ChessStyle.PALE, 0);
    add(topCard);
    add(bottomCard);
    add(movesBox);
    add(numbersText);
    add(movesText);
    add(movesSide);

    buttons = new FlxTypedSpriteGroup<ChessButton>();
    buttons.scrollFactor.set();
    add(buttons);
  }

  function buildBanner():Void
  {
    final width:Float = Math.min(620, panelX - 60);
    bannerBox = ChessStyle.box(width, 96, 0xE626272F, 16, 6, ChessStyle.DEEP);
    bannerBox.setPosition((panelX - 8 - width) / 2, 14);
    bannerTitle = ChessStyle.text(bannerBox.x, bannerBox.y + 12, width, 38, CENTER, ChessStyle.TEAL, 4);
    bannerInfo = ChessStyle.text(bannerBox.x, bannerBox.y + 60, width, 20, CENTER, ChessStyle.PALE);
    add(bannerBox);
    add(bannerTitle);
    add(bannerInfo);
    hideBanner();
  }

  function buildPromotion():Void
  {
    promotionBox = new FlxSpriteGroup();
    promotionBox.scrollFactor.set();
    add(promotionBox);
    promotionBox.visible = false;
  }

  function showBanner(title:String, info:String, seconds:Float):Void
  {
    bannerTitle.text = title.toUpperCase();
    bannerInfo.text = info;
    bannerTime = seconds;
    bannerBox.visible = bannerTitle.visible = bannerInfo.visible = true;
  }

  function hideBanner():Void
  {
    bannerTime = 0;
    bannerBox.visible = bannerTitle.visible = bannerInfo.visible = false;
  }

  function sound(name:String, volume:Float = 0.6):Void
  {
    FunkinSound.playOnce(Paths.sound(name).toFlxSoundAsset(), volume);
  }

  function say(text:String):Void
  {
    notice = text;
    noticeTime = 4;
  }

  function showPage(next:ChessPage):Void
  {
    page = next;
    confirmAction = '';
    final playing:Bool = next == Playing;
    topCard.visible = bottomCard.visible = movesBox.visible = movesText.visible = movesSide.visible = numbersText.visible = playing;
    if (!playing)
    {
      closePromotion();
      hideBanner();
      onBoard = false;
    }
    else
      onBoard = usingKeys;
    #if FEATURE_FOXLITE
    if (board != null)
    {
      board.controls.enabled = playing;
      if (!playing) board.showOff();
    }
    #end
    focus = 0;
    rebuild();
    marks();
  }

  function rebuild():Void
  {
    entries = switch (page)
    {
      case Main: mainEntries();
      case Solo: soloEntries();
      case Local: localEntries();
      case Playing: playEntries();
      #if sys
      case Online: onlineEntries();
      case Rooms: roomEntries();
      case Waiting: waitingEntries();
      #else
      default: mainEntries();
      #end
    };
    titleText.text = switch (page)
    {
      case Solo: 'VS COMPUTER';
      case Local: 'TWO PLAYERS';
      case Online: 'ONLINE';
      case Rooms: 'ROOMS';
      default: 'CHESS';
    };
    titleText.size = titleText.text.length > 8 ? 40 : 52;
    titleText.y = 12 + (52 - titleText.size) / 2;

    while (buttons.members.length > 0)
    {
      final old:Null<ChessButton> = buttons.members[0];
      if (old == null)
      {
        buttons.members.shift();
        continue;
      }
      buttons.remove(old, true);
      old.destroy();
    }
    final playing:Bool = page == Playing;
    final half:Float = (PANEL_WIDTH - 12) / 2;
    for (i in 0...entries.length)
    {
      final entry:ChessEntry = entries[i];
      final button:ChessButton = playing ? new ChessButton(panelX + (i % 2) * (half + 12), ACTION_TOP + Std.int(i / 2) * ACTION_STEP, half, 54, entry.label,
        false, 22) : new ChessButton(panelX, MENU_TOP + i * MENU_STEP, PANEL_WIDTH, MENU_HEIGHT, entry.label, entry.change != null, 26);
      buttons.add(button);
    }
    focus = Std.int(Math.max(0, Math.min(entries.length - 1, focus)));
    refreshButtons();
  }

  function refreshButtons():Void
  {
    for (i in 0...buttons.members.length)
    {
      final button:ChessButton = buttons.members[i];
      final entry:Null<ChessEntry> = entries[i];
      if (button == null || entry == null) continue;
      button.label = confirmAction.length > 0 && confirmAction == entry.label ? 'Sure?' : entry.label;
      if (entry.value != null) button.value = entry.value();
      button.enabled = entry.enabled != false;
      button.focused = i == focus && !onBoard && (usingKeys || page != Playing);
    }
  }

  function mainEntries():Array<ChessEntry>
  {
    final list:Array<ChessEntry> = [
      {label: 'Vs computer', accept: () -> showPage(Solo)},
      {label: 'Two players', accept: () -> showPage(Local)}
    ];
    #if sys
    list.push({label: 'Online', accept: openOnline});
    #end
    list.push({label: 'Back', accept: exit});
    return list;
  }

  static function cycle(value:Int, dir:Int, length:Int):Int
  {
    return (value + dir + length) % length;
  }

  static function clockName(index:Int):String
  {
    return CLOCKS[index] <= 0 ? 'Off' : '${Std.int(CLOCKS[index])} min';
  }

  function colorEntry():ChessEntry
  {
    return {
      label: 'You play',
      value: () -> COLOR_NAMES[lastColor],
      change: dir -> lastColor = cycle(lastColor, dir, COLOR_NAMES.length)
    };
  }

  function clockEntry():ChessEntry
  {
    return {
      label: 'Clock',
      value: () -> clockName(lastClock),
      change: dir -> lastClock = cycle(lastClock, dir, CLOCKS.length)
    };
  }

  function soloEntries():Array<ChessEntry>
  {
    return [
      {label: 'Start', accept: startSolo},
      {
        label: 'Level',
        value: () -> LEVEL_NAMES[lastLevel],
        change: dir -> lastLevel = cycle(lastLevel, dir, LEVELS.length)
      },
      colorEntry(),
      clockEntry(),
      {label: 'Back', accept: back}
    ];
  }

  function localEntries():Array<ChessEntry>
  {
    return [
      {label: 'Start', accept: startLocal},
      clockEntry(),
      {label: 'Turn board', value: () -> turnBoard ? 'On' : 'Off', change: _ -> turnBoard = !turnBoard},
      {label: 'Back', accept: back}
    ];
  }

  function playEntries():Array<ChessEntry>
  {
    final list:Array<ChessEntry> = [];
    if (game.over)
    {
      #if sys
      if (mode == Network)
      {
        final session:Null<ChessOnline> = online;
        if (session != null && session.side >= 0)
        {
          final here:Bool = session.players().length > 1;
          final asked:Bool = session.network.id >= 0 && session.rematchFrom.indexOf(session.network.id) >= 0;
          list.push({
            label: !here ? 'Waiting' : (asked ? 'Asked' : (session.rematchFrom.length > 0 ? 'Accept rematch' : 'Rematch')),
            accept: () -> online?.rematch(),
            enabled: here && !asked
          });
        }
      }
      else
      #end
      list.push({label: 'Play again', accept: again});
    }
    else
    {
      if (mode != Network) list.push({label: 'Undo', accept: undo, enabled: game.records.length > (mode == Computer && side == ChessBoard.BLACK ? 1 : 0)});
      #if sys
      else if (online != null && online.side >= 0)
      {
        final offered:Bool = online.drawFrom >= 0 && online.drawFrom != online.network.id;
        list.push({
          label: offered ? 'Accept draw' : (online.drawFrom >= 0 ? 'Draw offered' : 'Offer draw'),
          accept: () -> online?.offerDraw(),
          enabled: online.drawFrom != online.network.id
        });
        if (offered) list.push({label: 'No draw', accept: () -> online?.declineDraw()});
      }
      #end
      if (mode != Network #if sys || (online != null && online.side >= 0) #end) list.push({label: 'Resign', accept: () -> confirm('Resign', resign)});
    }
    list.push({label: 'Turn view', accept: turnView});
    list.push({label: 'Leave', accept: () -> if (game.over || game.records.length == 0) leaveGame(); else confirm('Leave', leaveGame)});
    return list;
  }

  function confirm(label:String, action:Void->Void):Void
  {
    if (confirmAction == label)
    {
      confirmAction = '';
      action();
      return;
    }
    confirmAction = label;
    confirmTime = 3;
    refreshButtons();
  }

  function pickSide():Int
  {
    return lastColor == 2 ? (FlxG.random.bool() ? ChessBoard.WHITE : ChessBoard.BLACK) : (lastColor == 1 ? ChessBoard.BLACK : ChessBoard.WHITE);
  }

  function startSolo():Void
  {
    side = pickSide();
    begin(Computer, new ChessGame(CLOCKS[lastClock] * 60));
  }

  function startLocal():Void
  {
    side = ChessBoard.WHITE;
    begin(Shared, new ChessGame(CLOCKS[lastClock] * 60));
  }

  function again():Void
  {
    if (mode == Computer)
    {
      side = lastColor == 2 ? side ^ 8 : side;
      begin(Computer, new ChessGame(game.clockSeconds));
    }
    else
      startLocal();
  }

  function begin(next:ChessMode, fresh:ChessGame):Void
  {
    stopThinking();
    mode = next;
    game = fresh;
    viewSide = side;
    deselect();
    closePromotion();
    hideBanner();
    #if FEATURE_FOXLITE
    if (board != null)
    {
      board.sync(game.board, true);
      board.lookFrom(viewSide);
    }
    #end
    cursor = viewSide == ChessBoard.WHITE ? 12 : 52;
    showPage(Playing);
    if (mode == Computer) think();
  }

  function marks():Void
  {
    #if FEATURE_FOXLITE
    if (board == null) return;
    final last:Null<ChessRecord> = game.records[game.records.length - 1];
    board.showLast(last == null ? -1 : last.move.from, last == null ? -1 : last.move.to);
    board.showCheck(game.board.inCheck() ? game.board.kingSquare(game.board.turn) : -1);
    board.showCursor(usingKeys && onBoard && page == Playing ? cursor : -1);
    #end
  }

  function afterMove(move:ChessMove):Void
  {
    deselect();
    closePromotion();
    #if FEATURE_FOXLITE
    board?.sync(game.board, true, move);
    #end
    marks();
    final last:Null<ChessRecord> = game.records[game.records.length - 1];
    if (last != null && last.captured != 0) sound('ui/editors/chart-editor/charting-sounds/note-erase', 0.8);
    else
      sound('ui/loading/stickers/sounds/key-click-${FlxG.random.int(1, 8)}', 0.9);
    if (game.over)
    {
      finish();
      return;
    }
    if (mode == Shared && turnBoard)
    {
      viewSide = game.board.turn;
      #if FEATURE_FOXLITE
      board?.lookFrom(viewSide);
      #end
    }
    rebuild();
    if (mode == Computer) think();
  }

  function finish():Void
  {
    stopThinking();
    deselect();
    closePromotion();
    onBoard = false;
    marks();
    final info:String = RESULTS.get(game.result) ?? 'Game over';
    showBanner(resultTitle(), info, 4);
    sound(game.winner >= 0 && side >= 0 && mode != Shared && game.winner != side ? 'ui/main-menu/cancel-menu' : 'ui/main-menu/confirm-menu', 0.6);
    focus = 0;
    rebuild();
  }

  function resultTitle():String
  {
    if (game.winner < 0) return 'Draw';
    if (mode == Shared || side < 0) return game.winner == ChessBoard.WHITE ? 'White wins' : 'Black wins';
    return game.winner == side ? 'You win!' : 'You lose';
  }

  function undo():Void
  {
    if (game.over || game.records.length == 0) return;
    stopThinking();
    game.undo();
    if (mode == Computer) while (game.records.length > 0 && game.board.turn != side) game.undo();
    if (game.hasClock) for (i in 0...2) game.clocks[i] = Math.max(game.clocks[i], 10);
    deselect();
    closePromotion();
    #if FEATURE_FOXLITE
    board?.sync(game.board, true);
    #end
    marks();
    rebuild();
    if (mode == Computer) think();
  }

  function resign():Void
  {
    if (game.over) return;
    #if sys
    if (mode == Network)
    {
      online?.resign();
      return;
    }
    #end
    game.end(RESIGNED, (mode == Shared ? game.board.turn : side) ^ 8);
    finish();
  }

  function turnView():Void
  {
    viewSide ^= 8;
    #if FEATURE_FOXLITE
    board?.lookFrom(viewSide);
    #end
  }

  function leaveGame():Void
  {
    stopThinking();
    deselect();
    closePromotion();
    #if sys
    if (mode == Network)
    {
      online?.leave();
      showPage(Online);
      return;
    }
    #end
    showPage(mode == Computer ? Solo : Local);
  }

  function stopThinking():Void
  {
    thinkId++;
    final current:Null<ChessAI> = thinker;
    if (current != null) current.cancelled = true;
    thinker = null;
    thought = null;
  }

  function think():Void
  {
    if (mode != Computer || game.over || game.board.turn == side) return;
    stopThinking();
    final id:Int = thinkId;
    final brain:ChessAI = new ChessAI(game.board, LEVELS[lastLevel]);
    thinker = brain;
    thinkTime = 0;
    #if (target.threaded)
    final output:sys.thread.Deque<{id:Int, move:ChessMove}> = thoughts;
    sys.thread.Thread.create(() -> {
      var move:ChessMove = ChessMove.NONE;
      try
      {
        move = brain.think();
      }
      catch (_:Dynamic)
      {
        move = ChessMove.NONE;
      }
      output.add({id: id, move: move});
    });
    #else
    thought = {id: id, move: brain.think(0.3)};
    #end
  }

  function updateThinking(elapsed:Float):Void
  {
    #if (target.threaded)
    var next:Null<{id:Int, move:ChessMove}> = thoughts.pop(false);
    while (next != null)
    {
      if (next.id == thinkId) thought = next;
      next = thoughts.pop(false);
    }
    #end
    if (thinker == null) return;
    thinkTime += elapsed;
    final ready:Null<{id:Int, move:ChessMove}> = thought;
    if (ready == null || ready.id != thinkId || thinkTime < 0.55 || boardBusy()) return;
    thinker = null;
    thought = null;
    if (game.over || game.board.turn == side) return;
    final legal:Array<ChessMove> = game.board.legalMoves();
    if (legal.length == 0) return;
    final move:ChessMove = legal.contains(ready.move) ? ready.move : legal[FlxG.random.int(0, legal.length - 1)];
    if (game.play(move) != null) afterMove(move);
  }

  function boardBusy():Bool
  {
    #if FEATURE_FOXLITE
    return board != null && board.busy;
    #else
    return false;
    #end
  }

  function canMove():Bool
  {
    if (page != Playing || game.over || promotionMoves.length > 0 || subState != null) return false;
    return switch (mode)
    {
      case Shared: true;
      case Computer: game.board.turn == side;
      #if sys
      case Network: online != null && online.myTurn;
      #else
      default: false;
      #end
    };
  }

  function isMine(square:Int):Bool
  {
    if (square < 0) return false;
    final piece:Int = game.board.squares[square];
    return piece != 0 && ChessBoard.colorOf(piece) == game.board.turn;
  }

  function select(square:Int):Void
  {
    selected = square;
    selectedMoves = game.board.legalMoves(square);
    #if FEATURE_FOXLITE
    board?.select(square, [
      for (i in 0...selectedMoves.length) if (selectedMoves[i].promotion == 0 || selectedMoves[i].promotion == ChessBoard.QUEEN) selectedMoves[i].to
    ]);
    #end
  }

  function deselect():Void
  {
    selected = -1;
    selectedMoves = [];
    #if FEATURE_FOXLITE
    board?.select(-1);
    #end
  }

  function movesTo(square:Int):Array<ChessMove>
  {
    return [for (move in selectedMoves) if (move.to == square) move];
  }

  function chooseSquare(square:Int):Void
  {
    if (!canMove()) return;
    if (selected >= 0)
    {
      final options:Array<ChessMove> = movesTo(square);
      if (options.length > 0)
      {
        tryMove(options);
        return;
      }
    }
    if (isMine(square) && square != selected)
    {
      select(square);
      sound('ui/main-menu/scroll-menu', 0.35);
    }
    else
      deselect();
  }

  function tryMove(options:Array<ChessMove>):Void
  {
    if (options.length > 1 && options[0].promotion != 0)
    {
      openPromotion(options);
      return;
    }
    commit(options[0]);
  }

  function commit(move:ChessMove):Void
  {
    #if sys
    if (mode == Network)
    {
      if (online == null || !online.play(move)) deselect();
      return;
    }
    #end
    if (game.play(move) != null) afterMove(move);
    else
      deselect();
  }

  function openPromotion(options:Array<ChessMove>):Void
  {
    closePromotion();
    promotionMoves = options.copy();
    promotionMoves.sort((a, b) -> b.promotion - a.promotion);
    promotionFocus = 0;
    final size:Float = 116;
    final gap:Float = 14;
    final width:Float = promotionMoves.length * size + (promotionMoves.length - 1) * gap;
    final left:Float = (panelX - 8 - width) / 2;
    final top:Float = 300;
    final back:FlxSprite = ChessStyle.box(width + 40, size + 40, 0xF026272F, 20, 6);
    back.setPosition(left - 20, top - 20);
    promotionBox.add(back);
    for (i in 0...promotionMoves.length)
    {
      final x:Float = left + i * (size + gap);
      final button:ChessButton = new ChessButton(x, top, size, size, '', false);
      button.focused = i == 0 && usingKeys;
      promotionBox.add(button);
      promotionButtons.push(button);
      final icon:FlxSprite = ChessStyle.icon(promotionMoves[i].promotion | game.board.turn, 96, 4);
      icon.setPosition(x + (size - 96) / 2, top + 6);
      promotionBox.add(icon);
    }
    promotionBox.visible = true;
    #if FEATURE_FOXLITE
    if (board != null) board.controls.enabled = false;
    #end
  }

  function closePromotion():Void
  {
    if (promotionMoves.length == 0 && promotionButtons.length == 0) return;
    promotionMoves = [];
    promotionButtons = [];
    for (member in promotionBox.members.copy())
    {
      if (member == null) continue;
      promotionBox.remove(member, true);
      member.destroy();
    }
    promotionBox.visible = false;
    #if FEATURE_FOXLITE
    if (board != null) board.controls.enabled = page == Playing;
    #end
  }

  function choosePromotion(index:Int):Void
  {
    final move:Null<ChessMove> = promotionMoves[index];
    if (move == null) return;
    closePromotion();
    commit(move);
  }

  function back():Void
  {
    if (leaving) return;
    if (promotionMoves.length > 0)
    {
      closePromotion();
      deselect();
      return;
    }
    sound('ui/main-menu/cancel-menu', 0.6);
    switch (page)
    {
      case Main:
        exit();
      case Playing:
        if (selected >= 0) deselect();
        else if (game.over || game.records.length == 0) leaveGame();
        else
          confirm('Leave', leaveGame);
      #if sys
      case Online:
        closeOnline();
        if (params.online == true) exit();
        else
          showPage(Main);
      case Rooms:
        showPage(Online);
      case Waiting:
        online?.leave();
        showPage(Online);
      #end
      default:
        showPage(Main);
    }
  }

  function exit():Void
  {
    if (leaving) return;
    leaving = true;
    stopThinking();
    FlxG.sound.music?.fadeOut(0.3, 0);
    #if sys
    closeOnline();
    if (params.online == true)
    {
      Transition.switchState(() -> new funkin.ui.online.OnlineState(), {assetQuery: funkin.ui.online.OnlineState.queryAssets});
      return;
    }
    #end
    final freeplay:FreeplayStateParams = {skipDJIntro: true};
    Transition.switchState(() -> FreeplayState.build(freeplay), {
      assetQuery: FreeplayState.buildAssetQuery.bind(_, freeplay)
    });
  }

  #if sys
  function openOnline():Void
  {
    final active:OnlineClient = OnlineClient.instance;
    client = active;
    if (online == null)
    {
      final session:ChessOnline = new ChessOnline(active.network);
      session.onStart = onlineStart;
      session.onMoves = onlineMoves;
      session.onEnd = onlineEnd;
      session.onNotice = say;
      session.onRoom = onlineRoom;
      online = session;
      active.onMessage.add(onlineMessage);
      FlxG.autoPause = false;
      session.attach();
      if (session.inRoom)
      {
        if (session.game == null) showPage(Waiting);
        return;
      }
    }
    showPage(Online);
    connect();
  }

  function closeOnline():Void
  {
    final session:Null<ChessOnline> = online;
    if (session == null) return;
    if (session.inRoom) session.leave();
    session.detach();
    client?.onMessage.remove(onlineMessage);
    online = null;
    FlxG.autoPause = autoPauseBefore;
  }

  function playerName():String
  {
    if (client == null) return 'Player';
    if (client.name.length > 0) return client.name;
    return client.savedName.length > 0 ? client.savedName : 'Player${FlxG.random.int(1000, 9999)}';
  }

  function connect():Void
  {
    final active:Null<OnlineClient> = client;
    if (active == null || active.status != Disconnected || active.reconnecting) return;
    var host:String = active.savedHost;
    if (host.length == 0)
    {
      active.loadServers();
      final best = active.bestServer();
      if (best == null)
      {
        wantedConnection = true;
        return;
      }
      host = best.url;
    }
    wantedConnection = false;
    active.connect(host, active.savedPort, playerName());
  }

  function onlineStatus():String
  {
    final active:Null<OnlineClient> = client;
    if (active == null) return '';
    if (active.connected) return 'Connected as ${active.name}';
    if (active.waking) return 'The server is waking up, ${Std.int(active.wakingFor)}s...';
    if (active.status == Connecting) return 'Connecting...';
    if (active.reconnecting) return 'Connection lost, trying again...';
    if (wantedConnection) return active.servers.checking ? 'Looking for a server...' : 'No server found. Set one in the Online menu.';
    return 'Not connected';
  }

  function onlineMessage(message:Dynamic):Void
  {
    if (leaving) return;
    switch (Std.string(message.type))
    {
      case 'error':
        say(Std.string(message.message));
      case 'servers':
        if (wantedConnection && page == Online) connect();
      case 'kicked':
        online?.clear();
        say('You were removed from the room');
        if (page == Waiting || (page == Playing && mode == Network)) showPage(Online);
        return;
      case 'welcome':
        if (message.resumed != true && (page == Waiting || (page == Playing && mode == Network && !game.over)))
        {
          online?.clear();
          say('The room was lost');
          showPage(Online);
          return;
        }
      default:
    }
    if (page == Online || page == Rooms) rebuild();
  }

  function onlineEntries():Array<ChessEntry>
  {
    final ready:Bool = client != null && client.connected && !onlineBusy;
    final list:Array<ChessEntry> = [];
    if (client != null && !client.connected)
    {
      list.push({label: 'Connect', accept: connect, enabled: client.status == Disconnected && !client.reconnecting});
      list.push({label: 'Online menu', accept: goToOnlineMenu});
    }
    else
    {
      list.push({label: 'Quick match', accept: () -> enter((session, done) -> session.quick('${playerName()} chess', done)), enabled: ready});
      list.push({label: 'Create room', accept: () -> enter((session, done) -> session.create('${playerName()} chess', false, null, done)), enabled: ready});
      list.push({label: 'Private room', accept: () -> enter((session, done) -> session.create('${playerName()} chess', true, null, done)), enabled: ready});
      list.push({label: 'Rooms', accept: openRooms, enabled: ready});
      list.push({label: 'Enter code', accept: askCode, enabled: ready});
      list.push({
        label: 'Clock',
        value: () -> clockName(lastOnlineClock),
        change: dir -> lastOnlineClock = cycle(lastOnlineClock, dir, CLOCKS.length)
      });
      list.push(colorEntry());
    }
    list.push({label: 'Back', accept: back});
    return list;
  }

  function goToOnlineMenu():Void
  {
    if (leaving) return;
    leaving = true;
    closeOnline();
    Transition.switchState(() -> new funkin.ui.online.OnlineState(), {assetQuery: funkin.ui.online.OnlineState.queryAssets});
  }

  function enter(action:ChessOnline->(Null<String>->Void)->Void):Void
  {
    final session:Null<ChessOnline> = online;
    if (session == null || onlineBusy) return;
    onlineBusy = true;
    session.minutes = CLOCKS[lastOnlineClock];
    session.hostColor = lastColor == 2 ? -1 : (lastColor == 1 ? ChessBoard.BLACK : ChessBoard.WHITE);
    rebuild();
    action(session, error -> {
      onlineBusy = false;
      if (leaving || online != session) return;
      if (error != null)
      {
        say(error);
        sound('ui/main-menu/cancel-menu', 0.6);
        if (page == Online || page == Rooms) rebuild();
        return;
      }
      if (page != Playing) showPage(Waiting);
    });
  }

  function askCode():Void
  {
    openSubState(new OnlineTextInput('Room code', '', code -> {
      if (code == null || StringTools.trim(code).length == 0) return;
      enter((session, done) -> session.join(cast code, null, false, done));
    }, 12, false, ~/[A-Za-z0-9]/));
  }

  function askPassword(id:String):Void
  {
    openSubState(new OnlineTextInput('Password', '', password -> {
      if (password == null) return;
      enter((session, done) -> session.join(id, password, false, done));
    }, 32, true));
  }

  function openRooms():Void
  {
    rooms = [];
    showPage(Rooms);
    refreshRooms();
  }

  function refreshRooms():Void
  {
    roomsTimer = 5;
    online?.list(list -> {
      rooms = list;
      if (page == Rooms && !leaving) rebuild();
    });
  }

  function roomEntries():Array<ChessEntry>
  {
    final list:Array<ChessEntry> = [];
    for (room in rooms.slice(0, 7))
    {
      final full:Bool = room.players > 1;
      list.push({
        label: '${room.host.length > 0 ? room.host : room.name} ${room.minutes > 0 ? '${Std.int(room.minutes)}m' : ''}${full ? ' (watch)' : ''}${room.locked ? ' *' : ''}',
        accept: () -> if (room.locked) askPassword(room.id); else enter((session, done) -> session.join(room.id, null, full, done)),
        enabled: !onlineBusy
      });
    }
    list.push({label: 'Back', accept: back});
    return list;
  }

  function waitingEntries():Array<ChessEntry>
  {
    return [
      {
        label: 'Copy code',
        accept: () -> {
          final room = online?.room;
          if (room == null) return;
          lime.system.Clipboard.text = room.id;
          say('Code copied');
        }
      },
      {label: 'Leave', accept: back}
    ];
  }

  function onlineStart():Void
  {
    final session:Null<ChessOnline> = online;
    if (session == null || session.game == null || leaving) return;
    if (subState != null) closeSubState();
    side = session.side;
    mode = Network;
    stopThinking();
    game = cast session.game;
    viewSide = side < 0 ? ChessBoard.WHITE : side;
    deselect();
    closePromotion();
    hideBanner();
    noticeTime = 0;
    #if FEATURE_FOXLITE
    if (board != null)
    {
      board.sync(game.board, true);
      board.lookFrom(viewSide);
    }
    #end
    cursor = viewSide == ChessBoard.WHITE ? 12 : 52;
    showPage(Playing);
    sound('ui/main-menu/confirm-menu', 0.5);
  }

  function onlineMoves(moves:Array<ChessMove>):Void
  {
    if (online == null || online.game != game || moves.length == 0 || leaving) return;
    final keep:Int = selected;
    afterMove(moves[moves.length - 1]);
    if (keep >= 0 && canMove() && isMine(keep)) select(keep);
  }

  function onlineEnd():Void
  {
    if (online == null || online.game != game || leaving || page != Playing) return;
    finish();
  }

  function onlineRoom():Void
  {
    if (leaving || online == null) return;
    if (page == Playing && mode == Network || page == Waiting) rebuild();
  }
  #end

  function statusLine():String
  {
    if (noticeTime > 0) return notice;
    switch (page)
    {
      case Main:
        return 'Pick how you want to play';
      case Solo:
        return 'Play against the computer';
      case Local:
        return 'Two people on the same device';
      #if sys
      case Online:
        return onlineBusy ? 'Please wait...' : onlineStatus();
      case Rooms:
        return rooms.length == 0 ? 'No chess rooms right now' : 'Pick a room';
      case Waiting:
        final room = online?.room;
        return room == null ? 'Waiting...' : 'Waiting for a player - code ${room.id}';
      #end
      default:
    }
    if (game.over) return game.winner < 0 ? RESULTS.get(game.result) ?? '' : '${resultTitle()} - ${RESULTS.get(game.result) ?? ''}';
    return (game.board.inCheck() ? 'Check! ' : '') + turnLine();
  }

  function turnLine():String
  {
    final white:Bool = game.board.turn == ChessBoard.WHITE;
    if (mode == Computer) return game.board.turn == side ? 'Your turn' : 'The computer is thinking...';
    #if sys
    if (mode == Network && online != null)
    {
      if (client != null && !client.connected) return 'Connection lost, trying again...';
      if (online.opponentAway) return 'The other player lost the connection';
      if (side >= 0) return online.myTurn ? 'Your turn' : 'Waiting for ${online.names[game.board.turn >> 3]}';
      return '${online.names[game.board.turn >> 3]} to move';
    }
    #end
    return white ? 'White to move' : 'Black to move';
  }

  function nameOf(color:Int):String
  {
    #if sys
    if (mode == Network && online != null) return online.names[color >> 3];
    #end
    if (mode == Computer) return color == side ? 'You' : 'Computer (${LEVEL_NAMES[lastLevel]})';
    return color == ChessBoard.WHITE ? 'White' : 'Black';
  }

  function refreshCards():Void
  {
    final lead:Int = game.materialLead();
    for (card in [topCard, bottomCard])
    {
      final color:Int = card == bottomCard ? viewSide : viewSide ^ 8;
      final time:Float = game.clocks[color >> 3];
      card.show(nameOf(color), game.hasClock ? ChessStyle.clock(time) : '', game.hasClock && time < 20, !game.over && game.board.turn == color,
        game.capturedBy(color), color ^ 8, color == ChessBoard.WHITE ? lead : -lead);
    }
    final total:Int = Std.int((game.records.length + 1) / 2);
    final first:Int = Std.int(Math.max(0, total - MOVE_ROWS));
    final numbers:Array<String> = [];
    final left:Array<String> = [];
    final right:Array<String> = [];
    for (row in first...total)
    {
      numbers.push('${row + 1}.');
      left.push(game.records[row * 2].san);
      final reply:Null<ChessRecord> = game.records[row * 2 + 1];
      right.push(reply == null ? '' : reply.san);
    }
    setText(numbersText, numbers.join('\n'));
    setText(movesText, left.join('\n'));
    setText(movesSide, right.join('\n'));
  }

  static function setText(target:FlxText, value:String):Void
  {
    if (target.text != value) target.text = value;
  }

  override public function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (leaving) return;

    if (noticeTime > 0) noticeTime -= elapsed;
    if (bannerTime > 0)
    {
      bannerTime -= elapsed;
      if (bannerTime <= 0) hideBanner();
    }
    if (confirmAction.length > 0)
    {
      confirmTime -= elapsed;
      if (confirmTime <= 0)
      {
        confirmAction = '';
        refreshButtons();
      }
    }
    #if FEATURE_FOXLITE
    if (board != null && page != Playing) board.controls.rotate(elapsed * 9, 0);
    #end
    #if sys
    if (page == Playing && mode == Network) online?.update(elapsed);
    if (page == Rooms)
    {
      roomsTimer -= elapsed;
      if (roomsTimer <= 0) refreshRooms();
    }
    #end
    if (page == Playing)
    {
      if (mode != Network) updateClock(elapsed);
      if (mode == Computer) updateThinking(elapsed);
      refreshCards();
    }
    setText(statusText, statusLine());
    if (subState != null) return;
    handlePointer();
    handleKeys();
  }

  function updateClock(elapsed:Float):Void
  {
    if (!game.tick(elapsed)) return;
    game.flag(game.board.turn);
    finish();
  }

  function dropPress():Void
  {
    if (pressSquare < 0) return;
    pressSquare = -1;
    draggingPiece = false;
    #if FEATURE_FOXLITE
    board?.release();
    board?.showCursor(-1);
    #end
  }

  function startDrag(x:Float, y:Float):Bool
  {
    dropPress();
    if (page != Playing || promotionMoves.length > 0 || x >= panelX - 8) return false;
    #if FEATURE_FOXLITE
    if (board == null || !canMove() || board.busy) return true;
    final square:Int = board.squareAt(x, y);
    if (selected >= 0 && targetAt(x, y) >= 0) return false;
    if (!isMine(square)) return true;
    pressSquare = square;
    pressWasSelected = selected == square;
    pressX = x;
    pressY = y;
    draggingPiece = false;
    if (!pressWasSelected) select(square);
    return false;
    #else
    return true;
    #end
  }

  #if FEATURE_FOXLITE
  function targetAt(x:Float, y:Float):Int
  {
    if (board == null) return -1;
    for (pieces in [true, false])
    {
      final square:Int = board.squareAt(x, y, pieces);
      if (square >= 0 && movesTo(square).length > 0) return square;
    }
    return -1;
  }
  #end

  function handlePointer():Void
  {
    final touch = TouchUtil.touch;
    if (touch == null)
    {
      dropPress();
      return;
    }
    touch.getViewPosition(FlxG.camera, point);
    final x:Float = point.x;
    final y:Float = point.y;
    #if !mobile
    if (FlxG.mouse.justMoved && page != Playing)
    {
      for (i in 0...buttons.members.length)
      {
        if (!buttons.members[i].contains(x, y) || focus == i) continue;
        focus = i;
        usingKeys = false;
        refreshButtons();
      }
    }
    #end
    if (TouchUtil.justPressed && usingKeys)
    {
      usingKeys = false;
      onBoard = false;
      marks();
      refreshButtons();
    }

    #if FEATURE_FOXLITE
    if (pressSquare >= 0 && board != null)
    {
      if (!canMove() || !isMine(pressSquare)) dropPress();
      else if (TouchUtil.pressed)
      {
        if (!draggingPiece && Math.abs(x - pressX) + Math.abs(y - pressY) > 18) draggingPiece = true;
        if (draggingPiece)
        {
          board.drag(pressSquare, x, y);
          final over:Int = board.squareAt(x, y, false);
          board.showCursor(movesTo(over).length > 0 ? over : -1);
        }
        return;
      }
      else
      {
        final dragged:Bool = draggingPiece;
        final repeated:Bool = pressWasSelected;
        pressSquare = -1;
        draggingPiece = false;
        board.showCursor(-1);
        if (dragged)
        {
          final options:Array<ChessMove> = movesTo(board.squareAt(x, y, false));
          if (options.length > 0) tryMove(options);
          else
            board.release();
        }
        else if (repeated) deselect();
        else
          sound('ui/main-menu/scroll-menu', 0.35);
        return;
      }
    }
    #end

    if (!TouchUtil.pressAction()) return;

    if (promotionMoves.length > 0)
    {
      for (i in 0...promotionButtons.length)
      {
        if (!promotionButtons[i].contains(x, y)) continue;
        choosePromotion(i);
        return;
      }
      closePromotion();
      deselect();
      #if FEATURE_FOXLITE
      board?.release();
      #end
      return;
    }

    for (i in 0...buttons.members.length)
    {
      final button:ChessButton = buttons.members[i];
      if (!button.contains(x, y) || !button.enabled) continue;
      focus = i;
      final entry:ChessEntry = entries[i];
      if (entry.change != null) change(x < button.x + button.hitWidth * 0.45 ? -1 : 1);
      else
        accept();
      return;
    }

    if (page != Playing) return;
    if (bannerBox.visible && x < panelX && y < 130)
    {
      hideBanner();
      return;
    }
    #if FEATURE_FOXLITE
    if (board == null || x >= panelX - 8 || !canMove()) return;
    final target:Int = selected >= 0 ? targetAt(x, y) : -1;
    if (target >= 0) chooseSquare(target);
    else if (selected >= 0) deselect();
    #end
  }

  function accept():Void
  {
    final entry:Null<ChessEntry> = entries[focus];
    if (entry == null || entry.enabled == false) return;
    if (entry.accept == null)
    {
      change(1);
      return;
    }
    if (entry.accept != back && entry.accept != exit) sound('ui/main-menu/scroll-menu', 0.6);
    entry.accept();
  }

  function change(dir:Int):Void
  {
    final entry:Null<ChessEntry> = entries[focus];
    if (entry == null || entry.change == null) return;
    entry.change(dir);
    sound('ui/main-menu/scroll-menu', 0.5);
    refreshButtons();
  }

  function handleKeys():Void
  {
    final up:Bool = controls.UI_UP_P;
    final down:Bool = controls.UI_DOWN_P;
    final left:Bool = controls.UI_LEFT_P;
    final right:Bool = controls.UI_RIGHT_P;
    final confirmKey:Bool = controls.ACCEPT_P;
    if (up || down || left || right || (confirmKey && !usingKeys))
    {
      if (!usingKeys)
      {
        usingKeys = true;
        if (page == Playing && !game.over) onBoard = true;
        marks();
        refreshButtons();
        if (page == Playing) return;
      }
    }
    if (controls.BACK_P #if android || FlxG.android.justReleased.BACK #end)
    {
      back();
      return;
    }
    if (promotionMoves.length > 0)
    {
      if (left || right)
      {
        promotionFocus = cycle(promotionFocus, left ? -1 : 1, promotionMoves.length);
        for (i in 0...promotionButtons.length) promotionButtons[i].focused = i == promotionFocus;
        sound('ui/main-menu/scroll-menu', 0.5);
      }
      if (confirmKey) choosePromotion(promotionFocus);
      return;
    }
    if (page == Playing && onBoard)
    {
      moveCursor(right ? 1 : (left ? -1 : 0), up ? 1 : (down ? -1 : 0));
      if (confirmKey) chooseSquare(cursor);
      return;
    }
    if (page == Playing)
    {
      if (left && focus % 2 == 0 && !game.over)
      {
        onBoard = true;
        marks();
        refreshButtons();
        return;
      }
      var next:Int = focus + (right && focus % 2 == 0 ? 1 : 0) - (left && focus % 2 == 1 ? 1 : 0) + (down ? 2 : 0) - (up ? 2 : 0);
      if (next >= entries.length && down) next = entries.length - 1;
      if (next != focus && next >= 0 && next < entries.length)
      {
        focus = next;
        sound('ui/main-menu/scroll-menu', 0.5);
        refreshButtons();
      }
    }
    else
    {
      if (up || down)
      {
        focus = cycle(focus, up ? -1 : 1, entries.length);
        sound('ui/main-menu/scroll-menu', 0.5);
        refreshButtons();
      }
      if (left || right) change(left ? -1 : 1);
    }
    if (confirmKey) accept();
  }

  function moveCursor(dx:Int, dy:Int):Void
  {
    if (dx == 0 && dy == 0) return;
    final flip:Int = viewSide == ChessBoard.WHITE ? 1 : -1;
    final file:Int = ChessBoard.fileOf(cursor) + dx * flip;
    final rank:Int = ChessBoard.rankOf(cursor) + dy * flip;
    if (file < 0 || file > 7)
    {
      if (dx <= 0) return;
      onBoard = false;
      focus = 0;
      marks();
      refreshButtons();
      return;
    }
    if (rank < 0 || rank > 7) return;
    cursor = rank * 8 + file;
    marks();
  }

  override public function destroy():Void
  {
    stopThinking();
    #if sys
    closeOnline();
    #end
    FlxG.autoPause = autoPauseBefore;
    super.destroy();
    point.put();
  }
}
