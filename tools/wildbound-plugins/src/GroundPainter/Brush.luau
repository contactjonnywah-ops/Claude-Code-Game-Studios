--!native
--!optimize 2
-- One touch of a brush on a box of voxels. Changes the tables it is given and nothing else.
-- box = { slots, fill, water = [x][y][z] tables; w, h, d = size; x0, y0, z0 = first voxel }; all sizes and places are in voxels of 4 studs.
local Generator = require(script.Parent.Generator)
local Slots = require(script.Parent.Core.Slots)
local Brush = {}
local SKIN = 3 -- voxels deep that ground is painted, as the game's own path painter does
local STEEP = math.tan(math.rad(30))

local function pathLike(slot: number): boolean
	return slot == 4 or slot == 5 or slot == 17 or slot == 22 or slot == 33
end

-- How far the brush's edge wanders at a voxel, so an outline is never a circle or a grid
local function wander(x: number, y: number, z: number, radius: number): number
	return math.min(1.3, radius * 0.3) * (math.noise(x / 4.2, y / 4.2, z / 4.2) * 1.3 + math.noise(x / 1.6, y / 1.6, z / 1.6 + 8) * 0.7)
end
Brush.REACH = 3 -- voxels beyond the radius a box must have, for that edge and the looks around it

-- stroke = { slot, radius, rock = slot for steep ground or nil, green, stone = { [slot] = true } }; at = the middle.
-- Returns how many voxels changed, and whether a path was painted over.
function Brush.paint(box: any, stroke: any, ax: number, ay: number, az: number): (number, boolean)
	local slots, fill, w, h, d = box.slots, box.fill, box.w, box.h, box.d
	local changed, overPath, used = 0, false, false
	local skin = {} -- the painted depth of the land, near enough to check for rock
	local function solid(i, j, k): boolean -- outside the box counts as land
		return i < 1 or j < 1 or k < 1 or i > w or j > h or k > d or fill[i][j][k] > 0
	end
	local function set(i, j, k, slot)
		local old = slots[i][j][k]
		if old ~= slot then
			overPath = overPath or pathLike(old)
			slots[i][j][k] = slot
			changed += 1
		end
	end
	-- Height of the land beside a surface voxel, or nil if it drops more than two voxels
	local function beside(i, j, k): number?
		if i < 1 or k < 1 or i > w or k > d then
			return nil
		end
		for y = math.min(j + 3, h), math.max(j - 2, 1), -1 do
			if fill[i][y][k] > 0 then
				return y + math.min(fill[i][y][k], 1)
			end
		end
		return nil
	end
	local function steep(i, j, k): boolean
		if i == 1 or k == 1 or i == w or k == d then
			return false
		end
		local east, west, south, north = beside(i + 1, j, k), beside(i - 1, j, k), beside(i, j, k + 1), beside(i, j, k - 1)
		if not (east and west and south and north and beside(i + 1, j, k + 1) and beside(i + 1, j, k - 1) and beside(i - 1, j, k + 1) and beside(i - 1, j, k - 1)) then
			return true -- the last voxel before a drop
		end
		return ((east - west) / 2) ^ 2 + ((south - north) / 2) ^ 2 > STEEP * STEEP
	end
	local rock = if stroke.rock and stroke.rock ~= stroke.slot and not stroke.stone[stroke.slot] then stroke.rock else nil
	for i = 1, w do
		for k = 1, d do
			local under, isSteep = 99, false -- voxels below the open air above
			for j = h, 1, -1 do
				if fill[i][j][k] <= 0 then
					under = 0
				elseif under < 99 then
					under += 1
					if under == 1 then
						isSteep = rock ~= nil and steep(i, j, k)
					end
				end
				if fill[i][j][k] > 0 then
					local side = not (solid(i - 1, j, k) and solid(i + 1, j, k) and solid(i, j, k - 1) and solid(i, j, k + 1))
					local known = Slots[slots[i][j][k]]
					if (under <= SKIN or side or not solid(i, j - 1, k)) and not (known and known.cave) then
						table.insert(skin, { i, j, k })
						local x, y, z = box.x0 + i - 1, box.y0 + j - 1, box.z0 + k - 1
						local far = math.sqrt((x - ax) ^ 2 + (y - ay) ^ 2 + (z - az) ^ 2)
						if far + wander(x, y, z, stroke.radius) < stroke.radius then
							local bare = rock and (if under <= SKIN then isSteep else side)
							used = used or not bare
							set(i, j, k, if bare then rock else stroke.slot)
						end
					end
				end
			end
		end
	end

	-- Never more than one green within two voxels of rock
	local green, stone, reach, band, votes = stroke.green, stroke.stone, stroke.radius + 1.5, {}, {}
	if changed > 0 and (green[stroke.slot] or stone[stroke.slot]) then
		for _, v in skin do
			local i, j, k = v[1], v[2], v[3]
			local slot = slots[i][j][k]
			if green[slot] and (box.x0 + i - 1 - ax) ^ 2 + (box.y0 + j - 1 - ay) ^ 2 + (box.z0 + k - 1 - az) ^ 2 < reach * reach then
				local near = false
				for a = math.max(i - 2, 1), math.min(i + 2, w) do
					for b = math.max(j - 2, 1), math.min(j + 2, h) do
						for c = math.max(k - 2, 1), math.min(k + 2, d) do
							near = near or fill[a][b][c] > 0 and stone[slots[a][b][c]] == true
						end
					end
				end
				if near then
					table.insert(band, v)
					votes[slot] = (votes[slot] or 0) + 1
				end
			end
		end
		local best = if used and green[stroke.slot] then stroke.slot else nil
		if not best then
			for slot = 2, 63 do
				if votes[slot] and (not best or votes[slot] > votes[best]) then
					best = slot
				end
			end
		end
		for _, v in band do
			set(v[1], v[2], v[3], best)
		end
	end
	return changed, overPath
