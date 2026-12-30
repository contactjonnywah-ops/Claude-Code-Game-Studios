# Paper Crane, black and white: everything that changed

Compared with `prototypes/storm-directors-cut-2026-12-29`, which is untouched. The file in brackets is where it lives.

## Trees and rocks from the studios, 30 December

- **Trees grow in Tree Studio's code, boulders in Rock Studio's** (`groves.js`, `build.mjs`). They were the simpler ones of World Studio. Maple, birch and pine now have forked limbs, a trunk that widens into roots, and separate clouds of leaves. Both tools are unchanged.
- **One seed, two copies.** Within 15 to 20 metres a tree is the fine copy, beyond that a light one of the same shape. Boulders change at 20 to 27 metres. The leaf pictures, wind and the grass on the rocks are still World Studio's.
- **Cost** in the software renderer: about the same points as before, and the time of one picture is between the same and 15 percent longer from run to run. To pay for it, grass and bushes thin out a little sooner with distance, and boulders cast the shadow of their light copy.
- New test: `grove`.

## Frame rate, 30 December

- **Plants beyond 15 metres** have a shader of their own without bark relief, needle relief, puddles and half of the shadow samples (`build.mjs`). Bark relief now ends at 15 metres; it ended at 43.
- **People and buildings are drawn first**, then near plants, then far ones, so less is painted that nobody sees (`build.mjs`). Together one picture takes 22 to 34 percent less time in the software renderer. No phone was measured.
- **A steady 30.** A phone that cannot show 60 pictures a second is held at 30 and gets a better picture for it. Every few minutes the game tries 60 again. Fast screens are held at 60 to 90, which saves heat (`app.js`).
- **Fixed:** when the game tried a better picture and it was too slow, it stayed there for 30 seconds or more. It now goes straight back.
- **Pause has a frame rate readout**, FPS off or on, off at first: pictures a second, step of the picture (7 is the best), its size, and the time the game's own code takes for one.

## Ring, blood and steel, 30 December

- **The ring that closes** is back on Story and Samurai. One cut, the hardest, has none (`hud.js`). It had been on Story alone.
- **Blood is red at all times**, not only during a great kill (`demo.js`). Every cut throws two to three times as much and marks the ground (`build.mjs`).
- **It stays on the ground.** When the picture of the ground moves to the next place, what lies there moves with it (`stain.js`, `move`). It used to be wiped.
- **Sparks** start on his blade, already in flight. They used to start in his chest and stand still there while the picture held (`cuts.js`, `build.mjs`). A plain block now rings as well.
- **Slow phones.** The game measures its speed and lowers the resolution, but each cut in the camera started the measuring again, so a hard fight never got a lighter picture. What was measured now counts across cuts, a very slow phone goes down two steps at once, and the step is remembered for the next visit (`app.js`).

## Closer and slower, 30 December

- **Camera** a good fifth closer: 2.4 instead of 3.1 metres, before the correction for wide screens, and as much nearer in a fight (`build.mjs`).
- **After a heavy blow** the free hand lets go of the hilt instead of snapping away (`build.mjs`).
- **Pace.** Running 4.2 instead of 5 m/s on the road and 5.4 instead of 6.2 in a fight, sprinting 7 and 8.2 instead of 8.2 and 9.4 (`journey.js`). His blows take 11% longer, theirs 14%, and the pause before the next man comes went from 1.25-1.8 to 1.9-2.7 seconds (`build.mjs`, `pack.js`).
- **Battle music** played anew at 100 instead of 112 beats a minute, Raizo's at 84 instead of 92, since every blow lands on a beat (`tunes.json`, `bake/music`).
- **The light of the blade** no longer leaves points darker than black (`actors.js`).
- **Test of the camp:** it measured the camera while the next land was being made and nothing was drawn. It now waits (`test.mjs`).
- **The farm** opens on the burnt house, the lantern and the crane, no longer on a bank of grass (`journey.js`).
- **The yard** of the noble house: the straw rolls stand together at the back, out of his way, without the patchwork (`grove.js`, `cuts.js`). A new try begins in front of the steps, clear of the stone lantern (`valley2.js`).

## Light, shadow and grading, 30 December

Measured against five stills from old samurai films: large areas there differ more in brightness than ours did, and small detail glitters less.

- **Pale night sky and lit mist.** The sky is lighter near the horizon and round the moon, and goes darker overhead. Clouds are broken, with light behind them. The ground stays dark (`water.js`, `build.mjs`).
- **Depth.** Mist grows with distance at night, so hills, trees and men behind each other separate. Places that already have fog get less of it (`water.js`).
- **Dark clothes.** The hero and the ronin wear darker cloth and stand out before the mist (`body.js`).
- **Soft shadow edges.** Four taps on a turning disc instead of a fixed square (`build.mjs`).
- **Calmer plants.** Grass ears and leaves no longer glitter (`build.mjs`). Bamboo is darker, without bright rings (`cuts.js`).
- **Wet ground.** The dots in reflections stood still; now they move with every picture and mostly average out (`build.mjs`).
- **Rain and petals** no longer leave points darker than black at their edges (`build.mjs`).
- **Print.** Softer curve with black kept for what is near, less sharpening, lighter vignette (`film.js`, `demo.js`).

