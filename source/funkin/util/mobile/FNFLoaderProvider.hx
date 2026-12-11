package funkin.util.mobile;

import flixel.util.FlxSignal;

/**
 * A class for handling the flow of loading FNFC song packs and FNFMOD Links on mobile.
 */
@:unreflective
class FNFLoaderProvider
{
  public static var onFNFCOpen:FlxTypedSignal<String->Void>;
  public static var onFNFMODOpen:FlxTypedSignal<String->Void>;

  public static function init():Void
  {
    onFNFCOpen = new FlxTypedSignal<String->Void>();
    onFNFMODOpen = new FlxTypedSignal<String->Void>();

    #if ios
    FlxG.stage.window.onDropFile.add(function(file:lime.utils.DroppedFile, state:String, x:Float, y:Float):Void
    {
      final path:Null<String> = file.path;

      if (path != null && Constants.isOneClickLink(path))
      {
        if (path == launchFNFMOD && !launchFNFMODEchoed)
        {
          launchFNFMODEchoed = true;
          return;
        }

        onFNFMODOpen.dispatch(path);
        return;
      }

      final fileURL:Null<String> = lime.system.System.getHint('IOS_UIApplicationLaunchOptionsURLKey');

      if (fileURL != null && fileURL.length > 0 && !Constants.isOneClickLink(fileURL))
      {
        getFNFCFromURL(fileURL);
      }
    });
    #elseif android
    funkin.external.android.CallbackUtil.onFNFCOpen.add(onFNFCOpen.dispatch);
    funkin.external.android.CallbackUtil.onFNFMODOpen.add(onFNFMODOpen.dispatch);
    #end
  }

  public static function queryFNFC():Null<String>
  {
    #if ios
    final fileURL:Null<String> = lime.system.System.getHint('IOS_UIApplicationLaunchOptionsURLKey');

    if (fileURL != null && fileURL.length > 0 && !Constants.isOneClickLink(fileURL))
    {
      getFNFCFromURL(fileURL);
    }
    #elseif android
    final staticField = funkin.external.android.JNIUtil.createStaticField('funkin/extensions/FNFLoaderExtension', 'lastFNFC', 'Ljava/lang/String;');
    final launched:Null<String> = staticField != null ? staticField.get() : null;

    if (launched != null) return launched;

    return funkin.util.mobile.IncomingFilesHandler.takeLaunchChart();
    #end

    return null;
  }

  public static function queryFNFMOD():Null<String>
  {
    #if ios
    final fileURL:Null<String> = lime.system.System.getHint('IOS_UIApplicationLaunchOptionsURLKey');

    if (fileURL != null && fileURL.length > 0 && Constants.isOneClickLink(fileURL))
    {
      launchFNFMOD = fileURL;
      return fileURL;
    }
    #elseif android
    final staticField = funkin.external.android.JNIUtil.createStaticField('funkin/extensions/FNFLoaderExtension', 'lastFNFMOD', 'Ljava/lang/String;');

    if (staticField != null)
    {
      return staticField.get();
    }
    #end

    return null;
  }

  #if ios
  @:noCompletion
  private static var launchFNFMOD:Null<String> = null;
  @:noCompletion
  private static var launchFNFMODEchoed:Bool = false;
  @:noCompletion
  private static var _lastFNFC:Null<String> = null;

  @:noCompletion
  private static function getFNFCFromURL(url:String):Void
  {
    funkin.external.apple.AppleFiles.copyIntoCache(url, 'fnfc', result -> if (result.success) onFNFCOpen.dispatch(result.path));
  }
  #end
}
