package funkin.ui.story;

import flixel.FlxSprite;
import flixel.group.FlxSpriteGroup;
import flixel.util.FlxColor;
import funkin.util.MathUtil;

class LevelTitle extends FlxSpriteGroup
{
  static final LOCK_PAD:Int = 4;

  public final level:Level;
  public var targetY:Float;
  public var targetAlpha:Float = 1.0;
  public var targetScale:Float = 1.0;

  var currentScale:Float = 1.0;
  var baseScale:Float = 1.0;
  var pulseAmount:Float = 0.0;
  var shakeTime:Float = 0.0;
  var baseX:Null<Float> = null;

  var title:FlxSprite;
  var lock:FlxSprite;

  public function new(x:Int, y:Int, level:Level)
  {
    super(x, y);

    this.level = level;

    if (this.level == null) throw 'Level cannot be null!';

    buildLevelTitle();
    buildLevelLock();
    if (!level.isUnlocked()) lock.visible = true;
  }

  public function fitInto(maxWidth:Float, maxHeight:Float):Void
  {
    if (title == null) return;
    baseScale = Math.min(1, Math.min(maxWidth / Math.max(1, title.frameWidth), maxHeight / Math.max(1, title.frameHeight)));
    title.scale.set(baseScale, baseScale);
    title.updateHitbox();
    title.x = x;
    lock.x = title.x + title.width + LOCK_PAD;
    lock.y = title.y + (title.height - lock.height) / 2;
  }

  public function pulse(amount:Float = 0.06):Void
  {
    pulseAmount = Math.max(pulseAmount, amount);
  }

  public function shake():Void
  {
    shakeTime = 0.35;
  }

  override function get_width():Float
  {
    if (length == 0 || title == null) return 0;

    if (lock.visible)
    {
      return title.width + lock.width + LOCK_PAD;
    }
    else
    {
      return title.width;
    }
  }

  public var isFlashing:Bool = false;

  var flashTick:Float = 0;
  final flashFramerate:Float = 20;

  override public function update(elapsed:Float):Void
  {
    this.y = MathUtil.smoothLerpPrecision(y, targetY, elapsed, 0.451);
    alpha = MathUtil.smoothLerpPrecision(alpha, targetAlpha, elapsed, 0.2);
    currentScale = MathUtil.smoothLerpPrecision(currentScale, targetScale, elapsed, 0.2);
    pulseAmount = MathUtil.smoothLerpPrecision(pulseAmount, 0, elapsed, 0.25);
    if (title != null) title.scale.set(baseScale * (currentScale + pulseAmount), baseScale * (currentScale + pulseAmount));

    if (shakeTime > 0)
    {
      if (baseX == null) baseX = x;
      shakeTime = Math.max(0, shakeTime - elapsed);
      final strength:Float = 10 * (shakeTime / 0.35);
      x = (baseX ?? x) + Math.sin(shakeTime * 70) * strength;
      if (shakeTime == 0)
      {
        x = baseX ?? x;
        baseX = null;
      }
    }

    if (isFlashing)
    {
      flashTick += elapsed;
      if (flashTick >= 1 / flashFramerate)
      {
        flashTick %= 1 / flashFramerate;
        title.color = (title.color == FlxColor.WHITE) ? 0xFF33ffff : FlxColor.WHITE;
      }
    }
  }

  public function showLock():Void
  {
    lock.visible = true;
    this.x -= (lock.width + LOCK_PAD) / 2;
  }

  public function hideLock():Void
  {
    lock.visible = false;
    this.x += (lock.width + LOCK_PAD) / 2;
  }

  function buildLevelTitle():Void
  {
    if (level != null && level.buildTitleGraphic() != null)
    {
      title = level.buildTitleGraphic();
      add(title);
    }
  }

  function buildLevelLock():Void
  {
    lock = new FlxSprite(0, 0).loadGraphic(Paths.image('ui/story-mode/lock'));
    if (title != null)
    {
      lock.x = title.x + title.width + LOCK_PAD;
    }
    lock.visible = false;
    add(lock);
  }
}
