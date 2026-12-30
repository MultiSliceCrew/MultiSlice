# Mod JSON Merging

Mods can change JSON files from the base game or from other mods without copying the whole file.
Put the change in `patches/append/` or `patches/merge/` inside your mod, using the same path as the original file. In mods without a [`mod.json`](MODS.md) the folders are `_append/` and `_merge/`, as in the examples below.

Both folders accept comments (`//` and `/* */`) and trailing commas, and in both a field set to `null` is removed.

## `_append/`

The file is deep merged into the original:

- Objects are merged field by field.
- Arrays are extended. Objects inside arrays that share an `id`, `name`, `key`, `anim`, `songId` or `kind` with an existing entry are merged into that entry instead of being added twice.
- Strings and numbers already present in an array are not duplicated.

```json
// _append/data/characters/bf.json
{
  "animations": [
    { "name": "hey", "prefix": "BF HEY!!", "offsets": [7, 4] }
  ]
}
```

## `_merge/`

The file is deep merged into the original, but arrays replace the original arrays.

```json
// _merge/data/levels/week1.json
{
  "name": "MY WEEK",
  "songs": ["bopeebo", "my-song"]
}
```

## Special keys

These keys work in both folders:

| Key | Value | What it does |
| --- | --- | --- |
| `$remove` | array of paths | Removes each path. |
| `$replace` | object of `path: value` | Replaces each path without merging. |
| `$set` | object of `path: value` | Sets each path after the merge. |
| `$patch` | array of operations | Runs the operations below after the merge. |

Paths can be written as `props.b.c`, `animations[1].fps` or `/animations/1/fps`. In JSON Pointer paths, `-` means the end of an array.

## Patch operations

A `_merge/` file can also be a plain array of operations:

```json
[
  { "op": "add", "path": "/songs/-", "value": "my-song" },
  { "op": "removeWhere", "path": "animations", "where": { "name": "idle" } },
  { "op": "replace", "path": "/name", "value": "MY WEEK" }
]
```

| Operation | Fields |
| --- | --- |
| `add` / `insert` | `path`, `value` |
| `replace` / `set` | `path`, `value` |
| `remove` / `delete` | `path` |
| `merge` | `path`, `value` (deep merges an object) |
| `append` / `push` | `path`, `value` (one value or an array of values) |
| `move` / `copy` | `from`, `path` |
| `test` | `path`, `value` (stops the patch when it does not match) |
| `removeWhere` / `mergeWhere` / `replaceWhere` | `path`, `where`, `value` |

The old Polymod format `{ "merge": [{ "target": "...", "payload": ... }] }` keeps working.

## Starting from another file

A JSON file with `"$extends": "path"` starts from another file of the game or of a mod and only changes what is different. See [ADVANCED_MODS.md](ADVANCED_MODS.md#json-that-starts-from-another-file).
