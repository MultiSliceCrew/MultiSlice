package funkin.play.notes;

import flixel.addons.display.FlxRuntimeShader;
import flixel.util.FlxColor;
import funkin.save.Save;

class NoteColors
{
  public static final DEFAULTS:Array<FlxColor> = [0xFFC24B99, 0xFF00FFFF, 0xFF12FA05, 0xFFF9393F];

  public static var enabled:Bool = true;

  public static var psychRGB:Bool = false;

  public static var psychSplashRGB:Bool = false;

  public static final PSYCH_RGB:Array<Array<FlxColor>> = [
    [0xFFC24B99, 0xFFFFFFFF, 0xFF3C1F56],
    [0xFF00FFFF, 0xFFFFFFFF, 0xFF1542B7],
    [0xFF12FA05, 0xFFFFFFFF, 0xFF0A4447],
    [0xFFF9393F, 0xFFFFFFFF, 0xFF651038]
  ];

  static var psychShaders:Array<Null<NoteColorShader>> = [null, null, null, null];

  static var psychDesaturatedShaders:Array<Null<NoteColorShader>> = [null, null, null, null];

  static var shaders:Array<Null<NoteColorShader>> = [null, null, null, null];

  static var desaturatedShaders:Array<Null<NoteColorShader>> = [null, null, null, null];

  public static function get(direction:Int):FlxColor
  {
    final index:Int = wrap(direction);
    final stored:Null<Array<Int>> = Save?.instance?.options?.noteColors;
    if (stored == null || stored.length <= index || stored[index] == 0) return DEFAULTS[index];
    return FlxColor.fromInt(stored[index] | 0xFF000000);
  }

  public static function isCustom(direction:Int):Bool
  {
    final index:Int = wrap(direction);
    return (get(index) & 0xFFFFFF) != (DEFAULTS[index] & 0xFFFFFF);
  }

  public static function set(direction:Int, color:FlxColor, flush:Bool = false):Void
  {
    final index:Int = wrap(direction);
    final save:Null<Save> = Save.instance;
    if (save == null) return;
    var stored:Null<Array<Int>> = save.options.noteColors;
    if (stored == null || stored.length < 4) stored = [for (i in 0...4) DEFAULTS[i]];
    stored[index] = color | 0xFF000000;
    save.options.noteColors = stored;
    refresh(index);
    if (flush) Save.system.flush();
  }

  public static function reset(direction:Int):Void
  {
    set(direction, DEFAULTS[wrap(direction)], true);
  }

  public static function resetAll():Void
  {
    for (i in 0...4) set(i, DEFAULTS[i]);
    Save.system.flush();
  }

  public static function flush():Void
  {
    Save.system.flush();
  }

  public static function psychPalette(direction:Int):Array<FlxColor>
  {
    final index:Int = wrap(direction);
    if (!isCustom(index)) return PSYCH_RGB[index].copy();
    final main:FlxColor = get(index);
    final dark:FlxColor = FlxColor.fromRGBFloat(main.redFloat * 0.3, main.greenFloat * 0.3, main.blueFloat * 0.35);
    return [main, 0xFFFFFFFF, dark];
  }

  public static function psychShaderFor(direction:Int, desaturated:Bool = false):Null<NoteColorShader>
  {
    if (!enabled) return null;
    final index:Int = wrap(direction);
    final pool:Array<Null<NoteColorShader>> = desaturated ? psychDesaturatedShaders : psychShaders;
    var shader:Null<NoteColorShader> = pool[index];
    if (shader == null)
    {
      shader = new NoteColorShader();
      if (desaturated) shader.desaturation = 0.8;
      pool[index] = shader;
    }
    final palette:Array<FlxColor> = psychPalette(index);
    shader.setPalette(palette[0], palette[1], palette[2]);
    return shader;
  }

  public static function customPsychShader(direction:Int):NoteColorShader
  {
    final shader:NoteColorShader = new NoteColorShader();
    final palette:Array<FlxColor> = psychPalette(direction);
    shader.setPalette(palette[0], palette[1], palette[2]);
    return shader;
  }

  public static function splashShaderFor(direction:Int):Null<NoteColorShader>
  {
    if (psychRGB) return psychSplashRGB ? psychShaderFor(direction) : null;
    return shaderFor(direction);
  }

  public static function shaderFor(direction:Int):Null<NoteColorShader>
  {
    final index:Int = wrap(direction);
    if (psychRGB) return psychShaderFor(index);
    if (!enabled || !isCustom(index)) return null;
    var shader:Null<NoteColorShader> = shaders[index];
    if (shader == null)
    {
      shader = new NoteColorShader();
      shaders[index] = shader;
    }
    shader.setColors(DEFAULTS[index], get(index));
    return shader;
  }

  public static function desaturatedShaderFor(direction:Int):Null<NoteColorShader>
  {
    final index:Int = wrap(direction);
    if (psychRGB) return psychShaderFor(index, true);
    if (!enabled || !isCustom(index)) return null;
    var shader:Null<NoteColorShader> = desaturatedShaders[index];
    if (shader == null)
    {
      shader = new NoteColorShader();
      shader.desaturation = 0.8;
      desaturatedShaders[index] = shader;
    }
    shader.setColors(DEFAULTS[index], get(index));
    return shader;
  }

