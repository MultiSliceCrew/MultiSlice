package funkin.ui.haxeui.components.editors.code;

import flixel.util.FlxColor;

enum abstract CodeTokenKind(Int) to Int
{
  var COMMENT = 0;
  var DIRECTIVE = 1;
  var KEYWORD = 2;
  var TYPE = 3;
  var FUNCTION = 4;
  var NUMBER = 5;
  var BUILTIN = 6;
  var STRING = 7;
}

typedef CodeToken =
{
  var start:Int;
  var end:Int;
  var kind:CodeTokenKind;
}

class CodeHighlighter
{
  public static final TEXT_COLOR:FlxColor = 0xFFD8DCE6;

  public static final COLORS:Array<FlxColor> = [0xFF7A8A6E, 0xFFD787C5, 0xFF7FA7F2, 0xFF55D1B2, 0xFFE9D98A, 0xFFF0A36B, 0xFF8FD3F4, 0xFFA8D58B];

  static final GLSL_KEYWORDS:Array<String> = [
    'attribute', 'break', 'case', 'const', 'continue', 'default', 'discard', 'do', 'else', 'false', 'flat', 'for', 'highp', 'if', 'in', 'inout',
    'invariant', 'layout', 'lowp', 'mediump', 'out', 'precision', 'return', 'smooth', 'struct', 'switch', 'true', 'uniform', 'varying', 'while'
  ];

  static final GLSL_TYPES:Array<String> = [
    'bool', 'bvec2', 'bvec3', 'bvec4', 'float', 'int', 'ivec2', 'ivec3', 'ivec4', 'mat2', 'mat3', 'mat4', 'sampler2D', 'samplerCube', 'uint', 'vec2',
    'vec3', 'vec4', 'void'
  ];

  static final GLSL_FUNCTIONS:Array<String> = [
    'abs', 'acos', 'all', 'any', 'asin', 'atan', 'ceil', 'clamp', 'cos', 'cross', 'dFdx', 'dFdy', 'degrees', 'distance', 'dot', 'equal', 'exp', 'exp2',
    'faceforward', 'floor', 'fract', 'fwidth', 'greaterThan', 'greaterThanEqual', 'inversesqrt', 'length', 'lessThan', 'lessThanEqual', 'log', 'log2',
    'matrixCompMult', 'max', 'min', 'mix', 'mod', 'normalize', 'not', 'notEqual', 'pow', 'radians', 'reflect', 'refract', 'round', 'sign', 'sin',
    'smoothstep', 'sqrt', 'step', 'tan', 'texture', 'texture2D', 'textureCube', 'textureLod', 'textureSize', 'trunc'
  ];

  static final GLSL_BUILTINS:Array<String> = [
    'bitmap', 'iChannel0', 'iChannel1', 'iChannel2', 'iChannel3', 'iFrame', 'iMouse', 'iResolution', 'iTime', 'iTimeDelta', 'sampleBitmapScreen',
    'sampleBitmapWorld', 'screenCoord', 'screenToBitmap', 'screenToFrame', 'screenToWorld', 'uCameraBounds', 'uFrameBounds', 'uScreenResolution',
    'worldToScreen'
  ];

  static var glslWords:Null<Map<String, CodeTokenKind>> = null;

  static function getGlslWords():Map<String, CodeTokenKind>
  {
    final existing:Null<Map<String, CodeTokenKind>> = glslWords;
    if (existing != null) return existing;
    final words:Map<String, CodeTokenKind> = [];
    for (word in GLSL_KEYWORDS) words.set(word, KEYWORD);
    for (word in GLSL_TYPES) words.set(word, TYPE);
    for (word in GLSL_FUNCTIONS) words.set(word, FUNCTION);
    for (word in GLSL_BUILTINS) words.set(word, BUILTIN);
    glslWords = words;
    return words;
  }

  public static function glsl(text:String):Array<CodeToken>
  {
    final words:Map<String, CodeTokenKind> = getGlslWords();
    final tokens:Array<CodeToken> = [];
    final length:Int = text.length;
    var i:Int = 0;
    var lineStart:Bool = true;
    while (i < length)
    {
      final code:Int = StringTools.fastCodeAt(text, i);
      if (code == '\n'.code)
      {
        lineStart = true;
        i++;
        continue;
      }
      if (code == ' '.code || code == '\t'.code || code == '\r'.code)
      {
        i++;
        continue;
      }
      final next:Int = i + 1 < length ? StringTools.fastCodeAt(text, i + 1) : 0;
      if (code == '/'.code && next == '/'.code)
      {
        final end:Int = lineEnd(text, i);
        tokens.push({start: i, end: end, kind: COMMENT});
        i = end;
        continue;
      }
      if (code == '/'.code && next == '*'.code)
      {
        final close:Int = text.indexOf('*/', i + 2);
        final end:Int = close < 0 ? length : close + 2;
        tokens.push({start: i, end: end, kind: COMMENT});
        i = end;
        continue;
      }
      if (code == '#'.code && lineStart)
      {
        var end:Int = lineEnd(text, i);
        final comment:Int = text.indexOf('//', i);
        if (comment >= 0 && comment < end) end = comment;
        tokens.push({start: i, end: end, kind: DIRECTIVE});
        i = end;
        continue;
      }
      lineStart = false;
      if (isDigit(code) || (code == '.'.code && isDigit(next)))
      {
        var end:Int = i + 1;
        while (end < length)
        {
          final current:Int = StringTools.fastCodeAt(text, end);
          final previous:Int = StringTools.fastCodeAt(text, end - 1);
          final exponentSign:Bool = (current == '-'.code || current == '+'.code) && (previous == 'e'.code || previous == 'E'.code);
          if (!isWord(current) && current != '.'.code && !exponentSign) break;
          end++;
        }
        tokens.push({start: i, end: end, kind: NUMBER});
        i = end;
        continue;
      }
      if (isWord(code))
      {
        var end:Int = i + 1;
        while (end < length && isWord(StringTools.fastCodeAt(text, end))) end++;
        final word:String = text.substring(i, end);
        final known:Null<CodeTokenKind> = words.get(word);
        if (known != null) tokens.push({start: i, end: end, kind: known});
        else if (word.startsWith('gl_') || word.startsWith('openfl_') || word.startsWith('flixel_')) tokens.push({start: i, end: end, kind: BUILTIN});
        else if (end < length && StringTools.fastCodeAt(text, end) == '('.code) tokens.push({start: i, end: end, kind: FUNCTION});
        i = end;
        continue;
      }
      i++;
    }
    return tokens;
  }

  public static inline function lineEnd(text:String, from:Int):Int
  {
    final end:Int = text.indexOf('\n', from);
    return end < 0 ? text.length : end;
  }

  public static inline function isDigit(code:Int):Bool
  {
    return code >= '0'.code && code <= '9'.code;
  }

  public static inline function isWord(code:Int):Bool
  {
    return isDigit(code) || (code >= 'a'.code && code <= 'z'.code) || (code >= 'A'.code && code <= 'Z'.code) || code == '_'.code;
  }
}
