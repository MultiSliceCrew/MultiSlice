# Advanced Mods

For mods that work with other mods, change with settings, or add their own kinds of content.

In a mod with a [`mod.json`](MODS.md), `conditions` and `registries` go inside it, `_compat/<id>/` is `addons/<id>/` and `_replace/` is `patches/replace/`. The names below work in every mod.

## Conditions

The same conditions work in rules (`needs`), in folders and in scripts (`ModConditions.check`).

| Condition | True when |
| --- | --- |
| `mod:other-mod` | that mod is on |
| `mod:other-mod >= 1.2` | and is at least that version |
| `setting:hard-mode` | that setting of your mod is on |
| `setting:skin = neon` | that setting has that value |
| `setting:other-mod/skin = neon` | the same, for a setting of another mod |
| `platform:mobile` | the game runs on phones (also `desktop`, `android`, `ios`, `windows`, `mac`, `linux`) |
| `game >= 0.1` | the version of MultiSlice |
| `funkin >= 0.8.4` | the version of the base game MultiSlice is built on |

Join them with `&` (and), `|` (or), `!` (not) and parentheses: `"mod:other-mod & !(platform:mobile | setting:lite)"`. A list means all of them, and `{"any": [...]}`, `{"all": [...]}` and `{"not": ...}` work too.

## Folders that are not always used

`_compat/<mod id>/` holds files that are only used while that other mod is on:

```
my-mod/
  _compat/
    other-mod/
      gameplay/characters/neon/neon.json
      _merge/gameplay/stages/city/city.json
```

For any other folder, write `_polymod_conditions.json` in your mod:

```json
{
  "extras/neon-skin/": "setting:skin = neon",
  "extras/mobile/": "platform:mobile"
}
```

The files inside are used as if they were in the root of the mod, and `_merge/` and `_append/` work in them. When the player changes a setting that a folder depends on, the game reloads on the way out of the options.

## Replacing a file by its name

Files in `_replace/` replace the file of the game with the same name, so you don't have to look for its folder:

```
_replace/stage-back.png
```

When many files have that name, add part of the path: `_replace/bopeebo/Inst.ogg`. A warning lists the options when the name is not enough, or when nothing has that name.

## JSON that starts from another file

`$extends` works in any JSON of your mod. It starts from the other file and only changes what you write:

```json
{
  "$extends": "gameplay/characters/bf/bf",
  "name": "Neon Boyfriend",
  "assetPath": "gameplay/characters/neon-bf/neon-bf"
}
```

The path starts at the root of the assets. `./` and `../` start at the folder of the file, and a name alone is a file in the same folder. A list extends many files in order. To change a file instead of starting a new one from it, see [MOD_JSON.md](MOD_JSON.md).

## Your own kinds of content

A mod can define a kind of data that it and other mods add to: shops, achievements, bosses, anything. Write `_polymod_registries.json`:

```json
{
  "bosses": {
    "folder": "data/bosses",
    "schema": {
      "name": "string",
      "health": "number",
      "color": "color?",
      "phases": "string[]",
      "kind": ["normal", "final"]
    },
    "defaults": { "health": 100, "phases": [], "kind": "normal" }
  }
}
```

Every `.json` in `data/bosses/` of any mod is now an entry, and the name of the file is its id. An entry can start from another one with `"extends": "other-id"`. Wrong fields give a warning with the file and what was expected.

The types are `string`, `number`, `int`, `bool`, `object`, `list`, `color` and `any`. `type[]` is a list of that type, `?` makes it optional, a list of texts is a choice, and the name of a registry is the id of one of its entries.

```haxe
final boss = ModRegistry.get("bosses", "neon");
for (id in ModRegistry.ids("bosses")) trace(id);
final hard = ModRegistry.find("bosses", data -> data.health > 200);
ModRegistry.ownerOf("bosses", "neon");
```

`ModRegistry.define(name, options)` does the same from a script, `add` puts in an entry without a file, and `onReload` tells when to read them again.

## In scripts

`ModRegistry`, `ModConditions`, `ModRules`, `ModApi`, `FlxMeshSprite` and `FlxSpriteBatch` don't need an import. Scripts of different mods talk with `ModApi`, `ScriptEvents` and modules, see [HSCRIPT.md](HSCRIPT.md).
