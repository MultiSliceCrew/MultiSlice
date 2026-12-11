package funkin.ui.story;

import flixel.addons.transition.FlxTransitionableState;
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.math.FlxMath;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import flixel.util.FlxStringUtil;
import funkin.audio.FunkinSound;
import funkin.data.story.level.LevelRegistry;
import funkin.data.song.SongRegistry;
import funkin.graphics.FunkinSprite;
import funkin.modding.events.ScriptEvent;
import funkin.modding.events.ScriptEventDispatcher;
import funkin.play.PlayStatePlaylist;
import funkin.play.song.Song;
import funkin.save.Save;
import funkin.save.Save.SaveScoreData;
import funkin.ui.mainmenu.MainMenuState;
import funkin.ui.MusicBeatState;
import funkin.ui.transition.Transition;
import funkin.util.SwipeUtil;
import funkin.util.TouchUtil;
import funkin.ui.FullScreenScaleMode;
import flixel.math.FlxPoint;
import flixel.util.FlxSpriteUtil;
import flixel.addons.display.FlxBackdrop;
import openfl.display.BitmapData;
import openfl.filters.ShaderFilter;
import funkin.graphics.shaders.GalaxyShader;
import funkin.graphics.shaders.UniverseWarpShader;
#if FEATURE_DISCORD_RPC
import funkin.api.discord.DiscordClient;
#end
// import funkin.assets.Assets as Paths;
import funkin.assets.Paths;
import funkin.assets.Assets;

/**
 * Handles the user interface for the Story Mode menu.
 */
@:nullSafety
class StoryMenuState extends MusicBeatState
{
  static final BACKGROUND_HEIGHT:Int = 400;

  var currentDifficultyId:String = Constants.DEFAULT_DIFFICULTY;
  var currentLevelId:String = Constants.DEFAULT_LEVEL;
  var currentLevel:Null<Level>;
  var isLevelUnlocked:Bool = true;
  var currentLevelTitle:Null<LevelTitle>;
  var highScore:Int = 42069420;
  var highScoreLerp:Int = 12345678;
  var exitingMenu:Bool = false;
  var selectedLevel:Bool = false;
  //
  // RENDER OBJECTS
  //

  /**
   * The title of the level at the top.
   */
  var levelTitleText:FlxText = new FlxText();

  /**
   * The score text at the top.
   */
  var scoreText:FlxText = new FlxText();

  /**
   * The list of songs on the left.
   */
  var tracklistText:FlxText = new FlxText();

  /**
   * The titles of the levels in the middle.
   */
  var levelTitles:FlxTypedGroup<LevelTitle> = new FlxTypedGroup<LevelTitle>();

  /**
   * The props in the center.
   */
  var levelProps:FlxTypedGroup<LevelProp> = new FlxTypedGroup<LevelProp>();

  /**
   * The background behind the props.
   */
  var levelBackground:FunkinSprite = new FunkinSprite();

  /**
   * The left arrow of the difficulty selector.
   */
  var leftDifficultyArrow:FunkinSprite = new FunkinSprite();

  /**
   * The right arrow of the difficulty selector.
   */
  var rightDifficultyArrow:FunkinSprite = new FunkinSprite();

  /**
   * The text of the difficulty selector.
   */
  var difficultySprite:Null<FunkinSprite> = new FunkinSprite();

  /**
   * List of available level IDs.
   */
  var levelList:Array<String> = getLevelList();

  var difficultySprites:Map<String, FunkinSprite> = [];

  var difficultyBaseX:Map<String, Float> = [];

  var difficultyDirection:Int = 0;

  var tracklistBaseY:Float = 0;

  var levelTitleBaseY:Float = 10;

  static final TOP_HEIGHT:Int = 46;
  static final NOTCH_DEPTH:Int = 96;
  static final NOTCH_HALF:Int = 300;
  static final CONSOLE_TOP:Int = 470;
  static final SCREEN_HALF:Int = 280;
  static var COLOR_CONSOLE:FlxColor = 0xFF2A2840;
  static var COLOR_EDGE:FlxColor = 0xFF4B4870;
  static var COLOR_PLATE:FlxColor = 0xFF3D3A5C;
  static var COLOR_SCREEN:FlxColor = 0xFF15141F;
  static var COLOR_TRACKS:FlxColor = 0xFFE55777;
  static var COLOR_LABEL:FlxColor = 0xFFB8B5D6;
  static var COLOR_COUNTER:FlxColor = 0xFF8A87AD;
  static var TRACKS_LABEL:String = 'TRACKS:';
  static var COLOR_GLOW:FlxColor = 0xFFC77DFF;
  static var CONSOLE_ALPHA:Float = 0.78;
  static var SIMPLE_BACKGROUND_ALPHA:Float = 0.32;
  static var USE_GALAXY:Bool = true;
  static var USE_WARP:Bool = true;

  static function loadMenuData():Void
  {
    final menu:Dynamic = funkin.data.menu.MenuData.get('story-menu');
    COLOR_CONSOLE = funkin.data.menu.MenuData.color(menu, 'consoleColor', 0xFF2A2840);
    COLOR_EDGE = funkin.data.menu.MenuData.color(menu, 'edgeColor', 0xFF4B4870);
    COLOR_PLATE = funkin.data.menu.MenuData.color(menu, 'plateColor', 0xFF3D3A5C);
    COLOR_SCREEN = funkin.data.menu.MenuData.color(menu, 'screenColor', 0xFF15141F);
    COLOR_TRACKS = funkin.data.menu.MenuData.color(menu, 'tracksColor', 0xFFE55777);
    COLOR_LABEL = funkin.data.menu.MenuData.color(menu, 'labelColor', 0xFFB8B5D6);
    COLOR_COUNTER = funkin.data.menu.MenuData.color(menu, 'counterColor', 0xFF8A87AD);
    TRACKS_LABEL = funkin.data.menu.MenuData.string(menu, 'tracksLabel', 'TRACKS:');
    COLOR_GLOW = funkin.data.menu.MenuData.color(menu, 'glowColor', 0xFFC77DFF);
    USE_GALAXY = funkin.data.menu.MenuData.bool(menu, 'galaxy', true);
    CONSOLE_ALPHA = USE_GALAXY ? funkin.data.menu.MenuData.float(menu, 'consoleAlpha', 0.78) : 1;
    SIMPLE_BACKGROUND_ALPHA = USE_GALAXY ? funkin.data.menu.MenuData.float(menu, 'backgroundAlpha', 0.32) : 1;
    USE_WARP = funkin.data.menu.MenuData.bool(menu, 'warpTransition', true);
  }
  static final TITLE_BOX_W:Float = 380;
  static final TITLE_BOX_H:Float = 120;

