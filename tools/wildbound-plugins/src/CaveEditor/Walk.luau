-- Walks through a cave from its mouth, the way a player can, to know where there is somewhere to stand.
local terrain = workspace.Terrain
local Walk = {}

local STEP = 3 -- studs between two places to stand
local JUMP, DROP = 4.9, 12 -- how high a player gets up from one to the next (a jump is 7), and how far down
local HEAD = 5.2 -- room over the ground a player needs
local ROOT, EYES = 3, 4.5 -- a player's middle, which the game measures from, and head, over the ground
Walk.REACH = 10 -- studs from a player's middle to where a rock comes out of the ground. The game measures to its foot, up to 0.9 deeper, and allows Config.MINE_REACH (12)
local BOX = 8

local ground, solid = RaycastParams.new(), RaycastParams.new()
ground.FilterType, ground.IgnoreWater = Enum.RaycastFilterType.Include, true
ground.FilterDescendantsInstances = { terrain }
solid.FilterType, solid.RespectCanCollide = Enum.RaycastFilterType.Include, true -- (water stays in, to tell it from the ground)

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function box(p: Vector3): (number, number, number)
	return p.X // BOX, p.Y // BOX, p.Z // BOX
end

-- def: an entry of Data/Caves. folder: Workspace.Mine.Cave_<id>. rest(count): called often, may wait; true stops the walk.
-- shortcut: a player is a thin line here, so a gap under 3 studs wide counts as a way through; cast a player's width when a cave gets one
function Walk.new(def: any, folder: any, rest: (number) -> boolean?): any
	local things = { terrain }
	for _, name in { "Scenery", "WayIn" } do
		table.insert(things, folder:FindFirstChild(name))
	end
	solid.FilterDescendantsInstances = things
	local angle = math.rad(def.angle)
	local inward = V(math.cos(angle), 0, math.sin(angle))
	local mouth = V(def.x, def.y, def.z)
	local walk, seen, queue = { count = 0, boxes = {} } :: any, {}, {}

	local function visit(i: number, k: number, y: number, wet: boolean): boolean
		local at = V(def.x + i * STEP, y, def.z + k * STEP)
		local column = seen[i * 4096 + k] or {}
		for _, other in column do
			if math.abs(other - y) < HEAD then
				return false
			end
		end
		local roof = workspace:Raycast(at + V(0, 0.3, 0), V(0, 90, 0), solid)
		local out = at - mouth
		if roof and roof.Distance < HEAD or not roof and out.Y > -12 and V(out.X, 0, out.Z).Magnitude > 30 or out.Y > 12 or out:Dot(inward) < -30 then
			return false -- too low, or out on the land again
		end
		table.insert(column, y)
		seen[i * 4096 + k] = column
		table.insert(queue, { i, k, y })
		walk.count += 1
		if not wet then
			local a, b, c = box(at)
			local key = `{a},{b},{c}`
			walk.boxes[key] = walk.boxes[key] or {}
			table.insert(walk.boxes[key], at)
		end
		return true
	end

	for i = -2, 2 do
		for k = -2, 2 do
			local hit = workspace:Raycast(mouth + V(i * STEP, HEAD, k * STEP), V(0, -HEAD - DROP, 0), solid)
			if hit then
				visit(i, k, hit.Position.Y, hit.Material == Enum.Material.Water)
			end
		end
	end
	local n = 0
	while n < #queue do
		n += 1
		local i, k, y = table.unpack(queue[n])
		for _, way in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local i2, k2, known = i + way[1], k + way[2], false
			for _, other in seen[i2 * 4096 + k2] or {} do
				known = known or math.abs(other - y) <= JUMP
			end
			local from = V(def.x + i * STEP, y + JUMP, def.z + k * STEP)
			local over = V(way[1] * STEP, 0, way[2] * STEP)
			if not known and not workspace:Raycast(from, over, solid) then
				local hit = workspace:Raycast(from + over, V(0, -JUMP - DROP, 0), solid)
				if hit then
					visit(i2, k2, hit.Position.Y, hit.Material == Enum.Material.Water)
				end
			end
		end
		if n % 50 == 0 and rest(walk.count) then
			break
		end
	end
	return walk
end

-- Where a player can stand to mine a rock whose foot is at `foot` and which grows towards `up`.
-- Returns the place, or nil and whether there is one that only has rock in between.
function Walk.reach(walk: any, foot: Vector3, up: Vector3): (Vector3?, boolean)
	local middle, skin, behind = foot + up * 2.4, foot + up * 0.9, false
	local a, b, c = box(foot)
	local best, least = nil, Walk.REACH + 0.5 -- (the places are 3 studs apart: there is one a little nearer)
	for i = a - 2, a + 2 do
		for j = b - 2, b + 2 do
			for k = c - 2, c + 2 do
				for _, at in walk.boxes[`{i},{j},{k}`] or {} do
					local far = (at + V(0, ROOT, 0) - skin).Magnitude
					if far <= least then
						local eyes = at + V(0, EYES, 0)
						if workspace:Raycast(eyes, middle - eyes, ground) then
							behind = true
						else
							best, least = at, far
						end
					end
				end
			end
		end
	end
	return best, behind
end

return Walk
