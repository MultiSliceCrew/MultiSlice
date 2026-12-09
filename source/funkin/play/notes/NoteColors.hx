package funkin.play.notes;

import flixel.addons.display.FlxRuntimeShader;
import flixel.util.FlxColor;
import funkin.save.Save;

enum abstract NoteColorStyle(Int) from Int to Int
{
  var SOLID = 0;
  var MIX = 1;
  var PULSE = 2;
  var RAINBOW = 3;
  var SHIFT = 4;

  public static final ALL:Array<NoteColorStyle> = [SOLID, MIX, PULSE, RAINBOW, SHIFT];

  public var animated(get, never):Bool;

  public var usesSecond(get, never):Bool;

  function get_animated():Bool
  {
    return this == PULSE || this == RAINBOW || this == SHIFT;
  }

  function get_usesSecond():Bool
  {
    return this == MIX || this == PULSE || this == SHIFT;
  }

  public function toString():String
  {
    return switch (this)
    {
      case MIX: 'MIX';
      case PULSE: 'PULSE';
      case RAINBOW: 'RAINBOW';
      case SHIFT: 'SHIFT';
      default: 'SOLID';
    }
  }
}

class NoteColors
{
  public static final DEFAULTS:Array<FlxColor> = [0xFFC24B99, 0xFF00FFFF, 0xFF12FA05, 0xFFF9393F];

  public static final DEFAULT_SECONDS:Array<FlxColor> = [0xFF5B2DFF, 0xFF2E7BFF, 0xFFFFE135, 0xFFFF8A1E];

  public static var enabled:Bool = true;

  public static var psychRGB:Bool = false;

  public static var psychSplashRGB:Bool = false;

  public static var time(default, null):Float = 0;

  public static var speed:Float = 1;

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

  public static function getSecond(direction:Int):FlxColor
  {
    final index:Int = wrap(direction);
    final stored:Null<Array<Int>> = Save?.instance?.options?.noteColorsSecond;
    if (stored == null || stored.length <= index || stored[index] == 0) return DEFAULT_SECONDS[index];
    return FlxColor.fromInt(stored[index] | 0xFF000000);
  }

  public static function getStyle(direction:Int):NoteColorStyle
  {
    final index:Int = wrap(direction);
    final stored:Null<Array<Int>> = Save?.instance?.options?.noteColorStyles;
    if (stored == null || stored.length <= index) return SOLID;
    final value:Int = stored[index];
    return value >= 0 && value < NoteColorStyle.ALL.length ? value : SOLID;
  }

  public static function isCustom(direction:Int):Bool
  {
    final index:Int = wrap(direction);
    return getStyle(index) != SOLID || (get(index) & 0xFFFFFF) != (DEFAULTS[index] & 0xFFFFFF);
  }

  public static function anyAnimated():Bool
  {
    for (i in 0...4)
      if (getStyle(i).animated) return true;
    return false;
  }

  public static function set(direction:Int, color:FlxColor, flush:Bool = false):Void
  {
    final index:Int = wrap(direction);
    final save:Null<Save> = Save.instance;
    if (save == null) return;
    save.options.noteColors = store(save.options.noteColors, index, color | 0xFF000000, DEFAULTS);
    refresh(index);
    if (flush) Save.system.flush();
  }

  public static function setSecond(direction:Int, color:FlxColor, flush:Bool = false):Void
  {
    final index:Int = wrap(direction);
    final save:Null<Save> = Save.instance;
    if (save == null) return;
    save.options.noteColorsSecond = store(save.options.noteColorsSecond, index, color | 0xFF000000, DEFAULT_SECONDS);
    refresh(index);
    if (flush) Save.system.flush();
  }

