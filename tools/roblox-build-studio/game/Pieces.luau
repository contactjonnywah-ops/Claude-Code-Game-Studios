-- What players can build, what it costs, and which look each of the game's building styles has. Change numbers here.
return {
	--[[
		units: how much material, in units of the style (GameCore/Data/BuildStyles says what a unit costs; a wall has always been 3).
		item: a crafted item it takes as well, and `or` another that does instead.
	]]
	list = {
		{ id = "foundation", name = "Foundation", units = 4 },
		{ id = "foundation3", name = "Triangle foundation", units = 2 },
		{ id = "steps", name = "Steps", units = 2 },
		{ id = "wall", name = "Wall", units = 3 },
		{ id = "door", name = "Doorway", units = 3, item = "door_kit", other = "double_door_kit" },
		{ id = "arch", name = "Archway", units = 3 },
		{ id = "window", name = "Window", units = 3, item = "window_kit", other = "shutters_kit" },
		{ id = "bay", name = "Bay window", units = 4, item = "window_kit", other = "shutters_kit" },
		{ id = "half", name = "Half wall", units = 2 },
		{ id = "low", name = "Railing", units = 1 },
		{ id = "floor", name = "Floor", units = 3 },
		{ id = "floor3", name = "Triangle floor", units = 2 },
		{ id = "stairs", name = "Turning stairs", units = 4 },
		{ id = "straight", name = "Straight stairs", units = 4 },
		{ id = "spiral", name = "Spiral stairs", units = 4 },
		{ id = "roof", name = "Roof", units = 3 },
		{ id = "roof3", name = "Triangle roof", units = 2 },
		{ id = "dormer", name = "Roof window", units = 3, item = "window_kit", other = "shutters_kit" },
		{ id = "porch", name = "Porch", units = 3 },
		{ id = "balcony", name = "Balcony", units = 3 },
		{ id = "bridge", name = "Bridge", units = 3 },
	},
	same = { tower = "stairs" }, -- a tower's stairs are what the other stairs become on triangles
	--[[
		look: how it is drawn. paint: the choice for each part, in the order of the look's parts (PAINT in the building code);
		0 is the look's own colour, 1 to 6 are the choices players have too, and 7 on are the ones in `extra`.
	]]
	styles = {
		timber = { look = "wood", paint = "0000" },
		mossy = { look = "grove", paint = "0000" },
		stone = { look = "stone", paint = "0000" },
		brick = { look = "stone", paint = "5703" }, -- roof, stone, shutters, metal
		sandstone = { look = "stone", paint = "7802" },
		metal = { look = "stone", paint = "5913" },
		marble = { look = "stone", paint = "0500" },
		crystal = { look = "crystal", paint = "0000" }, -- roof, crystals, trim, metal
		obsidian = { look = "crystal", paint = "7773" },
		royal = { look = "shrine", paint = "3670" }, -- roof, walls, posts, doors
		explorer = { look = "wood", paint = "2511" }, -- roof, walls, timber, doors
	},
	extra = {
		{ look = "stone", part = 1, choices = { [7] = "#c9774f" } },
		{ look = "stone", part = 2, choices = { [7] = "#b5614a", [8] = "#e0b884", [9] = "#7f868e" } },
		{ look = "crystal", part = 1, choices = { [7] = { "#4a3a6b", "#2f2447", "#5f3a86", "#7a3a8f", "#c848dc" } } },
		{ look = "crystal", part = 2, choices = { [7] = { "#3f3060", "#2a2040", "#c848dc" } } },
		{ look = "crystal", part = 3, choices = { [7] = "#3a3546" } },
		{ look = "shrine", part = 3, choices = { [7] = "#e0b24e" } },
	},
}
