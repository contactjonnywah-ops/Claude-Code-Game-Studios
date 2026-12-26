--!native
--!optimize 2
-- The land as a grid of 4-stud cells: how high it is, its ground slot, whether it is under water, and where you can walk.
local Land = {}
Land.__index = Land
Land.WET, Land.REACHED, Land.RETURNS, Land.HOLE, Land.DECK = 1, 2, 4, 8, 16
local WET, REACHED, RETURNS, DECK = 1, 2, 4, 16
local SIDE, STEP, FINE = 16, 4, 8 -- cells along a block's side; the highest step you can walk or jump up; height steps in a stud
local terrain = workspace.Terrain

local function rays(water: boolean)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { terrain }
	params.IgnoreWater = not water
	return function(x: number, z: number): RaycastResult?
		return workspace:Raycast(Vector3.new(x, 1300, z), Vector3.new(0, -1400, 0), params)
	end
end
local toGround, toWater = rays(false), rays(true)
Land.toWater = toWater

-- blocks: { { i, k }, ... } squares of the zone map to read. lost: slots that shouldn't be anywhere. pause(done, of) lets Studio breathe.
function Land.read(map: any, blocks: { { number } }, lost: { [number]: string }, pause: (number, number) -> ())
	assert(map.CELL == SIDE * 4, "The zone map's squares aren't 64 studs any more. Map Doctor needs an update.")
	local i0, k0, i1, k1 = math.huge, math.huge, -math.huge, -math.huge
	for _, b in blocks do
		i0, k0, i1, k1 = math.min(i0, b[1]), math.min(k0, b[2]), math.max(i1, b[1]), math.max(k1, b[2])
	end
	local wide, deep = (i1 - i0 + 1) * SIDE, (k1 - k0 + 1) * SIDE
	local size = wide * deep
	local heights, slots, flags, bad = buffer.create(size * 2), buffer.create(size), buffer.create(size), buffer.create(size)
	local self = setmetatable({ x0 = map.X0 + i0 * map.CELL, z0 = map.Z0 + k0 * map.CELL, wide = wide, deep = deep, size = size,
		heights = heights, slots = slots, flags = flags, bad = bad, spans = {} }, Land) -- slots: 0 = no land or not read, 1 = land of no known slot
	for n, b in blocks do
		local left, back = (b[1] - i0) * SIDE, (b[2] - k0) * SIDE
		local x0, z0 = self.x0 + left * 4, self.z0 + back * 4
		local low, high, found = math.huge, -math.huge, {}
		for a = 1, SIDE do
			for c = 1, SIDE do
				local hit = toGround(x0 + a * 4 - 2, z0 + c * 4 - 2)
				if hit then
					local y = hit.Position.Y
					found[(a - 1) * SIDE + c] = y
					low, high = math.min(low, y), math.max(high, y)
				end
			end
		end
		if high >= low then
			local bottom, top = (low // 4 - 2) * 4, (high // 4 + 3) * 4
			local layers, wet = (top - bottom) / 4, false
			self.spans[back // SIDE * 4096 + left // SIDE] = { x = x0, z = z0, bottom = bottom, top = top } -- what was read of this block
			local voxels = terrain:ReadVoxelChannels(Region3.new(Vector3.new(x0, bottom, z0), Vector3.new(x0 + SIDE * 4, top, z0 + SIDE * 4)), 4, { "SolidMaterialIndex", "LiquidOccupancy" })
			local solid, liquid = voxels.SolidMaterialIndex, voxels.LiquidOccupancy
			for a = 1, SIDE do
				local plane, waters = solid[a], liquid[a]
				for y = 1, layers do
					local row, water = plane[y], waters[y]
					for c = 1, SIDE do
						if water[c] > 0 then
							wet = true
						end
						if lost[row[c]] then
							buffer.writeu8(bad, (back + c - 1) * wide + left + a - 1, row[c])
						end
					end
				end
				for c = 1, SIDE do
					local h = found[(a - 1) * SIDE + c]
					if h then
						local i, y = (back + c - 1) * wide + left + a - 1, math.min(layers, (h - bottom) // 4 + 1)
						local slot = plane[y][c]
						while slot < 2 and y > 1 do -- the surface shows a little above the top voxel
							y -= 1
							slot = plane[y][c]
						end
						buffer.writeu8(slots, i, math.max(slot, 1))
						buffer.writei16(heights, i * 2, math.round(h * FINE))
					end
				end
			end
			if wet then
				for a = 1, SIDE do
					for c = 1, SIDE do
						local h = found[(a - 1) * SIDE + c]
						local hit = h and toWater(x0 + a * 4 - 2, z0 + c * 4 - 2)
						if hit and hit.Material == Enum.Material.Water and hit.Position.Y - h > 3 then
							local i = (back + c - 1) * wide + left + a - 1
							buffer.writeu8(flags, i, WET)
							buffer.writei16(heights, i * 2, math.round(hit.Position.Y * FINE)) -- you swim at the top
						end
					end
				end
			end
		end
		pause(n, #blocks)
	end
	return self
end

function Land.cell(self: any, x: number, z: number): number?
	local a, c = (x - self.x0) // 4, (z - self.z0) // 4
	if a < 0 or c < 0 or a >= self.wide or c >= self.deep then
		return nil
	end
	local i = c * self.wide + a
	return if buffer.readu8(self.slots, i) > 0 then i else nil
end
function Land.at(self: any, i: number): Vector3
	return Vector3.new(self.x0 + i % self.wide * 4 + 2, self:height(i), self.z0 + i // self.wide * 4 + 2)
end
function Land.span(self: any, i: number): any
	return self.spans[i // self.wide // SIDE * 4096 + i % self.wide // SIDE]
end
function Land.height(self: any, i: number): number
	return buffer.readi16(self.heights, i * 2) / FINE
end
function Land.is(self: any, i: number, flag: number): boolean
	return bit32.btest(buffer.readu8(self.flags, i), flag)
end
function Land.set(self: any, i: number, flag: number)
	buffer.writeu8(self.flags, i, bit32.bor(buffer.readu8(self.flags, i), flag))
end
-- Calls visit(cell) for every cell of land within `radius` studs
function Land.around(self: any, x: number, z: number, radius: number, visit: (number) -> ())
	for px = x - radius, x + radius, 4 do
		for pz = z - radius, z + radius, 4 do
			local i = (px - x) ^ 2 + (pz - z) ^ 2 <= radius * radius and self:cell(px, pz)
			if i then
				visit(i)
			end
		end
	end
end

-- A bridge from { x, y, z } to { x, y, z }: you walk on it, not on the river bed
function Land.deck(self: any, a: { number }, b: { number }, half: number)
	local ax, az = b[1] - a[1], b[3] - a[3]
	local long = math.sqrt(ax * ax + az * az)
	local seen = {}
	for d = -3, long + 3, 2 do
		for s = -half, half, 2 do
			local i = self:cell(a[1] + (ax * d - az * s) / long, a[3] + (az * d + ax * s) / long)
			if i and not seen[i] then
				seen[i] = true
				local deck = a[2] + (b[2] - a[2]) * math.clamp(d / long, 0, 1)
				buffer.writei16(self.heights, i * 2, math.round(math.max(deck, self:height(i)) * FINE))
				buffer.writeu8(self.flags, i, DECK)
			end
		end
	end
end

-- The map's bridges and causeway
function Land.decks(self: any, map: any)
	for _, b in map.bridges do
		self:deck({ b[1], b[3], b[2] }, { b[4], b[6], b[5] }, 6)
	end
	local c = map.causeway
	self:deck({ c[1], math.max(c[3], 7), c[2] }, { c[4], math.max(c[6], 7), c[5] }, 7)
end

-- How the land lies within `radius` studs: the share steeper than `degrees`, and the share under water
function Land.lie(self: any, x: number, z: number, radius: number, degrees: number): (number, number)
	local wide, slots, heights, limit = self.wide, self.slots, self.heights, math.tan(math.rad(degrees)) ^ 2
	local cells, steep, wet = 0, 0, 0
	local function tall(i)
		return buffer.readi16(heights, i * 2)
	end
	self:around(x, z, radius, function(i)
		local a, row = i % wide, i // wide
		cells += 1
		if self:is(i, WET) then
			wet += 1
		elseif a > 0 and a < wide - 1 and row > 0 and row < self.deep - 1
			and buffer.readu8(slots, i - 1) > 0 and buffer.readu8(slots, i + 1) > 0 and buffer.readu8(slots, i - wide) > 0 and buffer.readu8(slots, i + wide) > 0
			and ((tall(i + 1) - tall(i - 1)) / 64) ^ 2 + ((tall(i + wide) - tall(i - wide)) / 64) ^ 2 > limit then
			steep += 1
		end
	end)
	return steep / math.max(cells, 1), wet / math.max(cells, 1)
end

-- After Land.walk: can you walk to somewhere within `radius` studs?
function Land.reachable(self: any, x: number, z: number, radius: number): boolean
	local yes = false
	self:around(x, z, radius, function(i)
		yes = yes or self:is(i, REACHED)
	end)
	return yes
end

-- Marks the cells you can walk to from the seeds (REACHED) and those you can walk back from (RETURNS)
function Land.walk(self: any, seeds: { number }, fromEdge: boolean, pause: (number, number) -> ())
	local wide, size, heights, slots, flags = self.wide, self.size, self.heights, self.slots, self.flags
	local queue = buffer.create(size * 4)
	for pass, flag in { REACHED, RETURNS } do
		local first, last = 0, 0
		local function add(i)
			local f = buffer.readu8(flags, i)
			if not bit32.btest(f, flag) then
				buffer.writeu8(flags, i, bit32.bor(f, flag))
				buffer.writeu32(queue, last * 4, i)
				last += 1
			end
		end
		for _, i in seeds do
			add(i)
		end
		if fromEdge then -- a part of the map: you may have walked in from anywhere round it
			for i = 0, size - 1 do
				if buffer.readu8(slots, i) > 0 then
					local a = i % wide
					if a == 0 or a == wide - 1 or i < wide or i >= size - wide or buffer.readu8(slots, i - 1) == 0 or buffer.readu8(slots, i + 1) == 0
						or buffer.readu8(slots, i - wide) == 0 or buffer.readu8(slots, i + wide) == 0 then
						add(i)
					end
				end
			end
		end
		while first < last do
			local i = buffer.readu32(queue, first * 4)
			first += 1
			local h, a, onDeck = buffer.readi16(heights, i * 2), i % wide, bit32.btest(buffer.readu8(flags, i), DECK)
			for side = 1, 4 do
				local n = if side == 1 then i - 1 elseif side == 2 then i + 1 elseif side == 3 then i - wide else i + wide
				if (side ~= 1 or a > 0) and (side ~= 2 or a < wide - 1) and n >= 0 and n < size and buffer.readu8(slots, n) > 0 then
					local f = buffer.readu8(flags, n)
					if not bit32.btest(f, flag) then
						local up = buffer.readi16(heights, n * 2) - h
						if pass == 2 then
							up = -up
						end
						if up <= (if onDeck or bit32.btest(f, DECK) then STEP * 2 else STEP) * FINE then -- (a bridge's ends are only roughly known)
							buffer.writeu8(flags, n, bit32.bor(f, flag))
							buffer.writeu32(queue, last * 4, n)
							last += 1
						end
					end
				end
			end
			if first % 20000 == 0 then
				pause((pass - 1) * size + first, size * 2)
			end
		end
	end
end

-- Joins touching cells with the same number in `marks` (which it empties). Calls found(number, how many cells, the one nearest the middle, all of them).
function Land.groups(self: any, marks: buffer, found: (number, number, number, { number }) -> (), pause: (number, number) -> ())
	local wide, size = self.wide, self.size
	for start = 0, size - 1 do
		local code = buffer.readu8(marks, start)
		if code > 0 then
			local cells, n, sx, sz = { start }, 1, 0, 0
			buffer.writeu8(marks, start, 0)
			while n <= #cells do
				local i = cells[n]
				n += 1
				local a, c = i % wide, i // wide
				sx, sz = sx + a, sz + c
				for p = math.max(a - 1, 0), math.min(a + 1, wide - 1) do
					for q = math.max(c - 1, 0), math.min(c + 1, self.deep - 1) do
						local j = q * wide + p
						if buffer.readu8(marks, j) == code then
							buffer.writeu8(marks, j, 0)
							table.insert(cells, j)
						end
					end
				end
				if n % 20000 == 0 then
					pause(start, size)
				end
			end
			sx, sz = sx / #cells, sz / #cells
			local best, near = start, math.huge
			for _, i in cells do
				local d = (i % wide - sx) ^ 2 + (i // wide - sz) ^ 2
				if d < near then
					best, near = i, d
				end
			end
			found(code, #cells, best, cells)
		end
		if start % 200000 == 0 then
			pause(start, size)
		end
	end
end

return Land
