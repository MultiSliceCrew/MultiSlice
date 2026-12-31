package funkin.ui.debug.music;

#if FEATURE_HAXEUI
import flixel.FlxCamera;
import flixel.util.FlxColor;
import funkin.data.song.SongData.SongMetadata;
import funkin.data.song.SongData.SongOffsets;
import funkin.data.song.SongData.SongTimeChange;
import funkin.data.song.SongRegistry;
import funkin.graphics.FunkinCamera;
import funkin.input.Cursor;
import funkin.play.song.Song;
import funkin.play.song.Song.SongDifficulty;
import funkin.ui.debug.EditorUI.EditorMenuItem;
import funkin.ui.debug.music.MusicEditorAudio.MusicLane;
import funkin.ui.debug.script.ScriptFiles;
import funkin.ui.debug.script.ScriptFiles.ScriptModTarget;
import funkin.util.file.FileUtil;
import haxe.io.Bytes;
import haxe.io.Path;
import haxe.ui.backend.flixel.UIState;
import haxe.ui.components.Label;
import haxe.ui.containers.HBox;
import haxe.ui.containers.dialogs.Dialogs;
import haxe.ui.containers.dialogs.MessageBox.MessageBoxType;
import haxe.ui.containers.menus.MenuBar;
import haxe.ui.core.Component;
import haxe.ui.core.Screen;
import haxe.ui.focus.FocusManager;
import openfl.net.FileFilter;

using StringTools;

class MusicEditorState extends UIState
{
  static inline final MENU_HEIGHT:Int = 34;

  static inline final LEFT_WIDTH:Int = 270;

  static inline final RIGHT_WIDTH:Int = 300;

  static inline final MAX_UNDO:Int = 200;

  static inline final UNDO_PAUSE:Float = 0.7;

  static inline final TAP_RESET:Float = 2;

  static inline final CLICK_AHEAD:Float = 90;

  static inline final PREVIEW_LENGTH:Float = 15000;

  static final RATES:Array<Float> = [0.25, 0.5, 0.75, 1, 1.25, 1.5, 2];

  static final SOUNDS:FileFilter = new FileFilter('Sounds', '*.ogg;*.mp3;*.wav;*.flac;*.m4a;*.aac;*.opus;*.mp4;*.webm');

  static final HELP:String = #if FEATURE_TOUCH_CONTROLS 'Tap the music to go there, drag it to move around and pinch to zoom.' #else 'Click the music to go there. The wheel moves, Ctrl and the wheel zooms.' #end;

  public var metadata(default, null):Null<SongMetadata> = null;

  public var audio(default, null):MusicEditorAudio;

  public final beats:MusicBeats = new MusicBeats();

  public var timeline(default, null):Null<MusicTimelineView> = null;

  public var position(default, null):Float = 0;

  public var songLength(default, null):Float = 0;

  public var playing(default, null):Bool = false;

  public var version(default, null):Int = 0;

  public var selectedChange(default, null):Int = 0;

  public var moveVocals:Bool = false;

  public var instOffset(get, never):Float;

  var camView:FunkinCamera;

  var camTimeline:FlxCamera;

  var camUI:FunkinCamera;

  var menuBar:MenuBar;

  var toolbar:EditorToolbar;

  var transport:HBox;

  var transportBar:EditorToolbar;

  var timeLabel:Label;

  var statusLabel:Label;

  var side:MusicSongPanel;

  var timing:MusicTimingPanel;

  var leftOpen:Bool = true;

  var rightOpen:Bool = true;

  var layoutWidth:Int = -1;

  var layoutHeight:Int = -1;

  var song:Null<Song> = null;

  var songId:String = '';

  var difficulty:Null<SongDifficulty> = null;

  var variation:String = Constants.DEFAULT_VARIATION;

  public var instId(default, null):String = '';

  var assetPath:Null<String> = null;

  var diskPath:Null<String> = null;

  var openedSound:Null<{name:String, bytes:Bytes}> = null;

  var undoStack:Array<String> = [];

  var redoStack:Array<String> = [];

  var lastEditKey:String = '';

  var lastEditTime:Float = -10;

  var savedSnapshot:String = '';

  var rateIndex:Int = 3;

  var metronome:Bool = false;

  var previewLoop:Bool = false;

  var lastBeat:Int = -1;

  var taps:Array<Float> = [];

  var tappedBpm:Float = 0;

  var detected:Null<{bpm:Float, offset:Float, confidence:Float}> = null;

  var stale:Bool = true;

  public static function queryAssets(type:funkin.assets.Assets.AssetType):Array<funkin.assets.Paths.AssetPath>
  {
    return [];
  }

  override public function create():Void
  {
    funkin.util.plugins.ReloadAssetsDebugPlugin.keepKeys(this);
    FlxG.sound.music?.stop();
    audio = new MusicEditorAudio();

    camView = new FunkinCamera('musicView');
    camView.bgColor = 0xFF14171F;
    camTimeline = new FlxCamera(0, 0, 100, 100);
    camTimeline.bgColor = 0xFF14171F;
    camUI = new FunkinCamera('musicUI');
    camUI.bgColor.alpha = 0;
    FlxG.cameras.reset(camView);
    FlxG.cameras.add(camTimeline, false);
    FlxG.cameras.add(camUI, false);
    FlxG.cameras.setDefaultDrawTarget(camView, true);

    super.create();
    root.cameras = [camUI];
    root.scrollFactor.set();

    final view:MusicTimelineView = new MusicTimelineView(this, camTimeline);
    timeline = view;
    add(view);

    final first:String = funkin.play.PlayStatePlaylist.playlistSongIds[0] ?? 'bopeebo';
    buildMenuBar();
    buildToolbar();
    buildTransport();
    side = new MusicSongPanel(this, LEFT_WIDTH, first);
    timing = new MusicTimingPanel(this, RIGHT_WIDTH);
    for (component in [(side.dock : Component), timing.dock, transport, toolbar, menuBar]) place(component);
    layout();

    Cursor.show();
    if (!audio.available) setStatus('Sound does not work in this build, so this editor can only change the numbers.');
    loadSong(first, Constants.DEFAULT_VARIATION);
    setStatus(HELP);
  }

  function place(component:Component):Void
  {
    component.cameras = [camUI];
    component.scrollFactor.set();
    EditorUI.releaseKeys(component);
    EditorUI.withoutFocus(() -> add(component));
  }

