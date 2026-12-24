--!native
--!optimize 2
--[[
	Plant and rock shapes: a port of the plant builders in ../index.html. The same plant gives the same shape in both;
	test.mjs compares them, so change the two together. Uses no Roblox services.

	A mesh is { P = positions, N = normals, U, V = texture coordinates, A = shade 0 to 1, T = triangles, 3 vertex numbers each }.
]]
local Flora = {}

local TAU, GOLD = math.pi * 2, 2.399963
local sin, cos, sqrt, abs, max, min, round = math.sin, math.cos, math.sqrt, math.abs, math.max, math.min, math.round
local bxor, rshift, bor = bit32.bxor, bit32.rshift, bit32.bor
local vec, cross, dot, length = vector.create, vector.cross, vector.dot, vector.magnitude
local UP = vec(0, 1, 0)

local function clamp(v, a, b)
	return if v < a then a elseif v > b then b else v
end

local function lerp(a, b, t)
	return a + (b - a) * t
end

-- Smoothstep. `a` may be larger than `b`.
local function step(a, b, v)
	v = clamp((v - a) / (b - a), 0, 1)
	return v * v * (3 - 2 * v)
end

local function unit(v)
	local l = length(v)
	return if l > 0 then v / l else v
end

-- 32-bit multiply, done in halves because a double cannot hold the full product.
local function imul(a, b)
	local ah, al, bh, bl = rshift(a, 16), a % 65536, rshift(b, 16), b % 65536
	return ((ah * bl + al * bh) % 65536 * 65536 + al * bl) % 4294967296
end

function Flora.rng(seed)
	local s = seed % 4294967296
	return function()
		s = (s + 0x6D2B79F5) % 4294967296
		local t = imul(bxor(s, rshift(s, 15)), bor(1, s))
		t = bxor((t + imul(bxor(t, rshift(t, 7)), bor(61, t))) % 4294967296, t)
		return bxor(t, rshift(t, 14)) / 4294967296
	end
end

-- Smooth noise from 0 to 1
function Flora.noise(seed)
	local function g(x, y, z)
		local h = bxor(imul(x % 4294967296, 374761393), imul(y % 4294967296, 668265263), imul(z % 4294967296, 1274126177), seed % 4294967296)
		h = imul(bxor(h, rshift(h, 13)), 1103515245)
		return bxor(h, rshift(h, 16)) / 4294967296
	end
	return function(x, y, z)
		local X, Y, Z = x // 1, y // 1, z // 1
		local a, b, c = step(0, 1, x - X), step(0, 1, y - Y), step(0, 1, z - Z)
		local function row(j, k)
			return lerp(g(X, Y + j, Z + k), g(X + 1, Y + j, Z + k), a)
		end
		return lerp(lerp(row(0, 0), row(1, 0), b), lerp(row(0, 1), row(1, 1), b), c)
	end
end

---------------------------------------------------------------- Building blocks

-- Texture sheet: leaf card A | leaf card B over bark | four gradient strips (0 stem or blade, 1 flower, 2 centre, 3 shadow core)
local function cardUV(k, u, v)
	return (k + 0.015 + u * 0.97) / 2, (0.015 + v * 0.97) / 2
end

local function barkUV(u, v)
	return (0.03 + u * 0.94) / 2, 0.5 + (0.03 + v * 0.94) / 2
end

local function stripUV(k, t, u)
	return 0.5 + (k + 0.06 + (u or 0.5) * 0.88) / 8, 0.5 + (0.03 + clamp(t, 0, 1) * 0.94) / 2
end

local function newMesh()
	return { P = {}, N = {}, U = {}, V = {}, A = {}, T = {} }
end

local function vert(m, p, n, u, v, shade)
	local i = #m.P + 1
	m.P[i], m.N[i], m.U[i], m.V[i], m.A[i] = p, unit(n), u, v, clamp(shade or 1, 0, 1)
	return i
end

local function tri(m, a, b, c)
	local T, i = m.T, #m.T
	T[i + 1], T[i + 2], T[i + 3] = a, b, c
end

local function quad(m, a, b, c, d)
	tri(m, a, b, c)
	tri(m, a, c, d)
end

-- A ribbon of `seg` pieces along at(0..1). uv(side 0..1, t). The tip closes to one vertex when `point` is set.
local function ribbon(m, seg, at, across, width, uv, normal, shade, point)
	local la, lb
	for k = 0, seg do
		local t = k / seg
		local p, n, ao = at(t), normal(t), shade(t)
		if point and k == seg then
			local u, v = uv(0.5, 1)
			tri(m, la, lb, vert(m, p, n, u, v, ao))
			return
		end
		local w = across * (width(t) / 2)
		local u, v = uv(0, t)
		local a = vert(m, p - w, n, u, v, ao)
		u, v = uv(1, t)
		local b = vert(m, p + w, n, u, v, ao)
		if k > 0 then
			quad(m, la, lb, b, a)
		end
		la, lb = a, b
	end
end