  var weekPattern:Null<FlxBackdrop> = null;
  var galaxy:Null<GalaxyShader> = null;
  var galaxySprite:Null<FunkinSprite> = null;
  var neonSprites:Array<FunkinSprite> = [];
  var neonPulse:Float = 0;
  var warp:Null<UniverseWarpShader> = null;
  var warpTween:Null<FlxTween> = null;
  var weekUpArrow:FunkinSprite = new FunkinSprite();
  var weekDownArrow:FunkinSprite = new FunkinSprite();
  var weekCounterText:FlxText = new FlxText();
  var highScoreLabel:FlxText = new FlxText();
  var titleCenterX:Float = 0;
  var titleCenterY:Float = 0;
  var difficultyCenterX:Float = 0;
  var difficultyCenterY:Float = 0;
  var levelChangeDirection:Int = 0;
  var titleTextSize:Int = 40;

  static var rememberedLevelId:Null<String> = null;
  static var rememberedDifficulty:Null<String> = Constants.DEFAULT_DIFFICULTY;

  /**
   * Return a list of all AssetPaths that this state depends on to load.
   * @param type The type of AssetPath to return a list of paths for.
   */
  public static function queryAssets(type:AssetType):Array<AssetPath>
  {
    var results:Array<AssetPath> = [];

    // Tally the assets needed by each Story Level.
    var levelAssets:Array<AssetPath> = LevelRegistry.instance.queryAllAssets(type).filterNull();
    results.appendUnique(levelAssets);

    switch (type)
    {
      case IMAGE:
        var defaultDifficultySprites:Array<AssetPath> = Constants.DEFAULT_DIFFICULTY_LIST.map((diff) ->
        {
          return Paths.image('ui/story-mode/difficulties/$diff').orNull();
        }).filterNull();

        results.appendUnique([
          Paths.image('ui/backspace'),
          Paths.image('ui/story-mode/arrows'),
          Paths.image('ui/story-mode/lock')
        ]);
        results.appendUnique(defaultDifficultySprites);

      case XML:
        var defaultDifficultySprites:Array<AssetPath> = Constants.DEFAULT_DIFFICULTY_LIST.map((diff) ->
        {
          return Paths.xml('ui/story-mode/difficulties/$diff', false).orNull();
        }).filterNull();

        results.appendUnique([
          Paths.xml('ui/backspace'),
          Paths.xml('ui/story-mode/arrows')
        ]);
        results.appendUnique(defaultDifficultySprites);

      default:
        // Nothing
    }

    return results;
  }

  public function new()
  {
    super();
  }

  public static function getLevelList():Array<String>
  {
    var levelList = LevelRegistry.instance.listSortedLevelIds();
    levelList = levelList.filter((id) ->
    {
      var levelData = LevelRegistry.instance.fetchEntry(id);
      if (levelData == null) return false;

      return levelData.isVisible();
    });
    if (levelList.length == 0) levelList = ['tutorial']; // Make sure there's at least one level to display.

    return levelList;
  }

