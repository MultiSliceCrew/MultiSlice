package funkin.util.macro;

#if macro
import haxe.macro.Context;
import haxe.macro.Type;

using StringTools;
using haxe.macro.Tools;
#end

class JsonSchemaMacro
{
  public static macro function of(type:haxe.macro.Expr):haxe.macro.Expr
  {
    final definitions:Dynamic = {};
    final root:Dynamic = schemaOf(Context.getType(type.toString()), definitions);
    final name:String = type.toString().split('.').pop();
    final result:Dynamic = {title: name, definitions: definitions, allOf: [root]};
    Reflect.setField(result, "$schema", 'http://json-schema.org/draft-07/schema#');
    return macro $v{haxe.Json.stringify(result)};
  }

  #if macro
  static function schemaOf(type:Type, definitions:Dynamic, depth:Int = 0):Dynamic
  {
    if (depth > 24) return {};
    return switch (type)
    {
      case TMono(ref) if (ref.get() != null): schemaOf(ref.get(), definitions, depth + 1);
      case TLazy(load): schemaOf(load(), definitions, depth + 1);
      case TDynamic(_): {};
      case TAbstract(_.get() => abs, params): ofAbstract(abs, params, definitions, depth);
      case TType(_.get() => def, params):
        switch (def.type)
        {
          case TAnonymous(_): named(def.name + suffix(params), () -> ofFields(anonymousFields(type.follow()), definitions, depth), def.doc, definitions);
          default: schemaOf(def.type.applyTypeParameters(def.params, params), definitions, depth + 1);
        }
      case TAnonymous(_): ofFields(anonymousFields(type), definitions, depth);
      case TInst(_.get() => cls, params): ofClass(cls, params, definitions, depth);
      default: {};
    }
  }

  static function suffix(params:Array<Type>):String
  {
    return params.length == 0 ? '' : '_' + ~/[^A-Za-z0-9]+/g.replace([for (param in params) param.toString()].join('_'), '_');
  }

  static function named(name:String, build:Void->Dynamic, doc:Null<String>, definitions:Dynamic):Dynamic
  {
    if (!Reflect.hasField(definitions, name))
    {
      Reflect.setField(definitions, name, {});
      final schema:Dynamic = build();
      final about:String = plain(doc);
      if (about != '') schema.description = about;
      Reflect.setField(definitions, name, schema);
    }
    final reference:Dynamic = {};
    Reflect.setField(reference, "$ref", '#/definitions/$name');
    return reference;
  }

  static function ofAbstract(abs:AbstractType, params:Array<Type>, definitions:Dynamic, depth:Int):Dynamic
  {
    switch (abs.name)
    {
      case 'Int': return {type: 'integer'};
      case 'Float': return {type: 'number'};
      case 'Bool': return {type: 'boolean'};
      case 'Null':
        return orNull(schemaOf(params[0], definitions, depth + 1));
      case 'Any' | 'Dynamic': return {};
      case 'Map' | 'IMap': return {type: 'object', additionalProperties: schemaOf(params[params.length - 1], definitions, depth + 1)};
      case 'Either' | 'OneOfTwo': return {anyOf: [for (param in params) schemaOf(param, definitions, depth + 1)]};
      default:
    }
    if (abs.meta.has(':enum') && abs.impl != null)
    {
      final values:Array<Dynamic> = [];
      for (field in abs.impl.get().statics.get())
      {
        if (!field.meta.has(':enum') || field.expr() == null) continue;
        final value:Dynamic = constantOf(field.expr());
        if (value != null) values.push(value);
      }
      if (values.length > 0) return {'enum': values};
    }
    return schemaOf(abs.type.applyTypeParameters(abs.params, params), definitions, depth + 1);
  }

  static function orNull(schema:Dynamic):Dynamic
  {
    if (Reflect.hasField(schema, 'type') && Std.isOfType(schema.type, String)) schema.type = [schema.type, 'null'];
    return schema;
  }

  static function constantOf(expr:TypedExpr):Dynamic
  {
    return switch (expr.expr)
    {
      case TConst(TString(value)): value;
      case TConst(TInt(value)): value;
      case TConst(TFloat(value)): Std.parseFloat(value);
      case TCast(inner, _) | TParenthesis(inner) | TMeta(_, inner): constantOf(inner);
      default: null;
    }
  }

