# HScript helpers

Every script (`.hxc`) already imports `HScript`, `AudioEngine` and `AtlasLoader`, so nothing has to be imported. Everything that worked before still works the same way; these helpers are only shortcuts.

```haxe
class MyStage extends Module
{
  override function onSongStart(event)
  {
    var sign = HScript.animated(200, 100, 'images/sign', [{name: 'idle', prefix: 'sign idle', fps: 24, loop: true}]);
    HScript.add(sign, 50);

    HScript.tween(sign, {y: 80}, 1.2, 'sineInOut');
    HScript.every(0.5, function(loop) HScript.shake(0.005, 0.1));
    HScript.sound('confirmMenu', 0.8);
  }
}
```

| Group | Functions |
| --- | --- |
| Game | `game()`, `state()`, `inGame()`, `stage()`, `bf()`, `dad()`, `gf()`, `camGame()`, `camHUD()` |
| Song | `songPosition()`, `curBeat()`, `curStep()`, `bpm()` |
| Objects | `sprite(x, y, image)`, `animated(x, y, atlas, animations, play)`, `addAnimation(sprite, animation)`, `rect(x, y, width, height, color)`, `text(x, y, text, size, width, font)`, `add(object, zIndex)`, `remove(object, destroy)`, `center(object, axis)` |
| Motion | `tween(target, values, duration, ease, onComplete, delay)`, `tweenColor(sprite, duration, from, to, ease)`, `cancelTweens(target)`, `ease(name)` |
| Timers | `wait(seconds, callback)`, `every(seconds, callback, loops)` |
| Camera | `shake(intensity, duration, camera)`, `flash(color, duration, camera)`, `fade(color, duration, fadeIn, camera)`, `zoom(value, duration, ease, camera)` |
| Audio | `sound(key, volume)`, `music(key, volume, loop)` |
| Values | `color('#FF0000')`, `rgb(r, g, b, a)`, `random(min, max)`, `randomInt(min, max)`, `chance(percent)`, `pick(array)`, `lerp(a, b, ratio)`, `clamp(value, min, max)` |
| Input | `keyPressed('SPACE')`, `keyJustPressed('E')`, `keyJustReleased('E')` |
| Files | `readText(path)`, `readJson(path)`, `exists(path)` |
| Shared data | `setVar(name, value)`, `getVar(name, fallback)`, `print(value)` |

`sprite()` and `animated()` load any atlas format: Sparrow, Starling, TexturePacker XML or JSON, Aseprite, Sprite Sheet Packer, libGDX, Adobe Animate and plain images. Ease names are the `FlxEase` names, like `quadOut` or `elasticInOut`.
