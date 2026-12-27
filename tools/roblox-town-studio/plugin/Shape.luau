--!native
--!optimize 2
-- Turns one drawn thing (a Kit: corners and triangles sorted by surface) into meshes Roblox can take: at most 18,000 triangles each,
-- one picture for all surfaces, and what shines by itself apart. Nothing here touches the place.
local L = require(script.Parent.Lists)
local Shape = {}
local MOST = 18000
Shape.FLOATS = 15 -- numbers for each corner; Build Studio, which shares this file, has 19 and sets this and CELLS
-- Where each surface sits in the picture: column, row and width, in quarters. build.mjs paints it the same way.
Shape.CELLS = { wood = { 0, 0, 2 }, block = { 2, 0, 2 }, roof = { 0, 2, 2 }, stone = { 2, 2, 1 }, plaster = { 3, 2, 1 }, cobble = { 2, 3, 1 }, dirt = { 3, 3, 1 } }
Shape.EDGE = 1 / 30 -- of a cell: the surface goes on this far past its own edge
local WHITE = Shape.EDGE / 4 -- the first corner of the picture is left white, for things without a surface
local PATTERN = { block = true, cobble = true, tile = true, dirt = true } -- must run on from one piece to the next
local floor, ceil, min, max = math.floor, math.ceil, math.min, math.max

local function cellOf(name: string): any
	return Shape.CELLS[if name == "bark" then "wood" elseif name == "tile" or name == "thatch" then "roof" else name]
end

