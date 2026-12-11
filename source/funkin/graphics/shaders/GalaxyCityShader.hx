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
  float coreFade = smoothstep(0.03, 0.35, radius);
  float arms = mix(0.35, pow(0.5 + 0.5 * sin(swirl * 2.0 + cloud * 3.0), 3.0), coreFade);
  float fade = 1.0 - smoothstep(0.0, 1.4, radius);
  vec3 color = vec3(0.03, 0.01, 0.08);
  color += vec3(0.42, 0.12, 0.82) * cloud * (0.55 + arms * 0.8) * fade;
  color += mix(vec3(0.25, 0.42, 1.0), vec3(0.95, 0.35, 0.95), detail) * detail * detail * arms * 0.75 * fade;
  color += vec3(1.0, 0.8, 1.0) * exp(-radius * 3.4) * (0.5 + uPulse * 0.5);
  color += vec3(1.0, 0.85, 1.0) * exp(-radius * radius * 60.0) * 0.35;
  vec2 field = uv * vec2(aspect, 1.0);
  color += stars(field + vec2(t * 0.25, 0.0), 55.0, uTime);
  color += stars(field - vec2(t * 0.12, 0.0), 110.0, uTime * 1.3) * 0.6;
  return color;
}

float sdBox(vec2 p, vec2 b, float r)
{
  vec2 d = abs(p) - b + r;
  return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}

vec3 windowColor(float h, float t, float flick)
{
  vec3 warm = vec3(1.0, 0.72, 0.38);
  vec3 white = vec3(0.92, 0.9, 1.0);
  vec3 tv = vec3(0.35, 0.55, 1.0) * (0.6 + 0.4 * sin(t * 7.0 + flick * 50.0) * sin(t * 3.1 + flick * 20.0));
  if (h < 0.68) return warm * (0.85 + 0.3 * flick);
  if (h < 0.9) return white;
  return tv;
}

float building(float x, float y, float cellW, float minH, float varH, float seed, float t, out vec3 col, out vec3 glow)
{
  col = vec3(0.0);
  glow = vec3(0.0);
  float id = floor(x / cellW);
  float f = fract(x / cellW);
  float h0 = hash1(id + seed);
  float h1 = hash1(id + seed + 1.7);
  float h2 = hash1(id + seed + 3.1);
  float h3 = hash1(id + seed + 5.3);
  float a = 0.03 + h0 * 0.18;
  float b = 0.82 + h1 * 0.16;
  float height = minH + pow(h2, 1.6) * varH;
  float wid = b - a;

  float pole = step(0.72, h3);
  float poleX = a + wid * (0.3 + h0 * 0.4);
  float poleTop = height + 0.02 + h1 * 0.04;
  float blink = step(0.5, fract(t * 0.5 + h2));
  vec2 lp = vec2((f - poleX) * cellW, y - poleTop);
  glow += pole * vec3(1.0, 0.1, 0.12) * exp(-length(lp) * 220.0) * blink * 2.5;
  glow += pole * vec3(1.0, 0.15, 0.2) * exp(-length(lp) * 60.0) * blink * 0.25;

  float setback = step(0.55, h3) * (1.0 - pole);
  float upper = height * (0.72 + h0 * 0.12);
  float inset = wid * 0.16;
  float body = step(a, f) * step(f, b) * step(y, upper * setback + height * (1.0 - setback));
  float top = setback * step(a + inset, f) * step(f, b - inset) * step(y, height);
  float poleBody = pole * step(abs((f - poleX) * cellW), 0.0012) * step(height, y) * step(y, poleTop);
  float inside = max(max(body, top), poleBody);
  if (inside < 0.5) return 0.0;

  float rel = (f - a) / max(wid, 0.001);
  vec3 facade = mix(vec3(0.05, 0.035, 0.1), vec3(0.09, 0.06, 0.15), h1);
  facade *= 0.75 + 0.5 * smoothstep(0.0, 0.08, rel) * (1.0 - smoothstep(0.92, 1.0, rel) * 0.6);
  facade += vec3(0.25, 0.12, 0.35) * exp(-rel * 40.0) * 0.35;
  facade += vec3(0.35, 0.15, 0.3) * exp(-y * 9.0) * 0.25;
  float roofEdge = step(abs(y - (top > 0.5 && body < 0.5 ? height : (setback > 0.5 ? upper : height))), 0.0015);
  facade += vec3(0.25, 0.18, 0.4) * roofEdge * 0.5;

  float wx = (f - a) * cellW;
  float colW = 0.0105 + h3 * 0.006;
  float floorH = 0.014 + h0 * 0.006;
  vec2 cell = vec2(wx / colW, y / floorH);
  vec2 cid = floor(cell);
  vec2 cf = fract(cell);
  float edgeL = step(colW * 0.6, wx);
  float edgeR = step(wx, wid * cellW - colW * 0.6);
  float roofGap = step(y, (setback > 0.5 && body > 0.5 ? upper : height) - floorH * 0.9);
  float wide = step(0.5, h2);
  float wmask = step(0.18 - wide * 0.1, cf.x) * step(cf.x, 0.82 + wide * 0.1) * step(0.28, cf.y) * step(cf.y, 0.78);
  wmask *= edgeL * edgeR * roofGap * (1.0 - poleBody);
  float litRatio = 0.18 + h1 * 0.55;
  float cellHash = hash(cid + vec2(id * 13.0, seed));
  float floorLit = step(0.94, hash(vec2(cid.y, id + seed)));
  float lit = max(step(cellHash, litRatio), floorLit);
  float flick = hash(cid + vec2(seed, id) + 4.0);
  float slowToggle = step(0.985, hash(cid + floor(t * 0.15 + flick)));
  lit = abs(lit - slowToggle);
  vec3 win = windowColor(hash(cid + 11.0 + id), t, flick) * lit;
  vec3 dark = vec3(0.06, 0.07, 0.14) + vec3(0.1, 0.06, 0.2) * smoothstep(0.3, 0.8, cf.y) * 0.4;
  col = mix(facade, mix(dark, win * (0.75 + 0.25 * cf.y), lit), wmask);
  glow += win * wmask * 0.15;
  return 1.0;
}

