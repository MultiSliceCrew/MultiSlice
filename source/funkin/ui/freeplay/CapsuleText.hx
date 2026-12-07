package funkin.ui.freeplay;

import funkin.assets.Paths;

import flixel.text.FlxText;
import flixel.group.FlxSpriteGroup;
import funkin.graphics.shaders.GaussianBlurShader;
import flixel.math.FlxRect;
import flixel.tweens.FlxEase;
import flixel.util.FlxTimer;
import flixel.tweens.FlxTween;
import openfl.display.BlendMode;
import flixel.util.FlxColor;
import flixel.FlxSprite;
import flixel.graphics.FlxGraphic;
import openfl.display.BitmapData;
import openfl.filters.BitmapFilterQuality;
import openfl.filters.GlowFilter;
import openfl.geom.Point;

@:nullSafety
class CapsuleText extends FlxSpriteGroup
{
  public var blurredText:FlxText;

  var whiteText:FlxText;

  var glowText:FlxSprite;

  var glowCache:Map<Int, BitmapData> = [];

  var glowSource:Null<String> = null;

  public var text(default, set):Null<String>;
  public var clipWidth(default, set):Int = 255;
  public var tooLong:Bool = false;

  static inline var BLUR_OVERSHOOT:Int = 10;

  static inline var GLOW_PADDING:Int = 12;

  var glowColor:FlxColor = 0xFF00ccff;

  // 255, 27 normal
  // 220, 27 favourited

  public function new(x:Float, y:Float, songTitle:String, size:Float)
  {
    super(x, y);

    blurredText = CapsuleText.initText(songTitle, size);
    blurredText.shader = new GaussianBlurShader(1.5);
    whiteText = CapsuleText.initText(songTitle, size);
    // whiteText.shader = new GaussianBlurShader(0.3);
    glowText = new FlxSprite(-GLOW_PADDING, -GLOW_PADDING);
    glowText.offset = whiteText.offset;
    text = songTitle;

    blurredText.color = glowColor;
    whiteText.color = 0xFFFFFFFF;
    whiteText.visible = false;
    add(blurredText);
    add(whiteText);
    add(glowText);
    applyGlow(glowColor);
  }

  function applyGlow(color:FlxColor):Void
  {
    if (whiteText == null || glowText == null) return;
    whiteText.drawFrame(true);
    final source:String = whiteText.text + '|' + whiteText.frameWidth + 'x' + whiteText.frameHeight;
    if (source != glowSource)
    {
      clearGlowCache();
      glowSource = source;
    }
    var bitmap:Null<BitmapData> = glowCache.get(color);
    if (bitmap == null)
    {
      bitmap = buildGlow(whiteText.pixels, color);
      glowCache.set(color, bitmap);
    }
    glowText.loadGraphic(FlxGraphic.fromBitmapData(bitmap, false, null, false));
    glowText.graphic.persist = true;
    glowText.antialiasing = whiteText.antialiasing;
    updateGlowClip();
  }

  static function buildGlow(pixels:BitmapData, color:FlxColor):BitmapData
  {
    final width:Int = pixels.width + GLOW_PADDING * 2;
    final height:Int = pixels.height + GLOW_PADDING * 2;
    final padded:BitmapData = new BitmapData(width, height, true, 0);
    padded.copyPixels(pixels, pixels.rect, new Point(GLOW_PADDING, GLOW_PADDING), null, null, true);
    final result:BitmapData = new BitmapData(width, height, true, 0);
    result.applyFilter(padded, padded.rect, new Point(), new GlowFilter(color.rgb, 1, 5, 5, 210, BitmapFilterQuality.MEDIUM));
    result.copyPixels(padded, padded.rect, new Point(), null, null, true);
    padded.dispose();
    return result;
  }

  function clearGlowCache():Void
  {
    for (bitmap in glowCache)
      bitmap.dispose();
    glowCache.clear();
  }

  function updateGlowClip():Void
  {
    if (glowText == null || glowText.graphic == null) return;
    glowText.clipRect = new FlxRect(whiteText.offset.x, 0, clipWidth + GLOW_PADDING * 2, glowText.frameHeight);
  }

  override function destroy():Void
  {
    stopMoving();
    if (glowText != null && glowText.graphic != null) glowText.graphic.persist = false;
    clearGlowCache();
    super.destroy();
  }

  static function initText(songTitle:String, size:Float):FlxText
  {
    var text:FlxText = new FlxText(0, 0, 0, songTitle, Std.int(size));
    text.font = Paths.font('ui/fonts/5by7');
    return text;
  }

  public function applyStyle(styleData:FreeplayStyle):Void
  {
    glowColor = styleData.getCapsuleSelCol();
    blurredText.color = glowColor;
    applyGlow(glowColor);
  }

