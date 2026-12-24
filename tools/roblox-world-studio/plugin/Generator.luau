--!native
--!optimize 2
--[[
	Terrain generator: a port of terrain(), dab() and weights() in ../index.html. A project gives the same land in both;
	test.mjs compares them, so change the two together. Uses no Roblox services.

	Units: 1 cell = 1 terrain voxel = 4 studs. Values are distances to the surface in cells, positive inside rock.
	Volumes are f32 buffers indexed ((y * P + z) * P + x), where P = N + 1.
]]
local Generator = {}

local NY = 128
Generator.HEIGHT = NY

local readf32, writef32, readu8, writeu8 = buffer.readf32, buffer.writef32, buffer.readu8, buffer.writeu8
local floor, sqrt, abs, sin, cos, exp, min, max = math.floor, math.sqrt, math.abs, math.sin, math.cos, math.exp, math.min, math.max
local bxor, rshift, bor = bit32.bxor, bit32.rshift, bit32.bor

local function clamp(v, a, b)
	return if v < a then a elseif v > b then b else v
end

local function mix(a, b, t)
	return a + (b - a) * t
end

-- Smoothstep. `a` may be larger than `b`.
local function sst(a, b, v)
	v = clamp((v - a) / (b - a), 0, 1)
	return v * v * (3 - 2 * v)
end

-- 32-bit multiply, done in halves because a double cannot hold the full product.
local function imul(a, b)
	local ah, al, bh, bl = rshift(a, 16), a % 65536, rshift(b, 16), b % 65536
	return ((ah * bl + al * bh) % 65536 * 65536 + al * bl) % 4294967296
end

local function fade(t)
	return t * t * t * (t * (t * 6 - 15) + 10)
end

