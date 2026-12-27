package funkin.util.debug;

#if FEATURE_DCONSOLE
import flixel.FlxG;
import openfl.Lib;
import openfl.ui.Keyboard;
import pgr.dconsole.DC;

class DevConsole
{
  public static final HISTORY_KEY:String = 'multislice-console';

  static var ready:Bool = false;

  #if sys
  static function recordPerformance():Void
  {
    if (!lime.addons.TraceRecorder.recording)
    {
      lime.addons.TraceRecorder.start();
      FlxG.signals.postStateSwitch.add(markState);
      DC.logConfirmation('Recording, run RECORD again to stop');
      return;
    }

    lime.addons.TraceRecorder.stop();
    FlxG.signals.postStateSwitch.remove(markState);
    final path:String = 'logs/performance-${funkin.util.DateUtil.generateTimestamp()}.json';
    DC.logInfo(lime.addons.TraceRecorder.report());
    if (lime.addons.TraceRecorder.save(path)) DC.logConfirmation('Saved to $path. Open it at ui.perfetto.dev');
    else DC.logError('Could not save $path');
  }

  static function markState():Void
  {
    lime.addons.TraceRecorder.mark(Type.getClassName(Type.getClass(FlxG.state)) ?? 'State');
  }
  #end

  public static function init():Void
  {
    if (ready) return;
    ready = true;
    DC.init(45, DC.ALIGN_DOWN);
    DC.setConsoleKey(Keyboard.F8);
    DC.setMonitorKey(Keyboard.F8, true);
    DC.setProfilerKey(Keyboard.F8, false, true);
    DC.setAutocompleteKey(Keyboard.TAB);
    DC.setHistoryPersistence(HISTORY_KEY);
    DC.setMaxEntries(800);
    DC.setTimeLimit(5);
    DC.setUIScale(uiScale(), 'Monsterrat');
    #if mobile
    DC.setTouchToggle(5, 1);
    #end
    DC.onShow(() -> DC.toFront());
    Lib.current.stage.addEventListener(openfl.events.Event.RESIZE, _ -> DC.setUIScale(uiScale()));

    registerObjects();
    registerCommands();
    registerMonitors();
    forwardScriptErrors();

    DC.logInfo('MultiSlice ${Constants.VERSION} console. Type HELP or COMMANDS.');
  }

  static function uiScale():Float
  {
    final stage = Lib.current.stage;
    if (stage == null) return 1;
    return Math.max(0.75, Math.min(2.5, Math.min(stage.stageWidth / 1280, stage.stageHeight / 720)));
  }

  static function registerObjects():Void
  {
    DC.registerClass(FlxG, 'FlxG');
    DC.registerClass(funkin.Conductor, 'Conductor');
    DC.registerClass(funkin.play.PlayState, 'PlayState');
    DC.registerClass(funkin.Preferences, 'Preferences');
    DC.registerClass(funkin.Paths, 'Paths');
    DC.registerClass(funkin.memory.MemoryManager, 'MemoryManager');
    DC.registerClass(funkin.modding.PolymodHandler, 'PolymodHandler');
    DC.registerClass(polymod.hscript.ScriptProfiler, 'ScriptProfiler');
    DC.registerClass(polymod.hscript.ScriptErrors, 'ScriptErrors');
    DC.registerClass(flixel.tweens.FlxTween, 'FlxTween');
    DC.registerClass(flixel.tweens.FlxEase, 'FlxEase');
    DC.registerClass(openfl.display.RenderStats, 'RenderStats');
    DC.registerFunction(() -> FlxG.state, 'state', 'The current state');
    DC.registerFunction(() -> funkin.play.PlayState.instance, 'game', 'The current PlayState');
    DC.registerFunction((value:Dynamic, ?depth:Int) -> hscript.Inspect.valueToString(value, depth ?? 3, 40), 'inspectValue', 'Formats a value with nested fields');
  }

  #if (FEATURE_MINIAUDIO && sys)
  static function analyzeSong(?file:String):Void
  {
    var path:Null<String> = file;
    if (path == null && funkin.play.PlayState.instance != null)
      path = funkin.assets.Paths.inst(funkin.play.PlayState.instance.currentSong.id, '', false).toString();
    if (path == null || !sys.FileSystem.exists(path))
    {
      DC.logError('No audio file to analyze, pass a path or run it during a song');
      return;
    }
    funkin.audio.calibrated.CalibratedAudio.init();
    final chartBpm:Float = funkin.Conductor.instance.bpm;
    DC.logInfo('Analyzing $path...');
    miniaudio.MiniAudioMusic.tempoAsync(path, tempo -> {
      if (tempo == null)
      {
        DC.logError('Could not read the tempo');
        return;
      }
      final first:String = '${Math.round(tempo.firstBeat)} ms';
      DC.logInfo('Tempo: ${tempo.bpm} BPM (chart ${chartBpm}), first beat at $first, confidence ${Math.round(tempo.confidence * 10) / 10}');
    });
    miniaudio.MiniAudioMusic.keyAsync(path, key -> {
      if (key != null) DC.logInfo('Key: ${key.name} (${key.camelot}), confidence ${Math.round(key.confidence * 100) / 100}');
    });
    miniaudio.MiniAudioMusic.loudnessAsync(path, loudness -> {
      if (loudness != null)
        DC.logInfo('Loudness: ${Math.round(loudness.integrated * 10) / 10} LUFS, range ${Math.round(loudness.range * 10) / 10} LU, true peak ${Math.round(loudness.truePeak * 10) / 10} dBTP');
    });
  }
  #end

