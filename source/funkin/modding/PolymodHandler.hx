package funkin.modding;

import funkin.modding.core.ModOptions;
import funkin.modding.core.ModScope;
import funkin.modding.core.RootMod;
import funkin.modding.core.ModJsonFormat;
import funkin.modding.core.PolymodErrorHandler;
import funkin.modding.core.ScriptImports;
import funkin.modding.files.ModFileSystem;
import funkin.modding.files.ModTreeCache;
#if sys
import funkin.modding.files.ModLiveReload;
#end
import funkin.modding.security.ModSecurity;
import funkin.modding.store.ModUpdates;
import funkin.data.character.CharacterRegistry;
import funkin.assets.Assets.AssetType;
import funkin.assets.Paths.AssetPath;
import funkin.data.dialogue.ConversationRegistry;
import funkin.data.dialogue.DialogueBoxRegistry;
import funkin.data.dialogue.SpeakerRegistry;
import funkin.data.event.SongEventRegistry;
import funkin.data.freeplay.album.AlbumRegistry;
import funkin.data.freeplay.player.PlayerRegistry;
import funkin.data.freeplay.style.FreeplayStyleRegistry;
import funkin.data.notestyle.NoteStyleRegistry;
import funkin.data.song.SongRegistry;
import funkin.data.stage.StageRegistry;
import funkin.data.stickers.StickerRegistry;
import funkin.data.story.level.LevelRegistry;
import funkin.modding.module.ModuleHandler;
import funkin.play.notes.notekind.NoteKindManager;
import funkin.save.Save;
import funkin.util.file.FileUtil;
import funkin.util.SortUtil;
import funkin.util.VersionUtil;
import polymod.Polymod;
import polymod.PolymodAssets.PolymodAssetType;
import polymod.PolymodAssets;
import polymod.PolymodConfig;
import polymod.format.ParseRules.TextFileFormat;
import thx.semver.VersionRule;
#if sys
import funkin.modding.files.ModFileSystem as PolymodFileSystem;
#else
import polymod.fs.MemoryZipFileSystem as PolymodFileSystem;
#end

/**
 * A class for interacting with Polymod, the atomic modding framework for Haxe.
 */
@:nullSafety
class PolymodHandler
{
  /**
   * The API version for the current version of the game. Since 0.5.0, we've just made this the game version!
   * Minor updates rarely impact mods but major versions sometimes do.
   */
  public static var API_VERSION(get, never):String;

  static function get_API_VERSION():String
  {
    return polymod.util.VersionUtil.coerce(lime.app.Application.current?.meta?.get('version'), '0.0.0');
  }

  /**
   * The Semantic Versioning rule
   * MultiSlice loads mods made for any API version.
   */
  public static final API_VERSION_RULE:VersionRule = '*.*.*';

  /**
   * Where relative to the game executable that mods are located.
   */
  public static final MOD_FOLDER:String =
    #if (REDIRECT_ASSETS_FOLDER && mac)
    '../../../../../../../example_mods'
    #elseif REDIRECT_ASSETS_FOLDER
    '../../../../example_mods'
    #else
    'mods'
    #end;

  /**
   * Where relative to the game executable that core assets are located.
   */
  public static final CORE_FOLDER:Null<String> =
    #if (REDIRECT_ASSETS_FOLDER && mac)
    '../../../../../../../assets'
    #elseif REDIRECT_ASSETS_FOLDER
    '../../../../assets'
    #else
    null
    #end;

  /**
   * The path containing the currently enabled mods.
   */
  public static final ENABLED_MODS_PATH:String = '$MOD_FOLDER/enabled.txt';

  /**
   * Populated with the directories of mods once they're successfully loaded.
   */
  public static var loadedModDirs:Array<String> = [];

  /**
   * Populated with the IDs of mods once they're successfully loaded.
   */
  public static var loadedModIds:Array<String> = [];

  // Use SysZipFileSystem on native and MemoryZipFilesystem on web.
  static var modFileSystem:Null<PolymodFileSystem> = null;

  /**
   * If the mods folder doesn't exist, create it.
   */
  public static function createModRoot():Void
  {
    FileUtil.createDirIfNotExists(MOD_FOLDER);
    #if sys
    PolymodConfig.archiveModExt = funkin.modding.archive.ArchiveMods.EXTENSIONS.copy();
    #end
    PolymodConfig.imageAliases = ['png', 'jpg', 'jpeg', 'bmp', 'tga', 'qoi', 'astc', 'ktx2', 'ktx', 'dds'];
    for (ext in ['astc', 'ktx2', 'ktx', 'dds'])
      if (!PolymodConfig.decoderImageExtensions.contains(ext)) PolymodConfig.decoderImageExtensions.push(ext);
    PolymodConfig.imageDecoder = (bytes, path) ->
    {
      if (funkin.graphics.texture.AstcDecoder.isAstc(bytes)) return funkin.graphics.texture.AstcDecoder.decode(bytes);
      if (funkin.graphics.texture.TextureDecoder.canDecode(bytes)) return funkin.graphics.texture.TextureDecoder.decode(bytes);
      return flixel.graphics.FlxImageDecoder.decodeImage(bytes, path);
    };
    PolymodConfig.lenientVersions = true;
    PolymodConfig.variants = funkin.assets.paths.AssetVariants.polymodVariants();
    PolymodConfig.metadataOptional = true;
    #if sys
    if (PolymodConfig.scriptCacheFolder == null)
    {
      PolymodConfig.scriptCacheFolder = haxe.io.Path.join([lime.system.System.applicationStorageDirectory, 'script-cache']);
      polymod.hscript._internal.ModuleParseCache.pruneDisk(30);
    }
    #end
  }

