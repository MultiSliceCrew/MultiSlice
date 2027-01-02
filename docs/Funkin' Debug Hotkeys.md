# Funkin' Debug Hotkeys

Most of this functionality is only available on debug builds of the game!

## Any State
- `INSERT`: ***MEMORY GARBAGE COLLECTION***: Immediately perform memory garbage collection.
- `F2`: ***OVERLAY***: Enables the Flixel debug overlay, which has partial support for scripting.
- `F3`: ***SCREENSHOT***: Takes a screenshot of the game and saves it to the local `screenshots` directory. Works outside of debug builds too!
- `F4`: ***EJECT***: Forcibly switch state to the Main Menu (with no extra transition). Useful if you're stuck in a level and you need to get out!
- `F5`: ***HOT RELOAD***: Forcibly reload the game's scripts and data files, then restart the current state. If any files in the `assets` folder have been modified, the game should process the changes for you! NOTE: Known bug, this does not reset song charts or song scripts, but it should reset everything else (such as stage layout data and character animation data).
- `CTRL-ALT-SHIFT-L`: ***FORCE CRASH***: Immediately crash the game with a detailed crash log and a stack trace.

## **Play State**
- `H`: ***HIDE UI***: Makes the user interface invisible. Works in Pause Menu, great for screenshots.
- `1`: ***END SONG***: Immediately ends the song and moves to Results Screen on Freeplay, or next song on Story Mode.
- `2`: ***GAIN HEALTH***: Debug function, add 10% to the player's health.
- `3`: ***LOSE HEALTH***: Debug function, subtract 5% to the player's health.
- `9`: NEATO!
- `PAGEUP` (MacOS: `Fn-Up`): ***FORWARDS TIME TRAVEL***: Move forward by 2 sections. Hold SHIFT to move forward by 20 sections instead.
- `PAGEDOWN` (MacOS: `Fn-Down`): ***BACKWARDS TIME TRAVEL***: Move backward by 2 sections. Hold SHIFT to move backward by 20 sections instead.
- `CHART Hotkey`: ***OPEN CHART EDITOR***: Open the Chart Editor with the current song loaded.
- `STAGE Hotkey`: ***OPEN STAGE EDITOR***: Open the old Stage Editor overlay.

## **Freeplay State**
- `P`: ***SWITCH TO PICO/BF***: Switch to Pico or BF (reopens Freeplay as the other character).
- `T`: ***TEST RANK ANIMATION***: Play the Gold Perfect rank animation on the currently selected song.
- `SHIFT-ACCEPT`: ***BOTPLAY MODE***: Start a song with Botplay mode enabled.
- `CTRL-ACCEPT`: ***MIRRORED MODE***: Start a song with mirrored notes enabled.
- `CTRL-Switch Song`: Play the first unlocked alternate instrumental as the song preview.

## **Title State**
- `ESCAPE`: ***QUIT***: Quit the game.
- `D`: COOL
- `UI LEFT`/`UI RIGHT Hotkey`: 2COOL
- `Y`: WOAH

## **Main Menu**
- `~`: ***DEBUG***: Opens a menu to access the Chart Editor and other work-in-progress editors. Rebindable in the options menu.
- `SHIFT-ACCEPT`: ***OPEN FREEPLAY AS PICO***: When selecting Freeplay, open the Freeplay menu with the playable character set to Pico.
- `CTRL-ALT-SHIFT-W`: ***ALL ACCESS***: Unlocks all songs in Freeplay. Only available on debug builds.
- `CTRL-ALT-SHIFT-M`: ***NO MORE ACCESS***: Re-locks all songs in Freeplay except those unlocked by default. Only available on debug builds.
- `CTRL-ALT-SHIFT-R`: ***GREAT SCORE?***: Give the user a hypothetical overridden score, and see if we can maintain that golden P rank. Only available on debug builds.
- `CTRL-ALT-SHIFT-P`: ***CHARACTER UNLOCK SCREEN***: Forces the Character Select screen to play Pico's unlocking animation. Only available on debug builds.
- `CTRL-ALT-SHIFT-N`: ***CHARACTER NOT SEEN***: Marks all characters as not seen and enables BF's new character unlocked animation in Freeplay. Only available on debug builds.
- `CTRL-ALT-SHIFT-E`: ***DUMP SAVE DATA***: Prompts the user to save their save data as a JSON file, so its contents can be viewed. Only available on debug builds.

## **Asset Editor**
Characters, their animations and stages are edited in the same place. Choose one in the window that opens, or click it in the list at the left and then where it goes.

