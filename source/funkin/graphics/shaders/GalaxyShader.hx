package funkin.graphics.shaders;

import flixel.addons.display.FlxRuntimeShader;

class GalaxyShader extends FlxRuntimeShader
{
  static final SOURCE:String = '#pragma header

uniform float uTime;
uniform float uPulse;
uniform vec2 uResolution;

float hash(vec2 p)
{
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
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
  float glow = smoothstep(0.12, 0.0, dist) * twinkle;
  return glow * mix(vec3(0.85, 0.7, 1.0), vec3(1.0), seed);
}

void main()
{
  vec2 uv = openfl_TextureCoordv;
  float aspect = uResolution.x / max(uResolution.y, 1.0);
  vec2 p = (uv - vec2(0.5, 0.5)) * vec2(aspect, 1.0);
  float t = uTime * 0.06;
  float radius = length(p);
  float angle = atan(p.y, p.x);
  float swirl = angle + radius * 2.4 - t * 2.0;
  vec2 q = vec2(cos(swirl), sin(swirl)) * radius;
  float cloud = fbm(q * 2.5 + vec2(t, -t * 0.7));
  float detail = fbm(q * 5.0 - vec2(t * 1.3, t * 0.4) + cloud);
  float arms = pow(0.5 + 0.5 * sin(swirl * 2.0 + cloud * 3.0), 3.0);
  float fade = 1.0 - smoothstep(0.0, 1.35, radius);
  vec3 color = vec3(0.03, 0.01, 0.08);
  color += vec3(0.42, 0.12, 0.82) * cloud * (0.55 + arms * 0.8) * fade;
  color += mix(vec3(0.25, 0.42, 1.0), vec3(0.95, 0.35, 0.95), detail) * detail * detail * arms * 0.75 * fade;
  color += vec3(1.0, 0.8, 1.0) * exp(-radius * 3.4) * (0.55 + uPulse * 0.5);
  vec2 field = uv * vec2(aspect, 1.0);
  color += stars(field + vec2(t * 0.25, 0.0), 55.0, uTime);
  color += stars(field - vec2(t * 0.12, 0.0), 110.0, uTime * 1.3) * 0.6;
  color *= 1.0 + uPulse * 0.2;
  color *= 1.0 - smoothstep(0.65, 1.45, radius) * 0.85;
  gl_FragColor = vec4(color, 1.0) * openfl_Alphav;
}
';

  public var time(default, set):Float = 0;

  public var pulse(default, set):Float = 0;

  public function new(width:Float, height:Float)
  {
    super(SOURCE);
    setFloatArray('uResolution', [width, height]);
    time = 0;
    pulse = 0;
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
}
