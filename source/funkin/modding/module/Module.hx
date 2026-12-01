package funkin.modding.module;

import funkin.modding.IScriptedClass.IPlayStateScriptedClass;
import funkin.modding.IScriptedClass.IStateChangingScriptedClass;
import funkin.modding.IScriptedClass.IFreeplayScriptedClass;
import funkin.modding.IScriptedClass.ICharacterSelectScriptedClass;
import funkin.modding.events.ScriptEvent;
import flixel.tweens.FlxTween;
import flixel.util.FlxTimer;
import funkin.save.Save;

/**
 * Parameters used to initialize a module.
 */
typedef ModuleParams =
{
  /**
   * The state this module is associated with.
   * If set, this module will only receive events when the game is in this state.
   */
  ?state:Class<Dynamic>,
  ?states:Array<Class<Dynamic>>,
  ?excludedStates:Array<Class<Dynamic>>,
  ?tags:Array<String>,
  ?active:Bool
}

/**
 * A module is a scripted class which receives all events without requiring a specific context.
 * You may have the module active at all times, or only when another script enables it.
 */
@:nullSafety
class Module implements IPlayStateScriptedClass implements IStateChangingScriptedClass implements IFreeplayScriptedClass implements ICharacterSelectScriptedClass
{
  /**
   * Whether the module is currently active.
   */
  public var active(default, set):Bool = true;

  function set_active(value:Bool):Bool
  {
    if (this.active == value) return value;
    this.active = value;
    if (registered)
    {
      if (value) onActivate();
      else
        onDeactivate();
    }
    return value;
  }

  public var states:Array<Class<Dynamic>> = [];
  public var excludedStates:Array<Class<Dynamic>> = [];
  public var tags:Array<String> = [];

  var registered:Bool = false;
  var ownedTimers:Array<FlxTimer> = [];
  var ownedTweens:Array<FlxTween> = [];

  public var moduleId(default, null):String = 'UNKNOWN';

  /**
   * Determines the order in which modules receive events.
   * You can modify this to change the order in which a given module receives events.
   *
   * Priority 1 is processed before Priority 1000, etc.
   */
  public var priority(default, set):Int = 1000;

  function set_priority(value:Int):Int
  {
    this.priority = value;
    @:privateAccess
    ModuleHandler.reorderModuleCache();
    return value;
  }

  /**
   * The state this module is associated with.
   * If set, this module will only receive events when the game is in this state.
   */
  public var state:Null<Class<Dynamic>> = null;

  /**
   * Called when the module is initialized.
   * It may not be safe to reference other modules here since they may not be loaded yet.
   *
   * NOTE: To make the module start inactive, call `this.active = false` in the constructor.
   */
  public function new(moduleId:String, priority:Int = 1000, ?params:ModuleParams):Void
  {
    this.moduleId = moduleId;
    this.priority = priority;

    if (params != null)
    {
      this.state = params.state ?? null;
      if (params.states != null) this.states = params.states.copy();
      if (params.excludedStates != null) this.excludedStates = params.excludedStates.copy();
      if (params.tags != null) this.tags = params.tags.copy();
      if (params.active != null) this.active = params.active;
    }
  }

  public function hasTag(tag:String):Bool
  {
    return tags.contains(tag);
  }

  public function addTag(tag:String):Void
  {
    if (!tags.contains(tag)) tags.push(tag);
  }

  public function removeTag(tag:String):Void
  {
    tags.remove(tag);
  }

  public function send(name:String, ?data:Dynamic, ?target:String):Int
  {
    return ModuleHandler.sendMessage(moduleId, name, data, target);
  }

  public function callModule(targetId:String, method:String, ?args:Array<Dynamic>):Dynamic
  {
    return ModuleHandler.callModule(targetId, method, args);
  }

  public function getModule(targetId:String):Null<Module>
  {
    return ModuleHandler.getModule(targetId);
  }

  public function getModuleVar(targetId:String, name:String, ?fallback:Dynamic):Dynamic
  {
    return ModuleHandler.getModuleVar(targetId, name, fallback);
  }

  public function setModuleVar(targetId:String, name:String, value:Dynamic):Bool
  {
    return ModuleHandler.setModuleVar(targetId, name, value);
  }

  public function wait(seconds:Float, callback:Void->Void):FlxTimer
  {
    var timer:FlxTimer = new FlxTimer();
    ownedTimers.push(timer);
    timer.start(seconds, function(_) {
      ownedTimers.remove(timer);
      if (active) callback();
    });
    return timer;
  }

