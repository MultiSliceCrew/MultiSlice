package funkin.modding.archive;

#if macro
import haxe.io.Path;
import haxe.macro.Context;
import haxe.macro.Expr;

class NativeIncludeMacro
{
  public static function include(relative:String):Array<Field>
  {
    final pos:Position = Context.currentPos();
    final here:String = Path.directory(Context.getPosInfos(pos).file);
    final absolute:String = Path.removeTrailingSlashes(sys.FileSystem.absolutePath(here));
    final file:String = Path.normalize(Path.join([absolute, relative]));
    if (!sys.FileSystem.exists(file)) Context.error('Native build file "$file" was not found.', pos);
    Context.registerModuleDependency(Context.getLocalModule(), file);
    final element:Xml = Xml.createElement('include');
    element.set('name', file);
    Context.getLocalClass().get().meta.add(':buildXml', [macro $v{haxe.xml.Printer.print(element, true)}], pos);
    return Context.getBuildFields();
  }
}
#end
