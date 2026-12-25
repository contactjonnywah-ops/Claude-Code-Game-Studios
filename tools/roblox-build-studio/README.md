# Roblox Build Studio

A building tool that works like the one in Rust. You pick a piece, see it as a blue blueprint, and it snaps into place. The look is worked out for the whole building every time you add a piece, so posts, stones, boards and roofs run on from one piece to the next. Open `index.html` in a browser. It needs nothing else.

## Building

| | Mouse and keys | Touch |
|---|---|---|
| Choose a piece | Right mouse or Q opens the wheel | Tap the piece button |
| Place | Click | Tap the spot, then Place |
| Set the height of a foundation on open ground | Look or move up and down, click to build, right mouse or Esc to cancel | Drag up and down, then Build or Cancel |
| Turn a piece, or change the shape of a window, door, archway or roof | R | Turn |
| Styles | 1 to 6 | Tap a style |
| Hammer: restyle, turn, remove | H, then click, R or X | Hammer |
| Walk or overview | V | Buttons at the top |
| Walk | W A S D, Space, Shift | Left thumb walks, right thumb looks |

- Blue means the piece fits. Red means it does not, and a short line says why. Amber means it will stand but has weak support.
- A foundation on open ground stays a blueprint after the first click, so that you can raise or lower it. The height goes in whole studs, one stud being about a foot, from the lowest ground under it to 24 studs above that. One that joins a neighbour takes over its height and is built at once.
- Foundations can go into a slope, up to 24 studs deep. The land is dug out round them, with a bank, and filled in again when they are removed.
- Support works as in Rust. Foundations stand firm and every piece further away is weaker. Remove a wall and whatever only that wall held up falls down.
- Pieces: foundation, floor and roof as squares and triangles, wall, doorway, window, archway, half wall, railing, steps, and four kinds of stairs: turning, straight, spiral and tower.
- Stairs turn themselves towards the floor they should reach, and their landing runs up to it. With a floor right above they cut an opening in it, with a railing round. Turn goes through four directions, then the mirror image.
- On triangles every kind of stairs becomes tower stairs: they wind up along the edge over three triangles in a row round one point. The next flight goes on where the last one ends. Turn winds them the other way.
- A new piece flies from your hand in chunks of its material and builds up from the bottom, in about two and a half seconds. You can walk on it at once.
- Windows, doors and archways have three shapes in every style: arches, circles, ovals, moon gates and points.
- Six triangles in a ring become a round tower, with bent walls and a cone or toadstool roof. A side goes straight again when something joins on there.
- Styles: Twig, Wood, Stone, Crystal, Lantern, Grove. They can be mixed in one building.
- Banners, ivy, blossom and mushrooms appear as a building grows.
- Menu: five example buildings that build themselves, time of day, save and open. The building is also kept in the browser.

## How it is put together

One cell is 12 studs wide and one storey is 12 studs high. A piece is `{ id, kind, style, y, v, turn }`, where `v` holds its corners on the ground plan and `y` its height.

1. **Rules** (`sockets`, `refusal`, `strength`, `without`): where a piece can snap, why it cannot, how firmly it stands and what falls.
2. **Joining** (`units`, `assemble`): splits the building into walls, posts, cells and whole roofs, and draws again only those whose surroundings changed. Walls are cut along the curve of an opening (`block`, `skin`, `carve`) and each frame is one unbroken moulding (`sweep`).
3. **Styles** (`STYLES`): how a wall, post, railing, floor and roof look. A new style is one more entry.
4. **Drawing and controls**: only for the browser.

Parts 1 to 3 use no browser features, so they can move to Roblox as they are.

## Limits

- Building is free: no wood or stone to collect, no locks, no damage.
- Doors stand open. You cannot walk on roofs.
- The walls of a round tower stick out under a roof that is not part of the ring.
- Aiming treats a roof as flat, so the hammer can miss near a high ridge.

## Test

`node test.mjs` runs everything. `rules`, `mesh`, `app`, `walk` and `start` run one part each and can run side by side. The last three need Playwright with Chromium.
