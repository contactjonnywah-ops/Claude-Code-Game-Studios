# Paper Crane export

Takes both valleys, their plants, all figures, their movements and the table of the story out of the web version and writes them as Godot files into `assets/common`, `assets/valley0`, `assets/valley1` and `assets/data/chapter1.json`.

1. Copy the web version's page (`prototypes/paper-crane-black-and-white-2026-12-29`) and make the copy hand out what the scripts read: `F.strike2`, `F.act2`, `__shapes`, `__lv`.
2. `PAGE=<copy> OUT=<folder> node run.mjs` writes raw numbers; `PART=` runs one part alone.
3. `godot --path . -s tools/paper-crane-export/convert.gd -- <folder>` turns them into `.res` files. It needs a screen (or `xvfb-run`).
4. `convert_valley.gd -- <folder> <what>` does the same for `valley 0`, `valley 1`, `ford`, `man <who>`, `hero`, `folk`, `story` and `pine`.

`assets/data/chapter1.json` was finished by hand afterwards (what is said, tunes, short scenes): running `story` again overwrites that.

## People made with Meshy

`godot --headless --path . -s tools/paper-crane-export/meshy.gd -- assets/models/isaku.glb hero lying` puts a GLB with a Mixamo skeleton (fingers included, arms out to the sides) into the figures named after it, so that all recorded movements work on him. Hat, drum and sword stay those of the old figure.

- The ronin came in the same way: `-- assets/models/ronin.glb ronin`. Cloth too dark for the night is lifted with `LIFT` in `src/fight/figure.gd`.
- His recordings are then mended with `mend_moves.gd -- ronin 13`: the free hand reaches for the hilt instead of jumping there, the arms keep a steady roll, and on guard his feet stand still. It always starts from the recorded file: `git show 76da7e5:assets/common/ronin_moves.res > assets/common/ronin_moves.res`.
- It starts from the old figure: before running it again, `git show 76da7e5:assets/common/hero.res > assets/common/hero.res`, and the same for the other files of that figure (`_shade`; `lying` for Isaku).
- The three pictures (colour, normal, roughness) go into `assets/common/tex/<name>_color.png` and so on; the figure is entered under `MADE` in `src/fight/figure.gd`.
- The hands get two shapes, closed round a hilt and empty; `figure.gdshader` changes between them by how near the hilt is (`grip`: the number of the carried part, `GRIP` in `src/fight/figure.gd`) and spreads the turn of the hand along the whole arm.
- `assets/models` has a `.gdignore`: the game does not load the GLB itself.

The game only uses the files in `assets/`; nothing in `src/` reads from `prototypes/`.