  function layout():Void
  {
    layoutWidth = FlxG.width;
    layoutHeight = FlxG.height;
    final top:Float = MENU_HEIGHT + EditorToolbar.HEIGHT;
    final bottom:Float = FlxG.height - EditorToolbar.HEIGHT;
    menuBar.width = toolbar.width = transport.width = FlxG.width;
    toolbar.top = MENU_HEIGHT;
    transport.top = bottom;
    side.dock.hidden = !leftOpen;
    timing.dock.hidden = !rightOpen;
    side.dock.top = timing.dock.top = top;
    side.dock.height = timing.dock.height = bottom - top;
    timing.dock.left = FlxG.width - RIGHT_WIDTH;
    final left:Float = leftOpen ? LEFT_WIDTH : 0;
    final margin:Float = 8;
    timeline?.setArea(left + margin, top + margin, FlxG.width - left - (rightOpen ? RIGHT_WIDTH : 0) - margin * 2, bottom - top - margin * 2);
  }

  function buildMenuBar():Void
  {
    menuBar = new MenuBar();
    menuBar.addClass('chartMenubar');
    menuBar.height = MENU_HEIGHT;
    final mods:Array<Null<EditorMenuItem>> = [for (mod in ScriptFiles.mods()) {text: mod.title, action: () -> saveInMod(mod)}];
    if (mods.length == 0) mods.push({text: 'No mods are enabled'});
    menuBar.addComponent(EditorUI.menu('File', [
      {text: 'Open a Sound File...', shortcut: 'Ctrl+O', action: openAudio},
      {text: 'Open Song Data...', action: () -> unlessUnsaved(openMetadata)},
      null,
      {text: 'Save', shortcut: 'Ctrl+S', action: save},
      {text: 'Save As...', shortcut: 'Ctrl+Shift+S', action: saveAs},
      {text: 'Save a Copy in a Mod', items: mods},
      {text: 'Go Back to the Saved One', action: revert},
      null,
      {text: 'Exit', shortcut: 'Esc', action: exitEditor}
    ]));
    menuBar.addComponent(EditorUI.menu('Edit', [
      {text: 'Undo', shortcut: 'Ctrl+Z', action: undo},
      {text: 'Redo', shortcut: 'Ctrl+Y', action: redo},
      null,
      {text: 'Add a Tempo Change Here', shortcut: 'A', action: () -> addChangeAt(position)},
      {text: 'Move the Tempo Change Here', action: () -> setChangeTime(songPositionOf(position))},
      {text: 'Delete the Tempo Change', shortcut: 'Delete', action: deleteChange},
      null,
      {text: 'Half the BPM', action: () -> scaleBpm(0.5)},
      {text: 'Double the BPM', action: () -> scaleBpm(2)},
      {text: 'A Beat Is Here', shortcut: 'B', action: beatIsHere},
      {text: 'The First Beat Is Here', action: firstBeatIsHere},
      {text: 'Fit the Beats to the Hits', action: fitTempo},
      null,
      {text: 'Preview From Here', shortcut: 'I', action: () -> setPreview(true, position)},
      {text: 'Preview to Here', shortcut: 'O', action: () -> setPreview(false, position)},
      {text: 'Choose the Preview', action: suggestPreview}
    ]));
    menuBar.addComponent(EditorUI.menu('Playback', [
      {text: 'Play / Pause', shortcut: 'Space', action: togglePlayback},
      {text: 'Go to the Start', shortcut: 'Home', action: () -> seek(0)},
      {text: 'Go to the End', shortcut: 'End', action: () -> seek(songLength)},
      {text: 'Listen to the Preview', shortcut: 'P', action: playPreview},
      null,
      {text: 'Speed', items: [for (index => rate in RATES) {text: '${rate}x', action: () -> setRate(index)}]},
      {text: 'Metronome', shortcut: 'M', action: () -> metronome = !metronome},
      {text: 'Hear the Voices Better', shortcut: 'F', action: () -> audio.focusVocals = !audio.focusVocals},
      null,
      {text: 'Repeat', shortcut: 'L', action: toggleLoop},
      {text: 'Repeat This Bar', action: loopBar},
      {text: 'Repeat From Here', shortcut: '[', action: () -> setLoopEdge(true)},
      {text: 'Repeat Until Here', shortcut: ']', action: () -> setLoopEdge(false)},
      {text: 'Stop Repeating', action: clearLoop}
    ]));
    menuBar.addComponent(EditorUI.menu('View', [
      {text: 'Zoom In', shortcut: 'Up', action: () -> timeline?.zoom(0.7)},
      {text: 'Zoom Out', shortcut: 'Down', action: () -> timeline?.zoom(1 / 0.7)},
      {text: 'The Whole Song', shortcut: 'W', action: () -> timeline?.showAll()},
      {text: 'Follow the Music', action: toggleFollow},
      {text: 'How Close the Beats Are', shortcut: 'G', action: toggleGrid},
      null,
      {text: 'Left Panel', shortcut: 'Q', action: () -> togglePanel(true)},
      {text: 'Right Panel', shortcut: 'E', action: () -> togglePanel(false)}
    ]));
    menuBar.addComponent(EditorUI.menu('Help', [{text: 'How It Works', action: showHelp}]));
  }

  function buildToolbar():Void
  {
    toolbar = new EditorToolbar();
    #if FEATURE_TOUCH_CONTROLS
    toolbar.addButton('back', 'Leave the editor', exitEditor);
    #end
    toolbar.addButton('open', 'Open a sound file (Ctrl+O)', openAudio);
    toolbar.addButton('save', 'Save (Ctrl+S)', save, unsaved);
    toolbar.addRule();
    toolbar.addButton('undo', 'Undo (Ctrl+Z)', undo, () -> undoStack.length > 0);
    toolbar.addButton('redo', 'Redo (Ctrl+Y)', redo, () -> redoStack.length > 0);
    toolbar.addRule();
    toolbar.addButton('plus', 'Add a tempo change here (A)', () -> addChangeAt(position));
    toolbar.addButton('trash', 'Delete the tempo change (Delete)', deleteChange, () -> selectedChange > 0);
    toolbar.addButton('hit', 'A beat is here: changes the BPM so a beat lands on the playhead (B)', beatIsHere);
    toolbar.addButton('magnet', 'Fit the beats to the hits of the music', fitTempo);
    toolbar.addRule();
    toolbar.addToggle('user', 'Move the voices: drag them to change their delay (V)', () -> moveVocals, value -> moveVocals = value);
    toolbar.addToggle('heat', 'How close the beats are to the hits (G)', () -> timeline?.showGrid == true, _ -> toggleGrid());
    toolbar.addToggle('arrow-note', 'Follow the music while it plays', () -> timeline?.follow == true, _ -> toggleFollow());
    toolbar.addRule();
    toolbar.addStepper('search', 'Zoom. Click to see the whole song.', () -> '${EditorUI.formatNumber((timeline?.viewLength ?? 0) / 1000, (timeline?.viewLength ?? 0) < 9950 ? 1 : 0)} s', () -> timeline?.zoom(1 / 0.7),
      () -> timeline?.zoom(0.7), () -> timeline?.showAll());
    toolbar.addSpace();
    toolbar.addToggle('panel-left', 'Song and mixer (Q)', () -> leftOpen, _ -> togglePanel(true));
    toolbar.addToggle('panel-right', 'Tempo and delays (E)', () -> rightOpen, _ -> togglePanel(false));
  }

