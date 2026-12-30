# MultiSlice Lua functions

MultiSlice runs Psych Engine Lua scripts and adds the functions below.

## Language

| Function | Result |
| --- | --- |
| `getLanguage()` | Current language code, like `pt-BR` |
| `getLanguageName()` | Current language name in that language |
| `getLanguages()` | Table with the codes the game offers |
| `setLanguage(code)` | Changes the language, returns `false` if it is not available |
| `translate(key, params, default)` | Translated text, with `{name}` placeholders filled from `params` |
| `translatePlural(key, count, params, default)` | Translated text with the right plural form |
| `hasTranslation(key)` | Whether the key exists |
| `addTranslations(code, table)` | Adds keys to a language, for example `addTranslations('pt-BR', {['mymod.title'] = 'Meu Mod'})` |
| `formatNumber(value, decimals)` | Number with the separators of the current language |
| `formatPercent(value, decimals)` | `0.5` becomes `50%` |
| `removeAccents(text)` | `Opções` becomes `Opcoes`, for fonts without accents |

## Math

`lerp(a, b, t)`, `clamp(value, min, max)`, `remap(value, start1, stop1, start2, stop2)`, `roundDecimal(value, decimals)`, `snapTo(value, step)`, `pingPong(value, length)`, `smoothStep(edge0, edge1, x)`, `distance(x1, y1, x2, y2)` and `angleBetween(x1, y1, x2, y2)` (in degrees).

## Text

`stringReplace(text, from, to)`, `stringContains(text, part)`, `stringUpper(text)`, `stringLower(text)`, `stringCapitalize(text)`, `stringLength(text)` (counts accented letters as one), `stringFormat('Hi {name}', {name = 'BF'})` and `stringPad(text, length, fill, right)`.

## Data

| Function | Result |
| --- | --- |
| `jsonEncode(table, pretty)` | JSON text |
| `jsonDecode(text)` | Lua table, or `nil` if the text is not valid JSON |
| `getClipboard()` / `setClipboard(text)` | Reads or writes the clipboard |

## Compiled scripts

| Function | Result |
| --- | --- |
| `compiledClassExists(name)` | Whether a loaded compiled (cppia) script provides the class |
| `callCompiled(name, function, {args})` | Calls a static function of that class and returns its result |
| `getCompiledField(name, field)` / `setCompiledField(name, field, value)` | Reads or writes a static field |

See [CPPIA.md](CPPIA.md) for how to make them.

## Device

| Function | Result |
| --- | --- |
| `getFPS()` | Current frames per second |
| `getFramerateCap()` | FPS limit from the options |
| `getMemoryMB()` | Memory used by the game |
| `getBatteryLevel()` | Battery percent, `-1` without a battery |
| `isCharging()` | Whether the device is charging |
| `isInBackground()` | Whether the app is in the background |
| `vibrate(seconds, strength)` | Vibrates on phones that support it, respecting the haptics option |
| `vibratePattern(steps or preset)` | Plays `{{seconds, strength, sharpness}, ...}` (strength `0` is a pause) or a preset: `heartbeat`, `explosion`, `countdown`, `success`, `failure` |
| `vibrateBeats(count, ?bpm)` | Pulses on the beat, the first of every four stronger. Uses the song BPM by default |
| `vibratePrimitive(name, ?scale)` | `click`, `thud`, `spin`, `quick_rise`, `slow_rise`, `quick_fall`, `tick` or `low_tick`. Real primitives on Android 12+ |
| `playHapticFile(path)` | Plays an Apple `.ahap` file, converted on Android |
| `startRumble(?strength, ?sharpness, ?pulse)` / `stopRumble()` | Vibration that keeps going until stopped, a state switch or the app pausing. `pulse` beats it on and off |
| `getWindowTitle()` / `setWindowTitle(text)` | Window title on desktop |
| `getTimestamp()` | Seconds since 1970 |

## Effects

