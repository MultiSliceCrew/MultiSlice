package funkin.ui.gamebanana;

#if (FEATURE_ONE_CLICK_INSTALL && sys)
import funkin.modding.install.ModInstallQueue;
import funkin.ui.gamebanana.GameBananaAPI;

using StringTools;

class GameBananaInstall
{
  static final GOOD:Array<{words:Array<String>, points:Int}> = [
    {words: ['multislice', 'multi-slice'], points: 9},
    {words: ['v-slice', 'vslice', 'v slice', 'base game', 'basegame', 'polymod'], points: 7},
    {words: ['psych'], points: 4},
    {words: ['codename'], points: 2}
  ];

  static final BAD:Array<{words:Array<String>, points:Int}> = [
    {words: ['source', 'src', 'chromatic', 'fla', 'flp', 'instrumental', 'soundtrack', 'ost'], points: -8},
    {words: ['android', 'apk', 'macos', 'linux', 'executable', 'standalone', 'exe'], points: -6},
    {words: ['old', 'outdated', 'legacy'], points: -5}
  ];

  public static function bestFile(files:Array<GameBananaFile>):Null<GameBananaFile>
  {
    var best:Null<GameBananaFile> = null;
    var bestScore:Float = 0;
    for (file in files)
    {
      if (!file.installable) continue;
      final score:Float = scoreOf(file);
      if (best != null && (score < bestScore || score == bestScore && file.dateAdded <= best.dateAdded)) continue;
      best = file;
      bestScore = score;
    }
    return best;
  }

  static function scoreOf(file:GameBananaFile):Float
  {
    final text:String = ' ' + ~/[^a-z0-9\-]+/g.replace('${file.name} ${file.description}'.toLowerCase(), ' ') + ' ';
    var result:Float = file.archived ? -20 : 0;
    for (group in GOOD)
      for (word in group.words)
        if (text.indexOf(word) >= 0)
        {
          result += group.points;
          break;
        }
    for (group in BAD)
      for (word in group.words)
        if (text.indexOf(' $word ') >= 0)
        {
          result += group.points;
          break;
        }
    return result;
  }

  public static function queue(details:GameBananaDetails, file:GameBananaFile):ModInstallTask
  {
    final mod:GameBananaMod = details.mod;
    final task:ModInstallTask = ModInstallQueue.add({
      downloadUrl: file.downloadUrl,
      modelName: 'Mod',
      itemId: Std.string(mod.id),
      fileId: Std.string(file.id),
      enforceCategory: false
    }, mod.name);
    task.onDone = done -> GameBananaLibrary.markInstalled(mod, file.id, details.latestFile);
    return task;
  }

  public static function byId(id:Int, name:String, onError:String->Void, ?onQueued:ModInstallTask->Void):Void
  {
    final known:Null<ModInstallTask> = ModInstallQueue.forGameBanana(id);
    if (known != null && !known.finished) return;
    GameBananaAPI.details(id, details ->
    {
      final file:Null<GameBananaFile> = bestFile(details.files);
      if (file == null)
      {
        onError('it has no file that can be installed here.');
        return;
      }
      final task:ModInstallTask = queue(details, file);
      if (onQueued != null) onQueued(task);
    }, onError);
  }
}
#end
