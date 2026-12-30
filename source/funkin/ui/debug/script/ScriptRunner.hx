package funkin.ui.debug.script;

import funkin.ui.debug.script.ScriptTemplates.ScriptLanguage;

class ScriptRunner
{
  static final CALLBACKS:Array<{name:String, args:Array<Dynamic>}> = [
    {name: 'onCreate', args: []},
    {name: 'onCreatePost', args: []},
    {name: 'onSongStart', args: []},
    {name: 'onBeatHit', args: [0]},
    {name: 'onUpdate', args: [1 / 60]}
  ];

  public static function canRun(language:ScriptLanguage):Bool
  {
    if (language == MULTISCRIPT) return #if FEATURE_MULTISCRIPT true #else false #end;
    return language != HSCRIPT && #if FEATURE_LUA true #else false #end;
  }

  public static function run(name:String, text:String, language:ScriptLanguage, log:String->Void):Void
  {
    log('--- $name ---');
    final started:Float = haxe.Timer.stamp();
    if (language == MULTISCRIPT) runMultiScript(name, text, log);
    else
      runLua(name, text, language, log);
    log('--- finished in ${Math.round((haxe.Timer.stamp() - started) * 1000)} ms ---');
  }

  static function runLua(name:String, text:String, language:ScriptLanguage, log:String->Void):Void
  {
    #if FEATURE_LUA
    final previous = funkin.modding.lua.LuaScript.onError;
    funkin.modding.lua.LuaScript.onError = (_, message) -> log('ERROR: $message');
    final print = (args:Array<Dynamic>) ->
    {
      log([for (arg in args) Std.string(arg)].join('\t'));
      return (null : Dynamic);
    };
    final script = new funkin.modding.lua.LuaScript(name, text, function(target):Void
    {
      target.set('version', Constants.VERSION);
      target.set('engine', funkin.modding.MultiSlice.ENGINE_NAME);
      target.set('platform', funkin.modding.MultiSlice.getPlatform());
      target.set('mobile', funkin.modding.MultiSlice.isMobile());
      target.set('luau', language == LUAU);
      target.set('songId', 'editor');
      target.set('songName', 'Editor');
      target.set('screenWidth', FlxG.width);
      target.set('screenHeight', FlxG.height);
      target.set('curBeat', 0);
      target.set('curStep', 0);
      for (entry in ScriptApi.functions)
      {
        final functionName:String = entry.name;
        target.addCallback(functionName, function(args:Array<Dynamic>):Dynamic
        {
          log('  > $functionName(${[for (arg in args) format(arg)].join(', ')})');
          return null;
        });
      }
      target.addCallback('print', print);
      target.addCallback('debugPrint', print);
    });
    if (!script.closed)
    {
      for (callback in CALLBACKS)
      {
        if (!script.exists(callback.name)) continue;
        log('calling ${callback.name}(${callback.args.join(', ')})');
        script.call(callback.name, callback.args);
      }
    }
    script.close();
    funkin.modding.lua.LuaScript.onError = previous;
    #end
  }

  static function runMultiScript(name:String, text:String, log:String->Void):Void
  {
    #if FEATURE_MULTISCRIPT
    try
    {
      final script:multiscript.MultiScript = multiscript.MultiScript.fromSource(text, name);
      script.onPrint = message -> log(message);
      script.blockedTypes = funkin.modding.multiscript.MultiScriptManager.BLOCKED_TYPES;
      script.set('game', null);
      script.execute();
      for (callback in ['main', 'onCreate'])
      {
        if (!script.exists(callback)) continue;
        log('calling $callback()');
        final result:Dynamic = script.call(callback);
        if (result != null) log('= ' + script.runtime.stringify(result));
      }
    }
    catch (e:multiscript.MSError)
    {
      log('ERROR: line ${e.line}: ${e.reason}');
    }
    catch (e:haxe.Exception)
    {
      log('ERROR: ${e.message}');
    }
    #end
  }

  static function format(value:Dynamic):String
  {
    if (value == null) return 'nil';
    if (Std.isOfType(value, String)) return '"$value"';
    return Std.string(value);
  }
}
