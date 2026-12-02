# Psych Engine Mods

MultiSlice loads Psych Engine mods from the `mods` folder without any changes.

## How it works

When the game scans the mods folder, it finds folders that look like Psych Engine mods: they have a `pack.json`, or they have no `_polymod_meta.json` and have `weeks`, `characters`, `stages`, `custom_events` or `custom_notetypes` folders.

Each one is converted once into files MultiSlice can read. The converted files are written inside the same mod folder:

| Psych Engine | MultiSlice |
| --- | --- |
| `pack.json` | `_polymod_meta.json` (only when the mod has none) |
| `data/<song>/<song>.json`, `<song>-<difficulty>.json`, `events.json` | `data/songs/<song>/<song>-metadata.json` and `<song>-chart.json` |
| `characters/<id>.json` | `data/characters/<id>.json` |
| `stages/<id>.json` | `data/stages/<id>.json` |
| `weeks/<id>.json` | `data/levels/<id>.json` |

Songs that are not in any week are added to a hidden level, so they still show up in Freeplay.

The list of converted files is kept in `_multislice_psych.json`. The conversion runs again when a source file changes. Delete that file to force a full conversion.

Images, sounds, music, songs, shaders, videos and fonts are read from the Psych Engine folders as they are.

## Charts

- Legacy and `psych_v1` charts both work, including BPM changes, section camera focus, alt animation and GF sections.
- Note types become note kinds with the same name.
- Base game stages (`stage`, `spooky`, `philly`, `limo`, `mall`, `mallEvil`, `school`, `schoolEvil`, `tank`) use the MultiSlice stages unless the mod has its own.
- `Voices.ogg`, or `Voices-Player.ogg` with `Voices-Opponent.ogg`, are used for the vocals. A character's `vocals_file` is used when `Voices-<vocals_file>.ogg` exists.
- Songs on a pixel stage (`stageUI` set to `pixel`, or `isPixelStage`) use the pixel note style.

## Stages

- Character positions, camera offsets, `defaultZoom`, `camera_speed` and `hide_girlfriend` work like in Psych Engine.
- Girlfriend scrolls at 0.95, like in Psych Engine.
- The `objects` list keeps its order. Characters missing from the list are drawn on top.
- `sprite`, `square` and `animatedSprite` objects support scale, scroll, color, alpha, angle, flip, blend, animations and `filters` (low quality, high quality, story mode and freeplay).
- An opponent whose name starts with `gf` stands in Girlfriend's place and hides her.
- Scripts see characters at the same `x`, `y`, `offset` and midpoint as in Psych Engine, so camera scripts that use `getMidpointX` and `cameraPosition` land in the right place. `boyfriendGroup`, `dadGroup` and `gfGroup` positions match the stage JSON, and so do `defaultBoyfriendX` and the others.
- Image paths in scripts ignore letter case, so `HUD/bar` finds `images/hud/bar.png` on Android and Linux too.

## Characters

- Sparrow, Packer, multi-atlas (`image` with commas) and Animate atlas characters all load. Each animation in a multi-atlas character uses the sheet that has its frames.
- `position`, `camera_position`, `scale`, `flip_x`, `no_antialiasing`, `sing_duration`, animation offsets and indices work like in Psych Engine.
- Characters with `danceLeft` and `danceRight` dance every beat. Other characters dance every two beats.
- `healthbar_colors` colors the health bar.

## Notes