vec3 carShape(float u, float v, float len, float s, float type, float hcol, float dir, out float cover)
{
  cover = 0.0;
  float bodyTop = type > 0.85 ? 0.05 : (type > 0.6 ? 0.032 : 0.02);
  float wr = 0.0065 * s;
  float sd = sdBox(vec2(u - len * 0.5, v - (bodyTop * s + 0.004 * s) * 0.5 - 0.004 * s), vec2(len * 0.5, (bodyTop * s - 0.004 * s) * 0.5 + 0.002 * s), 0.004 * s);
  float cabinL = type > 0.6 ? len * 0.95 : len * 0.5;
  float cabinX = type > 0.6 ? len * 0.5 : len * (dir > 0.0 ? 0.42 : 0.58);
  float cabinH = type > 0.6 ? 0.0 : 0.011 * s;
  float cab = sdBox(vec2(u - cabinX, v - bodyTop * s - cabinH * 0.5), vec2(cabinL * 0.5, cabinH * 0.5 + 0.0005), 0.004 * s);
  float w1 = length(vec2(u - len * 0.2, v - wr)) - wr;
  float w2 = length(vec2(u - len * 0.8, v - wr)) - wr;
  float shape = min(min(sd, cab), min(w1, w2));
  cover = 1.0 - smoothstep(-0.0008, 0.0008, shape);
  if (cover <= 0.0) return vec3(0.0);

  vec3 paint = mix(vec3(0.5, 0.08, 0.12), vec3(0.12, 0.22, 0.55), hcol);
  paint = mix(paint, vec3(0.75, 0.75, 0.8), step(0.8, hcol));
  paint = mix(paint, vec3(0.04), step(hcol, 0.12));
  if (type > 0.85) paint = vec3(0.7, 0.45, 0.12);
  vec3 col = paint * (0.25 + 0.5 * smoothstep(0.0, bodyTop * s, v));
  col += vec3(0.9, 0.8, 1.0) * exp(-abs(v - bodyTop * s * 0.85) * 400.0 / s) * 0.12;

  float glass = 0.0;
  if (type > 0.6)
  {
    float row = step(bodyTop * s * 0.55, v) * step(v, bodyTop * s * 0.88);
    float panes = step(0.15, fract(u / (0.012 * s))) * step(len * 0.08, u) * step(u, len * 0.92);
    glass = row * panes;
    col = mix(col, type > 0.85 ? vec3(1.0, 0.85, 0.55) * 0.9 : vec3(0.15, 0.18, 0.3), glass);
  }
  else
  {
    glass = step(cab, 0.0) * step(bodyTop * s + 0.0015 * s, v) * step(sdBox(vec2(u - cabinX, v - bodyTop * s - cabinH * 0.5), vec2(cabinL * 0.5 - 0.003 * s, cabinH * 0.5 - 0.002 * s), 0.002 * s), 0.0);
    col = mix(col, vec3(0.12, 0.16, 0.28) + vec3(0.3, 0.25, 0.5) * smoothstep(0.0, cabinH, v - bodyTop * s) * 0.4, glass);
  }
  float wheel = step(min(w1, w2), 0.0);
  col = mix(col, vec3(0.015), wheel);
  float hub = step(min(length(vec2(u - len * 0.2, v - wr)), length(vec2(u - len * 0.8, v - wr))), wr * 0.45);
  col = mix(col, vec3(0.25, 0.25, 0.3), hub * wheel);
  return col;
}

