# Roblox World Studio

Terrain Studio and Flora Studio in one page: shape a landscape, plant it, walk through it, and download it for Roblox. Open `index.html` in a browser. It works offline and needs nothing installed.

## The three views

- **Sculpt**: the whole map. Drag landform pins, or pick a brush (Raise, Lower, Smooth, Flatten, Cliff, Dig, Paint). Right-drag or use two fingers to turn. Plants under the brush clear away and grow back when you let go.
- **Walk**: explore at character height. Click the ground or use W A S D. Cliffs can be climbed, and grass bends underfoot.
- **Single plant**: one plant close up while you adjust it.

## Grass

- Blades differ in length, width, curl, folding and tint. **Blade width** and **Variety** (Plants tab) control how fine and how mixed they are.
- On rocks and cliffs, grass grows where the surface is level enough and open to the sky. It ends in a turf lip with blades hanging over it, so grass and stone never blend into each other.
- **Climbs slopes** sets how steep grass may go, and **Hanging edge** how long the overhang is.
- To grow grass on a sheer face, use the Paint brush with Grass.

## Your own textures

Textures tab, PNG, JPEG or WebP. Pictures are scaled to 512 × 512 and saved inside the project file.

| Slot | What to use |
|---|---|
| Grass, Rock, Ground, Sand, Snow, Basalt, Lava | A seamless picture. **Repeat** sets its size in studs. |
| Grass blade | One blade filling the picture, root at the bottom |
| Leaf | A leaf or cluster, stem at the bottom, clear background |
| Bark, rock | A seamless picture |

## Files

- **Download world**: one `.glb` in studs with the ground, turf edges, rocks and trees in place. Each mesh is under 20,000 triangles. A 512 stud map is about 30 MB and a 1,024 stud map about 80 MB.
- **Download plant / all plants** (Plants tab): textured meshes. In Roblox, set each `SurfaceAppearance.AlphaMode` to `Transparency` for leaves.
- **Heightmap PNG** (Light tab), for Roblox's terrain importer. Overhangs are not kept.
- **Save / Open**: the project as `.json`. Files from Terrain Studio and Flora Studio open too.

## Studio plugin

`plugin/WorldStudio.rbxmx` builds the same land in Studio's own terrain and plants it, grass on the cliffs included. It replaces the Terrain Studio plugin: delete `TerrainStudio.rbxmx` if you have it.

1. In Studio, open the **Plugins** tab, choose **Plugins Folder**, copy `WorldStudio.rbxmx` into it and restart Studio.
2. Click **World Studio**. Fly to where the map should go and press **Put the map where I'm looking**. In the **Land** tab, pick a landscape and press **Build terrain**. It shows what will be cleared and asks before it replaces the terrain in the outlined square.
3. In the **Plants** tab, press **Plant (preview)**. Change plants, colours or amounts and plant again as often as you like.
4. When you like it, press **Upload and keep**.

- **Preview or keep:** a preview uploads nothing, but is not saved and does not show in a play test. **Upload and keep** sends each mesh and picture (about 26 files) to your Roblox account, or to the group that owns the place, and says how many before it starts. Files are only uploaded once: changing a plant's shape or colours needs new ones, changing amounts or the arrangement does not.
- **Browser projects:** press **Save** in the browser, then **Open project** in the plugin.
- **After sculpting or moving land,** plant again. Building terrain removes the old plants of that map.
- **Your own textures:** upload the picture to Roblox and enter its image id. Ground pictures are in the **Textures** tab, leaf, bark, blade and rock pictures in the **Plants** tab. Pictures inside a browser project cannot come across.
- **Sculpting land that is there already** keeps its ground pictures and tints: brushes work with ground slots, not plain materials.
- **In Wildbound** the plugin knows the game. Building, brushes and planting leave the town, bridges, creature grounds, trees, bushes, posts, signs, caves, outposts and battle spots alone. **Paint** offers the game's own grounds. The shared ground colours and pictures are never changed, and it plants no lawn or trees, because the game has its own.
- **In the game:** trees, bushes and rocks are in `Workspace.WorldStudio`. Grass and flowers are stored as text in `ReplicatedStorage.WorldStudio`, and a small script shows them around each player. **Shown within** sets how far; phones use 60% of it.
- Turn off **Decoration** on Terrain if Roblox's own grass shows too.

## Limits

- The plugin has been tested against a stand-in for Studio, not in Studio itself. Frame rate on real devices has not been measured.

- Loose grass and flowers are left out of the world download, because there are far too many to import as meshes. The Studio plugin does place them.
- Ground in the world download uses vertex colours. Your ground pictures show there as their average colour, so apply the picture itself in Roblox as a `MaterialVariant`.

## Checks

- `node test.mjs`, or one part at a time: `plants`, `land`, `app`, `start`, `culling`, `pop`. Needs Playwright with Chromium.
- `node plugin/test.mjs` checks that the plugin makes the same land and plants, and that its buttons and brushes are safe (needs `npm install --no-save luau-web`).

`plugin/*.luau` repeats the browser's code: change both together, then run `node plugin/build.mjs`.