  static function registerCommands():Void
  {
    DC.registerCommand(args -> DC.logInfo(funkin.memory.MemoryManager.summary()), 'memory', 'mem', 'Shows memory usage');
    DC.registerCommand(args ->
    {
      if (!lime.debug.Debug.ENABLED)
      {
        DC.logError('The debug tools are only in debug builds');
        return;
      }
      if (args.length > 0 && args[0].toLowerCase() == 'off')
      {
        funkin.util.debug.DebugTools.stopServer();
        DC.logConfirmation('Debug server stopped');
        return;
      }
      if (lime.debug.DebugServer.running)
      {
        DC.logInfo(funkin.util.debug.DebugTools.address());
        return;
      }
      final port:Int = args.length > 0 ? Std.parseInt(args[0]) ?? funkin.util.debug.DebugTools.DEFAULT_PORT : funkin.util.debug.DebugTools.DEFAULT_PORT;
      if (funkin.util.debug.DebugTools.startServer(port)) DC.logConfirmation('Debug server on ${funkin.util.debug.DebugTools.address()}');
      else
        DC.logError('Could not start the debug server on port $port');
    }, 'debugserver', 'dbs', 'Starts the debug server to see the log, watches and profiler from a browser, debugserver off stops it');
    DC.registerCommand(args -> DC.logInfo(lime.debug.Debug.run(args.length > 0 ? args.shift() : 'help', args)), 'dbg', 'db',
      'Runs a lime-debug command: help, dump, trace, profile, watches, system, log, level, mute, gc');
    #if FEATURE_GOOGLE_DRIVE
    DC.registerCommand(args -> driveCommand(args), 'drive', 'gd',
      'Google Drive: status, client <id> [secret], signin, signout, backup, restore, mods [list|backup|restore]');
    #end
    DC.registerCommand(args -> DC.logInfo(funkin.modding.core.CppiaScripts.describe()), 'cppia', 'cpp', 'Lists the compiled (cppia) scripts that are loaded and their classes');
    DC.registerCommand(args -> DC.logInfo(openfl.display.RenderStats.report()), 'render', 'gpu', 'Shows draw calls, render time and GPU memory');
    DC.registerCommand(args ->
    {
      if (args.length > 0 && args[0].toLowerCase() == '16bit')
      {
        openfl.utils.TextureFit.pack16 = args.length < 2 || args[1].toLowerCase() != 'off';
        DC.logConfirmation('Big images use ${openfl.utils.TextureFit.pack16 ? '16-bit' : '32-bit'} textures, reload the song to apply');
        return;
      }
      if (args.length > 0)
      {
        final size:Null<Int> = args[0].toLowerCase() == 'auto' ? 0 : Std.parseInt(args[0]);
        if (size == null) DC.logError('Use textures [size|auto]');
        else
        {
          funkin.graphics.texture.TextureBudget.setLimit(size);
          DC.logConfirmation('Images load at up to ${openfl.utils.TextureFit.limit()}px, reload the song to apply');
        }
        return;
      }
      DC.logInfo(funkin.graphics.texture.TextureBudget.report());
    }, 'textures', 'tex', 'Shows texture memory and the biggest images, textures [size|auto] sets the size limit, textures 16bit [on|off] halves big texture memory');
    DC.registerCommand(args ->
    {
      switch (args.length > 0 ? args[0].toLowerCase() : '')
      {
        case 'high' | 'balanced' | 'low':
          Preferences.spriteQuality = args[0].toLowerCase();
          DC.logConfirmation('Adaptive sprites: ${Preferences.spriteQuality}');
        case 'forget':
          funkin.graphics.texture.AdaptiveSprites.forget();
          DC.logConfirmation('Forgot how big every image is drawn');
        default:
          DC.logInfo(funkin.graphics.texture.AdaptiveSprites.report());
      }
    }, 'adaptive', 'ad', 'Shows what adaptive sprites saved, adaptive [high|balanced|low] changes the mode, adaptive forget clears what was measured');
    #if sys
    DC.registerCommand(args ->
    {
      if (args.length == 0)
      {
        DC.logError('Use modassets <mod folder name>');
        return;
      }
      final path:String = haxe.io.Path.join([funkin.modding.PolymodHandler.MOD_FOLDER, args.join(' ')]);
      if (!sys.FileSystem.exists(path))
      {
        DC.logError('No mod folder at $path');
        return;
      }
      final summary = polymod.mods.ModAssets.scan(path, openfl.utils.TextureFit.limit());
      final lines:Array<String> = [polymod.mods.ModAssets.describe(summary)];
      for (image in polymod.mods.ModAssets.heaviest(path, 5))
        lines.push('${image.path.substr(path.length + 1)}: ${image.width}x${image.height} ${polymod.mods.ModAssets.formatBytes(image.bytes)}');
      DC.logInfo(lines.join('\n'));
    }, 'modassets', 'ma', 'Shows the images, audio and texture memory of a mod folder');
    DC.registerCommand(args ->
    {
      if (args.length == 0)
      {
        DC.logError('Use moddoctor <mod folder name>');
        return;
      }
      final path:String = haxe.io.Path.join([funkin.modding.PolymodHandler.MOD_FOLDER, args.join(' ')]);
      if (!sys.FileSystem.exists(path))
      {
        DC.logError('No mod folder at $path');
        return;
      }
      DC.logInfo(polymod.mods.ModDoctor.summary(polymod.mods.ModDoctor.check(path)));
    }, 'moddoctor', 'md', 'Checks a mod folder for duplicates, broken atlases, empty files and names that break on Android');
    DC.registerCommand(args ->
    {
      final move:Bool = args.length > 0 && args[0] == '--move';
      final name:String = (move ? args.slice(1) : args).join(' ');
      if (name.length == 0)
      {
        DC.logError('Use modunused <mod folder name>, or modunused --move <mod folder name> to move them into _unused');
        return;
      }
      final path:String = haxe.io.Path.join([funkin.modding.PolymodHandler.MOD_FOLDER, name]);
      if (!sys.FileSystem.exists(path))
      {
        DC.logError('No mod folder at $path');
        return;
      }
      final report = polymod.mods.ModUnusedAssets.scan(path);
      DC.logInfo('${report.unused.length} of ${report.assets} files look unused (${polymod.mods.ModAssets.formatBytes(report.unusedBytes)}), checked ${report.scannedTextFiles} text files');
      for (asset in report.unused.slice(0, 40))
        DC.logInfo('  ${asset.path} (${polymod.mods.ModAssets.formatBytes(asset.size)})');
      if (report.unused.length > 40) DC.logInfo('  ...and ${report.unused.length - 40} more');
      if (move) DC.logInfo('Moved ${polymod.mods.ModUnusedAssets.moveToFolder(path, report)} files into _unused');
    }, 'modunused', 'mu', 'Lists files in a mod that no data or script mentions, with --move to set them aside');
    DC.registerCommand(args ->
    {
      final list = args.length > 0 && args[0] == 'recent' ? polymod.mods.ModUsage.recent() : polymod.mods.ModUsage.mostPlayed();
      if (list.length == 0)
      {
        DC.logInfo('No mod usage recorded yet');
        return;
      }
      for (entry in list)
        DC.logInfo('${entry.id}: ${Math.round(entry.seconds / 60)} min, loaded ${entry.loads} times, last ${Date.fromTime(entry.lastUsed).toString()}');
    }, 'modusage', 'mus', 'Shows the mods played the most, or the most recent ones with modusage recent');
    DC.registerCommand(args ->
    {
      final root:String = funkin.modding.PolymodHandler.MOD_FOLDER;
      if (args.length == 0)
      {
        final dirs:Array<String> = [for (dir in funkin.modding.PolymodHandler.loadedModDirs) haxe.io.Path.join([root, dir])];
        DC.logInfo('Loaded mods: ${dirs.length}, fingerprint ${polymod.mods.ModFingerprint.combined(dirs)}');
        return;
      }
      final path:String = haxe.io.Path.join([root, args.join(' ')]);
      if (!sys.FileSystem.exists(path))
      {
        DC.logError('No mod folder at $path');
        return;
      }
      final data = polymod.mods.ModFingerprint.of(path);
      DC.logInfo('${data.id}: ${data.files} files, ${polymod.mods.ModAssets.formatBytes(data.size)}');
    }, 'modfingerprint', 'mfp', 'Shows a short id of the loaded mods, or of one mod folder, to check two players have the same files');
    DC.registerCommand(args -> modProfileCommand(args), 'modprofile', 'mp',
      'Mod presets: modprofile list | save <name> | load <name> | delete <name> | export <name> | import <code>');
    DC.registerCommand(args ->
    {
      final action:String = args.length > 0 ? args[0].toLowerCase() : 'status';
      switch (action)
      {
        case 'on':
          funkin.play.versus.VersusMatch.armed = true;
        case 'off':
          funkin.play.versus.VersusMatch.armed = false;
        case 'ko':
          funkin.play.versus.VersusMatch.knockouts = args.length < 2 || args[1].toLowerCase() != 'off';
        case 'pad':
          funkin.play.versus.VersusMatch.p2Gamepad = args.length > 1 ? Std.parseInt(args[1]) ?? -1 : -1;
        default:
      }
      DC.logInfo('Versus ${funkin.play.versus.VersusMatch.armed ? 'on' : 'off'}, K.O. ${funkin.play.versus.VersusMatch.knockouts ? 'on' : 'off'}, P2 gamepad ${funkin.play.versus.VersusMatch.p2Gamepad < 0 ? 'auto' : Std.string(funkin.play.versus.VersusMatch.p2Gamepad)}, gamepads ${[for (pad in FlxG.gamepads.getConnectedGamepads()) '${pad.id}:${pad.name}'].join(', ')}');
    }, 'versus', 'vs', 'Local P1 vs P2: versus [on|off|ko on/off|pad <id>|auto]');
    #if FEATURE_BLUETOOTH
    DC.registerCommand(args -> DC.logInfo(funkin.input.gamepad.BluetoothControllers.report()), 'btstats', 'bts',
      'Shows the Bluetooth controllers with battery, time left and connection drops');
    #end
    DC.registerCommand(args ->
    {
      final action:String = args.length > 0 ? args.shift().toLowerCase() : '';
      if (args.length == 0 || (action != 'shrink' && action != 'restore' && action != 'list'))
      {
        DC.logInfo('Usage: modtextures <shrink|restore|list> <mod folder>. Big images are shrunk to ${funkin.graphics.texture.TextureBudget.diskLimit()}px on this device');
        return;
      }
      final path:String = haxe.io.Path.join([funkin.modding.PolymodHandler.MOD_FOLDER, args.join(' ')]);
      if (!sys.FileSystem.exists(path))
      {
        DC.logError('No mod folder at $path');
        return;
      }
      switch (action)
      {
        case 'restore':
          final restored:Int = polymod.mods.ModTextures.restore(path);
          DC.logConfirmation('Restored $restored images, reload the mods to apply');
        case 'shrink':
          final limit:Int = funkin.graphics.texture.TextureBudget.diskLimit();
          final report = polymod.mods.ModTextures.optimize(path, limit > 0 ? limit : 4096);
          DC.logConfirmation('Shrunk ${report.shrunk.length} images, saved ${polymod.mods.ModAssets.formatBytes(report.savedBytes)}'
            + (report.failed.length > 0 ? ', failed: ${report.failed.join(', ')}' : ''));
        default:
          final manifest = polymod.mods.ModTextures.readManifest(path);
          final lines:Array<String> = [for (relative => entry in manifest) '$relative: ${entry.width}x${entry.height} -> ${entry.storedWidth}x${entry.storedHeight}'];
          DC.logInfo(lines.length > 0 ? lines.join('\n') : 'No shrunk images in this mod');
      }
    }, 'modtextures', 'mt', 'Shrinks the big images of a mod on disk, restores the originals or lists them');
    #end
    #if FEATURE_FOXLITE
    DC.registerCommand(args ->
    {
      var stage:Null<funkin.play.stage.Stage> = null;
      final states:Array<flixel.FlxState> = [FlxG.state];
      if (FlxG.state.subState != null) states.push(FlxG.state.subState);
      for (state in states)
        for (member in state.members)
          if (stage == null && member != null && Std.isOfType(member, funkin.play.stage.Stage)) stage = cast member;
      final stage3D:Null<funkin.play.stage.Stage3D> = stage?.stage3D;
      if (stage3D == null) DC.logError(stage == null ? 'No stage is loaded' : 'This stage has no 3D content');
      else
        DC.logInfo(stage3D.describe());
    }, 'stage3d', 's3d', 'Shows what the 3D stage renders, to find out why it is empty');
    #end
    #if FEATURE_MULTISCRIPT
    DC.registerCommand(args ->
    {
      final manager = funkin.modding.multiscript.MultiScriptManager.current;
      if (manager == null) DC.logError('No MultiScript scripts are running');
      else
        DC.logConfirmation('Reloaded ${manager.reloadAll()} script(s)');
    }, 'msreload', 'msr', 'Reloads the running MultiScript scripts and keeps their data');
    DC.registerCommand(args ->
    {
      final manager = funkin.modding.multiscript.MultiScriptManager.current;
      if (manager == null) DC.logError('No MultiScript scripts are running');
      else if (args.length > 0 && args[0].toLowerCase() == 'start')
      {
        manager.startProfile();
        DC.logConfirmation('Profiling MultiScript, run msprofile again for the report');
      }
      else
        DC.logInfo(manager.profileReport(args.length > 0 ? Std.parseInt(args[0]) ?? 10 : 10));
    }, 'msprofile', 'msp', 'msprofile start, then msprofile [limit] for the slowest MultiScript functions');
    #end
    DC.registerCommand(args -> DC.logInfo('${funkin.audio.calibrated.CalibratedAudio.getDeviceInfo()} | estimated output latency: ${Math.round(funkin.audio.calibrated.CalibratedAudio.getOutputLatency())} ms'), 'latency', 'audio', 'Shows the audio device, output route and latency');
    #if (FEATURE_MINIAUDIO && sys)
    DC.registerCommand(args -> analyzeSong(args.length > 0 ? args.join(' ') : null), 'analyze', 'songinfo', 'analyze [file] measures the tempo, key and loudness of a file or the current song');
    #end
    DC.registerCommand(args ->
    {
      final mode:String = args.length > 0 ? args[0].toLowerCase() : '';
      if (mode == 'off')
      {
        lime.addons.FrameStats.stop();
        DC.logConfirmation('Frame stats off');
      }
      else if (mode == 'reset')
      {
        lime.addons.FrameStats.reset();
        DC.logConfirmation('Frame stats reset');
      }
      else if (!lime.addons.FrameStats.running)
      {
        lime.addons.FrameStats.start();
        DC.logConfirmation('Frame stats on, run FRAMES again to see them');
      }
      else
        DC.logInfo(lime.addons.FrameStats.summary());
    }, 'frames', 'fs', 'Shows FPS, frame times, 1% lows and hitches', 'FRAMES [OFF | RESET]');
    DC.registerCommand(args ->
    {
      if (args.length > 0 && args[0].toLowerCase() == 'reset')
      {
        lime.addons.Profiler.reset();
        DC.logConfirmation('Profiler reset');
        return;
      }
      DC.logInfo(lime.addons.Profiler.report());
    }, 'profiler', 'prof', 'Shows the timed parts of the game', 'PROFILER [RESET]');
    #if sys
    DC.registerCommand(_ -> recordPerformance(), 'record', 'rec', 'Records what the game does over time, run it again to stop and save the file');
    #end
    #if android
    DC.registerCommand(args -> funkin.modding.PolymodHandler.importModZip((modId, error) ->
    {
      if (modId != null) DC.logConfirmation('Imported mod "$modId". Reload mods to use it.');
      else if (error.length > 0) DC.logError('Import failed: $error');
    }), 'importmod', 'imod', 'Picks a mod .zip and extracts it into the mods folder');
    DC.registerCommand(args ->
    {
      final action:String = args.length > 0 ? args[0].toLowerCase() : '';
      switch (action)
      {
        case 'set' if (args.length > 1):
          funkin.util.mobile.StorageUtil.switchTo(funkin.util.mobile.StorageUtil.StorageType.parse(args[1]), false, {
            onProgress: (ratio, file) -> DC.logInfo('${Math.round(ratio * 100)}% $file'),
            onComplete: (success, message) -> success ? DC.logConfirmation(message) : DC.logError(message)
          });
        case 'backup':
          final file:Null<String> = funkin.util.mobile.StorageUtil.backupSaves();
          file != null ? DC.logConfirmation('Save backed up to $file') : DC.logError('Could not back up the save');
        case 'restore':
          funkin.util.mobile.StorageUtil.restoreLatestSave() ? DC.logConfirmation('Restored the latest save backup, restart to apply it') : DC.logError('No save backup found');
        default:
          final lines:Array<String> = ['Current: ${funkin.util.mobile.StorageUtil.storageType} at ${Sys.getCwd()}'];
          for (type in funkin.util.mobile.StorageUtil.StorageType.ALL)
            lines.push('${funkin.util.mobile.StorageUtil.isAvailable(type) ? '+' : '-'} ${funkin.util.mobile.StorageUtil.describe(type)}');
          lines.push('Used by game files: ${androidmanager.content.Storage.formatBytes(funkin.util.mobile.StorageUtil.usedSpace())}');
          lines.push('Save backups: ${funkin.util.mobile.StorageUtil.listSaveBackups().length}');
          DC.logInfo(lines.join('\n'));
      }
    }, 'storage', 'stor', 'Shows storage info, moves storage or backs up the save', 'STORAGE [SET <TYPE> | BACKUP | RESTORE]');
    DC.registerCommand(args ->
    {
      final action:String = args.length > 0 ? args[0].toLowerCase() : '';
      switch (action)
      {
        case 'data':
          androidmanager.os.AppRestrictions.openDataSaverSettings() ? DC.logConfirmation('Opened data saver settings') : DC.logError('Could not open data saver settings');
        case 'battery':
          androidmanager.os.AppRestrictions.openBatterySettings() ? DC.logConfirmation('Opened battery settings') : DC.logError('Could not open battery settings');
        case 'app':
          androidmanager.os.AppRestrictions.openAppSettings() ? DC.logConfirmation('Opened app settings') : DC.logError('Could not open app settings');
        default:
          final info = androidmanager.os.AppRestrictions.info();
          final lines:Array<String> = [
            'Standby bucket: ${(info.standbyBucket : androidmanager.os.AppRestrictions.StandbyBucket).toString()}',
            'Background restricted: ${info.backgroundRestricted}',
            'Data saver: ${info.dataSaver == androidmanager.os.AppRestrictions.DataSaverStatus.ENABLED ? 'on' : 'off'}, metered network: ${info.metered}',
            'Battery saver: ${info.powerSave}, battery optimized: ${info.batteryOptimized}',
            'Low RAM device: ${info.lowRam}, memory class ${info.memoryClass}MB (large ${info.largeMemoryClass}MB), heap limit ${androidmanager.content.Storage.formatBytes(info.heapLimit)}'
          ];
          for (warning in androidmanager.os.AppRestrictions.warnings(info))
            lines.push('! $warning');
          DC.logInfo(lines.join('\n'));
      }
    }, 'restrictions', 'restr', 'Shows Android background, data and battery restrictions or opens their settings', 'RESTRICTIONS [DATA | BATTERY | APP]');
    DC.registerCommand(args ->
    {
      final displays = androidmanager.view.Displays.list();
      if (displays.length == 0) DC.logError('No display info');
      else
        DC.logInfo([for (display in displays) androidmanager.view.Displays.describe(display)].join('\n'));
    }, 'displays', 'disp', 'Lists the connected displays with refresh rates and HDR support');
    #end
    DC.registerCommand(args ->
    {
      if (args.length > 0 && args[0].toLowerCase() == 'reset')
      {
        lime.system.FrameStats.reset();
        DC.logConfirmation('Frame stats reset');
        return;
      }
      if (!lime.system.FrameStats.running) lime.system.FrameStats.start();
      DC.logInfo(lime.system.FrameStats.report());
    }, 'framestats', 'fstats', 'Frame time stats with 1% lows, p99, jitter and hitches', 'FRAMESTATS [RESET]');
    DC.registerCommand(args -> DC.logInfo(funkin.util.debug.SceneReport.cameras()), 'cameras', 'cams', 'Lists the cameras with zoom, scroll, alpha and filters');
    DC.registerCommand(args -> DC.logInfo(funkin.util.debug.SceneReport.objects(args.length > 0 ? args[0] : null, args.length > 1 ? Std.parseInt(args[1]) ?? 15 : 15)), 'objects',
      'objs', 'Lists the largest visible sprites with camera, alpha and blend', 'OBJECTS [CAMERA] [COUNT]');
    DC.registerCommand(args -> DC.logInfo(polymod.mods.ModConflicts.summary()), 'modconflicts', 'mconf', 'Lists files that more than one mod provides');
    DC.registerCommand(args ->
    {
      final mods:Array<polymod.Polymod.ModMetadata> = polymod.Polymod.getLoadedMods();
      final issues:Array<String> = [for (issue in polymod.mods.ModDependencyGraph.check(mods)) polymod.mods.ModDependencyGraph.describe(issue)];
      DC.logInfo(issues.length == 0 ? 'All ${mods.length} loaded mods have their dependencies.' : issues.join('\n'));
    }, 'moddeps', 'mdeps', 'Checks the dependencies of the loaded mods');
    DC.registerCommand(args ->
    {
      openfl.display.RenderStats.reset();
      DC.logConfirmation('Render stats reset');
    }, 'resetRender', 'rr', 'Resets the render stats peaks and averages');
    DC.registerCommand(args ->
    {
      final path:Null<String> = funkin.memory.MemoryManager.saveReport();
      DC.logInfo(path != null ? 'Saved memory report to $path' : funkin.memory.MemoryManager.report());
    }, 'memoryreport', '', 'Saves or prints a full memory report');
    DC.registerCommand(args ->
    {
      final freed:Float = funkin.memory.MemoryManager.trim(args.length > 0 && args[0].toLowerCase() == 'aggressive');
      DC.logConfirmation('Freed ${funkin.memory.MemoryManager.format(freed)}');
    }, 'trim', '', 'Frees cached memory', 'TRIM [AGGRESSIVE]');
    DC.registerCommand(args ->
    {
      final mode:String = args.length > 0 ? args[0].toLowerCase() : (polymod.hscript.ScriptProfiler.enabled ? 'off' : 'on');
      if (mode == 'off') polymod.hscript.ScriptProfiler.stop();
      else if (mode == 'reset') polymod.hscript.ScriptProfiler.reset();
      else
        polymod.hscript.ScriptProfiler.start();
      DC.logConfirmation('Script profiler ${polymod.hscript.ScriptProfiler.enabled ? 'on' : 'off'}');
    }, 'scriptprofile', 'sprof', 'Turns the script profiler on or off', 'SCRIPTPROFILE [ON | OFF | RESET]');
    DC.registerCommand(args ->
    {
      final limit:Null<Int> = args.length > 0 ? Std.parseInt(args[0]) : null;
      DC.logInfo(polymod.hscript.ScriptProfiler.report(limit ?? 15, args.length > 1 ? args[1].toLowerCase() : 'total'));
    }, 'scriptreport', 'srep', 'Shows the slowest script functions', 'SCRIPTREPORT [limit] [TOTAL | MAX | CALLS]');
    DC.registerCommand(args ->
    {
      if (args.length > 0 && args[0].toLowerCase() == 'clear')
      {
        polymod.hscript.ScriptErrors.clear();
        DC.logConfirmation('Script errors cleared');
        return;
      }
      final limit:Null<Int> = args.length > 0 ? Std.parseInt(args[0]) : null;
      DC.logInfo(polymod.hscript.ScriptErrors.report(limit ?? 10));
    }, 'scripterrors', 'serr', 'Shows recent script errors', 'SCRIPTERRORS [limit | CLEAR]');
    DC.registerCommand(args ->
    {
      final cls:Null<Class<Dynamic>> = FlxG.state == null ? null : Type.getClass(FlxG.state);
      DC.logInfo(cls == null ? 'No state' : Type.getClassName(cls) + (FlxG.state.subState != null ? ' > ' + Type.getClassName(Type.getClass(FlxG.state.subState)) : ''));
    }, 'state', '', 'Shows the current state and substate');
    DC.registerCommand(args ->
    {
      funkin.modding.PolymodHandler.forceReloadAssets();
      DC.logConfirmation('Reloaded mods and assets');
    }, 'reloadmods', '', 'Reloads mods and assets');
    DC.registerCommand(args ->
    {
      final mods:Array<String> = funkin.modding.PolymodHandler.loadedModIds;
      DC.logInfo(mods.length == 0 ? 'No mods loaded' : mods.join('\n'));
    }, 'mods', '', 'Lists loaded mods');
    DC.registerCommand(args ->
    {
      final game:Null<funkin.play.PlayState> = funkin.play.PlayState.instance;
      if (game == null)
      {
        DC.logWarning('Not in a song');
        return;
      }
      DC.logInfo('${game.currentSong?.id ?? '?'} (${game.currentDifficulty}) at ${Math.round(funkin.Conductor.instance.songPosition)}ms, health ${Math.round(game.health * 1000) / 1000}, score ${game.songScore}');
    }, 'song', '', 'Shows the current song');
    #if FEATURE_LUA
    DC.registerCommand(args -> luaCommand(args), 'lua', '', 'Runs Lua in a song script: lua <code>, or lua @<script> <code>');
    DC.registerCommand(args -> luaProfileCommand(args), 'luaprof', 'lp', 'Times Lua functions: luaprof start, stop, report [count] or self [count]');
    DC.registerCommand(args ->
    {
      final scripts:Array<funkin.modding.lua.LuaScript> = luaScripts();
      DC.logInfo(scripts.length == 0 ? 'No Lua scripts running' : [for (i in 0...scripts.length) '$i: ${scripts[i].path}'].join('\n'));
    }, 'luascripts', 'ls', 'Lists the running song scripts');
    #end
  }

