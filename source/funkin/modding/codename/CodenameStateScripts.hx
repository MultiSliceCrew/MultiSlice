package funkin.modding.codename;

import flixel.FlxState;
import flixel.FlxSubState;
import funkin.modding.codename.CodenameEvents;
import funkin.ui.MusicBeatState;
import funkin.ui.MusicBeatSubState;

using StringTools;

class CodenameStateScripts
{
  static final STATE_ALIASES:Map<String, Array<String>> = [
    'GameOverSubState' => ['GameOverSubstate'],
    'PauseSubState' => ['PauseSubstate'],
    'MainMenuState' => ['MainMenu'],
    'OptionsState' => ['OptionsMenu']
  ];

  public final state:FlxState;

  public final scripts:Array<CodenameScript> = [];

  final drawEvent:CodenameEvent = new CodenameEvent();

  var postCreated:Bool = false;

  public function new(state:FlxState)
  {
    this.state = state;
  }

  public static function attach(state:FlxState):Null<CodenameStateScripts>
  {
    if (Std.isOfType(state, funkin.play.PlayState)) return null;
    CodenameGlobalScript.ensure();
    final names:Array<String> = namesFor(state);
    var result:Null<CodenameStateScripts> = null;
    for (name in names)
    {
      final path:Null<String> = CodenameScriptManager.findScript('data/states/$name');
      if (path == null) continue;
      if (result == null) result = new CodenameStateScripts(state);
      result.load(path);
    }
    return result;
  }

  static function namesFor(state:FlxState):Array<String>
  {
    if (Std.isOfType(state, CodenameModState)) return [(cast state : CodenameModState).stateName];
    if (Std.isOfType(state, CodenameModSubState)) return [(cast state : CodenameModSubState).stateName];
    final shortName:String = Type.getClassName(Type.getClass(state)).split('.').pop();
    final names:Array<String> = [shortName];
    for (alias in STATE_ALIASES.get(shortName) ?? [])
      if (!names.contains(alias)) names.push(alias);
    return names;
  }

  public static function createScript(path:String, parent:Dynamic):Null<CodenameScript>
  {
    var source:Null<String> = null;
    try
    {
      source = openfl.utils.Assets.getText(path);
    }
    catch (_:Dynamic)
    {
      source = null;
    }
    if (source == null) return null;
    final script:CodenameScript = new CodenameScript(path, CodenameScriptManager.report);
    script.interp.setParent(parent);
    script.set('state', parent);
    script.set('importScript', (target:String) ->
    {
      final found:Null<String> = CodenameScriptManager.findScript(target);
      if (found == null) return null;
      final imported:Null<CodenameScript> = createScript(found, parent);
      imported?.call('create');
      return imported;
    });
    if (Std.isOfType(parent, CodenameModState)) script.set('data', (cast parent : CodenameModState).data);
    if (Std.isOfType(parent, CodenameModSubState)) script.set('data', (cast parent : CodenameModSubState).data);
    if (!script.execute(source)) return null;
    return script;
  }

  function load(path:String):Void
  {
    final script:Null<CodenameScript> = createScript(path, state);
    if (script != null) scripts.push(script);
  }

  public function call(name:String, ?args:Array<Dynamic>):Void
  {
    var i:Int = 0;
    while (i < scripts.length)
    {
      final script:CodenameScript = scripts[i];
      if (script.closed)
      {
        scripts.splice(i, 1);
        continue;
      }
      i++;
      if (script.exists(name)) script.call(name, args ?? []);
    }
  }

  public function event<T:CodenameEvent>(name:String, event:T):T
  {
    call(name, [event]);
    return event;
  }

  public function update(elapsed:Float):Void
  {
    if (!postCreated)
    {
      postCreated = true;
      call('postCreate');
    }
    call('update', [elapsed]);
  }

  public function draw():Bool
  {
    drawEvent.cancelled = false;
    call('draw', [drawEvent]);
    return !drawEvent.cancelled;
  }

  public function postDraw():Void
  {
    call('postDraw', [drawEvent]);
  }

  public function beatHit(beat:Int):Void
  {
    call('beatHit', [beat]);
    if (beat >= 0 && beat % 4 == 0) call('measureHit', [Std.int(beat / 4)]);
  }

