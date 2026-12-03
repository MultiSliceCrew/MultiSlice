package funkin.modding.menu;

import flixel.FlxState;

class MenuScript
{
  public var target:String;

  public var state:Null<FlxState> = null;

  public var scripts:Null<MenuScripts> = null;

  public function new(target:String = '*')
  {
    this.target = target;
  }

  public function onCreate():Void {}

  public function onCreatePost():Void {}

  public function onUpdate(elapsed:Float):Void {}

  public function onUpdatePost(elapsed:Float):Void {}

  public function onBeatHit(beat:Int):Void {}

  public function onStepHit(step:Int):Void {}

  public function onSelectItem(index:Int, id:String):Void {}

  public function onAcceptItem(index:Int, id:String):Bool
  {
    return false;
  }

  public function onCustomItem(id:String):Bool
  {
    return false;
  }

  public function onSelectSong(index:Int, songId:String):Void {}

  public function onChangeDifficulty(difficulty:String, variation:String):Void {}

  public function onAcceptSong(songId:String, difficulty:String, variation:String):Bool
  {
    return false;
  }

  public function onFavorite(songId:String, favorite:Bool):Void {}

  public function onBack():Bool
  {
    return false;
  }

  public function onTweenCompleted(tag:String):Void {}

  public function onTimerCompleted(tag:String, loopsDone:Int, loopsLeft:Int):Void {}

  public function onDestroy():Void {}

  public function call(name:String, ?args:Array<Dynamic>):Dynamic
  {
    return scripts == null ? null : scripts.call(name, args);
  }

  public function callFunction(name:String, ?args:Array<Dynamic>):Dynamic
  {
    return scripts == null ? null : scripts.callFunction(name, args ?? []);
  }

  public function getValue(name:String):Dynamic
  {
    return scripts == null ? null : scripts.getValue(name);
  }

  public function setValue(name:String, value:Dynamic):Void
  {
    if (scripts != null) scripts.set(name, value);
  }
}
