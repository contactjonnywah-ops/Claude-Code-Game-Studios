-- The RockSpots of a cave: where they are, what is wrong with them, what they give, and changing them.
local Core = script.Parent.Core
local Data = require(Core.Data)
local Walk = require(script.Parent.Walk)
local terrain = workspace.Terrain
local Cave = {}

-- By floor, and for a hidden find: the colours the caves were made with (CaveBuilder)
Cave.COLOURS = { Color3.fromRGB(255, 220, 90), Color3.fromRGB(255, 160, 50), Color3.fromRGB(255, 90, 50) }
Cave.FIND = Color3.fromRGB(255, 80, 200)
local SINK = 0.4 -- the game puts the rock this far under its spot (MineServer)
local WIDE = 5 -- studs across a rock
local TRIES = 40 -- caves of rocks picked by the game, for the average

local params = RaycastParams.new()
params.FilterType, params.IgnoreWater = Enum.RaycastFilterType.Include, true
params.FilterDescendantsInstances = { terrain }

-- The game's data, and its own Mine for picking rocks
function Cave.game(): any
	local world: any = {}
	world.caves, world.zones, world.nodes, world.items, world.Mine, world.Visuals, world.Rng =
		Data("GameCore.Data.Caves", "GameCore.Data.MineZones", "GameCore.Data.MineNodes", "GameCore.Data.Items", "GameCore.Engine.Mine", "GameCore.Visuals", "CreatureKit.Engine.Rng")
	return world
end

function Cave.folder(id: string): any
	local mine = workspace:FindFirstChild("Mine")
	local cave = mine and mine:FindFirstChild("Cave_" .. id)
	return if cave and cave:FindFirstChild("Rocks") then cave else nil
end

-- { { part, foot (where the rock starts), up (the way it grows), depth, find } }, as the game reads them
function Cave.spots(folder: any): { any }
	local out = {}
	for _, part in folder:GetDescendants() do
		if part.Name == "RockSpot" and part:IsA("BasePart") then
			local up = part.CFrame.UpVector
			table.insert(out, { part = part, foot = part.Position - up * SINK, up = up, depth = math.clamp(part:GetAttribute("Depth") or 1, 1, 3), find = part:GetAttribute("Find") == true })
		end
	end
	return out
end

-- The floor someone standing at a height is on, as CaveGen counts them
function Cave.floor(world: any, def: any, y: number): number
	local floors = world.caves.FLOORS
	return if y - def.y > floors[2] + 14 then 1 elseif y - def.y > floors[3] + 14 then 2 else 3
end

-- Where a rock goes on the ground a ray meets: its spot's frame, or nil. Upright on a floor; out of a wall or a ceiling.
function Cave.aim(origin: Vector3, direction: Vector3): CFrame?
	local hit = workspace:Raycast(origin, direction * 2000, params)
	if not hit then
		return nil
	end
	-- the ground is bumpy: the way it faces around there
	local side = hit.Normal:Cross(if math.abs(hit.Normal.Y) < 0.9 then Vector3.new(0, 1, 0) else Vector3.new(1, 0, 0)).Unit
	local other, out = hit.Normal:Cross(side), hit.Normal
	for _, step in { side, side * -1, other, other * -1 } do
		local near = workspace:Raycast(origin, (hit.Position + step * 1.5 - origin) * 1.2, params)
		if near and (near.Position - hit.Position).Magnitude < 4 then
			out += near.Normal
		end
	end
	out = out.Unit
	if out.Y > 0.7 then
		return CFrame.new(hit.Position)
	end
	local right = out:Cross(if math.abs(out.Y) < 0.9 then Vector3.new(0, 1, 0) else Vector3.new(1, 0, 0)).Unit
	return CFrame.fromMatrix(hit.Position - out * 0.5, right, out, right:Cross(out))
end

-- Is there ground between two places?
function Cave.hidden(from: Vector3, to: Vector3): boolean
	return workspace:Raycast(from, to - from, params) ~= nil
end

-- A place up to `far` studs from another, in the open
function Cave.back(from: Vector3, way: Vector3, far: number): Vector3
	local hit = workspace:Raycast(from, way * (far + 1), params)
	return from + way * (if hit then math.max(0, hit.Distance - 1) else far)
end