  public static function setStyle(direction:Int, style:NoteColorStyle, flush:Bool = false):Void
  {
    final index:Int = wrap(direction);
    final save:Null<Save> = Save.instance;
    if (save == null) return;
    var stored:Null<Array<Int>> = save.options.noteColorStyles;
    if (stored == null || stored.length < 4) stored = [for (i in 0...4) (stored != null && i < stored.length) ? stored[i] : 0];
    stored[index] = style;
    save.options.noteColorStyles = stored;
    refresh(index);
    if (flush) Save.system.flush();
  }

  static function store(stored:Null<Array<Int>>, index:Int, value:Int, defaults:Array<FlxColor>):Array<Int>
  {
    if (stored == null || stored.length < 4) stored = [for (i in 0...4) (stored != null && i < stored.length && stored[i] != 0) ? stored[i] : defaults[i]];
    stored[index] = value;
    return stored;
  }

  public static function reset(direction:Int):Void
  {
    final index:Int = wrap(direction);
    set(index, DEFAULTS[index]);
    setSecond(index, DEFAULT_SECONDS[index]);
    setStyle(index, SOLID, true);
  }

  public static function resetAll():Void
  {
    for (i in 0...4)
    {
      set(i, DEFAULTS[i]);
      setSecond(i, DEFAULT_SECONDS[i]);
      setStyle(i, SOLID);
    }
    Save.system.flush();
  }

  public static function copyTo(from:Int, to:Int):Void
  {
    set(to, get(from));
    setSecond(to, getSecond(from));
    setStyle(to, getStyle(from));
  }

  public static function flush():Void
  {
    Save.system.flush();
  }

  public static function update(elapsed:Float):Void
  {
    time += elapsed * speed;
    if (time > 3600) time -= 3600;
    var animatedAny:Bool = false;
    for (i in 0...4)
    {
      if (!getStyle(i).animated) continue;
      animatedAny = true;
      final rainbow:Null<FlxColor> = getStyle(i) == RAINBOW ? colorAt(i) : null;
      for (pool in [shaders, desaturatedShaders])
      {
        final shader:Null<NoteColorShader> = pool[i];
        if (shader == null) continue;
        shader.setTime(time);
        if (rainbow != null) shader.setStyle(RAINBOW, rainbow, i);
      }
      if (psychShaders[i] != null || psychDesaturatedShaders[i] != null)
      {
        final palette:Array<FlxColor> = psychPalette(i);
        psychShaders[i]?.setPalette(palette[0], palette[1], palette[2]);
        psychDesaturatedShaders[i]?.setPalette(palette[0], palette[1], palette[2]);
      }
    }
    if (!animatedAny && time > 0) time = 0;
  }

  public static function colorAt(direction:Int, ?at:Float):FlxColor
  {
    final index:Int = wrap(direction);
    final now:Float = at ?? time;
    final first:FlxColor = get(index);
    final second:FlxColor = getSecond(index);
    return switch (getStyle(index))
    {
      case PULSE: FlxColor.interpolatePerceptual(first, second, 0.5 + 0.5 * Math.sin(now * 3.2 + index * 0.8));
      case RAINBOW: rainbowColor(first, now * 0.25 + index * 0.111);
      case SHIFT:
        final t:Float = (now * 0.6 + index * 0.25) % 2;
        FlxColor.interpolatePerceptual(first, second, t < 1 ? smooth(t) : smooth(2 - t));
      case MIX: FlxColor.interpolatePerceptual(first, second, 0.5);
      default: first;
    }
  }

  public static function rainbowColor(base:FlxColor, shift:Float):FlxColor
  {
    final lch:Array<Float> = base.getOKLCH();
    final hue:Float = (((lch[2] + shift * 360) % 360) + 360) % 360;
    final peak:Array<Float> = flixel.util.FlxColorSpace.cusp(hue);
    final baseLight:Float = Math.max(0.6, Math.min(0.88, lch[0]));
    final light:Float = Math.max(0.62, Math.min(0.9, peak[0] * 0.6 + baseLight * 0.4));
    return flixel.util.FlxColorSpace.vivid(hue, light, 0.94);
  }

