# Python scripts

MultiSlice runs Python scripts (`.py`) with the same functions and callbacks as Lua scripts, through `extension-python` (the pocketpy interpreter, Python 3 syntax).

Put `.py` files where Lua scripts go: `scripts/`, `data/scripts/`, `scripts/songs/<song>/`, `data/songs/<song>/`, `scripts/stages/<stage>/`, `stages/`, `custom_events/` and `custom_notetypes/`.

```python
hits = 0

def onCreate():
    makeLuaSprite("bg", "stages/stage/bg", -600, -200)
    addLuaSprite("bg", False)
    print("song:", songName)

def goodNoteHit(id, direction, noteType, isSustain, judgement):
    global hits
    if not isSustain:
        hits += 1
        setProperty("scoreTxt.text", "Hits: " + str(hits))

def onUpdate(elapsed):
    if keyboardJustPressed("SPACE"):
        playSound("confirmMenu")
```

- Every Lua function (`getProperty`, `setProperty`, `makeLuaSprite`, `doTweenX`, `runTimer`, ...) can be called the same way.
- Callbacks (`onCreate`, `onUpdate`, `onBeatHit`, `goodNoteHit`, `onEvent`, ...) have the same names and arguments.
- Return `Function_Stop` to cancel an event, like in Lua.
- `import helper` loads `helper.py` from `scripts/`, `data/scripts/`, `scripts/python/` or the mod root.
- Numbers, strings, booleans, `None`, lists, dicts, `bytes` and functions cross to the game and back.
- Python functions work as callbacks: `setTimeout(2, lambda: playSound("confirmMenu"))`, `every(0.5, tick)`, `on("beatHit", tick)`.
- Scripts cannot use `os` or open files, and code that runs for more than 3 seconds without returning is stopped.
- `addLuaScript("name.py")` and `removeLuaScript` work for Python scripts too.

## Coroutines

`coroutine(fn, *args)` runs a generator step by step, so a cutscene or a timed effect can be written top to bottom. It runs until the first `yield` right away, then continues every frame: a bare `yield` waits one frame and `yield 0.5` waits half a second.

```python
def countdown():
    for text in ["3", "2", "1", "GO!"]:
        setProperty("scoreTxt.text", text)
        yield 0.5
    setProperty("scoreTxt.text", "")

def onSongStart():
    coroutine(countdown)
```

`coroutine` returns an id for `stop_coroutine(id)`. `stop_coroutines()` stops all of them and `coroutine_count()` tells how many are running. An error inside a coroutine stops only that coroutine and shows up like any other script error.
