-- The game's own creatures, built and moved by the game's own code (CreatureKit) so they look here as they do when you play.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Data = require(script.Parent.Core.Data)
local Creatures = {}
Creatures.__index = Creatures

local BACK = CFrame.Angles(0, math.pi, 0) -- the models' bones face backwards

function Creatures.pieces(): Instance?
	local assets = ReplicatedStorage:FindFirstChild("GameAssets")
	return assets and assets:FindFirstChild("CreatureParts")
end

-- The kit, read fresh. Its parts share their tables: change kit.Attacks or kit.Species and kit.Skeleton and kit.Assembly follow.
function Creatures.new()
	local kit = {}
	kit.Assembly, kit.Skeleton, kit.Species, kit.Attacks, kit.Bodies, kit.Genome, kit.Fusion, kit.Stats = Data("CreatureKit.Assembly", "CreatureKit.Skeleton", "CreatureKit.Data.Species",
		"CreatureKit.Data.Attacks", "CreatureKit.Data.Skeletons", "CreatureKit.Engine.Genome", "CreatureKit.Engine.Fusion", "CreatureKit.Engine.Stats")
	kit.order = {}
	for id in kit.Species do
		table.insert(kit.order, id)
	end
	table.sort(kit.order, function(a, b)
		return kit.Species[a].name < kit.Species[b].name
	end)
	return setmetatable(kit, Creatures)
end

-- Does it have a real model, which can move?
function Creatures.real(self: any, id: string): boolean
	local pieces = Creatures.pieces()
	return pieces ~= nil and self.Bodies[self.Species[id].body] ~= nil and (pieces:FindFirstChild(id) ~= nil or pieces:FindFirstChild(id .. "_body") ~= nil)
end

local function hide(item: Instance) -- never saved with the place, and Undo leaves it alone
	item.Archivable = false
	for _, inside in item:GetDescendants() do
		inside.Archivable = false
	end
end

-- Its bones, as StarterPlayerScripts/CreatureMotion finds them
local function bones(self: any, model: Instance, body: string): any
	local out = { list = {}, bones = {}, rest = {}, scale = nil, own = nil }
	local hips = self.Skeleton.bones(body).at.Hips
	for _, bone in model:GetDescendants() do
		if bone:IsA("Bone") then
			-- Studio doesn't show Transform while editing, so the game's code writes on a note and `show` moves the bone itself
			local note = { bone = bone, rest = bone.CFrame, Transform = CFrame.new() }
			table.insert(out.list, note)
			out.bones[bone.Name] = out.bones[bone.Name] or {}
			table.insert(out.bones[bone.Name], note)
			if bone.Name == "Hips" then
				out.scale = bone.Position.Y / hips[2]
			end
		end
	end
	local toe = out.bones.HindToeR
	if toe and toe[1].bone.Position.Magnitude < 0.001 then -- it stands on its own legs, not on the shared skeleton's
		local at, parent = {}, {}
		for name, notes in out.bones do
			local bone, x, y, z = notes[1].bone, 0, 0, 0
			parent[name] = if bone.Parent:IsA("Bone") then bone.Parent.Name else nil
			while bone:IsA("Bone") and bone.Name ~= "Root" do
				x, y, z = x + bone.Position.X, y + bone.Position.Y, z + bone.Position.Z
				bone = bone.Parent
			end
			at[name] = { -x, y, -z }
		end
		out.own = self.Skeleton.measure(body, at, parent)
	end
	return out
end

-- One creature, scaled to `scale` if given. body is nil when it is simple shapes, which can't move.
function Creatures.build(self: any, genome: any, scale: number?): any
	local model = self.Assembly.build(genome)
	if scale then
		model:ScaleTo(scale)
	end
	CollectionService:RemoveTag(model, "Rigged") -- (only the game moves those)
	local body = model:GetAttribute("Body")
	local one = if body then bones(self, model, body) else {}
	one.model, one.genome, one.body, one.species = model, genome, if one.scale then body else nil, model:GetAttribute("Species")
	hide(model)
	return one
end

