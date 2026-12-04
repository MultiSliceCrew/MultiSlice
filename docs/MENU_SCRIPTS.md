# Menu Scripts

`MainMenuState` and `FreeplayState` can be changed by mods with Lua, HScript and `.hxc` scripted classes.

## Where scripts go

Lua (`.lua`, `.luau`, `.py`) and HScript (`.hx`, `.hscript`, `.hxs`) files are loaded from any of these folders, in every enabled mod:

- `scripts/states/<StateName>/`
- `data/states/<StateName>/`
- `states/<StateName>/`
- `scripts/menus/<StateName>/`

`<StateName>` is `MainMenuState` or `FreeplayState`.

## Callbacks

| Callback | States | Notes |
| --- | --- | --- |
| `onCreate()` | both | Before the menu items or song list are built |
| `onCreatePost()` | both | After the state finished `create` |
| `onUpdate(elapsed)` / `onUpdatePost(elapsed)` | both | |
| `onBeatHit(beat)` / `onStepHit(step)` | both | |
| `onSelectItem(index, id)` | main menu | |
| `onAcceptItem(index, id)` | main menu | Return `Function_Stop` to cancel |
| `onCustomItem(id)` | main menu | Items added with `addMenuItem`. Return `Function_Stop` to keep the menu locked, for example when switching state |
| `onSelectSong(index, songId)` | freeplay | |
| `onChangeDifficulty(difficulty, variation)` | freeplay | |
| `onAcceptSong(songId, difficulty, variation)` | freeplay | Return `Function_Stop` to cancel |
| `onFavorite(songId, favorite)` | freeplay | |
| `onBack()` | both | Return `Function_Stop` to cancel |
| `onTweenCompleted(tag)` / `onTimerCompleted(tag, loopsDone, loopsLeft)` | both | |
| `onDestroy()` | both | |

## Lua functions

Properties: `getProperty`, `setProperty`, `getPropertyFromClass`, `setPropertyFromClass`, `callMethod`, `callMethodFromClass`. Paths start at the state, or at a tag created by the script (`getProperty('bg.alpha')`, `setProperty('myText.text', 'Hi')`).

Objects: `makeLuaSprite`, `makeAnimatedLuaSprite`, `makeGraphic`, `loadGraphic`, `addAnimationByPrefix`, `addAnimationByIndices`, `playAnim`, `scaleObject`, `setGraphicSize`, `setScrollFactor`, `screenCenter`, `setObjectOrder`, `getObjectOrder`, `moveObjectToFront`, `moveObjectToBack`, `moveObjectBefore`, `moveObjectAfter`, `swapObjectOrder`, `addLuaSprite`, `removeLuaSprite`, `luaSpriteExists`.

Text: `makeLuaText`, `setTextString`, `getTextString`, `setTextSize`, `setTextColor`, `setTextFont`, `setTextAlignment`, `setTextBorder`, `addLuaText`, `removeLuaText`.

Tweens and timers: `doTween`, `doTweenX`, `doTweenY`, `doTweenAlpha`, `doTweenAngle`, `doTweenZoom`, `doTweenColor`, `cancelTween`, `runTimer`, `cancelTimer`.

Input: `keyJustPressed`, `keyPressed`, `keyReleased` (`accept`, `back`, `up`, `down`, `left`, `right`), `keyboardJustPressed`, `keyboardPressed`, `keyboardReleased`, `mouseClicked`, `mousePressed`, `getMouseX`, `getMouseY`, `touchJustPressed`, `touchPressed`.

Other: `playSound`, `playMusic`, `cameraFlash`, `cameraShake`, `switchState`, `debugPrint`, `setVar`, `getVar`, `callOnScripts`, `setOnScripts`.

Main menu only: `addMenuItem(id, image)` (call it in `onCreate`), `getSelected`, `getSelectedId`, `getItemCount`, `selectItem`, `getMenuItem`, `openFreeplay`, `setInteractable`.

Freeplay only: `getSelected`, `getSelectedSong`, `getSongCount`, `getDifficulty`, `getVariation`, `getCharacter`, `changeSelection`, `selectSong`, `changeDifficulty`, `favoriteSong`, `getCapsule`.

```lua
function onCreate()
  addMenuItem('discord', 'menu/discord')
end

function onCreatePost()
  makeLuaText('hint', 'Hello from Lua', 400, 20, 20)
  addLuaText('hint')
end

function onCustomItem(id)
  if id == 'discord' then
    switchState('CreditsState')
    return Function_Stop
  end
end
```

## HScript

HScript files have `state`, `scripts`, `stateName`, `add`, `insert`, `remove`, `debugPrint`, `setVar`, `getVar`, `callOnScripts`, `setOnScripts`, `Function_Stop`, `Function_Continue`, and every state function listed above.

```haxe
function onCreatePost()
{
  var text = new FlxText(20, 60, 0, 'Hello from HScript', 24);
  add(text);
}

function onAcceptSong(songId, difficulty, variation)
{
  if (songId == 'test') return Function_Stop;
}
```

## Scripted classes (.hxc)

Extend `funkin.modding.menu.MenuScript` and pass the state name (or `*` for every menu) to `super`.

```haxe
import funkin.modding.menu.MenuScript;

class MyFreeplay extends MenuScript
{
  public function new()
  {
    super('FreeplayState');
  }

  override function onSelectSong(index:Int, songId:String):Void
  {
    scripts.showMessage('Selected ' + songId);
  }

  override function onBack():Bool
  {
    return false;
  }
}
```

Returning `true` from `onAcceptItem`, `onCustomItem`, `onAcceptSong` or `onBack` cancels them. `state` holds the running state.

Any script can also listen with `ScriptEvents.on('<StateName>.<callback>', function(state, ...args) {...})`. Returning `false` cancels.