  #if FEATURE_LUA
  static function luaScripts():Array<funkin.modding.lua.LuaScript>
  {
    final manager:Null<funkin.modding.lua.LuaScriptManager> = funkin.modding.lua.LuaScriptManager.current;
    if (manager == null) return [];
    return [for (script in manager.scripts) if (!script.closed && !script.isPython && !script.isJavaScript) script];
  }

  static function findLuaScript(scripts:Array<funkin.modding.lua.LuaScript>, query:String):Null<funkin.modding.lua.LuaScript>
  {
    final index:Null<Int> = Std.parseInt(query);
    if (index != null && Std.string(index) == query) return scripts[index];
    final lower:String = query.toLowerCase();
    for (script in scripts)
      if (haxe.io.Path.withoutDirectory(script.path).toLowerCase() == lower
        || haxe.io.Path.withoutExtension(haxe.io.Path.withoutDirectory(script.path)).toLowerCase() == lower) return script;
    for (script in scripts)
      if (script.path.toLowerCase().indexOf(lower) != -1) return script;
    return null;
  }

  static function luaCommand(args:Array<String>):Void
  {
    final scripts:Array<funkin.modding.lua.LuaScript> = luaScripts();
    if (scripts.length == 0)
    {
      DC.logWarning('No Lua scripts running');
      return;
    }
    var target:Null<funkin.modding.lua.LuaScript> = scripts[0];
    if (args.length > 0 && StringTools.startsWith(args[0], '@'))
    {
      target = findLuaScript(scripts, args.shift().substr(1));
      if (target == null)
      {
        DC.logWarning('No script matches that name, see luascripts');
        return;
      }
    }
    final code:String = args.join(' ');
    if (StringTools.trim(code).length == 0)
    {
      DC.logWarning('Usage: lua <code> or lua @<script> <code>');
      return;
    }
    final result:String = target.eval(code);
    if (StringTools.startsWith(result, 'error: ')) DC.logError(result.substr(7));
    else
      DC.logInfo(result);
  }

