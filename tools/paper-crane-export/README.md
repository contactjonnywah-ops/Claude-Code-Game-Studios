# Paper Crane export

Takes both valleys, their plants, all figures, their movements and the table of the story out of the web version and writes them as Godot files into `assets/common`, `assets/valley0`, `assets/valley1` and `assets/data/chapter1.json`.

1. Copy the web version's page (`prototypes/paper-crane-black-and-white-2026-12-29`) and make the copy hand out what the scripts read: `F.strike2`, `F.act2`, `__shapes`, `__lv`.
2. `PAGE=<copy> OUT=<folder> node run.mjs` writes raw numbers; `PART=` runs one part alone.
3. `godot --path . -s tools/paper-crane-export/convert.gd -- <folder>` turns them into `.res` files. It needs a screen (or `xvfb-run`).
4. `convert_valley.gd -- <folder> <what>` does the same for `valley 0`, `valley 1`, `ford`, `man <who>`, `hero`, `folk`, `story` and `pine`.

`assets/data/chapter1.json` was finished by hand afterwards (what is said, tunes, short scenes): running `story` again overwrites that.

The game only uses the files in `assets/`; nothing in `src/` reads from `prototypes/`.
