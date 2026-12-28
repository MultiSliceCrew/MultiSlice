package funkin.util.protocol;

import funkin.util.file.FileUtil;
import funkin.util.file.FileUtil.FileWriteMode;
import haxe.io.Path;

/**
 * Handles making the operating system aware that this executable owns the `funkin:` URL scheme.
 */
@:nullSafety
class ProtocolRegistrar
{
  /**
   * The name the shell displays for the scheme.
   */
  static inline final SCHEME_DESCRIPTION:String = "MultiSlice Mod Install";

  /**
   * The file name of the desktop entry we write on Linux.
   */
  static inline final LINUX_DESKTOP_FILE:String = 'multislice-mod-handler.desktop';

  /**
   * Whether this platform can register a URL scheme at all.
   */
  public static function isSupported():Bool
  {
    #if (FEATURE_ONE_CLICK_INSTALL && (windows || linux || macos))
    return true;
    #else
    return false;
    #end
  }

  /**
   * Whether the scheme is currently pointed at this executable.
   */
  public static function isRegistered():Bool
  {
    if (!isSupported()) return false;

    #if FEATURE_ONE_CLICK_INSTALL
    try
    {
      #if (windows && cpp)
      for (scheme in Constants.ONE_CLICK_SCHEMES)
      {
        if (!funkin.external.windows.WinAPI.isUrlProtocolRegistered(scheme, getExecutablePath())) return false;
      }
      return true;
      #elseif (macos && cpp)
      for (scheme in Constants.ONE_CLICK_SCHEMES)
      {
        if (!funkin.external.apple.AppleURLScheme.isRegistered(scheme)) return false;
      }
      return true;
      #elseif linux
      final path:Null<String> = getLinuxDesktopEntryPath();
      if (path == null) return false;
      if (!FileUtil.fileExists(path)) return false;
      if (FileUtil.readStringFromPath(path).indexOf(getExecutablePath()) == -1) return false;

      // The desktop entry on its own does nothing, the association is what the shell reads.
      return hasLinuxMimeAssociation();
      #end
    }
    catch (e:Dynamic)
    {
      trace('Failed to check one-click protocol registration: ${e}');
    }
    #end

    return false;
  }

  /**
   * Claims the scheme for this executable.
   *
   * @return Whether the scheme belongs to us once the call returns.
   */
  public static function register():Bool
  {
    if (!isSupported()) return false;

    #if FEATURE_ONE_CLICK_INSTALL
    try
    {
      #if (windows && cpp)
      var registered:Bool = true;
      for (scheme in Constants.ONE_CLICK_SCHEMES)
      {
        if (!funkin.external.windows.WinAPI.registerUrlProtocol(scheme, SCHEME_DESCRIPTION, getExecutablePath())) registered = false;
      }
      return registered;
      #elseif (macos && cpp)
      var registered:Bool = true;
      for (scheme in Constants.ONE_CLICK_SCHEMES)
      {
        if (!funkin.external.apple.AppleURLScheme.register(scheme)) registered = false;
      }
      return registered;
      #elseif linux
      return registerLinux();
      #end
    }
    catch (e:Dynamic)
    {
      trace('Failed to register one-click protocol: ${e}');
    }
    #end

    return false;
  }

  /**
   * Releases the scheme.
   *
   * @return Whether the scheme is no longer ours once the call returns.
   */
  public static function unregister():Bool
  {
    if (!isSupported()) return false;

    #if FEATURE_ONE_CLICK_INSTALL
    try
    {
      #if (windows && cpp)
      var removed:Bool = true;
      for (scheme in Constants.ONE_CLICK_SCHEMES)
      {
        if (!funkin.external.windows.WinAPI.unregisterUrlProtocol(scheme)) removed = false;
      }
      return removed;
      #elseif linux
      final path:Null<String> = getLinuxDesktopEntryPath();
      if (path == null) return false;
      if (FileUtil.fileExists(path)) FileUtil.deleteFile(path);
      updateLinuxMimeApps(true);
      refreshLinuxDesktopDatabase();
      return true;
      #elseif macos
      return false;
      #end
    }
    catch (e:Dynamic)
    {
      trace('Failed to unregister one-click protocol: ${e}');
    }
    #end

    return false;
  }

  #if sys
  /**
   * The path to the executable that should handle the scheme.
   * Windows and linux require an absolute path, while macOS uses the bundle identifier instead.
   */
  public static function getExecutablePath():String
  {
    return Sys.programPath();
  }
  #else
  public static function getExecutablePath():String
  {
    return '';
  }
  #end

  #if linux
  /**
   * Where the desktop entry lives, honouring XDG_DATA_HOME if the user set it.
   */
  static function getLinuxDesktopEntryPath():Null<String>
  {
    final dataHome:Null<String> = getLinuxDataHome();
    if (dataHome == null) return null;

    return Path.join([dataHome, 'applications', LINUX_DESKTOP_FILE]);
  }