  static function luaProfileCommand(args:Array<String>):Void
  {
    final action:String = args.length > 0 ? args[0].toLowerCase() : 'report';
    final count:Int = args.length > 1 ? Std.parseInt(args[1]) ?? 10 : 10;
    final scripts:Array<funkin.modding.lua.LuaScript> = luaScripts();
    switch (action)
    {
      case 'start':
        var started:Int = 0;
        for (script in scripts)
          if (script.startProfiling()) started++;
        if (started == 0) DC.logWarning('No Lua scripts running');
        else
          DC.logConfirmation('Profiling $started Lua scripts, the JIT is off until luaprof stop');
      case 'stop':
        var stopped:Int = 0;
        for (script in scripts)
          if (script.stopProfiling() != null) stopped++;
        DC.logConfirmation(stopped == 0 ? 'Nothing was being profiled' : 'Stopped profiling $stopped Lua scripts, see luaprof report');
      case 'report' | 'self':
        final lines:Array<String> = [];
        for (script in scripts)
        {
          final profiler:Null<hxluajit.wrapper.LuaProfiler> = script.profiler;
          if (profiler == null) continue;
          lines.push('[${profiler.label}]');
          lines.push(profiler.report(count, action == 'self'));
        }
        DC.logInfo(lines.length == 0 ? 'Nothing profiled yet, use luaprof start' : lines.join('\n'));
      default:
        DC.logWarning('Usage: luaprof start, stop, report [count] or self [count]');
    }
  }
  #end

