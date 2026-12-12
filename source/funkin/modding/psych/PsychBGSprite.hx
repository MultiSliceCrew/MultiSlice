package funkin.modding.psych;

import flixel.FlxSprite;

/**
 * The `BGSprite` class from Psych Engine and NightmareVision, for stage scripts.
 */
class PsychBGSprite extends FlxSprite
{
  var idleAnim:Null<String> = null;

  public function new(image:Null<String>, x:Float = 0, y:Float = 0, scrollX:Float = 1, scrollY:Float = 1, ?animArray:Array<String>, loop:Bool = false)
  {
    super(x, y);
    if (animArray != null && image != null)
    {
      frames = funkin.Paths.getSparrowAtlas(image);
      for (anim in animArray)
      {
        animation.addByPrefix(anim, anim, 24, loop);
        if (idleAnim == null)
        {
          idleAnim = anim;
          animation.play(anim);
        }
      }
    }
    else
    {
      if (image != null) loadGraphic(funkin.Paths.image(image));
      active = false;
    }
    scrollFactor.set(scrollX, scrollY);
    antialiasing = funkin.Preferences.antialiasing;
  }

  public function dance(force:Bool = false):Void
  {
    if (idleAnim != null) animation.play(idleAnim, force);
  }
}
