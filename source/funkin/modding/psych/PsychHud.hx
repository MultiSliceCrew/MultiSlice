package funkin.modding.psych;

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

    add(leftBar);
    add(rightBar);
    add(bg);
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

class PsychHud
{
  public static var timeBarType:String = 'Time Left';

  public var game(default, null):PlayState;
  public var timeTxt(default, null):FlxText;
  public var timeBar(default, null):PsychBar;
  public var botplayTxt(default, null):FlxText;
  public var scoreTxt(default, null):FlxText;
  public var songPercent:Float = 0;

  var botplaySine:Float = 0;

  public function new(game:PlayState)
  {
    this.game = game;
    final downscroll:Bool = Preferences.downscroll;
    final fontPath:String = funkin.assets.Paths.font('vcr');

    timeTxt = new FlxText(42 + FlxG.width / 2 - 248, downscroll ? FlxG.height - 44 : 19, 400, '', 32);
    timeTxt.setFormat(fontPath, 32, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
    timeTxt.scrollFactor.set();
    timeTxt.borderSize = 2;

    timeBar = new PsychBar(0, timeTxt.y + timeTxt.height / 4, 'timeBar', () -> songPercent, 0, 1);
    timeBar.scrollFactor.set();
    timeBar.screenCenter(X);

    botplayTxt = new FlxText(400, timeBar.y + 55, FlxG.width - 800, 'BOTPLAY', 32);
    botplayTxt.setFormat(fontPath, 32, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
    botplayTxt.scrollFactor.set();
    botplayTxt.borderSize = 1.25;
    if (downscroll) botplayTxt.y = timeBar.y - 78;

    final healthBarY:Float = downscroll ? FlxG.height * 0.11 : FlxG.height * 0.89;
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
    game.scoreTextLocked = true;
    game.hideScoreText = true;
    @:privateAccess game.scoreText.visible = false;
    refreshVisibility();
    updateScore();
    update(0);
  }

  public function updateScore():Void
  {
    final tallies = funkin.Highscore.tallies;
    final name:String = funkin.modding.lua.PsychLuaFunctions.currentRatingName();
    var rating:String = name;
    if (name != '?')
    {
      final percent:Float = Math.floor(funkin.modding.lua.PsychLuaFunctions.currentRating() * 10000) / 100;
      rating += ' ($percent%) - ' + funkin.modding.lua.PsychLuaFunctions.ratingFC(tallies);
    }
    scoreTxt.text = 'Score: ${Std.int(game.songScore)} | Misses: ${tallies.missed} | Rating: $rating';
  }

  public function refreshVisibility():Void
  {
    final show:Bool = timeBarType != 'Disabled' && !Preferences.hideHud;
    timeTxt.visible = show;
    timeBar.visible = show;
  }

  public function update(elapsed:Float):Void
  {
    final music = FlxG.sound.music;
    final length:Float = music != null && music.length > 0 ? music.length : 1;
    final position:Float = Math.max(0, funkin.Conductor.instance.songPosition);
    songPercent = Math.min(1, position / length);
    final seconds:Float = timeBarType == 'Time Elapsed' ? position / 1000 : Math.max(0, (length - position) / 1000);
    if (timeBarType == 'Song Name') timeTxt.text = game.currentSong?.songName ?? '';
    else if (timeBarType != 'Disabled') timeTxt.text = FlxStringUtil.formatTime(Math.floor(seconds), false);

    botplayTxt.visible = game.isBotPlayMode;
    if (botplayTxt.visible)
    {
      botplaySine += 180 * elapsed;
      botplayTxt.alpha = 1 - Math.sin((Math.PI * botplaySine) / 180);
    }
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
