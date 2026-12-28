package funkin.modding.lua.luaj;

#if FEATURE_LUAJ
import flixel.tweens.FlxEase;
import funkin.modding.lua.LuaFunctions;
import funkin.play.PlayState;
import funkin.play.modchart.ModchartData;
import funkin.play.modchart.ModchartEase;
import funkin.play.modchart.ModchartManager;

typedef LuaJModchartAction =
{
  var beat:Float;
  var length:Float;
  var run:Float->Void;
  var done:Bool;
}

/**
 * What the modchart commands of a .luajxx script use to change the notes of a song.
 */
@:keep
class LuaJModchart
{
  static final eases:Map<String, EaseFunction> = [];

  static final easeNames:haxe.ds.ObjectMap<Dynamic, String> = new haxe.ds.ObjectMap();

  static var customEases:Int = 0;

  final game:PlayState;

  final events:Array<ModchartEventData> = [];

  final live:Map<String, ModchartEventData> = [];

  final actions:Array<LuaJModchartAction> = [];

  var dirty:Bool = false;

  public function new(game:PlayState)
  {
    this.game = game;
  }

  public static function names():Array<String>
  {
    return ModchartData.MODIFIERS.concat([for (name in ModchartData.customModifiers.keys()) name]);
  }

  public static function easeOf(name:String):EaseFunction
  {
    final known:Null<EaseFunction> = eases.get(name);
    if (known != null) return known;
    final ease:EaseFunction = ModchartEase.NAMES.contains(name) ? ModchartEase.get(name) : LuaFunctions.getEase(name);
    ModchartEase.register(name, ease);
    eases.set(name, ease);
    easeNames.set(ease, name);
    return ease;
  }

  static function nameOf(ease:Null<EaseFunction>):String
  {
    if (ease == null) return 'linear';
    final known:Null<String> = easeNames.get(ease);
    if (known != null) return known;
    final name:String = 'luaj${customEases++}';
    ModchartEase.register(name, ease);
    easeNames.set(ease, name);
    return name;
  }

  static function targetOf(player:Int):String
  {
    return player < 0 ? 'both' : (player == 0 ? 'opponent' : 'player');
  }

  static inline function now():Float
  {
    return Conductor.instance.currentBeatTime;
  }

  function manager():ModchartManager
  {
    final current:Null<ModchartManager> = game.modchart;
    if (current != null) return current;
    final created:ModchartManager = new ModchartManager(ModchartData.createEmpty(), game.opponentStrumline, game.playerStrumline);
    game.modchart = created;
    return created;
  }

  function push(event:ModchartEventData):Void
  {
    events.push(event);
    manager().data.events.push(event);
    dirty = true;
  }

  public function addModifier(name:String, ?field:Int):Void {}

  public function ease(name:String, beat:Float, length:Float, value:Float, ease:Null<EaseFunction>, player:Int = -1, field:Int = -1):Void
  {
    push(ModchartData.makeEvent(beat, name, value, length, nameOf(ease), targetOf(player), -1));
  }

  public function add(name:String, beat:Float, length:Float, value:Float, ease:Null<EaseFunction>, player:Int = -1, field:Int = -1):Void
  {
    push(ModchartData.makeEvent(beat, name, value, length, nameOf(ease), targetOf(player), -1, true));
  }

  public function set(name:String, beat:Float, value:Float, player:Int = -1, field:Int = -1):Void
  {
    push(ModchartData.makeEvent(beat, name, value, 0, 'linear', targetOf(player), -1));
  }

  public function setPercent(name:String, value:Float, player:Int = -1, field:Int = -1):Void
  {
    final target:String = targetOf(player);
    final key:String = '$target:$name';
    final event:Null<ModchartEventData> = live.get(key);
    if (event == null)
    {
      final created:ModchartEventData = ModchartData.makeEvent(now(), name, value, 0, 'linear', target, -1);
      live.set(key, created);
      push(created);
      return;
    }
    event.beat = now();
    event.value = value;
    dirty = true;
  }

  public function getPercent(name:String, player:Int = 0, field:Int = 0):Float
  {
    flush();
    return manager().getModifier(name, now(), player != 0, 0);
  }

  public function callback(beat:Float, run:Float->Void, field:Int = -1):Void
  {
    actions.push({beat: beat, length: 0, run: run, done: false});
  }

  public function repeater(beat:Float, length:Float, run:Float->Void, field:Int = -1):Void
  {
    actions.push({beat: beat, length: length, run: run, done: false});
  }

  public function addPlayfield():Void
  {
    throw 'this engine has one group of strums for each player';
  }

  public function update():Void
  {
    if (actions.length == 0) return;
    final beat:Float = now();
    for (action in actions.copy())
    {
      if (action.done || beat < action.beat) continue;
      action.done = beat >= action.beat + action.length;
      action.run(Math.min(beat, action.beat + action.length));
    }
    var i:Int = actions.length;
    while (i-- > 0)
      if (actions[i].done) actions.splice(i, 1);
  }

  public function flush():Void
  {
    if (!dirty) return;
    dirty = false;
    manager().refresh();
  }

  public function destroy():Void
  {
    actions.resize(0);
    live.clear();
    if (events.length == 0) return;
    final current:Null<ModchartManager> = game.modchart;
    if (current != null && current.data != null)
    {
      current.data.events = current.data.events.filter(event -> !events.contains(event));
      current.refresh();
      if (current.data.events.length == 0) current.reset();
    }
    events.resize(0);
  }
}
#end
