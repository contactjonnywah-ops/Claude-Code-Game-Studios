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

The plugin is now part of World Studio, which also plants the land: see `../roblox-world-studio/README.md`. It opens projects saved here.

## Change it

`node test.mjs` checks the browser app (needs Playwright).
