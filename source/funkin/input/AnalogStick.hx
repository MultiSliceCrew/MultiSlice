package funkin.input;

/**
 * Turns the two axes of an analog stick into note directions.
 * Uses a round dead zone, eight or four sectors, and hysteresis on both the distance and the angle,
 * so a stick held near an edge does not chatter between directions.
 */
class AnalogStick
{
  /**
   * Index of each direction in `pressed`: left, down, up, right, the same order as `NoteDirection`.
   */
  public static inline final LEFT:Int = 0;

  public static inline final DOWN:Int = 1;

  public static inline final UP:Int = 2;

  public static inline final RIGHT:Int = 3;

  /**
   * Distance from the center, 0 to 1, before the stick counts as pushed.
   */
  public var deadZone:Float = 0.25;

  /**
   * Distance where the stick already counts as fully pushed.
   */
  public var outerZone:Float = 0.95;

  /**
   * Whether diagonals press two directions at once.
   */
  public var diagonals:Bool = true;

  /**
   * How much closer to the center the stick must come to release, as a share of `deadZone`.
   */
  public var releaseHysteresis:Float = 0.25;

  /**
   * Degrees the stick must pass a sector edge before the sector changes.
   */
  public var angleHysteresis:Float = 8;

  public var x(default, null):Float = 0;

  public var y(default, null):Float = 0;

  /**
   * The pressed directions, indexed by `LEFT`, `DOWN`, `UP` and `RIGHT`.
   */
  public var pressed(default, null):Array<Bool> = [false, false, false, false];

  /**
   * The current sector, 0 is right and they go counter-clockwise, or -1 when the stick is centered.
   */
  public var sector(default, null):Int = -1;

  public function new(deadZone:Float = 0.25, diagonals:Bool = true)
  {
    this.deadZone = deadZone;
    this.diagonals = diagonals;
  }

  /**
   * Distance from the center, 0 to 1, after the dead zone and the outer zone.
   */
  public var magnitude(get, never):Float;

  function get_magnitude():Float
  {
    final length:Float = rawLength();
    if (length <= deadZone) return 0;
    final span:Float = Math.max(0.0001, outerZone - deadZone);
    return Math.min(1, (length - deadZone) / span);
  }

  /**
   * The angle in degrees, 0 is right and 90 is up.
   */
  public var angle(get, never):Float;

  function get_angle():Float
  {
    var degrees:Float = Math.atan2(-y, x) * 180 / Math.PI;
    if (degrees < 0) degrees += 360;
    return degrees;
  }

  public inline function rawLength():Float
  {
    return Math.sqrt(x * x + y * y);
  }

  /**
   * The stick position after the dead zone, scaled so the edge of the dead zone is 0.
   */
  public function scaled(?curve:Float = 1):{x:Float, y:Float}
  {
    final length:Float = rawLength();
    final amount:Float = Math.pow(magnitude, curve);
    if (length <= 0 || amount <= 0) return {x: 0, y: 0};
    return {x: x / length * amount, y: y / length * amount};
  }

  public function setX(value:Float):Array<Int>
  {
    return set(value, y);
  }

  public function setY(value:Float):Array<Int>
  {
    return set(x, value);
  }

  /**
   * Moves the stick. Returns the directions whose state changed.
   */
  public function set(newX:Float, newY:Float):Array<Int>
  {
    x = clamp(newX);
    y = clamp(newY);
    final next:Int = computeSector();
    if (next == sector) return [];
    sector = next;
    final wanted:Array<Bool> = directionsOf(next);
    final changed:Array<Int> = [];
    for (i in 0...4)
    {
      if (wanted[i] != pressed[i])
      {
        pressed[i] = wanted[i];
        changed.push(i);
      }
    }
    return changed;
  }

  public function reset():Array<Int>
  {
    return set(0, 0);
  }

  function computeSector():Int
  {
    final length:Float = rawLength();
    final releaseAt:Float = deadZone * (1 - releaseHysteresis);
    if (sector < 0 ? length < deadZone : length < releaseAt) return -1;

    final size:Float = diagonals ? 45 : 90;
    final current:Float = angle;
    if (sector >= 0 && (diagonals || sector % 2 == 0))
    {
      if (Math.abs(angleDifference(current, sector * 45)) <= size / 2 + angleHysteresis) return sector;
    }
    final index:Int = Math.round(current / size) % (diagonals ? 8 : 4);
    return diagonals ? index : index * 2;
  }

  static function angleDifference(a:Float, b:Float):Float
  {
    var difference:Float = (a - b) % 360;
    if (difference > 180) difference -= 360;
    if (difference < -180) difference += 360;
    return difference;
  }

  /**
   * The directions pressed in a sector of eight, 0 is right.
   */
  public static function directionsOf(value:Int):Array<Bool>
  {
    final result:Array<Bool> = [false, false, false, false];
    switch (value)
    {
      case 0:
        result[RIGHT] = true;
      case 1:
        result[RIGHT] = true;
        result[UP] = true;
      case 2:
        result[UP] = true;
      case 3:
        result[UP] = true;
        result[LEFT] = true;
      case 4:
        result[LEFT] = true;
      case 5:
        result[LEFT] = true;
        result[DOWN] = true;
      case 6:
        result[DOWN] = true;
      case 7:
        result[DOWN] = true;
        result[RIGHT] = true;
      default:
    }
    return result;
  }

  static inline function clamp(value:Float):Float
  {
    return Math.isNaN(value) ? 0 : Math.max(-1, Math.min(1, value));
  }
}
