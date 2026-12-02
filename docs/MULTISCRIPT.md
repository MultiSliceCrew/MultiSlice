# MultiScript in MultiSlice

MultiSlice runs MultiScript files during gameplay:

- **`.ms`** files are source code.
- **`.mss`** files are compiled scripts. Make them with `haxelib run multiscript compile`.

The language itself is documented in the [multiscript repository](https://github.com/MultiSliceCrew/multiscript).

## Where scripts are loaded from

- `scripts/`
- `data/scripts/`
- `scripts/songs/<song id>/`
- `data/songs/<song id>/scripts/`
- `scripts/stages/<stage id>/`

## Globals

- **Game state:** `game` (the current PlayState), `scriptPath`, `curBeat`, `curStep`.
- **Flixel:** `FlxG`, `FlxSprite`, `FlxText`, `FlxTween`, `FlxEase`, `FlxTimer`, `FlxMath`.
- **MultiSlice classes:** `FunkinSprite`, `FunkinSound`, `Conductor`, `Paths`, `Preferences`, `PlayState`, `Constants`.
- **`color(...)`:** takes `r, g, b[, a]`, or a string like `"#FF00FF"`.

Other Haxe classes can be imported with `import package.ClassName`. Imports from `sys`, `Sys`, `cpp.Lib`, `cpp.NativeSys`, `haxe.io.Process`, `lime.system.System` and `polymod` are blocked.

## Callbacks

These are called in this order:

1. `onCreate()` and `onCreatePost()`
2. `onUpdate(elapsed)` and `onUpdatePost(elapsed)` every frame
3. `onBeatHit(beat)` and `onStepHit(step)`
4. `onDestroy()` when the song ends

Every other script event calls `on` + the event name in camel case, with the event as its argument:

- `onNoteHit(event)`
- `onNoteMiss(event)`
- `onSongStart(event)`
- `onSongEnd(event)`
- `onCountdownStart(event)`
- `onPause(event)`
- `onGameOver(event)`
- and so on.

Return `false` from a callback to cancel a cancelable event.

## Timers, events and limits

- `after(seconds, fn)` and `every(seconds, fn)` run with the game clock, so they pause with the game. `cancel(id)` stops one.
- `on(name, fn)`, `once(name, fn)` and `emit(name, ...args)` send events between every MultiScript loaded in the song.
- Errors show the script call stack in the error popup.
- A single call is stopped after 5 seconds, so an endless loop cannot freeze the game.
- When the song ends, `onDestroy()` is called and the timers and listeners of the script are removed.

```js
var bop

fun onCreate() {
  bop = new FunkinSprite(100, 100)
  bop.makeGraphic(80, 80, color("#B98CFF"))
  game.add(bop)
}

fun onBeatHit(beat) {
  if (beat % 2 == 0) FlxTween.tween(bop, {angle: bop.angle + 90}, 0.2, {ease: FlxEase.quadOut})
}

fun onNoteMiss(event) {
  print("missed", event.note.noteData.getDirection())
}
```
