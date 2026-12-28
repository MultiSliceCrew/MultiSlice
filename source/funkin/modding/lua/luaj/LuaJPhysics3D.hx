package funkin.modding.lua.luaj;

#if (FEATURE_LUAJ && FEATURE_FOXLITE)
import foxlite.FoxObject;

/**
 * An object of a 3D scene that falls and bumps into others.
 */
@:keep
class LuaJBody3D
{
  public final object:FoxObject;

  public var mass:Float;

  public var bounce:Float;

  public var friction:Float = 0.4;

  public var weight:Float = 1;

  public var solid:Bool = true;

  public var grounded:Bool = false;

  public var vx:Float = 0;

  public var vy:Float = 0;

  public var vz:Float = 0;

  public var onHit:Null<Dynamic->Void> = null;

  public final extents:Array<Float>;

  public final round:Bool;

  public function new(object:FoxObject, mass:Float, bounce:Float, size:Array<Float>, round:Bool)
  {
    this.object = object;
    this.mass = mass;
    this.bounce = bounce;
    this.round = round;
    extents = [for (value in size) Math.max(0.001, Math.abs(value) / 2)];
  }

  public var fixed(get, never):Bool;

  inline function get_fixed():Bool
  {
    return mass <= 0;
  }

  public function halfWidth():Float
  {
    return extents[0] * Math.abs(object.scale.x);
  }

  public function halfHeight():Float
  {
    return extents[1] * Math.abs(object.scale.y);
  }

  public function halfDepth():Float
  {
    return extents[2] * Math.abs(object.scale.z);
  }

  public function push(x:Float = 0, y:Float = 0, z:Float = 0):Void
  {
    if (fixed) return;
    vx += x / mass;
    vy += y / mass;
    vz += z / mass;
    if (y > 0) grounded = false;
  }

  public function setVelocity(x:Float = 0, y:Float = 0, z:Float = 0):Void
  {
    vx = x;
    vy = y;
    vz = z;
  }

  public function hit(other:Null<LuaJBody3D>):Void
  {
    if (onHit != null) onHit(other);
  }
}

class LuaJPhysics3D
{
  static final STEP:Float = 1 / 120;

  static final REST_SPEED:Float = 0.35;

  public var gravity:Float = 9.8;

  public var floor:Null<Float> = null;

  public final bodies:Array<LuaJBody3D> = [];

  var pending:Float = 0;

  public function new() {}

  public function add(body:LuaJBody3D):Void
  {
    bodies.push(body);
  }

  public function remove(object:FoxObject):Void
  {
    var i:Int = bodies.length;
    while (i-- > 0)
      if (bodies[i].object == object) bodies.splice(i, 1);
  }

  public function update(elapsed:Float):Void
  {
    pending = Math.min(pending + elapsed, 0.1);
    while (pending >= STEP)
    {
      pending -= STEP;
      step(STEP);
    }
  }

  function step(time:Float):Void
  {
    for (body in bodies.copy())
    {
      if (body.fixed || body.object.__destroyed) continue;
      final wasGrounded:Bool = body.grounded;
      body.vy -= gravity * body.weight * time;
      body.object.x += body.vx * time;
      body.object.y += body.vy * time;
      body.object.z += body.vz * time;
      body.grounded = false;
      if (floor != null && body.object.y - body.halfHeight() < floor)
      {
        body.object.y = floor + body.halfHeight();
        land(body, wasGrounded, null);
      }
    }
    for (i in 0...bodies.length)
      for (j in i + 1...bodies.length)
        if (j < bodies.length) collide(bodies[i], bodies[j]);
  }

  function land(body:LuaJBody3D, wasGrounded:Bool, other:Null<LuaJBody3D>):Void
  {
    final speed:Float = -body.vy;
    if (speed > REST_SPEED && body.bounce > 0 && speed * body.bounce > REST_SPEED) body.vy = speed * body.bounce;
    else
    {
      body.vy = 0;
      body.grounded = true;
    }
    final slow:Float = Math.max(0, 1 - body.friction * STEP * 6);
    body.vx *= slow;
    body.vz *= slow;
    if (!wasGrounded && speed > REST_SPEED) body.hit(other);
  }