  function buildTransport():Void
  {
    transport = new HBox();
    transport.styleNames = 'chartPlaybar';
    transport.height = EditorToolbar.HEIGHT;
    transport.customStyle.paddingLeft = 12;
    transport.customStyle.paddingRight = 8;
    transport.customStyle.horizontalSpacing = 8;
    timeLabel = EditorUI.label('', 330);
    timeLabel.verticalAlign = 'center';
    transport.addComponent(timeLabel);

    transportBar = new EditorToolbar(false);
    transportBar.verticalAlign = 'center';
    transportBar.addButton('restart', 'Go to the start (Home)', () -> seek(0));
    transportBar.addButton('left', 'One beat back (Left)', () -> stepBeats(-1));
    transportBar.addChanging(() -> playing ? 'pause' : 'play', 'Play or pause (Space)', togglePlayback);
    transportBar.addButton('right', 'One beat forward (Right)', () -> stepBeats(1));
    transportBar.addToggle('loop', 'Repeat a part (L)', () -> audio.loopEnabled, _ -> toggleLoop());
    transportBar.addToggle('metronome', 'Metronome (M)', () -> metronome, value -> metronome = value);
    transportBar.addToggle('preset', 'Hear the voices better (F)', () -> audio.focusVocals, value -> audio.focusVocals = value);
    transportBar.addStepper('clock', 'Speed. Click to go back to 1x.', () -> '${RATES[rateIndex]}x', () -> setRate(rateIndex - 1), () -> setRate(rateIndex + 1), () -> setRate(3));
    transport.addComponent(transportBar);

    statusLabel = EditorUI.label('');
    statusLabel.percentWidth = 100;
    statusLabel.verticalAlign = 'center';
    statusLabel.customStyle.color = EditorUI.DIM_TEXT_COLOR;
    transport.addComponent(statusLabel);
  }

  public function canUseTimeline(x:Float, y:Float):Bool
  {
    return !EditorUI.popupOpen && !funkin.util.haxeui.HaxeUIUtil.isModalDialogOpen() && !Screen.instance.hasSolidComponentUnderPoint(x, y);
  }

  public function askSong(id:String, variationId:String):Void
  {
    if (id == songId && variationId == variation && openedSound == null) return;
    if (!unsaved())
    {
      loadSong(id, id == songId ? variationId : Constants.DEFAULT_VARIATION);
      return;
    }
    side.showSong(songId, variation);
    unlessUnsaved(() -> loadSong(id, id == songId ? variationId : Constants.DEFAULT_VARIATION));
  }

  function loadSong(id:String, variationId:String):Void
  {
    final selected:Null<Song> = SongRegistry.instance.fetchEntry(id);
    if (selected == null)
    {
      setStatus('The song $id could not be opened.');
      return;
    }
    final parsed:Null<SongMetadata> = try SongRegistry.instance.parseEntryMetadata(id, variationId) catch (e:Dynamic) null;
    if (parsed == null)
    {
      setStatus('$id has no data for $variationId.');
      return;
    }
    song = selected;
    songId = id;
    variation = variationId;
    openedSound = null;
    findFile();
    setMetadata(parsed);
    side.showSong(songId, variation);
    reloadAudio();
    setStatus('Opened ${parsed.songName}.');
  }

  function findFile():Void
  {
    assetPath = null;
    diskPath = null;
    try
    {
      final file = @:privateAccess SongRegistry.instance.loadEntryMetadataFile(songId, variation);
      if (file == null || !file.fileName.endsWith('.json') || file.fileName.indexOf('-metadata') < 0) return;
      assetPath = file.fileName;
      diskPath = ScriptFiles.pathOf(file.fileName);
    }
    catch (e:Dynamic) {}
  }

  public function describeFile():String
  {
    if (openedSound != null) return 'From ${openedSound.name}. Save asks where to put its data.';
    if (diskPath != null) return diskPath;
    return 'Save asks where to put it.';
  }

  function setMetadata(value:SongMetadata):Void
  {
    metadata = value;
    if (value.offsets == null) value.offsets = new SongOffsets();
    sortChanges();
    difficulty = null;
    final current:Null<Song> = openedSound == null ? song : null;
    if (current != null)
    {
      final difficulties:Array<String> = current.listDifficulties(variation, null, true, true);
      difficulty = current.getDifficulty(difficulties.length > 0 ? difficulties[0] : null, variation);
    }
    selectedChange = 0;
    undoStack = [];
    redoStack = [];
    savedSnapshot = snapshot();
    touch();
  }

  public function reloadAudio():Void
  {
    pause();
    instId = side.instrumental();
    position = 0;
    final sound = openedSound;
    if (sound != null) return;
    final current:Null<Song> = song;
    if (current == null) return;

    final suffix:String = instId != '' ? '-$instId' : (variation != Constants.DEFAULT_VARIATION ? '-$variation' : '');
    var path = difficulty != null ? difficulty.getInstPath(instId) : funkin.assets.Paths.inst(current.id, suffix, false);
    if (!path.exists()) path = funkin.assets.Paths.inst(current.id, suffix, false);
    if (!path.exists() || audio.load(audio.inst, [path.toString()]) == 0) setStatus('This song has no instrumental: ${path.toString()}');

    var players:Array<String> = [];
    var opponents:Array<String> = [];
    if (difficulty != null)
    {
      try
      {
        players = [for (voice in difficulty.buildPlayerVoiceList()) if (voice.exists()) voice.toString()];
        opponents = [for (voice in difficulty.buildOpponentVoiceList()) if (voice.exists()) voice.toString()];
      }
      catch (e:Dynamic) {}
    }
    audio.load(audio.player, players);
    audio.load(audio.opponent, opponents);
    showAudio();
  }

