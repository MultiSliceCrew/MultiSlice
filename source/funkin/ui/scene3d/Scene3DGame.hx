package funkin.ui.scene3d;

import funkin.data.scene3d.Scene3DData;

class Scene3DGame
{
  public var state:Null<Scene3DPlayState> = null;

  public function new() {}

  public function onCreate():Void {}

  public function onUpdate(elapsed:Float):Void {}

  public function onPostUpdate(elapsed:Float):Void {}

  public function onExit():Bool
  {
    return true;
  }

  public function onDestroy():Void {}

  public function data():Dynamic
  {
    return state?.data;
  }

  public function object(name:String):Null<Dynamic>
  {
    final source:Null<Dynamic> = state?.data;
    return source == null ? null : Scene3DData.findObject(source, name);
  }

  public function setPosition(name:String, x:Float, y:Float, z:Float):Void
  {
    final entry:Null<Dynamic> = object(name);
    if (entry == null) return;
    entry.position = [x, y, z];
    state?.refreshScene();
  }

  public function move(name:String, x:Float, y:Float, z:Float):Void
  {
    final entry:Null<Dynamic> = object(name);
    if (entry == null) return;
    final position:Array<Float> = Scene3DData.vector(entry, 'position', 0);
    entry.position = [position[0] + x, position[1] + y, position[2] + z];
    state?.refreshScene();
  }

  public function setRotation(name:String, x:Float, y:Float, z:Float):Void
  {
    final entry:Null<Dynamic> = object(name);
    if (entry == null) return;
    entry.rotation = [x, y, z];
    state?.refreshScene();
  }

  public function setVisible(name:String, visible:Bool):Void
  {
    final entry:Null<Dynamic> = object(name);
    if (entry == null) return;
    entry.visible = visible;
    state?.refreshScene();
  }

  public function setColor(name:String, color:String):Void
  {
    final entry:Null<Dynamic> = object(name);
    if (entry == null) return;
    entry.color = color;
    state?.refreshScene();
  }

  public function spawn(type:String, name:String, ?properties:Dynamic):String
  {
    final source:Null<Dynamic> = state?.data;
    if (source == null) return name;
    final unique:String = Scene3DData.uniqueName(source, name);
    final entry:Dynamic = Scene3DData.merge(Scene3DData.objectDefaults(type, unique), properties ?? {});
    entry.name = unique;
    Scene3DData.objects(source).push(entry);
    state?.refreshScene();
    return unique;
  }

  public function despawn(name:String):Void
  {
    final source:Null<Dynamic> = state?.data;
    if (source == null) return;
    final entry:Null<Dynamic> = Scene3DData.findObject(source, name);
    if (entry == null) return;
    Scene3DData.objects(source).remove(entry);
    state?.refreshScene();
  }

  public function play(name:String, clip:String, loop:Bool = true):Bool
  {
    #if FEATURE_FOXLITE
    return state?.instance?.play(name, clip, loop) ?? false;
    #else
    return false;
    #end
  }

  public function position(name:String):Array<Float>
  {
    return Scene3DData.vector(object(name), 'position', 0);
  }

  public function distance(a:String, b:String):Float
  {
    final first:Array<Float> = position(a);
    final second:Array<Float> = position(b);
    final dx:Float = first[0] - second[0];
    final dy:Float = first[1] - second[1];
    final dz:Float = first[2] - second[2];
    return Math.sqrt(dx * dx + dy * dy + dz * dz);
  }

  public function cameraPosition():Array<Float>
  {
    return state?.cameraPosition() ?? [0, 0, 0];
  }

  public function exit():Void
  {
    state?.exit(true);
  }
}
