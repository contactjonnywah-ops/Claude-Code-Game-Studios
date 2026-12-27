--!native
--!optimize 2
--[[
	Turns the grown rocks into meshes with one picture each: whole, or in the pieces they break into. Shared by the plugin and the game.
	Every solid of stone has its own place in the picture (a chart), which Paint.luau fills in. Ore, bones, gold and the insides of
	pieces take their colours from eight strips at the bottom, because Roblox shows no corner colours under a SurfaceAppearance.
]]
local L = require(script.Parent.Lists)
require(script.Parent.core)
local S = L.town -- the translated generator
local Shapes = { S = S, L = L }
Shapes.VERSION = 1 -- raise this when a chart or strip moves: pictures that were uploaded before no longer fit then
Shapes.SIZE = 1024 -- the picture that the places below are counted in
local SIZE, GAP = Shapes.SIZE, 6
local STRIP, WIDE, FOOT = 12, SIZE / 4, 24 -- how high and wide a strip is, and what all of them take at the bottom
local MOST = 19500 -- triangles in one mesh; Roblox takes 20,000

---------------------------------------------------------------- Strips

local function hex(text: string): Vector3
	local c = Color3.fromHex(text)
	return Vector3.new(c.R, c.G, c.B)
end
-- { from, to, polish, glow at the start, glow at the end }, in the order of their places
function Shapes.strips(d: any): { any }
	local ore, deep, trim = hex(d.ore), hex(d.deep), hex(d.trim)
	local clear = d.ores == "crystals" or d.ores == "shards" or d.ores == "drops"
	return {
		{ deep, ore, if clear then 0.95 elseif d.ores == "runes" then 0.8 else 0.55, 0.35 * d.glow, d.glow },
		{ ore, ore:Lerp(trim, 0.7), 0.95, d.glow, d.glow },
		{ deep, trim, 0.13, 0, 0 },
		{ trim * 0.55, trim, 0.65, 0.05, 0.05 },
		{ trim, trim * 2, 0.3, 0, 0 },
		{ deep * 0.35, deep * 0.35, 0, 0, 0 },
		{ trim:Lerp(ore, 0.45), trim:Lerp(ore, 0.45), 0.8, 0.12, 0.12 },
		{ hex(d.dark), hex(d.inside), d.gloss, 0, 0 },
	}
