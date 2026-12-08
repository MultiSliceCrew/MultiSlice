package funkin.modding.compat;

import flixel.util.FlxSignal.FlxTypedSignal;
import funkin.graphics.FunkinSprite;
import funkin.graphics.FunkinSprite.AtlasSpriteSettings;

/**
 * What `funkin.graphics.adobeanimate.FlxAtlasSprite` gives scripts made for V-Slice before the texture atlas rewrite:
 * `playAnimation` and the animation signals, on top of `FunkinSprite`.
 */
class AtlasSprite extends FunkinSprite
{
  public final onAnimationComplete:FlxTypedSignal<String->Void> = new FlxTypedSignal<String->Void>();

  public final onAnimationLoop:FlxTypedSignal<String->Void> = new FlxTypedSignal<String->Void>();

  public final onAnimationFrame:FlxTypedSignal<String->Int->Void> = new FlxTypedSignal<String->Int->Void>();

  public function new(x:Float = 0, y:Float = 0, ?path:String, ?settings:AtlasSpriteSettings)
  {
    super(x, y, path, settings);
    animation.onFinish.add(name -> onAnimationComplete.dispatch(name));
    animation.onLoop.add(name -> onAnimationLoop.dispatch(name));
    animation.onFrameChange.add((name, frameNumber, _) -> onAnimationFrame.dispatch(name, frameNumber));
  }

  /**
   * Plays an animation like `FlxAtlasSprite.playAnimation` did.
   * @param id The animation to play.
   * @param restart Starts it again if it is already playing.
   * @param ignoreOther Does nothing while another animation is still playing.
   * @param loop Makes the animation loop.
   * @param startFrame The frame to start on.
   */
  public function playAnimation(id:String, restart:Bool = false, ignoreOther:Bool = false, loop:Bool = false, startFrame:Int = 0):Void
  {
    if (id == null || id.length == 0) id = getCurrentAnimation();
    if (!hasAnimation(id)) return;
    final current = animation.curAnim;
    if (ignoreOther && current != null && current.name != id && !current.finished) return;
    if (!restart && current != null && current.name == id && !current.finished) return;
    animation.play(id, true, false, startFrame);
    if (animation.curAnim != null) animation.curAnim.looped = loop;
  }

  public function stopAnimation():Void
  {
    animation.stop();
  }

  public function pauseAnimation():Void
  {
    animation.pause();
  }

  public function resumeAnimation():Void
  {
    animation.resume();
  }

  /**
   * Whether the animation loops, like `FlxAtlasSprite.isLoopComplete` checked.
   */
  public function isLoopComplete():Bool
  {
    final current = animation.curAnim;
    return current != null && current.looped && current.curFrame >= current.numFrames - 1;
  }

  public function cleanupAnimation(id:String):Void
  {
    if (getCurrentAnimation() == id) animation.stop();
  }

  override public function destroy():Void
  {
    onAnimationComplete.removeAll();
    onAnimationLoop.removeAll();
    onAnimationFrame.removeAll();
    super.destroy();
  }
}
