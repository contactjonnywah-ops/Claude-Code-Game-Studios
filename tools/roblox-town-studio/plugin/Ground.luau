-- Reads and writes Studio's terrain in the square a town stands in. at: where the middle of that square is, { x, y, z }; y is the town's height 0.
local L = require(script.Parent.Lists)
local Land = require(script.Parent.Land)
local Ground = {}
local terrain = workspace.Terrain
local CELL, N, HALF = 4, Land.N, 224
local CHANNELS = { "SolidMaterialIndex", "SolidOccupancy", "LiquidOccupancy" }
local M = Enum.Material

local function region(x, y, z, w, h, d) -- in voxels
	local from = Vector3.new(x, y, z) * CELL
	return Region3.new(from, from + Vector3.new(w, h, d) * CELL)
end

-- The land that is there: column heights with the town's 0 taken off, and that 0. Water keeps the town out of it.
function Ground.read(x: number, z: number, pause: (number) -> ()): ({ number }, number)
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances, params.IgnoreWater = Enum.RaycastFilterType.Include, { terrain }, true
	local wet = RaycastParams.new()
	wet.FilterType, wet.FilterDescendantsInstances, wet.IgnoreWater = Enum.RaycastFilterType.Include, { terrain }, false
	local H, low, water, missing = table.create(N * N), math.huge, -math.huge, 0
	for j = 0, N - 1 do
		pause(j / N)
		for i = 0, N - 1 do
			local from, down = Vector3.new(x - HALF + i * CELL + 2, 8000, z - HALF + j * CELL + 2), Vector3.new(0, -16000, 0)
			local hit, first = workspace:Raycast(from, down, params), workspace:Raycast(from, down, wet)
			if hit then
				H[j * N + i + 1] = hit.Position.Y
				low = math.min(low, hit.Position.Y)
			else
				H[j * N + i + 1] = -math.huge
				missing += 1
			end
			if first and first.Material == M.Water then
				water = math.max(water, first.Position.Y)
			end
		end
	end
	if missing > N * N / 2 then
		error("There is hardly any land here. Pick another place, or choose Town Studio's own land.", 0)
	end
	local base = if water > -math.huge then water + 2 else low - 4 -- the town's water level is 2 under its 0
	for k, h in H do
		H[k] = math.max(h, low - 8) - base
	end
	return H, base
end

