# ms-optimizer

Rust core used by `tools/optimize_assets.py`. The Python script finds it on its own once it is built and falls back to Python when it is missing.

```
cargo build --release --manifest-path tools/optimizer/Cargo.toml
```

| Command | What it does |
| --- | --- |
| `ms-optimizer pack` | Packs atlas frames read as JSON from stdin. Tries skyline and six MaxRects heuristics with five frame orders in parallel and prints the smallest layout. |
| `ms-optimizer encode --width W --height H --channels N` | Turns raw pixels from stdin into an optimized PNG on stdout. |
| `ms-optimizer png PATHS...` | Shrinks every PNG in place without changing a visible pixel. Every result is decoded and compared before it is written. |
| `ms-optimizer scan PATHS...` | Prints sizes per file type, duplicated files and huge textures as JSON. |
| `ms-optimizer atlas PNG --xml XML` | Does the whole Sparrow atlas step in Rust: trims the atlas, trims and merges duplicated frames, repacks them, checks every frame still matches, picks the smallest layout, encodes the PNG and minifies the XML. Prints the result as JSON, or `"status": "fallback"` when Python has to do it (palette reduction or downscaling). |

Encoder options: `--level 0-6`, `--compression 1-12`, `--zopfli-limit BYTES`, `--zopfli-iterations N`. `png` also takes `--dry-run`, `--report FILE`, `--jobs N` and `--timeout SECONDS`.

`optimize_assets.py` options: `--rust PATH` picks a binary, `--no-rust` turns it off and `--scan` adds the duplicate and texture report. `MS_OPTIMIZER_ATLAS=0` keeps the atlas step in Python.
