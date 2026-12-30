package funkin.modding.security;

import funkin.modding.files.ModFileSystem;
import funkin.modding.PolymodHandler;
#if sys
import haxe.io.Bytes;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;
#end

using StringTools;

enum abstract ModTrust(String) from String to String
{
  var TRUSTED = 'trusted';
  var CAUTION = 'caution';
  var BLOCKED = 'blocked';
}

typedef ModSecurityIssue =
{
  var level:ModTrust;
  var file:String;
  var reason:String;
}

typedef ModSecurityReport =
{
  var modId:String;
  var trust:ModTrust;
  var userTrusted:Bool;
  var issues:Array<ModSecurityIssue>;
  var scannedFiles:Int;
  var signature:String;
}

typedef SecurityRule =
{
  var pattern:EReg;
  var level:ModTrust;
  var reason:String;
}

class ModSecurity
{
  public static var enabled:Bool = true;
  public static var blockDangerousMods:Bool = true;
  public static var maxScriptSize:Int = 4 * 1024 * 1024;
  public static final TRUST_FILE:String = 'trusted-mods.txt';

  static final BINARY_EXTENSIONS:Array<String> = [
    'exe', 'dll', 'so', 'dylib', 'ndll', 'bat', 'cmd', 'com', 'scr', 'msi', 'sh', 'bash', 'ps1', 'psm1', 'vbs', 'vbe', 'wsf', 'jar', 'apk', 'xapk',
    'appimage', 'deb', 'rpm', 'pkg', 'dmg', 'app', 'command', 'reg', 'lnk', 'py', 'pyc', 'jse'
  ];

  static final HSCRIPT_EXTENSIONS:Array<String> = ['hxc', 'hx', 'hxs', 'hscript'];
  static final LUA_EXTENSIONS:Array<String> = ['lua', 'luau'];
  static final LUAJ_EXTENSIONS:Array<String> = ['luaj', 'luajx', 'luajxx', 'luajg', 'luajgx'];