vec3 traffic(float x, float y, float baseY, float s, float dir, float speed, float t, float seed, inout float occlude)
{
  float spacing = 0.42 + hash1(seed) * 0.2;
  float pos = x - dir * t * speed;
  float id = floor(pos / spacing);
  float local = fract(pos / spacing) * spacing;
  vec3 color = vec3(0.0);
  if (hash1(id + seed) < 0.3) return color;
  float type = hash1(id + seed + 4.0);
  float len = (type > 0.85 ? 0.2 : (type > 0.6 ? 0.12 : 0.085 + hash1(id + seed + 6.0) * 0.02)) * s;
  float start = 0.02 + hash1(id + seed + 5.0) * (spacing - len - 0.25 * s - 0.04);
  float u = local - start;
  float v = y - baseY;
  float frontU = dir > 0.0 ? len : 0.0;
  float backU = dir > 0.0 ? 0.0 : len;
  float lightV = (type > 0.85 ? 0.012 : 0.011) * s;

  float cover;
  vec3 body = carShape(u, v, len, s, type, hash1(id + seed + 8.0), dir, cover);
  color = body * cover;
  occlude = max(occlude, cover);

  vec2 hf = vec2((u - frontU) * 1.0, (v - lightV) * 1.6);
  vec2 hb = vec2((u - backU) * 1.0, (v - lightV) * 1.6);
  color += vec3(1.0, 0.96, 0.85) * exp(-length(hf) * 900.0 / s) * 2.5;
  color += vec3(1.0, 0.9, 0.7) * exp(-length(hf) * 160.0 / s) * 0.35;
  color += vec3(1.0, 0.08, 0.12) * exp(-length(hb) * 900.0 / s) * 2.0;
  color += vec3(1.0, 0.1, 0.15) * exp(-length(hb) * 180.0 / s) * 0.3;

  float ahead = (u - frontU) * dir;
  float beam = step(0.0, ahead) * exp(-ahead * 28.0 / s) * smoothstep(0.01 * s + ahead * 0.12, 0.0, abs(v - lightV + ahead * 0.05)) * smoothstep(0.0, 0.004, ahead);
  color += vec3(1.0, 0.92, 0.75) * beam * 0.22 * (1.0 - cover);

  float shadowV = v + 0.002 * s;
  float underCar = step(0.0, u) * step(u, len) * smoothstep(0.006 * s, 0.0, abs(shadowV));
  color -= vec3(0.04) * underCar * (1.0 - cover);
  return color;
}

vec3 roadReflection(float x, float y, float roadTop, float t)
{
  vec3 refl = vec3(0.0);
  float lampSpacing = 0.5;
  float lx = (floor(x / lampSpacing) + 0.5) * lampSpacing + 0.018;
  float dx = x - lx;
  float ripple = 0.7 + 0.3 * sin(y * 900.0 + t * 3.0 + x * 40.0);
  refl += vec3(1.0, 0.7, 0.9) * exp(-abs(dx) * 90.0) * smoothstep(0.0, roadTop, y) * 0.35 * ripple;
  float cityGlow = fbm(vec2(x * 18.0, 1.0)) ;
  refl += vec3(0.6, 0.3, 0.7) * cityGlow * smoothstep(0.0, roadTop, y) * 0.12 * ripple;
  return refl;
}

