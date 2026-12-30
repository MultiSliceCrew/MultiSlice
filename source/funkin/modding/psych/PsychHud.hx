package funkin.modding.psych;

#if FEATURE_LUA
import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxMath;
import flixel.math.FlxPoint;
import flixel.math.FlxRect;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.util.FlxStringUtil;
import funkin.play.PlayState;

class PsychBar extends FlxSpriteGroup
{
  public var bg:FlxSprite;
  public var leftBar:FlxSprite;
  public var rightBar:FlxSprite;
  public var valueFunction:Void->Float;
  public var percent(default, set):Float = 0;
  public var bounds:{min:Float, max:Float} = {min: 0, max: 1};
  public var leftToRight(default, set):Bool = true;
  public var barCenter(default, null):Float = 0;
  public var barWidth(default, set):Int = 1;
  public var barHeight(default, set):Int = 1;
  public var barOffset:FlxPoint = FlxPoint.get(3, 3);
  public var enabled:Bool = true;

  public function new(x:Float, y:Float, ?image:String, ?valueFunction:Void->Float, min:Float = 0, max:Float = 1)
  {
    super(x, y);
    this.valueFunction = valueFunction ?? () -> 0;
    bounds = {min: min, max: max};

    bg = new FlxSprite();
    final path = image == null ? null : funkin.assets.Paths.image(image, false);
    if (path != null && funkin.assets.Assets.exists(path.toString())) bg.loadGraphic(funkin.assets.Assets.getFlxGraphic(path));
    else
      bg.makeGraphic(400, 19, FlxColor.BLACK);
    bg.antialiasing = Preferences.useAntialiasing;
    barWidth = Std.int(bg.width - 6);
    barHeight = Std.int(bg.height - 6);

    leftBar = new FlxSprite().makeGraphic(Std.int(bg.width), Std.int(bg.height), FlxColor.WHITE);
    rightBar = new FlxSprite().makeGraphic(Std.int(bg.width), Std.int(bg.height), FlxColor.WHITE);
    rightBar.color = FlxColor.BLACK;
    leftBar.antialiasing = rightBar.antialiasing = bg.antialiasing;

    final filled:Bool = path != null && path.toString().endsWith('health-bar.png');
    if (filled)
    {
      bg.color = FlxColor.BLACK;
      add(bg);
    }
    add(leftBar);
    add(rightBar);
    if (!filled) add(bg);
    regenerateClips();
  }

  override function update(elapsed:Float):Void
  {
    if (enabled && valueFunction != null)
    {
      final value:Null<Float> = FlxMath.remapToRange(FlxMath.bound(valueFunction(), bounds.min, bounds.max), bounds.min, bounds.max, 0, 100);
      percent = value ?? 0;
    }
    else
      percent = 0;
    super.update(elapsed);
  }

  public function setBounds(min:Float, max:Float):Void
  {
    bounds.min = min;
    bounds.max = max;
  }

  public function setColors(?left:FlxColor, ?right:FlxColor):Void
  {
    if (left != null) leftBar.color = left;
    if (right != null) rightBar.color = right;
  }

  public function updateBar():Void
  {
    if (leftBar == null || rightBar == null) return;
    leftBar.setPosition(bg.x, bg.y);
    rightBar.setPosition(bg.x, bg.y);
    final leftSize:Float = leftToRight ? FlxMath.lerp(0, barWidth, percent / 100) : FlxMath.lerp(0, barWidth, 1 - percent / 100);
    leftBar.clipRect = leftBar.clipRect ?? FlxRect.get();
    rightBar.clipRect = rightBar.clipRect ?? FlxRect.get();
    leftBar.clipRect.set(barOffset.x, barOffset.y, leftSize, barHeight);
    rightBar.clipRect.set(barOffset.x + leftSize, barOffset.y, barWidth - leftSize, barHeight);
    barCenter = leftBar.x + leftSize + barOffset.x;
    leftBar.clipRect = leftBar.clipRect;
    rightBar.clipRect = rightBar.clipRect;
  }

  public function regenerateClips():Void
  {
    if (leftBar != null)
    {
      leftBar.setGraphicSize(Std.int(bg.width), Std.int(bg.height));
      leftBar.updateHitbox();
      leftBar.clipRect = FlxRect.get(0, 0, Std.int(bg.width), Std.int(bg.height));
    }
    if (rightBar != null)
    {
      rightBar.setGraphicSize(Std.int(bg.width), Std.int(bg.height));
      rightBar.updateHitbox();
      rightBar.clipRect = FlxRect.get(0, 0, Std.int(bg.width), Std.int(bg.height));
    }
    updateBar();
  }

