# Roblox Town Studio

Plans and builds whimsical fantasy villages and small towns that nobody has to lay out by hand. Open `index.html` in a browser, on a computer or a phone. There is nothing to install and it needs no network.

This is the version to try the ideas in. The Roblox Studio plugin comes after it.

## What it does

1. **Reads the land.** It looks for a flat, dry place for the square, and for ways in from outside.
2. **Plans the town.** Main streets climb along the slope from the ways in to the square. Lanes loop out and come back, so there are few dead ends. Short stairs cut between levels. The town hall or temple looks over the square. Shops and the inn stand in the middle, cottages with gardens at the edge, the smithy off to one side, and a windmill on high ground or a lighthouse.
3. **Handles height.** Houses are cut into the hill, raised on stone, or stand on posts. Steps lead up to doors. Walls hold back the land beside streets.
4. **Designs every building from rules.** Crooked gables, floors that jut out, hanging turrets, balconies, domes, roof gardens, mushroom caps, and houses joined over a lane. No two are the same.

| Theme | What you get |
|---|---|
| Hillside village | Timber houses on a slope by a lake, with a clock tower and a windmill |
| Cliffside town | White and pastel houses on steps of cliff, with domes, stairs, a harbour and a lighthouse |
| Treetop village | Round huts on decks in giant trees, with rope bridges and winding stairs, and cottages below |

## Using it

- **Look**: drag to turn, two fingers or the wheel to zoom, right drag or two fingers to slide. Tap a house for *Another design*, *Keep*, *Remove* and a *Move* pin. Tap a street to change all its houses.
- **Plan**: drag the square and the ways in. The rest of the town follows. Arrow keys move a pin too.
- **Walk**: W A S D and drag, or the left and right halves of a touch screen.
- **Whimsy** goes from tidy to wild. **Slopes** goes from gentle to steep.
- **New town** keeps the land and the houses you kept. **New land** and another theme start clean.
- **Menu** saves a town to a file and opens it again. The last town also comes back by itself.

The same settings always give the same town.

## Limits

- The outside of buildings only. No rooms, town walls or towns above 60 buildings yet.
- The town fits in a square of 448 studs.
- A new town holds up the page while it is worked out: about a second on a computer, longer on a phone.
- A building has 2,000 to 16,000 triangles, split by surface. The inn is the heaviest.

## For developers

`index.html` holds everything. The planner (`makePlan`), the shapes (`Kit`, `drawTown`) and the walking rules (`floorsAt`, `solidAt`) use nothing from the browser, so that they can move to Luau. Plants, the renderer and the shape kit were copied from `../roblox-build-studio`.

`node test.mjs` walks through 36 towns on foot and checks that every door, deck and way in is reached, that nothing overlaps, and that the page's controls work. It needs Playwright.
