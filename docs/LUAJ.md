# LuaJ scripts

LuaJ is Lua 5.5 with shorter syntax, classes, waits and the objects of the game used directly from the script. It comes from the [luaj](https://github.com/MultiSliceCrew/luaj) library, and a `.lua` script works the same if you change its extension to `.luaj`.

| Extension | What it is |
| --- | --- |
| `.luaj` | Songs, stages, characters, events, note types and menus |
| `.luajx` | The same, plus `class`, `switch`, `try`, `enum` and `final` |
| `.luajxx` | The same as `.luajx`, with modcharts ready to use |
| `.luajg`, `.luajgx` | Global scripts: they run in every menu and song without restarting |

The files go in the same folders as `.lua` scripts (see [LUA.md](LUA.md) and [MENU_SCRIPTS.md](MENU_SCRIPTS.md)). Global scripts go in `scripts/`. The functions and callbacks of [LUA.md](LUA.md) all work.

```lua
function onSongStart()
	untilBeat(16)
	FlxTween.tween(bf, {alpha: 0.5}, 1, {onComplete: t -> bf.alpha = 1})
	wait(2)
	health += 0.1
	camGame.zoom += 0.1
end
```

## Syntax

| Write | Means |
| --- | --- |
| `x += 1`, `x++`, `a \|\|= 5`, `a &&= 5`, `a ??= 5` | Changes the value of the variable |
| `a != b`, `!a`, `a && b`, `a \|\| b`, `a ?? b` | As in Haxe |
| `condition ? 1 : 2` | One value or the other (with a space before `:`) |
| `obj?.field`, `obj?:method()` | `nil` if `obj` is `nil`, not an error |
| `` `Hi {name}, {health * 50, 0}%` `` | Text with values, and how many decimals |
| `x -> x * 2`, `(a, b) -> do ... end` | Short functions |
| `function f(x: Int, y: Float = 5): Bool` | Types (only to read) and default values |
| `[1, 2, 3]`, `["a" => 1]` | Lists and maps |
| `for (note in notes) do`, `for (key => value in map) do` | Goes through the values, as in Haxe |
| `for i, note in notes do` | The same with the position (`for i in notes` is only the position) |
| `[for (i in 0...4) i * 2]`, `[for (n in notes) if n.y > 0 do n]` | A list made by a loop |
| `{...a, 3}`, `f(...list)` | Puts the values of a list in another, or in a call |
| `for i in 0...10 step 2 do` | From 0 to 8, two by two |
| `continue`, `import a.b.Class as Name`, `new Class()` | As in Haxe |

And in `.luajx`:

```lua
enum Mood HAPPY, ANGRY end

class Boss extends FlxSprite
	life: Int = 100
	function new(x, y)
		super(x, y)
		this.loadGraphic(Paths.image("boss"))
	end
	function hit(damage = 10) this.life -= damage end
	get dead -> this.life <= 0
end

switch curBeat
	case 0...16 then print("intro")
	case 16, 32 then print("drop")
	default print("other")
end

local name = switch mood case Mood.HAPPY then "happy" default "angry" end

try loadSomething() catch e print(e) end
final speed = 5
```

## Waits

Any function can wait, and the game keeps running.

| Function | What it does |
| --- | --- |
| `wait(seconds)`, `waitBeat(n)`, `waitStep(n)` | Waits that long |
| `untilBeat(n)`, `untilStep(n)` | Waits for that beat or step |
| `waitFor("onSongStart")` | Waits for a callback |
| `after(seconds, fn)`, `every(seconds, fn)`, `spawn(fn)` | Runs a function later, again and again, or on its own |
| `cancel(task)` | Stops what the three above returned |
| `on("beatHit", fn)`, `off("beatHit", fn)` | Adds or removes a function for a callback |
| `once("beatHit", fn)` | Runs the function the next time only |

## Objects of the game

- Fields of the song are variables: `health`, `boyfriend` (or `bf`), `dad`, `camHUD`, `songSpeed`...
- `health += 0.1` changes the game, because the script read `health` first. `health = 5` in a script that never read it makes a variable of the script, and `game.health = 5` always changes the game.
- Anything made with a tag is a variable too: after `makeLuaSprite("bg", ...)` use `bg.alpha = 0.5`.
- Classes do not need `import`: `FlxSprite`, `FlxTween`, `FlxColor.RED`, `Paths`, `Conductor`...
- Methods work with `:` and with `.`, and lists start at 1.
- `is(obj, FlxSprite)` tells if an object is of a class, and `typeof(obj)` gives its name.

Scripts cannot use the classes that HScript cannot use either (files, programs, network), cannot write files, and stop after 10 seconds in a loop that never ends.

## Modcharts (`.luajxx`)

```lua
ease {8, 4, "quadOut", 1, "drunk"}
ease {16, 2, "expoOut", 1, "reverse", player = 1}
set {32, 0.5, "tipsy"}
add {32, 1, "cubeOut", 360, "confusion"}
func {40, () -> cameraFlash("game", "FFFFFF", 1)}
func {40, 8, beat -> camHUD.angle = math.sin(beat) * 5}
reset {64, 2, "quadOut"}
```

The numbers are the beat and how many beats it takes. `player` is 0 for the opponent and 1 for the player. The modifiers are the ones of the Modchart Editor (`listModifiers()` shows them), and the ones a mod adds with `registerModifier`. `mod("drunk")` gives the value now and `mod("drunk", 0.5)` changes it.

`chart()` gives the notes of the song, and `chart("file.sm", "Hard")` the ones of a chart file: `{bpm, speed, notes}`, where each note has `time`, `beat`, `lane` (0 to 3), `length`, `player` and `type`.

## 3D

```lua
function onCreatePost()
	world = scene3D {sky = "182848", camera = {0, 3, 9, look = {0, 1, 0}}}
	world:light {"sun", angle = {-50, 30}, shadow = true}
	world:floor {width = 30, depth = 30, image = "grass", tile = 8}
	house = world:model {"house", 4, 0, -2, scale = 2}
	ball = world:ball {0, 6, 0, mass = 1, bounce = 0.8, onHit = other -> print("bump")}
	turn3D(dad, {angle = {0, 40}, shade = 0.5}):move({angleY = -40}, 2)
end
```

A scene goes behind the characters and covers the stage, or goes in front of everything with `front = true`. It has `cube`, `floor`, `wall`, `sphere` (or `ball`), `cylinder`, `cone`, `torus`, `capsule`, `model` (`.glb`, `.gltf`, `.obj` in `models/`), `sprite`, `text`, `light` and `group`. The [luaj guide](https://github.com/MultiSliceCrew/luaj#3d) lists every option.

## Global scripts (`.luajg`)

| Callback | When |
| --- | --- |
| `onCreate()` | When the mods load |
| `onStateCreatePost(name)` | A menu or a song opened, like `MainMenuState` or `PlayState` |
| `onStateSwitch(name)` | That menu or song is closing |
| `onUpdate`, `onBeatHit`, `onStepHit` | Always |
| The others | During songs, and in the menus of [MENU_SCRIPTS.md](MENU_SCRIPTS.md) |

The objects of a menu are gone when it closes, so make them again in `onStateCreatePost`.

## Errors

Errors show on the screen with the file and the line, in English, Spanish or Portuguese, and say what you probably meant:

```
mods/MyMod/scripts/thing.luaj:12: a função 'setPropery' não existe (você quis dizer 'setProperty'?)
```

The Script Editor has templates for the three kinds, suggests the functions with their arguments and checks the syntax while you write.
