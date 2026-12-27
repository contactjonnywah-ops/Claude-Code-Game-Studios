--!native
--!optimize 2
-- What players bump into and walk on, as invisible boxes: smooth slopes instead of steps, so that no edge catches a foot, and door openings that are really open.
-- Follows the walking rules of the browser version (floorsAt, solidAt). Nothing here touches the place.
-- A box: { x, y, z = its middle, w, h, d = its size, r, u = its right and up directions, round = true for a pillar }
local L = require(script.Parent.Lists)
local S = L.town
local Solid = {}
local CELL, GN, AREA, TAU = 2, 225, 224, math.pi * 2
local floor, ceil, min, max, abs = math.floor, math.ceil, math.min, math.max, math.abs
local HEAD = 9.4 -- how high a room is

local function box(out: any, x, y, z, w, h, d, r, u)
	table.insert(out, { x = x, y = y, z = z, w = w, h = h, d = d, r = r or { 1, 0, 0 }, u = u or { 0, 1, 0 } })
end
local function pillar(out: any, x, z, r, y0, y1)
	table.insert(out, { x = x, y = (y0 + y1) / 2, z = z, w = y1 - y0, h = r * 2, d = r * 2, r = { 0, 1, 0 }, u = { 1, 0, 0 }, round = true })
end
-- A flat or sloping plank from a to b (points on its top), as wide as `wide`, `deep` thick
local function plank(out: any, a: any, b: any, wide: number, deep: number)
	local dx, dy, dz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
	local flat, long = math.sqrt(dx * dx + dz * dz), math.sqrt(dx * dx + dy * dy + dz * dz)
	if flat < 0.01 then
		return
	end
	local r, u = { dx / long, dy / long, dz / long }, { -dx / flat * dy / long, flat / long, -dz / flat * dy / long }
	box(out, (a[1] + b[1]) / 2 - u[1] * deep / 2, (a[2] + b[2]) / 2 - u[2] * deep / 2, (a[3] + b[3]) / 2 - u[3] * deep / 2, long, deep, wide, r, u)
end

---------------------------------------------------------------- Paving

local function paving(out: any, p: any)
	local PD, SH, G = p.PD, p.SH, p.G
	local function fit(i0, j0, n) -- the flat plane nearest to the corners of a square of n by n cells
		local count, sx, sz, sh, sxx, szz, sxz, sxh, szh = 0, 0, 0, 0, 0, 0, 0, 0, 0
		for j = j0, j0 + n do
			for i = i0, i0 + n do
				local k = j * GN + i + 1
				if PD[k] < 0.4 then
					local x, z, h = i - i0 - n / 2, j - j0 - n / 2, SH[k]
					count += 1
					sx += x; sz += z; sh += h; sxx += x * x; szz += z * z; sxz += x * z; sxh += x * h; szh += z * h
				end
			end
		end
		if count == 0 then
			return nil
		end
		local mx, mz, mh = sx / count, sz / count, sh / count
		local a, b, c, e, f = sxx - sx * mx, szz - sz * mz, sxz - sx * mz, sxh - sx * mh, szh - sz * mh
		local det = a * b - c * c
		local gx, gz = 0, 0
		if det > 1e-6 then
			gx, gz = (e * b - f * c) / det, (f * a - e * c) / det
		end
		local h0, worst, low, whole = mh - gx * mx - gz * mz, 0, math.huge, count == (n + 1) ^ 2
		for j = j0, j0 + n do
			for i = i0, i0 + n do
				local k = j * GN + i + 1
				local h = h0 + gx * (i - i0 - n / 2) + gz * (j - j0 - n / 2)
				if PD[k] < 0.4 then
					worst = max(worst, abs(h - SH[k]))
				elseif h - G[k] > 0.9 or h - G[k] < -1.5 then
					worst = max(worst, 0.5) -- beside the paving it may only lie on the land
				end
			end
		end
		for j = max(0, j0 - 3), min(GN - 1, j0 + n + 3), 1 do
			for i = max(0, i0 - 3), min(GN - 1, i0 + n + 3), 1 do
				low = min(low, G[j * GN + i + 1])
			end
		end
		return { h = h0, gx = gx / CELL, gz = gz / CELL, worst = worst, low = low, count = count, whole = whole }
	end
	local function lay(i, j, n)
		L.pulse()
		local f = fit(i, j, n)
		if not f then
			return
		end
		local steep = math.sqrt(f.gx * f.gx + f.gz * f.gz)
		if (f.worst < 0.3 or n == 1 and f.count >= 3 and f.worst < 0.8) and steep < 1.2 then
			local s, l = n * CELL, math.sqrt(1 + f.gx * f.gx)
			local r = { 1 / l, f.gx / l, 0 }
			local m = math.sqrt(1 + f.gx * f.gx + f.gz * f.gz)
			local u = { -f.gx / m, 1 / m, -f.gz / m }
			local x, z = i * CELL - AREA + s / 2, j * CELL - AREA + s / 2
			local deep = math.clamp(f.h - f.low + 1, 2, 40)
			box(out, x - u[1] * deep / 2, f.h - u[2] * deep / 2, z - u[3] * deep / 2, s * l, deep, s * m / l, r, u)
			return
		end
		if n == 1 then
			return -- the side of a higher street: its own boxes reach down there
		end
		local h = n // 2
		lay(i, j, h)
		lay(i + h, j, h)
		lay(i, j + h, h)
		lay(i + h, j + h, h)
	end
	for j = 0, GN - 2, 16 do
		for i = 0, GN - 2, 16 do
			lay(i, j, 16)
		end
	end