With a character selected and its Animation tab open:
- `W`/`A`/`S`/`D`: Sing up, left, down and right. Hold SHIFT for the misses. `SPACE`: Idle.
- `Q`/`E`: Previous and next animation. `ENTER`: Play from the start. `P`: Keep playing it.
- `ARROW KEYS`, or drag the character: Move the animation. Hold SHIFT to move it 10, and CTRL to move it 1.
- `F`: Onion skin. `G`: Flip.

With the frames below:
- `K`: Play or pause. `,` and `.`: Previous and next frame.
- Click a frame to stop there, and right click it (hold it on a touch screen) to repeat it, remove it, move it, start or end there, or keep it as the onion skin.
- `CTRL-C`/`CTRL-V`: Copy and paste the offset. The Animation menu has the rest: paste it in every animation, give it to the miss, duplicate, rename and order the animations.
- The button with the sheet shows the whole picture. Double click a frame in it to use those frames in the animation.

Stages:
- `'`: Snap to the grid. `CTRL-'`: Show the grid. `CTRL-]`/`CTRL-[`: Bring the prop forward or send it backward. `CTRL-D`: Duplicate it.
- `CTRL-Z`/`CTRL-Y`: Undo and redo. `CTRL-S`: Save. `CTRL-N`: Open another one. `CTRL-R`/`CTRL-G`: Reset the camera.

## **Modchart Editor**
- `A`: Add the chosen effect at the playhead.
- `SPACE`, `HOME`: Play or pause, go back to the start. `L`: Repeat what is selected.
- `LEFT`/`RIGHT`: Move one beat. Hold SHIFT to move one measure. `UP`/`DOWN`: Previous and next event.
- `ALT-LEFT`/`ALT-RIGHT`: Move the selected events one beat.
- `P`: Play right there with your keys. `ENTER`: Test in the real game.
- `T`: Send the selected events to the other side. `M`: Mirror the lanes.
- `G`: Value graph. `SHIFT-G`: Taller timeline. `+`/`-`: Zoom. `F1`/`F2`/`TAB`: Panels.
- `CTRL-X`/`CTRL-C`/`CTRL-V`/`CTRL-D`/`CTRL-A`: Cut, copy, paste, duplicate and select everything.
- `CTRL-Z`/`CTRL-Y`: Undo and redo. `CTRL-S`: Save. `CTRL-O`: Open.

## **Script Editor**

- `CTRL+SPACE`: Suggest functions, properties, files and names. `UP` and `DOWN` choose, `ENTER` or `TAB` accept.
- `CTRL+P`: Open a script by its name.
- `CTRL+TAB`, `CTRL+W`: Next script, close the script.
- `CTRL+S`, `CTRL+SHIFT+S`: Save, save as.
- `CTRL+F`, `CTRL+H`, `CTRL+SHIFT+F`: Find, replace, find in every script.
- `CTRL+G`, `CTRL+SHIFT+O`: Go to a line, go to a function.
- `CTRL+/`, `CTRL+D`, `CTRL+SHIFT+K`: Comment, duplicate and delete the lines.
- `ALT+UP`, `ALT+DOWN`: Move the lines.
- `TAB`, `SHIFT+TAB`: More or less space before the lines.
- `F1`: Look up the function in the reference.
- `F5`: Run the script here, without the game. HScript classes only run in the game.
- `CTRL+F5`: Save the scripts that have a place and reload the mods.
- `F7`, `F8`: Check the script, go to the next problem.
- `CTRL+J`: Problems and console.

Scripts that were not saved stay open after leaving the editor. If the game closes, they come back from `backups/scripts.json`.

## **Music Editor**

- `SPACE`: Play or pause.
- `LEFT`, `RIGHT`: One beat back or forward. With `SHIFT`, one bar.
- `A`, `DELETE`: Add a tempo change at the playhead, delete the selected one.
- `B`: A beat is here. Changes the BPM so the closest beat lands on the playhead.
- `T`: Tap the tempo.
- `M`, `F`: Metronome, hear the voices better.
- `L`, `[`, `]`: Repeat a part, and where it starts and ends.
- `I`, `O`, `P`: Where the Freeplay preview starts and ends, and listen to it.
- `V`: Drag the voices to change their delay.
- `G`: Show how close the beats are to the hits of the music.
- `1`, `2`, `3`: Only the instrumental, the player or the opponent.
- `UP`, `DOWN`, `W`: Zoom in, zoom out, the whole song. `CTRL` and the wheel zoom too.
- `CTRL+Z`, `CTRL+Y`: Undo, redo.
- `CTRL+S`: Save.
- `Q`, `E`: Show or hide the panels.

Things stick to the hits or the beats when they are dragged. Hold `ALT` to place them freely.
