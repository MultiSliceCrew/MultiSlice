package funkin.util;

#if (FLX_DEBUG && FLX_HSCRIPT_LIB)
import flixel.FlxG;
import hscript.Inspect;

class ConsoleCommands
{
  public static function init():Void
  {
    FlxG.console.registerFunction('inspect', (value:Dynamic, ?depth:Int) -> Inspect.valueToString(value, depth ?? 3, 40));
    FlxG.console.registerFunction('fields', (value:Dynamic, ?prefix:String) -> Inspect.complete(value, prefix ?? ''));
    FlxG.console.registerFunction('typeOf', (value:Dynamic) -> Inspect.typeName(value));
    FlxG.console.registerFunction('memory', () -> funkin.memory.MemoryManager.summary());
    FlxG.console.registerFunction('memoryReport', () -> funkin.memory.MemoryManager.saveReport() ?? funkin.memory.MemoryManager.report());
    FlxG.console.registerFunction('trimMemory', (?aggressive:Bool) -> funkin.memory.MemoryManager.format(funkin.memory.MemoryManager.trim(aggressive == true)));
    FlxG.console.registerFunction('state', () -> FlxG.state);
    FlxG.console.registerFunction('scriptProfile', (?enabled:Bool) ->
    {
      if (enabled == false) polymod.hscript.ScriptProfiler.stop();
      else
        polymod.hscript.ScriptProfiler.start();
      return polymod.hscript.ScriptProfiler.enabled;
    });
    FlxG.console.registerFunction('scriptReport', (?limit:Int, ?sortBy:String) -> polymod.hscript.ScriptProfiler.report(limit ?? 15, sortBy ?? 'total'));
    FlxG.console.registerFunction('scriptErrors', (?limit:Int) -> polymod.hscript.ScriptErrors.report(limit ?? 10));
    FlxG.console.registerFunction('clearScriptErrors', () -> polymod.hscript.ScriptErrors.clear());
    FlxG.console.registerFunction('timeLimit', (seconds:Float) ->
    {
      flixel.system.debug.console.ConsoleUtil.interp.timeLimit = seconds;
      return seconds;
    });
  }
}
#end
