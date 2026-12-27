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
| Decorate | G, then right mouse or Q for the wheel | The lantern button, tap it again for the wheel |
| Colours | C | The brush button |
| Use a door, shutters, a gate, a lamp, a fireplace or curtains, sit or lie down (in Walk) | Look or point at it, E | Aim at it, then the button that appears |
| Hammer: restyle, turn, move, remove, copy | H, then click, R, M, X or K | Hammer |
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
- Stairs turn themselves towards the floor they should reach, and their landing runs up to it. They keep their foot and their top away from walls, and doors free. Turn leaves out the ways that end at a wall, unless fewer than two would remain. With a floor right above they cut an opening in it, with a railing round. Turn goes round the directions, then the mirror images.
- On triangles every kind of stairs becomes tower stairs: they wind up along the edge over three triangles in a row round one point. The next flight goes on where the last one ends. Turn winds them the other way.
- A new piece flies from your hand in chunks of its material and builds up from the bottom, in about two and a half seconds. You can walk on it at once.
- Windows, doors and archways have three shapes in every style: arches, circles, ovals, moon gates and points.
- Doors have two leaves that swing inwards, windows have a pair of shutters that swing outwards, each style with its own. A shut door blocks the way, and so does each leaf of an open one. New ones are shut. Files and the browser keep what is open.
- You can walk on every roof, on roof windows and on porch roofs. Gable walls stop you, and you cannot get through a roof from above or below.
- Sound: every style has its own knocks and hinges. You hear pieces fly in and land, the hammer, doors and shutters, and what falls, from the side it comes from. The volume is in the menu and is kept. Browsers stay silent until the first tap or key.
- Windows have clear, lightly tinted glass (Twig has none). So have the panes in Wood doors. Sunlight falls through them.
- Six triangles in a ring become a round tower, with bent walls and a cone or toadstool roof. It bulges a little at each storey, widens slightly towards the top, and its tip bends over. It stays straight up to the highest floor where something joins on, and that side goes flat.
- Styles: Twig, Wood, Stone, Crystal, Lantern, Grove. They can be mixed in one building.
- Timbers are thick and bent: posts swell at head and foot, beams bow, brackets carry the eaves, ridges sag and rise at the gables, gable boards end in a curl and pointed roofs in a bent tip.
- Banners, ivy, blossom and mushrooms appear as a building grows.
- Decorations, each with its own look in every style: lantern, sign, flower box and banner on walls, wall shelf and curtains too, table, chair, bed, bookcase, rug, plant, fireplace, kitchen counter, wardrobe and sofa on floors, and a lamp on ceilings.
  - On a wall they go where you aim, in half studs, on the side you look from, and slide to the nearest free place beside a window or door. A flower box goes under the window. Turn changes the picture on a sign or banner and the flowers in a box.
  - Furniture turns its back to a wall close by, or else faces you. Turn moves it an eighth of a circle. You walk round it and can stand on it. A rug can lie under other furniture.
  - A decoration falls with its wall or floor. When a wall changes shape, it moves to the nearest free place, or goes when there is none.
- Garden pieces stand on open ground: fence, gate, path, lamp post, flower bed, bench and well. A fence, gate or path goes on from the end of the last one, in steps of 15 degrees; the others face you and turn by 15 degrees. They follow the land. Grass keeps off paths and beds. A house built over one takes its place.
- Move: the hammer picks up a decoration and you put it down somewhere else. It keeps its look. Building pieces cannot be moved, but they can be copied.
- Things to use: lamps and fireplaces go on and off, curtains open and close, and in Walk you can sit on chairs, sofas and benches and lie in beds. Any step gets you up again, where you were. None of this counts as a building step for Undo.
- Finishes for the inside: plaster, stripes, panelling, blossom or night sky for walls, and boards, parquet, chequered tiles, flagstones or straw mats for floors. They are in the Colours panel and go on the same way. The outside does not change.
- Copies: point at a building with the hammer and press Copy, then take the room or the whole house with everything in it. A copy is one blueprint: it stands on open ground or snaps to a foundation, and goes up piece by piece. The last 24 are kept in the browser. Undo takes back a whole copy.
- Colours: three or four parts of each style, such as roof, walls, timber, doors and shutters, with seven choices each. They go on every new piece. The hammer puts them on one piece, a whole roof at a time, and "Use on all" on every piece of that style.
- Menu: six example buildings that build themselves, time of day, save and open. The building is also kept in the browser.

## How it is put together

One cell is 12 studs wide and one storey is 12 studs high. A piece is `{ id, kind, style, y, v, turn }`, where `v` holds its corners on the ground plan and `y` its height. A door or window that is open also has `open: true`. A decoration has the corners of its wall or floor and `spot`: `[along, height, side]` on a wall, `[x, z, angle]` on a floor. A lamp that is out or curtains that are shut have `off: true`, and `lining` is the number of the finish on a wall or floor. `paint` holds one digit for each part that can be coloured, 0 for the original.

