package funkin.modding.lua.luaj;

#if (FEATURE_LUAJ && FEATURE_FOXLITE)
import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.util.FlxColor;
import foxlite.FoxCamera;
import foxlite.FoxObject;
import foxlite.FoxScene;
import foxlite.sky.FoxPanoramaSky;
import foxlite.sprite.FoxSprite;
import foxlite.texture.FoxTexture;

/**
 * A 3D scene that always covers the screen, whatever the zoom of its camera is.
 */
@:keep
class LuaJScene3D extends FoxScene
{
  static final FAR_AWAY:Float = 1000000;

  public var view(default, null):FoxCamera;

  public var physics(default, null):Null<LuaJPhysics3D> = null;

  public var ambientSet:Bool = false;

  var sky:Null<FoxPanoramaSky> = null;

  public function new(width:Int, height:Int)
  {
    funkin.play.stage.Stage3D.ensureRenderer();
    super(width, height);
    antialiasing = true;
    scrollFactor.set();
    view = new FoxCamera(0, 0, 5, 0x00000000);
    view.near = 0.05;
    view.far = 5000;
    view.fov = 70;
    environment.fogStart = FAR_AWAY;
    environment.fogEnd = FAR_AWAY + 1;
    view.environment = environment;
    foxCameras.push(view);
    cover();
  }

  public function setAmbient(color:FlxColor):Void
  {
    ambientSet = true;
    environment.ambientLight = color;
  }

  public function dimForLights():Void
  {
    if (!ambientSet) environment.ambientLight = 0xFF808080;
  }

  public function setFog(color:Null<FlxColor>, from:Float, to:Float):Void
  {
    environment.fogColor = color ?? FlxColor.BLACK;
    environment.fogStart = color == null ? FAR_AWAY : from;
    environment.fogEnd = color == null ? FAR_AWAY + 1 : Math.max(from + 0.01, to);
  }

  public function setSky(color:FlxColor, ?texture:FoxTexture):Void
  {
    if (sky != null)
    {
      remove(sky, true);
      sky.destroy();
      sky = null;
    }
    view.bgColor = color;
    if (texture == null) return;
    sky = new FoxPanoramaSky(null, texture);
    insert(0, sky);
  }

  public function usePhysics():LuaJPhysics3D
  {
    if (physics == null) physics = new LuaJPhysics3D();
    return physics;
  }

  function cover():Void
  {
    final list:Null<Array<FlxCamera>> = cameras;
    final camera:Null<FlxCamera> = list == null || list.length == 0 ? FlxG.camera : list[0];
    if (camera == null) return;
    final zoomX:Float = camera.scaleX == 0 ? 1 : camera.zoom;
    final targetWidth:Float = camera.width / zoomX;
    final targetHeight:Float = camera.height / zoomX;
    scale.set(targetWidth / frameWidth, targetHeight / frameHeight);
    updateHitbox();
    setPosition((camera.width - targetWidth) / 2, (camera.height - targetHeight) / 2);
  }

  override public function update(elapsed:Float):Void
  {
    if (physics != null) physics.update(elapsed);
    super.update(elapsed);
    cover();
  }

  override public function draw():Void
  {
    cover();
    super.draw();
  }

  override public function destroy():Void
  {
    physics = null;
    super.destroy();
  }
}

/**
 * Shows a sprite of the game turned in 3D, in the place where it is.
 */
@:keep
class LuaJTilt3D
{
  public var angleX:Float = 0;

  public var angleY:Float = 0;

  public var z:Float = 0;

  public var distance:Float = 0;

  public var shade:Float = 0;

  public final target:FlxSprite;

  public final scene:LuaJTiltScene3D;

  final wasVisible:Bool;

  public function new(target:FlxSprite)
  {
    this.target = target;
    wasVisible = target.visible;
    scene = new LuaJTiltScene3D(this);
    target.visible = false;
  }

  public function remove():Void
  {
    if (target.exists) target.visible = wasVisible;
    LuaJ3D.removeScene(scene);
    scene.destroy();
  }
}

class LuaJTiltScene3D extends LuaJScene3D
{
  static final PIXELS_PER_UNIT:Float = 100;

  final tilt:LuaJTilt3D;

  final model:FoxSprite;

  public function new(tilt:LuaJTilt3D)
  {
    this.tilt = tilt;
    super(FlxG.width, FlxG.height);
    cameras = tilt.target.cameras;
    model = new FoxSprite(tilt.target, foxlite.sprite.FoxBillboard.NONE, 1 / PIXELS_PER_UNIT);
    model.ignoreVisible = true;
    model.updateTarget = false;
    add(model);
  }

  function place():Void
  {
    final target:FlxSprite = tilt.target;
    visible = target.exists;
    if (!target.exists) return;
    final camera:FlxCamera = cameras == null || cameras.length == 0 ? FlxG.camera : cameras[0];
    final height:Float = camera.height / PIXELS_PER_UNIT;
    final away:Float = tilt.distance > 0 ? tilt.distance : height / 2 / Math.tan(35 * Math.PI / 180);
    view.fov = Math.atan(height / 2 / away) * 2 * 180 / Math.PI;
    view.setPosition(0, 0, away);
    final zoom:Float = camera.zoom;
    final screenX:Float = target.x - camera.scroll.x * target.scrollFactor.x + target.width / 2 - camera.width / 2;
    final screenY:Float = target.y - camera.scroll.y * target.scrollFactor.y + target.height / 2 - camera.height / 2;
    model.setPosition(screenX * zoom / PIXELS_PER_UNIT, -screenY * zoom / PIXELS_PER_UNIT, tilt.z);
    model.setScale(zoom, zoom, zoom);
    model.setAngle(tilt.angleX, tilt.angleY, 0);
    final facing:Float = Math.abs(Math.cos(tilt.angleX * Math.PI / 180) * Math.cos(tilt.angleY * Math.PI / 180));
    final light:Float = 1 - Math.max(0, Math.min(1, tilt.shade)) * (1 - facing);
    color = FlxColor.fromRGBFloat(light, light, light);
  }

  override public function update(elapsed:Float):Void
  {
    place();
    super.update(elapsed);
  }
}
#end
