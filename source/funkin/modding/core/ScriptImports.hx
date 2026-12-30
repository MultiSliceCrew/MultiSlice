package funkin.modding.core;

import funkin.modding.compat.MovedModules;
import funkin.util.macro.ClassMacro;
import polymod.Polymod;
import polymod.hscript._internal.ScriptReflection;

/**
 * Which classes mod scripts can use, and under which names.
 */
@:nullSafety
class ScriptImports
{
  /**
   * Set up the imports before any script is loaded.
   */
  public static function build():Void
  {
    // Comes first, so a rule set on an old path also holds for the new one.
    MovedModules.register();
    buildConvenienceAliases();
    buildCompatAliases();
    buildBlacklist();
    funkin.modding.security.ScriptAccess.clear();
  }

  /**
   * Build Polymod imports and aliases for general convenience.
   */
  static function buildConvenienceAliases():Void
  {
    // Add default imports for common classes.
    final DEFAULT_IMPORTS:Array<Class<Dynamic>> = [
      funkin.Assets,
      funkin.input.gamepad.GamepadSupport,
      flixel.input.gamepad.FlxGamepadRumble.FlxRumblePattern,
      funkin.Paths,
      funkin.Preferences,
      funkin.util.Constants,
      flixel.FlxG,
      funkin.modding.MultiSlice,
      funkin.util.file.JsonUtil,
      funkin.modding.core.ModOptions,
      flixel.FlxCamera,
      funkin.play.character.BaseCharacter,
      funkin.play.stage.Stage,
      funkin.Conductor,
      funkin.play.PlayState,
      funkin.graphics.FunkinSprite,
      funkin.audio.FunkinSound,
      funkin.play.modchart.ModchartData,
      polymod.hscript.ScriptEvents,
      funkin.play.stage.Stage3D,
      flixel.FlxSprite,
      flixel.text.FlxText,
      flixel.math.FlxMath,
      flixel.tweens.FlxTween,
      flixel.tweens.FlxEase,
      flixel.util.FlxTimer,
      funkin.modding.HScript,
      funkin.audio.engine.AudioEngine,
      funkin.audio.effects.AudioEffects,
      funkin.audio.music.MusicPlaylists,
      funkin.graphics.video.Videos,
      funkin.graphics.video.FunkinVideo,
      funkin.graphics.video.VideoSettings,
      funkin.graphics.video.VideoManager,
      funkin.graphics.video.VideoTexture,
      funkin.graphics.shaders.ChromaKeyShader,
      polymod.mods.ModStorage,
      polymod.mods.ModConflicts,
      polymod.mods.ModDependencyGraph,
      polymod.mods.ModApi,
      polymod.mods.ModRegistry,
      polymod.mods.ModConditions,
      polymod.mods.ModRules,
      flixel.FlxMeshSprite,
      flixel.FlxSpriteBatch,
      funkin.graphics.animation.AtlasLoader,
      flixel.group.FlxSpriteGroup,
      flixel.FlxObject,
      flixel.FlxBasic
    ];

    for (cls in DEFAULT_IMPORTS)
    {
      Polymod.addDefaultImport(cls);
    }
    Polymod.blacklistStaticFields(polymod.mods.ModStorage, ['directory']);

    #if FEATURE_GIFS
    Polymod.addDefaultImport(gifsupport.Gif);
    Polymod.addDefaultImport(gifsupport.flixel.FlxGifSprite);
    Polymod.addDefaultImport(gifsupport.flixel.FlxGifAtlas);
    Polymod.addDefaultImport(gifsupport.GifStream);
    Polymod.addDefaultImport(gifsupport.flixel.FlxGifStreamSprite);
    #end

    #if FEATURE_FOXLITE
    final FOXLITE_IMPORTS:Array<Class<Dynamic>> = [
      foxlite.FoxScene,
      foxlite.FoxCamera,
      foxlite.FoxModel,
      foxlite.FoxObject,
      foxlite.FoxShader,
      foxlite.loaders.FoxGLTFLoader,
      foxlite.flixel.FoxFlxSprite,
      foxlite.sprite.FoxSprite,
      foxlite.sprite.FoxDirectionalSprite,
      foxlite.sprite.FoxSpriteBatch,
      foxlite.funkin.FoxFunkinSprite,
      foxlite.extras.FlxFox3DSprite,
      foxlite.lights.FoxDirectionalLight,
      foxlite.lights.FoxPointLight,
      foxlite.material.FoxMaterial
    ];

    for (cls in FOXLITE_IMPORTS)
    {
      Polymod.addDefaultImport(cls);
    }
    #end
  }

