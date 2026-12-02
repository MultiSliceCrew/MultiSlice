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
| Gameplay | `health()`, `setHealth(value)`, `addHealth(value)`, `score()`, `addScore(value)`, `misses()`, `combo()`, `accuracy()`, `botplay()` |
| Notes | `strumline(player)`, `strum(index, player)`, `notesOnScreen(player)`, `scrollSpeed(player)`, `setScrollSpeed(value, duration, ease, 'both' / 'player' / 'opponent')` |
| Characters | `character('bf' / 'dad' / 'gf' / id)`, `playAnim(character, animation, force)` |
| Camera control | `focusOn(x, y, duration, ease)`, `focusCharacter(character, duration, ease)`, `resetCamera()`, `setBop(intensity, beatsPerBop)` |
| Shaders | `shader(name)` loads `shaders/name.frag` and `.vert`, `applyShader(spriteOrCamera, shader)`, `clearShaders(target)`, `setShaderValue(shader, uniform, value)` |
| Events | `on(event, callback, priority)`, `emit(event, args)` (same bus as `ScriptEvents`) |
| Save | `save(key, value)` and `load(key, fallback)` keep values between sessions |
| Utility | `formatTime(seconds)`, `remap(value, fromMin, fromMax, toMin, toMax)`, `wave(speed, amplitude, offset)` follows the song position |
| Debugging | `profile(true)` starts the script profiler, `profileReport()` lists the slowest script functions |
| Shared data | `setVar(name, value)`, `getVar(name, fallback)`, `print(value)` |

`sprite()` and `animated()` load any atlas format: Sparrow, Starling, TexturePacker XML or JSON, Aseprite, Sprite Sheet Packer, libGDX, Adobe Animate and plain images. Ease names are the `FlxEase` names, like `quadOut` or `elasticInOut`.

## Modules

A module is a script that receives events everywhere in the game. Besides every event callback, modules can talk to each other, own their timers and tweens, filter where they run and keep their own save data.

```haxe
import funkin.modding.module.Module;
import funkin.play.PlayState;
import funkin.ui.freeplay.FreeplayState;

class ComboCounter extends Module
{
  var best:Int = 0;

  public function new()
  {
    super('combo-counter', 1000, {
      states: [PlayState, FreeplayState],
      tags: ['hud']
    });
  }

  override function onReady():Void
  {
    best = load('best', 0);
  }

  override function onNoteHit(event)
  {
    super.onNoteHit(event);
    send('combo', {value: PlayState.instance.combo});
  }

  override function onSongEnd(event)
  {
    super.onSongEnd(event);
    save('best', best);
    wait(1.5, function() callModule('results-popup', 'show', [best]));
  }

  override function onModuleMessage(sender:String, name:String, data:Dynamic):Void
  {
    if (name == 'reset') best = 0;
  }
}
```

| Group | Members |
| --- | --- |
| Filters | `states`, `excludedStates`, `state`, `tags`, `hasTag(tag)`, `addTag(tag)`, `removeTag(tag)` |
| Lifecycle | `onReady()` after every module was created, `onActivate()`, `onDeactivate()`, `active`, `priority` |
| Messages | `send(name, data, target)` returns how many modules received it, `onModuleMessage(sender, name, data)` |
| Other modules | `getModule(id)`, `callModule(id, method, args)`, `getModuleVar(id, name, fallback)`, `setModuleVar(id, name, value)` |
| Timers | `wait(seconds, callback)`, `every(seconds, callback, loops)`, `tween(target, values, duration, ease, onComplete, delay)`, `cancelAll()` |
| Save | `save(key, value)`, `load(key, fallback)`, `hasSaved(key)`, `clearSave()` |

Timers and tweens made with the module functions are cancelled when the module is destroyed or reloaded, and their callbacks are skipped while the module is inactive. Module save data is stored per module ID and survives game restarts.

`ModuleParams` accepts `state`, `states`, `excludedStates`, `tags` and `active`. With `states`, the module only receives events while one of those states is open; `excludedStates` blocks events in the listed states.

`ModuleHandler` can be used from any script:

| Function | Description |
| --- | --- |
| `listModules()` | Module IDs in priority order |
| `hasModule(id)`, `isModuleActive(id)`, `toggleModule(id)` | Query and toggle modules |
| `activateModule(id)`, `deactivateModule(id)` | Turn a module on or off |
| `getModulesWithTag(tag)`, `setTagActive(tag, active)` | Work with groups of modules |
| `createModule(className, id)` | Create a scripted module at runtime; it gets `onCreate` and `onReady` right away |
| `removeModule(id)` | Destroy a module and cancel its timers |
| `sendMessage(sender, name, data, target)` | Send a message from anywhere |

## Script events

`ScriptEvents` is imported in every script. It sends events between scripts, and between scripts and the game:

```haxe
ScriptEvents.on('bossPhase', function(phase) trace('phase ' + phase));
ScriptEvents.on('bossPhase', function(phase) return phase < 3, 10);
var allowed = ScriptEvents.emit('bossPhase', [2]);
```

- `on(name, callback, priority)` and `once(...)` add a listener. Higher priorities run first.
- `emit(name, args)` returns `false` when a listener returned `false`. `collect(name, args)` returns every result.
- `off(name, callback)` removes listeners. They are all cleared when scripts reload.

## Safety and debugging

- Errors show the scripted call stack, for example `at MyStage.onBeatHit`.
- Loops that run for more than 5 seconds and recursion deeper than 2000 calls are stopped with an error instead of freezing the game.
- `?.` skips the whole chain: `game?.camHUD.zoom` is `null` when `game` is `null`.
- `throw` keeps the thrown value, and `catch (e:Type)` only catches values of that type, trying each catch in order. `catch (e)` catches anything.
