-- What becomes of an imported model: where it goes, how it is set up, and what is wrong with it.
local ReplicatedStorage, ServerStorage = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local Data = require(script.Parent.Core.Data)
local Sizes = require(script.Parent.Sizes)
local Intake = {}

-- one: a single mesh, not a Model
Intake.KINDS = {
	{ id = "prop", name = "Town or world prop", path = "ServerStorage.TownModels", one = true },
	{ id = "building", name = "Building or decoration", path = "ReplicatedStorage.GameAssets.Buildings" },
	{ id = "rock", name = "Rock to mine", path = "ReplicatedStorage.GameAssets.Nodes" },
	{ id = "crop", name = "Crop", path = "ReplicatedStorage.GameAssets.Crops", one = true },
	{ id = "creature", name = "Creature", path = "ReplicatedStorage.GameAssets.CreatureParts" },
}
local GROWING = { "sprout_leaf", "sprout_grass", "sprout_root", "grow_bush", "grow_grain", "grow_corn", "grow_vine", "grow_root", "grow_gold" } -- young crops, shared (GameCore.Visuals)
local GAME = { "Town", "Wilds", "Outposts", "Mine", "BattleArenas" } -- the world itself: never an import
local BONES = { "Hips", "Spine", "Chest", "Neck", "Head" }
-- Set the way most finished models of the same kind have them
local SHARED = { "Material", "MaterialVariant", "CanCollide", "CanTouch", "CanQuery", "CastShadow", "CollisionFidelity", "RenderFidelity", "DoubleSided", "Massless", "Reflectance" }
local GRID = 4 -- studs in a building's grid cell

local function folder(kind: any): Instance?
	local at: Instance? = game
	for step in string.gmatch(kind.path, "[^%.]+") do
		at = at and at:FindFirstChild(step)
	end
	return at
end

local function meshes(root: Instance): { MeshPart }
	local list = if root:IsA("MeshPart") then { root } else {}
	for _, item in root:GetDescendants() do
		if item:IsA("MeshPart") then
			table.insert(list, item)
		end
	end
	return list :: any
end

local function round(v: number): number
	return math.round(v * 10) / 10
end
local function studs(size: Vector3): string
	return `{round(size.X)} wide, {round(size.Y)} high, {round(size.Z)} deep`
end

-- The box around parts, along the axes of `turn`: its size, and the middle of its underside facing the way `turn` looks
local function box(parts: { any }, turn: CFrame): (Vector3, CFrame)
	local low, high = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	local back = turn:Inverse()
	for _, part in parts do
		local c, s = back * part.CFrame, part.Size / 2
		local r, u, l = c.RightVector, c.UpVector, c.LookVector
		local half = Vector3.new(math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z, math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z, math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z)
		local a, b = c.Position - half, c.Position + half
		low = Vector3.new(math.min(low.X, a.X), math.min(low.Y, a.Y), math.min(low.Z, a.Z))
		high = Vector3.new(math.max(high.X, b.X), math.max(high.Y, b.Y), math.max(high.Z, b.Z))
	end
	return high - low, turn * CFrame.new((low.X + high.X) / 2, low.Y, (low.Z + high.Z) / 2)
end

-- Which way a creature's Root bone says it looks (CreatureKit.Assembly turns that bone half round)
local function gaze(root: any): CFrame
	local look = root.WorldCFrame.LookVector
	return CFrame.lookAt(Vector3.new(0, 0, 0), Vector3.new(-look.X, 0, -look.Z))
end
local function rootBone(parts: { Instance }): any
	for _, part in parts do
		if part.Name == "RootPart" then
			return part:FindFirstChild("Root")
		end
	end
	return nil
end
local function solids(root: Instance): { any }
	local list = {}
	for _, item in root:GetDescendants() do
		if item:IsA("BasePart") then
			table.insert(list, item)
		end
	end
	return list
end

-- A mesh's picture, wherever the importer put it
local function picture(mesh: any): string
	local coat = mesh:FindFirstChildOfClass("SurfaceAppearance")
	return if coat and coat.ColorMap ~= "" then coat.ColorMap else mesh.TextureID