  public static function isNoteColorShader(value:Dynamic):Bool
  {
    return value == null || Std.isOfType(value, NoteColorShader);
  }

  static function refresh(index:Int):Void
  {
    shaders[index]?.setColors(DEFAULTS[index], get(index));
    desaturatedShaders[index]?.setColors(DEFAULTS[index], get(index));
    final palette:Array<FlxColor> = psychPalette(index);
    psychShaders[index]?.setPalette(palette[0], palette[1], palette[2]);
    psychDesaturatedShaders[index]?.setPalette(palette[0], palette[1], palette[2]);
  }

  static inline function wrap(direction:Int):Int
  {
    return ((direction % 4) + 4) % 4;
  }
}

class NoteColorShader extends FlxRuntimeShader
{
  static final SOURCE:String = '#pragma header

uniform vec3 _source;
uniform vec3 _target;
uniform float _desat;
uniform float _mode;
uniform float _mult;
uniform vec3 _r;
uniform vec3 _g;
uniform vec3 _b;

vec3 toHsv(vec3 c)
{
  vec4 k = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
  vec4 p = mix(vec4(c.bg, k.wz), vec4(c.gb, k.xy), step(c.b, c.g));
  vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
  float d = q.x - min(q.w, q.y);
  float e = 1.0e-10;
  return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 toRgb(vec3 c)
{
  vec4 k = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
  vec3 p = abs(fract(c.xxx + k.xyz) * 6.0 - k.www);
  return c.z * mix(k.xxx, clamp(p - k.xxx, 0.0, 1.0), c.y);
}

void main()
{
  vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);
  if (color.a > 0.0)
  {
    vec3 rgb = color.rgb / color.a;
    if (_mode > 0.5)
    {
      vec3 mapped = min(rgb.r * _r + rgb.g * _g + rgb.b * _b, vec3(1.0));
      rgb = mix(rgb, mapped, _mult);
      float shade = dot(rgb, vec3(0.299, 0.587, 0.114));
      rgb = mix(rgb, vec3(shade), _desat);
      color.rgb = rgb * color.a;
      gl_FragColor = color;
      return;
    }
    vec3 hsv = toHsv(rgb);
    vec3 source = toHsv(_source);
    vec3 target = toHsv(_target);
    vec3 shifted = vec3(
      fract(hsv.x + target.x - source.x + 1.0),
      clamp(hsv.y * (target.y / max(source.y, 0.001)), 0.0, 1.0),
      clamp(hsv.z * (target.z / max(source.z, 0.001)), 0.0, 1.0)
    );
    float weight = smoothstep(0.08, 0.35, hsv.y);
    rgb = toRgb(mix(hsv, shifted, weight));
    float gray = dot(rgb, vec3(0.299, 0.587, 0.114));
    rgb = mix(rgb, vec3(gray), _desat);
    color.rgb = rgb * color.a;
  }
  gl_FragColor = color;
}
';

  public var desaturation(default, set):Float = 0;

  public var r(default, set):FlxColor = 0xFFFF0000;

  public var g(default, set):FlxColor = 0xFF00FF00;

  public var b(default, set):FlxColor = 0xFF0000FF;

  public var mult(default, set):Float = 1;

  public function new()
  {
    super(SOURCE);
    setFloat('_desat', 0);
    setFloat('_mode', 0);
    setFloat('_mult', 1);
    setFloatArray('_source', [1, 1, 1]);
    setFloatArray('_target', [1, 1, 1]);
    setFloatArray('_r', [1, 0, 0]);
    setFloatArray('_g', [0, 1, 0]);
    setFloatArray('_b', [0, 0, 1]);
  }

  public function setPalette(red:FlxColor, green:FlxColor, blue:FlxColor):Void
  {
    setFloat('_mode', 1);
    r = red;
    g = green;
    b = blue;
  }

  function set_r(value:FlxColor):FlxColor
  {
    setFloat('_mode', 1);
    setFloatArray('_r', [value.redFloat, value.greenFloat, value.blueFloat]);
    return r = value;
  }

  function set_g(value:FlxColor):FlxColor
  {
    setFloat('_mode', 1);
    setFloatArray('_g', [value.redFloat, value.greenFloat, value.blueFloat]);
    return g = value;
  }

  function set_b(value:FlxColor):FlxColor
  {
    setFloat('_mode', 1);
    setFloatArray('_b', [value.redFloat, value.greenFloat, value.blueFloat]);
    return b = value;
  }

  function set_mult(value:Float):Float
  {
    value = Math.max(0, Math.min(1, value));
    setFloat('_mult', value);
    return mult = value;
  }

  public function setColors(source:FlxColor, target:FlxColor):Void
  {
    setFloat('_mode', 0);
    setFloatArray('_source', [source.redFloat, source.greenFloat, source.blueFloat]);
    setFloatArray('_target', [target.redFloat, target.greenFloat, target.blueFloat]);
  }

  function set_desaturation(value:Float):Float
  {
    setFloat('_desat', value);
    return desaturation = value;
  }
}