-- What is wrong with a rock there, in plain words, or nil. others: the cave's spots; mine: its own, left out.
function Cave.problem(world: any, def: any, walk: any, others: { any }, spot: any): (string?, Vector3?)
	local stand, behind = Walk.reach(walk, spot.foot, spot.up)
	if not stand then
		return if behind then "is behind rock, or grows into it" else "can't be reached: there is nowhere to stand within 10 studs"
	end
	local hit = workspace:Raycast(spot.foot + spot.up * 2.4, spot.up * -7, params) -- (open there: it was seen from where you stand)
	local gap = if hit then hit.Distance - 2.4 else 9
	if gap > 1 then
		return "floats: there is no ground under it", stand
	elseif gap < -1.6 then
		return "is sunk too deep into the ground", stand
	end
	for _, other in others do
		if other.part ~= spot.part and (other.foot - spot.foot).Magnitude < WIDE then
			return "stands in another rock", stand
		end
	end
	if spot.depth ~= Cave.floor(world, def, stand.Y - 5) and spot.depth ~= Cave.floor(world, def, stand.Y + 5) then -- (either will do on the slope between two)
		return `gives what floor {spot.depth} gives, but it is on floor {Cave.floor(world, def, stand.Y)}`, stand
	end
	return nil, stand
end

---------------------------------------------------------------- What they give

-- The rocks the game would put there: a kind for each spot
function Cave.pick(world: any, zone: number, spots: { any }, seed: number): { string }
	local out = {}
	for i, node in world.Mine.newZone(zone, world.Rng.new(seed), spots).nodes do
		out[i] = node.kind
	end
	return out
end

-- For each floor { rocks, finds, kinds = { { name, share } }, gives = { { name, amount } }, worth, hard }: when all its ordinary rocks are
-- mined once with no skills or luck. hard: how many of them need a better pickaxe than the one that opens the cave.
function Cave.gives(world: any, zone: number, spots: { any }): { any }
	local out, kinds = {}, { {}, {}, {} }
	for depth = 1, 3 do
		out[depth] = { rocks = 0, finds = 0, kinds = {}, gives = {}, worth = 0, hard = 0 }
	end
	for _, spot in spots do
		out[spot.depth][if spot.find then "finds" else "rocks"] += 1
	end
	for try = 1, TRIES do
		for i, kind in Cave.pick(world, zone, spots, try * 7919) do
			if not spots[i].find then
				local mine = kinds[spots[i].depth]
				mine[kind] = (mine[kind] or 0) + 1 / TRIES
			end
		end
	end
	for depth, mine in kinds do
		local floor, amounts = out[depth], {}
		for kind, count in mine do
			local node = world.nodes[kind]
			table.insert(floor.kinds, { node.name, count })
			if node.tier > world.zones[zone].minTier then
				floor.hard += count
			end
			for _, drop in node.drops do -- (as Mine.roll does)
				local item, low, high, chance = table.unpack(drop)
				if chance < 100 then
					chance = math.min(100, chance * (1 + (depth - 1) * world.Mine.DEPTH_LUCK / 100))
				end
				local amount = (low + high) / 2 * (if chance >= 100 then 1 + (depth - 1) * world.Mine.DEPTH_BONUS else 1)
				amounts[item] = (amounts[item] or 0) + count * amount * chance / 100
			end
		end
		for item, amount in amounts do
			table.insert(floor.gives, { world.items[item].name, amount })
			floor.worth += amount * (world.items[item].sell or world.items[item].value or 0)
		end
		for _, list in { floor.kinds, floor.gives } do
			table.sort(list, function(a, b)
				return a[2] > b[2] or a[2] == b[2] and a[1] < b[1]
			end)
		end
	end
	return out
end

---------------------------------------------------------------- Changing them (call inside Record)

local function colour(part: any)
	part.Color = if part:GetAttribute("Find") then Cave.FIND else Cave.COLOURS[part:GetAttribute("Depth")]
end

function Cave.set(part: any, depth: number, find: boolean)
	part:SetAttribute("Depth", depth)
	part:SetAttribute("Find", find)
	colour(part)
end

function Cave.add(folder: any, at: CFrame, depth: number, find: boolean): any
	local last = 0
	for _, spot in Cave.spots(folder) do
		last = math.max(last, spot.part:GetAttribute("Order") or 0)
	end
	local part = Instance.new("Part")
	part.Name, part.Shape, part.Size = "RockSpot", Enum.PartType.Ball, Vector3.new(3, 3, 3)
	part.Material, part.Transparency = Enum.Material.Neon, 0.4
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.CFrame = at
	part:SetAttribute("Order", last + 1)
	Cave.set(part, depth, find)
	part.Parent = folder.Rocks
	return part
end

return Cave
