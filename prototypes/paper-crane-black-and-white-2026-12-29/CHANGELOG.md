# Paper Crane, black and white: everything that changed

Compared with `prototypes/storm-directors-cut-2026-12-29`, which is untouched. The file in brackets is where it lives.

## Second round, 29 and 30 December

Compared with the first black-and-white version (commit `97c8896`).

### Picture

- **Surfaces.** Twelve relief textures (rock, earth, gravel, bark, plank, plaster, thatch, weave, skin, leaf litter, iron, braided straw) with height, tone and gloss. They are painted by the graphics chip while the page loads and block-compressed there (EAC and RGTC), so they add nothing to the file. Filtering is anisotropic, 8 times, 4 on slow phones (`surface.js`, `stuff.glsl`).
- **Bare earth has depth**: the relief shifts with the view, with patches of pebbles and damp hollows that catch the moon (`build.mjs`).
- **Anti-aliasing over time**, with a history that is thrown away where something moved in front (`film.js`).
- **Shade in corners and creases**, worked out from the depth of the picture, and short shadows where things touch (`film.js`).
- **Mist in depth.** It begins a few steps from the camera, so people stand clear of it. Fires glow in it (`film.js`).
- **Lens blur** with smooth round discs, in cut scenes and at a death (`film.js`).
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
