# Mod Images

## Formats

Mods can use PNG, JPEG, BMP, TGA and QOI images. BMP (1, 4, 8, 16, 24 and 32 bit), TGA (plain and RLE, color or gray) and QOI are decoded by the engine itself.

When the game asks for `images/foo.png` and your mod only has `images/foo.jpg`, `foo.bmp`, `foo.tga` or `foo.qoi`, the mod's file is used. You don't need to convert images to PNG.

## Drawing over an image

Put an image in `_append/` with the same path as the original, and it is drawn on top of the original instead of replacing it. Transparent pixels keep the original.

```
mods/MyMod/_append/shared/images/characters/BOYFRIEND.png
```

This is useful to change part of a spritesheet, like recoloring one frame, without shipping the whole file.

If your image is bigger than the original, the original grows to fit it, so you can add new frames at the bottom or the right of a spritesheet. Add the new frames to the XML with `_append/` too.

To place the overlay somewhere else, add a JSON file with the same name plus `.json`:

```json
// _append/shared/images/characters/BOYFRIEND.png.json
{ "x": 1024, "y": 512, "replace": false }
```

| Key | What it does |
| --- | --- |
| `x`, `y` | Where the top left corner of the overlay goes. |
| `replace` | When `true`, the overlay replaces that area, transparent pixels included, instead of being drawn on top. |

Several mods can draw over the same image. They are applied in load order.