end

---------------------------------------------------------------- What a kind can be

-- { [kind]: { { id, name, size, there, def } } }, read from the game now
function Intake.options(): { [string]: { any } }
	local all = {}
	local function words(id)
		local text = string.gsub(id, "_", " ")
		return string.upper(string.sub(text, 1, 1)) .. string.sub(text, 2)
	end
	for _, kind in Intake.KINDS do
		local list, seen, place = {}, {}, folder(kind)
		all[kind.id] = list
		local function add(id, name, size, def)
			if not seen[id] then
				seen[id] = true
				local there: any = place ~= nil and place:FindFirstChild(id) ~= nil
				if kind.id == "creature" and not there and place and place:FindFirstChild(id .. "_body") then
					there = "pieces" -- the first two creatures are loose pieces; a Model named after them wins (CreatureKit.Assembly)
				end
				table.insert(list, { id = id, name = name or words(id), size = size and Vector3.new(size[1], size[2], size[3]), there = there, def = def })
			end
		end
		if kind.id == "prop" then
			for id, size in Sizes.props do
				add(id, nil, size)
			end
			for _, item in if place then place:GetChildren() else {} do
				add(item.Name)
			end
		elseif kind.id == "building" then
			for _, def in Data("GameCore.Data.Buildings").list do
				add(def.id, def.name, Sizes.others[def.id], def)
			end
		else
			local from = if kind.id == "rock" then "GameCore.Data.MineNodes" elseif kind.id == "crop" then "GameCore.Data.Crops" else "CreatureKit.Data.Species"
			for id, def in Data(from) do
				add(id, def.name, if kind.id == "crop" then Sizes.others[id] else nil, def)
			end
			if kind.id == "crop" then
				for _, id in GROWING do
					add(id)
				end
			end
		end
		table.sort(list, function(a, b)
			return a.name < b.name or a.name == b.name and a.id < b.id
		end)
	end
	return all
end

---------------------------------------------------------------- Looking (changes nothing)

-- Why this can't be an import, or nil
function Intake.refuse(item: Instance): string?
	local top = item
	while top.Parent and top.Parent ~= workspace do
		top = top.Parent
	end
	if top.Parent ~= workspace then
		return "Select the model that Import 3D put in Workspace."
	elseif table.find(GAME, top.Name) then
		return `That's part of the game's world ({top.Name}), not an import.`
	elseif not (item:IsA("Model") or item:IsA("MeshPart") or item:IsA("Folder")) then
		return "Select the imported model itself."
	end
	return nil
end