end

---------------------------------------------------------------- Buildings

-- The fewest upright boxes that cover the marked squares: rows first, then equal rows together. add(x0, x1, z0, z1) in squares.
local function cover(marked: any, x0: number, x1: number, z0: number, z1: number, add: (number, number, number, number) -> ())
	local open = {}
	for z = z0, z1 + 1 do
		local now = {}
		local x = x0
		while z <= z1 and x <= x1 do
			if marked(x, z) then
				local from = x
				while x <= x1 and marked(x, z) do
					x += 1
				end
				now[from .. " " .. x] = { from, x, z }
			end
			x += 1
		end
		for key, run in open do
			if now[key] then
				now[key][3] = run[3]
			else
				add(run[1], run[2], run[3], z)
			end
		end
		open = now
	end
end

local ROUND = { tower = true, mill = true, light = true, observatory = true }

local function building(out: any, b: any)
	local r = { b.dx, 0, b.dz }
	local function put(x0, x1, z0, z1, y0, y1)
		local at = S.world2(b, (x0 + x1) / 2, (z0 + z1) / 2)
		box(out, at[1], (y0 + y1) / 2, at[2], x1 - x0, y1 - y0, z1 - z0, r)
	end
	local function ramp(x, wide, z0, y0, z1, y1)
		local a, c = S.world2(b, x, z0), S.world2(b, x, z1)
		plank(out, { a[1], y0, a[2] }, { c[1], y1, c[2] }, wide, 3)
	end
	local top, base = b.y + b.floors * 10 + 4, b.low - 2
	if b.kind == "hut" then
		pillar(out, b.x, b.z, b.w / 2, b.y - 2, b.y + 12)
		return
	elseif b.kind == "arena" then
		pillar(out, b.x, b.z, S.SHUT, base, top)
		local n = 26
		for i = 0, n - 1 do
			local a = (i + 0.5) / n * TAU
			local wide, x, z = 2 * S.RING * math.tan(TAU / n / 2), math.sin(a), math.cos(a)
			if z > 0 and abs(x) * S.RING < S.GATE + wide / 2 then
				continue
			end
			local at, deep = S.world2(b, x * (S.RING - 3), z * (S.RING - 3)), 6
			box(out, at[1], (base + top) / 2, at[2], wide, top - base, deep, { b.dx * z - b.dz * x, 0, b.dz * z + b.dx * x })
		end
		put(-S.GATE - 0.5, S.GATE + 0.5, S.SHUT - 2, b.d / 2, base, b.y + 0.1)
		for _, s in { -1, 1 } do
			put(s * (S.GATE + 4) - 4, s * (S.GATE + 4) + 4, S.SHUT - 2, S.RING - 0.6, base, top)
		end
	else
		local round, R = ROUND[b.kind], b.open and b.rooms or nil
		if R and #R.rects + #R.disks > 0 then
			local s = R.s
			local ceiling, reach = b.y + HEAD * s, 0
			for _, o in R.outs do
				reach = max(reach, o[4] * s - b.d / 2)
			end
			local q = 0.5
			cover(function(i, j)
				local x, z = (i + 0.5) * q, (j + 0.5) * q
				local within = if round then x * x + z * z < (b.w / 2) ^ 2 else abs(x) < b.w / 2 and abs(z) < b.d / 2
				if not within then
					for _, o in R.outs do
						within = within or x > o[1] * s and x < o[2] * s and z > o[3] * s and z < o[4] * s
					end
				end
				return within and not S.roomy(R, x, z, 0)
			end, floor(-b.w / 2 / q), ceil(b.w / 2 / q), floor(-b.d / 2 / q), ceil((b.d / 2 + reach) / q), function(x0, x1, z0, z1)
				put(x0 * q, x1 * q, z0 * q, z1 * q, base, ceiling)
			end)
			for _, o in R.rects do
				put(o[1] * s, o[2] * s, o[3] * s, o[4] * s, base, b.y + R.y * s)
			end
			for _, o in R.disks do
				pillar(out, b.x, b.z, o[3] * s, base, b.y + R.y * s)
			end
			base = ceiling
		end
		if round then
			pillar(out, b.x, b.z, b.w / 2, base, max(top, base + 2))
		else
			put(-b.w / 2, b.w / 2, -b.d / 2, b.d / 2, base, max(top, base + 2))
		end
	end
	-- the steps up to the door
	local wide, z = if S.WIDE.held[b.kind] then 14 else 5.4, b.d / 2
	if b.up > 1.4 then
		put(b.doorX - wide / 2, b.doorX + wide / 2, z - 0.4, z + 2.2, b.low - 2, b.y)
		ramp(b.doorX, wide, z + 2.2, b.y, z + b.set + 0.8, b.street + (b.y - b.street) * -0.8 / (b.set - 2.2))
	elseif b.kind ~= "arena" then
		put(b.doorX - wide / 2, b.doorX + wide / 2, z - 0.4, z + 1.2, b.low - 2, b.y)
		ramp(b.doorX, wide, z + 1.2, b.y, z + 3.4, b.street)
	end