end
-- Where strip i is in the picture: left, top, width and height of the part that is safe to use
function Shapes.strip(i: number): (number, number, number, number)
	return ((i - 1) % 4) * WIDE, SIZE - FOOT + ((i - 1) // 4) * STRIP, WIDE, STRIP
end

---------------------------------------------------------------- Charts

-- Gives each solid of stone its place in the picture. Its corners get two more numbers: across and down, 0 to 1.
local function unwrap(g)
	local charts = {} -- { w, h in studs, square, spots = { { corner, x, y in studs, is it the far half } } }
	for _, s in g.solids do
		local m = s.mesh
		if s.gem or s.clear then
			continue
		end
		if s.cutOf then -- flat cuts: each plane as it is
			local planes = {}
			for _, q in m.v do
				local key = `{math.round(q[4] * 200)} {math.round(q[5] * 200)} {math.round(q[6] * 200)}`
				local c = planes[key]
				if not c then
					local n = { q[4], q[5], q[6] }
					local t = S.side(n)
					c = { t = t, b = S.cross(n, t), x = math.huge, y = math.huge, X = -math.huge, Y = -math.huge, spots = {} }
					planes[key] = c
					table.insert(charts, c)
				end
				local x, y = S.dot(q, c.t), S.dot(q, c.b)
				c.x, c.y, c.X, c.Y = math.min(c.x, x), math.min(c.y, y), math.max(c.X, x), math.max(c.Y, y)
				table.insert(c.spots, { q, x, y })
			end
			continue
		end
		-- a ball of twenty large triangles, two of them in each square
		local n, area = s.n, 0
		for i = 1, #m.i, 3 do
			local a = S.cross(S.add(m.v[m.i[i + 1] + 1], m.v[m.i[i] + 1], -1), S.add(m.v[m.i[i + 2] + 1], m.v[m.i[i] + 1], -1))
			area += S.hypot(a[1], a[2], a[3]) / 2
		end
		local side = math.sqrt(area / 10)
		local v, t, at, chart = {}, {}, 0, nil
		for face = 0, 19 do
			L.pulse()
			if face % 2 == 0 then
				chart = { x = 0, y = 0, X = side, Y = side, square = true, spots = {} }
				table.insert(charts, chart)
			end
			local known = {}
			local function corner(a, b)
				at += 1
				local key, q = a * (n + 1) + b, m.i[at] + 1
				if not known[key] then
					local copy = table.clone(m.v[q])
					table.insert(v, copy)
					table.insert(chart.spots, { copy, a / n * side, b / n * side, face % 2 == 1 })
					known[key] = #v - 1
				end
				table.insert(t, known[key])
			end
			for a = 0, n - 1 do -- in the order that ball() of the generator makes them
				for b = 0, n - a - 1 do
					corner(a, b)
					corner(a + 1, b)
					corner(a, b + 1)
					if b < n - a - 1 then
						corner(a + 1, b)
						corner(a + 1, b + 1)
						corner(a, b + 1)
					end
				end
			end
		end
		m.v, m.i = v, t
	end
	-- the largest scale at which all charts fit, row by row
	for i, c in charts do
		c.i, c.w, c.h = i, c.X - c.x, c.Y - c.y
	end
	table.sort(charts, function(a, b)
		return if a.h == b.h then a.i < b.i else a.h > b.h
	end)
	local function fit(k: number): boolean
		local x, y, row = GAP, GAP, 0
		for _, c in charts do
			local w, h = math.ceil(c.w * k) + GAP * (if c.square then 2 else 1), math.ceil(c.h * k) + GAP * (if c.square then 2 else 1)
			if x + w > SIZE then
				x, y, row = GAP, y + row, 0
			end
			if x + w > SIZE or y + h > SIZE - FOOT then
				return false
			end
			c.px, c.py = x, y
			x += w
			row = math.max(row, h)
		end
		return true
	end
	local low, high = 0, 400
	for _ = 1, 14 do
		local k = (low + high) / 2
		if fit(k) then
			low = k
		else
			high = k
		end
	end
	fit(low)
	for _, c in charts do
		for _, e in c.spots do
			local x, y = (e[2] - c.x) * low, (e[3] - c.y) * low
			if e[4] then -- the second triangle of a square, turned round and a gap away from the first
				x, y = c.w * low + GAP - x, c.h * low + GAP - y
			end
			e[1][14], e[1][15] = (c.px + x) / SIZE, (c.py + y) / SIZE
		end
	end
end

---------------------------------------------------------------- Meshes

-- Adds a shape to a sheet, with the strip that fits best for what has no chart
local function add(sheet, m, strips)
	local corners, tris, known = sheet.corners, sheet.tris, {}
	for i = 1, #m.i, 3 do
		L.pulse()
		local list = { m.i[i] + 1, m.i[i + 1] + 1, m.i[i + 2] + 1 }
		local a, b, c = m.v[list[1]], m.v[list[2]], m.v[list[3]]
		local ux, uy, uz, wx, wy, wz = b[1] - a[1], b[2] - a[2], b[3] - a[3], c[1] - a[1], c[2] - a[2], c[3] - a[3]
		local nx, ny, nz = uy * wz - uz * wy, uz * wx - ux * wz, ux * wy - uy * wx
		if nx * nx + ny * ny + nz * nz < 1e-14 then
			continue -- no surface at all
		end
		local strip, best = 1, math.huge
		if not a[14] then
			for k, e in strips do
				local off, way = 0, e[2] - e[1]
				local long = way:Dot(way)
				for _, q in { a, b, c } do
					local p = Vector3.new(q[7], q[8], q[9]) - e[1]
					local d = p - way * (if long > 0 then math.clamp(p:Dot(way) / long, 0, 1) else 0)
					off += d:Dot(d)
				end
				if off < best - 1e-9 then
					strip, best = k, off
				end
			end
		end
		for k, q in { a, b, c } do
			local key = list[k] * 8 + strip - 1
			local place = known[key]
			if not place then
				local x, y = q[14], q[15]
				if not x then
					local e = strips[strip]
					local way = e[2] - e[1]
					local long = way:Dot(way)
					local t = if long > 0 then math.clamp((Vector3.new(q[7], q[8], q[9]) - e[1]):Dot(way) / long, 0, 1) else 0.5
					local left, top, wide, high = Shapes.strip(strip)
					x, y = (left + 8 + t * (wide - 16)) / SIZE, (top + high / 2) / SIZE
				end
				place = #corners + 1
				corners[place] = { q[1], q[2], q[3], q[4], q[5], q[6], x, y, 1, 1, 1 }
				known[key] = place
			end
			table.insert(tris, place)
		end
	end
end
local function deep(v: number, base: number): number -- light sinks into it
	return math.clamp(0.9 * math.max(v, 0) ^ 1.25 / math.max(base, 0.05), 0, 1)
end
-- Resin and other clear things: a part of its own, coloured at its corners
local function addClear(sheet, m, ore: Vector3)
	local from = #sheet.corners
	for _, q in m.v do
		table.insert(sheet.corners, { q[1], q[2], q[3], q[4], q[5], q[6], 0, 0, deep(q[7], ore.X), deep(q[8], ore.Y), deep(q[9], ore.Z) })
	end
	for _, i in m.i do
		table.insert(sheet.tris, from + i + 1)
	end
end
local function paper()
	return { corners = {}, tris = {} }
end
local function resin(m): boolean -- the resin that sits on a stone
	return m.v[1][11] < -1.5
end

-- Grows a rock that fits into one mesh, with a place in the picture for each of its corners
function Shapes.grow(design: any): any
	local d = design
	while true do
		local g = S.grow(d)
		local count = 0
		for _, s in g.solids do
			count += if s.clear then 0 else #s.mesh.i / 3
		end
		for _, m in g.ores do
			count += if resin(m) then 0 else #m.i / 3
		end
		if count <= MOST or d.detail <= 0.5 then
			unwrap(g)
			return g
		end
		d = table.clone(d)
		d.detail = math.max(0.5, d.detail * math.clamp(math.sqrt(MOST / count) * 0.97, 0.4, 0.95)) -- twice as fine is four times as many
	end
end

-- The box around a sheet: its middle and size
function Shapes.box(sheet): (Vector3, Vector3)
	local low, high = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	for _, c in sheet.corners do
		for k = 1, 3 do
			low[k], high[k] = math.min(low[k], c[k]), math.max(high[k], c[k])
		end
	end
	return Vector3.new(low[1] + high[1], low[2] + high[2], low[3] + high[3]) / 2, Vector3.new(high[1] - low[1], high[2] - low[2], high[3] - low[3])
end

-- A standing rock: the stone with what sits in it, and what light goes through (or nil)
function Shapes.whole(g: any): (any, any)
	local stone, clear, strips, ore = paper(), paper(), Shapes.strips(g.d), hex(g.d.ore)
	for _, s in g.solids do
		if s.clear then
			addClear(clear, s.mesh, ore)
		else
			add(stone, s.mesh, strips)
		end
	end
	for _, m in g.ores do
		local sheet = if resin(m) then clear else stone
		if #sheet.tris / 3 + #m.i / 3 > MOST then
			continue -- shortcut: with every slider at its most the last ores are left out; use a second mesh if anyone misses them
		elseif sheet == clear then
			addClear(clear, m, ore)
		else
			add(stone, m, strips)
		end
	end
	return stone, if #clear.tris > 0 then clear else nil
end

-- The pieces a rock breaks into: { { sheet, clear, piece } }, the ones that go last first. Resin on a piece is drawn like polished ore.
function Shapes.pieces(g: any, list: { any }): { any }
	local out, strips, ore = {}, Shapes.strips(g.d), hex(g.d.ore)
	for _, p in list do
		local sheet, clear = paper(), p.s.clear == true
		if clear then
			addClear(sheet, p.m, ore)
		else
			add(sheet, p.m, strips)
			for _, k in p.ores do
				if #sheet.tris / 3 + #g.ores[k + 1].i / 3 <= MOST then
					add(sheet, g.ores[k + 1], strips)
				end
			end
		end
		if #sheet.tris > 0 then
			-- from the top and the outside inwards; the small stones at its foot stay to the end
			table.insert(out, { sheet = sheet, clear = clear, piece = p, late = if p.s.small then -100 + p.c[2] else p.c[2] + 0.35 * S.hypot(p.c[1], p.c[3]) })
		end
	end
	table.sort(out, function(a, b)
		return a.late < b.late
	end)
	return out
end

---------------------------------------------------------------- Designs

-- Only known values, inside their limits: a design can come from anywhere
function Shapes.clean(o: any): any
	o = if type(o) == "table" then o else {}
	local function number(v, low, high)
		return if type(v) == "number" and v == v then math.clamp(v, low, high) else nil
	end
	local d = S.design(if S.ROCKS[o.kind] then o.kind else "rock", math.floor(number(o.seed, 1, 99999) or 1))
	for key, s in S.SLIDERS do
		d[key] = number(o[key], s[2], s[3]) or d[key]
	end
	for key in S.COLOURS do
		if type(o[key]) == "string" and string.match(o[key], "^#%x%x%x%x%x%x$") then
			d[key] = o[key]
		end
	end
	d.body = if S.BODIES[o.body] then o.body else d.body
	d.ores = if S.ORES[o.ores] then o.ores else d.ores
	return d
end

return Shapes