1. **Rules** (`sockets`, `refusal`, `strength`, `without`): where a piece can snap, why it cannot, how firmly it stands and what falls.
2. **Joining** (`units`, `assemble`): splits the building into walls, posts, cells and whole roofs, and draws again only those whose surroundings changed. Walls are cut along the curve of an opening (`block`, `skin`, `carve`) and each frame is one unbroken moulding (`sweep`).
3. **Styles** (`STYLES`, and `EXTRA` for porches, balconies, bays and roof windows): how a wall, post, railing, floor and roof look. A new style is one more entry.
4. **Decorations, finishes and colours** (`DECOR`, `decorWhy`, `gardenWhy`, `fitDecor`, `drawDecor`, `homeParts`; `LININGS`, `drawLining`; `PAINT`, `painter`): sizes and rules, how they look, and which drawn colours belong to which part. The light and dark of a colour stay when it is repainted.
   **Copies** (`roomOf`, `houseOf`, `takeCopy`, `proposeCopy`): what belongs to a room or house and where a copy fits.
5. **Doors and shutters** (`drawLeaves`, `leaf` in each style): drawn shut, with the hinge and the opening angle stored for each corner, so that opening one draws nothing again.
6. **Walking** (`floorAt`, `pushOut`, `roofTops`, `roofStops`, `openLeaves`): what you stand on and bump into. Roblox parts do this by themselves.
7. **Sounds** (`STRIKE`, `CREAK`, `SOUNDS`): each gives plain samples. For Roblox they have to be saved as audio files and uploaded once.
8. **Drawing and controls**: only for the browser.

Parts 1 to 7 use no browser features. Parts 1 to 5 can move to Roblox as they are.

## The Roblox Studio plugin

Copy `plugin/BuildStudio.rbxmx` to Studio's plugins folder (Plugins tab, Plugins Folder) and restart Studio. The button is in the Wildbound toolbar. It works in Edit mode only, and it is for you, not for players.

1. **Start building**, choose a piece, a style and colours, and point at the ground. The blueprint is blue where the piece fits and red where it doesn't; the window says why.
2. The first click on open ground pins a foundation. Move the mouse up or down for its height in whole studs, then click again.
3. **R** turns a piece, **Esc** stops placing. **Change** is the hammer: click a piece, then turn, open, move, remove, restyle or copy it.
4. **Ready-made** places a whole example where the camera looks. A file saved from this page can be opened too.
5. Everything is a preview until **Upload and keep**. That asks first, then uploads the shapes and one picture to your account, or to the place's group. A later change uploads only the changed blocks.

Each change is one step for Studio's Undo. In the place, everything is in one folder: a model for each block of 24 studs, the plan (`Plan`) that the plugin reads back, and the script `Doors`, which opens a door when a player comes near. Players walk on hidden boxes (`Walls`).

Not in the plugin: sounds, the build animation, the garden's plants, and Undo for land that was dug out under a foundation you remove later. Most pieces in one place: 1000.

## The version for players

In Wildbound the plugin has the part **Building for players**. **Put it into the game** replaces the old Construct tile system with this one. It asks first, is one undo step, logs its edits in the ChangeLog, and **Take it out again** puts the game's scripts back to the letter. If one of the places it edits has changed, it does nothing and says which.

- It adds `ReplicatedStorage.HomeKit` and makes small edits in seven game scripts. The example buildings are not in it: players get no ready-made houses.
- Players use the game's own hammer bar, with a picture of each piece. All 11 building styles stay for sale and keep their costs per unit; each is a recoloured look of this tool. How many units a piece takes, which crafted kits it needs, and the colours of the styles are in `HomeKit.Pieces`.
- The server checks place, price, permission and furniture. A device only draws. Homes reach it as a list of pieces, and it makes the shapes itself, so nothing is uploaded.
- An old house is taken down when its owner next loads: coins, materials and kits come back in full. What does not fit in the bags goes to the island's storage, furniture to the ground or the bags, and a copy of the old house stays in the save.
- A home has at most 300 pieces, and 50 more for each deed (it was 1500 and 250), because one piece now has far more detail.
- Published games need **Allow Mesh / Image APIs** (Experience Settings, Security). Without it players see plain boxes, and the output says why.
- Not for players: this tool's decorations (the game has its own furniture), copies, garden pieces and the build animation.

## Limits

- In this page and the plugin building is free: no wood or stone to collect, no locks, no damage.
- Open shutters do not stand in your way, nor do chimneys and the tips of roofs.
- Walls that you add after the stairs do not turn the stairs round. Use the hammer's Turn.
- The walls of a round tower stick out under a roof that is not part of the ring.
- The glass of a roof window glows, but you cannot see through it.
- Decorations go on full walls and on floors, not on porches, balconies, bridges or railings.
- A copy always starts on the ground: a room from upstairs gets a foundation. It leaves out the garden, and what a room shares with its neighbour is copied with it.
- A fence or path has straight pieces of one length, so the last gap may not close.
- Aiming treats a roof as flat, so the hammer can miss near a high ridge.

## Test

`node test.mjs` runs everything. `rules`, `mesh`, `app`, `decorate`, `sound`, `home`, `walk` and `start` run one part each and can run side by side. All but the first two need Playwright with Chromium.

`plugin/` holds the plugin. `build.mjs` cuts the building code out of `index.html`, translates it to Luau with Town Studio's `luau.mjs` and writes `BuildStudio.rbxmx`: run `npm install --no-save acorn playwright` first. `node plugin/test.mjs` needs `luau-web` and `acorn`. Its parts can run side by side: `houses` (same drawings as the browser), `aim` (same place, or same reason, for the same mouse aim), `walk` (the hidden boxes), `plugin` and `game` (the buttons, in a stand-in for Studio), and `players` (the version for players with the game's own scripts; `KIT` is the path of the game's `reference/src`, and without it this part is left out). After a change to the building code in `index.html`, build again.