end

-- stroke = { tool = "raise", "lower", "flatten" or "smooth", radius, k = strength, y = height to flatten to }.
-- Water, and land touching it, stays as it is. Returns how many voxels changed, and whether water was in the way.
function Brush.shape(box: any, stroke: any, ax: number, ay: number, az: number): (number, boolean)
	local slots, fill, water, w, h, d = box.slots, box.fill, box.water, box.w, box.h, box.d
	local field = Generator.distances(fill, w, h, d)
	Generator.dab(Generator.volume(field, nil, box.x0, box.y0, box.z0, w, h, d), { tool = stroke.tool, r = stroke.radius, k = stroke.k, y = stroke.y }, ax, ay, az)
	local changed, kept = 0, false
	local function groundBy(i, j, k): number -- the slot new land takes: what it stands on, or else what it touches
		for step = 1, j - 1 do
			if slots[i][j - step][k] > 1 then
				if step > 3 then
					break
				end
				return slots[i][j - step][k]
			end
		end
		for _, side in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local slot = slots[i + side[1]][j][k + side[2]]
			if slot > 1 then
				return slot
			end
		end
		for y = j, 1, -1 do
			if slots[i][y][k] > 1 then
				return slots[i][y][k]
			end
		end
		return slots[i][math.min(j + 1, h)][k]
	end
	for j = 2, h - 1 do
		for i = 2, w - 1 do
			for k = 2, d - 1 do
				local was = fill[i][j][k]
				local now = math.clamp(buffer.readf32(field, ((j - 1) * d + k - 1) * w * 4 + (i - 1) * 4) + 0.5, 0, 1)
				if math.abs(now - was) > 0.004 then
					if water[i][j][k] > 0 or water[i][j + 1][k] > 0 or water[i][j - 1][k] > 0 or water[i + 1][j][k] > 0 or water[i - 1][j][k] > 0 or water[i][j][k + 1] > 0 or water[i][j][k - 1] > 0 then
						kept = true
					elseif now <= 0 then
						fill[i][j][k], slots[i][j][k] = 0, 0
						changed += 1
					else
						local slot = if was > 0 then slots[i][j][k] else groundBy(i, j, k)
						if slot > 1 then
							fill[i][j][k], slots[i][j][k] = now, slot
							changed += 1
						end
					end
				end
			end
		end
	end
	return changed, kept
end

return Brush
