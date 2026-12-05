package funkin.ui.online;

#if sys
import flixel.FlxG;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.Highscore;
import funkin.data.song.SongRegistry;
import funkin.play.PlayState;
import funkin.play.PlayStatePlaylist;
import funkin.play.song.Song;
import funkin.ui.online.OnlineClient.OnlinePlayer;
import funkin.ui.transition.Transition;

class OnlineMatch
{
  static final SCORE_INTERVAL:Float = 0.5;

  static final HUD_INTERVAL:Float = 0.1;

  static var hudTimer:Float = 0;

  public static var active(default, null):Bool = false;

  static var finishSent:Bool = false;

  static var scoreTimer:Float = 0;

  static var hud:Null<FlxText> = null;

  static var hudOwner:Null<PlayState> = null;

  static var matchId:Int = -1;

  static var goReceived:Bool = false;

  static var goTimer:Float = 0;

  static var loadedSent:Int = -1;

  static var waitingState:Null<PlayState> = null;

  static var lastSongChecked:String = '';

  static var sync:Null<network.SyncState> = null;

  static function closeSync():Void
  {
    sync?.destroy();
    sync = null;
  }

  static function openSync():Void
  {
    closeSync();
    if (!OnlineClient.exists) return;
    sync = new network.SyncState(OnlineClient.instance.network, 'match', 10);
  }

  public static function reset():Void
  {
    closeSync();
    waitingState = null;
    goReceived = false;
    active = false;
    finishSent = false;
    scoreTimer = 0;
    hud = null;
    hudOwner = null;
  }

  public static function handle(type:String, message:Dynamic):Void
  {
    switch (type)
    {
      case 'start':
        matchId = Std.int(message.matchId ?? 0);
        goReceived = false;
        start(message);
      case 'go':
        if (Std.int(message.matchId ?? 0) == matchId)
        {
          goReceived = true;
          goTimer = (message.delay ?? 0) / 1000;
        }
      case 'room':
        checkSong();
      case 'results':
        active = false;
        waitingState = null;
        closeSync();
      default:
    }
  }

  static function start(message:Dynamic):Void
  {
    final client:OnlineClient = OnlineClient.instance;
    final songId:String = message.song;
    final variation:String = message.variation ?? Constants.DEFAULT_VARIATION;
    final difficulty:String = message.difficulty ?? Constants.DEFAULT_DIFFICULTY;
    final song:Null<Song> = SongRegistry.instance.fetchEntry(songId, {variation: variation});
    if (song == null)
    {
      client.chat('I do not have the song "$songId" installed.');
      client.send({type: 'finish', score: 0, accuracy: 0, misses: 0});
      return;
    }

    active = true;
    finishSent = false;
    scoreTimer = 0;
    openSync();
    hud = null;
    hudOwner = null;

    PlayStatePlaylist.isStoryMode = false;
    PlayStatePlaylist.campaignId = null;
    FlxG.sound.music?.stop();

    Transition.openPlayState({
      targetSong: song,
      targetDifficulty: difficulty,
      targetVariation: variation,
      practiceMode: false,
      minimalMode: false,
      botPlayMode: false
    }, {
      transition: LoadingScreen(None, Fade(South)),
      shouldStopMusic: true
    }, false);
  }

  static function checkSong():Void
  {
    final client:OnlineClient = OnlineClient.instance;
    final room = client.room;
    if (room == null || room.song == null)
    {
      lastSongChecked = '';
      return;
    }
    final key:String = '${room.code}:${room.song.song}:${room.song.variation}';
    if (key == lastSongChecked) return;
    lastSongChecked = key;
    final song:Null<Song> = SongRegistry.instance.fetchEntry(room.song.song, {variation: room.song.variation});
    client.send({type: 'song_status', song: room.song.song, has: song != null});
  }

  public static function holdCountdown(state:PlayState):Bool
  {
    if (!active || !OnlineClient.exists) return false;
    if (goReceived && goTimer <= 0) return false;
    waitingState = state;
    if (loadedSent != matchId)
    {
      loadedSent = matchId;
      OnlineClient.instance.send({type: 'loaded', matchId: matchId});
    }
    return true;
  }