-- The size it should be: planned, or that of the one it replaces, or for a creature a usual one with the same body
local function expected(kind: any, option: any, options: { any }): (Vector3?, string?)
	if option.size then
		return option.size, "planned"
	end
	local place = folder(kind) :: Instance
	local old = place:FindFirstChild(option.id)
	if kind.id ~= "creature" then
		local parts = if old then meshes(old) else {}
		if #parts > 0 then
			return box(parts, (old :: any):GetPivot().Rotation), "the present one"
		end
		return nil
	end
	local sizes = {}
	for _, other in options do
		local model = place:FindFirstChild(other.id)
		local bone = other.def.body == option.def.body and model and rootBone(solids(model))
		if bone then
			table.insert(sizes, (box(meshes(model :: Instance), gaze(bone))))
		end
	end
	table.sort(sizes, function(a, b)
		return a.Y < b.Y
	end)
	return sizes[math.ceil(#sizes / 2)], `a usual {option.def.body}`
end

-- options: that kind's list. turn: quarter turns of the arrow. fit: make it the expected size.
-- Returns { stop, warn, good (lines of text), meshes, foot (the arrow), size, k (how much bigger it will be) }
function Intake.look(item: Instance, kind: any, option: any, options: { any }, turn: number, fit: boolean): any
	local found = { stop = {}, warn = {}, good = {}, meshes = meshes(item), k = 1 }
	local function say(list, words)
		table.insert(found[list], words)
	end
	local place, list = folder(kind), found.meshes
	if not place then
		say("stop", `The folder {kind.path} is missing.`)
	end
	if #list == 0 then
		say("stop", "There's no mesh in it.")
	end
	if #found.stop > 0 then
		return found
	end
	if kind.one and #list > 1 then
		say("stop", `It has {#list} pieces and this must be one. Select one of them, or join them in your modelling program and import again.`)
	end
	local bare = 0
	for _, mesh in list do
		if picture(mesh) == "" then
			bare += 1
		end
	end
	if bare > 0 then
		say("stop", `{if #list == 1 then "It has no picture" else `{bare} of its {#list} pieces have no picture`}. Import it again with its picture file beside it.`)
	else
		say("good", "Its picture is there.")
	end

	-- which way it faces: files from Import 3D arrive backwards
	local way = CFrame.Angles(0, math.pi + turn * math.pi / 2, 0)
	if kind.id == "creature" then
		local bone = rootBone(solids(item))
		if bone then
			way = gaze(bone)
			local missing = {}
			for _, name in BONES do
				if not item:FindFirstChild(name, true) then
					table.insert(missing, name)
				end
			end
			if option.def.body == "serpent" then
				say("warn", "The game has no shared skeleton for serpents yet, so it may not move.")
			elseif #missing > 0 then
				say("warn", `Missing bones: {table.concat(missing, ", ")}. It may not move well.`)
			else
				say("good", "Its main bones are there.")
			end
		else
			say("stop", "It has no RootPart with a bone called Root, so it can't move. Import it again with its skeleton.")
		end
		local paint = picture(list[1])
		for _, mesh in list do
			if picture(mesh) ~= paint then
				say("warn", "It uses more than one picture. Creatures bred in other colours will only use the first.")
				break
			end
		end
		if not (place :: Instance):FindFirstChild("deer_paint") then
			say("stop", "deer_paint is missing from CreatureParts, and its coat is a copy of that.")
		end
	elseif kind.id == "crop" and math.abs(list[1].CFrame.UpVector.Y) < 0.99 then
		say("stop", "It lies on its side inside the file. Apply its rotation in your modelling program and import again.")
	end
	found.size, found.foot = box(list, way)

	-- its size
	local size = found.size
	local want, whose = expected(kind, option, options)
	if want then
		local by = if kind.id == "creature" or want.Y >= math.max(want.X, want.Z) then "Y" elseif want.X >= want.Z then "X" else "Z"
		local off = (want :: any)[by] / math.max((size :: any)[by], 0.001)
		if fit then
			found.k = off
		end
		size *= found.k
		say(if fit or math.abs(off - 1) < 0.1 then "good" else "warn", `It will be {studs(size)}. {if whose == "planned" then "Planned" else `Like {whose}`}: {studs(want)}.`)
		if kind.id ~= "creature" then
			for _, axis in { "X", "Y", "Z" } do
				local a, b = (size :: any)[axis], (want :: any)[axis] * found.k / off
				if math.abs(a - b) > math.max(1, b * 0.25) then
					say("warn", "Its shape is different from that. Is it the right model, and does the arrow point out of its front?")
					break
				end
			end
		end
	else
		say("warn", `It will be {studs(size)}. There's no planned size to compare with.`)
	end
	if kind.id == "building" and (size.X > option.def.w * GRID + 0.5 or size.Z > option.def.d * GRID + 0.5) then
		say("warn", `It sticks out of its place on the grid, which is {option.def.w * GRID} by {option.def.d * GRID} studs.`)
	end
	return found
end

local counted: { [string]: number } = {}
-- How many triangles the meshes have, or nil if Studio won't say. Waits.
function Intake.triangles(list: { MeshPart }): number?
	local sum = 0
	for _, mesh in list do
		local id = mesh.MeshId
		if not counted[id] then
			local ok, open = pcall(function()
				return game:GetService("AssetService"):CreateEditableMeshAsync(Content.fromUri(id))
			end)
			if not ok or not open then
				return nil
			end
			counted[id] = #open:GetFaces()
			open:Destroy()
		end
		sum += counted[id]
	end
	return sum
end

---------------------------------------------------------------- Preparing (call inside Record)

-- What most finished models of this kind have for a property, or nil if there are none
local function usual(examples: { any }, property: string): any
	local votes, best = {}, nil
	for _, mesh in examples do
		local value = mesh[property]
		votes[value] = (votes[value] or 0) + 1
		if best == nil or votes[value] > votes[best] then
			best = value
		end
	end
	return best
end

-- lift: a field's CropLift. Returns what was made, and the old one's new name if there was one.
function Intake.prepare(item: Instance, kind: any, option: any, found: any, lift: number?): (Instance, string?)
	local place = folder(kind) :: Instance
	local creature = kind.id == "creature"
	local examples = {}
	for _, mesh in meshes(place) do
		if mesh.Name ~= option.id and (not creature or (mesh.Parent :: Instance):IsA("Model")) then
			table.insert(examples, mesh)
		end
	end

	-- a new Model, so it counts as unscaled: the game scales creatures from there
	local bench = Instance.new("Model")
	local parts = {}
	for _, original in if creature then solids(item) else found.meshes do
		local part = original:Clone()
		if part:IsA("MeshPart") then
			local paint = picture(part)
			for _, inside in part:GetChildren() do
				if not inside:IsA("Bone") then
					inside:Destroy()
				end
			end
			part.TextureID = paint
			for _, property in SHARED do
				local value = usual(examples, property)
				if value ~= nil then
					part[property] = value
				end
			end
		end
		for _, inside in part:GetDescendants() do
			if inside:IsA("BasePart") or inside:IsA("JointInstance") or inside:IsA("WeldConstraint") or not creature and inside:IsA("Bone") then
				inside:Destroy()
			end
		end
		part.Anchored, part.Color = true, Color3.new(1, 1, 1)
		if kind.id == "prop" then
			part.Material = Enum.Material.Plaster
		elseif kind.id == "crop" or creature then
			part.CanCollide = false
		end
		if creature then
			part.CanTouch = false
		end
		part.Parent = bench
		table.insert(parts, part)
	end
	if math.abs(found.k - 1) > 0.001 then
		bench:ScaleTo(found.k)
	end

	local made: any
	if creature then
		made = Instance.new("Model")
		for _, part in parts do
			part.Parent = made
		end
		made.PrimaryPart = made:FindFirstChild("RootPart")
	else -- its foot at 0, 0, 0 and its front towards -Z
		local _, foot = box(parts, found.foot.Rotation)
		local back = foot:Inverse()
		for _, part in parts do
			part.CFrame = back * part.CFrame
		end
		parts[1].PivotOffset = parts[1].CFrame:Inverse()
		if kind.one then
			made = parts[1]
		else
			made = Instance.new("Model")
			for _, part in parts do
				part.Parent = made
			end
			made.PrimaryPart = parts[1]
			if kind.id == "building" then
				made:SetAttribute("Height", round(found.size.Y * found.k))
				made:SetAttribute("CropLift", lift)
			end
		end
	end
	made.Name = option.id

	-- the old one is kept, with the date
	local kept
	local function setAside(name: string)
		local old = place:FindFirstChild(name)
		if old then
			local tools = ServerStorage:FindFirstChild("WildboundTools") or Instance.new("Folder")
			tools.Name, tools.Parent = "WildboundTools", ServerStorage
			local replaced = tools:FindFirstChild("Replaced") or Instance.new("Folder")
			replaced.Name, replaced.Parent = "Replaced", tools
			old.Name = `{name} {os.date("%Y-%m-%d")}`
			old.Parent = replaced
			kept = kept or old.Name
		end
	end
	setAside(option.id)
	if creature then
		local coat = (place :: any).deer_paint:Clone()
		setAside(option.id .. "_paint")
		coat.Name, coat.ColorMap = option.id .. "_paint", picture(found.meshes[1])
		coat.Parent = place
	end
	made.Parent = place -- last: from here on the game uses it
	item.Parent = nil
	bench:Destroy()
	return made, kept
end

return Intake