  static final HSCRIPT_RULES:Array<SecurityRule> = [
    rule(~/\bSys\s*\.\s*(command|exit|setCwd|putEnv)\b/, BLOCKED, 'runs system commands or changes the process'),
    rule(~/\bsys\s*\.\s*io\s*\.\s*Process\b|\bnew\s+Process\s*\(/, BLOCKED, 'starts other programs'),
    rule(~/\bcpp\s*\.\s*(Lib|NativeSys|NativeFile|Pointer|RawPointer)\b/, BLOCKED, 'uses native C++ access'),
    rule(~/\buntyped\b|__cpp__|__global__/, BLOCKED, 'uses untyped native code'),
    rule(~/resolveClass\s*\(\s*["'](Sys|sys\.|cpp\.|lime\.system\.(CFFI|JNI|System)|haxe\.Unserializer|polymod\.)/, BLOCKED,
      'loads a blocked class by name'),
    rule(~/\bhaxe\s*\.\s*Unserializer\b/, BLOCKED, 'uses the unserializer to reach blocked classes'),
    rule(~/\bFileSystem\s*\.\s*(deleteFile|deleteDirectory|rename)\b/, BLOCKED, 'deletes or moves files'),
    rule(~/\blime\s*\.\s*system\s*\.\s*(CFFI|JNI)\b/, BLOCKED, 'calls native libraries'),
    rule(~/\bFile\s*\.\s*(saveContent|saveBytes|write|append|update)\b/, CAUTION, 'writes files'),
    rule(~/\b(sys\.)?Http\b|\bURLLoader\b|\bURLRequest\b|\bSocket\b/, CAUTION, 'connects to the internet'),
    rule(~/\bopenURL\b|\bFlxG\s*\.\s*openURL\b/, CAUTION, 'opens web pages'),
    rule(~/\bReflect\s*\.\s*callMethod\b|\bType\s*\.\s*createInstance\b/, CAUTION, 'calls code by name'),
    rule(~/\bParser\s*\(\s*\)\s*\.\s*parseString\b|\bnew\s+Interp\b/, CAUTION, 'runs code built at runtime'),
    rule(~/\bBase64\s*\.\s*decode\b/, CAUTION, 'decodes hidden data')
  ];

  static final LUA_RULES:Array<SecurityRule> = [
    rule(~/\bos\s*\.\s*execute\b|\bio\s*\.\s*popen\b/, BLOCKED, 'runs system commands'),
    rule(~/\bos\s*\.\s*(remove|rename|exit|tmpname)\b/, BLOCKED, 'deletes files or closes the game'),
    rule(~/\bpackage\s*\.\s*(loadlib|cpath)\b/, BLOCKED, 'loads native libraries'),
    rule(~/\bdebug\s*\.\s*(sethook|setupvalue|setlocal|setmetatable|getregistry)\b/, BLOCKED, 'changes the Lua sandbox'),
    rule(~/\b(loadstring|load)\s*\(\s*string\s*\.\s*char\b/, BLOCKED, 'runs hidden code'),
    rule(~/\bio\s*\.\s*(open|output|lines)\b/, CAUTION, 'reads or writes files'),
    rule(~/\b(dofile|loadfile)\s*\(/, CAUTION, 'runs other files'),
    rule(~/\bos\s*\.\s*getenv\b/, CAUTION, 'reads system settings'),
    rule(~/\b(loadstring|load)\s*\(/, CAUTION, 'runs code built at runtime'),
    rule(~/\brequire\s*\(/, CAUTION, 'loads other modules')
  ];

  static var reports:Map<String, ModSecurityReport> = [];
  static var trustedIds:Null<Array<String>> = null;
  static var announced:Map<String, Bool> = [];

  static function rule(pattern:EReg, level:ModTrust, reason:String):SecurityRule
  {
    return {pattern: pattern, level: level, reason: reason};
  }

  public static function getReport(modId:String):Null<ModSecurityReport>
  {
    return reports.get(modId);
  }

  public static function getTrust(modId:String):ModTrust
  {
    final report:Null<ModSecurityReport> = reports.get(modId);
    return report == null ? TRUSTED : report.trust;
  }

  public static function isAllowed(modId:String):Bool
  {
    if (!enabled || !blockDangerousMods) return true;
    final report:Null<ModSecurityReport> = reports.get(modId);
    return report == null || report.trust != BLOCKED || report.userTrusted;
  }

  public static function describe(modId:String):String
  {
    final report:Null<ModSecurityReport> = reports.get(modId);
    if (report == null) return 'Not scanned';
    if (report.issues.length == 0) return 'Trusted: no risky code was found';
    final reasons:Array<String> = [];
    for (issue in report.issues)
    {
      final text:String = '${issue.reason} (${issue.file})';
      if (!reasons.contains(text)) reasons.push(text);
      if (reasons.length >= 3) break;
    }
    final label:String = switch (report.trust)
    {
      case BLOCKED: report.userTrusted ? 'Allowed by you, but risky' : 'Blocked';
      case CAUTION: 'Caution';
      default: 'Trusted';
    }
    return '$label: ' + reasons.join(', ');
  }

  public static function isUserTrusted(modId:String):Bool
  {
    return loadTrusted().contains(modId);
  }

  public static function setUserTrusted(modId:String, value:Bool):Void
  {
    final list:Array<String> = loadTrusted();
    if (value && !list.contains(modId)) list.push(modId);
    if (!value) list.remove(modId);
    #if sys
    try
    {
      File.saveContent(Path.join([PolymodHandler.MOD_FOLDER, TRUST_FILE]), list.join('\n'));
    }
    catch (e:Dynamic) {}
    #end
    final report:Null<ModSecurityReport> = reports.get(modId);
    if (report != null) report.userTrusted = value;
  }

  static function loadTrusted():Array<String>
  {
    if (trustedIds != null) return trustedIds;
    final list:Array<String> = [];
    #if sys
    try
    {
      final path:String = Path.join([PolymodHandler.MOD_FOLDER, TRUST_FILE]);
      if (FileSystem.exists(path))
      {
        for (line in File.getContent(path).split('\n'))
        {
          final id:String = line.trim();
          if (id.length > 0 && !list.contains(id)) list.push(id);
        }
      }
    }
    catch (e:Dynamic) {}
    #end
    trustedIds = list;
    return list;
  }

  public static function scanAll(mods:Array<polymod.Polymod.ModMetadata>):Void
  {
    if (!enabled) return;
    for (mod in mods)
    {
      if (mod == null || mod.id == null) continue;
      try
      {
        scanMod(mod.id, mod.modPath);
      }
      catch (e:Dynamic) {}
    }
  }

  public static function filterAllowed(modIds:Array<String>):Array<String>
  {
    final allowed:Array<String> = [];
    final blocked:Array<String> = [];
    for (modId in modIds)
    {
      if (isAllowed(modId)) allowed.push(modId);
      else
        blocked.push(modId);
    }

    final fresh:Array<String> = [for (modId in blocked) if (!announced.exists(modId)) modId];
    if (fresh.length > 0)
    {
      for (modId in fresh)
        announced.set(modId, true);
      funkin.util.logging.AntiCrash.notify('Mod Security blocked ${fresh.join(', ')}.\nIt has code that could harm your device. Allow it in the mod menu if you trust it.');
    }
    return allowed;
  }

  public static function scanMod(modId:String, path:Null<String>):ModSecurityReport
  {
    final report:ModSecurityReport = {
      modId: modId,
      trust: TRUSTED,
      userTrusted: isUserTrusted(modId),
      issues: [],
      scannedFiles: 0,
      signature: ''
    };

    #if sys
    final mount:Null<funkin.modding.archive.ArchiveMount> = path == null ? null : ModFileSystem.mountOf(path);
    if (mount != null)
    {
      final previous:Null<ModSecurityReport> = reports.get(modId);
      if (previous != null && previous.signature == mount.signature)
      {
        previous.userTrusted = report.userTrusted;
        return previous;
      }
      report.signature = mount.signature;
      final files:Array<String> = mount.listFiles();
      if (!files.contains('mod.json') && !files.contains('_polymod_meta.json')) addIssue(report, CAUTION, 'mod.json', 'has no metadata file');
      for (file in files)
      {
        report.scannedFiles++;
        checkFile(report, file, () -> mount.getBytes(file));
      }
      reports.set(modId, report);
      return report;
    }

    if (path == null || !FileSystem.exists(path))
    {
      reports.set(modId, report);
      return report;
    }

    if (FileSystem.isDirectory(path))
    {
      loadStoredReports();
      final files:Array<String> = funkin.modding.files.ModTreeCache.listFiles(path) ?? [];
      if (files.length == 0) listFiles(path, '', files);
      final signature:String = folderSignature(path, files);
      final previous:Null<ModSecurityReport> = reports.get(modId);
      if (previous != null && previous.signature == signature)
      {
        previous.userTrusted = report.userTrusted;
        return previous;
      }
      report.signature = signature;
      if (!files.contains('mod.json') && !files.contains('_polymod_meta.json')) addIssue(report, CAUTION, 'mod.json', 'has no metadata file');
      for (file in files)
      {
        report.scannedFiles++;
        checkFile(report, file, () -> readBytes(Path.join([path, file])), () -> readHeader(Path.join([path, file])));
      }
      storeReport(report);
    }
    else if (path.toLowerCase().endsWith('.zip'))
    {
      final stat = FileSystem.stat(path);
      final signature:String = '${stat.size}:${stat.mtime.getTime()}';
      final previous:Null<ModSecurityReport> = reports.get(modId);
      if (previous != null && previous.signature == signature)
      {
        previous.userTrusted = report.userTrusted;
        return previous;
      }
      report.signature = signature;
      final input = File.read(path, true);
      try
      {
        for (entry in haxe.zip.Reader.readZip(input))
        {
          if (entry.fileName.endsWith('/')) continue;
          report.scannedFiles++;
          checkFile(report, entry.fileName, () -> {
            final data:Null<Bytes> = haxe.zip.Reader.unzip(entry);
            return data;
          });
        }
      }
      catch (e:Dynamic)
      {
        addIssue(report, CAUTION, Path.withoutDirectory(path), 'could not be fully read');
      }
      input.close();
    }
    #end

    reports.set(modId, report);
    return report;
  }

  #if sys
  static function listFiles(root:String, relative:String, output:Array<String>):Void
  {
    final folder:String = relative.length > 0 ? Path.join([root, relative]) : root;
    for (name in FileSystem.readDirectory(folder))
    {
      final child:String = relative.length > 0 ? '$relative/$name' : name;
      if (FileSystem.isDirectory(Path.join([root, child]))) listFiles(root, child, output);
      else
        output.push(child);
    }
  }

  static function folderSignature(root:String, files:Array<String>):String
  {
    var total:Float = 0;
    var newest:Float = 0;
    final tree:String = funkin.modding.files.ModTreeCache.stamp(root) ?? '';
    for (file in files)
    {
      if (!isChecked(file)) continue;
      try
      {
        final stat = FileSystem.stat(Path.join([root, file]));
        total += stat.size;
        if (stat.mtime.getTime() > newest) newest = stat.mtime.getTime();
      }
      catch (e:Dynamic) {}
    }
    return 'v$REPORT_VERSION:${files.length}:$tree:$total:$newest';
  }

  static function readHeader(path:String):Null<Bytes>
  {
    try
    {
      final input = File.read(path, true);
      final header:Bytes = Bytes.alloc(65);
      var read:Int = 0;
      try
      {
        while (read < 65)
        {
          final count:Int = input.readBytes(header, read, 65 - read);
          if (count <= 0) break;
          read += count;
        }
      }
      catch (_:haxe.io.Eof) {}
      input.close();
      return read == 65 ? header : header.sub(0, read);
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  static var storedLoaded:Bool = false;

  static function loadStoredReports():Void
  {
    if (storedLoaded) return;
    storedLoaded = true;
    final stored:Dynamic = funkin.modding.files.ModTreeCache.getExtra('security');
    if (stored == null || !Std.isOfType(stored, Array)) return;
    for (item in (stored : Array<Dynamic>))
    {
      if (item == null || item.modId == null || reports.exists(item.modId)) continue;
      reports.set(item.modId, {
        modId: item.modId,
        trust: item.trust,
        userTrusted: false,
        issues: Std.isOfType(item.issues, Array) ? cast item.issues : [],
        scannedFiles: item.scannedFiles ?? 0,
        signature: item.signature ?? ''
      });
    }
  }

  static function storeReport(report:ModSecurityReport):Void
  {
    reports.set(report.modId, report);
    final list:Array<Dynamic> = [];
    for (entry in reports)
    {
      if (entry.signature == null || entry.signature.length == 0 || !entry.signature.startsWith('v')) continue;
      list.push({
        modId: entry.modId,
        trust: entry.trust,
        issues: entry.issues,
        scannedFiles: entry.scannedFiles,
        signature: entry.signature
      });
    }
    funkin.modding.files.ModTreeCache.setExtra('security', list);
  }

  static function readBytes(path:String):Null<Bytes>
  {
    try
    {
      return File.getBytes(path);
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }
  #end

  static final REPORT_VERSION:Int = 1;

  static final SKIPPED_EXTENSIONS:Array<String> = ['png', 'ogg', 'json', 'xml', 'txt', 'mp4', 'webm', 'ttf', 'otf', 'frag', 'vert', 'md'];

  static function isChecked(file:String):Bool
  {
    final extension:String = haxe.io.Path.extension(file).toLowerCase();
    return !SKIPPED_EXTENSIONS.contains(extension) || BINARY_EXTENSIONS.contains(extension);
  }

  static function checkFile(report:ModSecurityReport, file:String, read:Void->Null<haxe.io.Bytes>, ?readHeader:Void->Null<haxe.io.Bytes>):Void
  {
    final extension:String = haxe.io.Path.extension(file).toLowerCase();

    if (BINARY_EXTENSIONS.contains(extension))
    {
      addIssue(report, BLOCKED, file, 'contains a program or native library');
      return;
    }

    final isHScript:Bool = HSCRIPT_EXTENSIONS.contains(extension);
    final isLuaJ:Bool = LUAJ_EXTENSIONS.contains(extension);
    final isLua:Bool = isLuaJ || LUA_EXTENSIONS.contains(extension);
    final needsMagic:Bool = !isHScript && !isLua && !SKIPPED_EXTENSIONS.contains(extension);
    if (!isHScript && !isLua && !needsMagic) return;

    final data:Null<haxe.io.Bytes> = needsMagic && readHeader != null ? readHeader() : read();
    if (data == null) return;

    if (needsMagic)
    {
      if (isExecutable(data)) addIssue(report, BLOCKED, file, 'hides a program inside another file type');
      return;
    }

    if (data.length > maxScriptSize)
    {
      addIssue(report, CAUTION, file, 'is a very large script');
      return;
    }

    var source:String = stripComments(data.toString(), isLua);
    if (isLuaJ) source = ~/\/\*[\s\S]*?\*\//g.replace(source, ' ');
    for (item in (isLuaJ ? LUA_RULES.concat(HSCRIPT_RULES) : (isLua ? LUA_RULES : HSCRIPT_RULES)))
    {
      if (item.pattern.match(source)) addIssue(report, item.level, file, item.reason);
    }

    if (looksObfuscated(source)) addIssue(report, CAUTION, file, 'has hidden or scrambled code');
  }

  static function isExecutable(data:haxe.io.Bytes):Bool
  {
    if (data.length < 4) return false;
    final a:Int = data.get(0);
    final b:Int = data.get(1);
    final c:Int = data.get(2);
    final d:Int = data.get(3);
    if (a == 0x4D && b == 0x5A && data.length > 64) return true;
    if (a == 0x7F && b == 0x45 && c == 0x4C && d == 0x46) return true;
    if ((a == 0xCF || a == 0xCE) && b == 0xFA && c == 0xED && d == 0xFE) return true;
    if (a == 0xCA && b == 0xFE && c == 0xBA && d == 0xBE) return true;
    return false;
  }

  static function stripComments(source:String, lua:Bool):String
  {
    if (lua)
    {
      source = ~/--\[(=*)\[[\s\S]*?\]\1\]/g.replace(source, ' ');
      return ~/--[^\n]*/g.replace(source, ' ');
    }
    source = ~/\/\*[\s\S]*?\*\//g.replace(source, ' ');
    return ~/\/\/[^\n]*/g.replace(source, ' ');
  }

  static function looksObfuscated(source:String):Bool
  {
    var escapes:Int = 0;
    final escapeReg:EReg = ~/\\x[0-9a-fA-F]{2}|\\[0-9]{2,3}/g;
    var text:String = source;
    while (escapeReg.match(text))
    {
      escapes++;
      if (escapes > 300) return true;
      text = escapeReg.matchedRight();
    }
    for (line in source.split('\n'))
    {
      if (line.length > 4000 && line.indexOf(' ') == -1) return true;
    }
    return false;
  }

  static function addIssue(report:ModSecurityReport, level:ModTrust, file:String, reason:String):Void
  {
    for (issue in report.issues)
      if (issue.file == file && issue.reason == reason) return;
    report.issues.push({level: level, file: file, reason: reason});
    if (level == BLOCKED) report.trust = BLOCKED;
    else if (level == CAUTION && report.trust == TRUSTED) report.trust = CAUTION;
  }
}