  static function registerMonitors():Void
  {
    DC.monitorFunction(() -> funkin.memory.MemoryManager.summary(), 'Memory');
    DC.monitorFunction(() -> openfl.display.RenderStats.summary(), 'Render');
    DC.monitorFunction(() -> FlxG.state == null ? '' : Type.getClassName(Type.getClass(FlxG.state)), 'State');
    DC.monitorFunction(() -> Math.round(funkin.Conductor.instance.songPosition), 'Song position');
    DC.monitorFunction(() -> polymod.hscript.ScriptErrors.count(), 'Script errors');
  }

  static function forwardScriptErrors():Void
  {
    final previous = polymod.hscript.ScriptErrors.onError;
    polymod.hscript.ScriptErrors.onError = entry ->
    {
      if (previous != null) previous(entry);
      if (entry.count == 1) DC.logError(polymod.hscript.ScriptErrors.describe(entry));
    };
  }

  #if sys
  static function modProfileCommand(args:Array<String>):Void
  {
    var dir:String = lime.system.System.applicationStorageDirectory;
    if (dir == null || dir.length == 0) dir = Sys.getCwd();
    polymod.mods.ModProfiles.file = haxe.io.Path.join([dir, 'mod-profiles.json']);
    final action:String = args.length > 0 ? args[0].toLowerCase() : 'list';
    final name:String = args.slice(1).join(' ');
    switch (action)
    {
      case 'save':
        if (name.length == 0) return DC.logError('Use modprofile save <name>');
        final profile = polymod.mods.ModProfiles.store(name, funkin.modding.PolymodHandler.enabledModIds);
        DC.logConfirmation('Saved "${profile.name}" with ${profile.mods.length} mods');
      case 'load':
        final profile = polymod.mods.ModProfiles.get(name);
        if (profile == null) return DC.logError('No profile named "$name"');
        final status = polymod.mods.ModProfiles.check(profile, funkin.modding.PolymodHandler.getAllModIds());
        funkin.modding.PolymodHandler.enabledModIds = status.available;
        funkin.modding.PolymodHandler.forceReloadAssets();
        DC.logConfirmation('Loaded "${profile.name}": ${status.available.length} mods'
          + (status.missing.length > 0 ? ', missing: ${status.missing.join(', ')}' : ''));
      case 'delete' | 'remove':
        if (polymod.mods.ModProfiles.remove(name)) DC.logConfirmation('Deleted "$name"');
        else
          DC.logError('No profile named "$name"');
      case 'export':
        final profile = polymod.mods.ModProfiles.get(name);
        if (profile == null) return DC.logError('No profile named "$name"');
        final code:String = polymod.mods.ModProfiles.exportCode(profile);
        lime.system.Clipboard.text = code;
        DC.logConfirmation('Copied to the clipboard: $code');
      case 'import':
        final code:String = name.length > 0 ? name : (lime.system.Clipboard.text ?? '');
        final profile = polymod.mods.ModProfiles.importCode(code);
        if (profile == null) DC.logError('That is not a mod profile code');
        else
          DC.logConfirmation('Imported "${profile.name}" with ${profile.mods.length} mods');
      default:
        final profiles = polymod.mods.ModProfiles.list();
        if (profiles.length == 0) return DC.logInfo('No mod profiles yet. Use modprofile save <name>');
        final available:Array<String> = funkin.modding.PolymodHandler.getAllModIds();
        DC.logInfo([
          for (profile in profiles)
          {
            final status = polymod.mods.ModProfiles.check(profile, available);
            '${profile.name}: ${profile.mods.join(', ')}' + (status.missing.length > 0 ? ' (missing ${status.missing.length})' : '');
          }
        ].join('\n'));
    }
  }
  #end

