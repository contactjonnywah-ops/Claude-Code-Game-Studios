# Roblox Terrain Studio

A browser tool for generating and sculpting terrain for Roblox. Open `index.html`; it needs no install and works offline.

The terrain is a real 3D volume, not a heightmap, so cliffs can have ledges, overhangs, caves and arches. One cell is 4 studs, the size of a Roblox terrain voxel.

## Use it

1. Pick a landscape under **Start from**, then press **New variation** until you like the layout.
2. Add landforms and drag their pins: hills, mountains, peak, volcano, caldera, plateau, cliff line, spires, canyon, valley or lake basin.
3. Shape the rock with **Cliffs** (how much slope breaks into sheer faces), **Ledge height**, **Rock relief**, **Rain erosion** and **Fallen rock**.
4. Sculpt by hand with Raise, Lower, Smooth, Flatten, Cliff, Dig and Paint.

Drag to turn the view, scroll or pinch to zoom, hold Shift and drag to pan. While a brush is active, use the right mouse button or two fingers for the view. Sculpting is kept when you change landforms, but it stays at the same place in the map. Work is saved in the browser; **Save** writes a project file.

## Files it makes

| Button | File | Notes |
|---|---|---|
| Download mesh | `terrain.glb` | Exact shape with vertex colours, in studs, split into parts under 20,000 triangles |
| Heightmap PNG | `heightmap.png` | 8-bit, white is 512 studs high. Loses overhangs, caves and arches |

To get terrain with Roblox's own materials and water, use the Studio plugin.

## Studio plugin

`plugin/TerrainStudio.rbxmx` generates the same landscapes straight into Studio's terrain, overhangs and caves included.

1. In Studio, open the **Plugins** tab and choose **Plugins Folder**.
2. Copy `TerrainStudio.rbxmx` into that folder, then restart Studio.
3. Click **Terrain Studio** in the **Plugins** tab, pick a landscape and press **Build terrain**.

- **It replaces terrain:** building clears everything inside the outlined square first. Undo brings it back.
- **Bring in a browser project:** press **Save** in the browser app, then **Open project** in the plugin. Landforms, settings and hand sculpting come across.
- **Move landforms:** select one, press **Move**, then click in the 3D view.
- **Sculpt:** the brushes work on any terrain in the place. Building again replaces brush work on that map, and the plugin asks first.
- **Larger worlds:** **Centre on view** moves the outline, so you can build several maps in one place. Neighbouring maps do not join up by themselves.
- **Material colours** are a setting of the whole place. Turn **Set material colours** off to keep yours.

The sun controls exist only in the browser app.

## Change it

`Generator.luau` is a port of the generator in `index.html`: change both together, then run `node plugin/build.mjs`.

- `node test.mjs` checks the browser app and that the plugin file is up to date (needs Playwright).
- `node plugin/test.mjs` checks that both generators make the same land (needs `npm install --no-save luau-web`).