-- The shared skeleton of a cross-breed, with those of its parents' parts that have bones of their own hung on it.
-- Returns it, the parts it wears, and those it can't; or nil and why.
function Creatures.skeleton(self: any, child: any, a: string, b: string): (any, any, any)
	if not self.Bodies[child.body] then
		return nil, `The {child.body} body has no shared skeleton yet.`
	end
	local scale = self.Stats.visualScale(child) * self.Stats.bodySize(child)
	local part = self.Skeleton.build(child.body, scale)
	local pieces, worn, missing = Creatures.pieces(), {}, {}
	local function hang(slot: string, names: { string }, words: string)
		local all = pieces ~= nil
		for _, name in names do
			all = all and (pieces :: any):FindFirstChild(name) ~= nil
		end
		for _, name in if all then names else {} do
			local sized = Instance.new("Model") -- (scaling a model scales its bones too)
			local mesh = (pieces :: any):FindFirstChild(name):Clone()
			mesh.Parent = sized
			sized:ScaleTo(scale)
			all = all and pcall(self.Skeleton.attach, part, slot, mesh)
			mesh.Anchored = false -- (an anchored mesh lets go of its bones)
			sized:Destroy()
		end
		table.insert(if all then worn else missing, words)
	end
	local from = if self.Species[a].body == child.body then a else b
	hang("body", { from .. "_body" }, `{self.Species[from].name}'s body`)
	for _, slot in self.Genome.SLOT_ORDER do
		local id = child.parts[slot]
		local owner = if not id then nil elseif self.Species[a].parts[slot] == id then a elseif self.Species[b].parts[slot] == id then b else nil
		if owner then
			hang(slot, if slot == "legs" then { owner .. "_frontL", owner .. "_frontR", owner .. "_hindL", owner .. "_hindR" } else { `{owner}_{slot}` }, `{self.Species[owner].name}'s {slot}`)
		end
	end
	local list = {}
	for _, bone in part:GetDescendants() do
		if bone:IsA("Bone") then
			table.insert(list, { bone = bone, rest = bone.CFrame })
		end
	end
	hide(part)
	return { model = part, body = child.body, shared = true, list = list, scale = scale }, worn, missing
end

-- How many step cycles a second it takes, as CreatureMotion works it out from its speed. walk: 1 = walking, 2 = running.
function Creatures.pace(self: any, one: any, walk: number): number
	return math.min((if walk > 1 then 10.2 else 2) / self.Skeleton.stride(one.body, walk), 3.5)
end

-- Puts it in a pose. t: seconds of breathing; walk: 0 to 2; step: step cycles so far; act: { movement, 0 to 1 } or nil
function Creatures.show(self: any, one: any, t: number, walk: number, step: number, act: any)
	if one.shared then
		for _, note in one.list do
			note.bone.CFrame = note.rest
		end
		self.Skeleton.step(one.model, if walk > 0 then step * self.Skeleton.CYCLE else t, walk)
		for _, note in one.list do
			note.bone.CFrame = note.rest * note.bone.Transform
			note.bone.Transform = CFrame.new()
		end
	elseif one.body then
		self.Skeleton.drive(one.bones, one.body, one.scale, t, walk, { 0, 0 }, step, nil, one.own, act)
		for _, note in one.list do
			note.bone.CFrame = note.rest * note.Transform
		end
	end
end

-- The joint of a bone in the world as it stands now, and the three directions its numbers turn it round.
-- r: all its turns together. Turning by an angle round axes[i] (right-handed) adds that angle to number i.
function Creatures.joint(one: any, name: string, r: { number }): (Vector3, { Vector3 })
	local note = one.bones[name][1]
	local parent = note.bone.Parent
	local still = ((if parent:IsA("Bone") then parent.WorldCFrame else parent.CFrame) * note.rest).Rotation * BACK
	local turned = still * CFrame.Angles(0, r[2], 0)
	return note.bone.WorldCFrame.Position, { turned.RightVector, still.UpVector, (turned * CFrame.Angles(r[1], 0, 0)).LookVector * -1 }
end

-- Lines from bone to bone, for a wireframe
function Creatures.lines(one: any): { { Vector3 } }
	local out = {}
	for _, note in one.list do
		local parent = note.bone.Parent
		if parent:IsA("Bone") then
			table.insert(out, { parent.WorldCFrame.Position, note.bone.WorldCFrame.Position })
		end
	end
	return out
end

-- Species with a real model but no picture to colour it with, and none for a white coat
function Creatures.pictures(self: any): ({ string }, { string })
	local pieces, plain, pale = Creatures.pieces(), {}, {}
	for _, id in self.order do
		if self:real(id) then
			if not (pieces :: any):FindFirstChild(id .. "_paint") then
				table.insert(plain, self.Species[id].name)
			end
			if not (pieces :: any):FindFirstChild(id .. "_pale") then
				table.insert(pale, self.Species[id].name)
			end
		end
	end
	return plain, pale
end

-- A person of about a player's height, 5.2 studs, standing at the origin and facing -Z
function Creatures.person(): Model
	local model = Instance.new("Model")
	model.Name, model.WorldPivot = "Person", CFrame.new() -- (or its pivot would be its middle)
	for _, p in { { 0, 4.6, 1.1, 1.2, 1.1 }, { 0, 3, 2, 2, 1 }, { -1.4, 3, 0.8, 2, 0.9 }, { 1.4, 3, 0.8, 2, 0.9 }, { -0.5, 1, 0.95, 2, 0.95 }, { 0.5, 1, 0.95, 2, 0.95 } } do
		local part = Instance.new("Part")
		part.Size, part.CFrame = Vector3.new(p[3], p[4], p[5]), CFrame.new(p[1], p[2], 0)
		part.Color, part.Material = Color3.fromRGB(190, 190, 200), Enum.Material.SmoothPlastic
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.Parent = true, false, false, false, model
	end
	hide(model)
	return model
end

return Creatures