  function collide(a:LuaJBody3D, b:LuaJBody3D):Void
  {
    if ((a.fixed && b.fixed) || a.object.__destroyed || b.object.__destroyed) return;
    if (a.round && b.round) collideRound(a, b);
    else
      collideBoxes(a, b);
  }

  function collideRound(a:LuaJBody3D, b:LuaJBody3D):Void
  {
    final dx:Float = b.object.x - a.object.x;
    final dy:Float = b.object.y - a.object.y;
    final dz:Float = b.object.z - a.object.z;
    final reach:Float = a.halfWidth() + b.halfWidth();
    final squared:Float = dx * dx + dy * dy + dz * dz;
    if (squared >= reach * reach || squared == 0) return;
    final distance:Float = Math.sqrt(squared);
    resolve(a, b, dx / distance, dy / distance, dz / distance, reach - distance);
  }

  function collideBoxes(a:LuaJBody3D, b:LuaJBody3D):Void
  {
    final dx:Float = b.object.x - a.object.x;
    final dy:Float = b.object.y - a.object.y;
    final dz:Float = b.object.z - a.object.z;
    final overX:Float = a.halfWidth() + b.halfWidth() - Math.abs(dx);
    final overY:Float = a.halfHeight() + b.halfHeight() - Math.abs(dy);
    final overZ:Float = a.halfDepth() + b.halfDepth() - Math.abs(dz);
    if (overX <= 0 || overY <= 0 || overZ <= 0) return;
    if (overY <= overX && overY <= overZ) resolve(a, b, 0, dy < 0 ? -1 : 1, 0, overY);
    else if (overX <= overZ) resolve(a, b, dx < 0 ? -1 : 1, 0, 0, overX);
    else
      resolve(a, b, 0, 0, dz < 0 ? -1 : 1, overZ);
  }

  function resolve(a:LuaJBody3D, b:LuaJBody3D, nx:Float, ny:Float, nz:Float, depth:Float):Void
  {
    final speed:Float = (b.vx - a.vx) * nx + (b.vy - a.vy) * ny + (b.vz - a.vz) * nz;
    if (a.solid && b.solid)
    {
      final shareA:Float = a.fixed ? 0 : (b.fixed ? 1 : b.mass / (a.mass + b.mass));
      final shareB:Float = b.fixed ? 0 : 1 - shareA;
      move(a, nx, ny, nz, -depth * shareA);
      move(b, nx, ny, nz, depth * shareB);
      if (speed < 0)
      {
        final bounce:Float = -speed > REST_SPEED ? Math.max(a.bounce, b.bounce) : 0;
        final change:Float = -(1 + bounce) * speed;
        accelerate(a, nx, ny, nz, -change * shareA);
        accelerate(b, nx, ny, nz, change * shareB);
      }
      if (ny > 0.5 && !b.fixed && b.vy <= REST_SPEED) b.grounded = true;
      if (ny < -0.5 && !a.fixed && a.vy <= REST_SPEED) a.grounded = true;
    }
    if (speed < -REST_SPEED || (!a.solid || !b.solid) && speed < 0)
    {
      a.hit(b);
      b.hit(a);
    }
  }

  static inline function move(body:LuaJBody3D, nx:Float, ny:Float, nz:Float, amount:Float):Void
  {
    if (amount == 0) return;
    body.object.x += nx * amount;
    body.object.y += ny * amount;
    body.object.z += nz * amount;
  }

  static inline function accelerate(body:LuaJBody3D, nx:Float, ny:Float, nz:Float, amount:Float):Void
  {
    if (amount == 0) return;
    body.vx += nx * amount;
    body.vy += ny * amount;
    body.vz += nz * amount;
  }
}
#end
