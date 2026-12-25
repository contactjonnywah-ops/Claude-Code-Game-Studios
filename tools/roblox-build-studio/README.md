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
| Open or close a door or shutters | Look or point at it, E | Aim at it, then the button that appears |
| Hammer: restyle, turn, remove | H, then click, R or X | Hammer |
| Walk or overview | V | Buttons at the top |
| Walk | W A S D, Space, Shift | Left thumb walks, right thumb looks |

- Blue means the piece fits. Red means it does not, and a short line says why. Amber means it will stand but has weak support.
- A foundation on open ground stays a blueprint after the first click, so that you can raise or lower it. The height goes in whole studs, one stud being about a foot, from the lowest ground under it to 24 studs above that. One that joins a neighbour takes over its height and is built at once.
- Foundations can go into a slope, up to 24 studs deep. The land is dug out round them, with a bank, and filled in again when they are removed.
- Support works as in Rust. Foundations stand firm and every piece further away is weaker. Remove a wall and whatever only that wall held up falls down.
- Pieces: foundation, floor and roof as squares and triangles, wall, doorway, window, archway, half wall, railing, steps, and four kinds of stairs: turning, straight, spiral and tower, and five pieces that hang on a building:
  - **Porch**: at the edge of a foundation, with round steps down to the ground. Straight under a balcony, floor or bridge it has no roof of its own and its posts carry what is above.
  - **Balcony**: at a free edge of an upper floor. Put a door or an archway behind it.
  - **Bay window**: a wall with a glass bow in front and a seat inside.
  - **Roof window**: at the edge of a roof. A gable turns into a slope there.
  - **Bridge**: starts at a free edge of a floor or foundation. Pieces in a row share one arch.
- Stairs turn themselves towards the floor they should reach, and their landing runs up to it. With a floor right above they cut an opening in it, with a railing round. Turn goes through four directions, then the mirror image.
- On triangles every kind of stairs becomes tower stairs: they wind up along the edge over three triangles in a row round one point. The next flight goes on where the last one ends. Turn winds them the other way.
- A new piece flies from your hand in chunks of its material and builds up from the bottom, in about two and a half seconds. You can walk on it at once.
- Windows, doors and archways have three shapes in every style: arches, circles, ovals, moon gates and points.
- Doors have two leaves that swing inwards, windows have a pair of shutters that swing outwards, each style with its own. A shut door blocks the way. New ones are shut. Files and the browser keep what is open.
- Windows have clear, lightly tinted glass (Twig has none). So have the panes in Wood doors. Sunlight falls through them.
- Six triangles in a ring become a round tower, with bent walls and a cone or toadstool roof. It bulges a little at each storey, widens slightly towards the top, and its tip bends over. It stays straight up to the highest floor where something joins on, and that side goes flat.
- Styles: Twig, Wood, Stone, Crystal, Lantern, Grove. They can be mixed in one building.
- Timbers are thick and bent: posts swell at head and foot, beams bow, brackets carry the eaves, ridges sag and rise at the gables, gable boards end in a curl and pointed roofs in a bent tip.
- Banners, ivy, blossom and mushrooms appear as a building grows.
- Menu: six example buildings that build themselves, time of day, save and open. The building is also kept in the browser.

## How it is put together

One cell is 12 studs wide and one storey is 12 studs high. A piece is `{ id, kind, style, y, v, turn }`, where `v` holds its corners on the ground plan and `y` its height. A door or window that is open also has `open: true`.

1. **Rules** (`sockets`, `refusal`, `strength`, `without`): where a piece can snap, why it cannot, how firmly it stands and what falls.
2. **Joining** (`units`, `assemble`): splits the building into walls, posts, cells and whole roofs, and draws again only those whose surroundings changed. Walls are cut along the curve of an opening (`block`, `skin`, `carve`) and each frame is one unbroken moulding (`sweep`).
3. **Styles** (`STYLES`, and `EXTRA` for porches, balconies, bays and roof windows): how a wall, post, railing, floor and roof look. A new style is one more entry.
4. **Doors and shutters** (`drawLeaves`, `leaf` in each style): drawn shut, with the hinge and the opening angle stored for each corner, so that opening one draws nothing again.
5. **Drawing and controls**: only for the browser.

Parts 1 to 4 use no browser features, so they can move to Roblox as they are.

## For the Roblox version

Decided, not built yet:

- The interface must match the game's own interface, not this page's blue one.
- Building costs resources, and which ones depends on the style. Still open: which resources and how many for each piece, what restyling costs, and what you get back when you remove a piece.
- The server checks the cost, the place and who may open a door. The player's device only shows the blueprint.

## Limits

- Building is free: no wood or stone to collect, no locks, no damage.
- Open door leaves do not stand in your way, you walk through them. You cannot walk on roofs.
- The walls of a round tower stick out under a roof that is not part of the ring.
- The glass of a roof window glows, but you cannot see through it.
- Aiming treats a roof as flat, so the hammer can miss near a high ridge.

## Test

`node test.mjs` runs everything. `rules`, `mesh`, `app`, `walk` and `start` run one part each and can run side by side. The last three need Playwright with Chromium.
