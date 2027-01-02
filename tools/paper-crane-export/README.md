# Paper Crane export

Takes both valleys, their plants, all figures, their movements and the table of the story out of the web version and writes them as Godot files into `assets/common`, `assets/valley0`, `assets/valley1` and `assets/data/chapter1.json`.

1. Copy the web version's page (`prototypes/paper-crane-black-and-white-2026-12-29`) and make the copy hand out what the scripts read: `F.strike2`, `F.act2`, `__shapes`, `__lv`.
2. `PAGE=<copy> OUT=<folder> node run.mjs` writes raw numbers; `PART=` runs one part alone.
3. `godot --path . -s tools/paper-crane-export/convert.gd -- <folder>` turns them into `.res` files. It needs a screen (or `xvfb-run`).
4. `convert_valley.gd -- <folder> <what>` does the same for `valley 0`, `valley 1`, `ford`, `man <who>`, `hero`, `folk`, `story` and `pine`.
5. `godot --headless --path . -s tools/paper-crane-export/ground.gd` lays the heights people walk on onto the ground as it is drawn. Run it again after every `valley`; without it people hang up to 25 cm in the air or sink in.

`assets/data/chapter1.json` was finished by hand afterwards (what is said, tunes, short scenes): running `story` again overwrites that.

## People made with Meshy

`godot --headless --path . -s tools/paper-crane-export/meshy.gd -- assets/models/isaku.glb hero lying` puts a GLB with a Mixamo skeleton (fingers included, arms out to the sides) into the figures named after it, so that all recorded movements work on him. Hat, drum and sword stay those of the old figure.

- The ronin came in the same way: `-- assets/models/ronin.glb ronin`. Cloth too dark for the night is lifted with `LIFT` in `src/fight/figure.gd`.
- His recordings are then mended with `mend_moves.gd -- ronin 13`: the free hand reaches for the hilt instead of jumping there, the arms keep a steady roll, and on guard his feet stand still. It always starts from the recorded file: `git show 76da7e5:assets/common/ronin_moves.res > assets/common/ronin_moves.res`.
- It starts from the old figure: before running it again, `git show 76da7e5:assets/common/hero.res > assets/common/hero.res`, and the same for the other files of that figure (`_shade`; `lying` for Isaku).
- The three pictures (colour, normal, roughness) go into `assets/common/tex/<name>_color.png` and so on; the figure is entered under `MADE` in `src/fight/figure.gd`.
- The hands get two shapes, closed round a hilt and empty; `figure.gdshader` changes between them by how near the hilt is (`grip`: the number of the carried part, `GRIP` in `src/fight/figure.gd`) and spreads the turn of the hand along the whole arm.
- `hatless` after the name of the GLB leaves out the old straw hat, for models that bring their own headgear: `-- assets/models/big.glb hatless brute`. The five came in this way on 1 January 2027: `basket` duelist (Kenzo, Jubei), `armor` spear and shield, `big` brute, `archer` bow, `ninja` chain. Raizo still has his old body.
- `python -I glb_pictures.py assets/models/big.glb assets/common/tex/big` takes the three pictures out of a GLB.
- What a figure carries hangs where `HUNG` in `src/fight/figure.gd` says; `REACH` and `FISTS` are for hands that hold a shaft, a shield or a bow.
- `assets/models` has a `.gdignore`: the game does not load the GLB itself.

## Kanabo and kotsuzumi

- `godot --headless --path . -s tools/paper-crane-export/gear.gd -- brute hero` builds them out of numbers and puts them in the place of the hammer and the old drum. It starts from `git show e177e96:assets/common/brute.res`, `hero.res` and both `_shade.res`.
- `mend_kanabo.py` then keeps the left hand on the club in both blows and lays its end on the ground after the overhead one. How: see the top of the file. It starts from `git show e177e96:assets/common/brute_moves.res`.

## The camp at the second man

`camp.gd` sets the small camp down on the ground it stands on: it hung in the air. It changes `assets/valley0/things.res`, `wall.res` and `kind.res`.

## The horse

`godot --headless --path . -s tools/paper-crane-export/steed.gd` turns `assets/models/horse.glb` into `assets/common/horse.scn`: skeleton, skin and four gaits (stand, walk, canter, gallop) on the spot, with the metres a stride covers. The three pictures come out of the GLB with `glb_pictures.py` as `assets/common/tex/horse`. Where the rider sits is `SADDLE` in `src/fight/horse.gd`. Its paint is `src/shaders/steed.gdshader`.

`godot --headless --path . -s tests/held.gd` sets sixty riders down anywhere and fails when a horse stays stuck.

## Hands within what a wrist and a forearm can do

The recordings turned palms by up to half a circle. `mend_hands.py` (numpy, scipy) looks for elbows, palms and wrists that a man can have, and lets the sword give a little where no arm could hold it. Always from the recorded files (`git show eafae8a:assets/common/<who>_moves.res` and `.json` for hero and ronin, the commit before this one for the others); about ten minutes for all eight:

1. `godot --headless --path . -s tools/paper-crane-export/moves_raw.gd -- out <folder> hero ronin duelist spear shield brute bow chain`, and copy their `.json` from `assets/common` into the folder.
2. `python tools/paper-crane-export/mend_hands.py <folder> <folder> hero ronin …`; `only=e_thrust` does one move alone. In the moves under `POINTED` the hands give and the blade keeps its way, in all others it is the other way round.
3. `moves_raw.gd -- in <folder> hero …`, and copy the `.json` back.

`tests/unit/fight/test_hands.gd` fails when a palm is beyond its limits again.

The game only uses the files in `assets/`; nothing in `src/` reads from `prototypes/`.