  static inline function smooth(t:Float):Float
  {
    return t * t * (3 - 2 * t);
  }

  public static function psychPalette(direction:Int):Array<FlxColor>
  {
    final index:Int = wrap(direction);
    if (!isCustom(index)) return PSYCH_RGB[index].copy();
    final style:NoteColorStyle = getStyle(index);
    final main:FlxColor = style == MIX ? get(index) : colorAt(index);
    final highlight:FlxColor = style == MIX ? getSecond(index) : 0xFFFFFFFF;
    final lch:Array<Float> = main.getOKLCH();
    final dark:FlxColor = FlxColor.fromOKLCH(lch[0] * 0.42, lch[1] * 0.8, (lch[2] + 8) % 360);
    return [main, highlight, dark];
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
    configure(shader, index);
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
    configure(shader, index);
    return shader;
  }

  static function configure(shader:NoteColorShader, index:Int):Void
  {
    shader.setColors(DEFAULTS[index], get(index));
    final style:NoteColorStyle = getStyle(index);
    shader.setStyle(style, style == RAINBOW ? colorAt(index) : getSecond(index), index);
    shader.setTime(time);
  }

  public static function isNoteColorShader(value:Dynamic):Bool
  {
    return value == null || Std.isOfType(value, NoteColorShader);
  }

