# Paper Crane in Godot

Chapter 1, made for PC and console first and phones second. The browser version in `prototypes/` stays the measure for look and feel; nothing here reads from it.

| | Controller (Xbox names) | Keyboard and mouse | Phone |
|---|---|---|---|
| Walk, look | sticks | WASD, mouse | left thumb, right thumb |
| Cut, heavy | X, Y | click, hold | tap, hold |
| Block, step aside | LB, B | right button, Ctrl | their buttons |
| Run | press left stick | Shift | push the thumb far |
| Jump, climb, kite | A | Space | arrow up |
| Sneak | R3 | C | arrow down |

| Folder | What |
|---|---|
| `story/` | the chapter: parts, short scenes, the camera for a killing blow, save. The table is `assets/data/chapter1.json` |
| `fight/` | rules, hero, foes, riders and their horses, whose turn it is; `made_moves.gd` makes sitting and kicking out of recorded movements. Numbers: `assets/data/fight.json` |
| `world/` | valleys, effects, music, what the player presses |
| `system/` | settings, keys, menus |

Checks, all with `godot --headless --path . -s`: `tests/run.gd` (rules), `tests/story.gd` (what the story promises), `tests/walk.gd -- 0 27` (plays the chapter), `tests/play.gd` (practice), `tests/pad.gd`, `tests/touch.gd`. `tests/look.gd` takes pictures and needs a screen.
