# Global mods

A mod can mark itself as global with `"isGlobal": true`. The flag works in `pack.json`, `polymod.json` and `_polymod_meta.json`.

```json
{
  "name": "My Mod",
  "isGlobal": true
}
```

| `isGlobal` | Scripts in `scripts/` and `data/scripts/` |
| --- | --- |
| `true` | Run in every song, from any mod or the base game |
| `false` or missing | Run only while playing a song from the same mod |

Only the global script folders follow this flag. Scripts for a song (`data/<song>/`, `scripts/songs/<song>/`), a stage, an event or a note type always run when that song, stage, event or note type is used. Lua, HScript, Python and MultiScript scripts all follow the same rule. Assets, weeks, characters and HScript classes are not affected.
