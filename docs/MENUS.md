# Menus

The title screen, main menu and story mode menu read their layout from JSON files. Any field you leave out keeps its default value.

| Menu | File |
| --- | --- |
| Title screen | `data/ui/menus/title.json` |
| Main menu | `data/ui/menus/main-menu.json` |
| Story mode | `data/ui/menus/story-menu.json` |

Use the **Menu Editor** in the debug menu to edit them with a live preview. Pick the menu at the top, drag things around in the preview, press **Test** to try the menu in game (press back to return), then **Save**.

## title.json

```json
{
  "backgroundColor": "#000000",
  "backgroundImage": "",
  "music": "ui/main-menu/freaky-menu/freaky-menu",
  "logo": {"image": "ui/title/logo-bumpin", "animation": "logo bumpin", "x": -150, "y": -100, "scale": 1, "visible": true},
  "girlfriend": {"image": "ui/title/gf-dance-title", "animation": "gfDance", "x": 512, "y": 50, "scale": 1, "visible": true, "danceLeft": [30, 0, 1], "danceRight": [15, 16, 17]},
  "enterText": {"x": 100, "y": 576, "scale": 1, "visible": true},
  "intro": [
    {"beat": 1, "action": "create", "text": ["The", "Funkin Crew Inc"]},
    {"beat": 16, "action": "skip", "text": []}
  ]
}
```

Intro actions: `create` (replace the text), `add` (add lines), `clear`, `newgrounds`, `hideNewgrounds` and `skip` (end the intro). `{random1}` and `{random2}` are replaced with the random intro text.

## main-menu.json

```json
{
  "background": "ui/main-menu/menu-bg",
  "flashBackground": "ui/main-menu/menu-bg-magenta",
  "flashing": true,
  "music": "ui/main-menu/freaky-menu/freaky-menu",
  "x": 640,
  "spacing": 160,
  "scale": 1,
  "scrollY": 0.4,
  "items": [
    {"id": "storymode", "image": "ui/main-menu/items/story-mode", "action": "storymode", "value": ""}
  ]
}
```

`id` is the animation prefix in the item's atlas (`<id> idle` and `<id> selected`).

Actions: `storymode`, `freeplay`, `online`, `upgrade`, `options`, `credits`, `mods`, `url` (opens `value`), `state` (opens the scripted state named in `value`) and `none`.

## story-menu.json

```json
{
  "music": "ui/main-menu/freaky-menu/freaky-menu",
  "consoleColor": "#2A2840",
  "edgeColor": "#4B4870",
  "plateColor": "#3D3A5C",
  "screenColor": "#15141F",
  "tracksColor": "#E55777",
  "labelColor": "#B8B5D6",
  "counterColor": "#8A87AD",
  "tracksLabel": "TRACKS:",
  "highScoreLabel": "HIGH SCORE",
  "pattern": true,
  "patternAlpha": 0.08
}
```