| Function | Result |
| --- | --- |
| `doTweenScale(tag, object, scale, duration, ease, scaleY)` | Tweens the scale |
| `doTweenCameraScroll(tag, camera, x, y, duration, ease)` | Moves a camera |
| `doTweenCameraAngle(tag, camera, angle, duration, ease)` | Rotates a camera |
| `doTweenCameraAlpha(tag, camera, alpha, duration, ease)` | Fades a camera |
| `objectShake(object, intensity, duration)` | Shakes an object |
| `objectFlash(object, color, duration)` | Flashes a color and returns to the original |
| `objectPop(object, amount, duration, ease)` | Grows and shrinks back, good for beats |
| `objectExists(object)` | Whether the object exists |
| `setObjectVisible(object, visible)` | Shows or hides an object |

Tweens with a tag call `onTweenCompleted(tag)` when they finish, like the Psych ones.

## System colors

On Android 12 and newer, `getSystemAccentColor(fallback)` gives the Material You accent color, `getSystemColor(palette, shade, fallback)` reads any system color (`accent1`, `accent2`, `accent3`, `neutral1`, `neutral2`, shades from 0 to 1000), `hasSystemColors()` tells if they exist and `isSystemDarkMode()` tells if the phone is in dark mode. Other platforms return the fallback.

## Audio effects

Effects work on native builds. The target can be `music` (or `inst`), `vocals`, `player`, `opponent`, `song` (music and vocals) or a sound tag from `playSound`.

```lua
addAudioEffect('muffle', 'song', 'lowpass', {cutoff = 600})
tweenAudioEffect('muffle', 'cutoff', 20000, 2, 'quadOut')
addAudioEffect('crunch', 'opponent', 'bitcrush', {bits = 6, downsample = 4})
addAudioEffect('level', 'music', 'meter')
addAudioEffect('place', 'song', 'profile', {profile = 'cave', amount = 0.8})
local peak = getAudioLevel('level')
removeAudioEffect('crunch')
```