  static function ofClass(cls:ClassType, params:Array<Type>, definitions:Dynamic, depth:Int):Dynamic
  {
    switch (cls.name)
    {
      case 'String': return {type: 'string'};
      case 'Array' | 'List': return {type: 'array', items: schemaOf(params[0], definitions, depth + 1)};
      case 'StringMap' | 'IntMap': return {type: 'object', additionalProperties: schemaOf(params[0], definitions, depth + 1)};
      default:
    }
    if (cls.kind.match(KTypeParameter(_))) return {};
    return named(cls.name + suffix(params), () ->
    {
      final fields:Array<ClassField> = [];
      var current:Null<ClassType> = cls;
      while (current != null)
      {
        for (field in current.fields.get()) fields.push(field);
        current = current.superClass == null ? null : current.superClass.t.get();
      }
      return ofFields(fields, definitions, depth, cls.params, params);
    }, cls.doc, definitions);
  }

  static function anonymousFields(type:Type):Array<ClassField>
  {
    return switch (type)
    {
      case TAnonymous(ref): ref.get().fields;
      default: [];
    }
  }

  static function ofFields(fields:Array<ClassField>, definitions:Dynamic, depth:Int, ?names:Array<TypeParameter>, ?params:Array<Type>):Dynamic
  {
    final properties:Dynamic = {};
    final required:Array<String> = [];
    for (field in fields)
    {
      if (!field.kind.match(FVar(_, _)) || field.meta.has(':jignored') || field.name.startsWith('_') || !field.isPublic) continue;
      switch (field.kind)
      {
        case FVar(AccCall, AccNever) | FVar(AccCall, AccCall): if (!field.meta.has(':isVar')) continue;
        default:
      }
      final alias:Null<String> = textOf(field.meta.extract(':alias'));
      final name:String = alias ?? field.name;
      final type:Type = names == null || params == null ? field.type : field.type.applyTypeParameters(names, params);
      var schema:Dynamic = field.meta.has(':jcustomparse') ? {} : schemaOf(type, definitions, depth + 1);
      if (field.meta.has(':optional')) schema = orNull(schema);
      final about:String = plain(field.doc);
      if (Reflect.hasField(schema, "$ref") && about != '') schema = {allOf: [schema]};
      if (about != '') schema.description = about;
      final fallback:Dynamic = defaultOf(field.meta.extract(':default'));
      if (fallback != null) Reflect.setField(schema, 'default', fallback);
      Reflect.setField(properties, name, schema);
      if (!field.meta.has(':optional') && !field.meta.has(':default') && !isNullable(type)) required.push(name);
    }
    final result:Dynamic = {type: 'object', properties: properties};
    if (required.length > 0)
    {
      required.sort(Reflect.compare);
      result.required = required;
    }
    return result;
  }

  static function isNullable(type:Type):Bool
  {
    return switch (type)
    {
      case TAbstract(_.get() => abs, _): abs.name == 'Null';
      case TType(_.get() => def, _): def.name == 'Null';
      default: false;
    }
  }

  static function textOf(meta:Array<haxe.macro.Expr.MetadataEntry>):Null<String>
  {
    for (entry in meta)
      if (entry.params != null && entry.params.length > 0) switch (entry.params[0].expr)
      {
        case EConst(CString(value)): return value;
        default:
      }
    return null;
  }

  static function defaultOf(meta:Array<haxe.macro.Expr.MetadataEntry>):Dynamic
  {
    for (entry in meta)
      if (entry.params != null && entry.params.length > 0)
      {
        try
        {
          final value:Dynamic = entry.params[0].getValue();
          if (Std.isOfType(value, String) || Std.isOfType(value, Float) || Std.isOfType(value, Bool)) return value;
        }
        catch (_:Dynamic) {}
      }
    return null;
  }

  static function plain(doc:Null<String>):String
  {
    if (doc == null) return '';
    final lines:Array<String> = [];
    for (line in doc.split('\n'))
    {
      final text:String = ~/^\s*\*?\s?/.replace(line, '').trim();
      if (text.startsWith('@')) break;
      lines.push(text);
    }
    return ~/\s+/g.replace(lines.join(' '), ' ').trim();
  }
  #end
}
