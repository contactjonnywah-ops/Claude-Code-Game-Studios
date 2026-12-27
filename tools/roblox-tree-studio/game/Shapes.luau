--!native
--!optimize 2
-- Turns the drawn trees into meshes: whole, for a standing tree, or in the parts that move by themselves when it falls. Shared by the plugin and the game.
local L = require(script.Parent.Lists)
require(script.Parent.core)
local S = L.town -- the translated generator
local Shapes = { S = S, L = L }
local FLOATS = 19 -- numbers for each corner: see Mesh in ../index.html
local BARK, WOOD, LEAF = 0, 1, 2

-- How finely a tree is drawn: less so when it has very many leaves
local function detail(g): number
	return math.clamp(1.4 - #g.cards / 6000, 0.7, 1.2)
end
local function paper()
	return { corners = {}, tris = {} }
end
local function shade(v, q, kind)
	local ao, tone = v[q + 13], v[q + 14]
	if kind >= LEAF then
		return (0.66 + 0.34 * tone) * (0.5 + 0.5 * ao)
	end
	return 0.55 + 0.45 * ao
end

-- Sorts the triangles of a drawn mesh onto sheets. where(body, kind, rank) gives the sheet, or nil to leave a triangle out.
local function sort(mesh, where)
	local v, t, seen = mesh.v, mesh.i, {} -- seen: for each sheet, where it has the corners of this mesh
	for i = 1, #t, 3 do
		L.pulse()
		local a, b, c = t[i], t[i + 1], t[i + 2]
		local q = a * FLOATS
		local kind = v[q + 15]
		local wood = kind >= 0.5 and kind < 1.5 and v[b * FLOATS + 15] >= 0.5 and v[c * FLOATS + 15] >= 0.5
		local sheet = where(v[q + 9], if kind >= LEAF then LEAF elseif wood then WOOD else BARK, v[q + 12])
		if not sheet then
			continue
		end
		seen[sheet] = seen[sheet] or {}
		local at, known = {}, seen[sheet]
		for k, corner in { a, b, c } do
			local place = known[corner]
			if not place then
				q = corner * FLOATS
				local g = shade(v, q, kind)
				place = #sheet.corners + 1
				sheet.corners[place] = { v[q + 1], v[q + 2], v[q + 3], v[q + 4], v[q + 5], v[q + 6], v[q + 7], if kind >= LEAF then 1 - v[q + 8] else v[q + 8], g, g, g }
				known[corner] = place
			end
			at[k] = place
		end
		local A, B, C = sheet.corners[at[1]], sheet.corners[at[2]], sheet.corners[at[3]]
		local ux, uy, uz, wx, wy, wz = B[1] - A[1], B[2] - A[2], B[3] - A[3], C[1] - A[1], C[2] - A[2], C[3] - A[3]
		local nx, ny, nz = uy * wz - uz * wy, uz * wx - ux * wz, ux * wy - uy * wx
		if nx * nx + ny * ny + nz * nz < 1e-14 then
			continue -- no surface at all
		end
		-- bark and wood face outwards already; the lit side of a leaf is its front
		local back = kind >= LEAF and nx * (A[4] + B[4] + C[4]) + ny * (A[5] + B[5] + C[5]) + nz * (A[6] + B[6] + C[6]) < 0
		local n = #sheet.tris
		sheet.tris[n + 1], sheet.tris[n + 2], sheet.tris[n + 3] = at[1], at[if back then 3 else 2], at[if back then 2 else 3]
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

-- A standing tree: its wood and its leaves
function Shapes.whole(g): (any, any)
	local wood, leaves, fine = paper(), paper(), detail(g)
	local fall = S.Fall.new(g, S.LANDS.flat)
	local function bark(_, kind)
		return if kind == BARK then wood else nil -- the insides of the joints don't show
	end
	sort(S.trunkMesh(g, fall.pieces, fine), bark)
	sort(S.branchMesh(g, fine), bark)
	sort(S.leafMesh(g), function()
		return leaves
	end)
	return wood, leaves
end

-- The open ends of a branch part are closed with a blunt point, so that no gap shows when it bends
local function close(sheet)
	local corners, tris, spots, edges, count = sheet.corners, sheet.tris, {}, {}, 0
	local function spot(i) -- corners in one place count as one
		local c = corners[i]
		local key = `{math.round(c[1] * 2000)} {math.round(c[2] * 2000)} {math.round(c[3] * 2000)}`
		if not spots[key] then
			count += 1
			spots[key] = count
		end
		return spots[key]
	end
	for i = 1, #tris, 3 do
		L.pulse()
		for k = 0, 2 do
			local a, b = tris[i + k], tris[i + (k + 1) % 3]
			local p, q = spot(a), spot(b)
			if edges[q * 100000 + p] then
				edges[q * 100000 + p] = nil
			else
				edges[p * 100000 + q] = { a, b, p, q }
			end
		end
	end
	local after = {}
	for _, e in edges do
		after[e[3]] = e
	end
	local mid = Shapes.box(sheet)
	for first in after do
		local ring, at, x, y, z = {}, first, 0, 0, 0
		while after[at] and #ring < 64 do
			local e = after[at]
			after[at] = nil
			table.insert(ring, e)
			local c = corners[e[1]]
			x, y, z = x + c[1], y + c[2], z + c[3]
			at = e[4]
		end
		if #ring < 3 or at ~= first then
			continue
		end
		local c = Vector3.new(x, y, z) / #ring
		local r = Vector3.new(corners[ring[1][1]][1], corners[ring[1][1]][2], corners[ring[1][1]][3])
		local out = c - mid
		local way = if out.Magnitude > 0.001 then out.Unit else Vector3.yAxis
		local tip = c + way * (r - c).Magnitude * 0.7
		local old = corners[ring[1][1]]
		table.insert(corners, { tip.X, tip.Y, tip.Z, way.X, way.Y, way.Z, old[7], old[8], old[9], old[10], old[11] })
		for _, e in ring do
			table.insert(tris, e[2])
			table.insert(tris, e[1])
			table.insert(tris, #corners)
		end
	end
end

local LENGTHS = 5 -- the trunk comes apart in so many logs
--[[
	The tree in moving parts. low: how high up the trunk is cut.
	Returns { { sheet, body, kind = "bark" | "wood" | "leaf", log?, keep? }, ... } and the cuts: the first where it is felled, then between the logs from the bottom up.
	body: the number of the physics body. log: 0 for the stump, 1 to 5 up the trunk. keep: this part of the body's leaves goes when less than so much of them is left.
]]
function Shapes.parts(g, low: number): ({ any }, { any })
	local out, fine = {}, detail(g)
	local cuts = {}
	for k = 0, LENGTHS - 1 do
		local y = low + (g.top - low) * k / LENGTHS
		local marks = { { a = 0, deep = 0 } }
		if k == 0 then -- the axe has been all around it
			marks = {}
			for j = 1, 3 do
				marks[j] = { a = j * 2.1, deep = g.radius(y) * 0.55 }
			end
		end
		cuts[k + 1] = { y = y, n = 1, marks = marks, seed = 7 + k * 11, rough = if k == 0 then 1 else 0.25 }
	end
	for k = 0, LENGTHS do
		local bark, wood = paper(), paper()
		sort(S.trunkMesh(g, { { y0 = if k == 0 then -0.8 else cuts[k].y, y1 = if k == LENGTHS then g.top else cuts[k + 1].y, id = 1, notches = {}, base = cuts[k], ["end"] = cuts[k + 1] } }, fine), function(_, kind)
			return if kind == BARK then bark else wood
		end)
		for kind, sheet in { bark = bark, wood = wood } do
			if #sheet.tris > 0 then
				table.insert(out, { sheet = sheet, body = if k == 0 then 0 else 1, kind = kind, log = k })
			end
		end
	end
	local branches, leaves = {}, {}
	sort(S.branchMesh(g, fine), function(body, kind)
		if kind ~= BARK then
			return nil
		end
		branches[body] = branches[body] or paper()
		return branches[body]
	end)
	local many = {}
	for _, list in { g.cards, g.strands } do
		for _, c in list do
			many[c.id] = (many[c.id] or 0) + 1
		end
	end
	sort(S.leafMesh(g), function(body, _, rank)
		local half = if many[body] >= 8 and rank > 0.6 then 1 else 0 -- a large bunch thins out before it is gone
		leaves[body * 2 + half] = leaves[body * 2 + half] or paper()
		return leaves[body * 2 + half]
	end)
	for body, sheet in branches do
		if #sheet.tris > 0 then
			close(sheet)
			table.insert(out, { sheet = sheet, body = body, kind = "bark" })
		end
	end
	for key, sheet in leaves do
		if #sheet.tris > 0 then
			table.insert(out, { sheet = sheet, body = key // 2, kind = "leaf", keep = if key % 2 == 1 then 0.8 else 0.12 })
		end
	end
	return out, cuts
end

-- One loose leaf, a stud long: it lies flat with its tip forward. The picture has it to the right of the sprig.
function Shapes.leaf(): any
	local corners = {}
	for i, c in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		corners[i] = { c[1] / 2, 0, -c[2] / 2, 0, 1, 0, 0.505 + (c[1] * 0.5 + 0.5) * 0.24, 1 - (0.51 + (c[2] * 0.5 + 0.5) * 0.48), 1, 1, 1 }
	end
	return { corners = corners, tris = { 1, 2, 3, 1, 3, 4 } }
end

---------------------------------------------------------------- Designs

-- Only known values, inside their limits: a design can come from anywhere
function Shapes.clean(o: any): any
	o = if type(o) == "table" then o else {}
	local wood = if S.WOODS[o.wood] then o.wood else "hardwood"
	local function number(v, low, high)
		return if type(v) == "number" and v == v then math.clamp(v, low, high) else nil
	end
	local d = S.design(wood, math.floor(number(o.seed, 1, 99999) or 1))
	for key, s in S.SLIDERS do
		d[key] = number(o[key], s[2], s[3]) or d[key]
	end
	for key in S.COLOURS do
		if type(o[key]) == "string" and string.match(o[key], "^#%x%x%x%x%x%x$") then
			d[key] = o[key]
		end
	end
	d.crown = if S.CROWNS[o.crown] then o.crown else d.crown
	d.leaves = if S.LEAVES[o.leaves] then o.leaves else d.leaves
	return d
end

return Shapes