Types: `lowpass`, `highpass`, `bandpass` (`cutoff`, `order`), `notch` (`frequency`, `q`), `peak` (`frequency`, `gainDB`, `q`), `lowshelf`, `highshelf` (`frequency`, `gainDB`, `slope`), `delay`/`echo` (`delay` in seconds, `decay`), `reverb` (`roomSize`, `damping`, `width`, `wet`, `dry`, `mode`), `gain` (`gain`, `db`, `muted`, `smoothing`), `pan` (`pan`), `width` (`width`, 0 to 2), `bitcrush` (`bits`, `downsample`, `mix`), `distortion` (`drive`, `mix`, `output`), `meter` (`decay`), `compressor` (`threshold`, `ratio`, `attack`, `release`, `makeup`), `limiter` (`ceiling`, `release`), `tremolo` (`rate`, `depth`, `stereoPhase`), `gate` (`threshold`, `attack`, `release`, `hold`) and `profile` (`profile`, `amount` 0 to 1, `mix` 0 to 1), a whole sound with one name, such as `hall`, `club` or `radio`. The names are in [MENUS.md](MENUS.md#song-sounds-in-freeplay).

`getAudioGainReduction(tag)` returns the compressor reduction in dB. `syncAudioEffect(tag, ?bpm, ?beatsPerCycle)` locks a tremolo to the song BPM.

Other functions: `setAudioEffect(tag, field, value)`, `getAudioEffect(tag, field)`, `setAudioEffectEnabled(tag, enabled)`, `clearAudioEffects(target)`, `audioEffectExists(tag)`, `getAudioEffectTypes()`, `getAudioEffectFields(type)` and `getAudioLevel(tag, decibels)`. Effects are removed when the state changes. In HScript use `AudioEffects.add(tag, target, type, params)` or the `audioEffect`, `setAudioEffect` and `removeAudioEffect` helpers.

## Music playlists

Playlists play on the low latency engine, next to the song audio. Tracks are music keys or file paths. Times are in seconds.

```lua
playPlaylist('menu', {'freakyMenu', 'mods/mymod/music/extra.ogg'}, {crossfade = 2, shuffle = true, repeat = 'all', volume = 0.8, pauseMusic = true})

function onPlaylistTrack(tag, index, track)
  debugPrint(tag .. ' now playing ' .. track)
end
```

`repeat` can be `all`, `one` or `none`. Other functions: `playlistNext(tag)`, `playlistPrevious(tag)`, `pausePlaylist(tag)`, `resumePlaylist(tag)`, `setPlaylistVolume(tag, volume)`, `stopPlaylist(tag, fadeSeconds)`, `getPlaylistTrack(tag)`, `getPlaylistTime(tag)` (milliseconds) and `isPlaylistPlaying(tag)`. `onPlaylistFinished(tag)` runs when the list ends. Playlists stop when the state changes.

## Video sync

`syncVideoToSong(offset)` keeps the video from `startVideo` in step with the song. It follows the song position and playback rate, seeks when the video falls too far behind and pauses the video while the song is paused. `offset` is the song position in milliseconds where the video starts; without it the video keeps its current place.

```lua
function onSongStart()
  startVideo('background', false, true)
  syncVideoToSong(0)
end
```

`stopVideoSync()` turns it off and `getVideoDrift()` returns how far the video is from the song in milliseconds. In HScript, call `syncToSong(offset)` on any `FunkinVideoSprite`, or `syncTo(getTime, offset, getRate)` and `syncToSound(sound, offset)` on any `FlxVideoSprite`.

## Sharing and controllers

On iOS and macOS, `shareText(text, url)` and `shareFile(path, text)` open the system share sheet and return `true`. `getControllerNames()` lists the connected controllers on every platform. `getControllerBattery(index)` (0 to 1, or -1) and `setControllerLight(index, color)` work with Apple controller support.

## Mod data

Each mod gets its own saved data, kept between sessions in the game's storage folder.

```lua
local plays = incrementModData('plays')
if getModData('beatSecret', false) then
  debugPrint('Welcome back! Play count: ' .. plays)
end
setModData('lastSong', songName)
```

`getModData(key, default)`, `setModData(key, value)`, `removeModData(key)`, `incrementModData(key, amount)` and `getModDataKeys()` use the mod that owns the script; pass a mod id as the last argument to read another mod's data. `getModId()` gives the current mod, `isModLoaded(id)` and `getLoadedMods()` list the loaded mods, and `getModFileOwner(path)` tells which mod provides a file. In HScript use `ModStorage`, `ModConflicts` and `ModDependencyGraph` from Polymod. The dev console has `modconflicts` and `moddeps`.

## Adaptive quality

`startAdaptiveQuality(levels, targetFps, startLevel)` follows the frame rate and calls `onQualityChange(level, previous)` when the game should use more or fewer effects. Level `levels - 1` is the best one.

```lua
function onCreatePost()
  startAdaptiveQuality(3, 60)
end

function onQualityChange(level)
  setProperty('rain.visible', level >= 1)
  setProperty('grain.visible', level >= 2)
end
```

`getQualityLevel()`, `setQualityLevel(level)`, `stopAdaptiveQuality()` and `getAverageFPS()` are also there. It stops when the state changes.

## Object order

`moveObjectToFront(object)`, `moveObjectToBack(object)`, `moveObjectBefore(object, other)`, `moveObjectAfter(object, other)` and `swapObjectOrder(object, other)` change the draw order. Objects inside the stage are ordered by `zIndex`, everything else by its place in the state.

## Texture atlases

These work on sprites loaded from an Adobe Animate texture atlas.

| Function | What it does |
| --- | --- |
| `getAtlasFrameLabels(object)` | List of the frame labels |
| `getAtlasSymbols(object)` | List of the symbols in the library |
| `playAtlasLabel(object, label, force, looped)` | Adds the label as an animation if needed and plays it |
| `playAtlasSymbol(object, symbol, force, looped)` | Adds the symbol as an animation if needed and plays it |
| `getAtlasCurrentLabel(object)` | The frame label at the current frame |
| `setAtlasLayerVisible(object, layer, visible)` | Shows or hides a layer by name or index |
| `swapAtlasSymbol(object, symbol, replacement)` | Draws another symbol wherever `symbol` is used, leave `replacement` out to undo |
| `setAtlasSymbolFrame(object, symbol, frame)` | Keeps a nested symbol on one of its own frames, like a mouth or a face. Leave `frame` out to undo |
| `setAtlasSymbolLabel(object, symbol, label)` | Same, using one of the symbol's frame labels |
| `getAtlasSymbolLabels(object, symbol)` | The frame labels inside a symbol |
| `getAtlasSymbolPosition(object, symbol)` | `{x, y, angle}` of the symbol's pivot in the world, or `nil` until it is drawn. The first call starts tracking it |
| `attachToAtlasSymbol(tag, object, symbol, ?offsetX, ?offsetY, ?followAngle)` / `detachFromAtlasSymbol(tag)` | Keeps a sprite on a symbol of an atlas every frame, for example a flash on a gun |
| `setAtlasSymbolVisible(object, symbol, visible)` | Shows or hides every use of a symbol |
| `setAtlasSymbolColor(object, symbol, color, alpha)` | Tints every use of a symbol, leave `color` out to clear |
| `clearAtlasSymbolChanges(object)` | Removes all symbol swaps, hides and tints |

## Game

`getAccuracy()` (from 0 to 1), `getSongProgress()` (from 0 to 1), `isBotPlay()`, `isPracticeMode()`, `isStoryMode()`, `getCurrentDifficulty()` and `getCurrentVariation()`.

## Live objects

`getObject(path)` returns the real object behind a tag or property path, instead of a copy. Reading and writing its fields and calling its methods changes the game directly.

```lua
local bf = getObject('boyfriend')
bf.x = bf.x + 50
bf:playAnimation('hey', true)
print(bf.animation.curAnim.name)

local notes = getObject('playerStrumline.notes.members')
print(#notes)
```

`getGame()` returns PlayState, `getCurrentState()` returns the current state and `getConductor()` returns the conductor.

- Fields that hold other objects or lists are live objects too, and lists start at 1 like Lua tables.
- Methods work with `obj:method()` and `obj.method(obj)`.
- Live objects can be passed back to any function that takes an object.
- `tostring(obj)` shows its class, and `==` compares the real objects.
- `isObject(value)` tells if a value would become a live object, and `getLiveObjects()` counts the live objects that exist.
- Errors from live objects are written to the log instead of stopping the script.

## Luau scripts

Scripts that end in `.luau` run in Luau, the language of Roblox, with the same functions and callbacks as `.lua` scripts. They also have types, `continue`, `+=`, text like `` `score: {score}` ``, `task.wait`, `Vector3`, `CFrame`, `TweenService` and the rest of what Roblox scripts use.

```lua
--!native
local UserInputService = game:GetService("UserInputService")
local bf = getObject("boyfriend")

UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.Space then
		bf.x += 50
		task.wait(0.2)
		bf.x -= 50
	end
end)
```

- `--!native` in the first line turns the script into machine code on Windows, Linux, macOS and Android, for scripts that do a lot of math. On iOS the line does nothing.
- `getObject`, `getGame`, `getCurrentState` and `getConductor` return the real objects, as in Lua.

## LuaJ scripts

Scripts that end in `.luaj`, `.luajx`, `.luajxx` and `.luajg` have shorter syntax, classes, waits, modcharts, 3D and the objects of the game as variables. See [LUAJ.md](LUAJ.md).

## Functions as values

Lua functions can be passed straight to these functions, no tags needed:

```lua
local id = setTimeout(1.5, function() playSound('confirmMenu') end)
setInterval(0.5, function(loop) debugPrint('tick ' .. loop) end, 4)
callLater(function() setProperty('boyfriend.alpha', 1) end)
clearTimer(id)

tweenObject('dad', {x = 200, alpha = 0.5}, 1, 'quadOut', function()
  debugPrint('dad arrived')
end)

on('onBeatHit', function()
  objectPop('iconP1', 0.2, 0.15)
end)
```

| Function | What it does |
| --- | --- |
| `setTimeout(seconds, fn)` | Calls `fn` once after the time, returns an id |
| `setInterval(seconds, fn, loops)` | Calls `fn(loop)` every interval, `loops` 0 means forever, returns an id |
| `callLater(fn)` | Calls `fn` on the next frame |
| `clearTimer(id)` | Stops a timer made by the functions above |
| `tweenObject(object, values, duration, ease, fn)` | Tweens any fields of an object, like `x`, `alpha` or `angle`, and calls `fn` at the end; returns an id |
| `cancelTweenObject(id)` | Stops a tween made by `tweenObject` |
| `on(callback, fn)` | Runs `fn` every time the game calls that callback (`onBeatHit`, `onUpdate`, `goodNoteHit`...), with the same arguments, next to a normal `function onBeatHit()` |
| `off(callback, fn)` | Removes one listener, or all of them for that callback when `fn` is missing |

A listener that returns `Function_Stop` stops the event, like the normal callback. Timers and listeners stop when the script closes.

## Modules

`require` loads Lua files from mods, so a script can be split into several files:

```lua
local utils = require('utils')
local colors = require('libs.colors')
```

`require('libs.colors')` looks for `libs/colors.lua` (or `libs/colors/init.lua`) next to the script, then in `scripts/`, the mod root and `data/scripts/`.

## Tables and classes

These work on the `table`, `string` and `math` libraries of every `.lua` script:

| Function | What it does |
| --- | --- |
| `table.map(t, fn)`, `table.filter(t, fn)`, `table.reduce(t, fn, start)`, `table.each(t, fn)` | Go through a table with a function |
| `table.copy(t)`, `table.deepcopy(t)`, `table.merge(t, ...)` | Copy and join tables |
| `table.contains(t, value)`, `table.indexOf(t, value)`, `table.count(t)`, `table.isEmpty(t)` | Look inside a table |
| `table.reverse(t)`, `table.slice(t, first, last)`, `table.shuffle(t)`, `table.keys(t)`, `table.values(t)` | Build a new list, `shuffle` changes the same one |
| `string.split`, `trim`, `contains`, `startsWith`, `endsWith`, `capitalize`, `padStart`, `padEnd`, `lines` | Also as methods, like `(' a '):trim()` |
| `math.clamp`, `lerp`, `round`, `sign`, `map`, `wrap`, `distance`, `angle` | Common math |

`class(name, parent)` makes objects:

```lua
local Bullet = class('Bullet')
function Bullet:init(x) self.x = x end
function Bullet:move(speed) self.x = self.x + speed end

local shot = Bullet(100)
shot:move(20)
print(shot.x, shot:is(Bullet))
```

## Errors

Script errors show the file, the line and the functions that led to it, plus a `locals:` line with the variables of the function that failed. When a function does not exist, the error suggests the closest name:

```
attempt to call global 'makeLuaSprit' (a nil value), did you mean 'makeLuaSprite'?
```

A script that gets stuck in an endless loop while loading or in `onCreate` is stopped after 15 seconds, so it does not freeze the game.

## Callbacks

| Callback | When |
| --- | --- |
| `onLanguageChange(code)` | The player changes the language |
| `onAppBackground()` | The game goes to the background on mobile |
| `onAppForeground(seconds)` | The game comes back, with the seconds spent away |
| `goodNoteHitPre(id, direction, type, isSustain)` | Before `goodNoteHit` |
| `opponentNoteHitPre(id, direction, type, isSustain)` | Before `opponentNoteHit` |
| `onSpawnNote(id, direction, type, isSustain, strumTime)` | A note appears on the strumline |
| `onGhostTap(direction)` | A key is pressed with no note to hit while ghost tapping is on |
| `onEventPushed(name, value1, value2, strumTime)` | Once per event name when the song loads |
| `eventEarlyTrigger(name, value1, value2, strumTime)` | For every event when the song loads, return milliseconds to run it earlier |
| `preUpdateScore(miss)` | Before the score text updates, return `Function_Stop` to keep it |
| `onGameOverStart()` | The game over screen opens |
| `onGameOverConfirm(retry)` | The player retries (`true`) or leaves (`false`) from the game over screen |
