package funkin.util;

import lime.debug.Debug;
import lime.debug.DebugLog;
import lime.debug.DebugServer;
import lime.debug.Watch;

class DebugTools
{
  public static inline final DEFAULT_PORT:Int = 7171;

  static inline final GC_COLLECTIONS:Int = 10;
  static inline final GC_LAST_PAUSE_MS:Int = 12;
  static inline final GC_TOTAL_PAUSE_MS:Int = 13;
  static inline final GC_MAX_PAUSE_MS:Int = 14;
  static inline final GC_RESET_PAUSES:Int = 17;

  static var started:Bool = false;

  public static function init():Void
  {
    if (!Debug.ENABLED || started) return;
    started = true;

    Debug.init({
      dumpFolder: haxe.io.Path.join([funkin.util.logging.CrashHandler.LOG_FOLDER, 'dumps']),
      shortcuts: false,
      builtInWatches: true
    });
    DebugLog.printToConsole = false;

    Watch.add('fps', () -> Math.round(1 / Math.max(0.0001, FlxG.elapsed)), 'game');
    Watch.add('state', () -> Type.getClassName(Type.getClass(FlxG.state)), 'game');
    Watch.add('song position', () -> Math.round(funkin.Conductor.instance.songPosition), 'game');
    Watch.add('texture memory MB', () -> Math.round(funkin.graphics.TextureBudget.used() / 10485.76) / 100, 'memory');
    Watch.add('gpu memory MB', () -> Math.round(openfl.display.RenderStats.gpuMemory / 10485.76) / 100, 'memory');
    Watch.add('memory pressure', () -> lime.system.MemoryMonitor.pressure.toString(), 'memory');
    lime.system.FrameStats.start();
    Watch.add('1% low fps', () -> Math.round(lime.system.FrameStats.low1), 'game');
    Watch.add('frame hitches', () -> lime.system.FrameStats.hitches, 'game');
    Watch.add('draw calls', () -> openfl.display.RenderStats.drawCalls, 'render');
    Watch.add('texture uploads', () -> openfl.display.RenderStats.textureUploads, 'render');
    Watch.add('upload frames', () -> openfl.display.RenderStats.uploadFrames, 'render');
    lime.app.Lifecycle.start();
    lime.ui.InputIdle.start();
    Watch.add('idle seconds', () -> Math.round(lime.ui.InputIdle.seconds), 'game');
    Watch.add('last input', () -> (lime.ui.InputIdle.lastKind : String), 'game');
    Debug.command('lifecycle', args -> lime.app.Lifecycle.report() + ', idle ${Math.round(lime.ui.InputIdle.seconds)}s, ${lime.ui.InputIdle.inputs} inputs, last ${(lime.ui.InputIdle.lastKind : String)}', 'Time in background, idle time and the last kind of input');
    Debug.command('bakeatlas', args ->
    {
      final off:Bool = args.length > 0 && args[0] == 'off';
      final scale:Float = args.length > 0 && !off ? Std.parseFloat(args[0]) : 1;
      var sprites:Int = 0;
      var frames:Int = 0;
      var memory:Float = 0;
      function visit(basic:flixel.FlxBasic):Void
      {
        if (basic == null || !basic.exists) return;
        if (basic is animate.FlxAnimate)
        {
          final sprite:animate.FlxAnimate = cast basic;
          if (sprite.isAnimate)
          {
            if (off) sprite.unbake();
            else
            {
              frames += sprite.bake(null, Math.isNaN(scale) || scale <= 0 ? 1 : scale);
              if (sprite.baked != null) memory += sprite.baked.memory;
            }
            sprites++;
          }
        }
        if (basic is flixel.group.FlxGroup.FlxTypedGroup)
        {
          final group:flixel.group.FlxGroup.FlxTypedGroup<flixel.FlxBasic> = cast basic;
          for (member in group.members) visit(member);
        }
        else if (basic is flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup)
        {
          final group:flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup<flixel.FlxSprite> = cast basic;
          for (member in group.members) visit(member);
        }
      }
      visit(FlxG.state);
      if (off) return 'unbaked $sprites atlas sprites';
      return 'baked $frames frames in $sprites atlas sprites, ${Math.round(memory / 10485.76) / 100}MB';
    }, 'Bakes texture atlas animations into spritesheets for faster drawing, OFF to undo, or a scale like 0.5');
    #if (cpp && miniaudio)
    Debug.command('loudness', args ->
    {
      final music = FlxG.sound.music;
      if (music == null) return 'no music playing';
      @:privateAccess
      final sound:Null<openfl.media.Sound> = music._sound;
      @:privateAccess
      final buffer:Null<lime.media.AudioBuffer> = sound != null ? sound.__buffer : null;
      if (buffer == null || buffer.data == null) return 'the music is streamed, nothing to analyze';
      final bytes:haxe.io.Bytes = buffer.data.buffer;
      final analysis = miniaudio.MiniAudioAnalysis.pcm(bytes, buffer.bitsPerSample, buffer.channels, buffer.sampleRate, 0, buffer.data.byteOffset, buffer.data.byteLength);
      if (analysis == null) return 'could not analyze the music';
      final target:Float = args.length > 0 ? Std.parseFloat(args[0]) : -14;
      final gain:Float = analysis.gainTo(Math.isNaN(target) ? -14 : target);
      return analysis.toString() + ', gain to ${Math.isNaN(target) ? -14 : target}dB: ${Math.round(gain * 100) / 100}x' + (analysis.clipping ? ', clipping' : '');
    }, 'Measures the loudness of the music playing and the gain to a target level, -14 dB by default');
    #end
    Debug.command('shadercache', args ->
    {
      if (args.length > 0 && args[0] == 'clear') return 'removed ${openfl.display.ShaderCache.clear()} cached shaders';
      if (args.length > 0 && (args[0] == 'on' || args[0] == 'off')) openfl.display.ShaderCache.enabled = args[0] == 'on';
      return openfl.display.ShaderCache.report();
    }, 'Shows the compiled shader cache, ON or OFF to toggle it, CLEAR to empty it');
    #if (cpp && FEATURE_MINIAUDIO)
    Debug.command('latencytest', args ->
    {
      funkin.audio.CalibratedAudio.init();
      final probe = new miniaudio.MiniAudioLatencyProbe();
      if (args.length > 0)
      {
        final rounds:Null<Int> = Std.parseInt(args[0]);
        if (rounds != null && rounds > 1) probe.rounds = rounds;
      }
      final pump:Void->Void = probe.update;
      probe.onRound = (round, value) -> funkin.ui.debug.FunkinDebugDisplay.lastProbe = 'click ${round + 1}: ${Math.round(value)} ms';
      probe.onComplete = result ->
      {
        FlxG.signals.postUpdate.remove(pump);
        funkin.ui.debug.FunkinDebugDisplay.lastProbe = switch (result.state)
        {
          case DONE: '${Math.round(result.roundTrip)} ms trip, ~${Math.round(result.outputLatency)} ms out';
          default: result.toString();
        };
        DebugLog.log(INFO, 'latency test ' + result.toString(), 'audio');
      };
      final begin:Void->Bool = () ->
      {
        if (!probe.start()) return false;
        FlxG.signals.postUpdate.add(pump);
        return true;
      };
      #if android
      final permission:String = 'android.permission.RECORD_AUDIO';
      if (!androidmanager.tools.PermissionUtils.hasPermission(permission))
      {
        androidmanager.tools.PermissionUtils.requestPermission(permission, _ ->
        {
          if (!androidmanager.tools.PermissionUtils.hasPermission(permission)) funkin.ui.debug.FunkinDebugDisplay.lastProbe = 'no microphone permission';
          else if (!begin()) funkin.ui.debug.FunkinDebugDisplay.lastProbe = probe.toString();
        });
        return 'asking for the microphone, run latencytest again if nothing happens';
      }
      #end
      if (!begin()) return 'latency test ' + probe.toString();
      return 'listening for ${probe.rounds} clicks, keep the phone quiet and the speaker on';
    }, 'Measures the audio round trip by playing clicks and hearing them with the microphone, then shows it in the Audio debug display');
    #end
    #if cpp
    final cpuLoad = new hxcpp.Cpu.CpuLoad();
    FlxG.signals.postDraw.add(() -> cpuLoad.sample());
    Watch.add('main thread cpu %', () -> Math.round(cpuLoad.average * 100), 'game');
    Debug.command('cpu', args ->
    {
      if (args.length > 0 && args[0] == 'pin') return hxcpp.Cpu.pinToFastCores() ? 'main thread pinned to cores ' + hxcpp.Cpu.performanceCores().join(',') : 'could not pin, the cores are alike or pinning is not supported';
      if (args.length > 0 && args[0] == 'unpin') return hxcpp.Cpu.unpin() ? 'main thread can use every core' : 'could not unpin';
      return hxcpp.Cpu.report() + ', main thread busy ${Math.round(cpuLoad.average * 100)}% (peak ${Math.round(cpuLoad.peak * 100)}%)';
    }, 'CPU cores, frequencies and main thread load, PIN to move the main thread to the fast cores, UNPIN to undo');
    #end
    #if ios
    Debug.command('iosmemory', args -> ios.device.Memory.report(), 'iOS memory footprint, what is left before iOS stops the game and memory warnings');
    #end
    #if sys
    Debug.command('livereload', args ->
    {
      if (args.length > 0 && (args[0] == 'on' || args[0] == 'off')) funkin.modding.ModLiveReload.enabled = args[0] == 'on';
      return funkin.modding.ModLiveReload.report();
    }, 'Watches mod folders and applies image and Lua changes while you play, ON or OFF to toggle it');
    Debug.command('modexport', args ->
    {
      if (args.length == 0) return 'usage: modexport <mod id>';
      final meta = funkin.modding.PolymodHandler.getMetadataByModId(args[0]);
      if (meta == null || meta.modPath == null) return 'no mod with the id ${args[0]}';
      try
      {
        final out:String = haxe.io.Path.join([haxe.io.Path.directory(haxe.io.Path.removeTrailingSlashes(meta.modPath)), '_exports']);
        final result = polymod.mods.ModExporter.exportMod(meta.modPath, out, meta.modVersion == null ? null : meta.modVersion.toString());
        return 'exported ${result.files} files (${Math.round(result.bytes / 1024)} KB) to ${result.path}' + (result.skipped.length > 0 ? ', could not read ' + result.skipped.join(', ') : '');
      }
      catch (e:Dynamic)
      {
        return 'export failed: $e';
      }
    }, 'Zips a mod folder without the files the engine made, ready to share, into the _exports folder next to the mods');
    Debug.command('autosave', args ->
    {
      final action:String = args.length > 0 ? args[0].toLowerCase() : 'status';
      switch (action)
      {
        case 'now':
          return funkin.save.AutoSave.saveNow('console', true) ? 'saved' : 'save failed';
        case 'backup':
          return funkin.save.AutoSave.writeBackup() ? 'backup written to ${funkin.save.AutoSave.backupFolder()}' : 'backup failed';
        case 'backups':
          final backups = funkin.save.AutoSave.listBackups();
          if (backups.length == 0) return 'no backups yet';
          return [for (i => backup in backups) '$i: ${Date.fromTime(backup.time).toString()} (${Math.round(backup.size / 1024)} KB)'].join('\n');
        case 'restore':
          final index:Int = args.length > 1 ? (Std.parseInt(args[1]) ?? -1) : 0;
          return funkin.save.AutoSave.restoreBackup(index) ? 'restored backup $index, restart the game to reload every menu' : 'no valid backup $index';
        case 'interval':
          final minutes:Int = args.length > 1 ? (Std.parseInt(args[1]) ?? 2) : 2;
          funkin.save.AutoSave.intervalMinutes = minutes;
          return minutes == 0 ? 'timed auto save off' : 'auto save every $minutes min';
        default:
          final last:Float = funkin.save.AutoSave.lastSaveTime;
          return 'every ${funkin.save.AutoSave.intervalMinutes} min, ${funkin.save.AutoSave.saveCount} saves, ${funkin.save.AutoSave.skippedCount} skipped with no changes, last '
            + (last > 0 ? Date.fromTime(last).toString() + ' (${funkin.save.AutoSave.lastReason})' : 'never')
            + (funkin.save.AutoSave.pendingReason != null ? ', waiting to save (${funkin.save.AutoSave.pendingReason})' : '');
      }
    }, 'Auto save: autosave [status|now|backup|backups|restore <n>|interval <minutes>]');
    Debug.command('update', args ->
    {
      final action:String = args.length > 0 ? args[0].toLowerCase() : 'check';
      switch (action)
      {
        case 'beta':
          funkin.util.updates.UpdateManager.beta = !funkin.util.updates.UpdateManager.beta;
          return 'beta updates ' + (funkin.util.updates.UpdateManager.beta ? 'on' : 'off');
        case 'unskip':
          funkin.util.updates.UpdateManager.skip('');
          return 'no version is skipped now';
        default:
      }
      funkin.util.updates.UpdateManager.check(release ->
      {
        if (release == null)
        {
          switch (funkin.util.updates.UpdateManager.state)
          {
            case Failed(message): DebugLog.log(ERROR, 'update check failed: $message', 'update');
            default: DebugLog.log(INFO, 'up to date (${funkin.util.updates.UpdateManager.currentVersion}' + (funkin.util.updates.UpdateManager.latest != null ? ', newest ${funkin.util.updates.UpdateManager.latest.version})' : ')'), 'update');
          }
          return;
        }
        DebugLog.log(INFO, 'update ${release.version} available, you have ${funkin.util.updates.UpdateManager.currentVersion}', 'update');
        if (action == 'install') funkin.util.updates.UpdateManager.install(release, error -> DebugLog.log(ERROR, 'update failed: $error', 'update'));
        else if (action == 'show' && FlxG.state != null) FlxG.state.openSubState(new funkin.ui.updates.UpdatePopup(release));
      });
      return 'checking GitHub releases...';
    }, 'Checks GitHub for a newer MultiSlice: update [check|show|install|beta|unskip]');
    Debug.command('modpack', args ->
    {
      final action:String = args.length > 0 ? args[0].toLowerCase() : '';
      final rest:String = args.slice(1).join(' ');
      final exports:String = haxe.io.Path.join([funkin.modding.PolymodHandler.MOD_FOLDER, '_exports']);
      switch (action)
      {
        case 'export':
          final ids:Array<String> = funkin.modding.PolymodHandler.enabledModIds.copy();
          if (ids.length == 0) return 'enable some mods first';
          final name:String = rest.length > 0 ? rest : 'Modpack';
          final folders:Array<String> = [];
          for (id in ids)
          {
            final meta = funkin.modding.PolymodHandler.getMetadataByModId(id);
            if (meta != null && meta.modPath != null) folders.push(haxe.io.Path.withoutDirectory(haxe.io.Path.removeTrailingSlashes(meta.modPath)));
          }
          try
          {
            final safe:String = ~/[^A-Za-z0-9._-]+/g.replace(name, '_');
            final result = polymod.mods.ModPack.export(funkin.modding.PolymodHandler.MOD_FOLDER, folders, haxe.io.Path.join([exports, '$safe.zip']), name, null, null, folders);
            return 'packed ${folders.length} mods (${Math.round(result.bytes / 1024)} KB) into ${result.path}' + (result.skipped.length > 0 ? ', skipped ' + result.skipped.join(', ') : '');
          }
          catch (e:Dynamic)
          {
            return 'modpack failed: $e';
          }
        case 'info':
          final manifest = polymod.mods.ModPack.inspect(rest);
          if (manifest == null) return 'not a modpack: $rest';
          return '${manifest.name}: ' + [for (mod in manifest.mods) mod.id + (mod.version != null ? ' ${mod.version}' : '')].join(', ');
        case 'install':
          funkin.modding.install.ModInstaller.installArchive(rest, haxe.io.Path.withoutExtension(haxe.io.Path.withoutDirectory(rest)), false, _ -> {},
            paths -> DebugLog.log(INFO, 'installed ${paths.length} mods from the modpack', 'mods'),
            error -> DebugLog.log(ERROR, 'modpack install failed: $error', 'mods'));
          return 'installing $rest...';
        default:
          return 'usage: modpack export <name> | info <zip> | install <zip>';
      }
    }, 'Packs the enabled mods and their order into one zip to share, or installs a modpack zip');
    #end
    Debug.command('chartrate', args ->
    {
      final game = funkin.play.PlayState.instance;
      final chart = game?.currentChart;
      if (game == null || chart == null) return 'open a song first';
      final opponent:Bool = args.length > 0 && args[0] == 'opponent';
      final notes:Array<moonchart.formats.BasicFormat.BasicNote> = [
        for (note in chart.notes)
          if ((note.data >= 4) == opponent) {time: note.time, lane: note.data % 4, length: note.length, type: note.kind ?? ''}
      ];
      final rating = moonchart.backend.ChartRating.rate(game.currentDifficulty, notes);
      final p = rating.patterns;
      return '${game.currentSong?.songName ?? 'song'} ${game.currentDifficulty}: ${rating.rating} ${rating.label}, burst ${rating.burst} nps, stamina ${rating.stamina}, technical ${rating.technical}, jacks ${p.jacks}, trills ${p.trills}, rolls ${p.rolls}, jumps ${p.jumps}, hands ${p.hands}, quads ${p.quads}, holds ${p.holds}';
    }, 'Rates how hard the current chart is with moonchart, OPPONENT to rate the other side');
    Debug.command('modupdates', args ->
    {
      if (args.length > 0 && args[0] == 'auto')
      {
        if (args.length > 1) funkin.modding.ModUpdates.autoCheck = args[1] == 'on';
        return 'daily check ' + (funkin.modding.ModUpdates.autoCheck ? 'on' : 'off');
      }
      if (args.length > 0 && args[0] == 'show') return funkin.modding.ModUpdates.report();
      funkin.modding.ModUpdates.check();
      return 'checking ${[for (id in funkin.modding.ModUpdates.sources().keys()) id].length} GameBanana mods and ${funkin.modding.ModUpdates.directSources().length} with an updateUrl, use modupdates show for the list';
    }, 'Checks GameBanana and the updateUrl of installed mods for newer versions, SHOW for the last result, AUTO ON or OFF for the daily check');
    Debug.command('modperms', args ->
    {
      if (args.length == 0)
      {
        final lines:Array<String> = [];
        for (meta in funkin.modding.PolymodHandler.getAllMods())
        {
          final summary = polymod.mods.ModPermissions.summary(meta);
          if (summary.length == 0) continue;
          lines.push(meta.id + ': ' + [for (entry in summary) '${entry.permission.id} ${entry.allowed ? 'yes' : 'no'}${entry.state == polymod.mods.ModPermissions.ModPermissionState.UNDECIDED ? ' (not answered)' : ''}'].join(', '));
        }
        return lines.length == 0 ? 'no mod asks for permissions' : lines.join('\n');
      }
      final modId:String = args[0];
      final action:String = args.length > 1 ? args[1].toLowerCase() : 'show';
      final permission:Null<String> = args.length > 2 ? args[2] : null;
      final meta = funkin.modding.PolymodHandler.getMetadataByModId(modId);
      if (meta == null) return 'no mod $modId';
      switch (action)
      {
        case 'grant':
          if (permission == null) polymod.mods.ModPermissions.grantAll(meta);
          else
            polymod.mods.ModPermissions.grant(modId, permission);
        case 'deny':
          if (permission == null) return 'name the permission to deny';
          polymod.mods.ModPermissions.deny(modId, permission);
        case 'revoke':
          polymod.mods.ModPermissions.revoke(modId, permission);
        default:
      }
      final summary = polymod.mods.ModPermissions.summary(meta);
      if (summary.length == 0) return '$modId asks for no permissions';
      return [for (entry in summary) '${entry.permission.title} (${entry.permission.id}): ${entry.allowed ? 'allowed' : 'blocked'}, ${entry.state} - ${entry.permission.description}'].join('\n');
    }, 'Mod permissions: modperms [mod] [grant|deny|revoke] [permission]');
    Debug.command('modorder', args ->
    {
      if (args.length > 0 && args[0] == 'fix')
      {
        final report = funkin.modding.PolymodHandler.analyzeLoadOrder();
        if (report == null) return 'could not read the mods';
        final ids:Array<String> = report.order.concat([for (id in report.toEnable) if (!report.order.contains(id)) id]);
        funkin.modding.PolymodHandler.enabledModIds = polymod.mods.ModLoadOrder.sortIds(ids, funkin.modding.PolymodHandler.getAllMods());
        return 'enabled ${report.toEnable.length} missing dependencies and sorted the mods, reload with F5: ' + funkin.modding.PolymodHandler.enabledModIds.join(' > ');
      }
      final report = funkin.modding.PolymodHandler.analyzeLoadOrder();
      return report == null ? 'could not read the mods' : polymod.mods.ModLoadOrder.summary(report) + '\nOrder: ' + report.order.join(' > ');
    }, 'Shows missing dependencies, version problems, mods that do not work together and the load order, FIX to turn on missing dependencies and sort');
    Debug.command('gpuwarm', args ->
    {
      final bitmaps:Array<openfl.display.BitmapData> = [];
      for (graphic in FlxG.bitmap.graphics())
        if (graphic != null && !graphic.isDestroyed && graphic.bitmap != null) bitmaps.push(graphic.bitmap);
      final queued:Int = openfl.display.GPUWarmup.queueAll(bitmaps);
      if (args.length > 0 && args[0] == 'now') openfl.display.GPUWarmup.flush();
      return 'queued $queued, ' + openfl.display.GPUWarmup.report();
    }, 'Uploads cached textures to the GPU ahead of time, NOW to do it at once');
    #if cpp
    Watch.add('gc collections', () -> Std.int(cpp.vm.Gc.memInfo64(GC_COLLECTIONS)), 'memory');
    Watch.add('gc last pause ms', () -> Math.round(cpp.vm.Gc.memInfo64(GC_LAST_PAUSE_MS) * 100) / 100, 'memory');
    Watch.add('gc max pause ms', () -> Math.round(cpp.vm.Gc.memInfo64(GC_MAX_PAUSE_MS) * 100) / 100, 'memory');
    Watch.add('gc alloc MB/s', () -> Math.round(hxcpp.GcStats.allocationRate() / 10485.76) / 100, 'memory');
    Watch.add('gc seconds until collect', () -> Math.round(hxcpp.GcStats.secondsUntilCollect() * 10) / 10, 'memory');
    Watch.add('gc large allocations', () -> Std.int(hxcpp.GcStats.largeAllocations), 'memory');
    FlxG.signals.preUpdate.add(hxcpp.GcStats.beginFrame);
    Debug.command('gcalloc', args ->
    {
      final frame:Float = hxcpp.GcStats.frameAllocatedBytes();
      return 'allocated ${Math.round(hxcpp.GcStats.allocatedBytes / 10485.76) / 100}MB, large ${Math.round(hxcpp.GcStats.largeAllocatedBytes / 10485.76) / 100}MB in ${Std.int(hxcpp.GcStats.largeAllocations)}, last frame ${Math.round(frame / 10.24) / 100}KB, rate ${Math.round(hxcpp.GcStats.allocationRate() / 10485.76) / 100}MB/s, next collect in ${Math.round(hxcpp.GcStats.secondsUntilCollect() * 10) / 10}s';
    }, 'GC allocation stats from hxcpp GcStats');
    Debug.command('gcpauses', args ->
    {
      if (args.length > 0 && args[0] == 'reset') cpp.vm.Gc.memInfo64(GC_RESET_PAUSES);
      final collections:Float = cpp.vm.Gc.memInfo64(GC_COLLECTIONS);
      final total:Float = cpp.vm.Gc.memInfo64(GC_TOTAL_PAUSE_MS);
      return 'collections ${Std.int(collections)}, last ${Math.round(cpp.vm.Gc.memInfo64(GC_LAST_PAUSE_MS) * 100) / 100}ms, max ${Math.round(cpp.vm.Gc.memInfo64(GC_MAX_PAUSE_MS) * 100) / 100}ms, average ${collections > 0 ? Math.round(total / collections * 100) / 100 : 0}ms';
    }, 'GC pause times, gcpauses reset clears the max and total');
    #end

    FlxG.signals.preStateSwitch.add(() -> DebugLog.info('Leaving ${Type.getClassName(Type.getClass(FlxG.state))}', 'state'));
    FlxG.signals.postStateSwitch.add(() -> DebugLog.info('Entered ${Type.getClassName(Type.getClass(FlxG.state))}', 'state'));
    funkin.util.logging.CrashHandler.errorSignal.add(message ->
    {
      DebugLog.error(message, 'crash');
      Debug.dump('crash');
    });

    #if FEATURE_DCONSOLE
    pgr.dconsole.DC.addLogListener(entry -> DebugLog.log(levelOf(entry.level), entry.text, 'console'));
    Debug.command('console', args ->
    {
      pgr.dconsole.DC.eval(args.join(' '));
      return 'ok';
    }, 'Run a dev console command or expression');
    #end
  }

