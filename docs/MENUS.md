# Menus

The title screen, main menu and story mode menu read their layout from JSON files. Any field you leave out keeps its default value.

| Menu | File in a mod |
| --- | --- |
| Title screen | `ui/menus/title.json` |
| Main menu | `ui/menus/main-menu.json` |
| Story mode | `ui/menus/story-menu.json` |

In a mod with a `mod.json` they go inside `assets/`, like the other files of the game.

## Menu Editor

It is in the debug menu, and draws the menus like the game does.

- Choose the menu and one of its parts at the left, or click the part in the preview. Its values are at the right, and `...` searches pictures, animations and music in the game and in the mods.
- Drag a part to move it and its corner to resize it. It sticks to the middle and the sides of the screen and of the other parts. Hold Alt to place it freely, or Shift for steps of 10. The arrow keys move it one pixel at a time.
- In the main menu, dragging a button sideways moves them all, and up or down changes the space between them. The buttons under the list add, double, move and delete them.
- The intro of the title has a strip with its beats. Click a beat to see it, double click to add a text, drag a step to another beat, and press Space to play it with the music.
- **Ctrl+T** tries the menu in the game. Press Back there to return to the editor, with everything as it was.
- **Ctrl+S** saves it in a mod, or in the file that is open.

## title.json

```json
{
  "galaxy": true,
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
  "galaxy": true,
  "backgroundAlpha": 0.4,
  "modern": true,
  "gridAlpha": 0.5,
  "accentColor": "#FD719B",
  "warpTransition": true,
  "music": "ui/main-menu/freaky-menu/freaky-menu",
  "x": 640,
  "spacing": 160,
  "scale": 1,
  "scrollY": 0.4,
  "items": [
    {"id": "storymode", "image": "ui/main-menu/items/story-mode", "action": "storymode", "value": "", "description": "Play through the weeks"}
  ]
}
```

`id` is the animation prefix in the item's atlas (`<id> idle` and `<id> selected`). `description` is the text at the bottom while the button is chosen. `modern` draws the grid, the shadows and that text, and `backgroundAlpha` is how much of the picture is seen over the galaxy.

Actions: `storymode`, `freeplay`, `online`, `upgrade`, `options`, `credits`, `mods`, `url` (opens `value`), `state` (opens the scripted state named in `value`) and `none`.

## story-menu.json

```json
{
  "music": "ui/main-menu/freaky-menu/freaky-menu",
  "galaxy": true,
  "backgroundAlpha": 0.32,
  "warpTransition": true,
  "consoleColor": "#2A2840",
  "consoleAlpha": 0.78,
  "glowColor": "#C77DFF",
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

## Song sounds in Freeplay

Each song has a sound of its own while its preview plays in Freeplay: the songs of the haunted mansion echo, the ones of the school sound like an old console, and so on. The volume stays the same and the song itself is not changed when you play it.

A mod picks the sound of a song in its metadata:

```json
"playData": {
  "stage": "mainStage",
  "freeplaySound": "cave"
}
```

or in `ui/freeplay/song-sounds.json`, which can go in `_merge` to add to the one of the game:

```json
{
  "profiles": {
    "basement": {"base": "club", "lowPass": 6000, "reverbRoom": 0.3, "reverbWet": 0.2}
  },
  "songs": {"my-song": "basement", "my-song-erect": "arena"},
  "stages": {"myStage": "street"}
}
```

Without any of those, the game listens to the preview and picks the sound that suits it, starting from the one of its stage when it has one.

Sounds: `none`, `stage`, `hall`, `club`, `arena`, `haunted`, `street`, `breeze`, `mall`, `pixel`, `glitch`, `battlefield`, `night`, `storm`, `dream`, `vinyl`, `factory`, `radio`, `underwater`, `cave`, `around` (turns around the head, for headphones), `speaker` (bass for small speakers) and `headphones`, and the ones of the game: `bedroom`, `classroom`, `courtyard`, `crypt`, `penthouse`, `highway`, `fireplace`, `alley`, `warehouse` and `bunker`.

Values of a sound (everything is optional, `base` starts from another one):

| Values | What they do |
| --- | --- |
| `low`, `mid`, `high` (dB), `lowHz`, `midHz`, `highHz` | Bass, middle and treble |
| `lowPass`, `highPass` (Hz) | Cut what is above or below |
| `width` | 0 is mono, 1 the original, 2 wide |
| `reverbRoom`, `reverbDamping`, `reverbWet` (0 to 1) | Room echo |
| `echoDelay` (ms), `echoFeedback`, `echoWet` | Repeats |
| `chorusRate`, `chorusDepth`, `chorusDelay`, `chorusMix` | Several voices at once |
| `phaserRate`, `phaserDepth`, `phaserFeedback`, `phaserMix` | A sweep that moves |
| `tremoloRate`, `tremoloDepth`, `panRate`, `panDepth` | Volume and side that move |
| `drive`, `distortion`, `distortionMix`, `compress` | Harder and louder |
| `crushBits`, `crushRate` | Old console |
| `pitch` (semitones) | Higher or lower |

Scripts can use `funkin.audio.effects.SongSounds`: `set('my-song', 'cave')` picks one, with a name or an object, and `enabled = false` turns them off.