  public function every(seconds:Float, callback:Int->Void, loops:Int = 0):FlxTimer
  {
    var timer:FlxTimer = new FlxTimer();
    ownedTimers.push(timer);
    timer.start(seconds, function(t:FlxTimer) {
      if (t.finished) ownedTimers.remove(timer);
      if (active) callback(t.elapsedLoops);
    }, loops);
    return timer;
  }

  public function tween(target:Dynamic, values:Dynamic, duration:Float, ?easeName:String, ?onComplete:Void->Void, delay:Float = 0):FlxTween
  {
    var created:Null<FlxTween> = null;
    created = FlxTween.tween(target, values, duration, {
      ease: HScript.ease(easeName ?? 'linear'),
      startDelay: delay,
      onComplete: function(_) {
        if (created != null) ownedTweens.remove(created);
        if (onComplete != null) onComplete();
      }
    });
    ownedTweens.push(created);
    return created;
  }

  public function cancelAll():Void
  {
    for (timer in ownedTimers)
      timer.cancel();
    for (owned in ownedTweens)
      owned.cancel();
    ownedTimers = [];
    ownedTweens = [];
  }

  function saveKey():String
  {
    return 'module:' + moduleId;
  }

  public function save(key:String, value:Dynamic):Void
  {
    var data:Dynamic = Save.instance.getModOptions(saveKey());
    Reflect.setField(data, key, value);
    Save.instance.setModOptions(saveKey(), data);
  }

  public function load(key:String, ?fallback:Dynamic):Dynamic
  {
    var data:Dynamic = Save.instance.getModOptions(saveKey());
    return Reflect.hasField(data, key) ? Reflect.field(data, key) : fallback;
  }

  public function hasSaved(key:String):Bool
  {
    return Reflect.hasField(Save.instance.getModOptions(saveKey()), key);
  }

  public function clearSave():Void
  {
    Save.instance.setModOptions(saveKey(), {});
  }

  public function onActivate():Void {}

  public function onDeactivate():Void {}

  public function onReady():Void {}

  public function onModuleMessage(sender:String, name:String, data:Dynamic):Void {}

  public function toString():String
  {
    return 'Module(' + this.moduleId + ')';
  }

  // TODO: Half of these aren't actually being called!!!!!!!

  /**
   * Called when ANY script event is dispatched.
   */
  public function onScriptEvent(event:ScriptEvent)
  {
  }

  /**
   * Called when the module is first created.
   * This happens before the title screen appears!
   */
  public function onCreate(event:ScriptEvent)
  {
  }

  /**
   * Called when a module is destroyed.
   * This currently only happens when reloading modules with F5.
   */
  public function onDestroy(event:ScriptEvent)
  {
  }

  /**
   * Called every frame.
   */
  public function onUpdate(event:UpdateScriptEvent)
  {
  }

  /**
   * Called when the game is paused.
   */
  public function onPause(event:PauseScriptEvent)
  {
  }

  /**
   * Called when the game is resumed.
   */
  public function onResume(event:ScriptEvent)
  {
  }

  /**
   * Called when the song begins.
   */
  public function onSongStart(event:ScriptEvent)
  {
  }

  /**
   * Called when the song ends.
   */
  public function onSongEnd(event:ScriptEvent)
  {
  }

  /**
   * Called when the player dies.
   */
  public function onGameOver(event:ScriptEvent)
  {
  }

  /**
   * Called when a note on the strumline has been rendered and is now onscreen.
   * This gets dispatched for both the player and opponent strumlines.
   */
  public function onNoteIncoming(event:NoteScriptEvent)
  {
  }

  /**
   * Called when a note has been hit.
   * This gets dispatched for both the player and opponent strumlines.
   */
  public function onNoteHit(event:HitNoteScriptEvent)
  {
  }

  /**
   * Called when a note has been missed.
   * This gets dispatched for both the player and opponent strumlines.
   */
  public function onNoteMiss(event:NoteScriptEvent)
  {
  }

  public function onNoteHoldHit(event:HoldNoteScriptEvent)
  {
  }

  public function onNoteHoldDrop(event:HoldNoteScriptEvent)
  {
  }

  /**
   * Called when the player presses a key without any notes present.
   */
  public function onNoteGhostMiss(event:GhostMissNoteScriptEvent)
  {
  }