-- A shape of its own that is smaller than the picture is moved to where it needs no cuts
local function slides(v: { number }, t: { number }): { number }
	local FLOATS = Shape.FLOATS
	local runs, most = {}, -1
	for i = 1, #t, 3 do
		local a, b = min(t[i], t[i + 1], t[i + 2]), max(t[i], t[i + 1], t[i + 2])
		if a > most or #runs == 0 then
			table.insert(runs, { a, b })
		else
			while #runs > 1 and a < runs[#runs][1] do
				local last = table.remove(runs) :: any
				runs[#runs][2] = last[2]
			end
			runs[#runs][2] = max(runs[#runs][2], b)
		end
		most = max(most, b)
	end
	local out = table.create(#v // FLOATS * 2, 0)
	for _, run in runs do
		L.pulse()
		local a, b, c, d = math.huge, -math.huge, math.huge, -math.huge
		for q = run[1], run[2] do
			local x, y = v[q * FLOATS + 7], v[q * FLOATS + 8]
			a, b, c, d = min(a, x), max(b, x), min(c, y), max(d, y)
		end
		local sx, sy = if b - a <= 1 then a else 0, if d - c <= 1 then c else 0
		for q = run[1], run[2] do
			out[q * 2 + 1], out[q * 2 + 2] = sx, sy
		end
	end
	return out
end

-- The part of a flat outline on one side of a line across the picture. at: 7 or 8, the picture's x or y.
local function side(points: { any }, at: number, line: number, above: boolean): { any }
	local out = {}
	for i, a in points do
		local b = points[i % #points + 1]
		local da, db = if above then a[at] - line else line - a[at], if above then b[at] - line else line - b[at]
		if da >= 0 then
			table.insert(out, a)
		end
		if da * db < 0 then
			local t, c = da / (da - db), table.create(11)
			for k = 1, 11 do
				c[k] = a[k] + (b[k] - a[k]) * t
			end
			local n = math.sqrt(c[4] * c[4] + c[5] * c[5] + c[6] * c[6]) -- halfway between two directions is shorter than either
			if n > 1e-3 then
				c[4], c[5], c[6] = c[4] / n, c[5] / n, c[6] / n
			else
				c[4], c[5], c[6] = a[4], a[5], a[6]
			end
			table.insert(out, c)
		end
	end
	return out
end

type Soup = { corners: { any }, tris: { number } }

local function gather(kit: any, own: { [string]: any }): (Soup, Soup)
	local FLOATS = Shape.FLOATS
	local plain: Soup, glow: Soup = { corners = {}, tris = {} }, { corners = {}, tris = {} }
	for _, e in L.entries(kit.mats) do
		local name, v, t = e[1], e[2].v, e[2].i
		local cell = if name == "plain" then nil else cellOf(name)
		local slide = if cell and not PATTERN[name] then slides(v, t) else nil
		local size = if cell then cell[3] / 4 * (1 - 2 * Shape.EDGE) else 0
		local x0, y0 = if cell then cell[1] / 4 + cell[3] / 4 * Shape.EDGE else WHITE, if cell then cell[2] / 4 + cell[3] / 4 * Shape.EDGE else WHITE
		local known: { [number]: number } = {}
		local bare = own[name] ~= nil -- a picture of your own keeps its own colours
		local function read(q: number): { number }
			local o = q * FLOATS
			local ao = 0.5 + 0.5 * v[o + 9]
			return { v[o + 1], v[o + 2], v[o + 3], v[o + 4], v[o + 5], v[o + 6], if slide then v[o + 7] - slide[q * 2 + 1] else v[o + 7], if slide then v[o + 8] - slide[q * 2 + 2] else v[o + 8],
				if bare then ao else max(0, min(1, v[o + 11] * ao)), if bare then ao else max(0, min(1, v[o + 12] * ao)), if bare then ao else max(0, min(1, v[o + 13] * ao)) }
		end
		for i = 1, #t, 3 do
			L.pulse()
			local ia, ib, ic = t[i], t[i + 1], t[i + 2]
			local A, B, C = ia * FLOATS, ib * FLOATS, ic * FLOATS
			local ux, uy, uz, wx, wy, wz = v[B + 1] - v[A + 1], v[B + 2] - v[A + 2], v[B + 3] - v[A + 3], v[C + 1] - v[A + 1], v[C + 2] - v[A + 2], v[C + 3] - v[A + 3]
			local nx, ny, nz = uy * wz - uz * wy, uz * wx - ux * wz, ux * wy - uy * wx
			if nx * nx + ny * ny + nz * nz < 1e-9 then
				continue -- no surface at all
			end
			if nx * (v[A + 4] + v[B + 4] + v[C + 4]) + ny * (v[A + 5] + v[B + 5] + v[C + 5]) + nz * (v[A + 6] + v[B + 6] + v[C + 6]) < 0 then
				ib, ic = ic, ib -- the side that is lit is the side you see
			end
			local shines = v[A + 14] + v[B + 14] + v[C + 14] > 1.5
			local into = if shines then glow else plain
			local corners, tris = into.corners, into.tris
			local function add(c: { number }): number
				c[7], c[8] = x0 + c[7] * size, y0 + c[8] * size
				table.insert(corners, c)
				return #corners
			end
			if not cell then
				for _, q in { ia, ib, ic } do
					local key = if shines then -q - 1 else q
					if not known[key] then
						local c = read(q)
						c[7], c[8] = 0, 0
						known[key] = add(c)
					end
					table.insert(tris, known[key])
				end
				continue
			end
			local a, b, c = read(ia), read(ib), read(ic)
			local lx, hx, ly, hy = min(a[7], b[7], c[7]), max(a[7], b[7], c[7]), min(a[8], b[8], c[8]), max(a[8], b[8], c[8])
			local E = Shape.EDGE * 0.9
			local sx, sy = floor(lx + E), floor(ly + E)
			if hx <= sx + 1 + E and hy <= sy + 1 + E then
				for k, q in { ia, ib, ic } do
					local key = q + ((sx % 32) + (sy % 32) * 32 + (if shines then 1024 else 0)) * 1048576
					if not known[key] then
						local p = if k == 1 then a elseif k == 2 then b else c
						p[7] -= sx
						p[8] -= sy
						known[key] = add(p)
					end
					table.insert(tris, known[key])
				end
				continue
			end
			local whole = { a, b, c }
			for x = sx, if hx <= sx + 1 + E then sx else ceil(hx) - 1 do
				local strip = if hx <= sx + 1 + E then whole else side(side(whole, 7, x, true), 7, x + 1, false)
				for y = sy, if hy <= sy + 1 + E then sy else ceil(hy) - 1 do
					local piece = if hy <= sy + 1 + E then strip else side(side(strip, 8, y, true), 8, y + 1, false)
					if #piece < 3 then
						continue
					end
					local first, before = 0, 0
					for k, p in piece do
						local q = table.clone(p)
						q[7] -= x
						q[8] -= y
						local n = add(q)
						if k == 1 then
							first = n
						elseif k > 2 then
							table.insert(tris, first)
							table.insert(tris, before)
							table.insert(tris, n)
						end
						before = n
					end
				end
			end
		end
	end
	return plain, glow
end

-- Two meshes with the same key are the same, so they need only one upload
local function keyOf(chunk: any): string
	local a, b = 7, 11
	for _, c in chunk.corners do
		for k = 1, 11 do
			local n = floor(c[k] * 128 + 0.5)
			a, b = (a * 31 + n) % 1073741789, (b * 37 + n) % 1073741783
		end
	end
	for _, t in chunk.tris do
		a = (a * 31 + t) % 1073741789
	end
	return string.format("%08x%08x%x", a, b, #chunk.tris)
end

local function cut(soup: Soup, glow: boolean, out: { any })
	local corners, tris = soup.corners, soup.tris
	local function part(list: { number }) -- list: where each triangle starts
		if #list > MOST then
			local low, high = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
			for _, i in list do
				local c = corners[tris[i]]
				for k = 1, 3 do
					low[k], high[k] = min(low[k], c[k]), max(high[k], c[k])
				end
			end
			local at = 1
			for k = 2, 3 do
				if high[k] - low[k] > high[at] - low[at] then
					at = k
				end
			end
			local function middle(i)
				return corners[tris[i]][at] + corners[tris[i + 1]][at] + corners[tris[i + 2]][at]
			end
			local keys = {}
			for _, i in list do
				keys[i] = middle(i)
			end
			table.sort(list, function(a, b)
				return if keys[a] == keys[b] then a < b else keys[a] < keys[b]
			end)
			local n = ceil(#list / MOST) -- no more meshes than needed
			local half = (n // 2) * #list // n
			part(table.move(list, 1, half, 1, {}))
			part(table.move(list, half + 1, #list, 1, {}))
			return
		end
		local chunk, at = { corners = {}, tris = table.create(#list * 3), glow = glow }, {}
		for _, i in list do
			L.pulse()
			for k = i, i + 2 do
				local q = tris[k]
				if not at[q] then
					table.insert(chunk.corners, corners[q])
					at[q] = #chunk.corners
				end
				table.insert(chunk.tris, at[q])
			end
		end
		chunk.key = keyOf(chunk)
		table.insert(out, chunk)
	end
	local all = {}
	for i = 1, #tris, 3 do
		table.insert(all, i)
	end
	if #all > 0 then
		part(all)
	end
end

-- own: the surfaces that have a picture of your own. Returns { { corners = { { x, y, z, nx, ny, nz, u, v, r, g, b } }, tris = { corner numbers }, glow, key } }
function Shape.meshes(kit: any, own: { [string]: any }): { any }
	local plain, glow = gather(kit, own)
	local out = {}
	cut(plain, false, out)
	cut(glow, true, out)
	return out
end

return Shape