vec3 scene(vec2 uv)
{
  float aspect = uResolution.x / max(uResolution.y, 1.0);
  float t = uTime * 0.06;
  float x = uv.x * aspect;
  float y = 1.0 - uv.y;
  float ground = 0.125;
  float roadTop = 0.105;

  vec3 color = galaxy(uv, aspect, t);
  float horizon = exp(-max(y - ground, 0.0) * 5.5);
  color = mix(color, vec3(0.42, 0.16, 0.42), horizon * 0.45);
  color += vec3(0.95, 0.45, 0.4) * exp(-max(y - ground, 0.0) * 14.0) * 0.18;

  vec3 bcol;
  vec3 bglow;
  float cover = building(x + uTime * 0.0015 + 3.0, y - ground, 0.075, 0.1, 0.32, 11.0, uTime, bcol, bglow);
  vec3 haze = vec3(0.3, 0.13, 0.33);
  if (cover > 0.0) color = mix(bcol, haze, 0.55);
  color += bglow * 0.6;

  cover = building(x + uTime * 0.003 + 7.0, y - ground, 0.11, 0.06, 0.38, 37.0, uTime, bcol, bglow);
  if (cover > 0.0) color = mix(bcol, haze, 0.22);
  color += bglow;

  cover = building(x + uTime * 0.005, y - ground, 0.17, 0.035, 0.17, 71.0, uTime, bcol, bglow);
  if (cover > 0.0) color = bcol;
  color += bglow;

  float fogBand = exp(-abs(y - ground - 0.02) * 30.0);
  color = mix(color, vec3(0.38, 0.18, 0.4), fogBand * 0.18);

  float lampSpacing = 0.5;
  float cellX = floor(x / lampSpacing);
  float lx = (cellX + 0.5) * lampSpacing;
  float poleTop = ground + 0.09;
  float poleMask = step(abs(x - lx), 0.0016) * step(roadTop, y) * step(y, poleTop);
  float armMask = step(lx, x) * step(x, lx + 0.02) * step(abs(y - poleTop), 0.0012);
  vec2 head = vec2(x - (lx + 0.018), y - (poleTop - 0.003));

  if (y < ground && y >= roadTop)
  {
    vec3 walk = vec3(0.11, 0.08, 0.15);
    walk += vec3(0.25, 0.15, 0.3) * step(0.55, fract(x * 40.0)) * 0.05;
    walk += vec3(0.5, 0.4, 0.6) * step(abs(y - roadTop - 0.0012), 0.0012) * 0.5;
    color = walk;
  }
  if (y < roadTop)
  {
    vec3 road = mix(vec3(0.02, 0.016, 0.035), vec3(0.05, 0.035, 0.07), smoothstep(0.0, roadTop, y));
    road *= 0.85 + 0.15 * noise(vec2(x * 300.0, y * 300.0));
    float dash = step(abs(y - roadTop * 0.5), 0.0011) * step(0.45, fract(x * 5.0));
    road += vec3(0.75, 0.7, 0.55) * dash * 0.4;
    road += vec3(0.6, 0.55, 0.65) * step(abs(y - 0.004), 0.0009) * 0.25;
    road += roadReflection(x, y, roadTop, uTime);
    color = road;
  }

  color = mix(color, vec3(0.02, 0.015, 0.03), max(poleMask, armMask));
  float cone = step(y, poleTop) * step(roadTop * 0.0, y) * smoothstep(0.05 + (poleTop - y) * 0.35, 0.0, abs(head.x)) * smoothstep(0.0, 0.1, poleTop - y);
  color += vec3(1.0, 0.72, 0.85) * cone * 0.07 * (1.0 - poleMask);
  color += vec3(1.0, 0.85, 0.95) * exp(-length(head * vec2(1.0, 1.8)) * 260.0) * 2.2;
  color += vec3(1.0, 0.6, 0.85) * exp(-length(head) * 35.0) * 0.18;

  float occl = 0.0;
  vec3 far = traffic(x, y, roadTop * 0.56, 0.78, -1.0, 0.24, uTime, 17.0, occl);
  vec3 nearOcclColor = vec3(0.0);
  float nearOccl = 0.0;
  vec3 near = traffic(x, y, 0.008, 1.0, 1.0, 0.33, uTime, 3.0, nearOccl);
  color = mix(color, vec3(0.0), occl) + far;
  color = mix(color, vec3(0.0), nearOccl) + near;
  color += vec3(1.0, 0.7, 0.85) * exp(-length(head) * 25.0) * 0.05 * (occl + nearOccl);

  color *= 1.0 + uPulse * 0.12;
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
