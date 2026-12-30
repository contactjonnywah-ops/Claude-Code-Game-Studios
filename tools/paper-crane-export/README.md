# Paper Crane export

Takes the farm, its plants, both fighters and their movements out of the web version and writes them as Godot files into `assets/farm`.

1. Copy the web version's page (`prototypes/paper-crane-black-and-white-2026-12-29`) and make the copy hand out what the scripts read: `F.strike2`, `F.act2`, `__shapes`, `__lv`.
2. `PAGE=<copy> OUT=<folder> node run.mjs` writes raw numbers; `PART=` runs one part alone.
3. `godot --path . -s tools/paper-crane-export/convert.gd -- <folder>` turns them into `.res` files. It needs a screen (or `xvfb-run`).

The game only uses the files in `assets/`; nothing in `src/` reads from `prototypes/`.
