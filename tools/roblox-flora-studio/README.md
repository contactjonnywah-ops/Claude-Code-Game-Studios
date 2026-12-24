# Roblox Flora Studio

A browser tool that makes grass, flowers, plants and trees from code, in a painterly open-world style. Every mesh and texture is generated; there are no image or model files. Open `index.html` in a browser. It works offline.

## Use

- **Start from** picks one of six scenes. **New layout** rearranges it.
- Pick a plant to change its amount, size, fullness, bend, variation and colours. **Add** has 18 types: 4 grasses, 4 flowers, 4 small plants and shrubs, 6 trees.
- **Meadow** shows the whole scene. Click the ground or use W A S D to walk; grass and flowers bend away and spring back. Drag to turn, scroll or pinch to zoom.
- **Single plant** shows the selected plant alone.
- **Shading: Plain** turns off the painterly lighting, for a view closer to what Roblox shows.

Work is saved in the browser. **Save** and **Open** use a `.json` project file.

## Export

**Download plant** and **Download all** write `.glb` files at 1 unit = 1 stud. Each plant is one mesh with one 512 px texture (leaves, bark and flower colours share it), base at y = 0, vertex colours for shading, and normals that point outward from the crown so it lights as a soft round mass.

In Studio, import with the 3D Importer. If leaves show as solid squares, set the SurfaceAppearance `AlphaMode` to `Transparency`, and turn on `DoubleSided` on the MeshPart.

The exported meshes do not move. Wind, grass bending, distance detail and the painterly light run in this preview only; in Roblox they need a script.

## How it stays fast

- Each plant type is drawn with instancing, in at most three draw calls: near, middle and far detail.
- Off-screen 24-stud tiles are skipped. Grass thins and shrinks into the ground with distance.
- Wind and bending run on the graphics card. Footprints are one 128 px texture.
- If the frame rate drops, detail distances shorten and resolution falls.

## Change or test it

`node test.mjs` runs the checks (needs Playwright with Chromium). To add a plant, add one line to `TYPES`; a new shape also needs a function that adds to a `Mesh`.