- `GF Sing`, `Alt Animation`, `Hey!` and `No Animation` notes work like in Psych Engine, and sections marked as `gfSection` or `altAnim` do too.
- Scripts can set `noAnimation`, `noMissAnimation`, `gfNote`, `animSuffix`, `ignoreNote` and `multAlpha` on notes in `unspawnNotes` and `notes`.
- Note splashes are placed like in Psych Engine. A `noteSplashes.txt` next to the splash image sets the animation name, the framerate range and the offset of each splash.
- Hold notes are built from the `hold piece` and `hold end` frames of the note skin, including the old `pruple end hold` name.
- Notes, sustains and hold covers follow their strum, like in Psych Engine. Moving a strum with `noteTweenX`, `setPropertyFromGroup('strumLineNotes', ...)` or any other way moves the notes of that lane too, and the notes copy the strum angle.
- Sustains of converted Psych note skins are drawn at 60% opacity like in Psych Engine. Note styles can set this with `alpha` inside `assets.holdNote.data`.
- `game.iconP1.changeIcon(name)` and `game.iconP2.changeIcon(name)` work in `runHaxeCode` and HScript.
- Note skins made for the Psych Engine RGB shader are detected and colored with the same palette as Psych (`arrowRGB`). Pre-colored skins and charts with `disableNoteRGB` keep their own colors.
- Lua and HScript can change the palette of a single note with `rgbShader.r`, `rgbShader.g`, `rgbShader.b`, `rgbShader.mult` and `rgbShader.enabled`.
- Setting `texture` on a note changes only that note, like in Psych Engine. Setting it on a strum changes the whole side.
- Songs with Psych Lua or HScript scripts get the Psych Engine time bar (`timeBar`, `timeTxt`) and `botplayTxt`. `ClientPrefs.timeBarType` ('Time Left', 'Time Elapsed', 'Song Name' or 'Disabled') and `setTimeBarColors` work on it.
- Text functions (`setTextString`, `setTextSize`, `setTextFont`, `setTextColor`, ...) also work on the game texts like `scoreTxt`, `timeTxt` and `botplayTxt`. Once a script sets the `scoreTxt` text, the game stops replacing it.
- `ratingPercent`, `ratingName`, `ratingFC` and `totalPlayed` can be read with `getProperty`, and `setRatingPercent`, `setRatingName` and `setRatingFC` change the values the scripts see.
- `runHaxeCode` can use `game.getLuaObject`, `game.createRuntimeShader`, `game.variables`, `game.modchartSprites` and `new Character(x, y, name, isPlayer)`.
- Health icons in `images/icons/` can be named `icon-<name>.png` or `<name>.png`.

## Events

| Psych Engine event | Runs as |
| --- | --- |
| Change Character | `ChangeCharacter` |
| Play Animation | `PlayAnimation` |
| Add Camera Zoom | `BopCameraOnce` |
| Change Scroll Speed | `ScrollSpeed` |
| Camera Follow Pos | `FocusCamera` |
| Hey!, Set GF Speed, Alt Idle Animation, Screen Shake, Play Sound, Set Property | `PsychEvent` |
| Any other event | `PsychEvent`, handled by `custom_events/<name>.lua` |

Lua scripts always receive `onEvent(name, value1, value2, strumTime)` with the original Psych Engine name and values.

## Lua scripts

These scripts are loaded:

- `scripts/*.lua`
- `data/<song>/*.lua`
- `stages/<stage>.lua`
- `custom_events/<name>.lua` for every event used by the song
- `custom_notetypes/<name>.lua` for every note type used by the song

Callbacks use the Psych Engine arguments, for example `goodNoteHit(id, direction, noteType, isSustainNote)` and `onCountdownTick(counter)`. `Function_Stop` and the other `Function_*` values work.

Psych Engine variables (`curBpm`, `scrollSpeed`, `songLength`, `difficultyName`, `score`, `misses`, `hits`, `rating`, `ratingName`, `ratingFC`, `defaultBoyfriendX`, `defaultPlayerStrumX0`, ...) and property names (`defaultCamZoom`, `songMisses`, `camOther`, `scoreTxt`, `boyfriendGroup`, `playerStrums`, `notes`, `unspawnNotes`, ...) are mapped to MultiSlice.

`runHaxeCode` and HScript files from Psych Engine are not supported.

Add `"isGlobal": true` to `pack.json` to run the mod's `scripts/` folder in every song. Without it, those scripts only run in the mod's own songs. See [GLOBAL_MODS.md](GLOBAL_MODS.md).