  function showAudio():Void
  {
    songLength = audio.length;
    position = 0;
    lastBeat = -1;
    detected = null;
    clearLoop();
    beats.read(audio.inst.lows, audio.inst.highs, audio.inst.length);
    audio.rate = RATES[rateIndex];
    applyOffsets();
    timeline?.reload();
    side.showLanes();
    timing.setDetectText('It listens to the instrumental and finds its tempo and first beat.');
    touch();
  }

  public function openAudio():Void
  {
    unlessUnsaved(() ->
    {
      FileUtil.browseForFile('Open a Sound File', [SOUNDS], function(file:funkin.util.file.FileUtil.SelectedFileData):Void
      {
        final bytes:Null<Bytes> = file?.bytes;
        if (bytes == null || bytes.length == 0)
        {
          setStatus('Could not read that file.');
          return;
        }
        useSound(file.name, bytes, true);
      });
    });
  }

  function useSound(name:String, bytes:Bytes, convert:Bool):Void
  {
    pause();
    if (!audio.loadBytes(audio.inst, bytes))
    {
      #if android
      if (convert)
      {
        convertSound(name, bytes);
        return;
      }
      #end
      audio.inst.clear();
      setStatus('The game can not play $name.');
      showAudio();
      return;
    }
    audio.load(audio.player, []);
    audio.load(audio.opponent, []);
    openedSound = {name: name, bytes: bytes};
    song = null;
    variation = Constants.DEFAULT_VARIATION;
    assetPath = null;
    diskPath = null;
    final title:String = Path.withoutExtension(name);
    songId = ~/[^a-z0-9\-]+/g.replace(title.toLowerCase().trim(), '-');
    setMetadata(new SongMetadata(title, 'Unknown'));
    showAudio();
    detectTempo();
    setStatus('Opened $name.');
  }

  #if android
  function convertSound(name:String, bytes:Bytes):Void
  {
    final folder:String = androidmanager.content.Context.getCacheDir();
    final source:String = Path.join([folder, 'music-editor.' + (Path.extension(name) == '' ? 'bin' : Path.extension(name))]);
    final target:String = Path.join([folder, 'music-editor.wav']);
    try
    {
      sys.io.File.saveBytes(source, bytes);
    }
    catch (e:Dynamic)
    {
      setStatus('Could not read $name: $e');
      return;
    }
    setStatus('Converting $name...');
    androidmanager.media.AudioFile.decode(source, target, {
      onProgress: value -> setStatus('Converting $name... ${Math.round(value * 100)}%'),
      onComplete: sound ->
      {
        useSound(name, sys.io.File.getBytes(sound.path), false);
        try
        {
          sys.FileSystem.deleteFile(source);
          sys.FileSystem.deleteFile(target);
        }
        catch (e:Dynamic) {}
      },
      onError: message -> setStatus('Could not convert $name: $message')
    });
  }
  #end

  function openMetadata():Void
  {
    FileUtil.browseForFile('Open Song Data', [FileUtil.FILE_FILTER_JSON], function(file:funkin.util.file.FileUtil.SelectedFileData):Void
    {
      final text:Null<String> = file?.bytes?.toString();
      final parsed:Null<SongMetadata> = text == null ? null : SongRegistry.instance.parseEntryMetadataRaw(text, file.name, variation);
      if (parsed == null)
      {
        setStatus('That file is not the data of a song.');
        return;
      }
      setMetadata(parsed);
      diskPath = file.fullPath;
      applyOffsets();
      touch();
      setStatus('Opened ${file.name}. The sound is still the one of the song at the left.');
    });
  }

  function snapshot():String
  {
    final meta:Null<SongMetadata> = metadata;
    return meta == null ? '' : meta.serialize(false);
  }

  public function unsaved():Bool
  {
    return metadata != null && (undoStack.length > 0 || redoStack.length > 0) && currentSnapshot() != savedSnapshot;
  }

  var cachedSnapshot:String = '';

  var cachedVersion:Int = -1;

  function currentSnapshot():String
  {
    if (cachedVersion == version) return cachedSnapshot;
    cachedVersion = version;
    return cachedSnapshot = snapshot();
  }

  function touch():Void
  {
    version++;
    stale = true;
  }

  public function edit(key:String, change:Void->Void):Void
  {
    if (metadata == null) return;
    final before:String = currentSnapshot();
    change();
    sortChanges();
    version++;
    if (currentSnapshot() == before) return;
    final now:Float = haxe.Timer.stamp();
    if (key.length == 0 || key != lastEditKey || now - lastEditTime > UNDO_PAUSE)
    {
      undoStack.push(before);
      if (undoStack.length > MAX_UNDO) undoStack.shift();
    }
    redoStack = [];
    lastEditKey = key;
    lastEditTime = now;
    stale = true;
  }

  public function finishEdit():Void
  {
    lastEditKey = '';
  }

  function restore(text:String):Void
  {
    final parsed:Null<SongMetadata> = SongRegistry.instance.parseEntryMetadataRaw(text, 'undo', variation);
    if (parsed == null) return;
    metadata = parsed;
    if (parsed.offsets == null) parsed.offsets = new SongOffsets();
    sortChanges();
    selectedChange = Std.int(Math.max(0, Math.min(selectedChange, parsed.timeChanges.length - 1)));
    lastEditKey = '';
    applyOffsets();
    touch();
  }

  function undo():Void
  {
    final before:Null<String> = undoStack.pop();
    if (before == null) return;
    redoStack.push(currentSnapshot());
    restore(before);
    setStatus('Undid the last change.');
  }

  function redo():Void
  {
    final after:Null<String> = redoStack.pop();
    if (after == null) return;
    undoStack.push(currentSnapshot());
    restore(after);
    setStatus('Did the change again.');
  }

  function unlessUnsaved(action:Void->Void):Void
  {
    if (!unsaved())
    {
      action();
      return;
    }
    Dialogs.confirm('This song has changes that were not saved.\n\nContinue without saving them?', 'Unsaved Changes', action);
  }

  function revert():Void
  {
    if (!unsaved()) return;
    undoStack.push(currentSnapshot());
    redoStack = [];
    restore(savedSnapshot);
    setStatus('Back to how it was saved. Undo brings the changes back.');
  }

  function fileName():String
  {
    return variation == Constants.DEFAULT_VARIATION ? '$songId-metadata.json' : '$songId-metadata-$variation.json';
  }

