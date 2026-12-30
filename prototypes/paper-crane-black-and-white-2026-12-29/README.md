# Paper Crane, black and white

PROTOTYPE - NOT FOR PRODUCTION

A copy of `prototypes/storm-directors-cut-2026-12-29` (which stays as it is), taken further on graphics, play, sound and speed. What is new: `CHANGELOG.md`. Everything the older README says about the story and the fight still holds.

**Question:** what is this game if it is made like a samurai film from around 1960?

**Status:** built and checked in headless Chromium; waiting for the person's verdict. Not yet run on a phone.

**Findings:** see "What I learned" below.

## How to run

Open `index.html` in a browser. It is one file and needs no network. Pause has "Picture: black and white / colour" for the older picture.

```
node build.mjs                 # puts index.html together
node test.mjs cuts veil sneak  # one or more parts of the check; without a name, all of them
CASE=yard node test.mjs light  # points and milliseconds per frame, one place at a time
```

`?colour` starts in colour, `?manual=1&seed=1` starts without the title and stands still until a script moves it on.

## Where the new things are

| File | What |
|---|---|
| `film.js` | The black-and-white print: mist, blown dust, glow, light meter, grain, wear, wipes, burning film |
| `cuts.js` | Solids a blade parts anywhere, and how the pieces fall; sparks; thin cloth strips |
| `grove.js` | Bamboo, straw rolls, paper lanterns; the blades of both sides; oil that burns |
| `veil.js` | Camp curtains: cloth of points and threads, tears, shadows, who can see through |
| `figures.js`, `sculpt.mjs` | Bodies, hands, hair, cloth, hats and veils. After a change: `node sculpt.mjs`, then `node build.mjs` |
| `surface.js`, `stuff.glsl` | The relief textures: painted and compressed on the graphics chip, and how a shader reads them |
| `leafage.js` | Leaves, needles and bark |
| `flame.js` | Flames |
| `motes.js` | Dust, seeds, ash and sparks in the air, moved by the graphics chip alone |
| `gait.js` | How people stand, walk, run, brake and turn |
| `weight.js` | Weight and joint limits of limbs, bodies on bodies, hand on the wound, feet on what lies there |
| `sound.js` | Rooms (open, wood, yard), sounds made in code, the projector |

## What I learned

- Grain does not hide a low resolution. Side by side on a desk it seemed to; the first person who played it on a phone called the picture blurry.
- A face with few triangles looks ridiculous however long one works on it. A brim, a cloth and darkness look like a film.
- A blade that can stick in bamboo turns a grove into cover, without any new button or text.
- One light behind a cloth and nine capsules for a man are enough for a readable shadow.
- Kill scenes have to be judged as film strips next to the last version. Mist, dust and firelight each looked right alone, and together they turned the men grey.
- A light meant for blades found every grey thing in the world. What a light is for has to be asked of the material, never of the colour.
- Physics that is only watched at full speed is not checked. Every kill is shown in slow motion, where steps are up to twenty times smaller, and a push that is fixed per step becomes twenty times stronger.

## Known limits

- Speed on a real phone is not measured. In this container the processor's share is 4 to 6 ms a frame; the graphics chip's share is unknown.
- Curtains block sight and slow people down, but nobody is stopped by one.
- A tear is as wide as the weave, about 30 cm.