  /**
   * Build Polymod imports and aliases for compatibility with older mods.
   */
  static function buildCompatAliases():Void
  {
    // Older paths for certain classes.
    Polymod.addImportAlias('funkin.modding.ModOptions', funkin.modding.core.ModOptions);
    Polymod.addImportAlias('funkin.modding.ModScope', funkin.modding.core.ModScope);
    Polymod.addImportAlias('funkin.modding.RootMod', funkin.modding.core.RootMod);
    Polymod.addImportAlias('funkin.modding.ModJsonFormat', funkin.modding.core.ModJsonFormat);
    Polymod.addImportAlias('funkin.modding.PolymodErrorHandler', funkin.modding.core.PolymodErrorHandler);
    Polymod.addImportAlias('funkin.modding.CppiaScripts', funkin.modding.core.CppiaScripts);
    Polymod.addImportAlias('funkin.modding.ModFileSystem', funkin.modding.files.ModFileSystem);
    Polymod.addImportAlias('funkin.modding.ModTreeCache', funkin.modding.files.ModTreeCache);
    #if sys
    Polymod.addImportAlias('funkin.modding.ModLiveReload', funkin.modding.files.ModLiveReload);
    #end
    Polymod.addImportAlias('funkin.modding.ModSecurity', funkin.modding.security.ModSecurity);
    Polymod.addImportAlias('funkin.modding.ScriptGuard', funkin.modding.security.ScriptGuard);
    Polymod.addImportAlias('funkin.modding.ModStore', funkin.modding.store.ModStore);
    Polymod.addImportAlias('funkin.modding.ModUpdates', funkin.modding.store.ModUpdates);
    Polymod.addImportAlias('funkin.assets.FunkinAssetCache', funkin.assets.cache.FunkinAssetCache);
    Polymod.addImportAlias('funkin.assets.FunkinBitmapFrontend', funkin.assets.cache.FunkinBitmapFrontend);
    Polymod.addImportAlias('funkin.assets.PathRedirects', funkin.assets.paths.PathRedirects);
    Polymod.addImportAlias('funkin.assets.AssetVariants', funkin.assets.paths.AssetVariants);
    Polymod.addImportAlias('funkin.assets.ValidatedPaths', funkin.assets.paths.ValidatedPaths);
    Polymod.addImportAlias('funkin.assets.AssetLoadQueue', funkin.assets.loading.AssetLoadQueue);
    Polymod.addImportAlias('funkin.assets.MissingAssets', funkin.assets.loading.MissingAssets);
    Polymod.addImportAlias('funkin.audio.AudioEngine', funkin.audio.engine.AudioEngine);
    Polymod.addImportAlias('funkin.audio.AudioMix', funkin.audio.engine.AudioMix);
    Polymod.addImportAlias('funkin.audio.AudioEffects', funkin.audio.effects.AudioEffects);
    Polymod.addImportAlias('funkin.audio.MusicPlaylists', funkin.audio.music.MusicPlaylists);
    #if FEATURE_SPOTIFY
    Polymod.addImportAlias('funkin.audio.SpotifyPlayer', funkin.audio.music.SpotifyPlayer);
    #end
    Polymod.addImportAlias('funkin.audio.CalibratedAudio', funkin.audio.calibrated.CalibratedAudio);
    Polymod.addImportAlias('funkin.data.dialogue.conversation.ConversationRegistry', funkin.data.dialogue.ConversationRegistry);
    Polymod.addImportAlias('funkin.data.dialogue.dialoguebox.DialogueBoxRegistry', funkin.data.dialogue.DialogueBoxRegistry);
    Polymod.addImportAlias('funkin.data.dialogue.speaker.SpeakerRegistry', funkin.data.dialogue.SpeakerRegistry);
    Polymod.addImportAlias('funkin.play.character.CharacterDataParser', funkin.modding.compat.CharacterDataParser);
    Polymod.addImportAlias('funkin.play.character.CharacterData.CharacterDataParser', funkin.data.character.CharacterData);

    Polymod.addImportAlias('funkin.modding.base.ScriptedFunkinSprite', funkin.graphics.FunkinSprite);
    Polymod.addImportAlias('funkin.modding.base.ScriptedMusicBeatState', funkin.ui.MusicBeatState);
    Polymod.addImportAlias('funkin.modding.base.ScriptedMusicBeatSubState', funkin.ui.MusicBeatSubState);

    // TODO: Does this work?
    Polymod.addImportAlias('funkin.graphics.adobeanimate.FlxAtlasSprite', funkin.modding.compat.AtlasSprite);
    Polymod.addImportAlias('funkin.modding.base.ScriptedFlxAtlasSprite', funkin.modding.compat.AtlasSprite);

    Polymod.addImportAlias('funkin.ui.charSelect.CharSelectSubState', funkin.ui.charSelect.CharacterSelectState);
    Polymod.addImportAlias('funkin.ui.charSelect.CharSelectPlayer', funkin.ui.charSelect.characters.CharSelectCharacter);
    Polymod.addImportAlias('funkin.ui.charSelect.CharSelectGF', funkin.ui.charSelect.characters.CharSelectCharacter);
    Polymod.addImportAlias('funkin.ui.charSelect.Lock', funkin.ui.charSelect.icons.Lock);
    Polymod.addImportAlias('funkin.ui.charSelect.Nametag', funkin.ui.charSelect.characters.Nametag);

    Polymod.addImportAlias('funkin.ui.transition.LoadingState', funkin.ui.transition.loading.LoadingState);

    // Sandboxing for compatibility.
    Polymod.addImportAlias('funkin.play.cutscene.VideoCutscene', funkin.modding.compat.VideoCutscene);
    Polymod.addImportAlias('funkin.play.cutscene.CutsceneType', funkin.modding.compat.CutsceneType);
    Polymod.addImportAlias('funkin.play.character.CharacterData.CharacterDataParser', funkin.modding.compat.CharacterDataParser);
    Polymod.addImportAlias('funkin.play.character.CharacterDataParser', funkin.modding.compat.CharacterDataParser);
    Polymod.addImportAlias('funkin.data.character.CharacterDataParser', funkin.modding.compat.CharacterDataParser);
    Polymod.addImportAlias('funkin.FunkinMemory', funkin.memory.FunkinMemory);
    Polymod.addImportAlias('funkin.util.Sequence', funkin.util.TimerUtil.Sequence);
    Polymod.addImportAlias('funkin.ui.debug.DebugMenuSubState', funkin.modding.compat.DebugMenuSubState);
    Polymod.addImportAlias('funkin.ui.transition.stickers.StickerSubState', funkin.modding.compat.StickerSubState);
    Polymod.addImportAlias(
      'funkin.ui.transition.stickers.StickerSubState.StickerSubStateParams',
      Type.resolveClass("funkin.modding.compat.StickerSubState.StickerSubStateParams")
    );
    Polymod.addImportAlias(
      'funkin.ui.transition.stickers.StickerSubState.StickerTransitionSprite',
      funkin.modding.compat.StickerSubState.StickerTransitionSprite
    );
    #if html5
    Polymod.addImportAlias('funkin.graphics.video.FunkinVideoSprite', funkin.modding.compat.HTML5Video);
    #end

    // Backwards compatibility for many classes that were removed.
    // These are just wrapper scripted classes that extend the original class.
    Polymod.addImportAlias('funkin.modding.base.ScriptedFunkinSprite', funkin.graphics.FunkinSprite);
    Polymod.addImportAlias('funkin.modding.base.MusicBeatState', funkin.ui.MusicBeatState);
    Polymod.addImportAlias('funkin.modding.base.ScriptedMusicBeatState', funkin.ui.MusicBeatState);
    Polymod.addImportAlias('funkin.modding.base.ScriptedMusicBeatSubState', funkin.ui.MusicBeatSubState);
    Polymod.addImportAlias('funkin.modding.base.ScriptedFlxBasic', flixel.FlxBasic);
    Polymod.addImportAlias('funkin.modding.base.ScriptedFlxObject', flixel.FlxObject);
    Polymod.addImportAlias('funkin.modding.base.ScriptedFlxRuntimeShader', flixel.addons.display.FlxRuntimeShader);
    Polymod.addImportAlias('funkin.modding.base.ScriptedFlxSprite', flixel.FlxSprite);
    Polymod.addImportAlias('funkin.modding.base.ScriptedFlxState', flixel.FlxState);
    Polymod.addImportAlias('funkin.modding.base.ScriptedFlxSubState', flixel.FlxSubState);
    Polymod.addImportAlias('funkin.modding.base.ScriptedFlxStrip', flixel.FlxStrip);
    Polymod.addImportAlias('funkin.modding.base.ScriptedFlxTransitionableState', flixel.addons.transition.FlxTransitionableState);
    Polymod.addImportAlias('funkin.modding.base.ScriptedFlxSpriteGroup', flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup);
    Polymod.addImportAlias('funkin.modding.base.ScriptedFlxTypedGroup', flixel.group.FlxGroup.FlxTypedGroup);
    Polymod.addImportAlias('funkin.graphics.ScriptedFunkinSprite', funkin.graphics.FunkinSprite);
    Polymod.addImportAlias('funkin.group.ScriptedFunkinGroup', funkin.graphics.FunkinGroup);
    #if hxvlc
    Polymod.addImportAlias('funkin.graphics.video.ScriptedFunkinVideoSprite', funkin.graphics.video.FunkinVideoSprite);
    Polymod.addImportAlias('hxcodec.flixel.FlxVideoSprite', funkin.graphics.video.FunkinVideoSprite);
    #end
    Polymod.addImportAlias('funkin.play.character.ScriptedBaseCharacter', funkin.play.character.BaseCharacter);
    Polymod.addImportAlias('funkin.play.character.ScriptedSparrowCharacter', funkin.play.character.SparrowCharacter);
    Polymod.addImportAlias('funkin.play.character.ScriptedMultiSparrowCharacter', funkin.play.character.MultiSparrowCharacter);
    Polymod.addImportAlias('funkin.play.character.ScriptedMultiAnimateAtlasCharacter', funkin.play.character.MultiAnimateAtlasCharacter);
    Polymod.addImportAlias('funkin.play.character.ScriptedPackerCharacter', funkin.play.character.PackerCharacter);
    Polymod.addImportAlias('funkin.play.character.ScriptedAnimateAtlasCharacter', funkin.play.character.AnimateAtlasCharacter);
    Polymod.addImportAlias('funkin.play.cutscene.dialogue.ScriptedConversation', funkin.play.cutscene.dialogue.Conversation);
    Polymod.addImportAlias('funkin.play.cutscene.dialogue.ScriptedDialogueBox', funkin.play.cutscene.dialogue.DialogueBox);
    Polymod.addImportAlias('funkin.play.cutscene.dialogue.ScriptedSpeaker', funkin.play.cutscene.dialogue.Speaker);
    Polymod.addImportAlias('funkin.play.event.ScriptedSongEvent', funkin.play.event.SongEvent);
    Polymod.addImportAlias('funkin.play.notes.ScriptedStrumline', funkin.play.notes.Strumline);
    Polymod.addImportAlias('funkin.play.notes.notekind.ScriptedNoteKind', funkin.play.notes.notekind.NoteKind);
    Polymod.addImportAlias('funkin.play.notes.notestyle.ScriptedNoteStyle', funkin.play.notes.notestyle.NoteStyle);
    Polymod.addImportAlias('funkin.play.song.ScriptedSong', funkin.play.song.Song);
    Polymod.addImportAlias('funkin.play.stage.ScriptedBopper', funkin.play.stage.Bopper);
    Polymod.addImportAlias('funkin.play.stage.ScriptedStage', funkin.play.stage.Stage);
    Polymod.addImportAlias('funkin.play.stage.ScriptedStageProp', funkin.play.stage.StageProp);
    Polymod.addImportAlias('funkin.ui.ScriptedMusicBeatState', funkin.ui.MusicBeatState);
    Polymod.addImportAlias('funkin.ui.ScriptedMusicBeatSubState', funkin.ui.MusicBeatSubState);
    Polymod.addImportAlias('funkin.ui.freeplay.ScriptedAlbum', funkin.ui.freeplay.Album);
    Polymod.addImportAlias('funkin.ui.freeplay.ScriptedFreeplayStyle', funkin.ui.freeplay.FreeplayStyle);
    Polymod.addImportAlias('funkin.ui.freeplay.backcards.ScriptedBackingCard', funkin.ui.freeplay.backcards.BackingCard);
    Polymod.addImportAlias('funkin.ui.freeplay.charselect.ScriptedPlayableCharacter', funkin.ui.freeplay.charselect.PlayableCharacter);
    Polymod.addImportAlias('funkin.ui.freeplay.dj.ScriptedAnimateAtlasFreeplayDJ', funkin.ui.freeplay.dj.AnimateAtlasFreeplayDJ);
    Polymod.addImportAlias('funkin.ui.freeplay.dj.ScriptedBaseFreeplayDJ', funkin.ui.freeplay.dj.BaseFreeplayDJ);
    Polymod.addImportAlias('funkin.ui.freeplay.dj.ScriptedSparrowFreeplayDJ', funkin.ui.freeplay.dj.SparrowFreeplayDJ);
    Polymod.addImportAlias('funkin.ui.freeplay.dj.ScriptedMultiSparrowFreeplayDJ', funkin.ui.freeplay.dj.MultiSparrowFreeplayDJ);
    Polymod.addImportAlias('funkin.ui.freeplay.dj.ScriptedPackerFreeplayDJ', funkin.ui.freeplay.dj.PackerFreeplayDJ);
    Polymod.addImportAlias('funkin.ui.story.ScriptedLevel', funkin.ui.story.Level);
    Polymod.addImportAlias('funkin.ui.story.ScriptedPanelEntry', funkin.ui.quickpanel.PanelEntry);
    Polymod.addImportAlias('funkin.ui.transition.stickers.ScriptedStickerPack', funkin.ui.transition.stickers.StickerPack);
    Polymod.addImportAlias('funkin.modding.module.ScriptedModule', funkin.modding.module.Module);

    // `FixedBitmapData` was literally just `BitmapData`.
    Polymod.addImportAlias('funkin.graphics.framebuffer.FixedBitmapData', openfl.display.BitmapData);

    // 'ControlsHandler' was moved to the 'funkin.touch.input' package.
    Polymod.addImportAlias('funkin.mobile.input.ControlsHandler', funkin.touch.input.ControlsHandler);

    Polymod.addImportAlias('funkin.mobile.ui.FunkinBackButton', funkin.touch.ui.FunkinBackButton);
    Polymod.addImportAlias('funkin.mobile.ui.FunkinHitbox', funkin.touch.ui.FunkinHitbox);
  }

