--[[
	Puts the building system into Wildbound for its players: a folder of modules, ReplicatedStorage.HomeKit, and a few small edits in the game's own scripts.
	Each edit changes only the text named here, is written in the change log, and is put back by Game.remove.
]]
local Core = script.Parent:WaitForChild("Core")
local Record, Source = require(Core.Record), require(Core.Source)
local Editor = game:GetService("ScriptEditorService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Game = {}
local NAME, FOLDER, PLUGIN = "Build Studio", "HomeKit", script.Parent
local SHARED = { "Lists", "Shape", "Surface", "Upload", "Build", "Pictures", "Solid", "House", "Site", "lib", "land", "plan", "decor", "copies", "shapes", "styles", "colours", "extras", "looks", "join", "places", "walk", "aim" } -- without the ready-made houses
local OWN = { "Pieces", "Rules", "Earth", "Server", "Draw", "Client" }

-- where, what for, the text there now, the text that takes its place
local EDITS = {
	{ "ReplicatedStorage.GameCore.Config", "Building pieces per island: the new ones are far more detailed",
		"MAX_PIECES = 1500,", "MAX_PIECES = 300," },
	{ "ReplicatedStorage.GameCore.Config", "The same, for each land deed", "PIECE_BUDGET_PER_DEED = 250,", "PIECE_BUDGET_PER_DEED = 50," },
	{ "ReplicatedStorage.GameCore.Engine.Construct", "Saves with the new homes pass through; old houses are taken down and refunded in full",
		[[function Construct.clean(data, base)
]], [[function Construct.clean(data, base)
	if type(data) == "table" and data.v == 2 then -- homes made with HomeKit, which checks them when the island opens
		return { v = 2, pieces = type(data.pieces) == "table" and data.pieces or {} }
	end
]] },
	{ "ReplicatedStorage.GameCore.Engine.Construct", "The refund for old houses",
		[[function Construct.cleanBlueprints(data)
]], [[-- Takes down a house from before HomeKit: everything it cost comes back (what doesn't fit the bags goes to island storage),
-- and a copy of it stays in the save as base.oldStructure. saved: the base as it was saved. Returns the structure to start with.
function Construct.retire(profile, saved)
	local base = profile.base
	base.oldStructure = type(saved.oldStructure) == "table" and saved.oldStructure or nil
	local old = saved.structure
	if type(old) == "table" and old.v == 2 then
		return Construct.clean(old, base)
	end
	local back = {}
	local function add(pieceId, styleId)
		for item, n in pairs(Construct.cost(pieceId, styleId)) do
			back[item] = (back[item] or 0) + n
		end
	end
	for key, p in pairs(type(old) == "table" and type(old.pieces) == "table" and old.pieces or {}) do
		if type(p) == "table" and Pieces.byId[p.t] and Styles.byId[p.s] then
			add(p.t, p.s)
			local k = p.t == "window" and Construct.parse(key)
			if k and k.slot == "edge" then
				add("window_frame", p.s) -- v0.11 windows were a wall with glass
			end
		end
	end
	if next(back) then
		base.oldStructure = { pieces = old.pieces }
		local Bags = require(script.Parent.Bags)
		profile.storage = profile.storage or {}
		for item, n in pairs(back) do
			local fits = item == "coins" and n or math.max(0, math.min(n, Bags.room(profile, item)))
			profile.inventory[item] = (profile.inventory[item] or 0) + fits
			if fits < n then
				profile.storage[item] = (profile.storage[item] or 0) + n - fits
			end
		end
	end
	return { pieces = {} }
end

function Construct.cleanBlueprints(data)
]] },
	{ "ReplicatedStorage.GameCore.Engine.Profile", "Old houses are taken down when a save is loaded",
		[[	p.base.structure = Construct.clean(type(data.base) == "table" and data.base.structure, p.base)
	Base.settle(p)
]], [[	p.base.structure = Construct.retire(p, type(data.base) == "table" and data.base or {})
	Base.settle(p)
	p.base.structure.v = 2 -- (after settle, so that furniture from an old house comes down to the ground)
]] },
	{ "ReplicatedStorage.GameCore.Engine.Base", "HomeKit says what is in the way of objects at home",
		[[function Base.structureClash(structure, x0, z0, x1, z1, l)
]], [[function Base.structureClash(structure, x0, z0, x1, z1, l)
	local homes = Base.homes -- set by HomeKit for the island that is open: { pieces, clash }
	if homes and structure and homes.pieces == structure.pieces then
		return homes.clash(x0, z0, x1, z1, l)
	elseif structure and structure.v == 2 then
		return nil -- another island's home: it was checked when it was built
	end
]] },
	{ "ReplicatedStorage.GameCore.Engine.Base", "Floors of the new homes can be at any height: an object's l is the height in studs",
		"if l ~= nil and not (isInt(l) and l >= 0 and l < Config.BUILD_LEVELS) then",
		"if l ~= nil and not (isInt(l) and math.abs(l) < 1000) then" },
	{ "ReplicatedStorage.GameCore.Engine.Base", "The same, for how high an object stands",
		[[	if l ~= nil then
		local t = TILE_CELLS
]], [[	if l ~= nil then
		local homes = Base.homes
		if base.structure and (base.structure.v == 2 or homes and homes.pieces == base.structure.pieces) then
			return l - Config.FOUNDATION_HEIGHT - l * Config.WALL_HEIGHT, 0 -- (Visuals.levelY(l) is added to this)
		end
		local t = TILE_CELLS
]] },
	{ "ServerScriptService.ProfileManager", "HomeKit sends the homes itself, only what changed",
		"structure = host.base.structure.pieces,", "structure = host.base.structure.v ~= 2 and host.base.structure.pieces or nil," },
	{ "ServerScriptService.BaseServer", "The new homes are shown instead of the old tiles",
		[[local function renderStructure()
]], [[local function renderStructure()
	if Base.homes then
		return Base.homes.open(hostProfile)
	end
]] },
	{ "ServerScriptService.BaseServer", "HomeKit answers constructPlace, constructRemove and constructRestyle",
		[[----------------------------------------------------------------------------
-- Island management (the owner), and leaving a shared island (anyone)
]], [[require(ReplicatedStorage.HomeKit.Server).start({
	remotes = remotes, world = world, origin = origin, nature = World, actions = actions, profiles = ProfileManager,
	pass = hasBuilderPass, describe = describe,
	profile = function() return profile end,
	actor = function() return actor end,
	owner = function() return ownerId end,
})

----------------------------------------------------------------------------
-- Island management (the owner), and leaving a shared island (anyone)
]] },
	{ "StarterPlayer.StarterPlayerScripts.GameCoreClient", "HomeKit does the building; the old construct mode stays asleep",
		[[end)
end

----------------------------------------------------------------------------
-- Forge menu
]], [[end)

buildData.construct = require(ReplicatedStorage:WaitForChild("HomeKit"):WaitForChild("Client")).start({
	player = player, gui = gui, origin = origin, world = baseFolder, localFolder = localFolder, event = buildData.islandEvent("Homes"),
	buildData = buildData, send = send, toast = toast, button = button, frame = frame, row = row, costText = costText,
	unlocked = styleUnlocked, view = baseView, skills = skillView, onSync = onSync,
	inventory = function() return inventory end,
	open = buildData.construct.open, close = buildData.construct.close,
})
closeConstruct = buildData.construct.close
end

----------------------------------------------------------------------------
-- Forge menu
]] },
	{ "StarterPlayer.StarterPlayerScripts.GameCoreClient", "Doors and windows from the toolbar place the new pieces",
		[[for _, def in ipairs(BuildPieces.list) do
	if def.item then
		kitPiece[def.item] = def
	end
end
]], [[for item, def in pairs(buildData.construct.kits) do
	kitPiece[item] = def
end
]] },
	{ "StarterPlayer.StarterPlayerScripts.GameCoreClient", "The description of a door or window in the bags",
		[["Fits into a %s. Put it on your toolbar, press its number, then click the frame."]], [["Goes on a %s. Put it on your toolbar, press its number, then click where it should go."]] },
	{ "StarterPlayer.StarterPlayerScripts.GameCoreClient", "The hammer's hint names the new pieces",
		"hammerHint.Text = BuildPieces.byId[c.id].name ..", "hammerHint.Text = c.name .." },
	{ "StarterPlayer.StarterPlayerScripts.GameCoreClient", "The hammer bar has two rows",
		[[	bar.Size = UDim2.fromOffset(0, SIZE + 16)
	bar.AutomaticSize = Enum.AutomaticSize.X
]], [[	bar.Size = UDim2.fromOffset(14 * (SIZE + GAP), SIZE + 16)
	bar.AutomaticSize = Enum.AutomaticSize.Y
]] },
	{ "StarterPlayer.StarterPlayerScripts.GameCoreClient", "The hammer bar has two rows",
		[[	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.Padding = UDim.new(0, GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = bar
]], [[	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Wraps = true
	layout.Padding = UDim.new(0, GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = bar
]] },
	{ "StarterPlayer.StarterPlayerScripts.GameCoreClient", "The styles stay in one row",
		[[	local rowLayout = layout:Clone()
]], [[	local rowLayout = layout:Clone()
	rowLayout.Wraps = false
]] },
	{ "StarterPlayer.StarterPlayerScripts.GameCoreClient", "Pictures of the new pieces",
		[[		local def = BuildPieces.byId[pieceId]
		local key = (def.slot == "cell" and "c|0|0|0") or (def.slot == "fill" and "f|0|0|0") or "e|z|0|0|0"
		local ok, model = pcall(Visuals.buildPiece, pieceId, styleId, key)
]], [[		local ok, model = pcall(buildData.construct.picture, pieceId, styleId)
]] },
	{ "StarterPlayer.StarterPlayerScripts.GameCoreClient", "The pictures come one after another, so that the game doesn't wait for them",
		[[			for id, b in pairs(pieceSlots) do
				picture(b, id, style)
			end
]], [[			task.spawn(function()
				for id, b in pairs(pieceSlots) do
					if styleId == style then
						picture(b, id, style)
					end
				end
			end)
]] },
	{ "StarterPlayer.StarterPlayerScripts.GameCoreClient", "The hammer bar lists the new pieces",
		[[	for _, def in ipairs(BuildPieces.list) do
		if not def.item then -- doors and windows are crafted and placed from the toolbar
]], [[	for _, def in ipairs(buildData.construct.pieces) do
		do
]] },
	{ "StarterPlayer.StarterPlayerScripts.GameCoreClient", "A slot for colours",
		[[{ id = "pickup", name = "Pick up" }, { id = "style", name = "Style" },
	}) do]], [[{ id = "pickup", name = "Pick up" }, { id = "colours", name = "Colours" }, { id = "style", name = "Style" },
	}) do]] },
	{ "StarterPlayer.StarterPlayerScripts.GameCoreClient", "A slot for colours",
		[[			if t.id == "style" then
				if styleRow.Visible then
]], [[			if t.id == "colours" then
				return buildData.construct.colours()
			elseif t.id == "style" then
				if styleRow.Visible then
]] },
}

