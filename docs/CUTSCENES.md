# Cutscenes

A song can have a cutscene before it and another one after it, made of events that move the camera, the characters and the props of the stage. The **Cutscene Editor** of the debug menu makes them, and plays them as they will be in the game.

The game looks for `cutscenes/<song>-start.json` and `cutscenes/<song>-end.json` in the mods (inside `assets/` when the mod has a `mod.json`). For a variation, `cutscenes/<song>-<variation>-start.json`.

For videos and dialogues, see the songs of the game: they are scripts, and can be used together with these files.

## Cutscene Editor

- Choose an event in the **Add** panel, or double click a row of the timeline. In **Cutscene** you choose the song, the stage and the characters.
- Click a character in the scene, or the name of a row, and the next events are for it.
- Drag an event to move it and its right side to change how long it takes. Ctrl and the wheel changes the zoom of the timeline, and Shift and the wheel moves it.
- Drag over the scene to move the camera, a character or a picture, whichever the selected event changes. The wheel over it changes the zoom, the size and other values.
- The red line of the timeline is the end of the cutscene.
- Space plays it, `,` and `.` go to the other events, and the arrow keys move one frame at a time.

## The file

```json
{
  "version": "1.0.0",
  "name": "Meeting",
  "song": "my-song",
  "variation": "default",
  "trigger": "start",
  "storyOnly": true,
  "skippable": true,
  "hideHUD": true,
  "length": 6,
  "stage": "mainStage",
  "characters": {"player": "bf", "opponent": "dad", "girlfriend": "gf"},
  "events": [
    {"time": 0, "type": "bars", "value": 0.2, "color": "#000000", "duration": 0.5, "ease": "cubeOut"},
    {"time": 0, "type": "camera_focus", "target": "dad", "x": 0, "y": 0, "duration": 1, "ease": "cubeOut"},
    {"time": 1, "type": "text", "text": "Who are you?", "color": "#FFFFFF", "duration": 2},
    {"time": 3, "type": "play_anim", "target": "bf", "anim": "hey", "flag": true}
  ]
}
```

`stage` and `characters` are only for the editor: in the game, the cutscene uses the ones of the song. `target` is `bf`, `dad`, `gf` or the name of a prop of the stage. Times are in seconds.

| Type | Values |
| --- | --- |
| `camera_focus` | `target`, or a point with an empty one. `x` and `y` move it from there. `duration`, `ease` |
| `camera_zoom` | `value`, `duration`, `ease` |
| `camera_shake` | `value` (0.01 is light), `duration` |
| `play_anim` | `target`, `anim`. `flag` starts it again if it is already playing |
| `move` | `target`, `x`, `y`. With `flag` they count from where it is. `duration`, `ease` |
| `scale`, `angle`, `alpha` | `target`, `value` (times its size, degrees, or 0 to 1), `duration`, `ease` |
| `visible` | `target`, `flag` |
| `fade` | `value` (0 to 1), `color`, `duration`, `ease` |
| `flash` | `color`, `duration` |
| `bars` | `value` (how much of the screen they cover, 0 to 1), `color`, `duration`, `ease` |
| `image` | `path`, `x`, `y`, `value` (times its size), `duration`. With `flag` it starts from the middle of the screen |
| `text` | `text`, `color`, `duration` |
| `sound`, `music` | `path`, `value` (volume) |
| `stop_music` | `duration` of the fade out |
| `script` | Calls the function `anim` of the scripted class `target` |