  /**
   * Build Polymod's blacklist for prohibited classes and packages.
   */
  static function buildBlacklist():Void
  {
    // `lime.utils.Assets` literally just has a private `resolveClass` function for some reason? so we replace it with our own.
    Polymod.addImportAlias('lime.utils.Assets', funkin.Assets);
    Polymod.addImportAlias('openfl.utils.Assets', funkin.Assets);
    Polymod.addImportAlias('openfl.Assets', funkin.Assets);

    // `funkin.util.file.FileUtil` has unrestricted access to the file system.
    Polymod.addImportAlias('funkin.util.file.FileUtil', funkin.util.file.FileUtil.FileUtilSandboxed);

    #if FEATURE_NEWGROUNDS
    // `funkin.api.newgrounds.Leaderboards` allows for submitting cheated scores.
    // We still grant read-only access.
    Polymod.addImportAlias('funkin.api.newgrounds.Leaderboards', funkin.api.newgrounds.Leaderboards.LeaderboardsSandboxed);

    // `funkin.api.newgrounds.Medals` allows for unfair granting of medals.
    // We still grant read-only access.
    Polymod.addImportAlias('funkin.api.newgrounds.Medals', funkin.api.newgrounds.Medals.MedalsSandboxed);

    // `funkin.api.newgrounds.NewgroundsClientSandboxed` allows for submitting cheated data.
    // We still grant read-only access.
    Polymod.addImportAlias('funkin.api.newgrounds.NewgroundsClient', funkin.api.newgrounds.NewgroundsClient.NewgroundsClientSandboxed);
    #end

    Polymod.addImportAlias('funkin.api.discord.DiscordClient', funkin.api.discord.DiscordClient.DiscordClientSandboxed);

    // Add blacklisting for prohibited classes and packages.

    // `polymod.patch.Patches`
    // Stop mods from being able to clear all patches, run arbitrary patches, or register their own declared patches.
    Polymod.blacklistStaticFields(polymod.patch.Patches, ['clear', 'run', 'registerDeclared', 'setLoadOrder', 'unpatchAll']);

    // `Sys`
    // Sys.command() can run malicious processes
    Polymod.blacklistImport('Sys');

    // `Reflect`
    // Reflect.callMethod() can access blacklisted packages, but some functions are whitelisted
    Polymod.addImportAlias('Reflect', funkin.util.ReflectUtil);

    // `Type`
    // Type.createInstance(Type.resolveClass()) can access blacklisted packages, but some functions are whitelisted
    Polymod.addImportAlias('Type', funkin.util.ReflectUtil);

    if (!ScriptReflection.classes.contains(funkin.util.ReflectUtil)) ScriptReflection.classes.push(funkin.util.ReflectUtil);

    // `cpp.Lib`
    // Lib.load() can load malicious DLLs
    Polymod.blacklistImport('cpp.Lib');

    // `sys.Http`
    // Grants access to the network, don't want untrusted mods stealing yo data.
    Polymod.blacklistImport('sys.Http');

    // `haxe.Http`
    // An alias for `sys.Http`, which is also a blacklisted package.
    Polymod.blacklistImport('haxe.Http');

    // `haxe.Unserializer`
    // Unserializer.DEFAULT_RESOLVER.resolveClass() can access blacklisted packages
    Polymod.blacklistImport('haxe.Unserializer');

    // Disable access to all Mobile Utils
    for (cls in ClassMacro.listClassesInPackage('funkin.util.mobile'))
    {
      if (cls == null) continue;
      var className:String = Type.getClassName(cls);
      Polymod.blacklistImport(className);
    }

    // Disable access to all Extension in the extension package
    for (cls in ClassMacro.listClassesInPackage('extension'))
    {
      if (cls == null) continue;
      var className:String = Type.getClassName(cls);
      Polymod.blacklistImport(className);
    }

    // `lime.system.CFFI`
    // Can load and execute compiled binaries.
    Polymod.blacklistImport('lime.system.CFFI');

    // `lime.system.JNI`
    // Can load and execute compiled binaries.
    Polymod.blacklistImport('lime.system.JNI');

    // `lime.system.System`
    // System.load() can load malicious DLLs
    Polymod.blacklistImport('lime.system.System');

    // `lime.utils.Assets`
    // Literally just has a private `resolveClass` function for some reason?
    Polymod.blacklistImport('lime.utils.Assets');
    Polymod.blacklistImport('openfl.utils.Assets');
    Polymod.blacklistImport('openfl.Lib');
    Polymod.blacklistImport('openfl.system.ApplicationDomain');
    Polymod.blacklistImport('openfl.net.SharedObject');

    // `openfl.desktop.NativeProcess`
    // Can load native processes on the host operating system.
    Polymod.blacklistImport('openfl.desktop.NativeProcess');

    // `flixel.util.FlxSave`
    // resolveFlixelClasses() can access blacklisted packages
    Polymod.blacklistStaticFields(flixel.util.FlxSave, ['resolveFlixelClasses']);
    // Disallow direct manipulation of save data.
    // openURL skips WindowUtil's URL stripping, scripts must use WindowUtil.openURL
    Polymod.blacklistStaticFields(flixel.FlxG, ['save', 'openURL']);

    /**
     * Using the `AssetManifest` class can get you a `Future` that holds an `AssetLibrary`
     * that you can then use to resolve to blacklisted classes using the `classTypes` field.
    **/
    Polymod.blacklistInstanceFields(lime.utils.AssetLibrary, ['classTypes']);

    // `haxe.Unserializer`
    // Just to be double-sure, lets blacklist some fields of the Unserializer to make it harder to use if you DO get one.
    Polymod.blacklistStaticFields(haxe.Unserializer, ['run']);
    Polymod.blacklistInstanceFields(haxe.Unserializer, ['unserialize']);

    // `haxe.ui`
    // `UIRTTITools.resolveEventClass` allows you to be able to resolve clases from fallback, `bindEvent` uses this.
    Polymod.blacklistImport("haxe.ui.backend.flixel.UIRTTITools");

    // `FileSettingsPersister` can be used to load JSON files from outside of the game.
    Polymod.blacklistImport("haxe.ui.core.FileSettingsPersister");

    // `SettingsManager` can be used to access the serializer & unseralizer, both of which are blacklisted.
    Polymod.blacklistImport("haxe.ui.core.SettingsManager");

    // `FileResourceResolver` allows you to access the content of outside game files.
    Polymod.blacklistImport("haxe.ui.parsers.ui.resolvers.FileResourceResolver");

    // `funkin.save.Save`
    // Direct access to save data is important for scripts (like checking unlocks),
    // but we don't want scripts to be able to perform operations like writing scores.
    Polymod.blacklistInstanceFields(funkin.save.Save, [
      // No direct field access
      'data', // LMFAO definitely not
      'clearData', // No score manipulation please
      'setLevelScore',
      'setSongScore',
      'applySongRank'
    ]);

    // The static side of `Save` can wipe, reload or replace the whole save file.
    Polymod.blacklistStaticFields(funkin.save.Save, [
      'system',
      'load',
      'clearData',
      'saveToNewgrounds',
      'loadFromNewgrounds',
      'debug_queryBadSaveData',
      'switchSlot'
    ]);
    Polymod.blacklistImport('funkin.save.SaveSystem');

    // `funkin.save.cloud.DiscordCloudSave` and `network.Community`
    // They hold the player's Discord session and can overwrite the cloud save.
    Polymod.blacklistImport('funkin.save.cloud.DiscordCloudSave');
    Polymod.blacklistImport('funkin.save.io.SaveFile');
    Polymod.blacklistImport('funkin.save.profile.SaveProfiles');
    Polymod.blacklistImport('network.Community');

    // `flixel.util.FlxSave`
    // A new FlxSave can bind to the game's save file and rewrite it directly.
    // Mods store their own data with `Save.instance.getModOptions()` and `setModOptions()`.
    Polymod.blacklistImport('flixel.util.FlxSave');

    // `funkin.Assets`
    // getLibrary() can use libraries to get blacklisted packages
    Polymod.blacklistStaticFields(funkin.Assets, ['getLibrary']);

    // `openfl.filesystem.FileStream`, `openfl.utils.ByteArray.ByteArrayData`
    // Returns `Unseralizer.run` if encoded in HXSF format, though it does have to be seralized correctly for the exploit to work.
    #if !html5
    Polymod.blacklistInstanceFields(openfl.filesystem.FileStream, ['readObject']);
    #end
    Polymod.blacklistInstanceFields(openfl.utils.ByteArray.ByteArrayData, ['readObject']);

    // `openfl.filesystem.File`
    // Can be used to delete files.
    Polymod.blacklistImport('openfl.filesystem.File');

    // `funkin.api.*`
    // Contains functions which may allow for cheating and such.
    for (cls in ClassMacro.listClassesInPackage('funkin.api'))
    {
      if (cls == null) continue;
      var className:String = Type.getClassName(cls);
      if (polymod.hscript._internal.PolymodScriptClass.importOverrides.exists(className)) continue;
      if (polymod.hscript._internal.PolymodScriptClass.importOverrides.values().contains(cls)) continue;
      Polymod.blacklistImport(className);
    }

    // `polymod.*`
    // Contains functions which may allow for un-blacklisting other modules.
    for (cls in ClassMacro.listClassesInPackage('polymod'))
    {
      if (cls == null) continue;
      // Exclude certain allowed classes that mods should have access to.
      if (cls == polymod.Polymod.ModMetadata || cls == polymod.patch.PatchState || cls == polymod.hscript.PolymodScriptBridge) continue;

      var className:String = Type.getClassName(cls);
      Polymod.blacklistImport(className);
    }

    // `hscript.*
    // Contains functions which may allow for interpreting unsanitized strings.
    for (cls in ClassMacro.listClassesInPackage('hscript'))
    {
      if (cls == null) continue;
      var className:String = Type.getClassName(cls);
      Polymod.blacklistImport(className);
    }

    // `io.newgrounds.*`
    // Contains functions which allow for cheating medals and leaderboards.
    for (cls in ClassMacro.listClassesInPackage('io.newgrounds'))
    {
      if (cls == null) continue;
      var className:String = Type.getClassName(cls);
      Polymod.blacklistImport(className);
    }

    // `sys.*`
    // Access to system utilities such as the file system.
    for (cls in ClassMacro.listClassesInPackage('sys'))
    {
      if (cls == null) continue;
      var className:String = Type.getClassName(cls);
      Polymod.blacklistImport(className);
    }

    // `lime.net.*`
    // Grants access to the network, don't want untrusted mods stealing yo data.
    for (cls in ClassMacro.listClassesInPackage('lime.net'))
    {
      if (cls == null) continue;
      var className:String = Type.getClassName(cls);
      Polymod.blacklistImport(className);
    }

    #if native
    // `lime._internal.backend.native.NativeHTTPRequest`
    // Grants access to the network, don't want untrusted mods stealing yo data.
    Polymod.blacklistImport("lime._internal.backend.native.NativeHTTPRequest");
    #elseif (js && html5)
    // `lime._internal.backend.html5.HTML5HTTPRequest`
    // Grants access to the network, don't want untrusted mods stealing yo data.
    Polymod.blacklistImport("lime._internal.backend.html5.HTML5HTTPRequest");
    #end

    // `openfl.net.*`
    // Grants access to the network, don't want untrusted mods stealing yo data.
    for (cls in ClassMacro.listClassesInPackage('openfl.net'))
    {
      if (cls == null) continue;
      var className:String = Type.getClassName(cls);
      Polymod.blacklistImport(className);
    }

    // `funkin.util.macro.*`
    // CompiledClassList's get function allows access to sys and Newgrounds classes
    // None of the classes are suitable for mods anyway
    for (cls in ClassMacro.listClassesInPackage('funkin.util.macro'))
    {
      if (cls == null) continue;
      var className:String = Type.getClassName(cls);
      Polymod.blacklistImport(className);
    }

    // `funkin.modding.install.*`, `funkin.util.protocol.*`
    // Can download and install mods, queue install links and change the URL scheme registration.
    for (cls in ClassMacro.listClassesInPackage('funkin.modding.install'))
    {
      if (cls == null) continue;
      Polymod.blacklistImport(Type.getClassName(cls));
    }

    for (cls in ClassMacro.listClassesInPackage('funkin.util.protocol'))
    {
      if (cls == null) continue;
      Polymod.blacklistImport(Type.getClassName(cls));
    }

    // Blacklist mod installing from scripts.
    Polymod.blacklistImport('funkin.ui.modmenu.ModMenuInstaller');
    Polymod.blacklistInstanceFields(funkin.ui.modmenu.ModMenuInstaller, ['installDropped', 'beginOneClick']);
    Polymod.blacklistInstanceFields(funkin.ui.modmenu.ModMenuState, ['installer', 'onDropFile', 'beginOneClickInstall']);

    // File loaders that take any path on disk, which lets a script read files outside the game folder.
    final FILE_LOADERS:Array<String> = ['fromFile', 'loadFromFile', 'fromFiles', 'loadFromFiles'];
    Polymod.blacklistStaticFields(lime.graphics.Image, FILE_LOADERS);
    Polymod.blacklistStaticFields(lime.media.AudioBuffer, FILE_LOADERS);
    Polymod.blacklistStaticFields(lime.text.Font, FILE_LOADERS);
    Polymod.blacklistStaticFields(lime.utils.AssetLibrary, FILE_LOADERS);
    Polymod.blacklistStaticFields(lime.utils.AssetManifest, FILE_LOADERS);
    Polymod.blacklistStaticFields(openfl.display.BitmapData, FILE_LOADERS);
    Polymod.blacklistStaticFields(openfl.media.Sound, FILE_LOADERS);
    Polymod.blacklistStaticFields(openfl.text.Font, FILE_LOADERS);
    Polymod.blacklistStaticFields(openfl.utils.AssetLibrary, FILE_LOADERS);

    // `lime.utils.Bytes` and `openfl.utils.ByteArray` are abstracts, so the fields live on their implementation classes.
    for (implName in ['lime.utils._Bytes.Bytes_Impl_', 'openfl.utils._ByteArray.ByteArray_Impl_'])
    {
      var impl:Null<Class<Dynamic>> = Type.resolveClass(implName);
      if (impl != null) Polymod.blacklistStaticFields(impl, FILE_LOADERS);
    }

    // `haxe.ui.loaders.image.*`
    // The http loader fetches any URL and the file loader reads any path.
    Polymod.blacklistImport('haxe.ui.loaders.image.ImageLoader');
    Polymod.blacklistImport('haxe.ui.loaders.image.HttpImageLoader');
    Polymod.blacklistImport('haxe.ui.loaders.image.FileImageLoader');

    #if hxvlc
    // `hxvlc`
    // VLC opens any URL it is handed. Scripts must go through FunkinVideoSprite, which only loads local media.
    Polymod.addImportAlias('hxvlc.flixel.FlxVideoSprite', funkin.graphics.video.FunkinVideoSprite);
    Polymod.blacklistImport('hxvlc.flixel.FlxVideo');
    Polymod.blacklistImport('hxvlc.openfl.Video');
    Polymod.blacklistInstanceFields(hxvlc.openfl.Video, ['load', 'precache', 'loadFromSubItem', 'addSlave']);
    Polymod.blacklistInstanceFields(hxvlc.flixel.FlxVideoSprite, ['loadFromSubItem', 'addSlave']);
    #end

    // External classes for android that bridge to private JNI methods & callbacks
    Polymod.blacklistImport('funkin.external.android.CallbackUtil');
    Polymod.blacklistImport('funkin.external.android.DataFolderUtil');
    Polymod.blacklistImport('funkin.external.android.JNIUtil');

    // Blacklists accessing the interp for polymod hscript
    Polymod.blacklistInstanceFields(polymod.hscript._internal.PolymodScriptClass.PolymodScriptClass, ['_interp']);

    Polymod.blacklistDynamicFieldNames([
      'openURL',
      'registerDeclared',
      'setLoadOrder',
      'unpatchAll',
      'fromFile',
      'loadFromFile',
      'fromFiles',
      'loadFromFiles',
      'loadFromSubItem',
      'addSlave',
      'installDropped',
      'beginOneClick',
      'beginOneClickInstall',
      'resolveFlixelClasses',
      'classTypes',
      'unserialize',
      'getLibrary',
      'readObject',
      'clearData',
      'setLevelScore',
      'setSongScore',
      'applySongRank',
      '_interp'
    ]);
  }
}