local function scriptAt(path: string): Instance?
	local at: any = game
	for name in string.gmatch(path, "[^%.]+") do
		at = at and at:FindFirstChild(name)
	end
	return at
end
local function times(text, piece)
	local n, from = 0, 1
	while true do
		local a, b = string.find(text, piece, from, true)
		if not a then
			return n
		end
		n, from = n + 1, (b :: number) + 1
	end
end

function Game.installed(): boolean
	return ReplicatedStorage:FindFirstChild(FOLDER) ~= nil
end
-- The scripts this changes, with how many places in each
function Game.scripts(): { string }
	local list, seen = {}, {}
	for _, e in EDITS do
		if not seen[e[1]] then
			table.insert(list, e[1])
		end
		seen[e[1]] = (seen[e[1]] or 0) + 1
	end
	for i, path in list do
		list[i] = `{string.match(path, "[^%.]+$")} ({seen[path]})`
	end
	return list
end

-- What is wrong, or nil. back: before taking the edits out again.
local function check(back: boolean): string?
	for _, e in EDITS do
		local target = scriptAt(e[1])
		if not target then
			return `{e[1]} is missing.`
		end
		local text = Editor:GetEditorSource(target)
		if times(text, if back then e[4] else e[3]) ~= 1 then
			return `{e[1]} has changed since this was written: the place for "{e[2]}" was not found. Ask the main Claude chat to compare it.`
		end
	end
	return nil
