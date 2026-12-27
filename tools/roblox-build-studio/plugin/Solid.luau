--[[
	The hidden boxes people walk on and bump into, from the same rules that the browser version walks by. Nothing here touches the place.
	A box is { x, y, z, w, h, d, r = right, u = up, wedge, level }: its middle, its size, which way it is turned, and for a floor how high its top is.
	shortcut: gables, chimneys, roof windows, door leaves and the roof's edge past the walls have no boxes, add them when someone minds walking through one.
]]
local L = require(script.Parent.Lists)
local S = L.town
local Solid = {}

local function flat(out, x, y, z, w, h, d, rx, rz)
	if w > 0.05 and h > 0.05 and d > 0.05 then
		table.insert(out, { x = x, y = y, z = z, w = w, h = h, d = d, r = { rx, 0, rz }, u = { 0, 1, 0 } })
	end
end
-- Between two places on the plan
local function between(out, a, b, y0, y1, thick)
	local dx, dz = b[1] - a[1], b[2] - a[2]
	local l = math.sqrt(dx * dx + dz * dz)
	if l > 0.05 then
		flat(out, (a[1] + b[1]) / 2, (y0 + y1) / 2, (a[2] + b[2]) / 2, l, y1 - y0, thick, dx / l, dz / l)
	end
end
-- A triangle in space, `thick` deep below its surface: two wedges back to back, split at its longest side
local function triangle(out, a, b, c, thick)
	local function long(p, q)
		local d = S.add(q, p, -1)
		return S.dot(d, d)
	end
	local ab, bc, ca = long(a, b), long(b, c), long(c, a)
	if ab >= bc and ab >= ca then
		a, b, c = c, a, b
	elseif ca >= bc and ca >= ab then
		a, b, c = b, c, a
	end
	local side = S.add(c, b, -1)
	local size = S.hypot(side[1], side[2], side[3])
	local back = S.norm(side)
	local up = S.add(a, b, -1)
	local along = S.dot(up, back)
	up = S.add(up, back, -along)
	local tall = S.hypot(up[1], up[2], up[3])
	if tall < 0.05 or size < 0.05 then
		return
	end
	up = S.norm(up)
	local right = S.cross(up, back)
	local down = if right[2] > 0 then -thick / 2 else thick / 2
	for _, e in { { b, along, 1 }, { c, size - along, -1 } } do
		if e[2] > 0.05 then
			local m = S.add(S.add(S.add({ 0, 0, 0 }, e[1], 0.5), a, 0.5), right, down) -- halfway between that corner and the top
			table.insert(out, { x = m[1], y = m[2], z = m[3], w = thick, h = tall, d = e[2], r = { right[1] * e[3], right[2] * e[3], right[3] * e[3] }, u = up, wedge = true })
		end
	end
end
-- A flat outline without dents, its top at y
local function plate(out, points, y, thick)
	for i = 2, #points - 1 do
		local a, b, c = points[1], points[i], points[i + 1]
		triangle(out, { a[1], y, a[2] }, { b[1], y, b[2] }, { c[1], y, c[2] }, thick)
	end
end

-- Small tiles over a cell, joined wherever they are equally high. heights(x, z) lists how high one stands there.
local function tiles(out, p, tilt, heights, y, thick)
	local a = p.v[1]
	local dx, dz = (p.v[2][1] - a[1]) / S.S, (p.v[2][2] - a[2]) / S.S
	local rows = if #p.v == 3 then 11 else 12
	local open = {}
	local function close(run)
		local cx, cz = (run.i0 + run.i1) / 2, (run.j0 + run.j1) / 2
		local at = tilt(a[1] + dx * cx - dz * cz, a[2] + dz * cx + dx * cz)
		flat(out, at[1], y + run.h - thick / 2, at[2], run.i1 - run.i0, thick, run.j1 - run.j0, dx, dz)
	end
	for j = 0, rows - 1 do
		local runs, last = {}, {}
		for i = 0, 11 do
			local now = {}
			for k, h in heights(a[1] + dx * (i + 0.5) - dz * (j + 0.5), a[2] + dz * (i + 0.5) + dx * (j + 0.5)) do
				h = math.floor(h * 8 + 0.5) / 8
				if last[k] and last[k].h == h then
					last[k].i1 = i + 1
					now[k] = last[k]
				else
					now[k] = { i0 = i, i1 = i + 1, j0 = j, j1 = j + 1, h = h }
					table.insert(runs, now[k])
				end
			end
			last = now
		end
		local still = {}
		for _, run in runs do
			local key = `{run.i0} {run.i1} {run.h}`
			local above = open[key]
			if above then
				above.j1 = j + 1
				open[key] = nil
				still[key] = above
			else
				still[key] = run
			end
		end
		for _, run in open do
			close(run)
		end
		open = still
	end
	for _, run in open do
		close(run)
	end
end