  function write(path:String):Bool
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null) return false;
    try
    {
      ScriptFiles.write(path, meta.serialize());
      diskPath = path;
      savedSnapshot = currentSnapshot();
      stale = true;
      setStatus('Saved $path');
      return true;
    }
    catch (e:Dynamic)
    {
      setStatus('Could not write $path: $e');
      return false;
    }
  }

  function save():Void
  {
    if (metadata == null) return;
    final path:Null<String> = diskPath;
    #if sys
    if (path != null && ownedByMod(path))
    {
      write(path);
      return;
    }
    #end
    final mods:Array<ScriptModTarget> = ScriptFiles.mods();
    if (mods.length == 0)
    {
      saveAs();
      return;
    }
    final items:Array<Null<EditorMenuItem>> = [for (mod in mods) {text: 'Save in ${mod.title}', action: () -> saveInMod(mod)}];
    items.push(null);
    if (path != null) items.push({text: 'Replace the One of the Game', action: () -> write(path)});
    items.push({text: 'Choose a File...', action: saveAs});
    EditorUI.popup(items, 60, MENU_HEIGHT + EditorToolbar.HEIGHT);
  }

  function ownedByMod(path:String):Bool
  {
    final clean:String = Path.normalize(path);
    for (mod in ScriptFiles.mods()) if (clean.startsWith(Path.normalize(mod.path) + '/')) return true;
    return !clean.startsWith('assets/') && clean.indexOf('/assets/') < 0;
  }

  function saveInMod(mod:ScriptModTarget):Void
  {
    if (metadata == null) return;
    final relative:String = assetPath != null ? ScriptFiles.relative(assetPath) : 'gameplay/songs/$songId/${fileName()}';
    final path:String = ScriptFiles.pathIn(mod, relative);
    final finish = () ->
    {
      if (!write(path)) return;
      final sound = openedSound;
      #if sys
      if (sound == null || !sound.name.toLowerCase().endsWith('.ogg')) return;
      final target:String = ScriptFiles.pathIn(mod, 'gameplay/songs/$songId/Inst.ogg');
      if (sys.FileSystem.exists(target)) return;
      sys.io.File.saveBytes(target, sound.bytes);
      setStatus('Saved $path and its Inst.ogg.');
      #end
    };
    #if sys
    if (path != diskPath && sys.FileSystem.exists(path))
    {
      Dialogs.confirm('$relative already exists in ${mod.title}.\n\nReplace it?', 'Save in a Mod', finish);
      return;
    }
    #end
    finish();
  }

  function saveAs():Void
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null) return;
    FileUtil.saveFile('Save Song Data', Bytes.ofString(meta.serialize()), [FileUtil.FILE_FILTER_JSON], function(path:String):Void
    {
      if (path != null && path.length > 0) diskPath = path;
      savedSnapshot = currentSnapshot();
      stale = true;
      setStatus('Saved $path');
    }, null, fileName());
  }

  function sortChanges():Void
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null) return;
    if (meta.timeChanges.length == 0) meta.timeChanges.push(new SongTimeChange(0, 100));
    final chosen:Null<SongTimeChange> = meta.timeChanges[selectedChange];
    meta.timeChanges.sort((a, b) -> a.timeStamp < b.timeStamp ? -1 : (a.timeStamp > b.timeStamp ? 1 : 0));
    if (chosen != null) selectedChange = meta.timeChanges.indexOf(chosen);
    var total:Float = 0;
    for (i => change in meta.timeChanges)
    {
      if (i > 0)
      {
        final previous:SongTimeChange = meta.timeChanges[i - 1];
        total += (change.timeStamp - previous.timeStamp) / (60000 / previous.bpm);
      }
      change.beatTime = Math.round(total * 1000) / 1000;
    }
  }

  public function selectChange(index:Int):Void
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null || index < 0 || index >= meta.timeChanges.length) return;
    selectedChange = index;
    stale = true;
  }

  public function goToChange():Void
  {
    final change:Null<SongTimeChange> = metadata?.timeChanges[selectedChange];
    if (change != null) seek(audioTimeOf(change.timeStamp));
  }

  public function changeSelected(key:String, change:SongTimeChange->Void):Void
  {
    final target:Null<SongTimeChange> = metadata?.timeChanges[selectedChange];
    if (target != null) edit('$key$selectedChange', () -> change(target));
  }

  public function setChangeTime(value:Float):Void
  {
    if (selectedChange <= 0)
    {
      setStatus('The first tempo always starts with the song.');
      return;
    }
    changeSelected('time', change -> change.timeStamp = Math.max(1, Math.round(value * 10) / 10));
  }

  public function moveChange(index:Int, time:Float):Int
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null || index <= 0) return index;
    final change:SongTimeChange = meta.timeChanges[index];
    selectedChange = index;
    edit('drag', () -> change.timeStamp = Math.max(1, Math.round(time * 10) / 10));
    return meta.timeChanges.indexOf(change);
  }

  public function addChangeAt(audioTime:Float):Void
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null) return;
    final time:Float = Math.round(songPositionOf(audioTime));
    for (change in meta.timeChanges)
    {
      if (Math.abs(change.timeStamp - time) >= 5) continue;
      setStatus('There is a tempo change here already.');
      return;
    }
    if (time <= 0)
    {
      setStatus('A tempo change goes after the start of the song.');
      return;
    }
    final current:SongTimeChange = changeAt(time);
    final created:SongTimeChange = new SongTimeChange(time, current.bpm, current.timeSignatureNum, current.timeSignatureDen);
    edit('', () -> meta.timeChanges.push(created));
    selectChange(meta.timeChanges.indexOf(created));
    setStatus('Added a tempo change. Its BPM is at the right.');
  }

  public function deleteChange():Void
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null) return;
    if (selectedChange <= 0)
    {
      setStatus('The first tempo can not be deleted.');
      return;
    }
    final index:Int = selectedChange;
    selectedChange = index - 1;
    edit('', () -> meta.timeChanges.splice(index, 1));
  }

  public function openTempoMenu(time:Float, x:Float, y:Float):Void
  {
    EditorUI.popup([
      {text: 'Add a Tempo Change Here', action: () -> addChangeAt(time)},
      {text: 'Delete the Selected One', action: deleteChange},
      null,
      {text: 'Half the BPM', action: () -> scaleBpm(0.5)},
      {text: 'Double the BPM', action: () -> scaleBpm(2)}
    ], x, y);
  }

  public function scaleBpm(factor:Float):Void
  {
    changeSelected('scale', change -> change.bpm = Math.max(1, Math.min(999, change.bpm * factor)));
    finishEdit();
  }

  public function tap():Void
  {
    final now:Float = haxe.Timer.stamp();
    if (taps.length > 0 && now - taps[taps.length - 1] > TAP_RESET) taps = [];
    taps.push(now);
    if (taps.length > 32) taps.shift();
    if (taps.length < 4)
    {
      timing.setTapText('Go on... ${taps.length}');
      return;
    }
    var n:Float = 0;
    var sumX:Float = 0;
    var sumY:Float = 0;
    var sumXX:Float = 0;
    var sumXY:Float = 0;
    for (i => time in taps)
    {
      n++;
      sumX += i;
      sumY += time;
      sumXX += i * i;
      sumXY += i * time;
    }
    final slope:Float = (n * sumXY - sumX * sumY) / (n * sumXX - sumX * sumX);
    tappedBpm = slope <= 0 ? 0 : 60 / slope / (playing ? RATES[rateIndex] : 1);
    timing.setTapText('${EditorUI.formatNumber(tappedBpm, 1)} BPM after ${taps.length} taps.');
  }

  public function useTapped():Void
  {
    if (tappedBpm <= 0)
    {
      setStatus('Tap at least four times first.');
      return;
    }
    changeSelected('', change -> change.bpm = Math.round(tappedBpm * 10) / 10);
  }

  public function detectTempo():Void
  {
    final rough = audio.inst.loaded ? audio.detectTempo() : null;
    detected = rough == null ? null : beats.detect(rough.bpm) ?? rough;
    final result = detected;
    if (result == null)
    {
      timing.setDetectText('It could not find a steady beat.');
      return;
    }
    timing.setDetectText('${EditorUI.formatNumber(result.bpm, 2)} BPM, ${Math.round(result.confidence * 100)}% sure. The first beat is at ${Math.round(result.offset)} ms.');
  }

  public function useDetected():Void
  {
    final result = detected;
    if (result == null)
    {
      setStatus('Press Find first.');
      return;
    }
    final meta:Null<SongMetadata> = metadata;
    if (meta == null) return;
    selectChange(0);
    edit('', () ->
    {
      meta.timeChanges[0].bpm = result.bpm;
      setFirstBeat(meta, result.offset);
    });
    applyOffsets();
    setStatus('The song is at ${EditorUI.formatNumber(result.bpm, 2)} BPM now.');
  }

  function setFirstBeat(meta:SongMetadata, audioTime:Float):Void
  {
    final beat:Float = 60000 / meta.timeChanges[0].bpm;
    var offset:Float = -(audioTime % beat);
    if (offset < -beat / 2) offset += beat;
    meta.offsets?.setInstrumentalOffset(Math.abs(offset) < 4 ? 0 : Math.round(offset * 10) / 10);
  }

  public function firstBeatIsHere():Void
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null) return;
    edit('', () -> setFirstBeat(meta, position));
    applyOffsets();
    setStatus('A beat lands on the playhead now.');
  }

  public function beatIsHere():Void
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null) return;
    final time:Float = songPositionOf(position);
    final change:SongTimeChange = changeAt(time);
    final beat:Float = Math.round((time - change.timeStamp) / (60000 / change.bpm));
    if (beat < 2)
    {
      setStatus('Go further from where this tempo starts, at least two beats.');
      return;
    }
    selectChange(meta.timeChanges.indexOf(change));
    final value:Float = Math.round(60000 * beat / (time - change.timeStamp) * 1000) / 1000;
    edit('', () -> change.bpm = value);
    setStatus('This part is at ${EditorUI.formatNumber(value, 3)} BPM now, so its beat $beat lands here.');
  }

  public function fitTempo():Void
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null) return;
    final change:Null<SongTimeChange> = meta.timeChanges[selectedChange];
    if (change == null) return;
    final next:Null<SongTimeChange> = meta.timeChanges[selectedChange + 1];
    final from:Float = audioTimeOf(change.timeStamp);
    final result = beats.fit(from - 20, next == null ? songLength : audioTimeOf(next.timeStamp), from, change.bpm);
    if (result == null)
    {
      setStatus('The beats are too far from the hits. Find the tempo first.');
      return;
    }
    final bpm:Float = MusicBeats.neat(result.bpm);
    edit('', () ->
    {
      change.bpm = bpm;
      if (selectedChange == 0) setFirstBeat(meta, result.first);
      else
        change.timeStamp = Math.max(1, Math.round(songPositionOf(result.first) * 10) / 10);
    });
    applyOffsets();
    setStatus('${EditorUI.formatNumber(bpm, 3)} BPM, from ${result.used} hits of the music.');
  }

  function get_instOffset():Float
  {
    return metadata?.offsets?.getInstrumentalOffset() ?? 0;
  }

  public function setInstOffset(value:Float):Void
  {
    edit('inst', () -> metadata?.offsets?.setInstrumentalOffset(value));
    applyOffsets();
  }

  function characterOf(lane:Int):String
  {
    final characters = metadata?.playData.characters;
    return lane == 1 ? characters?.player ?? 'bf' : characters?.opponent ?? 'dad';
  }

  function vocalOffset(lane:Int):Float
  {
    final offsets:Null<SongOffsets> = metadata?.offsets;
    if (offsets == null) return 0;
    return offsets.getVocalOffset(characterOf(lane), instId == '' ? null : instId);
  }

  public function setVocalOffset(lane:Int, value:Float):Void
  {
    final offsets:Null<SongOffsets> = metadata?.offsets;
    if (offsets == null) return;
    edit('voice$lane', () ->
    {
      if (instId == '') offsets.setVocalOffset(characterOf(lane), value);
      else
      {
        var group:Null<Map<String, Float>> = offsets.altVocals.get(instId);
        if (group == null)
        {
          group = new Map<String, Float>();
          offsets.altVocals.set(instId, group);
        }
        group.set(characterOf(lane), value);
      }
    });
    applyOffsets();
  }

  function applyOffsets():Void
  {
    final player:Float = vocalOffset(1);
    final opponent:Float = vocalOffset(2);
    if (audio.player.offset == player && audio.opponent.offset == opponent) return;
    audio.player.offset = player;
    audio.opponent.offset = opponent;
    if (playing) audio.play(audio.position);
  }

  public function setPreview(start:Bool, time:Float):Void
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null || songLength <= 0) return;
    final value:Float = Math.max(0, Math.min(1, time / songLength));
    edit(start ? 'previewStart' : 'previewEnd', () ->
    {
      if (start)
      {
        meta.playData.previewStart = value;
        if (meta.playData.previewEnd < value) meta.playData.previewEnd = Math.min(1, value + PREVIEW_LENGTH / songLength);
      }
      else
      {
        meta.playData.previewEnd = value;
        if (meta.playData.previewStart > value) meta.playData.previewStart = Math.max(0, value - PREVIEW_LENGTH / songLength);
      }
    });
  }

  public function suggestPreview():Void
  {
    final meta:Null<SongMetadata> = metadata;
    final lane:MusicLane = audio.inst;
    if (meta == null || songLength <= PREVIEW_LENGTH || lane.highs.length == 0) return;
    final perPoint:Float = lane.length / lane.highs.length;
    final window:Int = Std.int(PREVIEW_LENGTH / perPoint);
    var sum:Float = 0;
    var best:Float = -1;
    var at:Int = 0;
    for (i in 0...lane.highs.length)
    {
      sum += lane.highs[i] - lane.lows[i];
      if (i < window) continue;
      sum -= lane.highs[i - window] - lane.lows[i - window];
      final start:Float = (i - window) * perPoint;
      if (start < songLength * 0.15 || start > songLength * 0.75 || sum <= best) continue;
      best = sum;
      at = i - window;
    }
    if (best < 0) return;
    final bar:Float = songPositionOf(at * perPoint);
    final change:SongTimeChange = changeAt(bar);
    final barLength:Float = 60000 / change.bpm * change.timeSignatureNum;
    final start:Float = Math.max(0, audioTimeOf(change.timeStamp + Math.round((bar - change.timeStamp) / barLength) * barLength));
    final end:Float = Math.min(songLength, start + Math.round(PREVIEW_LENGTH / barLength) * barLength);
    edit('', () ->
    {
      meta.playData.previewStart = start / songLength;
      meta.playData.previewEnd = end / songLength;
    });
    timeline?.reveal(start, true);
    setStatus('The preview is the strongest part of the music now, from ${EditorUI.formatTime(start)}.');
  }

  function changeAt(songTime:Float):SongTimeChange
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null || meta.timeChanges.length == 0) return new SongTimeChange(0, 100);
    var result:SongTimeChange = meta.timeChanges[0];
    for (change in meta.timeChanges) if (change.timeStamp <= songTime + 0.01) result = change;
    return result;
  }

  public function beatAt(songTime:Float):Float
  {
    final change:SongTimeChange = changeAt(songTime);
    return change.beatTime + (songTime - change.timeStamp) / (60000 / change.bpm);
  }

  public function timeOfBeat(beat:Float):Float
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null || meta.timeChanges.length == 0) return beat * 600;
    var result:SongTimeChange = meta.timeChanges[0];
    for (change in meta.timeChanges) if (change.beatTime <= beat + 0.0001) result = change;
    return result.timeStamp + (beat - result.beatTime) * (60000 / result.bpm);
  }

  public inline function songPositionOf(audioTime:Float):Float
  {
    return audioTime + instOffset;
  }

  public inline function audioTimeOf(songTime:Float):Float
  {
    return songTime - instOffset;
  }

  public function snapTime(audioTime:Float, free:Bool):Float
  {
    if (free) return Math.max(0, Math.min(songLength, audioTime));
    final songTime:Float = songPositionOf(audioTime);
    return Math.max(0, Math.min(songLength, audioTimeOf(timeOfBeat(Math.round(beatAt(songTime))))));
  }

  public function isSilent(lane:MusicLane):Bool
  {
    if (lane.muted) return true;
    if (lane.solo) return false;
    for (other in audio.lanes) if (other.solo && other.loaded) return true;
    return false;
  }

  function togglePlayback():Void
  {
    previewLoop = false;
    if (playing) pause();
    else
      play();
  }

  function play():Void
  {
    if (!audio.inst.loaded) return;
    if (position >= songLength - 5) position = 0;
    audio.play(position);
    playing = audio.playing;
    lastBeat = Math.floor(beatAt(songPositionOf(position)) - 0.001);
  }

  function pause():Void
  {
    audio.pause();
    playing = false;
    position = audio.position;
  }

  public function playPreview():Void
  {
    final meta:Null<SongMetadata> = metadata;
    if (meta == null) return;
    seek(meta.playData.previewStart * songLength);
    previewLoop = true;
    if (!playing) play();
  }

  public function seek(time:Float):Void
  {
    scrub(time);
    timeline?.reveal(position);
  }

  public function scrub(time:Float):Void
  {
    final target:Float = Math.max(0, Math.min(songLength, time));
    if (Math.abs(target - position) < 0.5) return;
    position = target;
    audio.seek(position);
    lastBeat = Math.floor(beatAt(songPositionOf(position)) - 0.001);
  }

  function stepBeats(amount:Int):Void
  {
    final beat:Float = beatAt(songPositionOf(position));
    final target:Float = amount > 0 ? Math.floor(beat + 0.01) + amount : Math.ceil(beat - 0.01) + amount;
    seek(audioTimeOf(timeOfBeat(target)));
  }

  function setRate(index:Int):Void
  {
    rateIndex = Std.int(Math.max(0, Math.min(RATES.length - 1, index)));
    audio.rate = RATES[rateIndex];
  }

  public function setLoop(start:Float, end:Float):Void
  {
    audio.loopStart = start;
    audio.loopEnd = end;
    audio.loopEnabled = end > start + 50;
  }

  function setLoopEdge(start:Bool):Void
  {
    final other:Float = start ? audio.loopEnd : audio.loopStart;
    final far:Float = other >= 0 ? other : (start ? Math.min(songLength, position + 60000 / changeAt(songPositionOf(position)).bpm * 4) : 0);
    setLoop(Math.min(position, far), Math.max(position, far));
  }

  function toggleLoop():Void
  {
    if (audio.loopEnd > audio.loopStart && audio.loopStart >= 0) audio.loopEnabled = !audio.loopEnabled;
    else
      loopBar();
  }

  function loopBar():Void
  {
    final songTime:Float = songPositionOf(position);
    final change:SongTimeChange = changeAt(songTime);
    final barLength:Float = 60000 / change.bpm * change.timeSignatureNum;
    final start:Float = audioTimeOf(change.timeStamp + Math.floor((songTime - change.timeStamp) / barLength + 0.001) * barLength);
    setLoop(Math.max(0, start), Math.min(songLength, start + barLength));
  }

  public function clearLoop():Void
  {
    audio.loopStart = -1;
    audio.loopEnd = -1;
    audio.loopEnabled = false;
  }

  function toggleFollow():Void
  {
    if (timeline != null) timeline.follow = !timeline.follow;
  }

  function toggleGrid():Void
  {
    if (timeline == null) return;
    timeline.showGrid = !timeline.showGrid;
    layout();
  }

  function togglePanel(left:Bool):Void
  {
    if (left) leftOpen = !leftOpen;
    else
      rightOpen = !rightOpen;
    layout();
  }

  function showHelp():Void
  {
    Dialogs.messageBox([
      'To find the tempo of a song: press Find and Use It at the right, listen with the metronome, and press Fit to the Hits. If the beats drift away later, go to a real beat and press A Beat Is Here (B).',
      '',
      'The strip under the voices shows how far each beat is from the closest hit of the music: green is on it, up is early, down is late.',
      '',
      'The yellow flags are the tempo changes: drag one to move it. Double click that row to add one. The green handles are the part that Freeplay plays, and the orange strip at the top repeats a part.',
      '',
      'Things stick to the hits or the beats when you drag them. Hold Alt to place them freely.'
    ].join('\n'), 'Music Editor', MessageBoxType.TYPE_INFO);
  }

  public function setStatus(text:String):Void
  {
    if (statusLabel != null) statusLabel.text = text;
  }

  override public function onResize(width:Int, height:Int):Void
  {
    super.onResize(width, height);
    if (transport != null) layout();
  }

  override public function update(elapsed:Float):Void
  {
    Main.debugDisplayInBar(MENU_HEIGHT);
    menuBar.paddingLeft = Main.debugDisplayPadding(true);
    if (layoutWidth != FlxG.width || layoutHeight != FlxG.height) layout();
    updateAudio(elapsed);

    super.update(elapsed);

    if (stale)
    {
      stale = false;
      side.refresh();
      timing.refresh();
    }
    timing.setScore(timeline?.beatScore ?? '');
    toolbar.sync();
    transportBar.sync();
    showTime();
    handleShortcuts();
  }

  function updateAudio(elapsed:Float):Void
  {
    if (audio.update(elapsed))
    {
      playing = false;
      position = songLength;
    }
    if (!playing) return;
    position = audio.position;

    final meta:Null<SongMetadata> = metadata;
    if (previewLoop && meta != null)
    {
      final start:Float = meta.playData.previewStart * songLength;
      final end:Float = meta.playData.previewEnd * songLength;
      if (end > start + 100 && position >= end)
      {
        seek(start);
        return;
      }
    }
    if (!metronome)
    {
      lastBeat = Math.floor(beatAt(songPositionOf(position)));
      return;
    }
    final upcoming:Int = Math.floor(beatAt(songPositionOf(position + CLICK_AHEAD * audio.rate)));
    while (lastBeat < upcoming)
    {
      lastBeat++;
      final beatTime:Float = timeOfBeat(lastBeat);
      if (beatTime < songPositionOf(position) - 5) continue;
      final change:SongTimeChange = changeAt(beatTime);
      audio.click(Math.round(lastBeat - change.beatTime) % change.timeSignatureNum == 0, audioTimeOf(beatTime));
    }
  }

  function showTime():Void
  {
    final songTime:Float = songPositionOf(position);
    final change:SongTimeChange = changeAt(songTime);
    final inside:Float = beatAt(songTime) - change.beatTime;
    final beatsInBar:Int = Std.int(Math.max(1, change.timeSignatureNum));
    final whole:Int = Math.floor(inside + 0.001);
    final bar:Int = Math.floor(Math.round(change.beatTime) / beatsInBar) + Math.floor(whole / beatsInBar) + 1;
    final beat:Int = ((whole % beatsInBar) + beatsInBar) % beatsInBar + 1;
    final text:String = '${EditorUI.formatTime(position)} / ${EditorUI.formatTime(songLength)}   Bar $bar.$beat   ${EditorUI.formatNumber(change.bpm, 2)} BPM';
    if (timeLabel.text != text) timeLabel.text = text;
  }

  function handleShortcuts():Void
  {
    if (funkin.util.haxeui.HaxeUIUtil.isModalDialogOpen()) return;
    #if android
    if (FlxG.android.justReleased.BACK)
    {
      goBack();
      return;
    }
    #end
    final keys = FlxG.keys.justPressed;
    if (keys.ESCAPE)
    {
      goBack();
      return;
    }
    final control:Bool = FlxG.keys.pressed.CONTROL #if mac || FlxG.keys.pressed.WINDOWS #end;
    final shift:Bool = FlxG.keys.pressed.SHIFT;
    if (control)
    {
      if (keys.S) shift ? saveAs() : save();
      else if (keys.O) openAudio();
      else if (FocusManager.instance.focus == null)
      {
        if (keys.Z) shift ? redo() : undo();
        else if (keys.Y) redo();
      }
      return;
    }
    if (FocusManager.instance.focus != null) return;

    final bar:Int = shift ? Std.int(Math.max(1, changeAt(songPositionOf(position)).timeSignatureNum)) : 1;
    if (keys.SPACE) togglePlayback();
    if (keys.HOME) seek(0);
    if (keys.END) seek(songLength);
    if (keys.LEFT) stepBeats(-bar);
    if (keys.RIGHT) stepBeats(bar);
    if (keys.T) tap();
    if (keys.M) metronome = !metronome;
    if (keys.F) audio.focusVocals = !audio.focusVocals;
    if (keys.L) toggleLoop();
    if (keys.LBRACKET) setLoopEdge(true);
    if (keys.RBRACKET) setLoopEdge(false);
    if (keys.A) addChangeAt(position);
    if (keys.B) beatIsHere();
    if (keys.V) moveVocals = !moveVocals;
    if (keys.G) toggleGrid();
    if (keys.I) setPreview(true, position);
    if (keys.O) setPreview(false, position);
    if (keys.P) playPreview();
    if (keys.DELETE) deleteChange();
    if (keys.UP) timeline?.zoom(0.7);
    if (keys.DOWN) timeline?.zoom(1 / 0.7);
    if (keys.W) timeline?.showAll();
    if (keys.Q) togglePanel(true);
    if (keys.E) togglePanel(false);
    for (i => pressed in [keys.ONE, keys.TWO, keys.THREE])
    {
      if (!pressed) continue;
      audio.lanes[i].solo = !audio.lanes[i].solo;
      side.showLanes();
    }
  }

  function goBack():Void
  {
    if (EditorUI.popupOpen) EditorUI.closePopup();
    else if (FocusManager.instance.focus != null) FocusManager.instance.focus = null;
    else
      exitEditor();
  }

  function exitEditor():Void
  {
    unlessUnsaved(() ->
    {
      pause();
      audio.destroy();
      funkin.ui.debug.DebugMenuState.leaveEditor();
    });
  }

  override public function destroy():Void
  {
    audio.destroy();
    super.destroy();
  }
}
#end