end
local function edit(back: boolean): string?
	local from, to, step = if back then #EDITS else 1, if back then 1 else #EDITS, if back then -1 else 1
	for i = from, to, step do
		local e = EDITS[i]
		local ok, why = Source.replace(scriptAt(e[1]) :: any, e[if back then 4 else 3], e[if back then 3 else 4], { plugin = NAME, what = if back then `Taken back: {e[2]}` else e[2] })
		if not ok then
			for j = i - step, from, -step do
				local d = EDITS[j]
				Source.replace(scriptAt(d[1]) :: any, d[if back then 3 else 4], d[if back then 4 else 3], { plugin = NAME, what = `Taken back: {d[2]}` })
			end
			return `{e[1]}: {why}`
		end
	end
	return nil
end
local function folder(): Folder
	local kit = Instance.new("Folder")
	kit.Name = FOLDER
	for _, name in SHARED do
		PLUGIN[name]:Clone().Parent = kit
	end
	for _, name in OWN do
		PLUGIN.Players[name]:Clone().Parent = kit
	end
	return kit
end

-- Both return nil, or why nothing was changed
function Game.install(): string?
	if Game.installed() then
		return "It is in the game already."
	end
	local why = check(false) or edit(false)
	if why then
		return why
	end
	local ok, problem = Record("Build Studio: building for players", function()
		folder().Parent = ReplicatedStorage
	end)
	if not ok then
		edit(true)
		return problem
	end
	return nil
end
function Game.remove(): string?
	local why = check(true) or edit(true)
	if why then
		return why
	end
	local ok, problem = Record("Build Studio: take building for players out", function()
		(ReplicatedStorage:FindFirstChild(FOLDER) :: any).Parent = nil
	end)
	if not ok then
		edit(false)
		return problem
	end
	return nil
end
-- After an update of this plugin: only the modules are new
function Game.update(): string?
	local ok, problem = Record("Build Studio: update building for players", function()
		(ReplicatedStorage:FindFirstChild(FOLDER) :: any).Parent = nil
		folder().Parent = ReplicatedStorage
	end)
	return if ok then nil else problem
end

return Game