## Models: the hero and the farmhouse, 30 December

A trial of three steps on one figure and one house, before anything else is changed.

- **The hero's triangles sit where they are seen.** Hair and face under the hat used a fifth of them. Each material now has a share, and he is sculpted a quarter finer before he is thinned out. Shoulders, arms and knees are rounder with 25,000 triangles in place of 26,000 (`sculpt.mjs`).
- **Four levels of detail** for him in place of two: 25,000, 11,000, 4,600 and 2,900 (`figures.js`). This does not measurably change the time of a frame.
- **His sleeve no longer makes a spike at the elbow**, and the sword's grip is bound with cord, not with four blocks (`sculpt.mjs`, `build.mjs`).
- **The figures file is 484 KB, it was 582 KB**, because neighbouring triangles are stored next to each other (`sculpt.mjs`).
- **The farmhouse has rounded, worn edges** on beams, boards and furniture, and its kettle and pots are round (`actors.js`, `journey.js`).

## Third round, 30 December

Compared with commit `9af4eaf`.

### Picture

- **Sharp.** The page used to draw about 1235 points across for a screen of 2380 and stretch the result. It now draws at the screen's own sharpness. The lens blur is gone, the grain is finer (`film.js`, `demo.js`).
- **Nobody smears when he moves.** The filter over time measured people's movement in the old arena's coordinates, so it never knew that they moved (`demo.js`, `film.js`).
- **Harder moon, contact shadows, darker shade** (`film.js`, `actors.js`).
- **Wet ground mirrors what stands on it**, with a ray through the last picture, like the river (`build.mjs`).
- **Dust, seeds, ash and sparks** float in the light and are lit by the fires near them. The graphics chip moves them, the processor does nothing (`motes.js`).
- **Nobody shows a face.** The hero wears a farmer's straw hat and a scarf up to his nose. The ronin wear wide hats with a cloth over the mouth. The basket hat of a wandering monk belongs to the duelists alone: whoever wears it waits for the first strike. Raizo keeps his iron mask. Sayo stands behind a gauze veil. Under all of it is only darkness (`sculpt.mjs`, `figures.js`).
- **The stand-off looks at straw and steel**: the hand on the hilt, the brim of the other hat, then past his own brim (`eyes.js`). On steep ground these shots used to miss him (`play.js`).
- The kite is rolled up on his back, so that his back can be seen to move (`journey.js`).
- The two-colour second of a kill stays inside the black bars.

### Movement

- **The hero**: arms swing against the legs; he brakes and turns on a planted foot; the end of a cut is held for a moment and uncoils from the hips; hits throw him according to where they came from; he puts a hand down on hard landings and rolls out of a fall at a run (`gait.js`, `body.js`, `dodge.js`).
- **Every enemy has his own** stance, pace, lean and way of carrying his weapon. They look around, shift their weight, feint and recover (`gait.js`). Raizo shifts his weight and moves his blade while he waits.
- Elbows no longer flick over and feet no longer snap to the ground. `node test.mjs gait` fails if a joint jumps between two pictures.

### Play

- **The screen is empty** in normal play: no objectives, hints, arrows, counters or place names. Life shows when he is hurt or in a fight, breath when he is nearly spent. The buttons are listed under Pause, Controls.
- **Chapter 1 has five short cutscenes and about eight spoken lines.** Riders, the bridge and ordinary fights start in play.
- A gust of leaves blows the right way when he has stood still for a while.
- He can dodge out of nearly every blow and out of a stagger, cut out of a run, and runs without tiring on the road.
- **A stand-off is asked for**: walk up to a man with Strike held. Otherwise he simply fights.
- Men turn their heads at a noise, get up when they see a dead man, and walk round fire. The camp can be entered from any side, and each quiet kill there means one man fewer later.
- **A man in the snow**: on the empty pass somebody stands and waits (`journey.js`).
- The last man of a fight dies in his own way before the next stretch begins; a body that goes over the bridge falls all the way to the river; the fight drums no longer play over the raid (`journey.js`, `edge.js`, `app.js`).
- Pine boughs of single needles, no dust discs in front of the lens (`leafage.js`, `motes.js`).
- Closing rings show in Story mode only, except the one of the stand-off.

## Second round, 29 and 30 December

Compared with the first black-and-white version (commit `97c8896`).

### Picture