local function tube(m, pts, radii, sides, flare, r)
	local prev, len, side = nil, 0, vec(1, 0, 0)
	local lobes = r() * TAU
	for k, p in pts do
		local d = unit(pts[min(#pts, k + 1)] - pts[max(1, k - 1)])
		side = unit(side - d * dot(side, d))
		local up, ring = cross(d, side), {}
		if k > 1 then
			len += length(p - pts[k - 1])
		end
		local v = abs((len / 9 + 1) % 2 - 1)
		for s = 0, sides - 1 do
			local a = s / sides * TAU
			local dir = side * cos(a) + up * sin(a)
			local R = radii[k] * (1 + flare * max(0, 2 - k) * (0.75 + 0.45 * sin(a * 3 + lobes)))
			local bu, bv = barkUV(1 - abs(1 - 2 * s / sides), v)
			ring[s + 1] = vert(m, p + dir * R, dir, bu, bv, if k > 1 then 0.95 else 0.6)
		end
		if prev then
			for s = 1, sides do
				local e = s % sides + 1
				quad(m, prev[s], prev[e], ring[e], ring[s])
			end
		end
		prev = ring
	end
end

-- Rings of { radius, y } around an axis: caps, berries, bells and the dark cores inside leaf masses
local function lathe(m, at, rings, sides, uv, shade)
	local prev = nil
	for k, spec in rings do
		local q, o = rings[min(#rings, k + 1)], rings[max(1, k - 1)]
		local nr, ny, ring = q[2] - o[2], o[1] - q[1], {}
		for s = 0, sides - 1 do
			local a = s / sides * TAU + (k - 1) * 0.3
			local c, z = cos(a), sin(a)
			local u, v = uv((k - 1) / (#rings - 1))
			ring[s + 1] = vert(m, at + vec(c * spec[1], spec[2], z * spec[1]), vec(c * nr, ny, z * nr), u, v, shade)
		end
		if prev then
			for s = 1, sides do
				local e = s % sides + 1
				quad(m, prev[s], prev[e], ring[e], ring[s])
			end
		end
		prev = ring
	end
end

local BALL = { { 0.02, -1 }, { 0.72, -0.7 }, { 1, 0 }, { 0.72, 0.7 }, { 0.02, 1 } }
local CORNERS = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }

-- A leaf mass: leaf cards on a sphere around a dark core. Normals point out of the mass and the whole crown.
local function leafBall(m, c, R, flat, crown, crownR, count, size, r)
	local core = {}
	for i, ring in BALL do
		core[i] = { ring[1] * R * 0.6, ring[2] * R * 0.6 * flat }
	end
	lathe(m, c, core, 6, function(t)
		return stripUV(3, 0.25 + 0.75 * t)
	end, 0.8)
	local twist = r() * TAU
	for i = 0, count - 1 do
		local y = 1 - (i + 0.5) / count * 1.72
		local q, a = sqrt(max(0, 1 - y * y)), i * GOLD + twist
		local d = vec(cos(a) * q, y, sin(a) * q)
		local at = c + vec(d.X, d.Y * flat, d.Z) * (R * (0.78 + 0.24 * r()))
		local fx, fy, fz = r(), r(), r()
		local face = unit(vec(d.X + (fx - 0.5) * 0.6, d.Y + (fy - 0.5) * 0.6 + 0.05, d.Z + (fz - 0.5) * 0.6))
		local roll = r() * TAU
		local sx = unit(cross(if abs(face.Y) > 0.9 then vec(1, 0, 0) else UP, face))
		local ax = sx * cos(roll) + cross(face, sx) * sin(roll)
		local ay = cross(face, ax)
		local s, out = size * (0.8 + 0.45 * r()) / 2, unit(at - crown)
		local card = if r() < 0.5 then 0 else 1
		local ao = 0.5 + 0.5 * step(-1.1, 0.8, (at.Y - crown.Y) / crownR) * (0.75 + 0.25 * step(-0.8, 0.6, d.Y))
		local ids = {}
		for k, corner in CORNERS do
			local o = ax * (corner[1] * s) + ay * (corner[2] * s)
			r() -- the browser draws a flutter amount here; the draw keeps both in step
			local u, v = cardUV(card, corner[1] * 0.5 + 0.5, corner[2] * 0.5 + 0.5)
			ids[k] = vert(m, at + o, d + out * 0.4 + unit(o) * 0.3, u, v, ao)
		end
		quad(m, ids[1], ids[2], ids[3], ids[4])
	end
end

-- No two blades alike: some are long wisps, some short and broad, some folded over, and each has its own tint.
local function bladeKind(r, wild)
	local k = r()
	local a = r() - 0.5
	local b = r() - 0.5
	local wisp = k < 0.22 * wild
	local broad = not wisp and k < 0.34 * wild
	local fold = not wisp and not broad and k < 0.5 * wild
	return {
		tall = (if wisp then 1.28 elseif broad then 0.62 else 1) * (1 + a * 0.55 * wild),
		wide = (if wisp then 0.6 elseif broad then 1.55 else 1) * (1 + b * 0.7 * wild),
		fold = if fold then 0.42 + 0.3 * r() else 9,
		tint = clamp(0.5 + (r() - 0.5) * 0.95 * wild, 0, 1),
		curl = (r() - 0.5) * wild,
	}
end

local function slim(t)
	return 1 - 0.82 * t ^ 1.4
end

---------------------------------------------------------------- Grass, flowers and small plants

local function grass(m, p, r, o)
	local n = max(3, round(46 * p.full))
	for i = 0, n - 1 do
		local a = i * GOLD + r() * 0.8
		local q = sqrt((i + 0.5) / n)
		local dir = vec(cos(a), 0, sin(a))
		local root = dir * (q * p.width * 0.5)
		local head = o.head and i % (o.every or 3) == 0
		local K = bladeKind(r, if head then p.wild * 0.4 else p.wild)
		local h = p.height * (0.6 + 0.42 * r()) * K.tall * (1.06 - 0.28 * q)
		local lean = h * p.bend * (0.22 + 0.6 * q + 0.35 * r())
		local face = a + math.pi / 2 + (r() - 0.5) * 1.8
		local across = vec(cos(face), 0, sin(face))
		local w = 0.088 * p.leaf * p.fine * K.wide
		local function at(t)
			local k = max(0, t - K.fold)
			local s, c = lean * t ^ 1.8 + h * k * 0.5, h * K.curl * 0.3 * t * t
			return vec(
				root.X + dir.X * s - dir.Z * c,
				max(0.03 * t, h * (t - 0.22 * p.bend * t * t - k * 1.5)) * (if head then 1.3 else 1),
				root.Z + dir.Z * s + dir.X * c
			)
		end
		local up = UP + dir * 0.28
		ribbon(m, p.seg, at, across, function(t)
			return w * (if head then 0.6 else 1) * slim(t)
		end, function(s, t)
			return stripUV(0, t, clamp(K.tint + (s - 0.5) * 0.12, 0, 1))
		end, function()
			return up
		end, function(t)
			return 0.5 + 0.5 * t
		end, true)
		if head then
			local reed, t0 = o.head == "reed", at(0.8)
			local d = unit(at(1) - t0)
			local L = p.height * (if reed then 0.2 else 0.17) * (0.8 + 0.4 * r())
			local wide, mid = p.leaf * (if reed then 0.17 else 0.115), t0 + d * (L * 0.55)
			for _, c in { across, unit(cross(d, across)) } do
				local u, v = stripUV(1, 0.1)
				local v1 = vert(m, t0, up, u, v, 0.8)
				u, v = stripUV(1, 0.5)
				local v2 = vert(m, mid + c * (wide / 2), up, u, v, 1)
				local tu, tv = stripUV(1, 1)
				local v3 = vert(m, t0 + d * (L * 1.25), up, tu, tv, 1)
				quad(m, v1, v2, v3, vert(m, mid - c * (wide / 2), up, u, v, 1))
			end
		end
	end
end

-- A strip of turf edge, rooted at the lip of a cliff (x along it, z outward) and hanging over
local function fringe(m, p, r)
	local n = round(22 * p.full)
	for i = 0, n - 1 do
		local K = bladeKind(r, p.wild)
		local back = r() ^ 2
		local h = p.height * (0.35 + 0.75 * r()) * K.tall
		local x, z = ((i + r()) / n - 0.5) * p.width, 0.12 - 0.7 * back
		local hang, side = p.bend * (1 - back * 0.85), (r() - 0.5) * 0.8
		local w, normal = 0.1 * p.leaf * p.fine * K.wide, vec(0, 1, 0.45)
		ribbon(m, p.seg, function(t)
			return vec(x + side * h * 0.5 * t * t, h * (0.55 * t - (0.2 + 1.05 * hang) * t * t), z + h * (0.6 * t - 0.14 * t * t))
		end, unit(vec(1, 0, -side)), function(t)
			return w * slim(t)
		end, function(s, t)
			return stripUV(0, 0.2 + 0.8 * t, clamp(K.tint + (s - 0.5) * 0.12, 0, 1))
		end, function()
			return normal
		end, function(t)
			return 0.55 + 0.45 * t
		end, true)
	end
end

local function stemLeaf(m, base, a, L, w, bend)
	local d = vec(cos(a), 0, sin(a))
	local up = UP + d * 0.3
	ribbon(m, 3, function(t)
		return base + vec(d.X * L * t * (0.5 + 0.4 * bend), L * (0.75 * t - 0.62 * bend * t * t), d.Z * L * t * (0.5 + 0.4 * bend))
	end, vec(-d.Z, 0, d.X), function(t)
		return w * sin(math.pi * clamp(0.18 + 0.75 * t, 0, 1))
	end, function(_, t)
		return stripUV(0, 0.15 + 0.6 * t)
	end, function()
		return up
	end, function(t)
		return 0.6 + 0.4 * t
	end, true)
end

local function flower(m, p, r, o)
	local n = max(1, round(p.full * (o.stems or 5)))
	for i = 0, n - 1 do
		local a = i * GOLD + r()
		local q = sqrt((i + 0.3) / n) * p.width * 0.5
		local x, z, h = cos(a) * q, sin(a) * q, p.height * (0.65 + 0.45 * r())
		local dir = vec(cos(a), 0, sin(a))
		local lean = h * p.bend * 0.5 * (0.4 + r())
		local function at(t)
			return vec(x + dir.X * lean * t * t, h * t * (1 - 0.1 * p.bend * t), z + dir.Z * lean * t * t)
		end
		local top, f, stemUp = at(1), r() * TAU, UP + dir * 0.2
		ribbon(m, 3, at, vec(cos(f), 0, sin(f)), function()
			return 0.085
		end, function(_, t)
			return stripUV(0, 0.1 + 0.6 * t)
		end, function()
			return stemUp
		end, function(t)
			return 0.55 + 0.45 * t
		end, false)
		for k = 0, (o.leaves or 3) - 1 do
			stemLeaf(m, vec(x, 0, z), a + k * 2.2 + r(), h * 0.62 * p.leaf, 0.24 * p.leaf, p.bend + 0.2)
		end
		local S = 0.62 * p.leaf * (0.85 + 0.3 * r()) * (o.size or 1)
		local tilt = unit(UP + dir * (0.35 + 0.4 * r()))
		local sx = unit(cross(tilt, vec(0.3, 0, 1)))
		local sz, spin = cross(tilt, sx), r() * TAU
		local function pt(angle, R, y)
			return top + sx * (cos(angle) * R) + sz * (sin(angle) * R) + tilt * y
		end
		local function petals(count, R, w, lift, cup, base)
			for k = 0, count - 1 do
				local g = spin + base + k / count * TAU
				local out = pt(g, 1, 0) - top
				local function corner(angle, dist, y, open, t, shade)
					local u, v = stripUV(1, t)
					return vert(m, pt(angle, dist, y), tilt + out * open, u, v, shade)
				end
				local v1 = corner(g, R * 0.12, lift * 0.1, 0.1, 0, 0.85)
				local v2 = corner(g + w, R * 0.68, lift * 0.7 + cup * 0.3, 0.3, 0.6, 1)
				local v3 = corner(g, R, lift + cup, 0.4, 1, 1)
				quad(m, v1, v2, v3, corner(g - w, R * 0.68, lift * 0.7 + cup * 0.3, 0.3, 0.6, 1))
			end
		end
		local function heart(R, y)
			local u, v = stripUV(2, 1)
			local c, ring = vert(m, top + tilt * y, tilt, u, v, 1), {}
			u, v = stripUV(2, 0.3)
			for k = 0, 5 do
				ring[k + 1] = vert(m, pt(k / 6 * TAU, R, y * 0.3), tilt + (pt(k / 6 * TAU, 1, 0) - top) * 0.6, u, v, 1)
			end
			for k = 1, 6 do
				tri(m, ring[k], ring[k % 6 + 1], c)
			end
		end
		if o.style == "daisy" then
			petals(11, S, 0.3, S * 0.12, 0, 0)
			heart(S * 0.3, S * 0.2)
		elseif o.style == "poppy" then
			petals(4, S * 0.95, 0.72, S * 0.42, S * 0.12, 0)
			petals(4, S * 0.75, 0.7, S * 0.5, S * 0.1, 0.8)
			heart(S * 0.2, S * 0.3)
		elseif o.style == "bell" then
			for k = 0, 5 do
				local g, R = f + k * 2.4, S * (0.3 + 0.1 * k / 6)
				local hang = at(1 - 0.42 * k / 6) + vec(cos(g) * S * 0.45, -S * 0.15, sin(g) * S * 0.45)
				lathe(m, hang, { { R * 0.15, 0 }, { R * 0.7, -R * 0.5 }, { R * 0.75, -R * 1.3 }, { R * 1.15, -R * 1.8 } }, 6, function(t)
					return stripUV(1, t)
				end, 1)
			end
		else
			for k = 0, 7 do
				local t = 0.55 + 0.47 * k / 8
				local b, R = at(min(1, t)), S * 0.36 * (1.15 - k / 8 * 0.7)
				local at0 = vec(b.X, b.Y + max(0, t - 1) * h, b.Z)
				for j = 0, 2 do
					local g = k * 1.1 + j / 3 * TAU
					local d = vec(cos(g), 0, sin(g))
					local nn, w = vec(d.X, 0.7, d.Z), vec(-d.Z * R * 0.55, 0, d.X * R * 0.55)
					local side = at0 + d * (R * 0.7) + vec(0, R * 0.35, 0)
					local u, v = stripUV(1, 0.1)
					local v1 = vert(m, at0, nn, u, v, 0.85)
					local tu, tv = stripUV(1, 1)
					u, v = stripUV(1, 0.6)
					local v2 = vert(m, side + w, nn, u, v, 1)
					local v3 = vert(m, at0 + vec(d.X * R, R * 1.05, d.Z * R), nn, tu, tv, 1)
					quad(m, v1, v2, v3, vert(m, side - w, nn, u, v, 1))
				end
			end
		end
	end
end

-- Ferns and broad leaves: arching fronds, each one leaf card along a ribbon
local function fronds(m, p, r, fern)
	local n = max(4, round((if fern then 11 else 9) * p.full))
	for i = 0, n - 1 do
		local a = i * GOLD + r() * (if fern then 0.4 else 0.5)
		local L = p.width * (if fern then 0.62 * (0.75 + 0.4 * r()) else 0.55 * (0.7 + 0.4 * r()))
		local h = p.height * (if fern then (0.75 + 0.45 * r()) * (1 - 0.3 * i / n) else (0.6 + 0.6 * r()) * (1 - 0.4 * i / n))
		local d = vec(cos(a), 0, sin(a))
		ribbon(m, if fern then 5 else 3, function(t)
			local arch = if fern then sin(min(1, t * (0.75 + 0.55 * p.bend)) * math.pi * 0.8) else sin(min(1, t * (0.7 + 0.5 * p.bend)) * math.pi * 0.85)
			return vec(d.X * L * t, h * arch + (if fern then 0.05 else 0.04), d.Z * L * t)
		end, vec(-d.Z, 0, d.X), function()
			return L * (if fern then 0.42 else 0.55) * p.leaf
		end, function(s, t)
			return cardUV(0, t, s)
		end, function(t)
			return UP + d * ((if fern then 0.5 else 0.4) * t)
		end, function(t)
			return if fern then 0.5 + 0.5 * t else 0.55 + 0.45 * t
		end, false)
	end
end

local function mushroom(m, p, r)
	local n = max(1, round(4 * p.full))
	for i = 0, n - 1 do
		local a = i * GOLD + r()
		local q = sqrt(i / n) * p.width * 0.5
		local k = if i > 0 then 0.4 + 0.4 * r() else 1
		local h, R = p.height * 0.62 * k, p.height * 0.42 * k * p.leaf
		local at = vec(cos(a) * q, 0, sin(a) * q)
		lathe(m, at, { { R * 0.36, 0 }, { R * 0.24, h * 0.5 }, { R * 0.22, h } }, 6, function(t)
			return stripUV(2, t)
		end, 0.9)
		lathe(m, at + vec(0, h * 0.92, 0), {
			{ R * 0.2, 0 }, { R * 0.98, -R * 0.06 }, { R * 1.02, R * 0.12 }, { R * 0.78, R * 0.52 }, { R * 0.36, R * 0.74 }, { 0.01, R * 0.8 },
		}, 9, function(t)
			return stripUV(1, t)
		end, 1)
	end
end

local function bush(m, p, r)
	local n, c = max(2, round(5 * p.full)), vec(0, p.height * 0.45, 0)
	for i = 0, n - 1 do
		local a = i * GOLD + r()
		local q = if i > 0 then p.width * 0.3 else 0
		local R = p.width * (if i > 0 then 0.24 + 0.08 * r() else 0.34)
		local flat = clamp(p.height / p.width * 1.2, 0.5, 1.4)
		leafBall(m, vec(cos(a) * q, R * flat * (if i > 0 then 0.6 else 0.85), sin(a) * q), R, flat, c, p.width * 0.5, 26, R * 0.95 * p.leaf, r)
	end
end

---------------------------------------------------------------- Trees

-- Round-crowned trees: leaf masses are placed over a crown shape, then a branch is grown from the trunk to each
local function tree(m, p, r, o)
	local H, W = p.height, p.width / 2
	local ry = W * (o.tall or 0.72)
	local cy, n = H - ry, round((o.masses or 13) * (0.55 + 0.45 * p.full))
	local crown, lean, la = vec(0, cy, 0), p.bend * H * 0.09, r() * TAU
	local trunkTop, R0 = cy + ry * 0.35, H * 0.034 * (o.girth or 1)
	local function spine(t)
		return vec(cos(la) * lean * sin(t * 3.6) * t, trunkTop * t - 0.4 * (1 - t), sin(la) * lean * sin(t * 2.7 + 1) * t)
	end
	local pts, radii = {}, {}
	for k = 0, 6 do
		pts[k + 1], radii[k + 1] = spine((k / 6) ^ 1.25), R0 * (1 - 0.78 * (k / 6) ^ 1.1)
	end
	tube(m, pts, radii, 8, 0.9, r)
	for i = 0, n - 1 do
		local y = 1 - (i + 0.5) / n * (o.dome or 1.45)
		local q, a = sqrt(max(0, 1 - y * y)), i * GOLD + la
		local reach = if i > 0 then 0.66 + 0.16 * r() else 0.5
		local c = vec(cos(a) * q * W * reach, cy + y * ry * reach, sin(a) * q * W * reach)
		local R = W * (o.mass or 0.4) * (0.8 + 0.4 * r()) * (1.12 - 0.18 * abs(y))
		if i > 0 then
			local b = spine(clamp((c.Y - H * 0.16) / trunkTop, 0.36, 0.92))
			local mid = (b + c) * 0.5 + vec(0, -H * 0.015 + H * 0.03 * r(), 0)
			tube(m, { b, mid, c }, { R0 * 0.4, R0 * 0.26, R0 * 0.1 }, 6, 0, r)
		end
		leafBall(m, c, R, o.flat or 0.82, crown, W, round((o.cards or 30) * (0.6 + 0.4 * p.full)), R * 0.92 * p.leaf * (o.leaf or 1), r)
		if o.hang then
			for _ = 1, round(9 * p.full) do
				local g = r() * TAU
				local d = vec(cos(g), 0, sin(g))
				local s = c + d * (R * (0.75 + 0.25 * r()))
				local L = min(s.Y - H * 0.06, H * (0.34 + 0.22 * r()))
				local normal = d + vec(0, 0.45, 0)
				ribbon(m, 4, function(t)
					local out = R * 0.32 * sin(t * 1.8)
					return s + vec(d.X * out, -L * t + R * 0.2, d.Z * out)
				end, vec(-d.Z, 0, d.X), function()
					return R * 0.62 * p.leaf
				end, function(u, t)
					return cardUV(1, t, u)
				end, function()
					return normal
				end, function(t)
					return 0.95 - 0.3 * t
				end, false)
			end
		end
	end
end

local function pine(m, p, r)
	local H, W = p.height, p.width / 2
	local tiers, y0, bend = max(4, round(8 + 5 * p.full)), H * 0.13, p.bend * H * 0.03
	local function sp(y)
		return vec(sin(y / H * 2.4) * bend, y, 0)
	end
	tube(m, { sp(-0.4), sp(H * 0.12), sp(H * 0.5), sp(H * 0.93) }, { H * 0.026, H * 0.019, H * 0.012, H * 0.002 }, 8, 0.7, r)
	lathe(m, vec(0, 0, 0), { { W * 0.5, y0 + H * 0.05 }, { W * 0.3, H * 0.45 }, { 0.01, H * 0.95 } }, 6, function(t)
		return stripUV(3, t * 0.6)
	end, 0.75)
	for i = 0, tiers - 1 do
		local f = i / (tiers - 1)
		local y, R = lerp(y0, H * 0.95, f ^ 0.92), W * ((1 - f) ^ 0.82 * 0.94 + 0.07) * (if i % 2 == 1 then 1 else 0.88)
		local n, droop = max(3, round(lerp(12, 5, f))), R * (0.42 + 0.3 * r()) * (1.1 - 0.5 * f)
		for k = 0, n - 1 do
			local a = k / n * TAU + i * 1.3 + r() * 0.3
			local d = vec(cos(a), 0, sin(a))
			local L = R * (0.78 + 0.42 * r())
			local c = sp(min(H * 0.96, y + (r() - 0.5) * H * 0.05))
			local roll, normal = (r() - 0.5) * 0.7, d + vec(0, 0.62, 0)
			ribbon(m, 2, function(t)
				return c + vec(d.X * L * t, R * 0.14 - droop * t * (0.55 + 0.45 * t), d.Z * L * t)
			end, unit(vec(-d.Z, roll, d.X)), function()
				return TAU * R / n * 1.6 * p.leaf
			end, function(s, t)
				return cardUV(k % 2, t, s)
			end, function()
				return normal
			end, function(t)
				return 0.45 + 0.55 * t
			end, false)
		end
	end
end

local function palm(m, p, r)
	local H, a = p.height, r() * TAU
	local lean, pts, radii = H * 0.34 * p.bend, {}, {}
	local function at(t)
		return vec(cos(a) * lean * t * t, H * 0.86 * t - 0.4 * (1 - t), sin(a) * lean * t * t)
	end
	for k = 0, 8 do
		pts[k + 1], radii[k + 1] = at(k / 8), H * 0.024 * (1.05 - 0.42 * k / 8)
	end
	tube(m, pts, radii, 8, 0.7, r)
	local top, n = at(1), max(5, round(14 * p.full))
	for i = 0, n - 1 do
		local g, rise = i * GOLD, lerp(0.75, -0.25, i / n)
		local L, d = p.width * 0.5 * (0.85 + 0.25 * r()), vec(cos(g), 0, sin(g))
		ribbon(m, 6, function(t)
			local out = L * t * (1 - 0.12 * t)
			return top + vec(d.X * out, L * (rise * t - (0.62 + 0.2 * rise) * t * t * 1.15), d.Z * out)
		end, unit(vec(-d.Z, if i % 2 == 1 then 0.12 else -0.12, d.X)), function()
			return L * 0.55 * p.leaf
		end, function(s, t)
			return cardUV(0, t, s)
		end, function(t)
			return UP + d * (0.7 * t)
		end, function(t)
			return 0.6 + 0.4 * t
		end, false)
	end
	local nut = {}
	for i, ring in BALL do
		nut[i] = { ring[1] * H * 0.018, ring[2] * H * 0.02 }
	end
	for i = 0, 3 do
		local g = i * 1.7 + a
		lathe(m, top + vec(cos(g) * H * 0.03, -H * 0.025, sin(g) * H * 0.03), nut, 6, function(t)
			return stripUV(2, t)
		end, 0.9)
	end
end

---------------------------------------------------------------- Rocks that grow their own turf

local SPHERES = {}
-- Triangles on a unit sphere, each level four times finer
local function sphere(level)
	if SPHERES[level] then
		return SPHERES[level]
	end
	local out
	if level == 0 then
		local g, v = (1 + sqrt(5)) / 2, {}
		for i, q in {
			vec(-1, g, 0), vec(1, g, 0), vec(-1, -g, 0), vec(1, -g, 0), vec(0, -1, g), vec(0, 1, g),
			vec(0, -1, -g), vec(0, 1, -g), vec(g, 0, -1), vec(g, 0, 1), vec(-g, 0, -1), vec(-g, 0, 1),
		} do
			v[i] = unit(q)
		end
		out = { v = v, f = {
			1, 12, 6, 1, 6, 2, 1, 2, 8, 1, 8, 11, 1, 11, 12, 2, 6, 10, 6, 12, 5, 12, 11, 3, 11, 8, 7, 8, 2, 9,
			4, 10, 5, 4, 5, 3, 4, 3, 7, 4, 7, 9, 4, 9, 10, 5, 10, 6, 3, 5, 12, 7, 3, 11, 9, 7, 8, 10, 9, 2,
		} }
	else
		local o = sphere(level - 1)
		local v, mid, f = table.clone(o.v), {}, {}
		local function half(a, b)
			local k = min(a, b) * 65536 + max(a, b)
			if not mid[k] then
				table.insert(v, unit(v[a] + v[b]))
				mid[k] = #v
			end
			return mid[k]
		end
		for i = 1, #o.f, 3 do
			local a, b, c = o.f[i], o.f[i + 1], o.f[i + 2]
			local x, y, z = half(a, b), half(b, c), half(c, a)
			for _, q in { a, x, z, b, y, x, c, z, y, x, y, z } do
				table.insert(f, q)
			end
		end
		out = { v = v, f = f }
	end
	SPHERES[level] = out
	return out
end

-- Down the slope of a surface with normal n
local function downhill(n)
	local d = vec(n.X * n.Y, -(1 - n.Y * n.Y), n.Z * n.Y)
	return if length(d) > 0.02 then unit(d) else vec(1, 0, 0)
end

-- Each lump is a boulder cut by flat planes with rounded edges, then layered and worn
local function rockSurface(p, seed, shapes, pause)
	local r, N = Flora.rng(seed * 613 + 7), Flora.noise(seed * 7919 + 11)
	local H, W, lumps = p.height, p.width / 2, {}
	for _, q in shapes do
		local planes = {}
		local function plane(x, y, z, d)
			table.insert(planes, unit(vec(x, y, z)) / d)
		end
		local x = (r() - 0.5) * 0.22
		local z = (r() - 0.5) * 0.22
		plane(x, 1, z, 0.86 + 0.1 * r())
		plane(0, -1, 0, 1)
		local sides, turn = 6 + r() * 2 // 1, r() * TAU
		for k = 0, sides - 1 do
			local a = turn + (k + (r() - 0.5) * 0.55) / sides * TAU
			local y = (r() - 0.4) * 0.38
			plane(cos(a), y, sin(a), 0.8 + 0.24 * r())
		end
		for _ = 1, 4 do
			local a = r() * TAU
			local y = 0.5 + 0.7 * r()
			plane(cos(a), y, sin(a), 0.96 + 0.14 * r())
		end
		table.insert(lumps, { c = vec(q[1] * W, q[2] * H, q[3] * W), s = vec(q[4] * W, q[5] * H, q[6] * W), level = q[7] - 1, planes = planes })
	end
	local function gauge(lump, x)
		local s = 0
		for _, n in lump.planes do
			local v = dot(n, x)
			if v > 0 then
				s += v ^ 20
			end
		end
		return s ^ (1 / 20)
	end
	local function within(q, own, m)
		for i, lump in lumps do
			if i ~= own and gauge(lump, (q - lump.c) / lump.s) < m then
				return true
			end
		end
		return false
	end
	local P, owner, F, band = {}, {}, {}, H * 0.17 + 0.35
	for li, lump in lumps do
		local S, base = sphere(lump.level), #P
		pause()
		for _, d in S.v do
			local g = 1 / gauge(lump, d)
			local off = d * lump.s * g
			local q = lump.c + off
			local flat, layer = 1 - abs(d.Y) ^ 3, q.Y / band + N(q.X * 0.13, q.Y * 0.1, q.Z * 0.13) * 1.6
			local ledge, crack = 0.5 + 0.5 * cos(layer * TAU), abs(N(q.X * 0.33 + 9, q.Y * 0.07, q.Z * 0.33) - 0.5)
			local k = 1 + (N(q.X * 0.28, q.Y * 0.2, q.Z * 0.28) - 0.5) * 0.17 + (N(q.X * 0.8, q.Y * 0.8, q.Z * 0.8) - 0.5) * 0.04
				- flat * 0.055 * ledge ^ 4 * N(q.X * 0.2 + 30, q.Y * 0.35, q.Z * 0.2) - flat * 0.06 * step(0.045, 0, crack)
			table.insert(P, lump.c + off * k)
			table.insert(owner, li)
		end
		for _, v in S.f do
			table.insert(F, v + base)
		end
	end
	pause()
	local count, zero = #P, vec(0, 0, 0)
	local buried, T, near, nrm, area = {}, {}, {}, table.create(count, zero), table.create(count, 0)
	for i, q in P do
		buried[i] = q.Y < -1.1 or within(q, owner[i], 0.74)
		near[i] = {}
	end
	for i = 1, #F, 3 do
		local a, b, c = F[i], F[i + 1], F[i + 2]
		if not (buried[a] and buried[b] and buried[c]) then
			local n = cross(P[b] - P[a], P[c] - P[a])
			for _, v in { a, b, c } do
				table.insert(T, v)
				nrm[v] += n
				area[v] += length(n) / 6
				for _, w in { a, b, c } do
					if w ~= v and not table.find(near[v], w) then
						table.insert(near[v], w)
					end
				end
			end
		end
	end
	local first, soft = {}, {}
	for i, n in nrm do
		first[i] = unit(n)
	end
	soft = first
	for _ = 1, 2 do
		local nextSoft = {}
		for i = 1, count do
			local s = soft[i] * 2
			for _, j in near[i] do
				s += soft[j]
			end
			nextSoft[i] = unit(s)
		end
		soft = nextSoft
	end
	pause()
	-- Where grass can hold: level enough, open to the sky, a little more in hollows, with a wandering edge
	local limit, hollow, f = 0.99 - 0.37 * p.full, {}, {}
	for i, q in P do
		local s, l = zero, 0
		for _, j in near[i] do
			s += P[j] - q
			l += length(P[j] - q)
		end
		hollow[i] = if l > 0 then dot(s, first[i]) / l else 0
		if within(q + vec(0, 1.2, 0), owner[i], 0.97) or within(q + vec(0, 3, 0), owner[i], 0.97) then
			f[i] = -0.4
		else
			f[i] = soft[i].Y - limit + (N(q.X * 0.42 + 5, q.Y * 0.42, q.Z * 0.42) - 0.5) * 0.34 + clamp(hollow[i] * 0.8, -0.08, 0.16)
				+ 0.1 * (q.Y / H - 0.6) - 0.8 * step(1.3, 0.2, q.Y)
		end
	end
	local smooth = {}
	for i = 1, count do
		local s = f[i] * 2
		for _, j in near[i] do
			s += f[j]
		end
		smooth[i] = s / (2 + #near[i])
	end
	f = smooth
	for _, on in { true, false } do -- no crumbs of grass, no pinholes
		local seen = {}
		for i = 1, count do
			if not seen[i] and #near[i] > 0 and (f[i] > 0) == on then
				local group, A = { i }, 0
				seen[i] = true
				local k = 1
				while k <= #group do
					A += area[group[k]]
					for _, j in near[group[k]] do
						if not seen[j] and (f[j] > 0) == on then
							seen[j] = true
							table.insert(group, j)
						end
					end
					k += 1
				end
				if A < (if on then 1.6 else 0.9) then
					for _, j in group do
						f[j] = if on then -0.04 else 0.04
					end
				end
			end
		end
	end
	return { P = P, T = T, n = first, soft = soft, f = f, hollow = hollow, N = N }
end

-- Returns the bare rock and its turf as two meshes
local function rock(p, r, shapes, seed, pause)
	local S, body, cover, ids = rockSurface(p, seed, shapes, pause), newMesh(), newMesh(), {}
	local foot = min(3.2, p.height * 0.4)
	pause()
	-- 1. Rock: only the parts that are not under grass, darker in cracks, at the foot and just under the lip of the turf
	for i = 1, #S.T, 3 do
		local a, b, c = S.T[i], S.T[i + 1], S.T[i + 2]
		if S.f[a] > 0.14 and S.f[b] > 0.14 and S.f[c] > 0.14 then
			continue
		end
		local n = S.soft[a] + S.soft[b] + S.soft[c]
		local nx, ny, nz = abs(n.X), abs(n.Y), abs(n.Z)
		local ax = if ny > nx * 1.2 and ny > nz * 1.2 then 1 elseif nx > nz then 0 else 2
		local t = {}
		for j, v in { a, b, c } do
			local k = v * 3 + ax
			if not ids[k] then
				local q = S.P[v]
				local ao = (0.74 - clamp(S.hollow[v] * 0.5 * 2.2, -0.26, 0.4)) * (0.5 + 0.5 * step(-0.6, foot, q.Y)) * (1 - 0.5 * step(-0.2, 0, S.f[v]))
				local tu, tv
				if ax == 1 then
					tu, tv = q.X / 9, q.Z / 9
				else
					tu, tv = (if ax == 2 then q.X else q.Z) / 9 + 0.37 * ax, -q.Y / 9
				end
				ids[k] = vert(body, q, S.n[v] + S.soft[v] * 0.6, tu, tv, ao)
			end
			t[j] = ids[k]
		end
		tri(body, t[1], t[2], t[3])
	end
	-- 2. Turf: the same surface cut exactly where the grass field crosses zero, lifted off the rock, with its edge tucked back in
	local lift, made = 0.17, {}
	local function turf(e, low)
		local k = if low then -e.k else e.k
		if not made[k] then
			local q, n, d = e.p, e.n, downhill(e.n)
			local h = if low then -0.16 else lift * (0.45 + 0.55 * step(0, 0.16, e.f))
			local u, v = stripUV(if low then 2 else 0, if low then 0.2 else 0.34 + 0.2 * S.N(q.X * 0.6, q.Y * 0.6, q.Z * 0.6))
			made[k] = vert(cover, q + n * h + d * (if low then 0.1 elseif e.f ~= 0 then 0 else 0.12), if low then n + d else n + UP * 0.6, u, v, if low then 0.45 else 0.72)
		end
		return made[k]
	end
	local faces, rim, A, len = {}, {}, 0, 0
	for i = 1, #S.T, 3 do
		local poly, cut = {}, {}
		for k = 0, 2 do
			local a, b = S.T[i + k], S.T[i + (k + 1) % 3]
			local fa, fb = S.f[a], S.f[b]
			if fa > 0 then
				table.insert(poly, { k = a, p = S.P[a], n = S.soft[a], f = fa })
			end
			if (fa > 0) ~= (fb > 0) then
				local x, y = min(a, b), max(a, b)
				local s = S.f[x] / (S.f[x] - S.f[y])
				local e = { k = x * 65536 + y, p = lerp(S.P[x], S.P[y], s), n = unit(lerp(S.soft[x], S.soft[y], s)), f = 0 }
				table.insert(poly, e)
				table.insert(cut, e)
			end
		end
		if #poly < 3 then
			continue
		end
		local v = {}
		for k, e in poly do
			v[k] = turf(e, false)
		end
		for k = 3, #v do
			tri(cover, v[1], v[k - 1], v[k])
			local area = length(cross(poly[k - 1].p - poly[1].p, poly[k].p - poly[1].p)) / 2
			if area > 1e-6 then
				A += area
				table.insert(faces, { A, poly[1], poly[k - 1], poly[k] })
			end
		end
		if #cut == 2 then
			local e1, e2 = turf(cut[1], false), turf(cut[2], false)
			local low2 = turf(cut[2], true)
			quad(cover, e1, e2, low2, turf(cut[1], true))
			local l = length(cut[1].p - cut[2].p)
			if l > 1e-5 then
				len += l
				table.insert(rim, { len, cut[1], cut[2] })
			end
		end
	end
	pause()
	-- 3. Blades: spread evenly by area, shorter on steep ground, and a fringe that hangs over the edge
	local L = 1.4 * p.leaf
	local function blade(n, at, w, ao, hang, K)
		local a, d, o = r() * TAU, downhill(n), at(0)
		local side, normal = unit(cross(at(1) - o, if hang then n else vec(cos(a), 0.2, sin(a)))), UP + n * 0.7 + d * 0.2
		ribbon(cover, p.seg, at, side, function(t)
			return w * slim(t)
		end, function(s, t)
			return stripUV(0, (if hang then 0.28 else 0.2) + (if hang then 0.72 else 0.8) * t, clamp(K.tint + (s - 0.5) * 0.12, 0, 1))
		end, function()
			return normal
		end, function(t)
			return ao + (1 - ao) * t
		end, true)
	end
	local want = A * 36 / p.fine
	local total = min(4000, round(want))
	local wide, k = 0.066 * p.fine * min(1.9, sqrt(want / max(1, total))), 1
	for i = 0, total - 1 do
		if i % 500 == 0 then
			pause()
		end
		local at = (i + r()) / total * A
		while k < #faces and faces[k][1] < at do
			k += 1
		end
		local u, v = r(), r()
		if u + v > 1 then
			u, v = 1 - u, 1 - v
		end
		local a, b, c = faces[k][2], faces[k][3], faces[k][4]
		local q, n = a.p + (b.p - a.p) * u + (c.p - a.p) * v, unit(a.n + (b.n - a.n) * u + (c.n - a.n) * v)
		local f, K = a.f + (b.f - a.f) * u + (c.f - a.f) * v, bladeKind(r, p.wild)
		local clump = 1 + (S.N(q.X * 0.55, q.Y * 0.55, q.Z * 0.55 + 40) - 0.5) * 1.5 * min(1, p.wild)
		local h = L * (0.45 + 0.5 * r()) * K.tall * clump * (0.5 + 0.5 * step(0, 0.3, f))
		local g = r() * TAU
		local dir, up = unit(vec(cos(g) * 0.8, 0, sin(g) * 0.8) + downhill(n) * (0.4 + 2 * (1 - n.Y))), unit(UP + n * 0.5)
		local b2, root = 0.3 + 0.75 * r(), q + n * (lift * 0.6)
		blade(n, function(t)
			local over = max(0, t - K.fold)
			return root + up * (h * (t - 0.22 * t * t - over * 1.3)) + dir * (h * (b2 * t ^ 1.8 + over * 0.5))
		end, wide * K.wide, 0.5, false, K)
	end
	local edge = min(1100, round(len * 13 / p.fine))
	k = 1
	for i = 0, edge - 1 do
		local at = (i + r()) / edge * len
		while k < #rim and rim[k][1] < at do
			k += 1
		end
		local a, b, u = rim[k][2], rim[k][3], r()
		local q, n = lerp(a.p, b.p, u), unit(lerp(a.n, b.n, u))
		local d, K = downhill(n), bladeKind(r, p.wild)
		local h = L * (0.35 + 0.8 * r() ^ 1.4) * K.tall * (0.6 + 0.4 * p.bend)
		local ox = r()
		local oz = r()
		local out = unit(vec(n.X + (ox - 0.5) * 0.8, 0.1, n.Z + (oz - 0.5) * 0.8))
		local root = q + n * (lift * 0.7) + d * (-0.05 - 0.35 * r())
		blade(n, function(t)
			return root + out * (h * (0.62 * t - 0.12 * t * t)) + UP * (h * (0.34 * t - (0.34 + 0.8 * p.bend) * t * t))
		end, 0.085 * p.fine * K.wide, 0.62, true, K)
	end
	return body, cover
end

---------------------------------------------------------------- Types

local SHAPES = {
	meadow = { grass, {} },
	tall = { grass, { head = "seed", every = 4 } },
	wheat = { grass, { head = "seed", every = 2 } },
	reeds = { grass, { head = "reed", every = 5 } },
	daisy = { flower, { style = "daisy" } },
	poppy = { flower, { style = "poppy", stems = 4, size = 1.15 } },
	bell = { flower, { style = "bell", stems = 3 } },
	lavender = { flower, { style = "spike", stems = 8, leaves = 2 } },
	fern = { fronds, true },
	broadleaf = { fronds, false },
	mushroom = { mushroom },
	bush = { bush },
	oak = { tree, {} },
	birch = { tree, { tall = 1.35, masses = 11, mass = 0.56, girth = 0.62, flat = 0.8, dome = 1.6 } },
	blossom = { tree, { tall = 0.6, masses = 15, flat = 0.74, dome = 1.3, leaf = 0.8, cards = 40 } },
	willow = { tree, { hang = true, tall = 0.62, masses = 9, dome = 1.1 } },
	pine = { pine },
	palm = { palm },
	fringe = { fringe },
}
local ROCKS = { -- lumps: centre x y z, size x y z, detail
	boulder = { { 0, 0.36, 0, 0.86, 0.6, 0.74, 4 }, { 0.62, 0.16, 0.3, 0.4, 0.34, 0.42, 3 }, { -0.45, 0.12, -0.55, 0.38, 0.28, 0.4, 3 } },
	ledge = { { -0.3, 0.4, -0.22, 0.62, 0.58, 0.6, 4 }, { 0.36, 0.2, 0.16, 0.6, 0.4, 0.62, 4 }, { -0.2, 0.08, 0.62, 0.62, 0.26, 0.42, 3 } },
	pillar = { { 0, 0.42, 0, 0.62, 0.57, 0.58, 4 }, { 0.5, 0.16, 0.35, 0.46, 0.3, 0.44, 3 }, { -0.42, 0.24, -0.4, 0.42, 0.32, 0.4, 3 } },
}
Flora.SLIDERS = { "height", "width", "full", "leaf", "bend", "fine", "wild" }

--[[
	Builds a plant. `size` holds the type's own measurements, which the plant's sliders multiply; `change` replaces some of
	the results, which is how wide patches are made. Rocks use the browser's far version. Returns { { name, mesh, stone } }.
	pause() is called often; it may yield, or raise an error to cancel.
]]
function Flora.build(plant, size, change, pause)
	local p = { seg = 3 }
	for _, key in Flora.SLIDERS do
		p[key] = (size[key] or 1) * plant[key]
	end
	for key, value in change or {} do
		p[key] = value
	end
	pause = pause or function() end
	local r = Flora.rng(plant.vary * 977 + 13)
	if ROCKS[plant.type] then
		p.seg = 1
		local body, cover = rock(p, r, ROCKS[plant.type], plant.vary, pause)
		return { { name = "rock", mesh = body, stone = true }, { name = "turf", mesh = cover } }
	end
	local m, shape = newMesh(), SHAPES[plant.type]
	shape[1](m, p, r, shape[2])
	return { { name = "plant", mesh = m } }
end

return Flora