  public static function readModFile(path:String):Null<String>
  {
    try
    {
      var fileSystem:Null<PolymodFileSystem> = modFileSystem;
      if (fileSystem == null)
      {
        fileSystem = buildFileSystem();
        modFileSystem = fileSystem;
      }
      if (!fileSystem.exists(path) || fileSystem.isDirectory(path)) return null;
      return fileSystem.getFileContent(path);
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  /**
   * Loads the game with ALL mods enabled with Polymod.
   */
  public static function loadAllMods():Void
  {
    #if sys
    // Create the mod root if it doesn't exist.
    createModRoot();
    #end
    trace('Initializing Polymod (using all mods)...');
    loadModsById(getAllModIds());
  }

  /**
   * Loads the game with configured mods enabled with Polymod.
   */
  public static function loadEnabledMods():Void
  {
    #if sys
    // Create the mod root if it doesn't exist.
    createModRoot();
    #end
    trace('Initializing Polymod (using configured mods)...');
    var ids:Array<String> = checkSafeMode(enabledModIds);
    if (autoOrderMods)
    {
      try
      {
        final sorted:Array<String> = polymod.mods.ModLoadOrder.sortIds(ids, getAllMods());
        if (sorted.join('\n') != ids.join('\n'))
        {
          trace('Mod load order adjusted for dependencies and load hints: ${sorted.join(', ')}');
          enabledModIds = sorted;
          ids = sorted;
        }
      }
      catch (e:Dynamic)
      {
        trace('Could not sort the mod load order: ${Std.string(e)}');
      }
    }
    loadModsById(ids);
    reportLoadOrder(ids);
  }

  public static var autoOrderMods:Bool = true;

  static var safeModeChecked:Bool = false;

  public static var safeModeDisabled(default, null):Array<String> = [];

  static function checkSafeMode(ids:Array<String>):Array<String>
  {
    #if sys
    if (safeModeChecked) return ids;
    safeModeChecked = true;
    try
    {
      polymod.mods.ModSafeMode.file = haxe.io.Path.join([modDataDirectory(), 'mod-safe-mode.json']);
      final decision = polymod.mods.ModSafeMode.beginBoot(ids);
      if (!decision.safeMode) return ids;
      safeModeDisabled = decision.suspects.copy();
      enabledModIds = decision.allowed.copy();
      trace('Safe mode turned off mods after ${decision.strikes} failed starts: ${safeModeDisabled.join(', ')}');
      final names:Array<String> = [for (id in safeModeDisabled) getMetadataByModId(id)?.title ?? id];
      haxe.Timer.delay(() -> funkin.util.system.WindowUtil.showWarning('Mods turned off',
        'MultiSlice closed unexpectedly while starting with these mods, so they were turned off:\n\n${names.join('\n')}\n\nYou can turn them back on in the Mods menu.'),
        1500);
      return decision.allowed.copy();
    }
    catch (e:Dynamic)
    {
      trace('Could not check mod safe mode: ${Std.string(e)}');
    }
    #end
    return ids;
  }

  public static function markBootHealthy():Void
  {
    #if sys
    try
    {
      polymod.mods.ModSafeMode.markHealthy();
    }
    catch (_:Dynamic) {}
    #end
  }

  public static var lastLoadReport(default, null):Null<polymod.mods.ModLoadOrder.ModLoadReport> = null;

  static var updateCheckScheduled:Bool = false;

  static function scheduleUpdateCheck():Void
  {
    if (updateCheckScheduled) return;
    updateCheckScheduled = true;
    haxe.Timer.delay(runUpdateCheck, 5000);
  }

  static function runUpdateCheck():Void
  {
    if (flixel.FlxG.game == null || flixel.FlxG.state == null || funkin.ui.transition.preload.hotreload.ModReloader.isReloading)
    {
      haxe.Timer.delay(runUpdateCheck, 5000);
      return;
    }
    updateCheckScheduled = false;
    try
    {
      ModUpdates.checkIfDue();
    }
    catch (e:Dynamic) {}
  }

  public static function platformVariants():Array<String>
  {
    final result:Array<String> = [];
    #if mobile
    result.push('mobile');
    #else
    result.push('desktop');
    #end
    #if android
    result.push('android');
    #elseif ios
    result.push('ios');
    #elseif windows
    result.push('windows');
    #elseif mac
    result.push('mac');
    #elseif linux
    result.push('linux');
    #elseif html5
    result.push('web');
    #end
    return result;
  }

  public static function analyzeLoadOrder(?ids:Array<String>):Null<polymod.mods.ModLoadOrder.ModLoadReport>
  {
    try
    {
      final all:Array<ModMetadata> = getAllMods();
      final wanted:Array<String> = ids ?? enabledModIds;
      final byId:Map<String, ModMetadata> = [for (mod in all) mod.id => mod];
      final enabled:Array<ModMetadata> = [];
      for (id in wanted)
      {
        final mod:Null<ModMetadata> = byId.get(id);
        if (mod != null) enabled.push(mod);
      }
      return polymod.mods.ModLoadOrder.analyze(enabled, all);
    }
    catch (e:Dynamic)
    {
      return null;
    }
  }

  static function reportLoadOrder(ids:Array<String>):Void
  {
    lastLoadReport = analyzeLoadOrder(ids);
    polymod.mods.ModProblems.check(Polymod.getLoadedMods(), getAllMods());
    funkin.modding.tools.ContentWatch.start();
    if (lastLoadReport == null || !polymod.mods.ModLoadOrder.hasProblems(lastLoadReport)) return;
    final text:String = polymod.mods.ModLoadOrder.summary(lastLoadReport);
    trace('Mod load order problems:\n$text');
    final lines:Array<String> = text.split('\n');
    funkin.util.logging.AntiCrash.notify('Mod problems found:\n' + lines.slice(0, 3).join('\n') + (lines.length > 3 ? '\n(${lines.length - 3} more, run "modorder" in the console)' : ''));
  }

  /**
   * Loads the game without any mods enabled with Polymod.
   */
  public static function loadNoMods():Void
  {
    #if sys
    // Create the mod root if it doesn't exist.
    createModRoot();
    #end
    // We still need to configure the debug print calls etc.
    trace('Initializing Polymod (using no mods)...');
    loadModsById([]);
  }

  /**
   * Load all the mods with the directories they're in.
   * @param modIds The ORDERED list of mod IDs to load.
   */
  public static function loadModsById(modIds:Array<String>):Void
  {
    ScriptImports.build();
    funkin.modding.core.GameConditions.register();

    funkin.assets.paths.AssetVariants.refresh();
    funkin.assets.loading.MissingAssets.clear();
    funkin.play.components.IconPaths.clearCache();

    // The scripts that were stopped by an error are gone now, so let the new ones run.
    funkin.modding.security.ScriptGuard.clear();
    ModScope.clearCache();
    MultiSlice.resetScriptState();
    funkin.modding.codename.CodenameStateScripts.CodenameGlobalScript.invalidate();

    try
    {
      if (modFileSystem == null) modFileSystem = buildFileSystem();
    }
    catch (e:Dynamic)
    {
      trace('Failed to build mod file system: ${Std.string(e)}');
    }

    // Check if the mods to load are actually present before trying to load them.
    var allModIds:Array<String> = getAllModIds();
    var toRemove:Array<String> = [];
    for (modId in modIds)
    {
      if (!allModIds.contains(modId))
      {
        trace('Warning: Mod with ID "${modId}" was configured to be loaded, but was not found in the mods folder!');
        toRemove.push(modId);
      }
    }

    for (modId in toRemove) modIds.remove(modId);

    try
    {
      ModSecurity.scanAll(getAllMods());
      final allowed:Array<String> = ModSecurity.filterAllowed(modIds);
      for (modId in modIds.copy())
        if (!allowed.contains(modId)) modIds.remove(modId);
    }
    catch (e:Dynamic)
    {
      trace('Mod Security could not scan the mods: ${Std.string(e)}');
    }

    for (previousModId in loadedModIds)
    {
      if (!modIds.contains(previousModId))
      {
        var previousModAssets = listAllModAssetPaths(previousModId).filter((path) -> isAssetOwnedByMod(previousModId, path));
        funkin.assets.cache.FunkinAssetCache.instance.forceUnloadModAssets(previousModId, previousModAssets);
      }
    }

    polymod.hscript._internal.Interp.defaultMaxLoopSeconds = 5;
    polymod.hscript._internal.PolymodScriptClass.allowFieldShadowing = true;
    polymod.mods.ModStorage.directory = modDataDirectory();
    #if cpp
    polymod.fs.SysFileSystem.listTree = hxcpp.FileTree.files;
    #end
    polymod.mods.ModPermissions.file = haxe.io.Path.join([modDataDirectory(), 'mod-permissions.json']);
    polymod.hscript._internal.Interp.maxCallDepth = 2000;

    var loadedModList:Array<ModMetadata> = polymod.Polymod.init({
      // Root directory for all mods.
      modRoot: MOD_FOLDER,
      // The IDs for one or more mods to load.
      modIds: modIds,
      // Framework being used to load assets.
      framework: OPENFL,
      // The current version of our API.
      apiVersionRule: API_VERSION_RULE,
      // Call this function any time an error occurs.
      errorCallback: PolymodErrorHandler.onPolymodError,
      // Enforce semantic version patterns for each mod.
      // modVersions: null,
      // A map telling Polymod what the asset type is for unfamiliar file extensions.
      // extensionMap: [],

      customFilesystem: modFileSystem,

      cacheFileSystem: true,

      frameworkParams: buildFrameworkParams(),

      // List of filenames to ignore in mods. Use the default list to ignore the metadata file, etc.
      ignoredFiles: buildIgnoreList(),

      // Parsing rules for various data formats.
      parseRules: buildParseRules(),

      extensionMap: ['lua' => TEXT, 'luau' => TEXT, 'luaj' => TEXT, 'luajx' => TEXT, 'luajxx' => TEXT, 'luajg' => TEXT, 'luajgx' => TEXT, 'py' => TEXT, 'js' => TEXT],

      skipDependencyErrors: true,

      // We plan to parse hxc files LATER!
      useScriptedClasses: false,
      loadScriptsAsync: false
    });

    if (loadedModList == null)
    {
      trace('An error occurred! Failed when loading mods!');
    }
    else
    {
      if (loadedModList.length == 0)
      {
        trace('Mod loading complete. We loaded no mods / ${modIds.length} mods.');
      }
      else
      {
        trace('Mod loading complete. We loaded ${loadedModList.length} / ${modIds.length} mods.');
      }
    }

    loadedModIds = [];
    loadedModDirs = [];
    #if sys
    polymod.mods.ModTextures.clear();
    #end
    for (mod in loadedModList)
    {
      trace(' * ${mod.title} v${mod.modVersion} [${mod.id}]');
      loadedModDirs.push(mod.dirName);
      loadedModIds.push(mod.id);
      #if sys
      funkin.graphics.texture.TextureBudget.prepareModDir(haxe.io.Path.join([MOD_FOLDER, mod.dirName]));
      #end
    }

    #if sys
    polymod.mods.ModUsage.path = haxe.io.Path.join([MOD_FOLDER, '_polymod_usage.json']);
    polymod.mods.ModUsage.loaded(loadedModIds.copy());
    polymod.mods.ModUsage.flush();
    ModTreeCache.save();
    ModOptions.clearCache();
    ModLiveReload.restart();
    scheduleUpdateCheck();
    #end

    #if false
    // These log calls can get VERY spammy with a lot of mods, I had just 14 mods installed and it was roughly 8,000 lines of logs.

    var fileList:Array<String> = Polymod.listModFiles(PolymodAssetType.IMAGE);
    trace('Installed mods have replaced ${fileList.length} images.');
    for (item in fileList)
    {
      trace(' * $item');
    }

    fileList = Polymod.listModFiles(PolymodAssetType.TEXT);
    trace('Installed mods have added/replaced ${fileList.length} text files.');
    for (item in fileList)
    {
      trace(' * $item');
    }

    fileList = Polymod.listModFiles(PolymodAssetType.AUDIO_MUSIC);
    trace('Installed mods have replaced ${fileList.length} music files.');
    for (item in fileList)
    {
      trace(' * $item');
    }

    fileList = Polymod.listModFiles(PolymodAssetType.AUDIO_SOUND);
    trace('Installed mods have replaced ${fileList.length} sound files.');
    for (item in fileList)
    {
      trace(' * $item');
    }

    fileList = Polymod.listModFiles(PolymodAssetType.AUDIO_GENERIC);
    trace('Installed mods have replaced ${fileList.length} generic audio files.');
    for (item in fileList)
    {
      trace(' * $item');
    }
    #end
  }

  static function loadModData():Void
  {
    funkin.modding.core.GameConditions.syncSettings();
    polymod.mods.ModRegistry.reload();
    funkin.modding.rules.GameRules.reload();
  }

  public static function loadScripts(async:Bool = true):lime.app.Future<
    {success:Int, total:Int}>
  {
    #if FEATURE_CPPIA
    var scriptVersion:String = haxe.macro.Compiler.getDefine('funkin_script');
    var scriptVersionMin:String = haxe.macro.Compiler.getDefine('funkin_script_min');
    var rule:String = '>=$scriptVersionMin <=$scriptVersion';
    trace('Accepting cppia scripts stamped $rule');
    polymod.hscript._internal.PolymodCppiaClassReference.acceptedVersions = rule;
    #elseif (cpp && FEATURE_POLYMOD_MODS)
    // Polymod ignores compiled scripts without saying so when cppia isn't built in, as is the default for debug builds.
    var skipped:Array<String> = Polymod.listModFiles(PolymodAssetType.BYTES)
      .filter((path) -> PolymodConfig.cppiaClassExt.exists((ext) -> path.endsWith(ext)));
    if (skipped.length > 0)
    {
      trace(' WARNING '.warning() + ' Skipping ${skipped.length} compiled script(s), build with -DFEATURE_CPPIA to load them: ${skipped.join(', ')}');
    }
    #end

    funkin.assets.cache.FunkinAssetCache.instance.clearCoreAssetCache();
    loadModData();

    if (async)
    {
      return Polymod.registerAllScriptClassesAsync().then((result) ->
      {
        var total = 0;
        var success = 0;

        for (future in result)
        {
          total += 1;
          if (future.isComplete) success += 1;
        }

        return lime.app.Future.withValue({
          success: success,
          total: total
        });
      });
    }
    else
    {
      var result = Polymod.registerAllScriptClasses();

      var total = result.size();
      var success = result.values().filter((v) -> (v == true)).length;
      return lime.app.Future.withValue({
        success: success,
        total: total
      });
    }
  }

  /**
   * Replace the file system used for scanning.
   * NOTE: Won't replace the file system used for actual mods until you rerun `Polymod.init()`.
   *
   * @return polymod.fs.ZipFileSystem or polymod.fs.MemoryZipFileSystem
   */
  static function buildFileSystem():PolymodFileSystem
  {
    polymod.Polymod.onError = PolymodErrorHandler.onPolymodError;
    polymod.mods.ModProblems.onProblem = PolymodErrorHandler.onModProblem;
    polymod.mods.ModProblems.gameVersion = Constants.ENGINE_VERSION;
    return new ModFileSystem({
      modRoot: MOD_FOLDER,
      autoScan: true
    });
  }

  #if android
  public static function importModZip(?onComplete:(modId:Null<String>, error:String) -> Void, ?onProgress:Float->Void):Void
  {
    androidmanager.content.FileManager.pickFile(uris ->
    {
      if (uris == null || uris.length == 0)
      {
        if (onComplete != null) onComplete(null, '');
        return;
      }
      importModZipUri(uris[0], onComplete, onProgress);
    }, ['application/zip', 'application/x-zip-compressed', 'application/x-7z-compressed', 'application/vnd.rar', 'application/x-rar-compressed', 'application/octet-stream']);
  }

  public static function importModZipUri(uri:String, ?onComplete:(modId:Null<String>, error:String) -> Void, ?onProgress:Float->Void):Void
  {
    final picked = androidmanager.content.FileManager.getUriInfo(uri);
    final pickedName:String = picked != null && picked.name != null ? picked.name : '';
    final pickedExtension:String = haxe.io.Path.extension(pickedName).toLowerCase();
    if (pickedExtension == '7z' || pickedExtension == 'rar' || pickedExtension == 'fnfc')
    {
      var archiveName:String = ~/[^A-Za-z0-9 _.\-]/g.replace(haxe.io.Path.withoutExtension(pickedName), '_');
      if (archiveName.length == 0 || archiveName == '.' || archiveName == '..') archiveName = 'imported-mod';
      final archiveFolder:String = pickedExtension == 'fnfc' ? haxe.io.Path.join([Sys.getCwd(), MOD_FOLDER, archiveName]) : haxe.io.Path.join([Sys.getCwd(), MOD_FOLDER]);
      if (!sys.FileSystem.exists(archiveFolder)) sys.FileSystem.createDirectory(archiveFolder);
      final archiveTarget:String = haxe.io.Path.join([archiveFolder, '$archiveName.$pickedExtension']);
      if (onProgress != null) onProgress(0);
      final copied:Bool = androidmanager.content.FileManager.copyUriToFile(uri, archiveTarget);
      if (onProgress != null) onProgress(1);
      if (onComplete != null) onComplete(copied ? archiveName : null, copied ? '' : 'Could not copy the archive');
      return;
    }
    final root:String = androidmanager.content.FileManager.commonRoot(androidmanager.content.FileManager.listZip(uri));
    var name:String = root.length > 0 ? root.substr(0, root.length - 1) : '';
    if (name.length == 0)
    {
      final info = androidmanager.content.FileManager.getUriInfo(uri);
      name = info != null && info.name != null ? haxe.io.Path.withoutExtension(info.name) : 'imported-mod';
    }
    name = ~/[^A-Za-z0-9 _.\-]/g.replace(name, '_');
    if (name.length == 0 || name == '.' || name == '..') name = 'imported-mod';
    final target:String = haxe.io.Path.join([Sys.getCwd(), MOD_FOLDER, name]);
    androidmanager.content.FileManager.extractZip(uri, target, (count, error) ->
    {
      if (onComplete != null) onComplete(error.length == 0 && count > 0 ? name : null, error.length > 0 ? error : (count <= 0 ? 'The zip is empty' : ''));
    }, (read, total, _) -> if (onProgress != null && total > 0) onProgress(read / total), true, root);
  }
  #end

  public static function modDataDirectory():String
  {
    var base:String = '';
    try
    {
      base = lime.system.System.applicationStorageDirectory ?? '';
    }
    catch (_:Dynamic) {}
    return haxe.io.Path.join([base.length > 0 ? base : '.', 'mod-data']);
  }

  /**
   * Gets a specific mod's metadata by its ID.
   * @param id The ID to use.
   * @return The retrieved metadata.
   */
  public static function getMetadataByModId(id:String):Null<ModMetadata>
  {
    var allMods:Array<ModMetadata> = getAllMods();
    for (mod in allMods)
    {
      if (mod.id == id)
      {
        return mod;
      }
    }

    return null;
  }

  /**
   * Gets a specific mod's metadata by its directory name.
   * @param dir The directory name to use.
   * @return The retrieved metadata.
   */
  public static function getMetadataByModDir(dir:String):Null<ModMetadata>
  {
    var allMods:Array<ModMetadata> = getAllMods();
    for (mod in allMods)
    {
      if (mod.dirName == dir)
      {
        return mod;
      }
    }

    return null;
  }

  /**
   * Build a list of file paths that will be ignored in mods.
   */
  static function buildIgnoreList():Array<String>
  {
    var result = Polymod.getDefaultIgnoreList();

    result.push('.vscode');
    result.push('.idea');
    result.push('.git');
    result.push('.gitignore');
    result.push('.gitattributes');
    result.push('.jj');
    result.push('.DS_Store');
    result.push('README.md');
    // Sources and build scripts a mod ships for its compiled code. Not assets.
    result.push('cppia-src');
    result.push('build.sh');
    result.push('build.ps1');

    return result;
  }

  static function buildParseRules():polymod.format.ParseRules
  {
    var output:polymod.format.ParseRules = polymod.format.ParseRules.getDefault();
    // Ensure TXT files have merge support.
    output.addType('txt', TextFileFormat.LINES);
    output.addFormat('json', new ModJsonFormat());

    // You can specify the format of a specific file, with file extension.
    // output.addFile("data/introText.txt", TextFileFormat.LINES)
    return output;
  }

  static inline function buildFrameworkParams():polymod.Polymod.FrameworkParams
  {
    return {
      assetLibraryPaths: ['default' => ''],
      coreAssetRedirect: CORE_FOLDER,
    }
  }

  /**
   * Get all installed mods. Incompatible mods are excluded.
   *
   * @param force Force the game to reload the list of mods from the file system.
   * @return An array of mod metadata
   */
  public static function getAllMods(force:Bool = false):Array<ModMetadata>
  {
    return scanMods(false, force);
  }

  /**
   * Get all installed mods including incompatible ones.
   * Used by the Mod Menu.
   *
   * @param force Force the game to reload the list of mods from the file system.
   * @return An array of mod metadata
   */
  public static function getAllModsIncludingIncompatible(force:Bool = false):Array<ModMetadata>
  {
    return scanMods(true, force);
  }

  /**
   * Scan the mods folder. Optionally include incompatible mods.
   *
   * @param includeIncompatible Whether to return mods that don't satisfy `API_VERSION_RULE`.
   * @param force Force the game to reload the list of mods from the file system.
   * @return An array of mod metadata
   */
  static var scanCache:Map<String, Array<ModMetadata>> = [];

  static var scanSignature:Null<String> = null;

  public static function invalidateModScan():Void
  {
    scanCache.clear();
    scanSignature = null;
    #if sys
    ModTreeCache.revalidate();
    #end
  }

  static function buildScanSignature():Null<String>
  {
    #if sys
    try
    {
      if (!sys.FileSystem.exists(MOD_FOLDER)) return '';
      final parts:Array<String> = [];
      final entries:Array<String> = sys.FileSystem.readDirectory(MOD_FOLDER);
      entries.sort(Reflect.compare);
      for (entry in entries)
      {
        if (StringTools.startsWith(entry, '.')) continue;
        final path:String = haxe.io.Path.join([MOD_FOLDER, entry]);
        final stat = sys.FileSystem.stat(path);
        var part:String = '${entry}:${stat.mtime.getTime()}:${stat.size}';
        if (sys.FileSystem.isDirectory(path))
        {
          for (file in [polymod.PolymodConfig.modMetadataFile, polymod.mods.ModManifest.file])
          {
            final metaPath:String = haxe.io.Path.join([path, file]);
            if (!sys.FileSystem.exists(metaPath)) continue;
            final metaStat = sys.FileSystem.stat(metaPath);
            part += ':${metaStat.mtime.getTime()}:${metaStat.size}';
          }
        }
        parts.push(part);
      }
      return parts.join('|');
    }
    catch (e:Dynamic)
    {
      return null;
    }
    #else
    return null;
    #end
  }

  static function scanMods(includeIncompatible:Bool, force:Bool):Array<ModMetadata>
  {
    final cacheKey:String = includeIncompatible ? 'all' : 'compatible';
    var signature:Null<String> = buildScanSignature();
    #if sys
    if (force || signature == null || signature != scanSignature)
    {
      ModTreeCache.setRoot(MOD_FOLDER);
      ModTreeCache.revalidate();
      funkin.modding.archive.ArchiveMods.refresh(MOD_FOLDER, force);
      funkin.modding.psych.ModIdClaims.reset();
      funkin.modding.codename.CodenameModConverter.registerClaims(MOD_FOLDER);
      funkin.modding.psych.PsychModConverter.registerClaims(MOD_FOLDER);
      funkin.modding.codename.CodenameModConverter.convertAll(MOD_FOLDER);
      funkin.modding.psych.PsychModConverter.convertAll(MOD_FOLDER);
      signature = buildScanSignature();
    }
    #end

    final cached:Null<Array<ModMetadata>> = scanCache.get(cacheKey);
    if (!force && signature != null && signature == scanSignature && cached != null)
    {
      return cached.copy();
    }

    final changed:Bool = signature == null || signature != scanSignature;
    if (changed)
    {
      scanCache.clear();
      scanSignature = signature;
    }

    trace('Scanning the mods folder...');

    var modMetadata:Array<ModMetadata> = [];
    try
    {
      if (modFileSystem == null #if sys || force || changed #end) modFileSystem = buildFileSystem();

      var scanParams:Dynamic = {
        modRoot: MOD_FOLDER,
        fileSystem: modFileSystem,
        errorCallback: PolymodErrorHandler.onPolymodError
      };
      if (!includeIncompatible) scanParams.apiVersionRule = API_VERSION_RULE;
      modMetadata = Polymod.scan(scanParams);
    }
    catch (e:Dynamic)
    {
      trace('Error scanning mods folder: ${Std.string(e)}');
      return [];
    }
    trace('Found ${modMetadata.length} mods when scanning.');
    #if sys
    enableGlobalModOnce(modMetadata);
    #end
    if (signature != null) scanCache.set(cacheKey, modMetadata.copy());
    return modMetadata;
  }

  #if sys
  static function enableGlobalModOnce(mods:Array<ModMetadata>):Void
  {
    var found:Bool = false;
    for (mod in mods) if (mod.id == RootMod.DIR) found = true;
    if (!found) return;
    try
    {
      final flagDir:String = haxe.io.Path.join([MOD_FOLDER, '.multislice']);
      final flag:String = haxe.io.Path.join([flagDir, 'global-mod-enabled']);
      if (sys.FileSystem.exists(flag)) return;
      if (!sys.FileSystem.exists(flagDir)) sys.FileSystem.createDirectory(flagDir);
      sys.io.File.saveContent(flag, '1');
      enableMod(RootMod.DIR);
    }
    catch (e:Dynamic) {}
  }
  #end

  /**
   * Check if a mod is compatible with the current API version.
   *
   * @param mod The mod metadata to check.
   * @return Whether the mod satisfies `API_VERSION_RULE`.
   */
  public static function isModCompatible(mod:ModMetadata):Bool
  {
    if (mod == null) return true;
    return mod.isCompatible(API_VERSION_RULE);
  }

  /**
   * Retrieve a list of ALL mod IDs, including disabled mods.
   * @return An array of mod IDs
   */
  public static function getAllModIds():Array<String>
  {
    var modIds:Array<String> = [for (i in getAllMods()) i.id];
    return modIds;
  }

  /**
   * Retrieve a list of ALL mod directory names, including disabled mods.
   * @return An array of mod direcotry names
   */
  public static function getAllModDirs():Array<String>
  {
    var modDirs:Array<String> = [for (i in getAllMods()) i.dirName];
    return modDirs;
  }

  /**
   * Enable a mod by its ID.
   * @param modId The ID of the mod to enable, which can be found in the mod's metadata.
   */
  public static function enableMod(modId:String):Void
  {
    var enabledModIds:Array<String> = PolymodHandler.enabledModIds;
    if (!enabledModIds.contains(modId))
    {
      enabledModIds.push(modId);
      PolymodHandler.enabledModIds = enabledModIds;
    }
  }

  /**
   * Disable a mod by its ID.
   * @param modId The ID of the mod to disable, which can be found in the mod's metadata.
   */
  public static function disableMod(modId:String):Void
  {
    var enabledModIds:Array<String> = PolymodHandler.enabledModIds;
    if (enabledModIds.contains(modId))
    {
      enabledModIds.remove(modId);
      PolymodHandler.enabledModIds = enabledModIds;
    }
  }

  public static function disableAllMods():Void
  {
    PolymodHandler.enabledModIds = [];
  }

  /**
   * Retrieve a list of metadata for all enabled mods.
   * @return An array of mod metadata, in mod load order.
   */
  public static function getEnabledMods():Array<ModMetadata>
  {
    var enabledModIds:Array<String> = PolymodHandler.enabledModIds;
    var modMetadata:Array<ModMetadata> = getAllMods();
    var enabledMods:Array<ModMetadata> = modMetadata.filter((item) ->
    {
      return enabledModIds.contains(item.id);
    });

    // Sort the mods by the order they are enabled in.
    enabledMods.sort((a, b) ->
    {
      return enabledModIds.indexOf(a.id) - enabledModIds.indexOf(b.id);
    });

    return enabledMods;
  }

  /**
   * Retrieve a list of metadata for all disabled mods.
   * @return An array of mod metadata, in alphabetical order by mod title.
   */
  public static function getDisabledMods():Array<ModMetadata>
  {
    var modMetadata:Array<ModMetadata> = getAllMods();
    var enabledModIds:Array<String> = PolymodHandler.enabledModIds;
    var disabledMods:Array<ModMetadata> = modMetadata.filter((item) ->
    {
      return !enabledModIds.contains(item.id);
    });

    // Sort the mods by alphabetical mod title.
    disabledMods.sort((a, b) ->
    {
      return SortUtil.alphabetically(a.title, b.title);
    });

    return disabledMods;
  }

  /**
   * Get all disabled mods including incompatible ones.
   * Incompatible mods sort to the bottom.
   * @return An array of mod metadata, in alphabetical order by mod title.
   */
  public static function getDisabledModsIncludingIncompatible(force:Bool = false):Array<ModMetadata>
  {
    var modMetadata:Array<ModMetadata> = getAllModsIncludingIncompatible(force);
    var enabledModIds:Array<String> = PolymodHandler.enabledModIds;
    var disabledMods:Array<ModMetadata> = modMetadata.filter((item) ->
    {
      return !enabledModIds.contains(item.id);
    });

    // Sort the mods by alphabetical mod title, pushing incompatible mods to the bottom.
    disabledMods.sort((a, b) ->
    {
      var aCompatible:Bool = isModCompatible(a);
      var bCompatible:Bool = isModCompatible(b);
      if (aCompatible != bCompatible) return aCompatible ? 1 : -1;
      return SortUtil.alphabetically(a.title, b.title);
    });

    return disabledMods;
  }

  /**
   * Clear and reload from disk all data assets, synchronously.
   * Useful for "hot reloading" for fast iteration!
   */
  public static function forceReloadAssets():Void
  {
    ModScope.clearCache();
    funkin.play.components.IconPaths.clearCache();
    // Forcibly clear scripts so that scripts can be edited.
    ModuleHandler.clearModuleCache();
    Polymod.clearScripts();

    #if sys
    ModTreeCache.revalidate();
    #end
    // Forcibly reload Polymod so it finds any new files.
    // This will also register all scripts.
    funkin.modding.PolymodHandler.loadEnabledMods();

    // Reload everything that is cached.
    // Currently this freezes the game for a second but I guess that's tolerable?

    // TODO: Reload event callbacks

    // These MUST be imported at the top of the file and not referred to by fully qualified name,
    // to ensure build macros work properly.
    SongEventRegistry.loadEventCache();

    funkin.Translations.reload();
    funkin.engine.EngineConfig.reload();

    SongRegistry.instance.loadEntries();
    LevelRegistry.instance.loadEntries();
    NoteStyleRegistry.instance.loadEntries();
    PlayerRegistry.instance.loadEntries();
    ConversationRegistry.instance.loadEntries();
    DialogueBoxRegistry.instance.loadEntries();
    SpeakerRegistry.instance.loadEntries();
    AlbumRegistry.instance.loadEntries();
    StageRegistry.instance.loadEntries();
    StickerRegistry.instance.loadEntries();
    FreeplayStyleRegistry.instance.loadEntries();

    CharacterRegistry.instance.loadEntries();
    NoteKindManager.initialize();
    ModuleHandler.loadModuleCache();
    ModuleHandler.callOnCreate();
    checkModImports();
  }

  /**
   * Imports in the scripts of each loaded mod that the game cannot provide, by mod id.
   * Each one makes its script fail, so this shows what a mod needs to work.
   */
  public static var unresolvedImports(default, null):Map<String, Array<polymod.mods.ModImportCheck.UnresolvedImport>> = [];

  static function checkModImports():Void
  {
    #if sys
    unresolvedImports = [];
    for (mod in Polymod.getLoadedMods())
    {
      if (mod == null || mod.modPath == null || !sys.FileSystem.exists(mod.modPath) || !sys.FileSystem.isDirectory(mod.modPath)) continue;
      final files:Array<String> = [];
      listScriptFiles(mod.modPath, '', files, 0);
      final missing = polymod.mods.ModImportCheck.checkFiles(files, (file) -> try sys.io.File.getContent(haxe.io.Path.join([mod.modPath, file])) catch (e:Dynamic) null);
      if (missing.length == 0) continue;
      unresolvedImports.set(mod.id, missing);
      final summary:Array<String> = [for (entry in polymod.mods.ModImportCheck.summarize(missing)) entry.count > 1 ? '${entry.path} (${entry.count})' : entry.path];
      FlxG.log.warn('Mod "${mod.id}" imports classes this build does not have: ${summary.join(', ')}');
    }
    #end
  }

  #if sys
  static function listScriptFiles(root:String, relative:String, files:Array<String>, depth:Int):Void
  {
    if (depth > 12) return;
    final directory:String = relative.length == 0 ? root : haxe.io.Path.join([root, relative]);
    final entries:Array<String> = try sys.FileSystem.readDirectory(directory) catch (e:Dynamic) [];
    for (entry in entries)
    {
      if (entry.startsWith('.')) continue;
      final path:String = relative.length == 0 ? entry : '$relative/$entry';
      final full:String = haxe.io.Path.join([root, path]);
      if (sys.FileSystem.isDirectory(full))
      {
        final lower:String = entry.toLowerCase();
        if (lower == 'images' || lower == 'songs' || lower == 'music' || lower == 'sounds' || lower == 'videos') continue;
        listScriptFiles(root, path, files, depth + 1);
      }
      else
      {
        final lower:String = entry.toLowerCase();
        if (lower.endsWith('.hxc') || lower.endsWith('.hscript') || lower.endsWith('.hx')) files.push(path);
      }
    }
  }
  #end

  /**
   * The mods currently enabled.
   */
  public static var enabledModIds(get, set):Array<String>;

  static function get_enabledModIds():Array<String>
  {
    #if desktop
    if (!FileUtil.fileExists(ENABLED_MODS_PATH)) return [];

    var content:String = FileUtil.readStringFromPath(ENABLED_MODS_PATH).trim();
    if (content.length == 0) return [];

    return[for (line in content.split('\n')) line.trim()].filter(modId -> modId.length > 0);
    #else
    return Save.instance.enabledModIds.value;
    #end
  }

  static function set_enabledModIds(value:Array<String>):Array<String>
  {
    #if desktop
    var content:String = value.join('\n');
    FileUtil.writeStringToPath(ENABLED_MODS_PATH, content, Force);
    #else
    Save.instance.enabledModIds.value = value;
    Save.system.flush();
    #end

    return value;
  }

  #if js
  public static function addModByBytes(modPath:String, modBytes:haxe.io.Bytes)
  {
    if (modFileSystem == null)
    {
      modFileSystem = buildFileSystem();
    }

    modFileSystem.addZipFile(modPath, modBytes);
  }

  @:nullSafety(Off)
  public static function loadModFromFileDialog(?onComplete:Void->Void):Void
  {
    var input:js.html.InputElement = cast js.Browser.document.createElement('input');
    input.type = 'file';
    input.accept = (PolymodConfig.archiveModExt ?? ['.zip']).join(',');
    input.multiple = true;
    input.style.display = 'none';
    js.Browser.document.body.appendChild(input);

    input.onchange = function(e)
    {
      var files:Array<js.html.File> = cast input.files;
      if (files.length == 0)
      {
        return;
      }

      var archiveExtensions:Array<String> = [
        for (extension in (PolymodConfig.archiveModExt ?? ['.zip'])) extension
          .toLowerCase()
          .startsWith('.') ? extension.toLowerCase()
          .substr(1) : extension.toLowerCase()
      ];

      var total = 0;
      var loaded = 0;
      var zipData:Array<
        {name:String, bytes:haxe.io.Bytes}> = [];

      for (file in files)
      {
        if (!archiveExtensions.contains(haxe.io.Path.extension(file.name).toLowerCase()))
        {
          continue;
        }

        total++;

        var reader = new js.html.FileReader();
        reader.onload = function(_)
        {
          var arrayBuffer:js.lib.ArrayBuffer = reader.result;
          var bytes = haxe.io.Bytes.ofData(arrayBuffer);
          zipData.push({
            name: file.name,
            bytes: bytes
          });
          loaded++;

          if (loaded == total)
          {
            if (zipData.length == 0)
            {
              return;
            }

            for (item in zipData)
            {
              addModByBytes(item.name, item.bytes);
            }

            if (onComplete != null) onComplete();
          }
        };

        reader.onerror = function(_)
        {
          trace('Error reading file: ' + file.name);
          loaded++;
        };

        reader.readAsArrayBuffer(file);
      }

      if (total == 0)
      {
        return;
      }
    };

    input.click();
  }
  #end

  public static function readModDirectory():Array<String>
  {
    #if sys
    var newItems = [];
    try
    {
      newItems = FileUtil.readDir(MOD_FOLDER);
    }
    catch (e:Dynamic)
    {
      trace(' MOD MENU '.bold().bg_orange() + ' Failed to read mods folder: ${Std.string(e)}');
      return [];
    }
    return newItems;
    #else
    return getAllModIds();
    #end
  }

  static final PERSIST_ALL_ASSETS_VERSION_RULE:thx.semver.VersionRule = '<0.9.x';

  static function isAssetOwnedByMod(modId:String, assetPath:String):Bool
  {
    final modIndex = loadedModIds.indexOf(modId);
    if (modIndex < 0 || modIndex >= loadedModDirs.length) return false;

    final modDir = loadedModDirs[modIndex];
    if (modDir == null || modDir.length == 0) return false;

    final resolvedPath = PolymodAssets.getPath(assetPath);
    if (resolvedPath == null || resolvedPath.length == 0) return false;

    final normalizedModDir = modDir.replace('\\', '/');
    final normalizedResolvedPath = resolvedPath.replace('\\', '/');

    return normalizedResolvedPath == normalizedModDir || StringTools.startsWith(normalizedResolvedPath, normalizedModDir + '/');
  }

  /**
   * List every asset path that a specific mod provides.
   */
  /**
   * Gives the files of the mod that owns a song priority over the other loaded mods, like Psych Engine does,
   * so two mods with the same file names (like `images/characters/BOYFRIEND.png`) use their own copy.
   */
  public static function focusSongMod(songId:Null<String>):Null<String>
  {
    var modId:Null<String> = null;
    if (songId != null && songId.length > 0)
    {
      for (path in ['gameplay/songs/$songId/$songId-metadata.json', 'data/songs/$songId/$songId-metadata.json'])
      {
        modId = polymod.Polymod.modOfAsset('assets/$path');
        if (modId != null) break;
      }
    }
    final changed:Array<String> = polymod.Polymod.focusMod(modId);
    if (changed.length > 0)
    {
      final ids:Array<String> = [];
      for (file in changed)
      {
        ids.push('assets/$file');
        ids.push(file);
        if (StringTools.endsWith(file.toLowerCase(), '.png')) flixel.FlxG.bitmap.removeByPath(file);
      }
      funkin.assets.cache.FunkinAssetCache.instance.forceUnloadModAssets('', ids);
      funkin.play.components.IconPaths.clearCache();
      trace('Focused mod ${modId ?? 'none'}, ${changed.length} shared files now come from it');
    }
    return modId;
  }

  static function listAllModAssetPaths(modId:String):Array<String>
  {
    final result:Array<String> = [];

    @:privateAccess
    {
      result.append(PolymodAssets.listInMod(modId, BYTES));
      result.append(PolymodAssets.listInMod(modId, IMAGE));
      result.append(PolymodAssets.listInMod(modId, AUDIO_GENERIC));
      result.append(PolymodAssets.listInMod(modId, AUDIO_MUSIC));
      result.append(PolymodAssets.listInMod(modId, AUDIO_SOUND));
      result.append(PolymodAssets.listInMod(modId, VIDEO));
      result.append(PolymodAssets.listInMod(modId, TEXT));
      result.append(PolymodAssets.listInMod(modId, FONT));
      result.append(PolymodAssets.listInMod(modId, UNKNOWN));
    }

    return result;
  }

  /**
   * Get a list of assets which should be always loaded in cache.
   *
   * @param type The type of assets to load.
   * @return A list of asset paths.
   */
  public static function queryPersistentAssets(type:AssetType):Array<AssetPath>
  {
    #if !html5
    // We don't need this outside HTML5, since desktop/mobile can load assets synchronously.
    return [];
    #else
    if (loadedModIds.length == 0) return [];

    var results:Array<AssetPath> = [];

    var availableMods:Array<ModMetadata> = getAllModsIncludingIncompatible();
    var modMetadatas:Map<String, ModMetadata> = [];
    // This step is kinda dumb.
    for (modId in loadedModIds)
    {
      for (mod in availableMods)
      {
        if (mod.id == modId)
        {
          modMetadatas[modId] = mod;
          break;
        }
      }
    }

    for (modId in loadedModIds)
    {
      var mod = modMetadatas[modId];
      if (mod == null) continue;

      if (!VersionUtil.validateVersionStr(mod.apiVersion, PERSIST_ALL_ASSETS_VERSION_RULE)) continue;

      // If we are here, the mod is older than 0.9.0, so it won't have fully implemented queryAssets() properly.
      // We will need to persistently load all assets from the mod.
      @:privateAccess
      switch (type)
      {
        case IMAGE:
          results.append(PolymodAssets.listInMod(modId, IMAGE).map((path) -> funkin.assets.Paths.raw(path)));
        case SOUND:
          results.append(PolymodAssets.listInMod(modId, AUDIO_GENERIC).map((path) -> funkin.assets.Paths.raw(path)));
          results.append(PolymodAssets.listInMod(modId, AUDIO_SOUND).map((path) -> funkin.assets.Paths.raw(path)));
        case VIDEO:
          results.append(PolymodAssets.listInMod(modId, VIDEO).map((path) -> funkin.assets.Paths.raw(path)));
        case TEXT:
          results.append(PolymodAssets.listInMod(modId, TEXT).map((path) -> funkin.assets.Paths.raw(path)));
        case JSON:
          results.append(PolymodAssets.listInMod(modId, TEXT).map((path) -> funkin.assets.Paths.raw(path)));
        case SHADER:
          results.append(PolymodAssets.listInMod(modId, TEXT).map((path) -> funkin.assets.Paths.raw(path)));
        case SCRIPT:
          results.append(PolymodAssets.listInMod(modId, TEXT).map((path) -> funkin.assets.Paths.raw(path)));
        case SCRIPTED_CLASS:
          results.append(PolymodAssets.listInMod(modId, TEXT).map((path) -> funkin.assets.Paths.raw(path)));
        case XML:
          results.append(PolymodAssets.listInMod(modId, TEXT).map((path) -> funkin.assets.Paths.raw(path)));
        case FONT:
          results.append(PolymodAssets.listInMod(modId, FONT).map((path) -> funkin.assets.Paths.raw(path)));
        default:
          results.append(PolymodAssets.listInMod(modId, UNKNOWN).map((path) -> funkin.assets.Paths.raw(path)));
      }
    }

    return results;
    #end
  }
}
