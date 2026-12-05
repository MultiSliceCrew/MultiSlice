package funkin.util.mobile;

#if android
import androidmanager.content.Context;
import androidmanager.content.IncomingFiles;
import haxe.io.Path;

@:unreflective
class IncomingFilesHandler
{
  static final MOD_EXTENSIONS:Array<String> = ['zip'];
  static final CHART_EXTENSIONS:Array<String> = ['fnfc'];

  static var started:Bool = false;
  static var launchChart:Null<String> = null;
  static var mods:Array<IncomingFile> = [];

  public static function init():Void
  {
    if (started) return;
    started = true;

    IncomingFiles.actions = ['android.intent.action.VIEW', 'android.intent.action.SEND', 'android.intent.action.SEND_MULTIPLE'];
    IncomingFiles.onFiles.add(_ -> receive());
    IncomingFiles.start();
  }

  public static function takeLaunchChart():Null<String>
  {
    final chart = launchChart;
    launchChart = null;
    return chart;
  }

  public static function pendingMods():Int
  {
    return mods.length;
  }

  public static function installNext(installer:funkin.ui.modmenu.ModMenuInstaller):Bool
  {
    if (mods.length == 0 || installer.importing || installer.popup.isBlocking()) return false;
    installer.importZip(mods.shift().uri);
    return true;
  }

  static function receive():Void
  {
    for (file in IncomingFiles.consume(CHART_EXTENSIONS))
    {
      if (file.action == 'android.intent.action.VIEW') continue;
      final path = copyChart(file);
      if (path == null) continue;
      if (file.fromLaunch) launchChart = path;
      else FNFLoaderProvider.onFNFCOpen.dispatch(path);
    }

    final zips = [for (file in IncomingFiles.consume()) if (IncomingFiles.isZip(file) || IncomingFiles.hasExtension(file, MOD_EXTENSIONS)) file];
    if (zips.length == 0) return;

    for (file in zips)
      mods.push(file);

    if (!(FlxG.state is funkin.ui.modmenu.ModMenuState))
    {
      final names = [for (file in zips) Path.withoutExtension(file.name)].join(', ');
      DeviceSupport.toast('Open Mods to install $names', true);
    }
  }

  static function copyChart(file:IncomingFile):Null<String>
  {
    final cache = Context.cacheDir;
    if (cache == null) return null;
    return IncomingFiles.copyTo(file, Path.join([cache, 'fnfc']), '${Std.string(Date.now().getTime())}-${file.name}');
  }
}
#end
