package funkin.modding.security;

import funkin.util.macro.ClassMacro;
import polymod.Polymod;
import polymod.hscript._internal.PolymodScriptClass;
import polymod.hscript._internal.PolymodStaticAbstractReference;

using StringTools;

/**
 * What scripts that use game classes and objects directly may touch. It follows the same blacklist as HScript.
 */
class ScriptAccess
{
  public static final BLOCKED_PREFIXES:Array<String> = ['Sys', 'sys.', 'cpp.', 'lime.system.', 'haxe.Http', 'openfl.net.', 'lime.net.', 'polymod.'];

  static final BLOCKED_FIELDS:Array<String> = ['__class__', '__super__', '__meta__'];

  static final SHORT_NAMES:Array<String> = [
    'flixel.util.FlxColor', 'flixel.util.FlxAxes', 'flixel.text.FlxText.FlxTextBorderStyle', 'flixel.text.FlxText.FlxTextAlign', 'flixel.math.FlxPoint',
    'flixel.math.FlxRect', 'flixel.sound.FlxSound', 'flixel.addons.display.FlxRuntimeShader', 'flixel.addons.display.FlxBackdrop',
    'flixel.graphics.frames.FlxAtlasFrames', 'openfl.display.BlendMode', 'openfl.filters.ShaderFilter', 'openfl.filters.BlurFilter', 'haxe.ds.StringMap',
    'haxe.ds.IntMap', 'animate.FlxAnimate'
  ];

  static var names:Null<Map<String, String>> = null;

  static final decisions:Map<String, Map<String, Bool>> = [];

  public static function clear():Void
  {
    names = null;
    decisions.clear();
  }

  static function allNames():Map<String, String>
  {
    if (names != null) return names;
    final result:Map<String, String> = [];
    for (cls in ClassMacro.listClassesInPackage('flixel'))
    {
      if (cls == null) continue;
      final path:String = Type.getClassName(cls);
      final name:String = simpleName(path);
      if (!name.startsWith('_') && !result.exists(name)) result.set(name, path);
    }
    for (path in SHORT_NAMES) result.set(simpleName(path), path);
    for (alias => cls in PolymodScriptClass.defaultImports) result.set(simpleName(alias), Type.getClassName(cls));
    names = result;
    return result;
  }

  public static inline function simpleName(path:String):String
  {
    return path.substr(path.lastIndexOf('.') + 1);
  }

  public static function fullName(name:String):String
  {
    final known:Null<String> = name.indexOf('.') >= 0 ? null : allNames().get(name);
    return Polymod.resolveModulePath(known ?? name);
  }

  public static function isBlocked(name:String):Bool
  {
    for (prefix in BLOCKED_PREFIXES)
      if (name == prefix || (prefix.endsWith('.') && name.startsWith(prefix))) return true;
    if (name.startsWith('haxe.Http')) return true;
    return PolymodScriptClass.importOverrides.exists(name) && PolymodScriptClass.importOverrides.get(name) == null;
  }

  /**
   * A class, an abstract or an enum of the game by its short or full name. Null if there is none, or if scripts may not use it.
   */
  public static function findType(name:String):Dynamic
  {
    if (name == null || name.length == 0) return null;
    final path:String = fullName(name);
    if (isBlocked(path)) return null;
    final replacement:Null<Class<Dynamic>> = PolymodScriptClass.importOverrides.get(path);
    if (replacement != null) return replacement;
    final reference:Null<PolymodStaticAbstractReference> = PolymodScriptClass.abstractClassImpls.get(path);
    if (reference != null) return reference;
    return Type.resolveClass(path) ?? (Type.resolveEnum(path) : Dynamic);
  }

  public static function allows(target:Dynamic, field:String):Bool
  {
    if (target == null || field == null) return true;
    final isClass:Bool = Std.isOfType(target, Class);
    final cls:Null<Class<Dynamic>> = isClass ? target : Type.getClass(target);
    if (cls == null) return !BLOCKED_FIELDS.contains(field);
    final name:String = Type.getClassName(cls);
    final key:String = isClass ? '$name:' : name;
    var known:Null<Map<String, Bool>> = decisions.get(key);
    if (known == null)
    {
      known = [];
      decisions.set(key, known);
    }
    final before:Null<Bool> = known.get(field);
    if (before != null) return before;
    final allowed:Bool = decide(cls, name, field, isClass);
    known.set(field, allowed);
    return allowed;
  }

  static function decide(cls:Class<Dynamic>, name:String, field:String, isClass:Bool):Bool
  {
    if (BLOCKED_FIELDS.contains(field) || PolymodScriptClass.blacklistedDynamicFieldNames.exists(field)) return false;
    if (!isClass) return !PolymodScriptClass.blacklistedInstanceFieldsOf(name).contains(field);
    if (isBlocked(name)) return false;
    final fields:Null<Array<String>> = PolymodScriptClass.blacklistedStaticFields.get(cls);
    return fields == null || !fields.contains(field);
  }
}