  function set_percent(value:Float):Float
  {
    final changed:Bool = value != percent;
    percent = value;
    if (changed) updateBar();
    return value;
  }

  function set_leftToRight(value:Bool):Bool
  {
    leftToRight = value;
    updateBar();
    return value;
  }

  function set_barWidth(value:Int):Int
  {
    barWidth = value;
    regenerateClips();
    return value;
  }

  function set_barHeight(value:Int):Int
  {
    barHeight = value;
    regenerateClips();
    return value;
  }

  override function set_x(value:Float):Float
  {
    final previous:Float = x;
    super.set_x(value);
    barCenter += value - previous;
    return value;
  }

  override function destroy():Void
  {
    barOffset.put();
    super.destroy();
  }
}

@:access(funkin.play.components.HealthIcon)
@:access(funkin.modding.lua.PsychLuaFunctions)
@:access(funkin.modding.lua.LuaFunctions)
class PsychHud
{
  public static var timeBarType:String = 'Time Left';

  public var game(default, null):PlayState;
  public var timeTxt(default, null):FlxText;
  public var timeBar(default, null):PsychBar;
  public var botplayTxt(default, null):FlxText;
  public var scoreTxt(default, null):FlxText;
  public var songPercent:Float = 0;

  public var botplaySine:Float = 0;

  public final ownsIcons:Bool;

