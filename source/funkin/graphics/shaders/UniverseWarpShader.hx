package funkin.graphics.shaders;

import flixel.addons.display.FlxRuntimeShader;

class UniverseWarpShader extends FlxRuntimeShader
{
  static final SOURCE:String = '#pragma header

uniform float uProgress;
uniform float uTime;
uniform vec2 uResolution;
uniform vec2 uCenter;

float hash1(float n)
{
  return fract(sin(n * 12.9898) * 43758.5453);
}

vec2 rotate(vec2 p, float a)
{
  float c = cos(a);
  float s = sin(a);
  return vec2(p.x * c - p.y * s, p.x * s + p.y * c);
}

vec3 tunnel(vec2 p, float t)
{
  float r = max(length(p), 0.001);
  float a = atan(p.y, p.x);
  float depth = 0.35 / r + t * 2.2;
  float bands = 0.5 + 0.5 * sin(a * 6.0 + depth * 3.0 + sin(depth * 0.7) * 2.0);
  float rings = 0.5 + 0.5 * sin(depth * 9.0);
  vec3 color = mix(vec3(0.12, 0.03, 0.3), vec3(0.55, 0.2, 1.0), bands);
  color = mix(color, vec3(0.3, 0.6, 1.0), rings * 0.35 * bands);
  float lane = floor((a + 3.14159) * 38.0);
  float streak = fract(depth * 0.6 + hash1(lane) * 7.0);
  float line = step(0.78, hash1(lane + 4.0)) * smoothstep(0.0, 0.08, streak) * smoothstep(0.35, 0.08, streak);
  color += vec3(1.0, 0.9, 1.0) * line * 1.4;
  color += vec3(1.0, 0.75, 1.0) * exp(-r * 9.0) * 2.0;
  color *= smoothstep(0.0, 0.08, r) * 0.6 + 0.4;
  return color;
}

void main()
{
  vec2 uv = openfl_TextureCoordv;
  float aspect = uResolution.x / max(uResolution.y, 1.0);
  float p = clamp(uProgress, 0.0, 1.0);
  vec2 d = (uv - uCenter) * vec2(aspect, 1.0);
  float r = length(d);

  float twist = p * p * 5.0 * exp(-r * 1.6);
  vec2 warped = rotate(d, twist) * (1.0 + p * p * 2.5 * (1.0 - smoothstep(0.0, 1.2, r)));
  vec4 screen = vec4(0.0);
  for (int i = 0; i < 8; i++)
  {
    float k = 1.0 - float(i) * 0.03 * p;
    vec2 s = uCenter + warped * k / vec2(aspect, 1.0);
    screen += flixel_texture2D(bitmap, clamp(s, vec2(0.001), vec2(0.999)));
  }
  screen /= 8.0;
  screen.rgb = mix(screen.rgb, screen.rgb * vec3(0.8, 0.6, 1.2), p * 0.6);

  float portal = p * p * 2.2;
  float edge = r - portal;
  float inside = 1.0 - smoothstep(-0.02, 0.02, edge);
  vec3 color = mix(screen.rgb, tunnel(rotate(d, -uTime * 0.6), uTime), inside);
  float rim = exp(-abs(edge) * 28.0) * step(0.001, p) * (1.0 - smoothstep(0.85, 1.0, p));
  color += vec3(0.85, 0.45, 1.0) * rim * 1.6;
  color += vec3(1.0, 0.95, 1.0) * smoothstep(0.88, 1.0, p) * 0.85;
  gl_FragColor = vec4(color, 1.0);
}
';

  public var progress(default, set):Float = 0;

  public var time(default, set):Float = 0;

  public function new(width:Float, height:Float)
  {
    super(SOURCE);
    setFloatArray('uResolution', [width, height]);
    setFloatArray('uCenter', [0.5, 0.5]);
    progress = 0;
    time = 0;
  }

  public function setCenter(x:Float, y:Float):Void
  {
    setFloatArray('uCenter', [x, y]);
  }

  public function update(elapsed:Float):Void
  {
    time += elapsed;
  }

  function set_progress(value:Float):Float
  {
    progress = value;
    setFloat('uProgress', value);
    return value;
  }

  function set_time(value:Float):Float
  {
    time = value;
    setFloat('uTime', value);
    return value;
  }
}
