-- The game's own rules and data, read fresh, so a price or a creature changed a minute ago counts.
local Data = require(script.Parent.Core.Data)
local PARTS = {
	Config = "GameCore.Config", Items = "GameCore.Data.Items", Crops = "GameCore.Data.Crops", Zones = "GameCore.Data.WildZones", Crafting = "GameCore.Data.Crafting", Vendors = "GameCore.Data.Vendors",
	Mines = "GameCore.Data.MineZones", Nodes = "GameCore.Data.MineNodes", Pickaxes = "GameCore.Data.Pickaxes", Axes = "GameCore.Data.Axes", Trees = "GameCore.Data.Trees",
	Profile = "GameCore.Engine.Profile", Creatures = "GameCore.Engine.Creatures", Wild = "GameCore.Engine.Wild", ArenaLadder = "GameCore.Engine.ArenaLadder", Farm = "GameCore.Engine.Farm",
	Skills = "GameCore.Engine.Skills", Mine = "GameCore.Engine.Mine", Woodcut = "GameCore.Engine.Woodcut",
	Species = "CreatureKit.Data.Species", Genome = "CreatureKit.Engine.Genome", Stats = "CreatureKit.Engine.Stats",
	Arena = "TurnKit.Engine.Arena", Formulas = "TurnKit.Engine.Formulas", Rng = "TurnKit.Engine.Rng", Moves = "TurnKit.Data.Skills",
}
return function(): { [string]: any }
	local names, paths, kit = {}, {}, {}
	for name, path in PARTS do
		table.insert(names, name)
		table.insert(paths, path)
	end
	for i, part in { Data(table.unpack(paths)) } do
		kit[names[i]] = part
	end
	return kit
end