  public function new(game:PlayState, ownsIcons:Bool = false)
  {
    this.game = game;
    this.ownsIcons = ownsIcons;
    if (ownsIcons && game.healthBar != null) game.healthBar.y = Preferences.downscroll ? FlxG.height * 0.11 : FlxG.height * 0.89;
    final downscroll:Bool = Preferences.downscroll;
    final fontPath:String = funkin.assets.Paths.font('vcr');

    timeTxt = new FlxText(42 + FlxG.width / 2 - 248, downscroll ? FlxG.height - 44 : 19, 400, '', 32);
    timeTxt.setFormat(fontPath, 32, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
    timeTxt.scrollFactor.set();
    timeTxt.borderSize = 2;

    timeBar = new PsychBar(0, timeTxt.y + timeTxt.height / 4, 'timeBar', () -> songPercent, 0, 1);
    timeBar.scrollFactor.set();
    timeBar.screenCenter(X);

    final healthBarY:Float = game.healthBar?.y ?? (downscroll ? FlxG.height * 0.11 : FlxG.height * 0.89);
    botplayTxt = new FlxText(400, healthBarY + (downscroll ? 70 : -90), FlxG.width - 800, 'BOTPLAY', 32);
    botplayTxt.setFormat(fontPath, 32, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
    botplayTxt.scrollFactor.set();
    botplayTxt.borderSize = 1.25;

    scoreTxt = new FlxText(0, healthBarY + 40, FlxG.width, '', 20);
    scoreTxt.setFormat(fontPath, 20, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
    scoreTxt.scrollFactor.set();
    scoreTxt.borderSize = 1.25;
    scoreTxt.visible = !Preferences.hideHud;

    for (object in [timeBar, timeTxt, botplayTxt, scoreTxt])
    {
      object.cameras = [game.camHUD];
      object.zIndex = 803;
      game.add(object);
    }
    for (icon in [game.iconP1, game.iconP2]) if (icon != null && icon.zIndex >= scoreTxt.zIndex) scoreTxt.zIndex = icon.zIndex + 1;
    game.refresh();
    timeBar.alpha = 0;
    timeTxt.alpha = 0;
    game.scoreTextLocked = true;
    game.hideScoreText = true;
    @:privateAccess game.scoreText.visible = false;
    refreshVisibility();
    updateScore(null);
    update(0);
  }

  public function updateScore(manager:Null<funkin.modding.lua.LuaScriptManager>):Void
  {
    final tallies = funkin.Highscore.tallies;
    final read = (name:String) -> Std.string(funkin.modding.lua.PsychLuaFunctions.ratingValue(manager, name));
    var rating:String = read('ratingName');
    if (tallies.totalNotesHit + tallies.missed > 0)
    {
      final percent:Float = Math.floor(funkin.modding.lua.LuaFunctions.toFloat(funkin.modding.lua.PsychLuaFunctions.ratingValue(manager, 'ratingPercent')) * 10000) / 100;
      rating += ' ($percent%) - ' + read('ratingFC');
    }
    scoreTxt.text = 'Score: ${Std.int(game.songScore)} | Misses: ${tallies.missed} | Rating: $rating';
  }

  var scoreTween:Null<flixel.tweens.FlxTween> = null;

  public function scoreBop():Void
  {
    scoreTween?.cancel();
    scoreTxt.scale.set(1.075, 1.075);
    scoreTween = flixel.tweens.FlxTween.tween(scoreTxt.scale, {x: 1, y: 1}, 0.2, {onComplete: _ -> scoreTween = null});
  }

  static final ICON_SIZE:Float = 150;

  static final ICON_OFFSET:Float = 26;

  inline function icons():Array<funkin.play.components.HealthIcon>
  {
    return [for (icon in [game.iconP1, game.iconP2]) if (icon != null) icon];
  }

  public function prepareIcons():Void
  {
    for (icon in icons())
    {
      if (icon.autoUpdate)
      {
        icon.autoUpdate = false;
        icon.bopEvery = 0;
        if (icon.followBarY && game.healthBar != null) icon.y = game.healthBar.y - ICON_SIZE / 2;
      }
      if (icon.iconOffset.x != 0 || icon.iconOffset.y != 0)
      {
        icon.iconOffset.set(0, 0);
        icon.updateHitbox();
      }
      icon.updateHealthIcon(icon == game.iconP1 ? game.health : funkin.util.Constants.HEALTH_MAX - game.health);
    }
  }

  public function bopIcons():Void
  {
    if (!ownsIcons || !Preferences.iconBop) return;
    for (icon in icons())
    {
      icon.scale.set(1.2, 1.2);
      icon.updateHitbox();
    }
  }

  public function scaleIcons(elapsed:Float):Void
  {
    for (icon in icons())
    {
      final scale:Float = FlxMath.lerp(1, icon.scale.x, Math.exp(-elapsed * 9));
      icon.scale.set(scale, scale);
      icon.updateHitbox();
    }
  }

  public function placeIcons():Void
  {
    if (game.healthBar == null) return;
    final center:Float = PsychHealthBar.center(game.healthBar);
    if (game.iconP1 != null) game.iconP1.x = center + (ICON_SIZE * game.iconP1.scale.x - ICON_SIZE) / 2 - ICON_OFFSET;
    if (game.iconP2 != null) game.iconP2.x = center - (ICON_SIZE * game.iconP2.scale.x) / 2 - ICON_OFFSET * 2;
  }

  public function refreshVisibility():Void
  {
    final show:Bool = timeBarType != 'Disabled' && !Preferences.hideHud;
    timeTxt.visible = show;
    timeBar.visible = show;
  }

  public function update(elapsed:Float):Void
  {
    if (shouldUpdateTime == null || shouldUpdateTime()) updateTime();

    botplayTxt.visible = game.isBotPlayMode;
    if (botplayTxt.visible)
    {
      botplaySine += 180 * elapsed;
      botplayTxt.alpha = 1 - Math.sin((Math.PI * botplaySine) / 180);
    }
  }

  public var shouldUpdateTime:Null<Void->Bool> = null;

  public var songLength:Null<Void->Float> = null;

  public function songStarted():Void
  {
    playing = true;
    for (object in ([timeBar, timeTxt] : Array<flixel.FlxSprite>)) flixel.tweens.FlxTween.tween(object, {alpha: 1}, 0.5, {ease: flixel.tweens.FlxEase.circOut});
  }

  var playing:Bool = false;

  function updateTime():Void
  {
    if (!playing)
    {
      songPercent = 0;
      timeTxt.text = timeBarType == 'Song Name' ? (game.currentSong?.songName ?? '') : '';
      return;
    }
    final wanted:Float = songLength == null ? 0 : songLength();
    final length:Float = wanted > 0 ? wanted : 1;
    final position:Float = Math.max(0, funkin.Conductor.instance.songPosition);
    songPercent = Math.min(1, position / length);
    final seconds:Float = timeBarType == 'Time Elapsed' ? position / 1000 : Math.max(0, (length - position) / 1000);
    if (timeBarType == 'Song Name') timeTxt.text = game.currentSong?.songName ?? '';
    else if (timeBarType != 'Disabled') timeTxt.text = FlxStringUtil.formatTime(Math.floor(seconds), false);
  }

  public function destroy():Void
  {
    game.hideScoreText = false;
    for (object in [timeBar, timeTxt, botplayTxt, scoreTxt])
    {
      game.remove(object, true);
      object.destroy();
    }
  }
}
#end
