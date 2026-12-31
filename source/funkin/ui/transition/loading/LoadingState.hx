package funkin.ui.transition.loading;

import flixel.graphics.FlxGraphic;
import flixel.util.FlxColor;
import funkin.assets.cache.FunkinAssetCache;
import lime.app.Future;
import openfl.media.Sound;
import funkin.ui.transition.Transition.TransitionTarget;
import funkin.ui.transition.Transition.TransitionParams;
import lime.app.Promises;
//
// ~PATHS~
//
import funkin.assets.Assets as Assets;
import funkin.assets.Assets.AssetType;
import funkin.assets.Paths.AnimateAtlasAssetPathBuilder;
import funkin.assets.Paths.AssetPath;
import funkin.assets.Paths.MusicAssetPathBuilder;
import funkin.assets.paths.ValidatedPaths as Paths;
import funkin.ui.transition.Transition.TransitionParams;
import funkin.ui.transition.Transition.TransitionTarget;
import funkin.util.system.MemoryUtil;
import lime.app.Future;
import lime.app.Promises;
import openfl.media.Sound;

/**
 * Handles the main logic of loading requested assets asynchronously.
 * Only displays a black screen though. Add different appearances in child classes to keep code clean!
 */
@:nullSafety
@:allow(funkin.ui.transition.Transition)
class LoadingState extends MusicBeatSubState
{
  static final LIME:FlxColor = FlxColor.fromString('#32CD32') ?? FlxColor.GREEN; // Because apparently fromString is nullable -_-
  static final BLACK:FlxColor = FlxColor.BLACK;

  var target:TransitionTarget;
  var params:TransitionParams;
  var loadingStagesDone:Int = 0;

  public var currentProgress(default, null):Float = 0.0; // [0.0, 1.0]

  var completionStarted:Bool = false;
  var transitionCancelled:Bool = false;
  var previousPersistentUpdate:Bool = true;
  var previousPersistentDraw:Bool = true;
  var cancelParentUpdate:Bool = true;
  var pendingPostStatePurge:Null<Void->Void> = null;
  var threadBoostActive:Bool = false;

  public static function queryAssets(type:AssetType):Array<AssetPath>
  {
    switch (type)
    {
      default:
        return [];
    }
  }

  public function new(?color:FlxColor, target:TransitionTarget, params:TransitionParams)
  {
    // #if FEATURE_DEBUG_FUNCTIONS
    // super(color ?? LIME);
    // #else
    super(color ?? BLACK);
    // #end

    this.target = target;
    this.params = params;
  }

  override public function create():Void
  {
    funkin.util.mobile.DeviceSupport.setLoading(true);
    funkin.util.system.WindowProgress.start();
    previousPersistentUpdate = FlxG.state.persistentUpdate;
    previousPersistentDraw = FlxG.state.persistentDraw;

    super.create();

    startAssetLoading();

    // Prevent UI elements from the state below from being updated/drawn.
    if (cancelParentUpdate)
    {
      _parentState.persistentUpdate = false;
      if (this.bgColor == FlxColor.TRANSPARENT)
      {
        _parentState.persistentDraw = true;
      }
      else
      {
        _parentState.persistentDraw = false;
      }

      // Kill any camera flash from the previous state.
      FlxG.camera.stopFlash();
    }
  }

  override public function transitionIn():Void
  {
    super.transitionIn();

    if (hasTransIn)
    {
      persistentUpdate = true;
    }
  }

  function isSubState():Bool
  {
    switch (target)
    {
      case TransitionTarget.SubState(_):
        return true;
      default:
        return false;
    }
  }

  /**
   * Cancel this loading transition. Any asynchronous completion callback is ignored afterwards, and the state below is restored to its previous update and draw behavior.
   */
  public function cancelTransition():Void
  {
    if (transitionCancelled) return;

    transitionCancelled = true;

    if (pendingPostStatePurge != null)
    {
      FlxG.signals.postStateSwitch.remove(pendingPostStatePurge);
      pendingPostStatePurge = null;
    }

    FunkinAssetCache.instance.cancelPurgeCycle();
    releaseThreadBoost();

    FlxG.state.persistentUpdate = previousPersistentUpdate;
    FlxG.state.persistentDraw = previousPersistentDraw;

    close();
  }

  function releaseThreadBoost():Void
  {
    if (!threadBoostActive) return;
    threadBoostActive = false;
    funkin.util.tasks.TaskHandler.endLoadingBoost();
  }

