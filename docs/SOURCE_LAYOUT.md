# Source layout

Where things live in `source/funkin`.

| Folder | What goes there |
| --- | --- |
| (root) | The classes everything uses: `Paths`, `Assets`, `Conductor`, `Preferences`, `PlayerSettings`, `InitState` |
| `api` | Discord, Newgrounds and Google Drive |
| `assets` | Asset cache, paths and loading |
| `audio` | Sounds, the audio engine, effects, filters, waveforms |
| `data` | Registries and the JSON formats of songs, stages, characters and the rest |
| `engine` | Engine configuration edited by the Engine Editor |
| `external` | Code that talks to Android, iOS/macOS and Windows |
| `graphics` | `FunkinSprite`, cameras and groups |
| `graphics/animation` | Animation controllers and atlas loading |
| `graphics/effects` | Trails, shakes and screen effects |
| `graphics/quality` | GPU information, quality presets, dynamic resolution, shader precompiling |
| `graphics/texture` | GPU and compressed textures, texture budget |
| `input` | `Controls`, cursor and precise input |
| `input/gamepad`, `input/turbo` | Gamepads and controllers, held-key repeat |
| `memory` | Texture and sound memory |
| `modding` | Polymod, Lua, Codename, Psych and the other mod formats |
| `play` | Gameplay |
| `save` | Save data, split by data, files, cloud, backup, profiles and stats |
| `touch` | Touch controls |
| `ui` | Menus, one folder per screen |
| `ui/menu`, `ui/text`, `ui/scaling` | Shared menu lists and prompts, atlas text, screen fitting |
| `util` | Constants and small general helpers |
| `util/animation`, `debug`, `file`, `haxeui`, `image`, `input`, `logging`, `math`, `state`, `system` | Helpers by subject |

`modding` has one folder for each kind of mod (`psych`, `codename`, `nightmarevision`, `legacy`, `easy`) and for each language (`lua`, `multiscript`), plus:

| Folder | What goes there |
| --- | --- |
| `core` | Conditions, options, imports and errors |
| `files` | How the files of mods are found: `ModDiskFileSystem` reads folders and archives, `ModFileSystem` puts the layers of each kind of mod on top |
| `tools` | Checking, making, upgrading and packing mods, and the JSON schemas |
| `security`, `install`, `store` | Permissions, installing and downloading |

## Moving a file

Mods import classes by their path. After changing a file's package, add the old one to
`funkin.modding.compat.MovedModules` and every script keeps working, including Lua, Codename and menu scripts.

If the class has a rule in `funkin.modding.core.ScriptImports`, such as a blacklist, write the new path there.
