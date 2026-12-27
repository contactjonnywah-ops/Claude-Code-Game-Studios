# Roblox Townsfolk Studio

Makes townspeople in the same painted style as Town Studio: 19 jobs, 8 builds, 10 outfits, 13 hats, bags, capes, things to hold, idle movements and lines to say. Everything is drawn by code; there are no picture or model files.

## Browser version

Open `index.html`. Pick a job, change what you like, or press **New person**. **Whole town** shows one of every job. **Copy code** gives a short line of text that makes the same person again, here or in the plugin.

## Roblox Studio plugin

`plugin/TownsfolkStudio.rbxmx`: put it in your Plugins folder (Studio: Plugins > Plugins Folder) and restart Studio. It is on the Wildbound toolbar and works in any place.

1. **Add someone where I'm looking**, or **Someone for every empty place**: the open buildings of Town Studio, and in Wildbound also the town's desks and the outposts' stalls. It shows the list first.
2. Click a person to change their looks, name, lines or shop. Move, turn and scale them with Studio's own tools.
3. **Upload and keep**. Until then they are previews, and Studio does not save those with the place. Each person is four files, plus two for everybody together.
4. In Wildbound, **Link shops** adds 12 lines to `VendorServer`, so that a person with a shop opens it. Paste **Copy summary for Claude** into the main account's chat afterwards.

People stand in `Workspace.Townsfolk`. The script `Moves` in that folder runs on each player's machine: it moves the 24 nearest people within 120 studs, turns their heads to a player who comes near, and shows their lines in a speech bubble.

Known limits: people do not walk; movement shows only while playing; people do not follow when Town Studio moves their building.

## For developers

- The generator in `index.html` is the only one. `plugin/build.mjs` translates it with Town Studio's `luau.mjs`. After a change: `cd plugin && npm install --no-save luau-web acorn && node build.mjs && node test.mjs`.
- `Moves.luau` is written by hand; the test compares its poses with the browser's. Raise `MOVER` in `plugin.luau` when it changes, and `VERSION` in `Folk.luau` when the same code draws somebody differently.
- `KIT=<plugin kit>/reference/src node test.mjs game` runs the shop link on the game's own `VendorServer`.