  override public function destroy():Void
  {
    releaseThreadBoost();
    funkin.util.mobile.DeviceSupport.setLoading(false);
    funkin.util.system.WindowProgress.finish(false);
    if (!completionStarted && !transitionCancelled)
    {
      transitionCancelled = true;
      FunkinAssetCache.instance.cancelPurgeCycle();
    }

    super.destroy();
  }

  function startAssetLoading():Void
  {
    trace('[LOADING] Starting asset loading...');

    lime.addons.GcTuner.enterLoading();
    if (!threadBoostActive)
    {
      threadBoostActive = true;
      funkin.util.tasks.TaskHandler.beginLoadingBoost();
    }

    if (params?.shouldPurgeCache ?? true)
    {
      FunkinAssetCache.instance.preparePurgeCache();
    }

    loadPriorityAssets();
  }

  function loadPriorityAssets():Void
  {
    if (transitionCancelled) return;
    trace('[LOADING] Loading priority assets...');

    var onFinishedLoading:Void->Void = () ->
    {
      if (transitionCancelled) return;
      loadingStagesDone += 1;
      if (params.onPriorityAssetsLoaded != null)
      {
        params.onPriorityAssetsLoaded(this.onProgress, this.loadGraphics);
      }
      else
      {
        loadGraphics();
      }
    };

    if (params.priorityAssetQuery == null)
    {
      // Nothing to load!
      onFinishedLoading();
      return;
    }

    var assetsToLoad:Array<AssetPath> = [];

    @:privateAccess
    for (typeToLoad in Assets.ASSET_TYPES.filterNull())
    {
      assetsToLoad.append(params.priorityAssetQuery(typeToLoad));
    }

    if (assetsToLoad.length == 0)
    {
      // Nothing to load!
      onFinishedLoading();
      return;
    }

    // Final Future sounds badass ngl
    var finalFuture:Future<Array<Future<Bool>>> = Assets.cacheAll(assetsToLoad);

    finalFuture.onProgress(this.onProgress);
    finalFuture.onError(this.onError);
    finalFuture.onComplete((loadedAssets:Array<Future<Bool>>) ->
    {
      if (transitionCancelled) return;
      var success:Int = 0;
      var error:Int = 0;
      for (loadedAsset in loadedAssets)
      {
        if (!loadedAsset.isComplete)
        {
          trace('HUH? Asset loading is not complete...');
        }
        else if (loadedAsset.isError)
        {
          trace('[LOADING] Error loading asset: ${loadedAsset.error}');
          error++;
        }
        else
        {
          success++;
        }
      }

      trace('[LOADING] Finished loading $success/${success + error} priority assets.');

      onFinishedLoading();
    });
  }

  function loadGraphics():Void
  {
    loadMainAssets();
  }

  function queryAll(types:Array<AssetType>):Array<AssetPath>
  {
    final result:Array<AssetPath> = [];
    if (params.assetQuery == null) return result;
    for (type in types)
    {
      collect(params.assetQuery(type), result);
    }
    return Assets.uniquePaths(result);
  }

  static function collect(found:Dynamic, result:Array<AssetPath>):Void
  {
    if (Std.isOfType(found, AssetPath)) result.push(cast found);
    else if (Std.isOfType(found, String))
    {
      final parts:Array<String> = (found : String).split(':');
      final path:String = parts.pop() ?? '';
      if (path.length > 0) result.push(funkin.assets.Paths.file(haxe.io.Path.withoutExtension(path), haxe.io.Path.extension(path), false, parts[0]));
    }
    else if (Std.isOfType(found, Array)) for (item in (found : Array<Dynamic>)) collect(item, result);
  }