local function cell(out, p, ix, tilt)
	local thick = if S.isBase(p) then 2 else 0.8
	if not S.isBase(p) and L.has(ix.well, S.ck(p.v, p.y)) then
		local outline = ix.outline(p)
		tiles(out, p, tilt, function(x, z)
			return if S.within({ x, z }, outline) and not S.wellOver(p, ix, x, z) then { 0 } else {}
		end, p.y, thick)
	elseif #p.v == 4 then
		local a, b, m = p.v[1], p.v[2], S.mid(p.v)
		flat(out, m[1], p.y - thick / 2, m[2], S.S, thick, S.S, (b[1] - a[1]) / S.S, (b[2] - a[2]) / S.S)
	else
		local points = {}
		for _, e in S.sides(p.v) do
			table.insert(points, tilt(e[1][1], e[1][2]))
			local c = ix.rim(p, e[1], e[2])
			if L.yes(c) then
				for _, q in S.arcBetween(e[1], e[2], c, 4) do
					table.insert(points, tilt(q[1], q[2]))
				end
			end
		end
		plate(out, points, p.y, thick)
	end
end

-- A wall as seen by onWall: where(along, out) gives the place
local function wall(out, p, ix, tilt)
	local a, b = p.v[1], p.v[2]
	local c = ix.bend(a, b, p.y)
	local w = S.onWall(a, b, c, a[1], a[2])
	local function run(s0, s1, y0, y1)
		local n = if L.yes(c) then math.max(1, math.ceil((s1 - s0) / 3.1)) else 1
		for i = 1, n do
			local q, r = w.where(s0 + (s1 - s0) * (i - 1) / n, 0), w.where(s0 + (s1 - s0) * i / n, 0)
			between(out, tilt(q[1], q[2]), tilt(r[1], r[2]), p.y + y0, p.y + y1, 1)
		end
	end
	local top = S.wallTop(p)
	local o = (p.kind == "door" or p.kind == "arch") and S.openings(p)
	if o then
		run(0, o.x0, 0, top)
		run(o.x1, S.S, 0, top)
		run(o.x0, o.x1, o.top, top)
	else
		run(0, S.S, 0, top)
	end
end

local function outward(p, ix)
	local a, b = p.v[1], p.v[2]
	local f = ix.on("f", a, b, p.y)[1]
	if f then
		local m = S.mid(f.v)
		if (b[1] - a[1]) * (m[2] - a[2]) - (b[2] - a[2]) * (m[1] - a[1]) < 0 then
			a, b = b, a
		end
	end
	return a, b, S.onWall(a, b, ix.bend(a, b, p.y), a[1], a[2])
end
local function steps(out, p, ix, ground)
	local a, b, w = outward(p, ix)
	local r = S.stepRun(a, b, p.y, ground)
	local from = if L.yes(ix.bend(a, b, p.y)) then 0.5 else 0.9
	for i = 1, r.n do
		local y = p.y - i * r.drop / r.n
		for k = 0, 2 do
			local o = from + (i - 0.5) * 1.15
			between(out, w.where(2 + k * 8 / 3, o), w.where(2 + (k + 1) * 8 / 3, o), y - r.drop / r.n - 0.3, y, 1.2)
		end
	end
end
local function front(out, p, ix, tilt, ground)
	local a, b, w = outward(p, ix)
	local F = S.FRONTS[p.kind]
	local function edge(wide, deep)
		local points = {}
		for k = 0, 6 do
			local q = S.front(k / 6, wide, deep)
			local at = w.where(q[1], math.max(0, q[2]))
			table.insert(points, tilt(at[1], at[2]))
		end
		return points
	end
	local points = edge(F.w, F.d)
	plate(out, points, p.y, 0.8)
	if p.kind == "balcony" then
		for i = 1, #points - 1 do
			between(out, points[i], points[i + 1], p.y, p.y + 3, 0.5)
		end
		return
	end
	local r = S.stepRun(a, b, p.y, ground, F.d)
	for i = 1, r.n do
		local more = S.porchStep(i)
		plate(out, edge(F.w + more, F.d + more), p.y - i * r.drop / r.n, r.drop / r.n + 0.2)
	end
	for _, t in S.POSTS do
		local q = S.front(t, F.w - 0.7, F.d - 0.7)
		local at = w.where(q[1], q[2])
		flat(out, at[1], p.y + 4.5, at[2], 1, 9, 1, 1, 0)
	end
end