end

---------------------------------------------------------------- Decks, bridges, winding stairs, the pier

local function high(out: any, p: any)
	for _, t in p.trees do
		local r0, n = if t.stair then t.stair.r1 else t.r, 18
		for i = 0, n - 1 do
			local a = (i + 0.5) / n * TAU
			local x, z = math.cos(a), math.sin(a)
			box(out, t.x + x * (r0 + t.R) / 2, t.y - 0.75, t.z + z * (r0 + t.R) / 2, t.R - r0, 1.5, 2 * t.R * math.tan(TAU / n / 2), { x, 0, z })
		end
		local low = p.ground(t.x, t.z) - 4
		pillar(out, t.x, t.z, t.r * 1.05, low, t.y + 14)
	end
	for _, w in p.ways do
		local n, was = 6, nil
		for i = 0, n do
			local t = i / n
			local at = { S.lerp(w.p[1], w.q[1], t), S.lerp(w.p[2], w.q[2], t) - 4 * w.sag * t * (1 - t), S.lerp(w.p[3], w.q[3], t) }
			if was then
				plank(out, was, at, 4.8, 1)
			end
			was = at
		end
	end
	for _, s in p.spirals do
		local n = ceil((s.a1 - s.a0) / 0.2)
		local was
		for i = 0, n do
			local t = i / n
			local a, m = S.lerp(s.a0, s.a1, t), (s.r0 + s.r1 + 0.6) / 2
			local at = { s.x + math.cos(a) * m, min(s.y1, S.lerp(s.y0, s.y1, t) + 0.4), s.z + math.sin(a) * m }
			if was then -- a little longer than the step, so that the outside closes too
				local k = 0.5 * (s.r1 + 0.6 - m) / m
				local d = { (at[1] - was[1]) * k, (at[2] - was[2]) * k, (at[3] - was[3]) * k }
				plank(out, { was[1] - d[1], was[2] - d[2], was[3] - d[3] }, { at[1] + d[1], at[2] + d[2], at[3] + d[3] }, s.r1 + 0.6 - s.r0, 1)
			end
			was = at
		end
	end
	if p.sea >= 0 and p.q.theme == "cliff" then
		local gate = p.gates[p.sea + 1]
		for _, s in p.streets do
			for e = 1, 2 do
				local n = if e == 1 then 1 else #s.pts
				local at = s.pts[n]
				if S.hypot(at[1] - gate[1], at[2] - gate[2]) < 1.5 then
					local y = s.h[n] + 0.05
					box(out, gate[1], y - 1, gate[2] + 19.5, 9.2, 2, 55)
					box(out, gate[1], y - 1, gate[2] + 40, 39, 2, 11)
				end
			end
		end
	end
	for _, c in L.cat({ p.square }, p.courts) do
		pillar(out, c.x, c.z, c.r, c.y - 2, c.y + 0.2)
	end
