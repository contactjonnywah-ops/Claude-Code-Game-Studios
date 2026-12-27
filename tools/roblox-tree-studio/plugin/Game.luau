--[[
	Puts trees into Wildbound: a design in the place of one of the game's tree models in ServerStorage.TreeModels, and the falling that players see (ReplicatedStorage.TreeKit, with a few small edits in the game's own scripts).
]]
local PLUGIN = script.Parent
local ReplicatedStorage, ServerStorage = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local Record = require(PLUGIN:WaitForChild("Core").Record)
local FOLDER, MODELS, BEFORE = "TreeKit", "TreeModels", "BeforeTreeStudio" -- BEFORE: a folder in TreeModels with the game's own trees
local MODULES = { "Lists", "core", "Shapes", "Upload", "Fell", "Chop" }
local CLIENT, FOREST = "StarterPlayer.StarterPlayerScripts.GameCoreClient", "ServerScriptService.Forest"

-- where, what for, the text there now, the text that takes its place
local EDITS = {
	{ FOREST, "Trees made with Tree Studio have pale and snowy leaves of their own",
		"	local skin = old and ServerStorage.TreeModels:FindFirstChild(kind)\n",
		"	local own = leaves and leaves:GetAttribute(\"Design\") -- made with Tree Studio: its leaves have their own picture\n	local skin = old and ServerStorage.TreeModels:FindFirstChild(own and own .. \" \" .. kind or kind)\n" },
	{ CLIENT, "TreeKit draws the falling of trees made with Tree Studio",
		[[remotes:WaitForChild("ChopFx").OnClientEvent:Connect(function(d)
]], [[local treeKit = require(ReplicatedStorage:WaitForChild("TreeKit"):WaitForChild("Chop")).start({
	folder = folder, logs = logs, removeLog = removeLog, treeFolders = treeFolders, copyTree = copyTree,
	sound = sound, dust = dust, shake = shakeCamera, config = Config,
})
remotes:WaitForChild("ChopFx").OnClientEvent:Connect(function(d)
]] },
	{ CLIENT, "A tree falls and comes apart with TreeKit, or as before if TreeKit can't",
		[[	if d.felled and model then
		fall(model, d.key, d.felled)
	elseif l and d.drops then
		splitLog(l)
]], [[	if l and not d.drops then
		treeKit.jolt(l)
	end
	if d.felled and model then
		if not treeKit.fell(model, d.key, d.felled) then
			fall(model, d.key, d.felled)
		end
	elseif l and d.drops then
		if not treeKit.split(l) then
			splitLog(l)
		end
]] },
	{ CLIENT, "A blow shakes the branches and brings leaves down",
		[[		shiver(model, from and from.Position or middle + Vector3.new(1, 0, 0))
]], [[		local side = from and from.Position or middle + Vector3.new(1, 0, 0)
		if not treeKit.strike(model, d.key, side) then
			shiver(model, side)
		end
]] },
}

local function models(): Folder?
	return ServerStorage:FindFirstChild(MODELS) :: Folder?
end
-- The designs in the game, by the name of the model: players' devices grow the same trees from them
local function designs(): Folder
	local out = Instance.new("Folder")
	out.Name = "Designs"
	for _, model in (models() :: Folder):GetChildren() do
		local design = model:GetAttribute("Design")
		if design then
			local value = Instance.new("StringValue")
			value.Name, value.Value, value.Parent = model.Name, design, out
		end
	end
	return out
end
local function folder(): Folder
	local kit = Instance.new("Folder")
	kit.Name = FOLDER
	for _, name in MODULES do
		PLUGIN[name]:Clone().Parent = kit
	end
	designs().Parent = kit
	return kit
end

local Game = require(PLUGIN:WaitForChild("Patch"))({ plugin = "Tree Studio", folder = FOLDER, what = "falling trees", make = folder, edits = EDITS })

-- The game's tree models: { name, own = is it one of ours }
function Game.trees(): { any }
	local out = {}
	for _, model in if models() then (models() :: Folder):GetChildren() else {} do
		if model:IsA("Model") and model:FindFirstChild("Wood") and model:FindFirstChild("Leaves") then
			table.insert(out, { name = model.Name, own = model:GetAttribute("Design") ~= nil })
		end
	end
	table.sort(out, function(a, b)
		return a.name < b.name
	end)
	return out
end
-- The leaf pictures a tree needs besides its own: Forest.tint gives them to the trees in some zones
function Game.looks(name: string): { string }
	return if string.find(name, "Pine") then { "pale", "snow" } elseif string.find(name, "Oak") then { "pale" } else {}
end
local SKIN = { pale = { Pine = "PalePine", Oak = "PaleOak" }, snow = { Pine = "SnowPine" } }

local function swap(label: string, change: (Folder) -> ()): string?
	local home = models()
	if not home then
		return "ServerStorage.TreeModels isn't there."
	end
	local ok, why = Record(`Tree Studio: {label}`, function()
		change(home)
		local kit = ReplicatedStorage:FindFirstChild(FOLDER)
		if kit then
			kit.Designs.Parent = nil
			designs().Parent = kit
		end
	end)
	return if ok then nil else why
end
local function clear(home, name) -- what is there under this name now. Not Destroy, so that Undo can bring it back
	local now = home:FindFirstChild(name)
	for _, item in home:GetChildren() do
		if string.sub(item.Name, 1, #name + 1) == name .. " " then
			item.Parent = nil
		end
	end
	return now
end

-- model: a kept tree in real studs. design: its design as text. skins: { [look] = SurfaceAppearance }. Returns nil, or why nothing was changed.
function Game.put(name: string, model: Model, design: string, skins: any): string?
	return swap(`{name} in the game`, function(home)
		local old = clear(home, name)
		assert(old, `ServerStorage.TreeModels.{name} isn't there.`)
		local new, wood = model:Clone(), old.Wood
		new.Trunk.Parent = nil -- the game makes its own
		local foot = new:GetPivot().Position.Y
		local k = 10 / (new.Wood.Position.Y + new.Wood.Size.Y / 2 - foot) -- the game counts on wood that is 10 studs tall
		local frame = new:GetPivot()
		for _, part in { new.Wood, new.Leaves } do
			part.CFrame = CFrame.new(frame:ToObjectSpace(part.CFrame).Position * k)
			part.Size *= k
			local like = old:FindFirstChild(part.Name) or wood
			part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = like.CanCollide, like.CanQuery, like.CanTouch, like.CastShadow
			part:SetAttribute("Design", name)
		end
		new.Name, new.WorldPivot = name, CFrame.new()
		new:SetAttribute("Design", design)
		if old:GetAttribute("Design") then
			old.Parent = nil
		else
			local before = home:FindFirstChild(BEFORE)
			if not before then
				before = Instance.new("Folder")
				before.Name, before.Parent = BEFORE, home
			end
			old.Parent = before
		end
		new.Parent = home
		for look, skin in skins do
			skin.Name = `{name} {SKIN[look][if string.find(name, "Pine") then "Pine" else "Oak"]}`
			skin.Parent = home
		end
	end)
end
-- The game's own tree again
function Game.back(name: string): string?
	return swap(`the old {name}`, function(home)
		local before = home:FindFirstChild(BEFORE)
		local old = before and before:FindFirstChild(name)
		assert(old, `The game's own {name} isn't in ServerStorage.TreeModels.{BEFORE} any more.`)
		local new = clear(home, name)
		if new then
			new.Parent = nil
		end
		old.Parent = home
	end)
end

return Game
