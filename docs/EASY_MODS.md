# Easy Mods

You can make a mod without writing JSON or code. Make a folder in `mods/`, put an `easy` folder in it, and drop your files there:

```
mods/
  my-mod/
    easy/
      characters/
        neon.png
        neon.xml
        neon-icon.png
      stages/
        beach.png
        city/
          1 sky.png
          2 buildings.png
          3 floor.png
      songs/
        Neon Lights/
          Inst.ogg
          Voices.ogg
          neon-lights.json
```

The game makes everything else when the mod loads. It also works inside a `.zip`, and with `easy/` straight in the `mods` folder.

Nothing is written to your mod, and a file you make yourself always wins. To take full control of the character `neon`, write `gameplay/characters/neon/neon.json` in the mod and the game uses it instead.

## Songs

The song shows up in Freeplay.

- **A chart made in the game**: save it as `.fnfc` and drop the file in `easy/songs/`, `songs/`, the mod folder or straight in `mods/`. That one file is a whole mod.
- **A folder** with the music and the chart. The name of the folder is the name of the song.
  - `Inst.ogg` is the music. If no file is called `Inst`, the first audio file is used.
  - `Voices.ogg`, or `Voices-Player.ogg` and `Voices-Opponent.ogg`. Voices are optional.
  - The chart can be from Psych Engine or older engines (`.json`, one per difficulty, such as `neon-lights-hard.json`), from this game (`-metadata.json` and `-chart.json`), or from osu!mania, StepMania and the other formats the chart editor imports.

A `song.json` in the folder changes the details. All of it is optional:

```json
{
  "name": "Neon Lights",
  "artist": "Me",
  "charter": "Me too",
  "player": "bf",
  "opponent": "neon",
  "gf": "gf",
  "stage": "city",
  "noteStyle": "funkin",
  "album": "volume1"
}
```

## Characters

`neon.png` with `neon.xml` (the files Adobe Animate and FNF spritesheet tools export) make the character `neon`. An Adobe Animate texture atlas works too: put its folder in `easy/characters/`.

The animations are found by the names in the XML:

| The name has | Animation |
| --- | --- |
| `idle`, `dance`, `beat`, `bop` | `idle` (or `danceLeft` and `danceRight` with a direction) |
| `left`, `down`, `up`, `right` | `singLEFT`, `singDOWN`, `singUP`, `singRIGHT` |
| a direction and `miss` | `singLEFTmiss` and the others |
| a direction and `hold` or `loop` | `singLEFT-hold` and the others |
| `alt` | the same animation with `-alt` |
| `hey`, `cheer`, `scared`, `sad`, `dodge`, `attack`, `hit` | the same name |
| `dies` or `dead`, `dead loop`, `dead confirm` | the game over animations |

Names that match nothing keep their own name, so scripts and rules can play them. Without an XML, the picture is a character that stands still.

The picture `neon-icon.png` or `icon-neon.png` is the health icon.

A `neon.json` next to the picture changes only what you write in it, with the fields of a character file:

```json
{ "scale": 1.2, "flipX": true, "offsets": [0, 40], "singTime": 6 }
```

Use `"flipX": true` if the character was drawn looking left.

## Stages

- One picture, `beach.png`, is the whole stage.
- A folder of pictures is a stage with depth. They are placed from back to front in the order of their names, and the ones in the back move less with the camera. A picture with `front` in its name goes in front of the characters. A picture with an XML is animated.

Pictures are centered and made at least 2400 pixels wide. A `beach.json` next to the picture (or `city.json` next to the folder) changes the rest, with the fields of a stage file:

```json
{ "cameraZoom": 0.8, "characters": { "dad": { "position": [200, 900] } } }
```

## What next

- [MODS.md](MODS.md) is the whole structure of a mod, with a file that says its name, version and authors.
- [RULES.md](RULES.md) makes things happen in the song without code.
- [ADVANCED_MODS.md](ADVANCED_MODS.md) is for mods that work together, change with settings or add their own kinds of content.
