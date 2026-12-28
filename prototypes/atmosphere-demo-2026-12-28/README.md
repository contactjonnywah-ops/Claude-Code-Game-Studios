# Storm at the falls

PROTOTYPE - NOT FOR PRODUCTION

**Question:** do the world, water, effects and post-processing tools work together as one picture, outside Roblox?

**Status:** built and checked in headless Chromium; waiting for the person's verdict.

**Findings:** the code of all four runs on one page once light is kept linear until the last step, and camera, sun, weather and ground are shared. Open: how it runs and sounds on a real phone.

A one-minute film with free camera, made to see how the four art tools look together. Open `index.html` in a browser; it is one file and needs no network.

| Part | Comes from |
|---|---|
| Land, cliffs, trees, grass, shadows | `tools/roblox-world-studio` |
| River, pool, waterfall, sea, sky, clouds, rain, lightning, rainbow | `tools/roblox-water-studio` |
| Hit effects, strikes, lightning on the ground, all blow and thunder sounds | `tools/roblox-fx-studio` |
| Bloom, sun rays, colour looks, grain, vignette, hit flashes | `tools/roblox-postfx-studio` |
| The fight | one real fight, played by the test bot in `prototypes/grey-room-spike-2026-12-28` and recorded |

`build.mjs` cuts the working code out of the tools and joins it: one camera, one sun, one weather, one picture. The tools are not changed. If a tool changes so that a cut no longer fits, the build stops and names the line.

```
node build.mjs            writes index.html
node bake.mjs water       lets the river run until it rests (after a change to the land), then build again
node bake.mjs duel 1      records a new fight, the number picks which one, then build again
node test.mjs             all checks; add film1, film2, story, hands or parts to run one
```

`demo.js` holds the land, the weather, the looks, the shots and what happens at each blow. `app.js` holds the buttons.

Limits: the fight is a recording, nobody plays. Blood flies but leaves no stains on the grass. The camera can pass through trees in Look around. Speed on a real phone is not measured; a slow one gets fewer pixels, then less grass.