end

---------------------------------------------------------------- Whatever else stands in the way: stalls, wells, posts, low walls, railings

local Q = 1 -- studs across a square
local function things(out: any, p: any, kit: any)
	local floors, marks = {}, {}
	local function floorsOf(i, j)
		local key = j * 1024 + i
		local l = floors[key]
		if not l then
			l = S.floorsAt(p, (i + 0.5) * Q - AREA, (j + 0.5) * Q - AREA)
			floors[key] = l
		end
		return l, key
	end
	local function mark(x, y, z)
		local i, j = floor((x + AREA) / Q), floor((z + AREA) / Q)
		if i < 0 or j < 0 or i >= AREA * 2 / Q or j >= AREA * 2 / Q then
			return
		end
		local l, key = floorsOf(i, j)
		for n, h in l do
			if y > h + 1.5 and y < h + 8 then
				local m = marks[key]
				if not m then
					m = {}
					marks[key] = m
				end
				local e = m[n]
				if not e then
					m[n] = { h, y, y < h + 4.4 }
				else
					e[2] = max(e[2], y)
					e[3] = e[3] or y < h + 4.4
				end
			end
		end
	end
	for _, e in L.entries(kit.mats) do
		local v, t = e[2].v, e[2].i
		for n = 1, #t, 3 do
			L.pulse()
			local A, B, C = t[n] * 15, t[n + 1] * 15, t[n + 2] * 15
			if v[A + 10] > 0 then
				continue -- what sways in the wind is no wall
			end
			local ax, ay, az, bx, by, bz, cx, cy, cz = v[A + 1], v[A + 2], v[A + 3], v[B + 1], v[B + 2], v[B + 3], v[C + 1], v[C + 2], v[C + 3]
			local mx, mz = (ax + bx + cx) / 3, (az + bz + cz) / 3
			local i, j = floor((mx + AREA) / Q), floor((mz + AREA) / Q)
			if i < 0 or j < 0 or i >= AREA * 2 / Q or j >= AREA * 2 / Q then
				continue
			end
			local top, low, near = max(ay, by, cy), min(ay, by, cy), false
			for _, h in floorsOf(i, j) do
				near = near or top > h + 1 and low < h + 8
			end
			if not near then
				continue
			end
			local long = max(S.hypot(ax - bx, ay - by, az - bz), S.hypot(bx - cx, by - cy, bz - cz), S.hypot(cx - ax, cy - ay, cz - az))
			local steps = math.clamp(ceil(long / 0.7), 1, 60)
			for a = 0, steps do
				for b = 0, steps - a do
					local s, w = a / steps, b / steps
					mark(ax + (bx - ax) * s + (cx - ax) * w, ay + (by - ay) * s + (cy - ay) * w, az + (bz - az) * s + (cz - az) * w)
				end
			end
		end
	end
	-- what touches becomes one box, turned the way it runs; what bends is cut in half until each half is straight
	local function lay(cells: { any })
		L.pulse()
		local n, mx, mz, xx, zz, xz, low, top, foot = #cells, 0, 0, 0, 0, 0, math.huge, -math.huge, -math.huge
		for _, c in cells do
			mx += c[1] / n
			mz += c[2] / n
			low, foot, top = min(low, c[3]), max(foot, c[3]), max(top, c[4])
		end
		for _, c in cells do
			xx += (c[1] - mx) ^ 2
			zz += (c[2] - mz) ^ 2
			xz += (c[1] - mx) * (c[2] - mz)
		end
		local a = math.atan2(2 * xz, xx - zz) / 2
		local dx, dz = math.cos(a), math.sin(a)
		local l0, l1, w0, w1 = math.huge, -math.huge, math.huge, -math.huge
		for _, c in cells do
			local l, w = c[1] * dx + c[2] * dz, c[2] * dx - c[1] * dz
			c[5] = l
			l0, l1, w0, w1 = min(l0, l), max(l1, l), min(w0, w), max(w1, w)
		end
		local long, wide = l1 - l0 + 1, w1 - w0 + 0.9
		if n > 1 and (long * wide > n * 2.2 + 1.5 or foot - low > 2.2) then
			table.sort(cells, function(p, q)
				return if p[5] == q[5] then p[1] < q[1] or p[1] == q[1] and p[2] < q[2] else p[5] < q[5]
			end)
			lay(table.move(cells, 1, n // 2, 1, {}))
			lay(table.move(cells, n // 2 + 1, n, 1, {}))
			return
		end
		local l, w = (l0 + l1) / 2, (w0 + w1) / 2
		box(out, (l * dx - w * dz) * Q - AREA, (low + top) / 2 - 0.5, (l * dz + w * dx) * Q - AREA, long * Q, top - low + 1, wide * Q, { dx, 0, dz })
	end
	for key, m in marks do
		for n, first in m do
			if not first[3] then
				continue
			end
			local cells, todo = {}, { { key, first } }
			first[3] = false
			while #todo > 0 do
				local e = table.remove(todo) :: any
				local i, j, c = e[1] % 1024, e[1] // 1024, e[2]
				table.insert(cells, { i + 0.5, j + 0.5, c[1], c[2], 0 })
				for dj = -1, 1 do
					for di = -1, 1 do
						local at = (j + dj) * 1024 + i + di
						for _, o in marks[at] or {} do
							if o[3] and abs(o[1] - c[1]) < 1.6 and abs(o[2] - c[2]) < 3 then
								o[3] = false
								table.insert(todo, { at, o })
							end
						end
					end
				end
			end
			lay(cells)
		end
	end
end

-- of: a building of the plan, or nil for everything between the buildings (kit is what the generator drew there)
function Solid.boxes(p: any, of: any, kit: any): { any }
	local out = {}
	if of then
		building(out, of)
	else
		paving(out, p)
		high(out, p)
		things(out, p, kit)
	end
	return out
end

return Solid
