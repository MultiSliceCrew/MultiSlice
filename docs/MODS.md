# Making a mod

A mod is a folder in `mods/` with a `mod.json`. Everything about it is in that file, and everything it brings has a place.

```
my-mod/
  mod.json          what the mod is
  icon.png          the picture in the Mods menu
  README.md, CHANGELOG.md, LICENSE.md
  assets/           files that replace the ones of the game or add new ones
  patches/          files that change a part of the ones of the game
    merge/
    append/
    replace/
  scripts/          code that is not of one character, stage or song
  languages/        translations
  addons/           files used only while another mod is on
  variants/         files for one kind of device
  art/, docs/, source/, tests/     your work files, the game never reads them
```

Only `mod.json` is needed. The other kinds of mods keep working as they are: the ones with `_polymod_meta.json`, the ones of [Psych Engine](PSYCH_MODS.md), Codename Engine and [NightmareVision](NIGHTMAREVISION_MODS.md), and the [easy mods](EASY_MODS.md) without any file to write.

## Starting

```
MultiSlice --mod new mods/my-mod "My Mod"
```

makes the folders and the `mod.json`. On a phone, copy [example_mods/template](../example_mods/template).

## mod.json

```json
{
  "$schema": "https://raw.githubusercontent.com/MultiSliceCrew/MultiSlice/dev/docs/schemas/mod.schema.json",
  "id": "neon-week",
  "name": "Neon Week",
  "version": "1.2.0",
  "description": "Three songs in a neon city.",
  "authors": ["Ana", { "name": "Beto", "role": "Music", "url": "https://example.com" }],
  "license": "CC BY 4.0",
  "game": ">=0.0.1",
  "dependencies": { "neon-library": "^2.0.0" }
}
```

With the first line, code editors such as VS Code complete the fields and mark mistakes while you write.

| Field | What it is |
| --- | --- |
| `id` | The name for other mods and saves, without spaces, better in lower case. **It never changes**, or players lose the settings and the progress of the mod. Needed. |
| `name`, `version` | What players see. The version goes up with every release: `1.2.0` is newer than `1.1.9`. Needed. |
| `description`, `authors`, `license`, `homepage` | Shown in the Mods menu. A person can have `name`, `role`, `url` and `email`. |
| `update` | Where new versions are announced. |
| `game` | The versions of MultiSlice it works with. Players on another one get a warning. |
| `api` | The version of the mod API it was made for. New mods don't need it. |
| `dependencies` | Mods it needs, with their versions. They are turned on and loaded before it. |
| `optional` | Mods that load before it when they are there. |
| `incompatible` | Mods that can't be on at the same time. |
| `loadAfter`, `loadBefore` | Order with other mods, without needing them. |
| `ignore` | Files and folders of the mod that the game doesn't use, such as `"assets/ui/old"`. |
| `global` | `true` runs its scripts in the songs of every mod. |
| `permissions` | What its scripts need: `files`, `network`, `process`, `clipboard` or `save`. |
| `settings` | Options for the player, see below. |
| `conditions`, `registries` | See [ADVANCED_MODS.md](ADVANCED_MODS.md). |
| `redirects` | Files that are somewhere else: `{"old/path.png": "new/path.png"}`. |
| `metadata` | Your own values. `"hud": "multislice"` uses the HUD of MultiSlice in its songs. |

Versions in `game`, `dependencies` and `optional` can be `1.2.0`, `>=1.2.0`, `^1.2.0` (up to 2.0.0), `~1.2.0` (up to 1.3.0), `>=1.0.0 <2.0.0` or `*`.

Comments and trailing commas are fine. A mistake never stops the game: the mod loads with what can be read, and the log says the line or the field.

### Settings

```json
"settings": [
  { "id": "hard-mode", "type": "bool", "label": "Hard Mode", "default": false },
  { "id": "skin", "type": "choice", "label": "Skin", "options": ["neon", "classic"], "default": "neon" },
  { "id": "speed", "type": "number", "label": "Speed", "min": 0.5, "max": 2, "step": 0.1, "default": 1 }
]
```