  /**
   * Where the user's mime associations live, honouring XDG_CONFIG_HOME if the user set it.
   */
  public static function getLinuxMimeAppsPath():Null<String>
  {
    var configHome:Null<String> = Sys.getEnv('XDG_CONFIG_HOME');

    if (configHome == null || configHome == '')
    {
      final home:Null<String> = Sys.getEnv('HOME');
      if (home == null || home == '') return null;

      configHome = Path.join([home, '.config']);
    }

    return Path.join([configHome, 'mimeapps.list']);
  }

  public static function getLinuxDataHome():Null<String>
  {
    var dataHome:Null<String> = Sys.getEnv('XDG_DATA_HOME');
    if (dataHome != null && dataHome != '') return dataHome;

    final home:Null<String> = Sys.getEnv('HOME');
    if (home == null || home == '') return null;

    return Path.join([home, '.local', 'share']);
  }

  static function registerLinux():Bool
  {
    final path:Null<String> = getLinuxDesktopEntryPath();
    if (path == null)
    {
      trace('Could not resolve a data directory to write the desktop entry to.');
      return false;
    }

    final executablePath:String = getExecutablePath();

    // A desktop entry that only advertises the scheme handler, so it does not show up as a second
    // copy of the game in the application launcher.
    final entry:String = [
      '[Desktop Entry]',
      'Type=Application',
      'Name=${SCHEME_DESCRIPTION}',
      'Exec="${executablePath}" %u',
      'Path=${Path.directory(executablePath)}',
      'Terminal=false',
      'NoDisplay=true',
      'MimeType=${[for (scheme in Constants.ONE_CLICK_SCHEMES) 'x-scheme-handler/${scheme};'].join('')}',
      ''
    ].join('\n');

    FileUtil.createDirIfNotExists(Path.directory(path));
    FileUtil.writeStringToPath(path, entry, Force);

    refreshLinuxDesktopDatabase();

    // xdg-mime is part of xdg-utils, which is installed by default on most distros.
    // If it is not present, the user can still manually add it I think.
    for (scheme in Constants.ONE_CLICK_SCHEMES)
      Sys.command('xdg-mime', ['default', LINUX_DESKTOP_FILE, 'x-scheme-handler/${scheme}']);

    updateLinuxMimeApps(false);

    return isRegistered();
  }

  public static function refreshLinuxDesktopDatabase():Void
  {
    final dataHome:Null<String> = getLinuxDataHome();
    if (dataHome == null) return;

    // Not every distro ships desktop-file-utils, so a failure here is not fatal.
    Sys.command('update-desktop-database', [Path.join([dataHome, 'applications'])]);
  }

  /**
   * The association line the shell looks for.
   */
  static function getLinuxMimeEntry(scheme:String):String
  {
    return 'x-scheme-handler/${scheme}=${LINUX_DESKTOP_FILE}';
  }

  static function hasLinuxMimeAssociation():Bool
  {
    final path:Null<String> = getLinuxMimeAppsPath();
    if (path == null) return false;
    if (!FileUtil.fileExists(path)) return false;

    final content:String = FileUtil.readStringFromPath(path);
    for (scheme in Constants.ONE_CLICK_SCHEMES)
    {
      if (content.indexOf(getLinuxMimeEntry(scheme)) == -1) return false;
    }
    return true;
  }

  /**
   * Adds or removes our scheme association in mimeapps.list.
   */
  static function updateLinuxMimeApps(remove:Bool):Void
  {
    final path:Null<String> = getLinuxMimeAppsPath();
    if (path == null) return;

    final keys:Array<String> = [for (scheme in Constants.ONE_CLICK_SCHEMES) 'x-scheme-handler/${scheme}='];
    final lines:Array<String> = FileUtil.fileExists(path) ? FileUtil.readStringFromPath(path).split('\n') : [];

    final kept:Array<String> = [];
    for (line in lines)
    {
      final trimmed:String = StringTools.ltrim(line);
      if (Lambda.exists(keys, key -> StringTools.startsWith(trimmed, key))) continue;

      kept.push(line);
    }

    if (!remove)
    {
      for (scheme in Constants.ONE_CLICK_SCHEMES)
      {
        insertUnderSection(kept, '[Default Applications]', getLinuxMimeEntry(scheme));
        insertUnderSection(kept, '[Added Associations]', '${getLinuxMimeEntry(scheme)};');
      }
    }

    FileUtil.createDirIfNotExists(Path.directory(path));
    FileUtil.writeStringToPath(path, kept.join('\n'), Force);
  }

  /**
   * Puts a line directly under the given section header, or creates the section if it does not exist.
   */
  public static function insertUnderSection(lines:Array<String>, section:String, entry:String):Void
  {
    for (i in 0...lines.length)
    {
      if (StringTools.trim(lines[i]) != section) continue;

      lines.insert(i + 1, entry);
      return;
    }

    if (lines.length > 0 && StringTools.trim(lines[lines.length - 1]) != '') lines.push('');

    lines.push(section);
    lines.push(entry);
    lines.push('');
  }
  #end
}
