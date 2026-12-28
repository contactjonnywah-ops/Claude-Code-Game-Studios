# Water and Weather Studio

Rivers, waterfalls, surf and weather in the painterly style of the other studios. One file: open `index.html` in a browser (a phone works too). Nothing is loaded or sent.

The browser version is for trying out looks and rules on five test landscapes. It does not change the game.

- **Land**: the test landscapes, and what the tool recognises in them: beach, rocky shore, sea cliffs, waterfalls, rapids, lakes, and rocks by how hard the water hits them. Press a line to go there. The four views show it on the land.
- **Water**: river strength, foam, clearness, ripples, spray, drifting things, and two colours for each zone.
- **Shore**: surf, time between waves (5.5 s in a light wind, as in the game's `Shore.client`), run-up on beaches, spray on cliffs, how far the tide moves and when it is high.
- **Weather**: by the clock, or one of eleven kinds held. Wind is a slider on top of the weather's own; storms, blizzards and sandstorms blow hard whatever it says. How often each kind comes is set for each zone.
- **Clock**: the game's 24-minute day (`Data/DayCycle`) or a day of another length, the day as a strip, and planned weather with its hours, zone, how often and how likely. "Same time as my game's servers" goes to the hour the game has now.
- **Tools**: rocks to place and drag, dig, raise, springs, and zones to paint. The water answers at once.
- Save and Open keep everything in `water.json`.

## How it decides

- **Water** is simulated on a grid of 256 by 256 cells of 2 studs, 40 times a second (shallow water equations). None is lost, except that a thin film dries up.
- **Coast**: every place where water meets land is sorted by how steeply the land rises there: under .26 beach, under .62 rock, above that cliff. How far one can look out over open water sets the strength of the surf, so bays are calmer.
- **Sea** (`windOf`, `seaState`, `tideAt`): the wind sets how high, how choppy and how quick the waves are, and a gale drives the water up the shore. High tide comes twice a day by the clock. The coast is looked at again as the water moves, a little in every frame.
- **Zones**: the water and its weather take the zone of the nearest banks, and blend between them. A zone may turn weather into its own: rain is snow in Frostfang Reach and ash on Cinder Peak.
- **Rocks** (`collide`): speed, depth and size give one of five answers: still, ripples, wake, rapids, torrent. They set how far the water piles up, the wake, the foam and the spray. A waterfall begins on the river above it, follows the water over the edge, and breaks on ledges. It is drawn with the river's own water: clear over the edge, and whiter the further it has fallen.
- **Weather** (`forecast`): worked out from the time, the zone and one number, so every server and player gets the same without messages.

## Checks

`node test.mjs` (all but the page), or by part: `flow`, `rocks`, `found`, `clock`, `weather`, `sea`, `page`, `phone`. The last two need Playwright. The parts can run side by side.

The code between `@core` and `@page` uses no browser features, so that a plugin can use the same.

## Limits

- Speed has not been measured on a real phone. The picture gets coarser by itself when it is slow.
- No sound: the Sound Desk plugin looks after the game's sounds.
- Banks can look angular from very close by, because a cell is 2 studs.
- Roblox can't run this simulation for a whole map. A plugin would work the water out in Studio, and place falls, foam and spray.