--[[
	Builds the land for a project: { size, global, landforms }.
	pause(fraction) is called often; it may yield to keep Studio responsive, or raise an error to cancel.
	Returns { N, P, D = distances, paint = painted material + 1, hint = 1 volcanic rock, 2 lava }.
]]
function Generator.build(project, pause)
	local N, g = project.size, project.global
	local P = N + 1
	local PP = P * P
	local OFF = 0 -- shifts the noise so two landforms of one type differ

	local perm = table.create(512, 0) -- perm[i + 1]
	do
		local s = (g.seed * 7919 + 17) % 4294967296
		local function random()
			s = (s + 0x6D2B79F5) % 4294967296
			local t = imul(bxor(s, rshift(s, 15)), bor(1, s))
			t = bxor((t + imul(bxor(t, rshift(t, 7)), bor(61, t))) % 4294967296, t)
			return bxor(t, rshift(t, 14)) / 4294967296
		end
		local a = {}
		for i = 0, 255 do
			a[i] = i
		end
		for i = 255, 1, -1 do
			local j = floor(random() * (i + 1))
			a[i], a[j] = a[j], a[i]
		end
		for i = 0, 511 do
			perm[i + 1] = a[i % 256]
		end
	end
	local GRADX, GRADY = table.create(16, 0), table.create(16, 0)
	for i = 0, 15 do
		GRADX[i + 1], GRADY[i + 1] = cos(i * math.pi / 8), sin(i * math.pi / 8)
	end

	local function n2(x, y) -- about -1 to 1
		x += OFF
		local X, Y = floor(x), floor(y)
		local fx, fy, a, b = x - X, y - Y, X % 256, Y % 256
		local p, q = perm[a + 1], perm[(a + 1) % 256 + 1]
		local g00, g10 = perm[p + b + 1] % 16 + 1, perm[q + b + 1] % 16 + 1
		local g01, g11 = perm[(p + b + 1) % 512 + 1] % 16 + 1, perm[(q + b + 1) % 512 + 1] % 16 + 1
		local u, v = fade(fx), fade(fy)
		return mix(
			mix(GRADX[g00] * fx + GRADY[g00] * fy, GRADX[g10] * (fx - 1) + GRADY[g10] * fy, u),
			mix(GRADX[g01] * fx + GRADY[g01] * (fy - 1), GRADX[g11] * (fx - 1) + GRADY[g11] * (fy - 1), u),
			v
		) * 1.5
	end
	local function n3(x, y, z)
		local X, Y, Z = floor(x), floor(y), floor(z)
		local u, v, w = fade(x - X), fade(y - Y), fade(z - Z)
		local a, b = perm[X % 256 + 1], perm[(X + 1) % 256 + 1]
		local a0, a1, b0, b1 = perm[(a + Y) % 256 + 1], perm[(a + Y + 1) % 256 + 1], perm[(b + Y) % 256 + 1], perm[(b + Y + 1) % 256 + 1]
		local z0, z1 = Z, Z + 1
		return mix(
			mix(mix(perm[(a0 + z0) % 256 + 1], perm[(b0 + z0) % 256 + 1], u), mix(perm[(a1 + z0) % 256 + 1], perm[(b1 + z0) % 256 + 1], u), v),
			mix(mix(perm[(a0 + z1) % 256 + 1], perm[(b0 + z1) % 256 + 1], u), mix(perm[(a1 + z1) % 256 + 1], perm[(b1 + z1) % 256 + 1], u), v),
			w
		) / 127.5 - 1
	end
	local function fbm(x, y, octaves)
		local a, s, t = 0.5, 0, 0
		for _ = 1, octaves do
			s += a * n2(x, y)
			t += a
			a *= 0.5
			x, y = x * 1.6 - y * 1.2 + 17.3, x * 1.2 + y * 1.6
		end
		return s / t
	end
	local function ridge(x, y, octaves)
		local a, s, t, w = 0.5, 0, 0, 1
		for _ = 1, octaves do
			local r = 1 - abs(n2(x, y))
			r *= r
			s += a * r * w
			w = clamp(r * 1.6, 0, 1)
			t += a
			a *= 0.5
			x, y = x * 1.6 - y * 1.2 + 9.1, x * 1.2 + y * 1.6
		end
		return s / t
	end
	local function cell(x, y) -- distance to the nearest and second nearest scattered point, and the nearest one's random value
		local X, Y = floor(x), floor(y)
		local a, b, id = 9, 9, 0
		for j = -1, 1 do
			for i = -1, 1 do
				local r = perm[(perm[(X + i) % 256 + 1] + (Y + j) % 256) % 512 + 1]
				local s = perm[(r + 71) % 256 + 1]
				local dx, dy = X + i + 0.12 + r / 335 - x, Y + j + 0.12 + s / 335 - y
				local d = sqrt(dx * dx + dy * dy)
				if d < a then
					a, b, id = d, a, s
				elseif d < b then
					b = d
				end
			end
		end
		return a, b, id / 255
	end

	-- 1. Landforms, combined in list order
	local ground = g.ground / 4
	local H, hint = buffer.create(PP * 4), buffer.create(PP)
	local shapes = {}
	function shapes.hills(h, x, z, d, A)
		return h + A * sst(1.1, 0.5, d) * sst(-0.42, 0.5, fbm(x * 3.4, z * 3.4, 2))
	end
	function shapes.mountains(h, x, z, d, A)
		local wx, wz = x + 0.22 * fbm(x * 2 + 5, z * 2, 3), z + 0.22 * fbm(x * 2, z * 2 + 9, 3)
		return h + A * sst(1.05, 0.25, d) * (0.12 + 1.25 * ridge(wx * 1.5, wz * 1.5, 5) ^ 1.7)
	end
	function shapes.peak(h, x, z, d, A)
		local e = d * (1 + 0.38 * fbm(x * 1.7 + 3, z * 1.7, 4))
		local t = max(0, 1 - e)
		return h + A * (t ^ 1.45 * 0.72 + t * 0.46 * ridge(x * 2.1 + 0.3 * fbm(x * 4, z * 4, 2), z * 2.1, 5) * sst(0, 0.35, t))
	end
	function shapes.volcano(h, x, z, d, A, i)
		local a, e, rc = math.atan2(z, x), d * (1 + 0.07 * fbm(x * 3, z * 3, 3)), 0.15
		local gully = ridge(cos(a) * 5 + d, sin(a) * 5 + d, 3)
		local p = if e < 1 then (exp(-2.7 * max(e, rc)) - exp(-2.7)) / (1 - exp(-2.7)) else 0
		p -= 0.085 * gully * sst(0.16, 0.4, e) * sst(1, 0.6, e)
		p += 0.035 * fbm(x * 9, z * 9, 3) * sst(rc * 0.7, rc, e) * sst(0.5, 0.2, e)
		if e < rc then
			p -= 0.2 * sst(rc, rc * 0.45, e)
		end
		if e < 0.72 + 0.14 * fbm(x * 5, z * 5, 2) then
			writeu8(hint, i, 1)
		end
		for _, s in { 0.75, 2.7 } do -- lava streams
			local b = s + 0.7 * fbm(e * 3.1 + s, s, 2)
			if e > rc * 0.8 and e < 0.7 and abs(math.atan2(sin(a - b), cos(a - b))) * e < 0.02 then
				writeu8(hint, i, 2)
				p -= 0.012
			end
		end
		if e < rc * 0.62 then
			writeu8(hint, i, 2)
		end
		return h + A * 1.45 * p
	end
	function shapes.caldera(h, x, z, d, A)
		local a, e = math.atan2(z, x), d * (1 + 0.12 * fbm(x * 2.2, z * 2.2, 4))
		local rim = 0.85 + 0.28 * fbm(cos(a) * 1.4 + 7, sin(a) * 1.4, 3)
		local lake = 0.12 + 0.03 * fbm(x * 6, z * 6, 3)
		local p = if e > 0.58
			then max(0, (1 - e) / 0.42) ^ 1.7 * rim
			else mix(lake, rim, sst(0.46, 0.58, e + 0.03 * fbm(x * 8, z * 8, 2)))
		local cx, cz = x - 0.14, z + 0.1
		p += 0.34 * max(0, 1 - sqrt(cx * cx + cz * cz) / 0.17) ^ 1.3
		return h + A * max(0, p)
	end
	function shapes.plateau(h, x, z, _, A)
		local e = (abs(x) ^ 3 + abs(z) ^ 3) ^ (1 / 3) * (1 + 0.42 * fbm(x * 1.5 + 2, z * 1.5, 4)) + 0.05 * (1 - ridge(x * 4, z * 4, 2))
		local foot = sst(1.25, 0.8, e) * 0.16
		return mix(h + A * foot, max(h, ground + A * (0.94 + 0.14 * fbm(x * 1.8, z * 1.8, 3) + 0.05 * x)), sst(0.86, 0.76, e))
	end
	function shapes.cliffs(h, x, z, _, A)
		local e = z + 0.32 * fbm(x * 1.7, 4.2, 3) + 0.1 * fbm(x * 5, z * 5, 3)
		local k = sst(-0.045, 0.045, e) * sst(1.25, 0.85, abs(x))
		return h + A * k * (1 - 0.75 * sst(0.25, 1.15, e)) * (0.9 + 0.2 * fbm(x * 2, z * 2, 3))
	end
	function shapes.spires(h, x, z, d, A)
		local a, _, id = cell(x * 5.2 + 0.18 * fbm(x * 9, z * 9, 2) + 40, z * 5.2 + 40)
		local r = 0.26 + 0.2 * id
		local k = sst(r + 0.09, r - 0.05, a) * sst(0.3, 0.4, id)
		return h + A * sst(1.05, 0.6, d) * (k * (0.35 + 0.65 * id) * (0.92 + 0.1 * fbm(x * 12, z * 12, 2)) + 0.1 * sst(0.75, 0.1, a))
	end
	function shapes.canyon(h, x, z, _, A)
		local c, w = 0.3 * fbm(x * 1.5 + 1, 2.5, 3), 0.085 + 0.03 * fbm(x * 3, 8, 2)
		local e = abs(z - c) + 0.03 * fbm(x * 8, z * 8, 3)
		local k = 0.45 * sst(w, w + 0.03, e) + 0.33 * sst(w + 0.075, w + 0.105, e) + 0.22 * sst(w + 0.16, w + 0.2, e)
		return mix(h, min(h, mix(max(3, ground - A), h, k)), sst(1.35, 1.1, abs(x)))
	end
	function shapes.valley(h, x, z, _, A)
		local e = abs(z - 0.22 * fbm(x * 1.1, 6, 2)) / 0.62
		return mix(h, min(h, mix(max(3, ground - A), h, clamp(e, 0, 1) ^ 2.6)), sst(1.4, 1, abs(x)))
	end
	function shapes.basin(h, x, z, d, A)
		local e = d * (1 + 0.25 * fbm(x * 2, z * 2, 3))
		return if e < 1 then max(2, h - A * (1 - e * e) ^ 1.4) else h
	end

	local forms = {}
	for _, f in project.landforms do
		table.insert(forms, {
			shape = shapes[f.type],
			long = f.type == "canyon" or f.type == "valley", -- these run past their own circle
			cx = f.x * N,
			cz = f.z * N,
			R = f.size * N / 2,
			A = f.height / 4,
			c = cos(f.turn * math.pi / 180),
			s = sin(f.turn * math.pi / 180),
			off = f.vary * 13.7,
		})
	end
	local cap = NY - 34
	for z = 0, N do
		pause(0.12 * z / P)
		for x = 0, N do
			local i = z * P + x
			local h = ground + 1.6 * fbm(x / 70, z / 70, 3)
			for _, q in forms do
				local dx, dz = (x - q.cx) / q.R, (z - q.cz) / q.R
				local u, v = dx * q.c + dz * q.s, dz * q.c - dx * q.s
				local dd = u * u + v * v
				if dd > 2.6 and not q.long then
					continue
				end
				OFF = q.off
				h = q.shape(h, u, v, sqrt(dd), q.A, i)
			end
			OFF = 0
			h += g.rough * 2.2 * fbm(x / 13, z / 13, 4)
			writef32(H, i * 4, if h > cap then cap + 26 * (1 - exp((cap - h) / 34)) else h)
		end
	end

	local top = N - 1e-3
	local function at(F, x, z)
		x, z = clamp(x, 0, top), clamp(z, 0, top)
		local X, Z = floor(x), floor(z)
		local u, v, i, row = x - X, z - Z, (Z * P + X) * 4, P * 4
		return (readf32(F, i) * (1 - u) + readf32(F, i + 4) * u) * (1 - v) + (readf32(F, i + row) * (1 - u) + readf32(F, i + row + 4) * u) * v
	end
	local function blur(F, r)
		local T, O = buffer.create(PP * 4), buffer.create(PP * 4)
		for z = 0, N do
			for x = 0, N do
				local s = 0
				for k = -r, r do
					s += readf32(F, (z * P + clamp(x + k, 0, N)) * 4)
				end
				writef32(T, (z * P + x) * 4, s / (2 * r + 1))
			end
		end
		for z = 0, N do
			for x = 0, N do
				local s = 0
				for k = -r, r do
					s += readf32(T, (clamp(z + k, 0, N) * P + x) * 4)
				end
				writef32(O, (z * P + x) * 4, s / (2 * r + 1))
			end
		end
		return O
	end
	local function rise(F, x, z) -- height change across a point along each axis
		return readf32(F, (z * P + min(N, x + 1)) * 4) - readf32(F, (z * P + max(0, x - 1)) * 4),
			readf32(F, (min(N, z + 1) * P + x) * 4) - readf32(F, (max(0, z - 1) * P + x) * 4)
	end
	local function slope(F)
		local O = buffer.create(PP * 4)
		for z = 0, N do
			for x = 0, N do
				local a, b = rise(F, x, z)
				writef32(O, (z * P + x) * 4, sqrt(a * a + b * b) / 2)
			end
		end
		return O
	end
	local function copy(F)
		local O = buffer.create(PP * 4)
		buffer.copy(O, 0, F)
		return O
	end

	-- 2. Rain: droplets wear channels and leave sediment in hollows
	do
		local s, K, R = (g.seed + 99) % 4294967296, 1 / 90, 2
		local function random()
			s = (imul(bxor(s, rshift(s, 15)), 0x2C1B3C6D) + 0x9E3779B9) % 4294967296
			return s / 4294967296
		end
		local function add(i, v)
			writef32(H, i * 4, readf32(H, i * 4) + v)
		end
		local brush, total = {}, 0
		for j = -R, R do
			for i = -R, R do
				local w = max(0, R + 0.5 - sqrt(i * i + j * j))
				if w > 0 then
					table.insert(brush, { i, j, w })
					total += w
				end
			end
		end
		for _, b in brush do
			b[3] /= total
		end
		local count = floor(g.erosion * N * N * 1.1)
		for drop = 1, count do
			if drop % 128 == 0 then
				pause(0.12 + 0.28 * drop / count)
			end
			local x = 3 + random() * (N - 6)
			local z = 3 + random() * (N - 6)
			local dx, dz, v, w, sed = 0, 0, 1, 1, 0
			for _ = 1, 34 do
				local X, Z = floor(x), floor(z)
				local u, t, i = x - X, z - Z, Z * P + X
				local a, b, c, d = readf32(H, i * 4), readf32(H, i * 4 + 4), readf32(H, (i + P) * 4), readf32(H, (i + P) * 4 + 4)
				local gx, gz = ((b - a) * (1 - t) + (d - c) * t) * K, ((c - a) * (1 - u) + (d - b) * u) * K
				local h = a * (1 - u) * (1 - t) + b * u * (1 - t) + c * (1 - u) * t + d * u * t
				dx, dz = dx * 0.06 - gx * 0.94, dz * 0.06 - gz * 0.94
				local l = sqrt(dx * dx + dz * dz)
				if l < 1e-9 then
					break
				end
				dx /= l
				dz /= l
				-- on a fine grid, so tiny rounding differences between machines cannot grow into different land
				x = floor((x + dx) * 4096 + 0.5) / 4096
				z = floor((z + dz) * 4096 + 0.5) / 4096
				if x < 3 or z < 3 or x > N - 3 or z > N - 3 then
					break
				end
				local dh = (at(H, x, z) - h) * K
				local limit = max(-dh, 0.0025) * v * w * 5
				if sed > limit or dh > 0 then
					local q = if dh > 0 then min(dh, sed) else (sed - limit) * 0.3
					sed -= q
					local y = q / K
					add(i, y * (1 - u) * (1 - t))
					add(i + 1, y * u * (1 - t))
					add(i + P, y * (1 - u) * t)
					add(i + P + 1, y * u * t)
				else
					local q = min((limit - sed) * 0.3, -dh)
					for _, m in brush do
						add(clamp(Z + m[2], 0, N) * P + clamp(X + m[1], 0, N), -(q * m[3] / K))
					end
					sed += q
				end
				v = sqrt(max(0, v * v - dh * 4))
				w *= 0.985
			end
		end
	end
	pause(0.4)

	-- 3. Cliffs: slopes break into sheer faces with walkable ledges between them, unevenly, so soft ways up remain
	if g.cliffs > 0 then
		local sl, st = slope(blur(H, 2)), g.ledge / 4
		for z = 0, N do
			pause(0.4)
			for x = 0, N do
				local i = (z * P + x) * 4
				local si, hi = readf32(sl, i), readf32(H, i)
				local m = clamp(g.cliffs * 1.25 * sst(0.22, 0.62, si) * sst(-0.42, -0.05, n2(x / 38 + 50, z / 38) + (g.cliffs - 0.5) * 0.9), 0, 1)
				if m <= 0 then
					continue
				end
				local off = st * (0.9 * n2(x / 55, z / 55 + 30) + 0.35 * n2(x / 16, z / 16))
				local v = (hi + off) / st
				local q = floor(v)
				local f, w = v - q, clamp(2.6 * si / st, 0.07, 0.5)
				local k = 0.2 * f + 0.8 * sst(0.6 - w / 2, 0.6 + w / 2, f)
				writef32(H, i, mix(hi, (q + k) * st - off, m))
			end
		end
	end
	-- 4. Scree: broken rock piles against the foot of steep faces
	local row = P * 4
	if g.scree > 0 then
		local B, pile = copy(H), g.scree * 9
		for _ = 1, 9 do
			pause(0.44)
			local A = copy(B)
			for z = 1, N - 1 do
				for x = 1, N - 1 do
					local i = (z * P + x) * 4
					local m = max(readf32(A, i - 4), readf32(A, i + 4), readf32(A, i - row), readf32(A, i + row)) - 0.95
					local e = max(readf32(A, i - row - 4), readf32(A, i - row + 4), readf32(A, i + row - 4), readf32(A, i + row + 4)) - 1.34
					writef32(B, i, max(readf32(A, i), min(max(m, e), readf32(H, i) + pile * (0.55 + 0.45 * n2(x / 9, z / 9)))))
				end
			end
		end
		local s0 = slope(H)
		for i = 0, PP * 4 - 4, 4 do
			if readf32(s0, i) < 1.6 then
				writef32(H, i, mix(readf32(H, i), readf32(B, i), 0.85))
			end
		end
	end
	do -- needles too thin for voxels are taken off
		local function around(A, f)
			local B = copy(A)
			for z = 1, N - 1 do
				for x = 1, N - 1 do
					local i = (z * P + x) * 4
					writef32(B, i, f(
						readf32(A, i), readf32(A, i - 4), readf32(A, i + 4), readf32(A, i - row), readf32(A, i + row),
						readf32(A, i - row - 4), readf32(A, i - row + 4), readf32(A, i + row - 4), readf32(A, i + row + 4)
					))
				end
			end
			return B
		end
		local O = around(around(H, min), max)
		for i = 0, PP * 4 - 4, 4 do
			writef32(H, i, clamp(min(readf32(H, i), readf32(O, i) + 0.5), 2, NY - 6))
		end
	end
	pause(0.48)

	-- 5. Volume: each point looks its height up a little way along the slope. On flat ground that changes nothing;
	-- on cliffs it becomes ledges, cracks, buttresses and overhangs.
	local F, wide, sl = blur(H, 2), blur(H, 5), slope(H)
	local D = buffer.create(PP * (NY + 1) * 4)
	local bed, beds = {}, (NY + 40) * 4 -- hard and soft beds
	for i = 0, beds - 1 do
		local y = i / 4
		bed[i + 1] = 0.75 * n2(y / 7.5, 3.3) + 0.55 * (sst(-0.12, 0.12, n2(y / 3.4, 9.1)) - 0.5) + 0.2 * n2(y / 1.6, 5)
	end
	for z = 0, N do
		for x = 0, N do
			if x % 32 == 0 then
				pause(0.5 + 0.4 * z / P)
			end
			local i = z * P + x
			local a, b = rise(F, x, z)
			local l = sqrt(a * a + b * b)
			local hx, sx, side = readf32(H, i * 4), readf32(sl, i * 4), min(x, z, N - x, N - z)
			local w = sst(0.45, 1.5, l / 2) * (1 - 0.8 * sst(2, 8, hx - readf32(wide, i * 4))) * sst(1, 7, side) * g.relief
			local gx, gz = if l > 0 then a / l else 0, if l > 0 then b / l else 0
			local edge, inv = side - 0.5, 1 / sqrt(1 + sx * sx)
			local from, to = NY + 1, -1 -- rows that need the detailed lookup
			local lo, hi, big, tilt = hx, hx, 0, 0
			if w > 0.02 then
				for k = -5, 5, 2.5 do
					local q = at(H, x + gx * k, z + gz * k)
					lo, hi = min(lo, q), max(hi, q)
				end
				from, to = max(0, floor(lo - 3) + 1), min(NY, math.ceil(hi + 3) - 1)
				big, tilt = 1.5 * fbm(x / 19, z / 19, 2), 2.2 * n2(x / 48, z / 48) + 9
			end
			local p = i * 4
			for y = 0, NY do
				local d
				if y >= from and y <= to then
					local sk = y * 0.09
					local c1, c2, id = cell((x + 1.4 * n3(x / 9, y / 11, z / 9) + sk) / 6.2, (z + 1.4 * n3(x / 9 + 40, y / 11, z / 9) - sk * 0.6) / 6.2)
					local block = 1.5 * sst(0.02, 0.34, c2 - c1) - 1.15 + (id - 0.5) * 1.6
					local t = bed[clamp(floor((y + tilt + id * 1.6) * 4), 0, beds - 1) + 1] * 1.5
					local push = w * (0.4 + 0.6 * sst(0, 6, hi - y)) * (block + t + big + 0.55 * n3(x / 3.1, y / 2.6, z / 3.1)) * 1.25
					local X, Z = x + gx * push, z + gz * push
					local s = at(sl, X, Z)
					d = (at(H, X, Z) - y) / sqrt(1 + s * s)
				else
					d = (hx - y) * inv
				end
				writef32(D, p, min(d, edge, y - 0.5))
				p += PP * 4
			end
		end
	end

	-- Loose pieces floating in the air are removed. Everything standing on the floor is found by column first.
	do
		local seen, stack, n = buffer.create(PP * (NY + 1)), {}, 0
		for z = 1, N - 1 do
			pause(0.92)
			for x = 1, N - 1 do
				local i = PP + z * P + x
				writeu8(seen, i, 1)
				i += PP
				while readf32(D, i * 4) > 0 do
					writeu8(seen, i, 1)
					i += PP
				end
			end
		end
		local loose = {}
		for y = 1, NY - 1 do
			pause(0.95)
			for i = y * PP, (y + 1) * PP - 1 do
				if readf32(D, i * 4) > 0 and readu8(seen, i) == 0 then
					table.insert(loose, i)
				end
			end
		end
		local steps = { -1, 1, -P, P, -PP, PP }
		for _, i in loose do
			if readu8(seen, i) == 0 then
				for _, k in steps do
					if readu8(seen, i + k) == 1 then
						writeu8(seen, i, 1)
						n += 1
						stack[n] = i
						break
					end
				end
			end
			while n > 0 do
				local j = stack[n]
				n -= 1
				for _, k in steps do
					if readf32(D, (j + k) * 4) > 0 and readu8(seen, j + k) == 0 then
						writeu8(seen, j + k, 1)
						n += 1
						stack[n] = j + k
					end
				end
			end
		end
		for _, i in loose do
			if readu8(seen, i) == 0 then
				writef32(D, i * 4, -0.3)
			end
		end
	end

	local map = { N = N, P = P, D = D, paint = buffer.create(PP * (NY + 1)), hint = hint }
	local volume = Generator.volume(D, map.paint, 0, 0, 0, P, NY + 1, P, N)
	for _, stroke in project.strokes or {} do -- sculpting done in the browser
		for i = 1, #stroke.at - 2, 3 do
			pause(0.97)
			Generator.dab(volume, stroke, stroke.at[i], stroke.at[i + 1], stroke.at[i + 2])
		end
	end
	return map