  function loadMainAssets():Void
  {
    if (transitionCancelled) return;

    final musicQuery:Array<AssetPath> = queryAll([MUSIC]);
    #if FEATURE_STREAMED_AUDIO
    final soundQuery:Array<AssetPath> = queryAll([SOUND]).filter(item -> !musicQuery.contains(item));
    final byteQuery:Array<AssetPath> = queryAll([VIDEO, CHART, STAGE, FONT, UNKNOWN]);
    byteQuery.appendUnique(musicQuery);
    #else
    final soundQuery:Array<AssetPath> = queryAll([SOUND]);
    soundQuery.appendUnique(musicQuery);
    final byteQuery:Array<AssetPath> = queryAll([VIDEO, CHART, STAGE, FONT, UNKNOWN]);
    #end

    final groups:Array<Array<AssetPath>> = [
      queryAll([IMAGE]),
      soundQuery,
      queryAll([TEXT, JSON, SHADER, SCRIPT, SCRIPTED_CLASS, XML]),
      byteQuery
    ];

    final totals:Array<Int> = [for (group in groups) group.length];
    final loaded:Array<Int> = [for (_ in groups) 0];
    var grandTotal:Int = 0;
    for (total in totals) grandTotal += total;

    if (grandTotal == 0)
    {
      finishMainAssets();
      return;
    }

    var pending:Int = 0;
    final starters:Array<Array<AssetPath>->Future<Array<Future<Bool>>>> = [
      paths -> Assets.cacheAllFlxGraphics(paths),
      paths -> Assets.cacheAllSounds(paths),
      paths -> Assets.cacheAllText(paths),
      paths -> Assets.cacheAllBytes(paths)
    ];

    final onGroupDone:Void->Void = () ->
    {
      pending--;
      if (pending == 0) finishMainAssets();
    };

    for (i in 0...groups.length)
    {
      if (groups[i].length == 0) continue;
      pending++;
    }

    for (i in 0...groups.length)
    {
      if (groups[i].length == 0) continue;
      final index:Int = i;
      final future:Future<Array<Future<Bool>>> = starters[index](groups[index]);
      future.onProgress((done:Int, _:Int) ->
      {
        if (transitionCancelled) return;
        loaded[index] = done;
        var sum:Int = 0;
        for (value in loaded) sum += value;
        onProgress(sum, grandTotal);
      });
      future.onError(this.onError);
      future.onComplete((_) ->
      {
        if (transitionCancelled) return;
        loaded[index] = totals[index];
        onGroupDone();
      });
    }
  }

  function finishMainAssets():Void
  {
    if (transitionCancelled) return;
    loadingStagesDone += 1;
    if (params.onAssetsLoaded != null)
    {
      params.onAssetsLoaded(this.onProgress, this.onFullyComplete);
    }
    else
    {
      this.onFullyComplete();
    }
  }

  function onProgress(loaded:Int, total:Int):Void
  {
    if (transitionCancelled) return;
    final numberOfStages:Int = 3;
    if (total <= 0) return;
    this.currentProgress = (loadingStagesDone / numberOfStages) + ((loaded / total) / numberOfStages);
    this.currentProgress = this.currentProgress.clamp(0.0, 1.0);
    funkin.util.system.WindowProgress.set(this.currentProgress);

  }

  function onError(error:Any):Void
  {
    if (transitionCancelled) return;
    trace('[LOADING] Error loading assets: ${error}');
  }

  /**
   * Purge only after a real state switch has completed.
   * SubState transitions do not get this treatment cuz the parent state remains alive and is expected to keep using its assets.
   */
  function schedulePostStatePurge():Void
  {
    if (!(params?.shouldPurgeCache ?? true)) return;
    if (pendingPostStatePurge != null) return;

    final purgeCallback:Void->Void = () ->
    {
      pendingPostStatePurge = null;

      if (transitionCancelled)
      {
        trace('[LOADING] Skipping deferred cache purge because the transition was cancelled.');
        return;
      }

      trace('[LOADING] State switch complete; purging cache now.');
      final FORCE_GC:Bool = true;
      FunkinAssetCache.instance.purgeCache(FORCE_GC);
      trace('[LOADING] Deferred cache purge complete.');
    };

    pendingPostStatePurge = purgeCallback;
    FlxG.signals.postStateSwitch.addOnce(purgeCallback);
  }

  function onFullyComplete():Void
  {
    if (transitionCancelled) return;
    if (completionStarted)
    {
      trace('[LOADING] Ignoring duplicate completion callback.');
      return;
    }
    completionStarted = true;
    releaseThreadBoost();
    funkin.util.system.WindowProgress.finish(true);

    trace('[LOADING] Loading process complete, preparing state transition.');

    if (params.shouldStopMusic && FlxG.sound.music != null)
    {
      FlxG.sound.music.destroy();
      @:nullSafety(Off) {
        FlxG.sound.music = null;
      }
    }

    switch (target)
    {
      case State(nextState):
        schedulePostStatePurge();
        FlxG.switchState(nextState);

      case SubState(targetSubState):
        if (params?.shouldPurgeCache ?? true)
        {
          trace('[LOADING] Skipping global cache purge for SubState transition; parent state remains alive.');
        }
        FlxG.state.persistentUpdate = previousPersistentUpdate;
        FlxG.state.persistentDraw = previousPersistentDraw;
        this.switchSubState(targetSubState.createInstance());

      default:
        throw 'No target state provided to LoadingState!';
    }
  }
}