  // ???? none
  // 255, 27 normal
  // 220, 27 favourited

  function set_clipWidth(value:Int):Int
  {
    clipWidth = value;
    resetText();
    checkClipWidth(value);
    return value;
  }

  /**
   * Checks if the text if it's too long, and clips if it is
   * @param wid
   */
  function checkClipWidth(?wid:Int):Void
  {
    if (wid == null) wid = clipWidth;
    if (whiteText == null || blurredText == null) return;

    if (whiteText.width > wid)
    {
      tooLong = true;
    }
    else
    {
      tooLong = false;
    }

    blurredText.clipRect = new FlxRect(0, 0, wid - BLUR_OVERSHOOT, blurredText.height);
    whiteText.clipRect = new FlxRect(0, 0, wid, whiteText.height);
    updateGlowClip();
  }

  function set_text(value:String):String
  {
    if (value == null) return value;
    if (blurredText == null || whiteText == null)
    {
      trace('WARN: Capsule not initialized properly');
      return text = value;
    }

    blurredText.text = value;
    whiteText.text = value;
    checkClipWidth();
    applyGlow(glowColor);

    return text = value;
  }

  var moveTimer:FlxTimer = new FlxTimer(FreeplayState.timerManager);
  var moveTween:Null<FlxTween>;

  public function initMove():Void
  {
    if (moveTimer == null || moveTimer.manager == null) return;
    moveTimer.start(0.6, (timer) ->
    {
      moveTextRight();
    });
  }

  function stopMoving():Void
  {
    if (moveTween != null) moveTween.cancel();
    moveTween = null;
    if (moveTimer != null) moveTimer.cancel();
  }

  function canMove():Bool
  {
    return exists && whiteText != null && blurredText != null && whiteText.offset != null;
  }

  function syncMove():Void
  {
    if (!canMove())
    {
      stopMoving();
      return;
    }
    whiteText.clipRect = new FlxRect(whiteText.offset.x, 0, clipWidth, whiteText.height);
    blurredText.offset = whiteText.offset;
    blurredText.clipRect = new FlxRect(whiteText.offset.x, 0, clipWidth - BLUR_OVERSHOOT, blurredText.height);
    updateGlowClip();
  }

  function moveTextRight():Void
  {
    if (!canMove()) return;
    var distToMove:Float = whiteText.width - clipWidth;
    moveTween = FlxTween.tween(whiteText.offset, {
      x: distToMove
    }, 2, {
      onUpdate: _ -> syncMove(),
      onComplete: function(_)
      {
        if (canMove()) moveTimer.start(0.3, (timer) ->
        {
          moveTextLeft();
        });
      },
      ease: FlxEase.sineInOut,
      owner: this
    });
  }

  function moveTextLeft():Void
  {
    if (!canMove()) return;
    moveTween = FlxTween.tween(whiteText.offset, {
      x: 0
    }, 2, {
      onUpdate: _ -> syncMove(),
      onComplete: function(_)
      {
        if (canMove()) moveTimer.start(0.3, (timer) ->
        {
          moveTextRight();
        });
      },
      ease: FlxEase.sineInOut,
      owner: this
    });
  }

  public function resetText():Void
  {
    scale.x = 1;
    scale.y = 1;
    if (moveTween != null) moveTween.cancel();
    if (moveTimer != null) moveTimer.cancel();
    whiteText.offset.x = 0;
    whiteText.clipRect = new FlxRect(whiteText.offset.x, 0, clipWidth, whiteText.height);
    blurredText.clipRect = new FlxRect(whiteText.offset.x, 0, clipWidth - BLUR_OVERSHOOT, whiteText.height);
    updateGlowClip();
  }

  var flickerState:Bool = false;
  var flickerTimer:Null<FlxTimer>;

  public function flickerText():Void
  {
    resetText();
    flickerTimer = new FlxTimer(FreeplayState.timerManager).start(1 / 24, flickerProgress, 19);
  }

  function flickerProgress(timer:FlxTimer):Void
  {
    if (flickerState == true)
    {
      whiteText.blend = BlendMode.ADD;
      glowText.blend = BlendMode.ADD;
      blurredText.blend = BlendMode.ADD;
      blurredText.color = 0xFFFFFFFF;
      whiteText.color = 0xFFFFFFFF;
      applyGlow(0xFFFFFFFF);
    }
    else
    {
      blurredText.color = glowColor;
      whiteText.color = 0xFFDDDDDD;
      applyGlow(0xFFDDDDDD);
    }
    flickerState = !flickerState;
  }

  override function update(elapsed:Float):Void
  {
    super.update(elapsed);
  }
}
