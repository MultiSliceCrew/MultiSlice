package funkin.ui.debug.shader;

class ShaderTemplates
{
  public static final NAMES:Array<String> = [
    'Basic', 'Grayscale', 'Invert', 'Wave', 'Chromatic Aberration', 'Vignette', 'Pixelate', 'Scanlines', 'Glitch', 'Hue Shift', 'Bloom Glow', 'Blur'
  ];

  public static final DEFAULT_VERTEX:String = "#pragma header

void main()
{
	#pragma body
}
";

  public static function get(name:String):String
  {
    return switch (name)
    {
      case 'Grayscale': "#pragma header

uniform float amount;

void main()
{
	vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);
	float gray = dot(color.rgb, vec3(0.299, 0.587, 0.114));
	gl_FragColor = vec4(mix(color.rgb, vec3(gray), amount), color.a);
}
";
      case 'Invert': "#pragma header

uniform float amount;

void main()
{
	vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);
	vec3 inverted = vec3(color.a) - color.rgb;
	gl_FragColor = vec4(mix(color.rgb, inverted, amount), color.a);
}
";
      case 'Wave': "#pragma header

uniform float iTime;
uniform float strength;
uniform float frequency;

void main()
{
	vec2 uv = openfl_TextureCoordv;
	uv.x += sin(uv.y * frequency + iTime * 3.0) * strength * 0.01;
	gl_FragColor = flixel_texture2D(bitmap, uv);
}
";
      case 'Chromatic Aberration': "#pragma header

uniform float amount;

void main()
{
	vec2 uv = openfl_TextureCoordv;
	vec2 offset = vec2(amount * 0.005, 0.0);
	vec4 center = flixel_texture2D(bitmap, uv);
	float red = flixel_texture2D(bitmap, uv + offset).r;
	float blue = flixel_texture2D(bitmap, uv - offset).b;
	gl_FragColor = vec4(red, center.g, blue, center.a);
}
";
      case 'Vignette': "#pragma header

uniform float strength;
uniform float size;

void main()
{
	vec2 uv = openfl_TextureCoordv;
	vec4 color = flixel_texture2D(bitmap, uv);
	float distanceFromCenter = distance(uv, vec2(0.5));
	float shade = smoothstep(size, size - 0.35, distanceFromCenter * (1.0 + strength));
	gl_FragColor = vec4(color.rgb * shade, color.a);
}
";
      case 'Pixelate': "#pragma header

uniform float pixelSize;

void main()
{
	vec2 size = openfl_TextureSize / max(pixelSize, 1.0);
	vec2 uv = floor(openfl_TextureCoordv * size) / size;
	gl_FragColor = flixel_texture2D(bitmap, uv);
}
";
      case 'Scanlines': "#pragma header

uniform float iTime;
uniform float strength;

void main()
{
	vec2 uv = openfl_TextureCoordv;
	vec4 color = flixel_texture2D(bitmap, uv);
	float line = sin((uv.y * openfl_TextureSize.y + iTime * 30.0) * 1.5) * 0.5 + 0.5;
	gl_FragColor = vec4(color.rgb * (1.0 - line * strength), color.a);
}
";
      case 'Glitch': "#pragma header

uniform float iTime;
uniform float amount;

float random(vec2 point)
{
	return fract(sin(dot(point, vec2(12.9898, 78.233))) * 43758.5453);
}

void main()
{
	vec2 uv = openfl_TextureCoordv;
	float block = floor(uv.y * 24.0);
	float noise = random(vec2(block, floor(iTime * 12.0)));
	if (noise > 1.0 - amount * 0.3) uv.x += (noise - 0.5) * amount * 0.1;
	vec4 color = flixel_texture2D(bitmap, uv);
	color.r = flixel_texture2D(bitmap, uv + vec2(amount * 0.004, 0.0)).r;
	gl_FragColor = color;
}
";
      case 'Hue Shift': "#pragma header

uniform float hue;

vec3 shiftHue(vec3 color, float angle)
{
	const vec3 k = vec3(0.57735);
	float cosAngle = cos(angle);
	return color * cosAngle + cross(k, color) * sin(angle) + k * dot(k, color) * (1.0 - cosAngle);
}

void main()
{
	vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);
	gl_FragColor = vec4(shiftHue(color.rgb, hue * 6.28318), color.a);
}
";
      case 'Bloom Glow': "#pragma header

