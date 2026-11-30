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

## Game

`getAccuracy()` (from 0 to 1), `getSongProgress()` (from 0 to 1), `isBotPlay()`, `isPracticeMode()`, `isStoryMode()`, `getCurrentDifficulty()` and `getCurrentVariation()`.

## Callbacks

| Callback | When |
| --- | --- |
| `onLanguageChange(code)` | The player changes the language |
| `onAppBackground()` | The game goes to the background on mobile |
| `onAppForeground(seconds)` | The game comes back, with the seconds spent away |
