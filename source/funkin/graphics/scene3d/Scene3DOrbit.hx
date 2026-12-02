package funkin.graphics.scene3d;

class Scene3DOrbit
{
  public static final MAX_PITCH:Float = 89;

  public var targetX:Float = 0;

  public var targetY:Float = 0;

  public var targetZ:Float = 0;

  public var yaw:Float = 0;

  public var pitch:Float = -20;

  public var distance:Float = 8;

  public var minDistance:Float = 0.2;

  public var maxDistance:Float = 500;

  public function new() {}

  public function orbit(deltaYaw:Float, deltaPitch:Float):Void
  {
    yaw = wrap(yaw + deltaYaw);
    pitch = Math.max(-MAX_PITCH, Math.min(MAX_PITCH, pitch + deltaPitch));
  }

  public function zoom(factor:Float):Void
  {
    distance = Math.max(minDistance, Math.min(maxDistance, distance * factor));
  }

  public function pan(screenX:Float, screenY:Float, viewHeight:Float, fov:Float):Void
  {
    final unitsPerPixel:Float = 2 * distance * Math.tan(fov * Math.PI / 360) / Math.max(1, viewHeight);
    final a:Float = yaw * Math.PI / 180;
    final b:Float = pitch * Math.PI / 180;
    final rightX:Float = Math.cos(a);
    final rightZ:Float = -Math.sin(a);
    final upX:Float = Math.sin(a) * Math.sin(b);
    final upY:Float = Math.cos(b);
    final upZ:Float = Math.cos(a) * Math.sin(b);
    targetX += (-screenX * rightX + screenY * upX) * unitsPerPixel;
    targetY += (screenY * upY) * unitsPerPixel;
    targetZ += (-screenX * rightZ + screenY * upZ) * unitsPerPixel;
  }

  public function focus(x:Float, y:Float, z:Float, ?newDistance:Float):Void
  {
    targetX = x;
    targetY = y;
    targetZ = z;
    if (newDistance != null) distance = Math.max(minDistance, Math.min(maxDistance, newDistance));
  }

  public function forward():Array<Float>
  {
    final a:Float = yaw * Math.PI / 180;
    final b:Float = pitch * Math.PI / 180;
    return [-Math.sin(a) * Math.cos(b), Math.sin(b), -Math.cos(a) * Math.cos(b)];
  }

  public function position():Array<Float>
  {
    final f:Array<Float> = forward();
    return [targetX - f[0] * distance, targetY - f[1] * distance, targetZ - f[2] * distance];
  }

  #if FEATURE_FOXLITE
  public function apply(camera:foxlite.FoxCamera):Void
  {
    final p:Array<Float> = position();
    camera.setPosition(p[0], p[1], p[2]);
    camera.setAngle(pitch, yaw, 0);
  }
  #end

  public static function wrap(value:Float):Float
  {
    var result:Float = value % 360;
    if (result > 180) result -= 360;
    if (result < -180) result += 360;
    return result;
  }
}