uniform float strength;
uniform float radius;

void main()
{
	vec2 uv = openfl_TextureCoordv;
	vec2 texel = radius / openfl_TextureSize;
	vec4 color = flixel_texture2D(bitmap, uv);
	vec4 glow = vec4(0.0);
	for (int x = -2; x <= 2; x++)
	{
		for (int y = -2; y <= 2; y++)
		{
			glow += flixel_texture2D(bitmap, uv + vec2(float(x), float(y)) * texel);
		}
	}
	glow /= 25.0;
	gl_FragColor = color + glow * strength * color.a;
}
";
      case 'Blur': "#pragma header

uniform float radius;

void main()
{
	vec2 uv = openfl_TextureCoordv;
	vec2 texel = radius / openfl_TextureSize;
	vec4 sum = vec4(0.0);
	for (int x = -2; x <= 2; x++)
	{
		for (int y = -2; y <= 2; y++)
		{
			sum += flixel_texture2D(bitmap, uv + vec2(float(x), float(y)) * texel);
		}
	}
	gl_FragColor = sum / 25.0;
}
";
      default: "#pragma header

uniform float iTime;
uniform float amount;

void main()
{
	vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);
	color.rgb *= 1.0 + sin(iTime * 2.0) * amount * 0.25;
	gl_FragColor = color;
}
";
    }
  }

  public static function getDefaultUniform(name:String):Float
  {
    return switch (name)
    {
      case 'amount' | 'strength': 0.5;
      case 'frequency': 20;
      case 'size': 0.8;
      case 'pixelSize': 8;
      case 'radius': 2;
      default: 0;
    }
  }

  public static function getDefaultVector(name:String, size:Int):Array<Float>
  {
    final lower:String = name.toLowerCase();
    final fill:Float = lower.contains('color') || lower.contains('tint') || lower.contains('scale') ? 1 : 0;
    return [for (_ in 0...size) fill];
  }

  public static function isShadertoy(source:String):Bool
  {
    return ~/void\s+mainImage\s*\(/.match(source);
  }

  public static function convertShadertoy(source:String):String
  {
    var body:String = source.replace('\r\n', '\n');
    body = ~/^\s*#version[^\n]*\n/gm.replace(body, '');
    body = ~/^\s*uniform\s+\w+\s+(iTime|iResolution|iMouse|iTimeDelta|iFrame|iChannel[0-9])\s*;[^\n]*\n/gm.replace(body, '');
    body = ~/\b(texture2D|texture)\s*\(\s*iChannel[0-9]\s*,/g.replace(body, 'shadertoyTexture(');
    return '#pragma header

uniform float iTime;
uniform vec4 iMouse;
#define iResolution vec3(openfl_TextureSize, 1.0)
#define iTimeDelta 0.016
#define iFrame int(iTime * 60.0)

vec4 shadertoyTexture(vec2 uv)
{
	return flixel_texture2D(bitmap, vec2(uv.x, 1.0 - uv.y));
}

' + body.trim() + '

void main()
{
	vec4 color = vec4(0.0);
	mainImage(color, vec2(openfl_TextureCoordv.x, 1.0 - openfl_TextureCoordv.y) * openfl_TextureSize);
	float mask = flixel_texture2D(bitmap, openfl_TextureCoordv).a;
	gl_FragColor = vec4(color.rgb * mask, color.a * mask);
}
';
  }
}
