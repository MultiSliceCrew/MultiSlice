package funkin.util.macro;

import haxe.io.Path;

@:nullSafety
class HaxelibVersions
{
  public static macro function getLibraryVersions():haxe.macro.Expr.ExprOf<Array<String>>
  {
    if (!haxe.macro.Context.defined('display'))
    {
      return macro $v{formatPackageData()};
    }

    // `#if display` is used for code completion. In this case returning an
    // empty array is good enough; We don't want to call functions on every hint.
    var commitHash:Array<String> = [];
    return macro $v{commitHash};
  }

  #if (macro)
  @SuppressWarnings('checkstyle:Dynamic')
  static function formatPackageData():Array<String>
  {
    var result:Array<String> = [];

    var packageFile:String = ".hxpkg";

    #if ios
    if (!sys.FileSystem.exists(packageFile)) packageFile = "../../../../../" + packageFile;
    #end

    var parsed:Array<Dynamic> = cast haxe.Json.parse(sys.io.File.getContent(packageFile));
    var packages:Array<Dynamic> = [];
    if (parsed.length > 0 && Reflect.hasField(parsed[0], 'profile'))
    {
      for (profile in parsed)
        if (profile.profile == 'default') packages = packages.concat(cast profile.pkgs);
    }
    else
      packages = parsed;

    var dependencies:Array<Dynamic> = [
      for (pkg in packages)
        pkg.link != null ? {name: pkg.name, type: 'git', url: pkg.link, ref: pkg.branch, dir: pkg.dir} : {name: pkg.name, type: 'haxelib', version: pkg.version}
    ];
    for (library in dependencies)
    {
      switch (library.type)
      {
        case 'haxelib':
          result.push('${library.name} haxelib(${library.version ?? 'None'})');
        case 'git':
          result.push('${library.name} git(${library.url}/${library.dir ?? ''}:${library.ref ?? 'None'}');
        case 'mercurial':
          result.push('${library.name} mercurial(${library.url}/${library.dir ?? ''}:${library.ref ?? 'None'})');
        case 'dev':
          result.push('${library.name} dev(${library.path})');
        case ty:
          throw 'Unhandled package type ${ty}';
      }
    }

    return result;
  }

  static function readLibraryCurrentVersion(libraryName:String):String
  {
    var path = Path.join([
      Path.addTrailingSlash(Sys.getCwd()),
      '.haxelib',
      libraryName,
      '.current'
    ]);
    // This is compile time so we should always have Sys available.
    var result = sys.io.File.getContent(path);

    return result;
  }
  #end
}
