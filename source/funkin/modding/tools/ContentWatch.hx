package funkin.modding.tools;

import funkin.modding.tools.ContentCheck.ContentIssue;
import polymod.Polymod;
import polymod.mods.ModProblems;

@:nullSafety(Off)
class ContentWatch
{
  static inline final BUDGET:Float = 3;

  static inline final MOST:Int = 40;

  static var queue:Array<{id:String, check:Void->ContentCheck}> = [];

  static var current:Null<{id:String, check:ContentCheck}> = null;

  static var hooked:Bool = false;

  public static var enabled(get, never):Bool;

  static function get_enabled():Bool
  {
    return funkin.Preferences.devMode;
  }

  public static function start():Void
  {
    stop();
    #if sys
    if (!enabled) return;
    final fileSystem = Polymod.getFileSystem();
    if (fileSystem == null) return;
    for (mod in Polymod.getLoadedMods())
    {
      if (mod == null || mod.modPath == null || isConverted(mod.id, mod.modPath)) continue;
      final path:String = mod.modPath;
      ModProblems.clear(mod.id, CONTENT);
      queue.push({
        id: mod.id,
        check: () -> new ContentCheck(fileSystem.readDirectoryRecursive(path), file -> fileSystem.getFileBytes('$path/$file'), hasAsset)
      });
    }
    if (queue.length == 0 || hooked) return;
    hooked = true;
    FlxG.signals.postUpdate.add(update);
    #end
  }

  public static function stop():Void
  {
    queue = [];
    current = null;
  }

  static function hasAsset(path:String):Bool
  {
    return openfl.utils.Assets.exists('assets/$path');
  }

  #if sys
  static function isConverted(id:String, path:String):Bool
  {
    if (funkin.modding.psych.PsychModConverter.mods.exists(id)) return true;
    for (marker in [funkin.modding.psych.PsychModConverter.MARKER_FILE, funkin.modding.codename.CodenameModConverter.MARKER_FILE])
      if (Polymod.getFileSystem().exists('$path/$marker')) return true;
    return false;
  }
  #end

  static function update():Void
  {
    if (current == null)
    {
      final next = queue.shift();
      if (next == null) return;
      current = {id: next.id, check: next.check()};
      return;
    }
    if (!current.check.step(BUDGET)) return;
    report(current.id, current.check.issues);
    current = null;
  }

  static function report(id:String, issues:Array<ContentIssue>):Void
  {
    for (issue in issues.slice(0, MOST))
      ModProblems.report(id, CONTENT, issue.file == '' ? issue.message : '${issue.file}: ${issue.message}', issue.serious);
    if (issues.length > MOST) ModProblems.report(id, CONTENT, 'And ${issues.length - MOST} more problems.', false);
  }
}