  #if FEATURE_GOOGLE_DRIVE
  static function driveCommand(args:Array<String>):Void
  {
    final report:Null<String>->Void = error -> error == null ? DC.logConfirmation('Google Drive: done') : DC.logError(error);
    final progress:(Int, Int, String) -> Void = (index, total, name) -> DC.logInfo('[${index + 1}/$total] $name');
    final action:String = args.length > 0 ? args[0].toLowerCase() : 'status';
    switch (action)
    {
      case 'client':
        if (args.length < 2 || args[1] == 'clear')
        {
          funkin.api.drive.DriveSync.setClient('');
          DC.logConfirmation('Google Drive client ID cleared, using the build one');
        }
        else
        {
          funkin.api.drive.DriveSync.setClient(args[1], args.length > 2 ? args[2] : null);
          DC.logConfirmation('Google Drive client ID saved');
        }
      case 'signin' | 'login':
        funkin.api.drive.DriveSync.signIn(code -> DC.logInfo('Open ${code.verificationUrl} and enter ${code.userCode}'), error ->
        {
          if (error == null) DC.logConfirmation('Signed in to Google Drive');
          else
            DC.logError(error);
        });
      case 'cancel':
        funkin.api.drive.DriveSync.cancelSignIn();
      case 'signout' | 'logout':
        funkin.api.drive.DriveSync.signOut(() -> DC.logConfirmation('Signed out of Google Drive'));
      case 'backup':
        funkin.api.drive.DriveSync.backupSave(report);
      case 'restore':
        funkin.api.drive.DriveSync.restoreSave(report);
      case 'mods':
        final sub:String = args.length > 1 ? args[1].toLowerCase() : 'list';
        switch (sub)
        {
          case 'backup':
            funkin.api.drive.DriveSync.backupMods(progress, report);
          case 'restore':
            funkin.api.drive.DriveSync.restoreMods(progress, report);
          default:
            funkin.api.drive.DriveSync.remoteMods((files, error) ->
            {
              if (error != null)
              {
                DC.logError(error);
                return;
              }
              DC.logInfo('Local: ${funkin.api.drive.DriveSync.localMods().join(', ')}');
              DC.logInfo('Drive: ${[for (file in files) '${file.name} (${funkin.api.drive.DriveSync.formatBytes(Std.parseFloat(file.size ?? '0'))})'].join(', ')}');
            });
        }
      default:
        if (!funkin.api.drive.DriveSync.configured)
        {
          DC.logInfo('Google Drive has no client ID. Set GOOGLE_DRIVE_CLIENT_ID in .env or use: drive client <id> [secret]');
          return;
        }
        if (!funkin.api.drive.DriveSync.signedIn)
        {
          DC.logInfo('Not signed in. Use: drive signin');
          return;
        }
        funkin.api.drive.DriveSync.account((info, error) -> error == null ? DC.logInfo(info) : DC.logError(error));
    }
  }
  #end
}
#end
