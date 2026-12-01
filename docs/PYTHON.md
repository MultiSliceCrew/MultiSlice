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
- Values cross as JSON: numbers, strings, booleans, `None`, lists and dicts.
- Scripts cannot use `os` or open files, and code that runs for more than 3 seconds without returning is stopped.
- `addLuaScript("name.py")` and `removeLuaScript` work for Python scripts too.
