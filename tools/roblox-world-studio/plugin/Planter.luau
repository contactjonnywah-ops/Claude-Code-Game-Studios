--!native
--!optimize 2
--[[
	Decides what grows where on any terrain. Uses no Roblox services: the caller passes in a function that looks down at the ground.

	Trees, bushes and rocks become single placements. Grass, flowers and other low plants become patches, packed into text by
	32-stud tiles, which Grass.luau shows around the camera.
]]
local Planter = {}

local Flora = require(script.Parent:WaitForChild("Flora"))
local TAU, TILE, CELL = math.pi * 2, 32, 4
local sin, cos, floor, max, min = math.sin, math.cos, math.floor, math.max, math.min
Planter.TILE = TILE

-- What a look at the ground can find
Planter.OTHER, Planter.SOFT, Planter.SAND = 0, 1, 2

-- Patches per 1,000 square studs at full amount, and how each patch differs from a single plant
local CLUMPS = {
	tall = { 14, 7, 2.6 }, wheat = { 16, 7, 2.6 }, reeds = { 9, 6, 2.2 },
	daisy = { 8, 5.5, 1.6 }, poppy = { 8, 5.5, 1.8 }, bell = { 7, 5, 1.7 }, lavender = { 9, 4.5, 1.6 },
	fern = { 12 }, broadleaf = { 10 }, mushroom = { 6 },
}

--[[
	Lists the meshes a project needs. types[name] = { label, group, per, patch, art, size }. Each entry:
	{ name, plant, change, index = place in the plant list, use = "lawn" | "tuft" | "edge" | "clump" | "single", per }
]]
function Planter.kinds(project, types)
	local list, lawn = {}, nil
	for _, plant in project.plants do
		if types[plant.type].group == "grass" then
			lawn = plant
			break
		end
	end
	local function add(use, name, plant, index, change, per)
		table.insert(list, { use = use, name = name, plant = plant, index = index, change = change, per = per })
	end
	for i, plant in project.plants do
		local t = types[plant.type]
		if t.group == "grass" and t.patch == 0 then
			-- fewer, wider blades than the browser draws, because every patch here is a part
			local thick = { width = 10, full = 8.5 * plant.full / plant.fine ^ 0.7, fine = 1.9 * plant.fine, seg = 2 }
			add("lawn", t.label, plant, i, thick)
			local small = table.clone(thick)
			small.width, small.full = 4.6, thick.full * 0.2
			add("tuft", `{t.label} tuft`, plant, i, small)
		elseif CLUMPS[plant.type] then
			local c = CLUMPS[plant.type]
			local change = if c[2] then { width = c[2] * plant.width, full = c[3] * plant.full * t.size.full } else nil
			if change and t.group == "grass" then
				change.fine, change.seg = 1.6 * plant.fine, 2
			end
			add("clump", t.label, plant, i, change, c[1])
		else
			if t.group == "rock" and lawn then -- rock tops match the lawn
				plant = table.clone(plant)
				plant.light, plant.dark = lawn.light, lawn.dark
				plant.tex = { rock = plant.tex.rock, blade = plant.tex.blade or lawn.tex.blade }
			end
			add("single", t.label, plant, i, nil)
		end
	end
	if lawn and project.global.edge > 0 then
		local plant = table.clone(lawn)
		plant.type, plant.height = "fringe", lawn.height * (0.4 + 0.6 * project.global.edge)
		add("edge", types.fringe.label, plant, 0, { width = 5, full = 5 * lawn.full / lawn.fine ^ 0.7, fine = 1.5 * lawn.fine, seg = 2 })
	end
	return list
end