-- Which columns the town changes
function Ground.changed(old: { number }, new: { number }): { boolean }
	local out = table.create(#new)
	for k, h in new do
		out[k] = math.abs(h - old[k]) > 0.3
	end
	return out
end

-- From which to which voxel the town changes the land. old: the heights of the land that is there, or nil when all of it makes way.
function Ground.span(at: any, old: { number }?, new: { number }): (number, number)
	local low, high = math.huge, -math.huge
	if old then
		local changed = Ground.changed(old, new)
		for k, h in new do
			if changed[k] then
				low, high = math.min(low, h, old[k]), math.max(high, h, old[k])
			end
		end
		low, high = low + at.y, high + at.y
	else
		local params = RaycastParams.new()
		params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { terrain }
		low, high = at.y - 8, at.y - 2
		for k, h in new do
			local i, j = (k - 1) % N, (k - 1) // N
			local hit = workspace:Raycast(Vector3.new(at.x - HALF + i * CELL + 2, 8000, at.z - HALF + j * CELL + 2), Vector3.new(0, -16000, 0), params)
			local there = if hit then hit.Position.Y else h + at.y
			low, high = math.min(low, h + at.y, there), math.max(high, h + at.y, there)
		end
	end
	return math.floor(low / CELL) - 4, math.ceil(high / CELL) + 3
end

-- The land between those voxels as it is now, to put it back later
function Ground.keep(at: any, y0: number, y1: number): Instance
	local x0, z0 = (at.x - HALF) / CELL, (at.z - HALF) / CELL
	local held = terrain:CopyRegion(Region3int16.new(Vector3int16.new(x0, y0, z0), Vector3int16.new(x0 + N - 1, y1 - 1, z0 + N - 1)))
	held.Name = "Before"
	held:SetAttribute("Corner", Vector3.new(x0, y0, z0))
	return held
end
function Ground.restore(held: any)
	local c = held:GetAttribute("Corner")
	terrain:PasteRegion(held, Vector3int16.new(c.X, c.Y, c.Z), true)
end

-- Raises and lowers the land that is there, in the ground it already has
function Ground.shape(at: any, old: { number }, new: { number })
	local changed, B = Ground.changed(old, new), 16
	local x0, z0 = (at.x - HALF) / CELL, (at.z - HALF) / CELL
	for bx = 0, N - 1, B do
		for bz = 0, N - 1, B do
			local low, high = math.huge, -math.huge
			for j = bz, bz + B - 1 do
				for i = bx, bx + B - 1 do
					local k = j * N + i + 1
					if changed[k] then
						low, high = math.min(low, old[k], new[k]), math.max(high, old[k], new[k])
					end
				end
			end
			if high < low then
				continue
			end
			local y0 = math.floor((low + at.y) / CELL) - 2
			local tall = math.ceil((high + at.y) / CELL) + 2 - y0
			local box = region(x0 + bx, y0, z0 + bz, B, tall, B)
			local was = terrain:ReadVoxelChannels(box, CELL, CHANNELS)
			local slots, solid, liquid = was.SolidMaterialIndex, was.SolidOccupancy, was.LiquidOccupancy
			for i = 1, B do
				for j = 1, B do
					local k = (bz + j - 1) * N + bx + i
					if not changed[k] then
						continue
					end
					local h, top = new[k] + at.y, 0
					for y = tall, 1, -1 do
						if solid[i][y][j] > 0 then
							top = slots[i][y][j]
							break
						end
					end
					for y = 1, tall do
						local want = math.clamp((h - (y0 + y - 1) * CELL) / CELL, 0, 1)
						if new[k] < old[k] then
							solid[i][y][j] = math.min(solid[i][y][j], want)
						elseif want > solid[i][y][j] and top ~= 0 and (y0 + y) * CELL > old[k] + at.y - CELL then -- caves further down stay
							slots[i][y][j], solid[i][y][j], liquid[i][y][j] = top, want, 0
						end
						if solid[i][y][j] == 0 then
							slots[i][y][j] = 0
						end
					end
				end
			end
			terrain:WriteVoxelChannels(box, CELL, { SolidMaterialIndex = slots, SolidOccupancy = solid, LiquidOccupancy = liquid })
		end
	end
end

-- Puts Town Studio's own land in the square, in place of everything that was there
function Ground.fill(at: any, plan: any, new: { number }, y0: number, y1: number)
	local S = L.town
	local B, level = 16, S.WATER + at.y
	local x0, z0 = (at.x - HALF) / CELL, (at.z - HALF) / CELL
	local grass = if plan.q.theme == "tree" then M.LeafyGrass else M.Grass
	for bx = 0, N - 1, B do
		for bz = 0, N - 1, B do
			local high = level
			for j = bz, bz + B - 1 do
				for i = bx, bx + B - 1 do
					high = math.max(high, new[j * N + i + 1] + at.y)
				end
			end
			local tall = math.ceil(high / CELL) + 1 - y0
			terrain:FillRegion(region(x0 + bx, y0, z0 + bz, B, y1 - y0, B), CELL, M.Air)
			local slots, solid, liquid = {}, {}, {}
			for i = 1, B do
				slots[i], solid[i], liquid[i] = {}, {}, {}
				for y = 1, tall do
					slots[i][y], solid[i][y], liquid[i][y] = table.create(B, M.Air), table.create(B, 0), table.create(B, 0)
				end
				for j = 1, B do
					local a, b = bx + i - 1, bz + j - 1
					local k = b * N + a + 1
					local h = new[k]
					local slope = math.max(math.abs(new[b * N + math.min(N - 1, a + 1) + 1] - new[b * N + math.max(0, a - 1) + 1]), math.abs(new[math.min(N - 1, b + 1) * N + a + 1] - new[math.max(0, b - 1) * N + a + 1])) / 8
					local paved = plan.PD[(b * 2 + 1) * S.GN + a * 2 + 2] < -1
					local top = if paved then M.Ground elseif h < S.WATER + 2 then M.Sand elseif slope > 1.3 then M.Rock elseif slope > 1 then M.Ground else grass
					for y = 1, tall do
						local bottom = (y0 + y - 1) * CELL
						local full = math.clamp((h + at.y - bottom) / CELL, 0, 1)
						if full > 0 then
							solid[i][y][j] = full
							slots[i][y][j] = if h + at.y - bottom > 12 then M.Rock else top
						end
						if full < 1 and h < S.WATER then
							liquid[i][y][j] = math.clamp((level - bottom) / CELL, 0, 1)
						end
					end
				end
			end
			terrain:WriteVoxelChannels(region(x0 + bx, y0, z0 + bz, B, tall, B), CELL, { SolidMaterial = slots, SolidOccupancy = solid, LiquidOccupancy = liquid })
		end
	end
end

return Ground
