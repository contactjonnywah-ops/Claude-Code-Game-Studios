-- Sets of trees, and the brush that plants them. A plan only collects; Brush.commit changes the place.
local ServerStorage = game:GetService("ServerStorage")
local Brush = { MOST = 400 } -- trees in one plan, so that a slip of the brush can't fill the map
Brush.__index = Brush
local SETS, PLANTED = "TreeSets", "PlantedTrees" -- folders in ServerStorage and in the Workspace

local function child(home: Instance, name: string): Folder -- call inside a recording
	local folder = home:FindFirstChild(name)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name, folder.Parent = name, home
	end
	return folder :: Folder
end

---------------------------------------------------------------- Sets

function Brush.sets(): { any } -- { name, trees, triangles in one of them }
	local out, home = {}, ServerStorage:FindFirstChild(SETS)
	for _, folder in if home then home:GetChildren() else {} do
		local trees, sum = {}, 0
		for _, tree in folder:GetChildren() do
			if tree:IsA("Model") and tree:FindFirstChild("Wood") then
				table.insert(trees, tree)
				sum += tree:GetAttribute("Triangles") or 0
			end
		end
		if #trees > 0 then
			table.insert(out, { name = folder.Name, trees = trees, triangles = sum // #trees })
		end
	end
	table.sort(out, function(a, b)
		return a.name < b.name
	end)
	return out
end
function Brush.keep(name: string, trees: { Model }): string -- returns the name it got
	local home, n = child(ServerStorage, SETS), 1
	while home:FindFirstChild(`{name} set {n}`) do
		n += 1
	end
	local folder = child(home, `{name} set {n}`)
	for _, tree in trees do
		tree.Parent = folder
	end
	return folder.Name
end

---------------------------------------------------------------- The plan of one go with the brush

-- sets: what it plants, from Brush.sets, or nil to rub out. set: { radius, gap, small, big, steepest, clumps, share = by name of a set }, read afresh at every dab. blocked: (place) -> why nothing may stand there, or nil
function Brush.new(sets: { any }?, set: any, blocked: (Vector3) -> string?): any
	local planted = workspace:FindFirstChild(PLANTED)
	local self = setmetatable({ mix = sets, set = set, blocked = blocked, spots = {}, known = {} }, Brush)
	for _, tree in if planted then planted:GetChildren() else {} do
		if tree:IsA("Model") then
			local p = tree:GetPivot().Position
			table.insert(self.known, { x = p.X, z = p.Z, frame = tree:GetPivot(), tree = tree })
		end
	end
	return self
end
-- What the brush looks through: the trees it planted
function Brush.through(): { Instance }
	return { workspace:FindFirstChild(PLANTED) :: any }
end

local SEED = 41.7 -- always the same, so that a second stroke keeps the gaps of the first
-- Which tree stands there. With clumps, each set has places of its own where there is more of it.
local function choose(self, x: number, z: number, wide: number): Model
	local set, sums, sum = self.set, {}, 0
	for i, s in self.mix do
		sum += set.share[s.name] * math.exp(6 * set.clumps * math.noise(x / wide, z / wide, SEED + i * 17.3))
		sums[i] = sum
	end
	local at, trees = math.random() * sum, self.mix[#self.mix].trees
	for i, s in self.mix do
		if at < sums[i] then
			trees = s.trees
			break
		end
	end
	return trees[math.random(#trees)]
end
local function plant(self, hit) -- one dab: `hit` is where the mouse meets the ground
	local set, at, ground, near = self.set, hit.Position, hit.Instance, {}
	local wide = math.max(set.gap * 5, 40) -- studs from one clump to the next, about
	local rays, room = RaycastParams.new(), OverlapParams.new()
	rays.FilterType, rays.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, Brush.through()
	room.FilterType, room.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { ground, workspace.Terrain, table.unpack(Brush.through()) }
	for _, k in self.known do
		if (k.x - at.X) ^ 2 + (k.z - at.Z) ^ 2 < (set.radius + set.gap) ^ 2 then
			table.insert(near, k)
		end
	end
	for _ = 1, math.clamp(math.ceil(3 * math.pi * set.radius ^ 2 / set.gap ^ 2), 3, 60) do
		if #self.spots >= Brush.MOST then
			return
		end
		local a, d = math.random() * 2 * math.pi, math.sqrt(math.random()) * set.radius
		local x, z = at.X + math.cos(a) * d, at.Z + math.sin(a) * d
		if math.noise(x / wide, z / wide, SEED) + 0.5 + (math.random() - 0.5) * 0.2 < set.clumps * 0.6 then
			continue -- a gap between the clumps, with a loose edge
		end
		local free = true
		for _, k in near do
			free = free and (k.x - x) ^ 2 + (k.z - z) ^ 2 >= set.gap ^ 2
		end
		local up = set.radius + 20
		local down = free and workspace:Raycast(Vector3.new(x, at.Y + up, z), Vector3.new(0, -2 * up, 0), rays)
		if not down or down.Instance ~= ground or down.Material == Enum.Material.Water then -- (a roof or a rock is not the ground)
			continue
		end
		local slope = math.acos(math.clamp(down.Normal.Y, -1, 1))
		if math.deg(slope) > set.steepest then
			continue
		end
		local why = self.blocked(down.Position)
		if why then
			self.kept = why
			continue
		end
		for _, thing in workspace:GetPartBoundsInBox(CFrame.new(down.Position + Vector3.new(0, 5, 0)), Vector3.new(3, 8, 3), room) do
			free = free and thing.Transparency >= 1 and not thing.CanCollide
		end
		if free then
			local tree = choose(self, x, z, wide)
			local k = set.small + (math.max(set.big, set.small) - set.small) * math.random()
			local sink = (tree:GetAttribute("Trunk") or 1) * k * math.min(math.tan(slope), 2) * 0.7 -- so that no root hangs in the air
			local spot = { x = x, z = z, tree = tree, k = k, frame = CFrame.new(x, down.Position.Y - sink, z) * CFrame.Angles(0, math.random() * 2 * math.pi, 0) }
			table.insert(self.spots, spot)
			table.insert(self.known, spot)
			table.insert(near, spot)
		end
	end
end
-- One dab. Returns the spots it added.
function Brush.dab(self: any, hit: any): { any }
	local from, at = #self.spots, hit.Position
	if self.mix then
		plant(self, hit)
	else
		for _, k in self.known do
			if not k.gone and (k.x - at.X) ^ 2 + (k.z - at.Z) ^ 2 < self.set.radius ^ 2 then
				k.gone = true
				table.insert(self.spots, k)
			end
		end
	end
	return table.move(self.spots, from + 1, #self.spots, 1, {})
end
function Brush.commit(self: any) -- call inside a recording
	if not self.mix then
		for _, k in self.spots do
			k.tree.Parent = nil -- not Destroy, so that Undo can bring it back
		end
		return
	end
	local home = child(workspace, PLANTED)
	for _, spot in self.spots do
		local tree = spot.tree:Clone()
		tree:SetAttribute("TreeCode", nil) -- clicking it doesn't load it: it is one of many
		tree:ScaleTo(tree:GetScale() * spot.k)
		tree:PivotTo(spot.frame)
		tree.Parent = home
	end
end

return Brush
