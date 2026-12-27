# Roblox Room Furnisher

Fills a room with furniture that suits it, in the painted style of Town Studio: shelves and a counter for the feed store, a fire, anvil and racks for the forge. It keeps the doors and the shopkeeper's spot free. 32 kinds of room, 62 pieces, 24 kinds of goods to put on them. The furniture it draws is a placeholder: give any piece your own model and it is used everywhere instead. It has no browser version.

## Use

`plugin/RoomFurnisher.rbxmx`: put it in your Plugins folder (Studio: Plugins > Plugins Folder) and restart Studio. It is on the Wildbound toolbar and works in any place.

1. **Furnish the room I'm looking at**: look at an open building of Town Studio from anywhere, or at the floor of any other room. **Every open building that is empty** shows the list first. **How full** sets how much comes.
2. Click a piece to change its room: **Another layout**, another kind of room, take one piece away, or empty the room. Move, turn and scale pieces with Studio's own tools.
3. **Add one piece** puts the piece you choose where you look, against the nearest wall if it belongs there. Pieces you add stay when you ask for another layout; pieces you only moved are replaced.
4. **Your own models**: see below.
5. **Upload and keep**. Until then the placeholders are previews, and Studio does not save those with the place. Each kind of piece is one or two files however often it stands somewhere, plus one picture for all. Your own models need no upload here.

## Your own models

Plugins cannot open model files themselves, so bring a model in with Studio's **Import 3D** or the Toolbox first. Then, under **Pieces and your own models**:

- Choose the piece, select your model and press **Use the selected model**. For shelves, counters and the like, choose whether it is for all of them or only for those with one kind of goods. Or type the id of a Roblox model.
- **Match models by name** does many at once: name them after the pieces (`Anvil`, `Tall shelf`, `Tall shelf books`), select them or a folder with them, and look at the list before you say yes.
- Pieces already in your rooms are swapped in one undo step, and new rooms use your model from then on.
- **Turn it a quarter** if it looks the wrong way. **As big as the placeholder** fits it into the placeholder's space without changing its shape; **Its own size** leaves it as it is, and the next layout keeps that much room for it.
- **Back to the placeholder** takes it out again.

The models are copies in `ServerStorage.FurnitureModels`, saved with the place; what you selected stays where it is. Scripts inside are left out. Goods that belong on a shelf or counter must be part of your model.

The furniture is in `Workspace.Furnishings`, a model for each room. Tall pieces stay away from windows. To see the windows in Town Studio's buildings the plugin needs Allow Mesh / Image APIs, like the previews themselves.

Known limits: a room needs walls round it and openings of at most 7 studs (11 in halls); the Battlemaster's pavilion has none and is left out. Furniture does not follow when Town Studio moves or rebuilds a building. Solid pieces are boxes to bump into. Things like doors and drawers do not open.

## For developers

- `Pieces.luau` draws the furniture with Town Studio's `Kit`; `Models.luau` keeps your own models; `Room.luau` measures a room with rays; `Layout.luau` says what belongs in which room and where it goes. Only `plugin.luau` changes the place.
- After a change: `cd plugin && npm install --no-save luau-web acorn && node build.mjs && node test.mjs`. The test furnishes every open building of three towns and walks through them.
- `build.mjs` takes the painted surfaces out of `TownStudio.rbxmx`, so build Town Studio first when those change.
