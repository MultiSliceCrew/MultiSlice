package funkin.modding.psych;

import flixel.FlxCamera;
import flixel.FlxG;

@:keep
class PsychCameraPosition
{
  public var x(get, set):Float;
  public var y(get, set):Float;

  public function new() {}

  function camera():Null<FlxCamera>
  {
    return FlxG.camera;
  }

  function get_x():Float
  {
    final cam:Null<FlxCamera> = camera();
    return cam == null ? 0 : cam.scroll.x + cam.width * 0.5;
  }

  function set_x(value:Float):Float
  {
    final cam:Null<FlxCamera> = camera();
    if (cam != null) cam.scroll.x = value - cam.width * 0.5;
    return value;
  }

  function get_y():Float
  {
    final cam:Null<FlxCamera> = camera();
    return cam == null ? 0 : cam.scroll.y + cam.height * 0.5;
  }

  function set_y(value:Float):Float
  {
    final cam:Null<FlxCamera> = camera();
    if (cam != null) cam.scroll.y = value - cam.height * 0.5;
    return value;
  }

  public function setPosition(x:Float = 0, y:Float = 0):PsychCameraPosition
  {
    this.x = x;
    this.y = y;
    return this;
  }
}