  public static function startServer(port:Int = DEFAULT_PORT):Bool
  {
    if (!Debug.ENABLED) return false;
    init();
    final token:String = randomToken();
    if (!DebugServer.start(port, '0.0.0.0', token)) return false;
    #if FEATURE_DCONSOLE
    DebugServer.text('/console', query ->
    {
      final command:Null<String> = query.get('cmd');
      if (command == null || command.length == 0) throw 'Use /console?cmd=command';
      pgr.dconsole.DC.eval(command);
      return 'ok';
    }, 'Run a dev console command, ?cmd=textures');
    #end
    return true;
  }

  public static function stopServer():Void
  {
    DebugServer.stop();
  }

  public static function address():String
  {
    return 'port ${DebugServer.port}, open http://<device ip>:${DebugServer.port}/?token=${DebugServer.token}';
  }

  static function randomToken():String
  {
    final letters:String = 'abcdefghjkmnpqrstuvwxyz23456789';
    final result:StringBuf = new StringBuf();
    for (i in 0...6)
      result.add(letters.charAt(Std.random(letters.length)));
    return result.toString();
  }

  static function levelOf(level:String):lime.debug.LogLevel
  {
    return switch ((level ?? '').toLowerCase())
    {
      case 'error': ERROR;
      case 'warning' | 'warn': WARN;
      default: INFO;
    };
  }
}