They show up in the options of the mod. The types are `bool`, `number`, `int`, `choice`, `text`, `color` and `key`.

## assets

It has the same folders as [the assets of the game](ASSETS.md). A file with the path of one of the game replaces it, any other is new:

```
assets/gameplay/characters/neon/neon.json      a new character
assets/gameplay/characters/neon/neon.png
assets/gameplay/characters/neon/neon.xml
assets/gameplay/characters/neon/icon-neon.png
assets/gameplay/songs/neon-lights/...          a new song
assets/ui/title/logo.png                       replaces the logo
```

Each thing has a folder with its id, and all that is about it stays there.

## patches

Replacing a whole file breaks when another mod or a new version of the game changes it too. A patch says only what is different:

- `patches/merge/gameplay/stages/mainStage/mainStage.json` with `{"cameraZoom": 0.9}` changes the zoom and keeps the rest.
- `patches/append/...` also adds to the lists instead of replacing them, and puts text at the end of a file.
- `patches/replace/stage-back.png` replaces the file with that name, wherever it is.

See [MOD_JSON.md](MOD_JSON.md) for all that a patch can do.

## addons and variants

`addons/other-mod/` is a small mod inside yours, with its own `assets`, `patches` and `scripts`. It is used only while `other-mod` is on.

`variants/mobile/` works the same way for phones. The other names are `desktop`, `android`, `ios`, `windows`, `mac` and `linux`.

## Checking

```
MultiSlice --mod check mods/my-mod
```

reads the whole mod and says what would go wrong in the game: files that can't be read, characters, stages, note styles and songs that don't exist, animations whose frames are not in the picture, difficulties without notes, songs without music, mistakes in scripts, and names whose letter case is different, which work on Windows and fail on phones.

With **Options > Misc > Dev Mode** on, the game does the same with every mod that is on when it starts, and writes it in the log. This also works on phones.

## Sharing

```
MultiSlice --mod pack mods/my-mod
```

checks the mod and makes `my-mod-1.2.0.zip`, without your work files. That file goes on GameBanana, and players install it as it is.

## From an older mod

```
MultiSlice --mod upgrade mods/old-mod
```

copies a mod that has a `_polymod_meta.json` to `mods/old-mod-new`, with its files in these folders and all its data in one `mod.json`. The original is not touched. It also moves the files of mods made for V-Slice before its assets were organized.

| Before | Now |
| --- | --- |
| `_polymod_meta.json` | `mod.json` |
| `_polymod_icon.png` | `icon.png` |
| `_polymod_settings.json`, `_polymod_conditions.json`, `_polymod_registries.json`, `_polymod_redirects.json` | `settings`, `conditions`, `registries` and `redirects` in `mod.json` |
| `gameplay/`, `ui/`, `data/`, `images/` | the same, inside `assets/` |
| `_merge/`, `_append/`, `_replace/` | `patches/merge/`, `patches/append/`, `patches/replace/` |
| `_compat/<id>/` | `addons/<id>/` |
| `_variants/<name>/` | `variants/<name>/` |

Scripts and other mods see the files at the same paths as before, so nothing else has to change. The other guides use the names on the left, and both work.

## What next

- [HSCRIPT.md](HSCRIPT.md), [LUA.md](LUA.md), [LUAJ.md](LUAJ.md) and [CPPIA.md](CPPIA.md) for code, [RULES.md](RULES.md) for things that happen without code.
- [ADVANCED_MODS.md](ADVANCED_MODS.md) for mods that work together, and [MENUS.md](MENUS.md) for the menus.
- The [schemas](schemas) of characters, stages, songs, note styles and levels. Put `"$schema"` with their address in a file, like in `mod.json`, and the editor helps with it.