  public static function update(state:PlayState, elapsed:Float):Void
  {
    if (!active || !OnlineClient.exists) return;
    final client:OnlineClient = OnlineClient.instance;

    if (waitingState == state)
    {
      if (goReceived)
      {
        goTimer -= elapsed;
        if (goTimer <= 0)
        {
          waitingState = null;
          state.startCountdown();
        }
      }
      if (hud != null) hud.text = goReceived ? 'Get ready!' : 'Waiting for the other players...';
    }

    if (!client.connected) return;

    if (hudOwner != state || hud == null)
    {
      hudOwner = state;
      hud = new FlxText(16, 140, 320, '', 18);
      hud.setFormat(funkin.assets.Paths.font('ui/fonts/VCR OSD Mono'), 18, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
      hud.borderSize = 2;
      hud.cameras = [state.camHUD];
      hud.scrollFactor.set();
      state.add(hud);
    }

    if (waitingState != null || finishSent) return;
    if (sync != null)
    {
      final live:Dynamic = collect(state, 'live');
      sync.set('score', live.score);
      sync.set('accuracy', live.accuracy);
      sync.set('misses', live.misses);
      sync.set('combo', live.combo);
      sync.set('health', state.health);
      sync.update(elapsed);
    }
    scoreTimer += elapsed;
    hudTimer += elapsed;
    if (scoreTimer >= SCORE_INTERVAL)
    {
      scoreTimer = 0;
      client.send(collect(state, 'score'));
    }
    if (hudTimer >= HUD_INTERVAL)
    {
      hudTimer = 0;
      refreshHud(client);
    }
  }

  static function refreshHud(client:OnlineClient):Void
  {
    if (hud == null || client.room == null) return;
    final players:Array<OnlinePlayer> = client.room.players.copy();
    players.sort((a, b) -> b.score > a.score ? 1 : (b.score < a.score ? -1 : 0));
    final lines:Array<String> = ['Room ${client.room.code}'];
    for (index in 0...players.length)
    {
      final player:OnlinePlayer = players[index];
      final marker:String = player.id == client.id ? '>' : ' ';
      final done:String = player.finished ? ' (done)' : '';
      var score:Float = player.score;
      var extra:String = '';
      if (sync != null && player.id != client.id && sync.has(player.id) && !player.finished)
      {
        score = Math.max(score, sync.sample(player.id, 'score', player.score));
        final combo:Int = Std.int(sync.sample(player.id, 'combo', 0));
        final health:Float = sync.sample(player.id, 'health', 1);
        extra = ' x$combo ${Math.round(health / 2 * 100)}%';
      }
      lines.push('$marker${index + 1}. ${player.name}: ${Std.int(score)}$extra$done');
    }
    hud.text = lines.join('\n');
  }

  static function collect(state:PlayState, type:String):Dynamic
  {
    final tallies:Tallies = Highscore.tallies;
    final judged:Int = tallies.totalNotesHit + tallies.missed;
    final accuracy:Float = judged <= 0 ? 100 : Math.round(tallies.totalNotesHit / judged * 10000) / 100;
    return {
      type: type,
      score: Std.int(state.songScore),
      accuracy: accuracy,
      misses: tallies.missed,
      combo: tallies.combo
    };
  }

  public static function finish(state:PlayState):Void
  {
    if (!active || finishSent || !OnlineClient.exists) return;
    finishSent = true;
    OnlineClient.instance.send(collect(state, 'finish'));
  }

  public static function forfeit():Void
  {
    if (!active || !OnlineClient.exists) return;
    if (!finishSent && PlayState.instance != null) finish(PlayState.instance);
    active = false;
  }

  public static function leaveResults():Bool
  {
    if (!OnlineClient.exists || OnlineClient.instance.room == null) return false;
    active = false;
    return true;
  }
}
#end
