package funkin.util;

import lime.debug.Debug;
import lime.debug.DebugLog;
import lime.debug.DebugServer;
import lime.debug.Watch;

class DebugTools
{
  public static inline final DEFAULT_PORT:Int = 7171;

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
    Watch.add('draw calls', () -> openfl.display.RenderStats.drawCalls, 'render');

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