  static function refresh(index:Int):Void
  {
    if (shaders[index] != null) configure(shaders[index], index);
    if (desaturatedShaders[index] != null) configure(desaturatedShaders[index], index);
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
uniform vec3 _target2;
uniform float _style;
uniform float _time;
uniform float _phase;
uniform float _desat;
uniform float _mode;
uniform float _mult;
uniform vec3 _r;
uniform vec3 _g;
uniform vec3 _b;

vec3 toLinear(vec3 c)
{
  return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

vec3 toSrgb(vec3 c)
{
  c = max(c, vec3(0.0));
  return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

vec3 toLab(vec3 srgb)
{
  vec3 c = toLinear(clamp(srgb, 0.0, 1.0));
  vec3 lms = vec3(
    0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b,
    0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b,
    0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b);
  lms = sign(lms) * pow(abs(lms), vec3(1.0 / 3.0));
  return vec3(
    0.2104542553 * lms.x + 0.7936177850 * lms.y - 0.0040720468 * lms.z,
    1.9779984951 * lms.x - 2.4285922050 * lms.y + 0.4505937099 * lms.z,
    0.0259040371 * lms.x + 0.7827717662 * lms.y - 0.8086757660 * lms.z);
}

vec3 labToLinear(vec3 lab)
{
  vec3 lms = vec3(
    lab.x + 0.3963377774 * lab.y + 0.2158037573 * lab.z,
    lab.x - 0.1055613458 * lab.y - 0.0638541728 * lab.z,
    lab.x - 0.0894841775 * lab.y - 1.2914855480 * lab.z);
  lms = lms * lms * lms;
  return vec3(
    4.0767416621 * lms.x - 3.3077115913 * lms.y + 0.2309699292 * lms.z,
    -1.2684380046 * lms.x + 2.6097574011 * lms.y - 0.3413193965 * lms.z,
    -0.0041960863 * lms.x - 0.7034186147 * lms.y + 1.7076147010 * lms.z);
}

vec3 fromLab(vec3 lab)
{
  vec3 linear = labToLinear(lab);
  float low = min(linear.r, min(linear.g, linear.b));
  float high = max(linear.r, max(linear.g, linear.b));
  if (low < 0.0 || high > 1.0)
  {
    float inside = 0.0;
    float outside = 1.0;
    for (int i = 0; i < 8; i++)
    {
      float keep = (inside + outside) * 0.5;
      vec3 test = labToLinear(vec3(lab.x, lab.yz * keep));
      if (min(test.r, min(test.g, test.b)) >= 0.0 && max(test.r, max(test.g, test.b)) <= 1.0)
        inside = keep;
      else
        outside = keep;
    }
    linear = labToLinear(vec3(lab.x, lab.yz * inside));
  }
  return clamp(toSrgb(clamp(linear, 0.0, 1.0)), 0.0, 1.0);
}

vec3 toLch(vec3 lab)
{
  return vec3(lab.x, length(lab.yz), atan(lab.z, lab.y));
}

vec3 lchToLab(vec3 lch)
{
  return vec3(lch.x, lch.y * cos(lch.z), lch.y * sin(lch.z));
}

float softClip(float x, float knee)
{
  if (x <= knee) return max(x, 0.0);
  float room = 1.0 - knee;
  return knee + room * (1.0 - exp(-(x - knee) / room));
}

float wrapAngle(float a)
{
  return a - 6.28318530718 * floor((a + 3.14159265359) / 6.28318530718);
}

vec3 recolor(vec3 pixelLab, vec3 sourceLab, vec3 targetLab)
{
  vec3 pixel = toLch(pixelLab);
  vec3 source = toLch(sourceLab);
  vec3 target = toLch(targetLab);
  float lightRatio = pixel.x / max(source.x, 0.001);
  float chromaRatio = pixel.y / max(source.y, 0.001);
  float hueOffset = wrapAngle(pixel.z - source.z) * mix(0.35, 1.0, smoothstep(0.02, 0.08, target.y));
  float lightness = softClip(target.x * lightRatio, 0.9);
  float bright = smoothstep(0.75, 1.0, target.x);
  lightness = mix(lightness, max(lightness, pixel.x), bright * 0.5);
  float chroma = target.y * clamp(chromaRatio, 0.0, 1.6);
  return fromLab(lchToLab(vec3(lightness, chroma, target.z + hueOffset)));
}

vec3 mixLab(vec3 a, vec3 b, float t)
{
  return fromLab(mix(toLab(a), toLab(b), t));
}

vec3 pickTarget(float shade)
{
  if (_style < 0.5) return _target;
  if (_style < 1.5) return mixLab(_target, _target2, smoothstep(0.55, 1.0, shade));
  if (_style < 2.5) return mixLab(_target, _target2, 0.5 + 0.5 * sin(_time * 3.2 + _phase * 0.8));
  if (_style < 3.5) return _target2;
  float t = mod(_time * 0.6 + _phase * 0.25, 2.0);
  t = t < 1.0 ? t : 2.0 - t;
  return mixLab(_target, _target2, t * t * (3.0 - 2.0 * t));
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
    vec3 pixelLab = toLab(rgb);
    vec3 sourceLab = toLab(_source);
    float chroma = length(pixelLab.yz);
    float weight = smoothstep(0.025, 0.09, chroma) * smoothstep(0.08, 0.2, pixelLab.x);
    if (weight > 0.0)
    {
      vec3 target = pickTarget(pixelLab.x / max(sourceLab.x, 0.001));
      vec3 shifted = recolor(pixelLab, sourceLab, toLab(target));
      rgb = mix(rgb, shifted, weight);
    }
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
    setFloat('_style', 0);
    setFloat('_time', 0);
    setFloat('_phase', 0);
    setFloatArray('_source', [1, 1, 1]);
    setFloatArray('_target', [1, 1, 1]);
    setFloatArray('_target2', [1, 1, 1]);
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

  public function setStyle(style:NoteColorStyle, second:FlxColor, phase:Int):Void
  {
    setFloat('_style', style);
    setFloat('_phase', phase);
    setFloatArray('_target2', [second.redFloat, second.greenFloat, second.blueFloat]);
  }

  public function setTime(value:Float):Void
  {
    setFloat('_time', value);
  }

  function set_desaturation(value:Float):Float
  {
    setFloat('_desat', value);
    return desaturation = value;
  }
}