  override function create():Void
  {
    super.create();

    currentLevel = LevelRegistry.instance.fetchEntry(Constants.DEFAULT_LEVEL) ?? LevelRegistry.instance.fetchEntry(levelList[0]);
    if (currentLevel == null)
    {
      throw 'Could not find any level';
    }

    currentLevelTitle = new LevelTitle(0, 0, currentLevel);

    difficultySprites = new Map<String, FunkinSprite>();

    transIn = FlxTransitionableState.defaultTransIn;
    transOut = FlxTransitionableState.defaultTransOut;

    loadMenuData();
    playMenuMusic();

    persistentUpdate = persistentDraw = true;

    rememberSelection();

    updateData();

    levelTitles.zIndex = 1300;
    add(levelTitles);

    buildGalaxy();
    updateBackground();
    buildPattern();
    buildConsole();

    levelProps.zIndex = 1000;
    add(levelProps);

    updateProps();

    final edge:Float = Math.max(FullScreenScaleMode.gameNotchSize.x, 24);
    final centerX:Float = FlxG.width / 2;

    tracklistText.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), 26, FlxColor.WHITE, LEFT);
    tracklistText.fieldWidth = 280;
    tracklistText.x = edge + 30;
    tracklistText.y = 548;
    tracklistText.text = 'Tracks';
    tracklistText.zIndex = 1300;
    tracklistBaseY = tracklistText.y;
    add(tracklistText);

    levelTitleText.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), 40, FlxColor.WHITE, CENTER);
    levelTitleText.fieldWidth = NOTCH_HALF * 2 - 140;
    levelTitleText.x = centerX - levelTitleText.fieldWidth / 2;
    levelTitleText.y = levelTitleBaseY = 22;
    levelTitleText.text = 'LEVEL 1';
    levelTitleText.zIndex = 1300;
    add(levelTitleText);

    final scoreLeft:Float = FlxG.width - edge - 340;
    highScoreLabel.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), 22, COLOR_LABEL, CENTER);
    highScoreLabel.fieldWidth = 320;
    highScoreLabel.x = scoreLeft + 10;
    highScoreLabel.y = 500;
    highScoreLabel.text = funkin.data.menu.MenuData.string(funkin.data.menu.MenuData.get('story-menu'), 'highScoreLabel', 'HIGH SCORE');
    highScoreLabel.zIndex = 1300;
    add(highScoreLabel);

    scoreText.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), 36, FlxColor.WHITE, CENTER);
    scoreText.fieldWidth = 320;
    scoreText.x = scoreLeft + 10;
    scoreText.y = 530;
    scoreText.text = '0';
    scoreText.zIndex = 1300;
    add(scoreText);

    titleCenterX = centerX - 40;
    titleCenterY = 612;

    buildLevelTitles();

    weekUpArrow.frames = Paths.getSparrowAtlas('ui/story-mode/arrows');
    weekUpArrow.animation.addByPrefix('idle', 'rightIdle0');
    weekUpArrow.animation.addByPrefix('press', 'rightConfirm0');
    weekUpArrow.animation.play('idle');
    weekUpArrow.angle = -90;
    weekUpArrow.x = centerX + SCREEN_HALF - 95 - weekUpArrow.width / 2;
    weekUpArrow.y = 548 - weekUpArrow.height / 2;
    weekUpArrow.zIndex = 1300;
    add(weekUpArrow);

    weekDownArrow.frames = weekUpArrow.frames;
    weekDownArrow.animation.addByPrefix('idle', 'rightIdle0');
    weekDownArrow.animation.addByPrefix('press', 'rightConfirm0');
    weekDownArrow.animation.play('idle');
    weekDownArrow.angle = 90;
    weekDownArrow.x = weekUpArrow.x;
    weekDownArrow.y = 676 - weekDownArrow.height / 2;
    weekDownArrow.zIndex = 1300;
    add(weekDownArrow);

    weekCounterText.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), 18, COLOR_COUNTER, LEFT);
    weekCounterText.x = centerX - SCREEN_HALF + 28;
    weekCounterText.y = 678;
    weekCounterText.zIndex = 1300;
    add(weekCounterText);

    difficultyCenterX = FlxG.width - edge - 170;
    difficultyCenterY = 660;

    leftDifficultyArrow.frames = Paths.getSparrowAtlas('ui/story-mode/arrows');
    leftDifficultyArrow.animation.addByPrefix('idle', 'leftIdle0');
    leftDifficultyArrow.animation.addByPrefix('press', 'leftConfirm0');
    leftDifficultyArrow.animation.play('idle');
    leftDifficultyArrow.x = difficultyCenterX - 164;
    leftDifficultyArrow.y = difficultyCenterY - leftDifficultyArrow.height / 2;
    leftDifficultyArrow.zIndex = 1300;
    add(leftDifficultyArrow);

    rightDifficultyArrow.frames = leftDifficultyArrow.frames;
    rightDifficultyArrow.animation.addByPrefix('idle', 'rightIdle0');
    rightDifficultyArrow.animation.addByPrefix('press', 'rightConfirm0');
    rightDifficultyArrow.animation.play('idle');
    rightDifficultyArrow.x = difficultyCenterX + 164 - rightDifficultyArrow.width;
    rightDifficultyArrow.y = leftDifficultyArrow.y;
    rightDifficultyArrow.zIndex = 1300;
    add(rightDifficultyArrow);

    buildDifficultySprite(Constants.DEFAULT_DIFFICULTY);
    buildDifficultySprite();

    if (difficultySprite != null) add(difficultySprite);

    updateText();
    changeDifficulty();
    changeLevel();
    refresh();

    #if FEATURE_DISCORD_RPC
    // Updating Discord Rich Presence
    DiscordClient.instance.setPresence({
      state: 'In the Menus',
      details: null
    });
    #end

    #if FEATURE_TOUCH_CONTROLS
    addBackButton(Math.max(FullScreenScaleMode.gameNotchSize.x, 20), TOP_HEIGHT + 10, FlxColor.WHITE, goBack, 0.7);
    #end

    #if FEATURE_TOUCH_CONTROLS
    FlxG.touches.swipeThreshold.y = 100;
    #end
  }

  function rememberSelection():Void
  {
    if (rememberedLevelId != null)
    {
      final levelList:Array<String> = LevelRegistry.instance.listEntryIds();
      if (!levelList.contains(rememberedLevelId))
      {
        rememberedLevelId = null;
        rememberedDifficulty = null;

        return;
      }
      else
      {
        currentLevelId = rememberedLevelId;
      }
    }

    if (rememberedDifficulty != null) currentDifficultyId = rememberedDifficulty;
  }

  function playMenuMusic():Void
  {
    FunkinSound.playMusic(funkin.data.menu.MenuData.string(funkin.data.menu.MenuData.get('story-menu'), 'music', 'ui/main-menu/freaky-menu/freaky-menu'), {
      overrideExisting: true,
      restartTrack: false,
      // Continue playing this music between states, until a different music track gets played.
      persist: true
    });
  }

  function updateData():Void
  {
    var newLevel:Null<Level> = LevelRegistry.instance.fetchEntry(currentLevelId);
    if (newLevel == null) throw 'Could not fetch data for level: ${currentLevelId}';
    currentLevel = newLevel;

    isLevelUnlocked = currentLevel == null ? false : currentLevel.isUnlocked();
  }

  function buildDifficultySprite(?diff:String):Void
  {
    diff ??= currentDifficultyId;
    if (diff == null) throw 'Tried to build difficulty sprite for null!';

    if (difficultySprite != null) remove(difficultySprite);
    difficultySprite = difficultySprites.get(diff);
    if (difficultySprite == null)
    {
      difficultySprite = new FunkinSprite();

      final storyPath = Paths.image('ui/story-mode/difficulties/${diff}', false);
      final found = storyPath.exists() ? storyPath : funkin.ui.freeplay.components.DifficultySprite.findAsset(diff);
      if (found != null && found.withAssetType(XML).exists())
      {
        difficultySprite.frames = Assets.getSparrowAtlas(found);
        difficultySprite.animation.addByPrefix('idle', 'idle0', 24, true);
        if (Preferences.flashingLights && difficultySprite.animation.getByName('idle') != null) difficultySprite.animation.play('idle');
      }
      else if (found != null)
      {
        difficultySprite.loadGraphic(found.toFlxGraphicAsset());
      }
      else
      {
        final label:flixel.text.FlxText = new flixel.text.FlxText(0, 0, 0, diff.toUpperCase(), 64);
        label.setFormat(Paths.font('ui/fonts/VCR OSD Mono'), 64, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
        label.borderSize = 4;
        label.drawFrame(true);
        difficultySprite.loadGraphic(label.pixels.clone());
        label.destroy();
      }

      final fit:Float = Math.min(1, Math.min(190 / Math.max(1, difficultySprite.frameWidth), 76 / Math.max(1, difficultySprite.frameHeight)));
      difficultySprite.scale.set(fit, fit);
      difficultySprite.updateHitbox();
      difficultySprite.zIndex = 1300;
      difficultySprites.set(diff, difficultySprite);
      difficultyBaseX.set(diff, difficultyCenterX - difficultySprite.width / 2);
    }
    final baseX:Float = difficultyBaseX.get(diff) ?? difficultySprite.x;
    final targetY:Float = difficultyCenterY - difficultySprite.height / 2;
    FlxTween.cancelTweensOf(difficultySprite);
    difficultySprite.alpha = 0;
    difficultySprite.x = baseX + difficultyDirection * 28;
    difficultySprite.y = targetY + (difficultyDirection == 0 ? -15 : 0);
    FlxTween.tween(difficultySprite, {
      x: baseX,
      y: targetY,
      alpha: 1
    }, difficultyDirection == 0 ? 0.07 : 0.16, {ease: FlxEase.quartOut});

    add(difficultySprite);
    refresh();
  }

  function panel(x:Float, y:Float, width:Float, height:Float, fill:FlxColor, edge:FlxColor, radius:Float, zIndex:Int):FunkinSprite
  {
    final sprite:FunkinSprite = new FunkinSprite(x - 4, y - 4);
    sprite.makeGraphic(Std.int(width + 8), Std.int(height + 8), FlxColor.TRANSPARENT, true);
    var body:FlxColor = fill;
    if (USE_GALAXY) body.alphaFloat = Math.min(1, CONSOLE_ALPHA + 0.1);
    FlxSpriteUtil.drawRoundRect(sprite, 4, 4, width, height, radius, radius, body, {thickness: 6, color: edge});
    sprite.zIndex = zIndex;
    add(sprite);
    if (USE_GALAXY) neonRoundRect(x, y, width, height, radius, zIndex + 1);
    return sprite;
  }

  function buildConsole():Void
  {
    final width:Float = FlxG.width;
    final height:Float = FlxG.height;
    final centerX:Float = width / 2;
    final edge:Float = Math.max(FullScreenScaleMode.gameNotchSize.x, 24);

    final top:FunkinSprite = new FunkinSprite();
    top.makeGraphic(Std.int(width), NOTCH_DEPTH + 8, FlxColor.TRANSPARENT, true);
    FlxSpriteUtil.drawPolygon(top, [
      FlxPoint.get(0, 0),
      FlxPoint.get(width, 0),
      FlxPoint.get(width, TOP_HEIGHT),
      FlxPoint.get(centerX + NOTCH_HALF, TOP_HEIGHT),
      FlxPoint.get(centerX + NOTCH_HALF - 48, NOTCH_DEPTH),
      FlxPoint.get(centerX - NOTCH_HALF + 48, NOTCH_DEPTH),
      FlxPoint.get(centerX - NOTCH_HALF, TOP_HEIGHT),
      FlxPoint.get(0, TOP_HEIGHT)
    ], USE_GALAXY ? FlxColor.fromRGBFloat(0.04, 0.015, 0.09, Math.min(1, CONSOLE_ALPHA + 0.12)) : FlxColor.BLACK);
    top.zIndex = 1250;
    add(top);
    if (USE_GALAXY)
    {
      neonPolyline([
        FlxPoint.get(0, TOP_HEIGHT),
        FlxPoint.get(centerX - NOTCH_HALF, TOP_HEIGHT),
        FlxPoint.get(centerX - NOTCH_HALF + 48, NOTCH_DEPTH),
        FlxPoint.get(centerX + NOTCH_HALF - 48, NOTCH_DEPTH),
        FlxPoint.get(centerX + NOTCH_HALF, TOP_HEIGHT),
        FlxPoint.get(width, TOP_HEIGHT)
      ], 0, 0, Std.int(width), NOTCH_DEPTH + 12, 1260);
    }

    final console:FunkinSprite = new FunkinSprite(0, CONSOLE_TOP - 40);
    console.makeGraphic(Std.int(width), Std.int(height - CONSOLE_TOP + 40), FlxColor.TRANSPARENT, true);
    final rise:Float = 40;
    FlxSpriteUtil.drawPolygon(console, [
      FlxPoint.get(0, rise + 40),
      FlxPoint.get(centerX - SCREEN_HALF - 80, rise + 20),
      FlxPoint.get(centerX - SCREEN_HALF - 20, 6),
      FlxPoint.get(centerX + SCREEN_HALF + 20, 6),
      FlxPoint.get(centerX + SCREEN_HALF + 80, rise + 20),
      FlxPoint.get(width, rise + 40),
      FlxPoint.get(width, height),
      FlxPoint.get(0, height)
    ], consoleFill(), {thickness: 8, color: COLOR_EDGE});
    console.zIndex = 1100;
    add(console);
    if (USE_GALAXY)
    {
      neonPolyline([
        FlxPoint.get(0, rise + 40),
        FlxPoint.get(centerX - SCREEN_HALF - 80, rise + 20),
        FlxPoint.get(centerX - SCREEN_HALF - 20, 6),
        FlxPoint.get(centerX + SCREEN_HALF + 20, 6),
        FlxPoint.get(centerX + SCREEN_HALF + 80, rise + 20),
        FlxPoint.get(width, rise + 40)
      ], 0, CONSOLE_TOP - 40, Std.int(width), Std.int(rise + 60), 1101);
    }

    panel(edge + 14, 534, 310, 168, COLOR_PLATE, COLOR_EDGE, 26, 1150);
    panel(centerX - SCREEN_HALF, 500, SCREEN_HALF * 2, 206, COLOR_SCREEN, COLOR_EDGE, 34, 1150);
    panel(FlxG.width - edge - 340, 488, 340, 98, COLOR_SCREEN, COLOR_EDGE, 22, 1150);
    panel(FlxG.width - edge - 340, 606, 340, 104, COLOR_PLATE, COLOR_EDGE, 26, 1150);
  }

  function consoleFill():FlxColor
  {
    var fill:FlxColor = COLOR_CONSOLE;
    if (USE_GALAXY) fill.alphaFloat = CONSOLE_ALPHA;
    return fill;
  }

  function buildGalaxy():Void
  {
    if (!USE_GALAXY) return;
    final space:FunkinSprite = new FunkinSprite();
    space.makeGraphic(FlxG.width, FlxG.height, FlxColor.WHITE, false, 'story-galaxy');
    space.scrollFactor.set();
    galaxy = new GalaxyShader(space.width, space.height);
    space.shader = galaxy;
    space.zIndex = 50;
    galaxySprite = space;
    add(space);
  }

  function neonPolyline(points:Array<FlxPoint>, x:Float, y:Float, width:Int, height:Int, zIndex:Int):Void
  {
    final glow:FunkinSprite = new FunkinSprite(x, y);
    glow.makeGraphic(width, height, FlxColor.TRANSPARENT, true);
    final local:Array<FlxPoint> = [for (p in points) FlxPoint.get(p.x - x, p.y - y)];
    for (layer in [{t: 18.0, a: 0.12}, {t: 10.0, a: 0.25}, {t: 4.0, a: 0.9}])
    {
      var color:FlxColor = layer.t < 5 ? FlxColor.interpolate(COLOR_GLOW, FlxColor.WHITE, 0.35) : COLOR_GLOW;
      color.alphaFloat = layer.a;
      for (i in 0...local.length - 1)
        FlxSpriteUtil.drawLine(glow, local[i].x, local[i].y, local[i + 1].x, local[i + 1].y, {thickness: layer.t, color: color});
    }
    for (p in points) p.put();
    for (p in local) p.put();
    glow.zIndex = zIndex;
    glow.blend = openfl.display.BlendMode.ADD;
    neonSprites.push(glow);
    add(glow);
  }

  function neonRoundRect(x:Float, y:Float, width:Float, height:Float, radius:Float, zIndex:Int):Void
  {
    final pad:Int = 12;
    final glow:FunkinSprite = new FunkinSprite(x - pad, y - pad);
    glow.makeGraphic(Std.int(width + pad * 2), Std.int(height + pad * 2), FlxColor.TRANSPARENT, true);
    for (layer in [{t: 14.0, a: 0.12}, {t: 8.0, a: 0.22}, {t: 3.0, a: 0.85}])
    {
      var color:FlxColor = layer.t < 5 ? FlxColor.interpolate(COLOR_GLOW, FlxColor.WHITE, 0.35) : COLOR_GLOW;
      color.alphaFloat = layer.a;
      FlxSpriteUtil.drawRoundRect(glow, pad, pad, width, height, radius, radius, FlxColor.TRANSPARENT, {thickness: layer.t, color: color});
    }
    glow.zIndex = zIndex;
    glow.blend = openfl.display.BlendMode.ADD;
    neonSprites.push(glow);
    add(glow);
  }

  function backgroundAlphaFor(level:Null<Level>):Float
  {
    return (level?.isBackgroundSimple() ?? true) ? SIMPLE_BACKGROUND_ALPHA : 1.0;
  }

  function updateGalaxy(elapsed:Float):Void
  {
    galaxy?.update(elapsed * (1 + (warp?.progress ?? 0) * 6));
    warp?.update(elapsed);
    if (neonPulse > 0) neonPulse = Math.max(0, neonPulse - elapsed * 2.2);
    final flicker:Float = 0.82 + neonPulse * 0.18 + Math.sin(FlxG.game.ticks / 1000 * 2.4) * 0.04;
    for (sprite in neonSprites) sprite.alpha = flicker;
  }

  function startWarp(duration:Float):Void
  {
    if (!USE_WARP || !USE_GALAXY) return;
    final shader:UniverseWarpShader = new UniverseWarpShader(FlxG.width, FlxG.height);
    warp = shader;
    shader.setCenter(titleCenterX / FlxG.width, titleCenterY / FlxG.height);
    FlxG.camera.filters = [new ShaderFilter(shader)];
    warpTween = FlxTween.num(0, 0.62, duration, {ease: FlxEase.quadIn}, v -> shader.progress = v);
  }

  function finishWarp(duration:Float):Void
  {
    final shader:Null<UniverseWarpShader> = warp;
    if (shader == null) return;
    warpTween?.cancel();
    warpTween = FlxTween.num(shader.progress, 1, duration, {ease: FlxEase.quadIn}, v -> shader.progress = v);
  }

  override function destroy():Void
  {
    warpTween?.cancel();
    if (warp != null) FlxG.camera.filters = null;
    warp = null;
    super.destroy();
  }

  function buildPattern():Void
  {
    final menu:Dynamic = funkin.data.menu.MenuData.get('story-menu');
    if (!funkin.data.menu.MenuData.bool(menu, 'pattern', true)) return;
    final size:Int = 160;
    final bitmap:BitmapData = new BitmapData(size, size, true, FlxColor.TRANSPARENT);
    for (y in 0...size)
      for (x in 0...size)
        if (((x + y) % 80) < 26) bitmap.setPixel32(x, y, 0xFF000000);
    weekPattern = new FlxBackdrop(bitmap);
    weekPattern.alpha = funkin.data.menu.MenuData.float(menu, 'patternAlpha', 0.08);
    weekPattern.velocity.set(24, 12);
    weekPattern.zIndex = 110;
    add(weekPattern);
  }

  function buildLevelTitles():Void
  {
    levelTitles.clear();

    for (levelIndex in 0...levelList.length)
    {
      var levelId:String = levelList[levelIndex];
      var level:Null<Level> = LevelRegistry.instance.fetchEntry(levelId);
      if (level == null || !level.isVisible()) continue;

      var levelTitleItem:LevelTitle = new LevelTitle(0, 0, level);
      levelTitleItem.fitInto(TITLE_BOX_W, TITLE_BOX_H);
      levelTitleItem.x = titleCenterX - levelTitleItem.width / 2;
      levelTitleItem.y = titleCenterY - levelTitleItem.height / 2;
      levelTitleItem.targetY = levelTitleItem.y;
      levelTitleItem.alpha = 0;
      levelTitleItem.targetAlpha = 0;
      levelTitles.add(levelTitleItem);
    }
  }

  override function update(elapsed:Float):Void
  {
    Conductor.instance.update();

    highScoreLerp = Std.int(FlxMath.smoothApproach(highScoreLerp, highScore, elapsed, 0.307, 1));

    scoreText.text = Translations.formatScore(highScoreLerp);

    final title:String = currentLevel?.getTitle() ?? 'Unknown';
    if (levelTitleText.text != title)
    {
      titleTextSize = title.length > 22 ? 28 : (title.length > 16 ? 34 : 40);
      levelTitleText.size = titleTextSize;
      levelTitleText.text = title;
      levelTitleText.y = titleTextY();
    }

    handleKeyPresses();
    updateGalaxy(elapsed);

    if ((FlxG.sound.music?.volume ?? 1.0) < 0.8)
    {
      FlxG.sound.music.volume += 0.5 * elapsed;
    }

    super.update(elapsed);
  }

  function handleKeyPresses():Void
  {
    if (!exitingMenu)
    {
      if (!selectedLevel)
      {
        if (controls.UI_UP_P || SwipeUtil.swipeUp)
        {
          punchArrow(weekUpArrow);
          changeLevel(-1);
          changeDifficulty(0);
        }

        if (controls.UI_DOWN_P || SwipeUtil.swipeDown)
        {
          punchArrow(weekDownArrow);
          changeLevel(1);
          changeDifficulty(0);
        }

        if (controls.FREEPLAY_JUMP_TO_TOP)
        {
          changeLevel(levelList.length);
          changeDifficulty(0);
        }

        if (controls.FREEPLAY_JUMP_TO_BOTTOM)
        {
          changeLevel(-levelList.length);
          changeDifficulty(0);
        }

        var wheelAmount:Int = funkin.util.MouseUtil.wheelSteps();

        if (wheelAmount != 0)
        {
          changeLevel(-wheelAmount);
        }

        // TODO: Querying UI_RIGHT_P (justPressed) after UI_RIGHT always returns false. Fix it!
        if (controls.UI_RIGHT_P
          #if FEATURE_TOUCH_CONTROLS
          || (SwipeUtil.swipeRight && TouchUtil.touch != null && TouchUtil.touch.deltaViewY < 10 && TouchUtil.touch.deltaViewY > -10)
          || (TouchUtil.pressAction(rightDifficultyArrow, null, false))
          #end)
        {
          #if FEATURE_TOUCH_CONTROLS
          @:privateAccess
          if (TouchUtil.touch != null && !TouchUtil.pressAction(rightDifficultyArrow, null, false)) TouchUtil.touch._startY = TouchUtil.touch.viewY;
          #end
          punchArrow(rightDifficultyArrow);
          changeDifficulty(1);
        }

        if (controls.UI_LEFT_P
          #if FEATURE_TOUCH_CONTROLS
          || (SwipeUtil.swipeLeft && TouchUtil.touch != null && TouchUtil.touch.deltaViewY < 10 && TouchUtil.touch.deltaViewY > -10)
          || (TouchUtil.pressAction(leftDifficultyArrow, null, false))
          #end)
        {
          #if FEATURE_TOUCH_CONTROLS
          @:privateAccess
          if (TouchUtil.touch != null && !TouchUtil.pressAction(leftDifficultyArrow, null, false)) TouchUtil.touch._startY = TouchUtil.touch.viewY;
          #end
          punchArrow(leftDifficultyArrow);
          changeDifficulty(-1);
        }

        weekUpArrow.animation.play(controls.UI_UP #if FEATURE_TOUCH_CONTROLS || TouchUtil.overlaps(weekUpArrow) #end ? 'press' : 'idle');
        weekDownArrow.animation.play(controls.UI_DOWN #if FEATURE_TOUCH_CONTROLS || TouchUtil.overlaps(weekDownArrow) #end ? 'press' : 'idle');

        if (controls.UI_RIGHT #if FEATURE_TOUCH_CONTROLS || TouchUtil.overlaps(rightDifficultyArrow) #end)
        {
          rightDifficultyArrow.animation.play('press');
        }
        else
        {
          rightDifficultyArrow.animation.play('idle');
        }

        if (controls.UI_LEFT #if FEATURE_TOUCH_CONTROLS || TouchUtil.overlaps(leftDifficultyArrow) #end)
        {
          leftDifficultyArrow.animation.play('press');
        }
        else
        {
          leftDifficultyArrow.animation.play('idle');
        }
      }

      if (controls.ACCEPT_P)
      {
        selectLevel();
      }

      #if FEATURE_TOUCH_CONTROLS
      @:nullSafety(Off)
      if (!selectedLevel && TouchUtil.justReleased && !SwipeUtil.justSwipedAny)
      {
        if (TouchUtil.pressAction(weekUpArrow, null, false))
        {
          punchArrow(weekUpArrow);
          changeLevel(-1);
          changeDifficulty(0);
        }
        else if (TouchUtil.pressAction(weekDownArrow, null, false))
        {
          punchArrow(weekDownArrow);
          changeLevel(1);
          changeDifficulty(0);
        }
        else if (currentLevelTitle != null && TouchUtil.pressAction(currentLevelTitle, null, false))
        {
          selectLevel();
        }
      }
      #end
    }

    #if (desktop && !FEATURE_TOUCH_CONTROLS)
    if (!exitingMenu && !selectedLevel && FlxG.mouse.justPressed)
    {
      if (FlxG.mouse.overlaps(weekUpArrow))
      {
        punchArrow(weekUpArrow);
        changeLevel(-1);
        changeDifficulty(0);
      }
      else if (FlxG.mouse.overlaps(weekDownArrow))
      {
        punchArrow(weekDownArrow);
        changeLevel(1);
        changeDifficulty(0);
      }
      else if (FlxG.mouse.overlaps(leftDifficultyArrow) && leftDifficultyArrow.visible)
      {
        punchArrow(leftDifficultyArrow);
        changeDifficulty(-1);
      }
      else if (FlxG.mouse.overlaps(rightDifficultyArrow) && rightDifficultyArrow.visible)
      {
        punchArrow(rightDifficultyArrow);
        changeDifficulty(1);
      }
      else if (currentLevelTitle != null && FlxG.mouse.overlaps(currentLevelTitle))
      {
        selectLevel();
      }
    }
    #end

    if (controls.BACK_P) goBack();
  }

  override public function beatHit():Bool
  {
    if (!super.beatHit()) return false;
    if (galaxy != null) galaxy.pulse = Conductor.instance.currentBeat % 4 == 0 ? 1 : 0.5;
    if (Conductor.instance.currentBeat % 2 == 0) neonPulse = 1;
    if (!selectedLevel && currentLevelTitle != null && Conductor.instance.currentBeat % 2 == 0) currentLevelTitle.pulse(0.035);
    return true;
  }

  function punchArrow(arrow:FunkinSprite):Void
  {
    FlxTween.cancelTweensOf(arrow.scale);
    arrow.scale.set(0.82, 0.82);
    FlxTween.tween(arrow.scale, {x: 1, y: 1}, 0.18, {ease: FlxEase.backOut});
  }

  /**
   * Changes the selected level.
   * @param change +1 (down), -1 (up)
   */
  function changeLevel(change:Int = 0):Void
  {
    var currentIndex:Int = levelList.indexOf(currentLevelId);
    var prevIndex:Int = currentIndex;

    currentIndex += change;

    #if FEATURE_TOUCH_CONTROLS
    // Dont wrap around w/ touch.
    if (currentIndex < 0) currentIndex = 0;
    if (currentIndex >= levelList.length) currentIndex = levelList.length - 1;
    #else
    // Wrap around
    if (currentIndex < 0) currentIndex = levelList.length - 1;
    if (currentIndex >= levelList.length) currentIndex = 0;
    #end

    var previousLevelId:String = currentLevelId;
    currentLevelId = levelList[currentIndex];
    rememberedLevelId = currentLevelId;

    updateData();

    levelChangeDirection = currentIndex > prevIndex ? 1 : (currentIndex < prevIndex ? -1 : 0);
    for (index in 0...levelTitles.members.length)
    {
      var item:LevelTitle = levelTitles.members[index];
      if (index == currentIndex)
      {
        currentLevelTitle = item;
        item.targetAlpha = item.level.isUnlocked() ? 1.0 : 0.6;
        item.targetScale = 1.0;
        if (levelChangeDirection != 0) item.y = titleCenterY - item.height / 2 + levelChangeDirection * 60;
      }
      else
      {
        item.targetAlpha = 0;
        item.targetScale = 0.9;
      }
      if (prevIndex == currentIndex) item.alpha = item.targetAlpha;
    }

    weekCounterText.text = '${currentIndex + 1} / ${levelList.length}';

    if (currentIndex != prevIndex)
    {
      FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), 0.4);
      currentLevelTitle?.pulse();
      FlxTween.cancelTweensOf(levelTitleText);
      levelTitleText.alpha = 0;
      levelTitleText.y = levelTitleBaseY - 6;
      FlxTween.tween(levelTitleText, {alpha: 1, y: titleTextY()}, 0.25, {ease: FlxEase.quartOut});
    }

    repositionTitles();
    updateText();
    updateBackground(previousLevelId);
    updateProps();
    refresh();
  }

  /**
   * Changes the selected difficulty.
   * @param change +1 (right) to increase difficulty, -1 (left) to decrease difficulty
   */
  function changeDifficulty(change:Int = 0):Void
  {
    var difficultyList:Array<String> = currentLevel?.getDifficulties() ?? ['normal'];

    var currentIndex:Int = difficultyList.indexOf(currentDifficultyId);

    currentIndex += change;

    // Wrap around
    if (currentIndex < 0) currentIndex = difficultyList.length - 1;
    if (currentIndex >= difficultyList.length) currentIndex = 0;

    difficultyDirection = change > 0 ? 1 : (change < 0 ? -1 : 0);
    var hasChanged:Bool = currentDifficultyId != difficultyList[currentIndex];
    currentDifficultyId = difficultyList[currentIndex] ?? Constants.DEFAULT_DIFFICULTY;
    rememberedDifficulty = currentDifficultyId;

    if (difficultyList.length <= 1)
    {
      leftDifficultyArrow.visible = false;
      rightDifficultyArrow.visible = false;
    }
    else
    {
      leftDifficultyArrow.visible = true;
      rightDifficultyArrow.visible = true;
    }

    if (hasChanged)
    {
      buildDifficultySprite();
      FunkinSound.playOnce(Paths.sound('ui/main-menu/scroll-menu').toFlxSoundAsset(), 0.4);
      // Disable the funny music thing for now.
      // funnyMusicThing();
    }

    updateText();
    refresh();
  }

  override public function dispatchEvent(event:ScriptEvent, finish:Bool = true):Void
  {
    // super.dispatchEvent(event) dispatches event to module scripts.
    super.dispatchEvent(event, false);

    if (levelProps?.members != null && levelProps.members.length > 0)
    {
      // Dispatch event to props.
      for (prop in levelProps.members)
      {
        if (selectedLevel && prop != null && prop.hasAnimation('confirm')) continue;
        ScriptEventDispatcher.callEvent(prop, event);
      }
    }

    if (finish) event.finish();
  }

  function selectLevel():Void
  {
    if (!(currentLevel?.isUnlocked() ?? false))
    {
      FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu').toFlxSoundAsset());
      currentLevelTitle?.shake();
      return;
    }

    if (selectedLevel) return;

    selectedLevel = true;

    FunkinSound.playOnce(Paths.sound('ui/main-menu/confirm-menu').toFlxSoundAsset());

    if (currentLevelTitle != null)
    {
      currentLevelTitle.isFlashing = true;
      currentLevelTitle.pulse(0.12);
      currentLevelTitle.targetScale = 1.05;
    }

    if (Preferences.flashingLights) FlxG.camera.flash(USE_GALAXY ? 0x55D9A6FF : 0x66FFFFFF, 0.35);
    startWarp(1);
    neonPulse = 1;
    FlxTween.tween(tracklistText, {alpha: 0.5}, 0.4, {ease: FlxEase.quadOut});

    for (prop in levelProps.members)
    {
      prop.playConfirm();
    }

    PlayStatePlaylist.playlistSongIds = currentLevel?.getSongs() ?? [];
    PlayStatePlaylist.isStoryMode = true;
    PlayStatePlaylist.campaignScore = 0;

    var targetSongId:String = PlayStatePlaylist.playlistSongIds.shift() ?? Constants.DEFAULT_SONG;

    var targetSong:Null<Song> = SongRegistry.instance.fetchEntry(targetSongId, {
      variation: Constants.DEFAULT_VARIATION
    });

    if (targetSong == null)
    {
      FlxG.log.warn('WARN: could not find song with id (${targetSongId})');
      return;
    }

    PlayStatePlaylist.campaignId = currentLevel?.id ?? Constants.DEFAULT_LEVEL;
    PlayStatePlaylist.campaignTitle = currentLevel?.getTitle() ?? 'Unknown';
    PlayStatePlaylist.campaignDifficulty = currentDifficultyId ?? Constants.DEFAULT_DIFFICULTY;

    Highscore.talliesLevel = new funkin.Highscore.Tallies();

    new FlxTimer().start(1, (tmr:FlxTimer) ->
    {
      #if FEATURE_TOUCH_CONTROLS
      FlxTween.tween(backButton, {
        alpha: 0
      }, 0.2, {
        ease: FlxEase.quadOut
      });
      #end

      FlxTransitionableState.skipNextTransIn = false;
      FlxTransitionableState.skipNextTransOut = false;

      var targetVariation:Null<String> = targetSong.getFirstValidVariation(PlayStatePlaylist.campaignDifficulty);

      finishWarp(0.2);
      FlxG.camera.fade(FlxColor.BLACK, 0.2, false, () ->
      {
        // Null safety kinda stupid......
        if (targetSong == null) throw 'Bwuh?';
        var targetSongNotNull:Song = targetSong;

        funkin.ui.transition.Transition.openPlayState({
          targetSong: targetSongNotNull,
          targetDifficulty: PlayStatePlaylist.campaignDifficulty,
          targetVariation: targetVariation
        }, {
          transition: LoadingScreen(None, Fade(South))
        }, false);
      });
    });
  }

  function updateBackground(previousLevelId:String = ''):Void
  {
    if (levelBackground == null || previousLevelId == '')
    {
      // Build a new background and display it immediately.
      levelBackground = currentLevel?.buildBackground() ?? new FunkinSprite().makeSolidColor(FlxG.width, 400, FlxColor.WHITE);
      fitBackground(levelBackground);
      levelBackground.zIndex = 100;
      levelBackground.alpha = backgroundAlphaFor(currentLevel);
      add(levelBackground);
    }
    else
    {
      var previousLevel:Null<Level> = LevelRegistry.instance.fetchEntry(previousLevelId);

      var shouldEaseColor:Bool = (currentLevel?.isBackgroundSimple() ?? true) && (previousLevel != null && previousLevel.isBackgroundSimple());

      if (shouldEaseColor)
      {
        var previousColor:FlxColor = previousLevel?.getBackgroundColor() ?? Constants.DEFAULT_COLOR_STORY_LEVEL;
        var currentColor:FlxColor = currentLevel?.getBackgroundColor() ?? Constants.DEFAULT_COLOR_STORY_LEVEL;
        if (previousColor != currentColor)
        {
          // Both the previous and current level were simple backgrounds.
          // Fade between colors directly, rather than fading one background out and another in.
          // cancels potential tween in progress, and tweens from there
          FlxTween.cancelTweensOf(levelBackground);
          FlxTween.color(levelBackground, 0.9, levelBackground.color, currentColor, {
            ease: FlxEase.quartOut
          });
        }
        else
        {
          // Do no fade at all if the colors aren't different.
        }
      }
      else
      {
        // Either the previous or current level has a complex background.
        // We need to fade the old background out and the new one in.

        // Reference the old background and fade it out.
        var oldBackground:FlxSprite = levelBackground;
        FlxTween.tween(oldBackground, {
          alpha: 0.0
        }, 0.6, {
          ease: FlxEase.linear,
          onComplete: (_) ->
          {
            remove(oldBackground);
          }
        });

        // Build a new background and fade it in.
        levelBackground = currentLevel?.buildBackground() ?? new FunkinSprite().makeSolidColor(FlxG.width, 400, FlxColor.WHITE);
        fitBackground(levelBackground);
        levelBackground.alpha = 0.0;
        levelBackground.zIndex = 100;
        add(levelBackground);

        FlxTween.tween(levelBackground, {
          alpha: backgroundAlphaFor(currentLevel)
        }, 0.6, {
          ease: FlxEase.linear
        });
      }
    }
  }

  function titleTextY():Float
  {
    return levelTitleBaseY + (40 - titleTextSize) / 2;
  }

  function fitBackground(background:FunkinSprite):Void
  {
    final targetHeight:Float = CONSOLE_TOP + 60;
    final scale:Float = Math.max(FlxG.width / Math.max(1, background.frameWidth), targetHeight / Math.max(1, background.frameHeight));
    background.scale.set(scale, scale);
    background.updateHitbox();
    background.x = (FlxG.width - background.width) / 2;
    background.y = 0;
  }

  function updateProps():Void
  {
    for (ind => prop in currentLevel?.buildProps(levelProps.members) ?? [])
    {
      prop.x += (FullScreenScaleMode.gameCutoutSize.x / 4);
      prop.y += 24;
      prop.zIndex = 1000;
      if (levelProps.members[ind] != prop) levelProps.replace(levelProps.members[ind], prop) ?? levelProps.add(prop);
    }

    refresh();
  }

  function updateText():Void
  {
    final previousTracks:String = tracklistText.text;
    final songs:Array<String> = currentLevel?.getSongDisplayNames(currentDifficultyId) ?? [];
    tracklistText.size = songs.length > 4 ? 20 : 26;
    tracklistText.text = TRACKS_LABEL + '\n' + songs.join('\n');
    if (previousTracks != tracklistText.text && previousTracks != 'Tracks')
    {
      FlxTween.cancelTweensOf(tracklistText);
      tracklistText.alpha = 0;
      tracklistText.y = tracklistBaseY + 12;
      FlxTween.tween(tracklistText, {alpha: 1, y: tracklistBaseY}, 0.3, {ease: FlxEase.quartOut});
    }

    tracklistText.clearFormats();
    tracklistText.addFormat(new flixel.text.FlxText.FlxTextFormat(COLOR_TRACKS), 0, TRACKS_LABEL.length);

    var levelScore:Null<SaveScoreData> = Save.instance.getLevelScore(currentLevelId, currentDifficultyId);
    highScore = levelScore?.score ?? 0;
    // levelScore.accuracy
  }

  function goBack():Void
  {
    @:privateAccess
    if (exitingMenu || selectedLevel) return;
    if (funkin.data.menu.MenuData.checkTestExit(true)) return;

    exitingMenu = true;
    FlxG.keys.enabled = false;
    Transition.switchState(() -> new MainMenuState(), {
      assetQuery: MainMenuState.queryAssets,
      transition: BlackScreen(Fade(North), Fade(South)),
    });
    FunkinSound.playOnce(Paths.sound('ui/main-menu/cancel-menu').toFlxSoundAsset());
  }

  /**
   * Reposition titles based on the currently selected one.
   */
  function repositionTitles():Void
  {
    final currentIndex:Int = levelList.indexOf(currentLevelId);
    for (index in 0...levelTitles.members.length)
    {
      final item:LevelTitle = levelTitles.members[index];
      final centerY:Float = titleCenterY - item.height / 2;
      item.targetY = index == currentIndex ? centerY : centerY + (index < currentIndex ? -60 : 60);
    }
  }
}
