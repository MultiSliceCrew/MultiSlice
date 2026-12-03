package funkin.ui.music;

#if FEATURE_SPOTIFY
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.graphics.FlxGraphic;
import flixel.group.FlxGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import funkin.assets.Assets;
import funkin.assets.Paths;
import funkin.audio.FunkinSound;
import funkin.audio.SpotifyPlayer;
import funkin.ui.transition.Transition;
import funkin.util.TouchUtil;
import spotify.Spotify;
import spotify.Spotify.SpotifyPlayOptions;
import spotify.SpotifyTypes;

typedef MusicMenuEntry =
{
  var label:String;
  var detail:String;
  var playlist:Null<SpotifyPlaylist>;
}

class MusicMenuState extends MusicBeatState
{
  static final GREEN:FlxColor = 0xFF1DB954;
  static final GRAY:FlxColor = 0xFFB3B3B3;
  static final PANEL:FlxColor = 0xCC121212;
  static final FONT:String = 'ui/fonts/VCR OSD Mono';
  static final VISIBLE_ROWS:Int = 11;
  static final ROW_HEIGHT:Float = 42;
  static final LIST_X:Float = 50;
  static final LIST_Y:Float = 140;
  static final PLAYER_X:Float = 700;
  static final ART_SIZE:Int = 260;
  static final POLL_SECONDS:Float = 2;

  final spotify:Spotify = SpotifyPlayer.instance;

  var titleText:FlxText;
  var userText:FlxText;
  var statusText:FlxText;
  var hintText:FlxText;

  var loginGroup:FlxGroup;
  var loginInfo:FlxText;
  var loginButton:MusicButton;

  var libraryGroup:FlxGroup;
  var rows:Array<FlxText> = [];
  var entries:Array<MusicMenuEntry> = [];
  var selected:Int = 0;
  var scroll:Int = 0;

  var art:FlxSprite;
  var artGraphic:Null<FlxGraphic> = null;
  var artUrl:Null<String> = null;
  var trackText:FlxText;
  var artistText:FlxText;
  var albumText:FlxText;
  var timeText:FlxText;
  var deviceText:FlxText;
  var progressBack:FlxSprite;
  var progressFill:FlxSprite;
  var prevButton:MusicButton;
  var playButton:MusicButton;
  var nextButton:MusicButton;
  var shuffleButton:MusicButton;
  var repeatButton:MusicButton;
  var devicesButton:MusicButton;
  var logoutButton:MusicButton;

  var deviceGroup:FlxGroup;
  var deviceRows:Array<FlxText> = [];
  var devices:Array<SpotifyDevice> = [];
  var deviceSelected:Int = 0;
  var showingDevices:Bool = false;

  var playback:Null<SpotifyPlayback> = null;
  var pollTimer:Float = 0;
  var polling:Bool = false;
  var loadingLibrary:Bool = false;
  var libraryLoaded:Bool = false;
  var wasLoggedIn:Bool = false;
  var pausedGameMusic:Bool = false;
  var leaving:Bool = false;

  public static function queryAssets(type:AssetType):Array<AssetPath>
  {
    return switch (type)
    {
      case IMAGE: [Paths.image('ui/main-menu/menu-bg')];
      default: [];
    };
  }

  override function create():Void
  {
    super.create();

    final bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('ui/main-menu/menu-bg').toFlxGraphicAsset());
    bg.setGraphicSize(Std.int(FlxG.width * 1.1));
    bg.updateHitbox();
    bg.screenCenter();
    bg.color = 0xFF1E3A28;
    add(bg);