local function pack(bytes, count)
	local out, k = table.create(count * 11 // 8), 0
	for i = 0, count - 1, 3 do
		local a = buffer.readu8(bytes, i)
		local b = if i + 1 < count then buffer.readu8(bytes, i + 1) else 0
		local c = if i + 2 < count then buffer.readu8(bytes, i + 2) else 0
		local v = a * 65536 + b * 256 + c
		k += 1
		out[k] = string.char(48 + v // 262144, 48 + v // 4096 % 64, 48 + v // 64 % 64, 48 + v % 64)
	end
	return table.concat(out)
end

--[[
	area = { x, z = lowest corner in studs, size, top = height to look down from }
	look(x, y, z, depth) looks straight down and returns the height it hits, the surface normal and what is there, or nil for
	nothing or water.
	Returns { singles = { { kind, x, y, z, turn, scale } }, tiles = { { x, z, y, data, count } }, patches }.
]]
function Planter.plan(project, types, kinds, area, look, pause)
	local SOFT, SAND = Planter.SOFT, Planter.SAND
	local seed, noise = project.seed, Flora.noise(project.seed * 131 + 77)
	local function drift(index, x, z)
		return noise(x / 26 + index * 7.3, index * 11.1, z / 26) * 0.7 + noise(x / 9, index * 5.7 + 60, z / 9) * 0.3
	end
	local x0, z0, size, top = area.x, area.z, area.size, area.top
	local cx, cz = x0 + size / 2, z0 + size / 2

	-- One look at every fourth stud
	local W = size // CELL + 1
	local heights, what = table.create(W * W, -1e4), table.create(W * W, 0)
	for j = 1, W - 2 do
		pause(0.3 * j / W)
		for i = 1, W - 2 do
			local y, normal, kind = look(x0 + i * CELL, top, z0 + j * CELL, 4000)
			if y then
				heights[j * W + i + 1] = y
				what[j * W + i + 1] = if normal.Y > 0.5 then kind else 0
			end
		end
	end
	local function heightAt(x, z)
		local u, v = (x - x0) / CELL, (z - z0) / CELL
		local i, j = max(0, min(W - 2, floor(u))), max(0, min(W - 2, floor(v)))
		u, v = u - i, v - j
		local k = j * W + i + 1
		return (heights[k] * (1 - u) + heights[k + 1] * u) * (1 - v) + (heights[k + W] * (1 - u) + heights[k + W + 1] * u) * v
	end

	-- Rocks, then trees, then bushes, keeping clear of each other
	local singles, solids, stones = {}, {}, {}
	local SOLID = 64 -- spots are kept in squares of this size, so only near ones are compared
	local function near(list, x, z, R)
		for a = floor((x - 40) / SOLID), floor((x + 40) / SOLID) do
			for b = floor((z - 40) / SOLID), floor((z + 40) / SOLID) do
				for _, s in list[a * 4096 + b] or {} do
					if (s[1] - x) ^ 2 + (s[2] - z) ^ 2 < (s[3] + R) ^ 2 then
						return true
					end
				end
			end
		end
		return false
	end
	local function keep(list, x, z, R)
		local key = floor(x / SOLID) * 4096 + floor(z / SOLID)
		list[key] = list[key] or {}
		table.insert(list[key], { x, z, R })
	end
	for _, group in { "rock", "tree", "bush" } do
		for k, kind in kinds do
			local plant, t = kind.plant, types[kind.plant.type]
			if kind.use ~= "single" or t.group ~= group or plant.amount <= 0 then
				continue
			end
			local r, stone, index = Flora.rng(seed * 131 + (kind.index - 1) * 977 + 3), group == "rock", kind.index - 1
			local gap = 1 / math.sqrt(t.per * plant.amount / 1000)
			local n = floor(size / gap)
			for i = 0, n * n - 1 do
				if i % 200 == 0 then
					pause(0.35)
				end
				local x = cx - size / 2 + (i % n + 0.5 + (r() - 0.5) * 0.96) * gap
				local z = cz - size / 2 + (i // n + 0.5 + (r() - 0.5) * 0.96) * gap
				local turn, s = r() * TAU, if stone then 0.65 + 0.6 * r() ^ 1.5 else 0.72 + 0.5 * r()
				local R = t.size.width * plant.width * s * (if stone then 0.46 elseif group == "tree" then 0.3 else 0.4)
				if max(math.abs(x - cx), math.abs(z - cz)) > size / 2 - 10 - R or drift(index, x, z) < t.patch * (if stone then 1.15 else 0.8) then
					continue
				end
				local y, normal, ground = look(x, top, z, 4000)
				if not y or normal.Y < (if stone then 0.8 elseif group == "tree" then 0.86 else 0.75) then
					continue
				end
				if ground ~= SOFT and not (ground == SAND and plant.type == "palm") and not (stone and ground == Planter.OTHER) then
					continue
				end
				if near(solids, x, z, R) then
					continue
				end
				local low, high = y, y
				for a = 0, 5 do -- no rock or trunk half off a ledge
					local h = heightAt(x + cos(a * 1.047) * R * (if stone then 0.8 else 0.25), z + sin(a * 1.047) * R * (if stone then 0.8 else 0.25))
					low, high = min(low, h), max(high, h)
				end
				if high - low > (if stone then t.size.height * plant.height * s * 0.45 else 4) then
					continue
				end
				keep(solids, x, z, R)
				if stone then
					keep(stones, x, z, R)
				end
				table.insert(singles, { kind = k, x = x, y = low - (if stone then 0.5 else 0.2), z = z, turn = turn, scale = s })
			end
		end
	end

	-- Low plants, tile by tile
	local across, tiles, patches = size // TILE, {}, 0
	local bins = table.create(across * across)
	local function put(kind, x, y, z, turn, normal)
		local i, j = floor((x - x0) / TILE), floor((z - z0) / TILE)
		if i >= 0 and j >= 0 and i < across and j < across then
			local key = j * across + i + 1
			bins[key] = bins[key] or {}
			table.insert(bins[key], { kind, x, y, z, turn, normal })
		end
	end
	local UP = vector.create(0, 1, 0)
	for k, kind in kinds do
		local plant, index = kind.plant, kind.index - 1
		if kind.use == "lawn" then
			local r = Flora.rng(seed * 131 + index * 977 + 11)
			local n = size // 8
			for i = 0, n * n - 1 do
				if i % 100 == 0 then
					pause(0.4 + 0.4 * i / (n * n))
				end
				local x, z = x0 + (i % n + 0.5) * 8 + (r() - 0.5) * 2.4, z0 + (i // n + 0.5) * 8 + (r() - 0.5) * 2.4
				if r() > plant.amount * 1.1 or near(stones, x, z, -4) then
					continue
				end
				local from = top
				for _ = 1, 3 do -- the ground may have caves or arches: also look below the first surface
					local y, normal, ground = look(x, from, z, 4000)
					if not y or y > from - 0.01 then
						break
					end
					local flat = ground == SOFT and normal.Y > 0.6
					for c = 0, 3 do
						if flat then
							local a, b = (c % 2 * 2 - 1) * 3.4, (c // 2 * 2 - 1) * 3.4
							local h, _, g = look(x + a, y + 6, z + b, 14)
							flat = h ~= nil and g == SOFT and math.abs(h - (y - (normal.X * a + normal.Z * b) / normal.Y)) < 1.1
						end
					end
					if flat then
						put(k, x, y, z, r() * TAU, normal)
					else -- broken ground: four small tufts, each where grass can stand
						for c = 0, 3 do
							local a, b = (c % 2 * 2 - 1) * 2 + (r() - 0.5) * 1.6, (c // 2 * 2 - 1) * 2 + (r() - 0.5) * 1.6
							local h, m, g = look(x + a, y + 8, z + b, 20)
							if h and g == SOFT and m.Y > 0.35 then
								put(k + 1, x + a, h, z + b, r() * TAU, m)
							end
						end
					end
					from = y - 6
				end
			end
		elseif kind.use == "clump" and plant.amount > 0 then
			local r, t = Flora.rng(seed * 131 + index * 977 + 7), types[plant.type]
			pause(0.85)
			for i = 1, floor(kind.per * plant.amount * size * size / 1000) do
				if i % 200 == 0 then
					pause(0.85)
				end
				local x, z = x0 + 6 + r() * (size - 12), z0 + 6 + r() * (size - 12)
				local turn, pick = r() * TAU, r()
				if drift(index, x, z) + (pick - 0.5) * 0.12 < t.patch * (1.12 - 0.25 * plant.amount) or near(stones, x, z, 0) then
					continue
				end
				local y, normal, ground = look(x, top, z, 4000)
				if y and ground == SOFT and normal.Y > 0.65 then
					put(k, x, y, z, turn, normal)
				end
			end
		elseif kind.use == "edge" then
			local taken = {}
			for j = 2, W - 3 do
				pause(0.9 + 0.08 * j / W)
				for i = 2, W - 3 do
					local c = j * W + i + 1
					if what[c] ~= SOFT then
						continue
					end
					local h, dx, dz = heights[c], 0, 0
					for b = -1, 1 do
						for a = -1, 1 do
							local far = math.sqrt(a * a + b * b)
							local drop = if far > 0 then h - heights[c + b * W + a] else 0
							if drop > far * CELL * 1.1 then
								dx += a / far * min(drop, 12)
								dz += b / far * min(drop, 12)
							end
						end
					end
					local l = math.sqrt(dx * dx + dz * dz)
					if l < 4 then
						continue
					end
					dx, dz = dx / l, dz / l
					local x, z, y = x0 + i * CELL, z0 + j * CELL, h -- walk out to the last spot that is still turf
					local found = false
					for s = 0.75, 6.75, 0.75 do
						local ny, normal, ground = look(x0 + i * CELL + dx * s, y + 2, z0 + j * CELL + dz * s, 4)
						if not ny or ground ~= SOFT or normal.Y < 0.45 then
							found = true
							break
						end
						x, y, z = x0 + i * CELL + dx * s, ny, z0 + j * CELL + dz * s
					end
					local spot = floor(x / 2.6) * 100003 + floor(z / 2.6)
					if found and not taken[spot] and not near(stones, x, z, 0) then
						taken[spot] = true
						put(k, x + dx * 0.3, y - 0.05, z + dz * 0.3, math.atan2(dx, dz), UP)
					end
				end
			end
		end
	end
	for key, list in bins do
		local low, high = math.huge, -math.huge
		for _, q in list do
			low, high = min(low, q[3]), max(high, q[3])
		end
		local bytes = buffer.create(#list * 8)
		local tx, tz = x0 + (key - 1) % across * TILE, z0 + (key - 1) // across * TILE
		for i, q in list do
			local o = (i - 1) * 8
			buffer.writeu8(bytes, o, q[1])
			buffer.writeu8(bytes, o + 1, floor((q[2] - tx) * 8))
			buffer.writeu8(bytes, o + 2, floor((q[4] - tz) * 8))
			buffer.writeu16(bytes, o + 3, min(65535, math.round((q[3] - low) * 64)))
			buffer.writeu8(bytes, o + 5, floor(q[5] / TAU * 256) % 256)
			buffer.writei8(bytes, o + 6, math.round(q[6].X * 127))
			buffer.writei8(bytes, o + 7, math.round(q[6].Z * 127))
		end
		table.insert(tiles, { x = tx, z = tz, y = low, high = high, count = #list, data = pack(bytes, #list * 8) })
		patches += #list
	end
	return { singles = singles, tiles = tiles, patches = patches }
end

return Planter