- **Surfaces.** Twelve relief textures (rock, earth, gravel, bark, plank, plaster, thatch, weave, skin, leaf litter, iron, braided straw) with height, tone and gloss. They are painted by the graphics chip while the page loads and block-compressed there (EAC and RGTC), so they add nothing to the file. Filtering is anisotropic, 8 times, 4 on slow phones (`surface.js`, `stuff.glsl`).
- **Bare earth has depth**: the relief shifts with the view, with patches of pebbles and damp hollows that catch the moon (`build.mjs`).
- **Anti-aliasing over time**, with a history that is thrown away where something moved in front (`film.js`).
- **Shade in corners and creases**, worked out from the depth of the picture, and short shadows where things touch (`film.js`).
- **Mist in depth.** It begins a few steps from the camera, so people stand clear of it. Fires glow in it (`film.js`).
- **New leaves**: every leaf painted by itself with ribs, lean and moonlight shining through; needle boughs on the pines (`leafage.js`).
- **Water** mirrors its banks and carries foam (`water.js`).
- **People**: hair in strands, hands with fingers, bare chests with skin and collarbones, light in the faces, woven cloth. The boy has a child's proportions (`figures.js`, `sculpt.mjs`, `village.js`).
- **Cliffs** show strata and cracks from afar too. Blown dust no longer clings to them, and the night dimming no longer cancels the relief (`build.mjs`, `film.js`).
- **Ferns** have fronds with air between them, and level paths have no kerb (`leafage.js`, `build.mjs`).
- **Flames** with tongues, edges and a hot heart, over logs and a ring of stones (`flame.js`). They used to be white clouds.
- Stone is no longer lit like steel. Wells, lanterns and footings used to be plain white (`actors.js`).
- A tree between the camera and the hero opens (`build.mjs`).

### Bodies

- **Limbs have weight and their joints have limits** at elbow, knee, hip and neck. A falling man puts a hand out. Nobody folds up like a knife (`weight.js`).
- **Bodies lie on each other**, and whoever walks there steps on them (`weight.js`).
- **The cut goes where the blade went**: it is worked out from the blade's own path through his body (`dying.js`).
- **A wounded man holds his wound** (`weight.js`).
- A man run through is braked by the steel and no longer drags the hero along (`dying.js`).
- **Bodies come to rest in slow motion.** Joint limits used to kick a body on at every tiny step, so it thrashed and could climb a wall (`weight.js`, `build.mjs`).
- Hair and headband slow down with the shot (`build.mjs`).
- Whole curtains slow whoever goes through them (`veil.js`).

### Sound

- The music stops at the gong before a duel, and so do the insects. Insects also stop near a hidden man (`standoff.js`, `score.js`).

### Speed

- Drawn by the processor alone, a picture takes about a third longer than before this round. The page still lowers its own quality when pictures come too slowly, and the lowest step now costs less than half of the highest.

## First round: picture

- **A black-and-white print of its own.** Film that sees blue more than red, a light meter that adapts, silver grain, dust and scratches, a soft glow round lamps, black bars in fights. Blood turns red at the worst moments and nothing else does (`film.js`).
- **Mist, and dust driven along the ground** in the camp, on the road and in the lord's yard, lit by fires and the moon (`film.js`).
- **A lamp behind the actors** so that dark clothes stand out from a dark night (`actors.js`).
- **One scene pushes the last one off the screen** where the story jumps, and the film burns through when he dies (`film.js`, `demo.js`).
- **Raked gravel** in the lord's yard, with rings round the lanterns (`build.mjs`).
- **Real sparks** where steel meets steel: they fly, fall, bounce, go out and light the men. The drawn stars are gone (`cuts.js`).
- **Faces.** They used to be black under the hair. Now there are eyes, lids and brows, his hair is parted, and in the stand-off the camera sinks until his opponent's eyes come out from under the hat (`figures.js`, `sculpt.mjs`, `eyes.js`). The boy and Kana lose their stuck-on doll faces (`village.js`).
- **Story pictures checked one by one.** Bamboo no longer stands in front of what a picture is about, Raizo's second line is said to the camera, and Ume can be seen while she speaks (`cuts.js`, `raid.js`, `journey.js`).
- His headband is cloth (`grove.js`). The camera stays out of houses, and what stands between it and him thins out (`glory.js`, `cuts.js`).

## Play

- **Bamboo, straw rolls, lantern posts and curtains can be cut** wherever the blade goes through. Pieces fall, roll and lie; a long stem floors whoever it lands on (`cuts.js`, `grove.js`).
- **Their blades do it too, or stick.** A man whose sword stays in a stem has his hands full for a moment (`grove.js`).
- **A cut lantern spills its oil.** It burns for some seconds, and men can be kicked into it. It burns him as well (`grove.js`).
- **Light and dark matter when sneaking.** So do blown dust and cloth (`sneak.js`).
- **Curtains round the camp**: wind fills them, people lift them, blades tear them, and whoever stands by the fire throws a shadow on them (`veil.js`).

## Sound

- Rooms: open ground, wood and walled yard answer differently. Far sounds are duller and come later (`sound.js`).
- Made in code: bamboo cracking and knocking in the wind, leaves, straw, tearing and snapping cloth, steps in gravel, the projector, melting film (`sound.js`).
- Day birds are out, since the whole chapter is at night (`score.js`).

## Speed

- The world is drawn at .8 size under the grain, and nothing is drawn under the black bars (`demo.js`).
- One whole picture, 802 by 556 points, drawn by the processor alone: 14 to 20% faster than the version it came from, measured in four places (tall grass, camp, yard, wood).
- The page is 8.7 MB, .2 MB less than the copy it came from.
