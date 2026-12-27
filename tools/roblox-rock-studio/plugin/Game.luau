--[[
	Puts rocks into Wildbound: a design in the place of one of the game's rocks (ReplicatedStorage.GameAssets.Nodes, by the ids of Data/MineNodes), and the pieces that players see it break into
	(ReplicatedStorage.RockKit, with a small edit in the game's own script).
]]
local PLUGIN = script.Parent
local ReplicatedStorage, ServerStorage = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local Record, Shapes = require(PLUGIN:WaitForChild("Core").Record), require(PLUGIN.Shapes)
local FOLDER, BEFORE = "RockKit", "BeforeRockStudio" -- BEFORE: a folder in ServerStorage with the game's own rocks
local MODULES = { "Lists", "core", "Shapes", "Upload", "Crumble" }
local CLIENT = "StarterPlayer.StarterPlayerScripts.GameCoreClient"

-- where, what for, the text there now, the text that takes its place. (No new local names: the script has nearly as many as it may.)
local EDITS = {
	{ CLIENT, "RockKit makes the pieces that rocks made with Rock Studio break into",
		[[local function crack(d, id)
	if rubble[id] then
		return rubble[id]
	end
	local def = Nodes[d.kind]
]], [[require(ReplicatedStorage:WaitForChild("RockKit"):WaitForChild("Crumble")).start()
local function crack(d, id)
	if rubble[id] then
		return rubble[id]
	end
	local def = Nodes[d.kind]
	local own = require(ReplicatedStorage.RockKit.Crumble).crack(d, def, folder) -- made with Rock Studio: its own pieces
	if own then
		rubble[id] = own
		return own
	end
]] },
}

local function folder(): Folder
	local kit = Instance.new("Folder")
	kit.Name = FOLDER
	for _, name in MODULES do
		PLUGIN[name]:Clone().Parent = kit
	end
	return kit
end
local Game = require(PLUGIN:WaitForChild("Patch"))({ plugin = "Rock Studio", folder = FOLDER, what = "breaking rocks", make = folder, edits = EDITS })

local function assets(): Instance?
	return ReplicatedStorage:FindFirstChild("GameAssets")
end
local function now(kind: string): Instance?
	local nodes = assets() and (assets() :: Instance):FindFirstChild("Nodes")
	return nodes and nodes:FindFirstChild(kind)
end
function Game.there(): boolean
	return assets() ~= nil
end
function Game.own(kind: string): boolean -- is it one of ours
	local model = now(kind)
	return model ~= nil and model:GetAttribute("Design") ~= nil
end
local function child(home: Instance, name: string): Instance
	local new = home:FindFirstChild(name)
	if not new then
		new = Instance.new("Folder")
		new.Name, new.Parent = name, home
	end
	return new :: Instance
end
local function width(model: any): number
	local size = model:GetExtentsSize()
	return math.max(size.X, size.Z)
end

-- model: a kept rock. design: its design as text. It gets the width of the rock that the game has there; without one it keeps its own. Returns nil, or why nothing was changed.
function Game.put(kind: string, model: Model, design: string): string?
	if not assets() then
		return "ReplicatedStorage.GameAssets isn't there."
	end
	local ok, why = Record(`Rock Studio: {kind} in the game`, function()
		local old, new = now(kind), model:Clone()
		local like = old
		if old and old:GetAttribute("Design") then -- ours already: the game's own one tells the size
			local before = ServerStorage:FindFirstChild(BEFORE)
			like = before and before:FindFirstChild(kind)
		end
		local size = if like and like:IsA("Model") then math.clamp(width(like) / width(new), 0.3, 3) else 1
		new.Name = kind
		new:ScaleTo(size)
		new:PivotTo(CFrame.new())
		new:SetAttribute("RockCode", nil)
		new:SetAttribute("Design", design)
		new:SetAttribute("Size", size)
		new:SetAttribute("Charts", Shapes.VERSION) -- RockKit has to lay the picture out the same way
		if old then
			old.Parent = if old:GetAttribute("Design") then nil else child(ServerStorage, BEFORE)
		end
		new.Parent = child(assets() :: Instance, "Nodes")
	end)
	return if ok then nil else why
end
-- The game's own rock again; without one, the game goes back to its stand-in
function Game.back(kind: string): string?
	local ok, why = Record(`Rock Studio: the old {kind}`, function()
		local new, before = now(kind), ServerStorage:FindFirstChild(BEFORE)
		local old = before and before:FindFirstChild(kind)
		if new then
			new.Parent = nil
		end
		if old then
			old.Parent = child(assets() :: Instance, "Nodes")
		end
	end)
	return if ok then nil else why
end

return Game