end

-- A box of distances a brush can work on. `N` marks a whole map, whose outer walls must stay closed.
function Generator.volume(D, paint, x0, y0, z0, w, h, d, N)
	return { D = D, paint = paint, x0 = x0, y0 = y0, z0 = z0, w = w, h = h, d = d, N = N }
end

local function uneven(x, y, z) -- cheap uneven edge for hand-made cliffs
	return sin(x * 0.9 + sin(z * 0.55) * 1.3) * sin(z * 0.8 + y * 0.3 + sin(x * 0.5)) * 0.6 + sin(x * 0.33 + z * 0.27) * 0.5
end

-- Applies one touch of a brush at (cx, cy, cz). stroke = { tool, r = radius, k = strength, y = target height, mat }.
function Generator.dab(volume, stroke, cx, cy, cz)
	local D, w, d, N = volume.D, volume.w, volume.d, volume.N
	local x0, y0, z0 = volume.x0, volume.y0, volume.z0
	local tool, r, k = stroke.tool, stroke.r, stroke.k
	local cliff, inset = tool == "cliff", if N then 1 else 0
	local ax, bx = max(x0 + inset, floor(cx - r)), min(x0 + w - 1 - inset, math.ceil(cx + r))
	local az, bz = max(z0 + inset, floor(cz - r)), min(z0 + d - 1 - inset, math.ceil(cz + r))
	local ay = max(y0 + inset, if cliff then y0 + inset else floor(cy - r))
	local by = min(y0 + volume.h - 1 - inset, math.ceil(if cliff then stroke.y + 2 else cy + r))
	if bx < ax or by < ay or bz < az then
		return
	end
	local step, layer = w * 4, w * d * 4
	local old -- smoothing reads an untouched copy
	if tool == "smooth" then
		old = buffer.create((by - ay + 1) * layer)
		buffer.copy(old, 0, D, (ay - y0) * layer, (by - ay + 1) * layer)
	end
	for y = ay, by do
		local swell = if cliff and y < stroke.y - 2 then 0.8 * sin(y * 0.85 + sin(y * 0.31) * 2) else 0
		local dy = if cliff then 0 else y - cy
		for z = az, bz do
			local dz = z - cz
			for x = ax, bx do
				local dx = x - cx
				local q = sqrt(dx * dx + dy * dy + dz * dz) / r
				if q >= 1 then
					continue
				end
				local i = (y - y0) * layer + (z - z0) * step + (x - x0) * 4
				if tool == "paint" then
					if q < 0.9 then
						writeu8(volume.paint, i // 4, stroke.mat + 1)
					end
					continue
				end
				local v, f = readf32(D, i), (1 - q * q) ^ 2
				if tool == "raise" then
					v += f * k * 0.9
				elseif tool == "lower" then
					v -= f * k * 0.9
				elseif tool == "flatten" then
					v = mix(v, stroke.y - y, f * k * 0.6)
				elseif tool == "smooth" then
					if x > ax and x < bx and y > ay and y < by and z > az and z < bz then
						local j = i - (ay - y0) * layer
						v = mix(v, (readf32(old, j - 4) + readf32(old, j + 4) + readf32(old, j - step) + readf32(old, j + step) + readf32(old, j - layer) + readf32(old, j + layer)) / 6, f * k)
					end
				elseif cliff then
					v = max(v, min(stroke.y - y, (r * 0.86 - sqrt(dx * dx + dz * dz) + uneven(x, y, z) + swell) * 0.9))
				elseif tool == "dig" then
					v = min(v, sqrt(dx * dx + (dy * 1.05) ^ 2 + dz * dz) - r * 0.8 + uneven(x, y, z) * 0.7)
				end
				if N then
					v = min(v, x - 0.5, z - 0.5, N - x - 0.5, N - z - 0.5, y - 0.5)
				end
				writef32(D, i, v)
			end
		end
	end
end

-- Material of a surface point: 1 soft ground, 2 rock, 3 bare earth, 4 sand, 5 snow, 6 basalt, 7 lava.
-- `up` is how far the surface faces upwards (1 flat, 0 sheer); `hot` is the volcano hint at that column.
function Generator.material(g, x, y, z, up, hot)
	if hot == 2 and up > 0.35 then
		return 7
	end
	local n = sin(x * 0.21 + sin(z * 0.17) * 2) * sin(z * 0.19 + sin(x * 0.13) * 2)
	local lean = ((g.turf or 0.5) - 0.5) * 0.5 -- how steep grass may climb
	local soft = sst(0.6 - lean, 0.76 - lean, up + n * 0.05)
	local rock, water = 1 - soft, g.water / 4
	local beach = if water > 1 then sst(water + 2.6 + n, water + 0.7 + n, y) else 0
	local snow = if g.snow < 500 then sst(g.snow / 4 - 5 + n * 5, g.snow / 4 + 7 + n * 5, y) else 0
	local settled = snow * sst(0.42, 0.62, up)
	local sand = soft * beach
	soft *= 1 - beach
	local white = soft * snow + rock * settled
	soft *= 1 - snow
	rock *= 1 - settled
	local earth = soft * sst(0.84, 0.72, up) * 0.55
	soft -= earth
	local basalt = 0
	if hot > 0 then
		basalt, soft, rock, earth = rock + soft * 0.75 + earth, soft * 0.25, 0, 0
	end
	local best, most = 1, soft
	for i, v in { 0, rock, earth, sand, white, basalt } do
		if v > most then
			best, most = i, v
		end
	end
	return best
end

--[[
	Voxels for the square of columns starting at (x0, z0), as WriteVoxelChannels wants them.
	palette[1..7] are the material values and palette.air is empty. Returns the channels and their height in cells,
	or nil if there is nothing there.
]]
function Generator.voxels(map, g, palette, x0, z0, size)
	local D, paint, P, N = map.D, map.paint, map.P, map.N
	local layer, row = P * P * 4, P * 4
	local level = g.water / 4
	local wet = level > 0.75
	local high = if wet then min(NY - 1, math.ceil(level)) else 0
	for z = z0, z0 + size - 1 do
		for x = x0, x0 + size - 1 do
			local i = (z * P + x) * 4
			local y = NY - 1
			while y > high and readf32(D, y * layer + i) <= -0.5 do
				y -= 1
			end
			high = max(high, y)
		end
	end
	if high == 0 then
		return nil, 0
	end
	local air, inside = palette.air, palette[2]
	local solids, occupancies, liquids = table.create(size), table.create(size), table.create(size)
	for x = x0, x0 + size - 1 do
		local sx, ox, lx = table.create(high + 1), table.create(high + 1), table.create(high + 1)
		for y = 0, high do
			local sy, oy, ly = table.create(size, air), table.create(size, 0), table.create(size, 0)
			for z = z0, z0 + size - 1 do
				if x == 0 or z == 0 or y == 0 then
					continue -- the border is always empty, water included
				end
				local i, c = y * layer + z * row + x * 4, z - z0 + 1
				local d = readf32(D, i)
				local solid = clamp(d + 0.5, 0, 1)
				if solid > 0 then
					oy[c] = solid
					if d > 3 then
						sy[c] = inside
					else
						local painted = readu8(paint, i // 4)
						if painted == 0 then
							painted = readu8(paint, (i - layer) // 4)
						end
						if painted == 0 then
							local a = readf32(D, i - 4) - readf32(D, i + 4)
							local b = readf32(D, i - layer) - readf32(D, i + layer)
							local e = readf32(D, i - row) - readf32(D, i + row)
							painted = Generator.material(g, x, y, z, b / max(1e-6, sqrt(a * a + b * b + e * e)), readu8(map.hint, z * P + x))
						end
						sy[c] = palette[painted]
					end
				end
				if wet and solid < 1 then
					ly[c] = clamp(level - y + 0.5, 0, 1)
				end
			end
			sx[y + 1], ox[y + 1], lx[y + 1] = sy, oy, ly
		end
		local c = x - x0 + 1
		solids[c], occupancies[c], liquids[c] = sx, ox, lx
	end
	return { SolidMaterial = solids, SolidOccupancy = occupancies, LiquidOccupancy = liquids }, high + 1
end

-- Turns voxel fill amounts (0 to 1, indexed [x][y][z]) back into distances, so brushes can work on any terrain.
function Generator.distances(fill, w, h, d)
	local D, step, layer = buffer.create(w * h * d * 4), w * 4, w * d * 4
	for x = 1, w do
		for y = 1, h do
			for z = 1, d do
				local v = fill[x][y][z]
				writef32(D, (y - 1) * layer + (z - 1) * step + (x - 1) * 4, if v <= 0 then -99 elseif v >= 1 then 99 else v - 0.5)
			end
		end
	end
	local function sweep(way) -- carries distances away from the surface, one direction at a time
		for b = 0, h - 1 do
			for c = 0, d - 1 do
				for a = 0, w - 1 do
					local i = b * layer + c * step + a * 4
					if way < 0 then
						i = h * layer - 4 - i
					end
					local v = readf32(D, i)
					if abs(v) < 0.5 then
						continue
					end
					local near = abs(v)
					local function from(offset)
						local o = readf32(D, i - way * offset)
						near = min(near, if (o > 0) ~= (v > 0) then 0.5 else abs(o) + 1)
					end
					if a > 0 then
						from(4)
					end
					if c > 0 then
						from(step)
					end
					if b > 0 then
						from(layer)
					end
					writef32(D, i, if v > 0 then near else -near)
				end
			end
		end
	end
	sweep(1)
	sweep(-1)
	return D
end

return Generator