  /**
   * Called when a step is hit in the song.
   */
  public function onStepHit(event:SongTimeScriptEvent)
  {
  }

  /**
   * Called when a beat is hit in the song.
   */
  public function onBeatHit(event:SongTimeScriptEvent)
  {
  }

  /**
   * Called when a song event is triggered.
   */
  public function onSongEvent(event:SongEventScriptEvent)
  {
  }

  /**
   * Called every frame while a Custom Event runs.
   */
  public function onCustomEvent(event:CustomEventScriptEvent)
  {
  }

  /**
   * Called when the countdown begins.
   */
  public function onCountdownStart(event:CountdownScriptEvent)
  {
  }

  /**
   * Called for every step in the countdown.
   */
  public function onCountdownStep(event:CountdownScriptEvent)
  {
  }

  /**
   * Called when the countdown ends, but BEFORE the song starts.
   */
  public function onCountdownEnd(event:CountdownScriptEvent)
  {
  }

  /**
   * Called when the song's chart has been parsed and loaded.
   */
  public function onSongLoaded(event:SongLoadScriptEvent)
  {
  }

  /**
   * Called when the game is about to switch to a new state.
   */
  public function onStateChangeBegin(event:StateChangeScriptEvent)
  {
  }

  /**
   * Called after the game has switched to a new state.
   */
  public function onStateChangeEnd(event:StateChangeScriptEvent)
  {
  }

  /**
   * Called when the game regains focus.
   * This does not get called if "Pause on Unfocus" is disabled.
   */
  public function onFocusGained(event:FocusScriptEvent)
  {
  }

  /**
   * Called when the game loses focus.
   * This does not get called if "Pause on Unfocus" is disabled.
   */
  public function onFocusLost(event:FocusScriptEvent)
  {
  }

  /**
   * Called when the game is about to open a substate.
   */
  public function onSubStateOpenBegin(event:SubStateScriptEvent)
  {
  }

  /**
   * Called when a substate has been opened.
   */
  public function onSubStateOpenEnd(event:SubStateScriptEvent)
  {
  }

  /**
   * Called when the game is about to close a substate.
   */
  public function onSubStateCloseBegin(event:SubStateScriptEvent)
  {
  }

  /**
   * Called when a substate has been closed.
   */
  public function onSubStateCloseEnd(event:SubStateScriptEvent)
  {
  }

  /**
   * Called when the song has been restarted.
   */
  public function onSongRetry(event:SongRetryEvent)
  {
  }

  /**
   * Called when any state is created.
   */
  public function onStateCreate(event:ScriptEvent)
  {
  }

  /**
   * Called when a capsule is selected.
   */
  public function onCapsuleSelected(event:CapsuleScriptEvent):Void
  {
  }

  /**
   * Called when the current difficulty is changed.
   */
  public function onDifficultySwitch(event:CapsuleScriptEvent):Void
  {
  }

  /**
   * Called when a song is selected.
   */
  public function onSongSelected(event:CapsuleScriptEvent):Void
  {
  }

  /**
   * Called when the intro for Freeplay finishes.
   */
  public function onFreeplayIntroDone(event:FreeplayScriptEvent):Void
  {
  }

  /**
   * Called when the Freeplay outro begins.
   */
  public function onFreeplayOutro(event:FreeplayScriptEvent):Void
  {
  }

  /**
   * Called when Freeplay is closed.
   */
  public function onFreeplayClose(event:FreeplayScriptEvent):Void
  {
  }

  /**
   * Called when a capsule receives a new rank.
   */
  public function onCapsuleNewRank(event:CapsuleScriptEvent):Void
  {
  }

  /**
   * Called when the rank letter slams down on a freeplay capsule.
   */
  public function onRankSlam(event:CapsuleScriptEvent):Void
  {
  }

  /**
   * Called when the entire capsule slams down, after a new rank has been applied.
   */
  public function onCapsuleSlam(event:CapsuleScriptEvent):Void
  {
  }

  /**
   * Called when a character is selected.
   */
  public function onCharacterSelect(event:CharacterSelectScriptEvent):Void
  {
  }

  /**
   * Called when the user presses BACK after confirming a character.
   */
  public function onCharacterDeselect(event:CharacterSelectScriptEvent):Void
  {
  }

  /**
   * Called when a character has been confirmed.
   */
  public function onCharacterConfirm(event:CharacterSelectScriptEvent):Void
  {
  }
}
