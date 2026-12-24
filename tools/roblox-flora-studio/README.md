# Roblox Flora Studio

A browser tool that makes grass, flowers, plants, trees and grass-topped rocks from code, in a painterly open-world style. Every mesh and texture is generated; there are no image or model files. Open `index.html` in a browser. It works offline.

## Use

- **Start from** picks one of six scenes. **New layout** rearranges it.
- Pick a plant to change its amount, size, fullness, bend, variation and colours. **Add** has 21 types: 4 grasses, 4 flowers, 4 small plants and shrubs, 6 trees, 3 rocks.
- **Meadow** shows the whole scene. Click the ground or use W A S D to walk; grass and flowers bend away and spring back. Drag to turn, scroll or pinch to zoom.
- **Single plant** shows the selected plant alone.
- **Shading: Plain** turns off the painterly lighting, for a view closer to what Roblox shows.

Work is saved in the browser. **Save** and **Open** use a `.json` project file.

## Grass on rocks

The rocks grow their own turf. Grass takes hold where the surface is level enough, open to the sky and off the ground, a little more in hollows; specks and pinholes are removed. **Grass cover** sets how steep it may climb, **Overhang** how far it droops over the edge. Its colours follow the first grass in the scene.

Rock and turf are never blended in one texture. The turf is a separate mesh, cut exactly along the grass line, lifted slightly, with its edge tucked into the stone, a fringe of blades over the lip and a dark line under it. Rock faces hidden by turf are left out.

## Export

**Download plant** and **Download all** write `.glb` files at 1 unit = 1 stud. Each plant is one mesh with one 512 px texture (leaves, bark and flower colours share it). A rock is two meshes, `rock` and `grass`, each with its own texture; they share an origin, so move them together. The rock texture repeats. All have their base at y = 0, vertex colours for shading, and normals that point outward from the crown so it lights as a soft round mass.

In Studio, import with the 3D Importer. If leaves show as solid squares, set the SurfaceAppearance `AlphaMode` to `Transparency`, and turn on `DoubleSided` on the MeshPart.

The exported meshes do not move. Wind, grass bending, distance detail and the painterly light run in this preview only; in Roblox they need a script.

## How it stays fast

- Nothing swaps between detail levels. Each blade, leaf card and petal has a rank; with distance they shrink away one at a time while the rest widen. Whole plants thin out the same way until the ground takes over.
- Detail depends only on a plant's own distance, so turning the camera never changes it.
- Tiles outside the view or fully behind a hill are skipped. Plants outside the view still cast their shadow into it.
- Rocks are the one exception: they fade between a near and a far mesh over 30 studs.
- Plants are drawn with instancing. Wind and bending run on the graphics card. Footprints are one 128 px texture.
- If the frame rate drops, detail distances shorten slowly.

## Change or test it

`node test.mjs` runs the checks (needs Playwright with Chromium). `node test.mjs basics`, `culling` and `pop` each run one part. To add a plant, add one line to `TYPES`; a new shape also needs a function that adds to a `Mesh`.
