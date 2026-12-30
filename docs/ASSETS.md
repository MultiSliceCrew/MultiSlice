# Assets

How the `assets` folder is organized. Mods use the same folders inside their own `assets`, see [MODS.md](MODS.md).

| Folder | What goes there |
| --- | --- |
| `gameplay/characters/<id>` | A character: `<id>.json`, its pictures, sounds, script and `icon-<id>.png` |
| `gameplay/stages/<id>` | A stage: `<id>.json`, the pictures of its props and its script |
| `gameplay/songs/<id>` | A song: `<id>-metadata.json`, `<id>-chart.json`, `Inst.ogg`, `Voices-<character>.ogg`, its script and cutscenes. The other variations end with `-<variation>` |
| `gameplay/notestyles/<id>`, `gameplay/notekinds` | Note styles, and what special notes do |
| `gameplay/playable-characters/<id>` | What a character of the character selection has |
| `gameplay/dialogue` | Boxes, speakers and conversations |
| `gameplay/general`, `gameplay/medals` | What every song uses |
| `ui/<screen>` | One folder for each screen: `main-menu`, `freeplay`, `story-mode`, `options`, `mods`, `gamebanana`, `online`, `versus`, `pause`, `results`, `title` and the rest |
| `ui/editors/<editor>` | The editors |
| `ui/quick-panel` | The panel with the editors, with one picture for each in `icons` |
| `ui/icons`, `ui/controllers`, `ui/fonts`, `ui/shaders`, `ui/cursor` | What more than one screen uses |
| `languages` | One file for each language |
| `compat/<engine>` | Files that mods of that engine expect to be there. The only ones with names of another engine |

## Rules

- Names are in lower case, with words joined with `-`. The folders of characters, stages, songs and note styles have the name of their id.
- A picture and its `.xml` or `.json` have the same name and stay together.
- A file goes in the folder of what uses it, and moves to a shared one when something else needs it.

`python tools/check_assets.py assets` checks this, and also JSON and XML files with mistakes, frames outside their picture, damaged pictures and sounds, and repeated files.

## Moving a file

Put the old and the new path in `funkin.assets.paths.MovedAssets`. Scripts that ask for the old path get the file, and mods that replace the old path still replace it. The paths of V-Slice before its assets were organized are in `funkin.modding.compat.Paths`.

In code, `Paths` and `Assets` follow those tables. A path written by hand in `openfl.utils.Assets` does not.
