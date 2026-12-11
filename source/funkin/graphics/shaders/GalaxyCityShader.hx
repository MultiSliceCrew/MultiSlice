package funkin.graphics.shaders;

import flixel.addons.display.FlxRuntimeShader;
import flixel.util.FlxColor;

class GalaxyCityShader extends FlxRuntimeShader
{
  static final SOURCE:String = '#pragma header

uniform float uTime;
uniform float uPulse;
uniform vec2 uResolution;
uniform vec3 extraTint;
uniform vec2 endPosition;
uniform float uMask;

float hash(vec2 p)
{
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float hash1(float n)
{
  return fract(sin(n * 12.9898) * 43758.5453);
}

float noise(vec2 p)
{
  vec2 i = floor(p);
  vec2 f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  float a = hash(i);
  float b = hash(i + vec2(1.0, 0.0));
  float c = hash(i + vec2(0.0, 1.0));
  float d = hash(i + vec2(1.0, 1.0));
  return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p)
{
  float value = 0.0;
  float amplitude = 0.5;
  for (int i = 0; i < 4; i++)
  {
    value += amplitude * noise(p);
    p = p * 2.03 + vec2(1.7, 9.2);
    amplitude *= 0.5;
  }
  return value;
}

vec3 stars(vec2 uv, float scale, float time)
{
  vec2 grid = uv * scale;
  vec2 id = floor(grid);
  vec2 cell = fract(grid) - 0.5;
  float seed = hash(id);
  if (seed < 0.9) return vec3(0.0);
  vec2 jitter = vec2(hash(id + 3.1), hash(id + 7.7)) - 0.5;
  float dist = length(cell - jitter * 0.7);
  float twinkle = 0.55 + 0.45 * sin(time * (1.5 + seed * 4.0) + seed * 40.0);
  return smoothstep(0.12, 0.0, dist) * twinkle * mix(vec3(0.85, 0.7, 1.0), vec3(1.0), seed);
}

vec3 galaxy(vec2 uv, float aspect, float t)
{
  vec2 p = (uv - vec2(0.62, 0.3)) * vec2(aspect, 1.0);
  float radius = length(p);
  float swirl = atan(p.y, p.x) + radius * 2.4 - t * 2.0;
  vec2 q = vec2(cos(swirl), sin(swirl)) * radius;
  float cloud = fbm(q * 2.5 + vec2(t, -t * 0.7));
  float detail = fbm(q * 5.0 - vec2(t * 1.3, t * 0.4) + cloud);
  float arms = pow(0.5 + 0.5 * sin(swirl * 2.0 + cloud * 3.0), 3.0);
  float fade = 1.0 - smoothstep(0.0, 1.4, radius);
  vec3 color = vec3(0.03, 0.01, 0.08);
  color += vec3(0.42, 0.12, 0.82) * cloud * (0.55 + arms * 0.8) * fade;
  color += mix(vec3(0.25, 0.42, 1.0), vec3(0.95, 0.35, 0.95), detail) * detail * detail * arms * 0.75 * fade;
  color += vec3(1.0, 0.8, 1.0) * exp(-radius * 3.4) * (0.5 + uPulse * 0.5);
  vec2 field = uv * vec2(aspect, 1.0);
  color += stars(field + vec2(t * 0.25, 0.0), 55.0, uTime);
  color += stars(field - vec2(t * 0.12, 0.0), 110.0, uTime * 1.3) * 0.6;
  return color;
}

vec4 skyline(float x, float y, float width, float minH, float varH, float seed, float t)
{
  float id = floor(x / width);
  float local = fract(x / width);
  float h = minH + hash1(id + seed) * varH;
  float gap = step(0.08, local) * step(local, 0.94);
  float spire = step(0.45, local) * step(local, 0.55) * step(0.82, hash1(id + seed + 3.0)) * 0.06;
  float inside = step(y, h) * gap + step(y, h + spire) * step(h, y) * gap;
  if (inside < 0.5) return vec4(0.0);
  vec2 cell = vec2(local * 6.0, y * 70.0);
  vec2 cid = floor(cell);
  vec2 cf = fract(cell);
  float window = step(0.25, cf.x) * step(cf.x, 0.75) * step(0.3, cf.y) * step(cf.y, 0.75) * step(y, h - 0.015);
  float lit = step(0.55, hash(cid + vec2(id * 7.0, seed)));
  float flicker = 0.75 + 0.25 * sin(t * (1.0 + hash(cid + 9.0) * 3.0) + hash(cid) * 30.0);
  vec3 warm = mix(vec3(1.0, 0.78, 0.45), vec3(0.75, 0.55, 1.0), hash(cid + 2.0));
  return vec4(warm * window * lit * flicker, 1.0);
}

vec3 cars(float x, float y, float laneY, float dir, float speed, float t, float seed)
{
  float d = abs(y - laneY);
  if (d > 0.03) return vec3(0.0);
  float spacing = 0.55;
  float pos = x - dir * t * speed;
  float id = floor(pos / spacing);
  float local = fract(pos / spacing);
  if (hash1(id + seed) < 0.35) return vec3(0.0);
  float start = 0.15 + hash1(id + seed + 5.0) * 0.5;
  float len = 0.09;
  vec3 color = vec3(0.0);
  float body = step(start, local) * step(local, start + len) * step(d, 0.012);
  vec3 paint = mix(vec3(0.35, 0.1, 0.6), vec3(0.1, 0.3, 0.8), hash1(id + seed + 2.0));
  color += paint * body * 0.6;
  float front = dir > 0.0 ? start + len : start;
  float back = dir > 0.0 ? start : start + len;
  float df = length(vec2((local - front) * spacing * 6.0, d * 30.0));
  float db = length(vec2((local - back) * spacing * 6.0, d * 30.0));
  color += vec3(1.0, 0.95, 0.8) * exp(-df * 6.0) * 1.4;
  color += vec3(1.0, 0.15, 0.25) * exp(-db * 7.0) * 1.1;
  float beam = step(0.0, (local - front) * dir) * exp(-abs(local - front) * 25.0) * exp(-d * 120.0);
  color += vec3(1.0, 0.9, 0.7) * beam * 0.35;
  return color;
}

vec3 scene(vec2 uv)
{
  float aspect = uResolution.x / max(uResolution.y, 1.0);
  float t = uTime * 0.06;
  vec3 color = galaxy(uv, aspect, t);
  float x = uv.x * aspect;
  float y = 1.0 - uv.y;
  color += vec3(0.5, 0.15, 0.7) * exp(-max(y - 0.12, 0.0) * 6.0) * 0.35;

  vec4 far = skyline(x + uTime * 0.004, y - 0.08, 0.07, 0.12, 0.22, 11.0, uTime);
  if (far.a > 0.0) color = mix(color, vec3(0.09, 0.04, 0.17) + far.rgb * 0.45, 0.92);
  vec4 near = skyline(x + uTime * 0.01, y - 0.08, 0.11, 0.06, 0.18, 37.0, uTime);
  if (near.a > 0.0) color = vec3(0.04, 0.015, 0.08) + near.rgb * 0.85;

  if (y < 0.085)
  {
    vec3 road = vec3(0.025, 0.015, 0.045);
    float stripe = step(abs(y - 0.042), 0.0018) * step(0.5, fract(x * 6.0));
    road += vec3(0.6, 0.55, 0.7) * stripe * 0.5;
    road += vec3(0.45, 0.2, 0.7) * smoothstep(0.03, 0.085, y) * 0.15;
    color = road;
  }
  if (y > 0.08 && y < 0.09) color = mix(color, vec3(0.6, 0.35, 0.95), 0.5);

  float lampX = fract(x * 3.0);
  float lamp = exp(-length(vec2((lampX - 0.5) * 3.0, (y - 0.11) * 12.0)) * 4.0);
  color += vec3(1.0, 0.65, 0.95) * lamp * 0.35;

  color += cars(x, y, 0.024, 1.0, 0.35, uTime, 3.0);
  color += cars(x, y, 0.062, -1.0, 0.28, uTime, 17.0);
  color *= 1.0 + uPulse * 0.15;
  return color;
}

void main()
{
  vec2 uv = openfl_TextureCoordv;
  float mask = 1.0;
  if (uMask > 0.5)
  {
    float angle = atan(1.0, endPosition.x / openfl_TextureSize.x);
    float uvA = atan(uv.y, uv.x);
    mask = 1.0 - smoothstep(angle - 0.004, angle + 0.004, uvA);
  }
  vec3 color = scene(uv) * extraTint;
  gl_FragColor = vec4(color, 1.0) * mask * openfl_Alphav;
}
';

  public var time(default, set):Float = 0;

  public var pulse(default, set):Float = 0;

  public var extraColor(default, set):FlxColor = FlxColor.WHITE;

  public function new(width:Float, height:Float, mask:Bool = true)
  {
    super(SOURCE);
    setFloatArray('uResolution', [width, height]);
    setFloatArray('endPosition', [90, 100]);
    setFloat('uMask', mask ? 1 : 0);
    time = 0;
    pulse = 0;
    extraColor = FlxColor.WHITE;
  }

  public function resize(width:Float, height:Float):Void
  {
    setFloatArray('uResolution', [width, height]);
  }

  public function update(elapsed:Float):Void
  {
    time += elapsed;
    if (pulse > 0) pulse = Math.max(0, pulse - elapsed * 2.5);
  }

  function set_time(value:Float):Float
  {
    time = value;
    setFloat('uTime', value);
    return value;
  }

  function set_pulse(value:Float):Float
  {
    pulse = value;
    setFloat('uPulse', value);
    return value;
  }

  function set_extraColor(value:FlxColor):FlxColor
  {
    extraColor = value;
    setFloatArray('extraTint', [value.redFloat, value.greenFloat, value.blueFloat]);
    return value;
  }
}