  public function openSubState(substate:FlxSubState):Bool
  {
    return !event('onOpenSubState', new CodenameStateEvent(substate)).cancelled;
  }

  public function closeSubState(substate:Null<FlxSubState>):Bool
  {
    return !event('onCloseSubState', new CodenameStateEvent(substate)).cancelled;
  }

  public function destroy():Void
  {
    call('destroy');
    scripts.resize(0);
  }
}

class CodenameGlobalScript
{
  static var scripts:Array<CodenameScript> = [];

  static var dirty:Bool = true;

  static var hooked:Bool = false;

  public static function invalidate():Void
  {
    dirty = true;
  }

  public static function ensure():Void
  {
    if (!dirty) return;
    dirty = false;
    call('destroy');
    scripts = [];
    hook();
    for (path in globalPaths())
    {
      final script:Null<CodenameScript> = CodenameStateScripts.createScript(path, null);
      if (script == null) continue;
      script.set('state', FlxG.state);
      scripts.push(script);
    }
  }

  static function globalPaths():Array<String>
  {
    final result:Array<String> = [];
    final legacy:Null<String> = CodenameScriptManager.findScript('data/global');
    if (legacy != null) result.push(legacy);
    final found:Array<String> = [];
    for (path in openfl.utils.Assets.list())
    {
      final lower:String = path.toLowerCase();
      if (!CodenameScriptManager.EXTENSIONS.exists(ext -> lower.endsWith(ext))) continue;
      final fileName:String = path.split('/').pop();
      if (path.startsWith('assets/data/globals/') && !fileName.startsWith('LIB_')) found.push(path);
      else if (path.startsWith('assets/data/global/LIB_') && path.substr('assets/data/global/'.length).indexOf('/') < 0) found.push(path);
    }
    found.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
    for (path in found)
      if (!result.contains(path)) result.push(path);
    return result;
  }

  static function hook():Void
  {
    if (hooked) return;
    hooked = true;
    FlxG.signals.preStateSwitch.add(() -> call('preStateSwitch'));
    FlxG.signals.preStateCreate.add((state:FlxState) -> call('preStateCreate', [state]));
    FlxG.signals.postStateSwitch.add(() ->
    {
      ensure();
      for (script in scripts) script.set('state', FlxG.state);
      call('postStateSwitch');
    });
    FlxG.signals.preUpdate.add(() ->
    {
      call('preUpdate', [FlxG.elapsed]);
      call('update', [FlxG.elapsed]);
    });
    FlxG.signals.postUpdate.add(() -> call('postUpdate', [FlxG.elapsed]));
    FlxG.signals.preDraw.add(() -> call('preDraw'));
    FlxG.signals.postDraw.add(() -> call('postDraw'));
    FlxG.signals.focusGained.add(() -> call('focusGained'));
    FlxG.signals.focusLost.add(() -> call('focusLost'));
    FlxG.signals.gameResized.add((width:Int, height:Int) -> call('gameResized', [width, height]));
    Conductor.beatHit.add(() -> call('beatHit', [Conductor.instance.currentBeat]));
    Conductor.stepHit.add(() -> call('stepHit', [Conductor.instance.currentStep]));
  }

  public static function call(name:String, ?args:Array<Dynamic>):Void
  {
    if (scripts.length == 0) return;
    var i:Int = 0;
    while (i < scripts.length)
    {
      final script:CodenameScript = scripts[i];
      if (script.closed)
      {
        scripts.splice(i, 1);
        continue;
      }
      i++;
      if (script.exists(name)) script.call(name, args ?? []);
    }
  }
}

class CodenameModState extends MusicBeatState
{
  public final stateName:String;

  public final data:Dynamic;

  public function new(stateName:String, ?data:Dynamic)
  {
    super();
    this.stateName = stateName;
    this.data = data;
  }
}

class CodenameModSubState extends MusicBeatSubState
{
  public final stateName:String;

  public final data:Dynamic;

  public function new(stateName:String, ?data:Dynamic)
  {
    super();
    this.stateName = stateName;
    this.data = data;
  }
}