    final shade:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0x99000000);
    add(shade);

    titleText = makeText(LIST_X, 40, 0, Translations.get('music.title', null, 'MUSIC'), 48, GREEN);
    add(titleText);
    userText = makeText(FlxG.width - 650, 54, 600, '', 24, GRAY, RIGHT);
    add(userText);

    buildLogin();
    buildLibrary();
    buildDevices();

    statusText = makeText(LIST_X, FlxG.height - 92, FlxG.width - LIST_X * 2, '', 22, FlxColor.WHITE);
    add(statusText);
    hintText = makeText(LIST_X, FlxG.height - 52, FlxG.width - LIST_X * 2, '', 18, GRAY);
    add(hintText);

    spotify.onLogin = onLogin;
    spotify.onLoginFailed = message -> setStatus(Translations.get('music.loginFailed', null, 'Login failed: ') + message, 0xFFFF5A5F);
    spotify.onLogout = refreshView;

    if (FlxG.sound.music != null && FlxG.sound.music.playing)
    {
      FlxG.sound.music.pause();
      pausedGameMusic = true;
    }

    refreshView();
    if (spotify.loggedIn && spotify.user == null) spotify.fetchUser(_ -> updateUserText());
  }

  function makeText(x:Float, y:Float, width:Float, text:String, size:Int, color:FlxColor, align:FlxTextAlign = LEFT):FlxText
  {
    final result:FlxText = new FlxText(x, y, width, text);
    result.setFormat(Paths.font(FONT), size, color, align, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
    result.borderSize = 2;
    return result;
  }

  function makeButton(x:Float, y:Float, text:String, size:Int = 24):MusicButton
  {
    return new MusicButton(x, y, text, makeText(0, 0, 0, '', size, FlxColor.WHITE));
  }

  function buildLogin():Void
  {
    loginGroup = new FlxGroup();
    add(loginGroup);
    loginInfo = makeText(LIST_X, 180, FlxG.width - LIST_X * 2, '', 28, FlxColor.WHITE, CENTER);
    loginGroup.add(loginInfo);
    loginButton = makeButton(0, 420, Translations.get('music.login', null, 'LOG IN WITH SPOTIFY'), 32);
    loginButton.fill = GREEN;
    loginButton.label.color = FlxColor.BLACK;
    loginGroup.add(loginButton);
  }

  function buildLibrary():Void
  {
    libraryGroup = new FlxGroup();
    add(libraryGroup);

    final listPanel:FlxSprite = new FlxSprite(LIST_X - 14, LIST_Y - 14).makeGraphic(Std.int(PLAYER_X - LIST_X - 30), Std.int(ROW_HEIGHT * VISIBLE_ROWS + 22), PANEL);
    libraryGroup.add(listPanel);
    for (i in 0...VISIBLE_ROWS)
    {
      final row:FlxText = makeText(LIST_X, LIST_Y + i * ROW_HEIGHT, PLAYER_X - LIST_X - 60, '', 26, FlxColor.WHITE);
      row.wordWrap = false;
      rows.push(row);
      libraryGroup.add(row);
    }

    art = new FlxSprite(PLAYER_X, LIST_Y).makeGraphic(ART_SIZE, ART_SIZE, 0xFF282828);
    libraryGroup.add(art);
    trackText = makeText(PLAYER_X + ART_SIZE + 20, LIST_Y, FlxG.width - PLAYER_X - ART_SIZE - 60, '', 30, FlxColor.WHITE);
    libraryGroup.add(trackText);
    artistText = makeText(PLAYER_X + ART_SIZE + 20, LIST_Y + 90, FlxG.width - PLAYER_X - ART_SIZE - 60, '', 22, GRAY);
    libraryGroup.add(artistText);
    albumText = makeText(PLAYER_X + ART_SIZE + 20, LIST_Y + 160, FlxG.width - PLAYER_X - ART_SIZE - 60, '', 18, GRAY);
    libraryGroup.add(albumText);

    final barY:Float = LIST_Y + ART_SIZE + 24;
    final barWidth:Int = Std.int(FlxG.width - PLAYER_X - 50);
    progressBack = new FlxSprite(PLAYER_X, barY).makeGraphic(barWidth, 8, 0xFF4D4D4D);
    libraryGroup.add(progressBack);
    progressFill = new FlxSprite(PLAYER_X, barY).makeGraphic(barWidth, 8, GREEN);
    progressFill.origin.set(0, 0);
    libraryGroup.add(progressFill);
    timeText = makeText(PLAYER_X, barY + 14, barWidth, '', 20, GRAY, RIGHT);
    libraryGroup.add(timeText);

    final buttonY:Float = barY + 50;
    prevButton = makeButton(PLAYER_X, buttonY, '<<', 30);
    playButton = makeButton(PLAYER_X + 90, buttonY, Translations.get('music.play', null, 'PLAY'), 30);
    nextButton = makeButton(PLAYER_X + 250, buttonY, '>>', 30);
    shuffleButton = makeButton(PLAYER_X, buttonY + 60, Translations.get('music.shuffle', null, 'SHUFFLE'), 22);
    repeatButton = makeButton(PLAYER_X + 150, buttonY + 60, Translations.get('music.repeat', null, 'REPEAT'), 22);
    devicesButton = makeButton(PLAYER_X + 300, buttonY + 60, Translations.get('music.devices', null, 'DEVICES'), 22);
    logoutButton = makeButton(FlxG.width - 200, 96, Translations.get('music.logout', null, 'LOG OUT'), 18);
    for (button in [prevButton, playButton, nextButton, shuffleButton, repeatButton, devicesButton, logoutButton])
      libraryGroup.add(button);

    deviceText = makeText(PLAYER_X, buttonY + 110, FlxG.width - PLAYER_X - 50, '', 18, GRAY);
    libraryGroup.add(deviceText);
  }

  function buildDevices():Void
  {
    deviceGroup = new FlxGroup();
    final panel:FlxSprite = new FlxSprite(200, 140).makeGraphic(FlxG.width - 400, 400, 0xF0121212);
    deviceGroup.add(panel);
    deviceGroup.add(makeText(230, 160, FlxG.width - 460, Translations.get('music.pickDevice', null, 'Play on which device?'), 30, GREEN));
    for (i in 0...7)
    {
      final row:FlxText = makeText(230, 220 + i * 42, FlxG.width - 460, '', 26, FlxColor.WHITE);
      deviceRows.push(row);
      deviceGroup.add(row);
    }
    deviceGroup.visible = false;
    add(deviceGroup);
  }

  function refreshView():Void
  {
    final loggedIn:Bool = spotify.loggedIn;
    loginGroup.visible = !loggedIn;
    libraryGroup.visible = loggedIn;
    if (!loggedIn)
    {
      showDevices(false);
      libraryLoaded = false;
      entries = [];
      playback = null;
      loginInfo.text = spotify.loggingIn ? Translations.get('music.waiting', null,
        'Finish logging in on the browser page that opened, then come back here.') : Translations.get('music.loginInfo', null,
          'Play your Spotify music while you use the game.\nThe music plays through the Spotify app on any of your devices.\nControlling playback needs Spotify Premium.');
      loginButton.text = spotify.loggingIn ? Translations.get('music.cancel', null, 'CANCEL') : Translations.get('music.login', null, 'LOG IN WITH SPOTIFY');
      loginButton.screenCenterX();
      hintText.text = Translations.get('music.hintLogin', null, 'ACCEPT: log in   BACK: leave');
    }
    else
    {
      hintText.text = Translations.get('music.hintPlayer', null, 'ACCEPT: play   LEFT/RIGHT: previous/next   SPACE: pause   S: shuffle   R: repeat   D: devices   BACK: leave');
      if (!libraryLoaded && !loadingLibrary) loadLibrary();
    }
    wasLoggedIn = loggedIn;
    updateUserText();
  }

  function updateUserText():Void
  {
    final user:Null<SpotifyUser> = spotify.user;
    userText.text = user == null ? '' : user.name + (user.product == 'premium' ? '' : ' (' + user.product + ')');
  }

  function onLogin(user:Null<SpotifyUser>):Void
  {
    setStatus(Translations.get('music.loggedIn', null, 'Logged in to Spotify'), GREEN);
    refreshView();
    pollTimer = 0;
  }

  function setStatus(text:String, color:FlxColor = FlxColor.WHITE):Void
  {
    statusText.text = text;
    statusText.color = color;
  }

  function showError(error:Null<SpotifyError>):Void
  {
    if (error == null) return;
    final message:String = switch (error.reason)
    {
      case 'PREMIUM_REQUIRED': Translations.get('music.premium', null, 'Spotify Premium is needed to control playback.');
      case 'NO_ACTIVE_DEVICE': Translations.get('music.noDevice', null, 'Open Spotify on one of your devices, or pick one in DEVICES.');
      case 'RATE_LIMITED': Translations.get('music.rateLimited', null, 'Spotify is busy, try again in a moment.');
      default: error.message;
    };
    setStatus(message, 0xFFFF5A5F);
  }

  function loadLibrary():Void
  {
    loadingLibrary = true;
    entries = [
      {
        label: Translations.get('music.liked', null, 'Liked Songs'),
        detail: '',
        playlist: null
      }
    ];
    renderRows();
    setStatus(Translations.get('music.loading', null, 'Loading your playlists...'));
    loadPlaylists(0);
  }

  function loadPlaylists(offset:Int):Void
  {
    spotify.getPlaylists(offset, 50, function(page, error)
    {
      if (leaving) return;
      if (page == null)
      {
        loadingLibrary = false;
        showError(error);
        return;
      }
      for (playlist in page.items)
        entries.push({label: playlist.name, detail: playlist.trackCount > 0 ? Std.string(playlist.trackCount) : '', playlist: playlist});
      renderRows();
      if (page.next && entries.length < 300)
      {
        loadPlaylists(offset + page.items.length);
        return;
      }
      loadingLibrary = false;
      libraryLoaded = true;
      setStatus('');
    });
  }

  function renderRows():Void
  {
    if (selected >= entries.length) selected = entries.length - 1;
    if (selected < 0) selected = 0;
    if (selected < scroll) scroll = selected;
    if (selected >= scroll + VISIBLE_ROWS) scroll = selected - VISIBLE_ROWS + 1;
    for (i in 0...rows.length)
    {
      final index:Int = scroll + i;
      final row:FlxText = rows[i];
      if (index >= entries.length)
      {
        row.text = '';
        continue;
      }
      final entry:MusicMenuEntry = entries[index];
      final playing:Bool = playback != null && entry.playlist != null && playback.contextUri == entry.playlist.uri;
      row.text = (index == selected ? '> ' : '  ') + entry.label + (entry.detail.length > 0 ? '  (' + entry.detail + ')' : '');
      row.color = index == selected ? GREEN : (playing ? 0xFF9FE6B8 : FlxColor.WHITE);
    }
  }

  function changeSelection(change:Int):Void
  {
    if (entries.length == 0) return;
    selected = (selected + change + entries.length) % entries.length;
    renderRows();
    FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toString(), 0.4);
  }

  function playSelected():Void
  {
    if (selected < 0 || selected >= entries.length) return;
    final entry:MusicMenuEntry = entries[selected];
    setStatus(Translations.get('music.starting', null, 'Starting ') + entry.label + '...');
    if (entry.playlist != null)
    {
      startPlayback({contextUri: entry.playlist.uri});
      return;
    }
    spotify.getSavedTracks(0, 50, function(page, error)
    {
      if (page == null)
      {
        showError(error);
        return;
      }
      if (page.items.length == 0)
      {
        setStatus(Translations.get('music.noLiked', null, 'You have no liked songs yet.'));
        return;
      }
      startPlayback({uris: [for (track in page.items) track.uri]});
    });
  }

  function startPlayback(options:SpotifyPlayOptions):Void
  {
    spotify.play(options, function(error)
    {
      if (error == null)
      {
        setStatus('');
        refreshSoon();
        return;
      }
      if (error.reason == 'NO_ACTIVE_DEVICE' || error.status == 404)
      {
        spotify.getDevices(function(list, deviceError)
        {
          if (list == null || list.length == 0)
          {
            showError(deviceError ?? error);
            return;
          }
          options.deviceId = list[0].id;
          spotify.play(options, retryError ->
          {
            if (retryError != null) showError(retryError);
            else
            {
              setStatus('');
              refreshSoon();
            }
          });
        });
        return;
      }
      showError(error);
    });
  }

  function togglePlay():Void
  {
    if (playback != null && playback.playing)
    {
      playback.progressMs = Spotify.progressOf(playback);
      playback.playing = false;
      spotify.pause(null, afterControl);
    }
    else
    {
      if (playback != null)
      {
        playback.receivedAt = haxe.Timer.stamp();
        playback.playing = true;
      }
      spotify.play(null, error ->
      {
        if (error != null && (error.reason == 'NO_ACTIVE_DEVICE' || error.status == 404)) playSelected();
        else
          afterControl(error);
      });
    }
    updatePlayer();
  }

  function afterControl(error:Null<SpotifyError>):Void
  {
    if (error != null) showError(error);
    refreshSoon();
  }

  function refreshSoon():Void
  {
    pollTimer = Math.min(pollTimer, 0.5);
  }

  function poll():Void
  {
    if (polling || !spotify.loggedIn) return;
    polling = true;
    spotify.getPlayback(function(result, error)
    {
      polling = false;
      if (leaving) return;
      if (error != null && error.status != 0)
      {
        if (error.status == 401) refreshView();
        return;
      }
      playback = result;
      updatePlayer();
      renderRows();
    });
  }

  function updatePlayer():Void
  {
    final track:Null<SpotifyTrack> = playback?.track;
    if (track == null)
    {
      trackText.text = Translations.get('music.nothing', null, 'Nothing playing');
      artistText.text = '';
      albumText.text = '';
      timeText.text = '';
      progressFill.scale.x = 0;
      deviceText.text = '';
      setArt(null);
    }
    else
    {
      trackText.text = track.name;
      artistText.text = track.artists.join(', ');
      albumText.text = track.album;
      setArt(track.imageUrl);
      deviceText.text = playback.device == null ? '' : Translations.get('music.on', null, 'On: ') + playback.device.name;
    }
    playButton.text = playback != null && playback.playing ? Translations.get('music.pause', null, 'PAUSE') : Translations.get('music.play', null, 'PLAY');
    shuffleButton.fill = playback != null && playback.shuffle ? GREEN : MusicButton.IDLE;
    repeatButton.fill = playback != null && playback.repeat != 'off' ? GREEN : MusicButton.IDLE;
    repeatButton.text = Translations.get('music.repeat', null, 'REPEAT') + (playback != null && playback.repeat == 'track' ? ' 1' : '');
    updateProgress();
  }

  function updateProgress():Void
  {
    final track:Null<SpotifyTrack> = playback?.track;
    if (track == null || track.durationMs <= 0) return;
    final progress:Int = Spotify.progressOf(playback);
    progressFill.scale.x = Math.max(0, Math.min(1, progress / track.durationMs));
    timeText.text = Spotify.formatTime(progress) + ' / ' + Spotify.formatTime(track.durationMs);
  }

  function setArt(url:Null<String>):Void
  {
    if (url == artUrl) return;
    artUrl = url;
    if (url == null)
    {
      clearArt();
      return;
    }
    spotify.loadImage(url, function(bytes)
    {
      if (leaving || url != artUrl || bytes == null) return;
      final bitmap:Null<openfl.display.BitmapData> = try openfl.display.BitmapData.fromBytes(bytes) catch (_:Dynamic) null;
      if (bitmap == null) return;
      final previous:Null<FlxGraphic> = artGraphic;
      artGraphic = FlxGraphic.fromBitmapData(bitmap, false, null, false);
      art.loadGraphic(artGraphic);
      art.setGraphicSize(ART_SIZE, ART_SIZE);
      art.updateHitbox();
      if (previous != null) previous.destroy();
    });
  }

  function clearArt():Void
  {
    art.makeGraphic(ART_SIZE, ART_SIZE, 0xFF282828);
    if (artGraphic != null)
    {
      artGraphic.destroy();
      artGraphic = null;
    }
  }

  function showDevices(show:Bool):Void
  {
    showingDevices = show;
    deviceGroup.visible = show;
    if (!show) return;
    devices = [];
    deviceSelected = 0;
    renderDevices(Translations.get('music.searching', null, 'Looking for devices...'));
    spotify.getDevices(function(list, error)
    {
      if (!showingDevices) return;
      if (list == null)
      {
        showError(error);
        showDevices(false);
        return;
      }
      devices = list;
      renderDevices(Translations.get('music.noDevices', null, 'No devices found. Open Spotify on your phone, computer or speaker.'));
    });
  }

  function renderDevices(empty:String):Void
  {
    for (i in 0...deviceRows.length)
    {
      final row:FlxText = deviceRows[i];
      if (devices.length == 0)
      {
        row.text = i == 0 ? empty : '';
        row.color = GRAY;
        continue;
      }
      if (i >= devices.length)
      {
        row.text = '';
        continue;
      }
      final device:SpotifyDevice = devices[i];
      row.text = (i == deviceSelected ? '> ' : '  ') + device.name + ' (' + device.type + ')' + (device.active ? ' *' : '');
      row.color = i == deviceSelected ? GREEN : FlxColor.WHITE;
    }
  }

  function pickDevice(index:Int):Void
  {
    if (index < 0 || index >= devices.length) return;
    final device:SpotifyDevice = devices[index];
    showDevices(false);
    setStatus(Translations.get('music.switching', null, 'Switching to ') + device.name + '...');
    spotify.transfer(device.id, true, afterControl);
  }

  function tapped(object:flixel.FlxBasic):Bool
  {
    return object != null && object.visible && TouchUtil.pressAction(object, null, false);
  }

  function keyPressed(key:flixel.input.keyboard.FlxKey):Bool
  {
    #if FLX_KEYBOARD
    return FlxG.keys.checkStatus(key, JUST_PRESSED);
    #else
    return false;
    #end
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
    if (leaving) return;

    if (spotify.loggedIn != wasLoggedIn) refreshView();
    if (!spotify.loggedIn)
    {
      updateLogin();
      return;
    }

    pollTimer -= elapsed;
    if (pollTimer <= 0)
    {
      pollTimer = POLL_SECONDS;
      poll();
    }
    updateProgress();

    if (showingDevices)
    {
      updateDevices();
      return;
    }

    if (controls.BACK_P)
    {
      leave();
      return;
    }
    if (controls.UI_UP_P) changeSelection(-1);
    if (controls.UI_DOWN_P) changeSelection(1);
    #if FLX_MOUSE
    if (FlxG.mouse.wheel != 0) changeSelection(FlxG.mouse.wheel > 0 ? -1 : 1);
    #end
    if (controls.ACCEPT_P) playSelected();
    if (controls.UI_LEFT_P || tapped(prevButton)) spotify.previous(null, afterControl);
    if (controls.UI_RIGHT_P || tapped(nextButton)) spotify.next(null, afterControl);
    if (keyPressed(SPACE) || tapped(playButton)) togglePlay();
    if (keyPressed(S) || tapped(shuffleButton)) spotify.setShuffle(!(playback?.shuffle ?? false), null, afterControl);
    if (keyPressed(R) || tapped(repeatButton))
    {
      final next:String = switch (playback?.repeat ?? 'off')
      {
        case 'off': 'context';
        case 'context': 'track';
        default: 'off';
      };
      spotify.setRepeat(next, null, afterControl);
    }
    if (keyPressed(D) || tapped(devicesButton)) showDevices(true);
    if (tapped(logoutButton))
    {
      spotify.logout();
      setStatus(Translations.get('music.loggedOut', null, 'Logged out of Spotify'));
      return;
    }
    for (i in 0...rows.length)
    {
      if (!tapped(rows[i]) || scroll + i >= entries.length) continue;
      if (scroll + i == selected) playSelected();
      else
      {
        selected = scroll + i;
        renderRows();
      }
      break;
    }
  }

  function updateLogin():Void
  {
    if (controls.BACK_P)
    {
      if (spotify.loggingIn)
      {
        spotify.cancelLogin();
        refreshView();
      }
      else
        leave();
      return;
    }
    if (controls.ACCEPT_P || tapped(loginButton))
    {
      if (spotify.loggingIn) spotify.cancelLogin();
      else if (spotify.login()) setStatus(Translations.get('music.browser', null, 'A browser page was opened to log in.'));
      refreshView();
    }
  }

  function updateDevices():Void
  {
    if (controls.BACK_P)
    {
      showDevices(false);
      return;
    }
    if (devices.length == 0) return;
    if (controls.UI_UP_P)
    {
      deviceSelected = (deviceSelected - 1 + devices.length) % devices.length;
      renderDevices('');
    }
    if (controls.UI_DOWN_P)
    {
      deviceSelected = (deviceSelected + 1) % devices.length;
      renderDevices('');
    }
    if (controls.ACCEPT_P)
    {
      pickDevice(deviceSelected);
      return;
    }
    for (i in 0...deviceRows.length)
    {
      if (i < devices.length && tapped(deviceRows[i]))
      {
        pickDevice(i);
        return;
      }
    }
  }

  function leave():Void
  {
    if (leaving) return;
    leaving = true;
    if (spotify.loggingIn) spotify.cancelLogin();
    spotify.onLogin = null;
    spotify.onLoginFailed = null;
    spotify.onLogout = null;
    if (pausedGameMusic && FlxG.sound.music != null && !(playback?.playing ?? false)) FlxG.sound.music.resume();
    FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu').toString(), 0.6);
    Transition.switchState(() -> new funkin.ui.options.OptionsState(), {
      assetQuery: funkin.ui.options.OptionsState.queryAssets,
      transition: None,
      shouldPurgeCache: false
    });
  }

  override function destroy():Void
  {
    if (artGraphic != null)
    {
      artGraphic.destroy();
      artGraphic = null;
    }
    super.destroy();
  }
}

class MusicButton extends flixel.group.FlxSpriteGroup
{
  public static final IDLE:FlxColor = 0xFF2A2A2A;
  static final PADDING:Int = 12;

  public var label(default, null):FlxText;
  public var back(default, null):FlxSprite;
  public var fill(default, set):FlxColor = IDLE;
  public var text(get, set):String;

  public function new(x:Float, y:Float, text:String, label:FlxText)
  {
    super(x, y);
    this.label = label;
    label.borderStyle = NONE;
    back = new FlxSprite();
    add(back);
    add(label);
    this.text = text;
  }

  function get_text():String
  {
    return label.text;
  }

  function set_text(value:String):String
  {
    label.text = value;
    redraw();
    return value;
  }

  function set_fill(value:FlxColor):FlxColor
  {
    fill = value;
    if (back != null) redraw();
    return value;
  }

  function redraw():Void
  {
    final width:Int = Std.int(label.width + PADDING * 2);
    final height:Int = Std.int(label.height + PADDING);
    back.makeGraphic(width, height, fill);
    back.setPosition(x, y);
    label.setPosition(x + PADDING, y + PADDING / 2);
  }

  public function screenCenterX():Void
  {
    x = (FlxG.width - back.width) / 2;
  }
}
#end