local function bridge(out, p, ix)
	local a, b = p.v[1], p.v[2]
	local ux, uz = (b[1] - a[1]) / S.S, (b[2] - a[2]) / S.S
	local run, D = ix.run(p), S.DECK
	local function at(x, z)
		return { a[1] + ux * x - uz * z, p.y + S.humpAt(run, z), a[2] + uz * x + ux * z }
	end
	for k = 0, 3 do
		for _, e in { { (D.x0 + D.x1) / 2, D.x1 - D.x0, 0.8, -0.4 }, { D.x0, 0.5, 3, 1.5 }, { D.x1, 0.5, 3, 1.5 } } do
			local q, r = at(e[1], k * 3), at(e[1], k * 3 + 3)
			local along = S.add(r, q, -1)
			local up = S.norm(S.cross(along, { ux, 0, uz }))
			local m = S.add({ (q[1] + r[1]) / 2, (q[2] + r[2]) / 2, (q[3] + r[3]) / 2 }, up, e[4])
			table.insert(out, { x = m[1], y = m[2], z = m[3], w = e[2], h = e[3], d = S.hypot(along[1], along[2], along[3]) + 0.1, r = { ux, 0, uz }, u = up })
		end
	end
end

local function stairs(out, p, ix, T)
	local function tilt(x, z)
		return if T then T.tilt(x, z, p.y + 6) else { x, z }
	end
	local top = S.stairTop(p, ix)
	if p.kind == "tower" then
		for a = 5, 175, 10 do
			local h = math.min(S.H, a * S.H / S.TOP)
			local r0 = top.R[1]
			local r1 = if a < S.TOP then top.R[2] else S.towerRim(top, a)
			local q, r = S.towerSpot(top, a, r0), S.towerSpot(top, a, r1)
			if T then
				q, r = T.tilt(q[1], q[2], p.y + h), T.tilt(r[1], r[2], p.y + h)
			end
			between(out, q, r, p.y + h - 1, p.y + h, r1 * 0.176)
		end
		return
	end
	tiles(out, p, tilt, function(x, z)
		local list = {}
		for _, h in S.standsAt(p, x, z, top) do
			if h > 0.05 then
				table.insert(list, h)
			end
		end
		return list
	end, p.y, 0.8)
end

local function roof(out, p, ix, T)
	local tops = {}
	for _, r in S.roofTops(ix) do
		if r.y == p.y then
			table.insert(tops, r)
		end
	end
	local m = S.mid(p.v)
	local function at(q, f)
		local x, z = m[1] + (q[1] - m[1]) * f, m[2] + (q[2] - m[2]) * f
		if T then
			local s = T.tilt(x, z, p.y)
			x, z = s[1], s[2]
		end
		for _, r in tops do
			local y = r.lidAt(x, z)
			if y ~= nil then
				return { x, y, z }
			end
		end
		return nil
	end
	local middle = at(m, 0)
	for _, e in S.sides(p.v) do
		local half = S.mid(e)
		for _, g in { { e[1], half }, { half, e[2] } } do
			local a, b, c, d = at(g[1], 0.99), at(g[2], 0.99), at(g[2], 0.5), at(g[1], 0.5)
			for _, t in { { a, b, c }, { a, c, d }, { d, c, middle } } do
				if t[1] and t[2] and t[3] then
					triangle(out, t[1], t[2], t[3], 0.5)
				end
			end
		end
	end
end

local function decoration(out, p, T, ground)
	local D = S.DECOR[p.kind]
	if L.yes(D.flat) or not (D.on == "floor" or D.on == "ground") or S.opens(p) or not (D.h > 0.8) then
		return
	end
	local x, z, a = p.spot[1], p.spot[2], p.spot[3]
	local y = if D.run then ground(x, z) else p.y
	if T then
		local s = T.tilt(x, z, y)
		x, z = s[1], s[2]
	end
	flat(out, x, y + D.h / 2, z, D.w, D.h, D.d, math.cos(a), -math.sin(a))
end

function Solid.boxes(pieces: any, ground: (number, number) -> number): { any }
	local ix, out = S.indexed(pieces), {}
	for _, p in pieces do
		L.pulse()
		local T = ix.curved(p)
		T = if L.yes(T) then T else nil
		local function tilt(x, z)
			return if T then T.tilt(x, z, p.y) else { x, z }
		end
		local function higher(x, z)
			return if T then T.tilt(x, z, p.y + 3) else { x, z }
		end
		if p.spot then
			decoration(out, p, T, ground)
		elseif S.isWall(p) then
			wall(out, p, ix, higher)
		elseif p.kind == "steps" then
			steps(out, p, ix, ground)
		elseif S.FRONTS[p.kind] then
			front(out, p, ix, tilt, ground)
		elseif S.isStairs(p) then
			stairs(out, p, ix, T)
		elseif S.isBridge(p) then
			bridge(out, p, ix)
		elseif S.isRoof(p) then
			roof(out, p, ix, T)
		elseif p.kind ~= "dormer" then
			local before = #out
			cell(out, p, ix, tilt)
			for i = before + 1, #out do
				out[i].level = p.y
			end
		end
	end
	for _, b in out do -- the grid is rounded, so a side taken from it is not exactly one long
		b.r, b.u = S.norm(b.r), S.norm(b.u)
	end
	return out
end

return Solid
