--!native
--!optimize 2
-- Paints the picture of a rock: the stone's strokes, its veins and what grows on it, with the sums of the browser version's shader. Fills in the charts that Shapes.luau lays out.
local Shapes = require(script.Parent.Shapes)
local S = Shapes.S
local Paint = {}
local FULL = 512 * 0.17 -- points of the stone picture on one stud
local floor, abs, sqrt, sin, min, max, clamp, noise = math.floor, math.abs, math.sqrt, math.sin, math.min, math.max, math.clamp, math.noise
local PAD = 3 -- points that a chart goes on past its edge, so that no seam shows; in a picture of full size

local function rise(a: number, b: number, v: number): number
	v = clamp((v - a) / (b - a), 0, 1)
	return v * v * (3 - 2 * v)
end
local function light(hex: string): (number, number, number) -- mixed as light, like the browser does
	local c = Color3.fromHex(hex)
	return c.R * c.R, c.G * c.G, c.B * c.B
end
local function byte(v: number): number
	return clamp(floor(sqrt(max(v, 0)) * 255 + 0.5), 0, 255)
end

--[[
	g: from Shapes.grow. squares: the stone picture from Surface.unpack ("0", "1" and "2": tone, light strokes and cracks). size: 1024, or less for a preview.
	Returns the colours (red, green, blue, alpha), and how rough and how bright each point is in half that size; the last is nil if nothing glows.
]]
function Paint.rock(g: any, squares: any, size: number, pause: () -> ()): (buffer, buffer, buffer?)
	local d, unit = g.d, g.unit
	local out, rough, glow = buffer.create(size * size * 4), buffer.create(size * size), buffer.create(size * size)
	buffer.fill(rough, 0, 220)
	for i = 0, size * size - 1 do
		buffer.writeu32(out, i * 4, 0xff808080)
	end
	local tone, stroke, crack = squares["0"].grey, squares["1"].grey, squares["2"].grey
	local mossR, mossG, mossB = light(d.moss)
	local oreR, oreG, oreB = light(d.ore)
	local deepR, deepG, deepB = light(d.deep)
	local trimR, trimG, trimB = light(d.trim)
	local strokes, bright = d.strokes, false

	-- the veins: their planes, and the numbers of seam() in the generator
	local veins = {}
	for i, v in g.veins do
		local n = { v[1], v[2], v[3] }
		local t = S.side(n)
		veins[i] = { n, t, S.cross(n, t), v[4], v[5], v[6], v[7] }
	end
	-- how far p is from the nearest vein, in half widths of it
	local function seams(x, y, z, nx, ny, nz): number
		local best = 99
		for _, v in veins do
			local N, T, B, f, turn = v[1], v[2], v[3], v[5], v[7]
			local a, b = (x * T[1] + y * T[2] + z * T[3]) / unit, (x * B[1] + y * B[2] + z * B[3]) / unit
			local off = (x * N[1] + y * N[2] + z * N[3]) / unit - v[4]
			if abs(off) > 2.2 then -- waves and the fork reach no further
				continue
			end
			off -= 0.3 * sin(a * 1.1 + f) + 0.2 * sin(b * 1.4 + f * 2.3) + 0.11 * sin(a * 3.1 + b * 2.2 + f) + 0.045 * sin(a * 7.3 - b * 6.1)
			local flat = nx * N[1] + ny * N[2] + nz * N[3]
			local w = d.thick * 0.1 * clamp(0.6 + 0.75 * sin(a * 0.9 + f * 1.7) * sin(b * 0.8 + f) + 0.25 * sin(a * 3.7 + b * 3.3), 0.14, 1.2) * max(0.2, sqrt(max(0, 1 - flat * flat)))
			best = min(best, abs(off) / w)
			local e = a * turn - v[6]
			if e > 0 and e < 2.6 then
				best = min(best, abs(off - e * 0.55 * turn) / (w * 0.6 * (1 - e / 2.6) + 0.001))
			end
		end
		return best
	end

	local function shade(at, x, y, z, nx, ny, nz, cr, cg, cb, shiny, cover, shine, ao)
		local long = 1 / max(1e-6, sqrt(nx * nx + ny * ny + nz * nz))
		nx, ny, nz = nx * long, ny * long, nz * long
		-- the stone picture from three sides
		local a, b, c = nx * nx, ny * ny, nz * nz
		a, b, c = a * a * abs(nx), b * b * abs(ny), c * c * abs(nz)
		local all = 1 / (a + b + c)
		local X, Y, Z = floor(x * FULL), floor(y * FULL), floor(z * FULL)
		local r, l, k = 0, 0, 0
		if a * all > 0.03 then
			local u, v = Z % 512, Y % 512
			local q = (v // 2) * 256 + u // 2
			r += a * buffer.readu8(tone, v * 512 + u)
			l += a * buffer.readu8(stroke, q)
			k += a * buffer.readu8(crack, q)
		end
		if b * all > 0.03 then
			local u, v = X % 512, Z % 512
			local q = (v // 2) * 256 + u // 2
			r += b * buffer.readu8(tone, v * 512 + u)
			l += b * buffer.readu8(stroke, q)
			k += b * buffer.readu8(crack, q)
		end
		if c * all > 0.03 then
			local u, v = X % 512, Y % 512
			local q = (v // 2) * 256 + u // 2
			r += c * buffer.readu8(tone, v * 512 + u)
			l += c * buffer.readu8(stroke, q)
			k += c * buffer.readu8(crack, q)
		end
		all /= 63
		r, l, k = r * all, l * all, k * all
		local wide, fine = clamp(0.5 + 0.8 * noise(x * 0.3, y * 0.3, z * 0.3 + 5.5), 0, 1), clamp(0.5 + 0.8 * noise(x * 1.1 + 9.1, y * 1.1, z * 1.1), 0, 1)

		local rock = 1 - rise(0.35, 0.6, shiny)
		cr, cg, cb = cr * cr, cg * cg, cb * cb
		local grey, more, dim = cr * 0.3 + cg * 0.59 + cb * 0.11, 1.22 - 0.12 * rock, 0.74 + 0.1 * rock
		cr, cg, cb = max(0, grey + (cr - grey) * more) * dim, max(0, grey + (cg - grey) * more) * dim, max(0, grey + (cb - grey) * more) * dim
		if cover > -0.5 and #veins > 0 then
			local far = seams(x, y, z, nx, ny, nz)
			if far < 6 then
				local q = far + (r - 0.5) * 0.9 + (wide - 0.5) * 0.5
				local ore = 1 - rise(0.8, 1.2, q)
				local host = (1 - rise(1, 1.6 + 3 * fine * fine, q + (r - 0.5) * 0.3)) * (0.35 + 0.8 * wide) * 0.6
				local rim = rise(0.9, 1.25, q) * (1 - rise(1.3, 1.9, q))
				local t = 0.45 + 0.55 * r
				cr, cg, cb = cr + (trimR * t - cr) * host, cg + (trimG * t - cg) * host, cb + (trimB * t - cb) * host
				local edge = 1 - rim * 0.5
				cr, cg, cb = cr * edge, cg * edge, cb * edge
				if ore > 0.01 then
					local grain = noise(floor(x * 5 + r) + 0.37, floor(y * 3.4 + l) + 0.71, floor(z * 5 + k) + 0.13) -- small crystals side by side
					t = clamp(0.55 + grain * 0.8 + (r - 0.5) * 0.5, 0, 1)
					cr += ((deepR + (oreR - deepR) * t) * 0.92 - cr) * ore
					cg += ((deepG + (oreG - deepG) * t) * 0.92 - cg) * ore
					cb += ((deepB + (oreB - deepB) * t) * 0.92 - cb) * ore
					shiny += (0.72 - shiny) * ore
					rock *= 1 - ore
					shine += ore * d.glow * (0.4 + grain * 0.5)
				end
			end
		end
		local hard = strokes * rock
		local t
		t = 1 + (0.55 + 0.87 * r - 1) * hard
		cr, cg, cb = cr * t, cg * t, cb * t
		t = l * hard * 0.6
		cr, cg, cb = cr + (cr * 0.5 + 0.03) * t, cg + (cg * 0.5 + 0.03) * t, cb + (cb * 0.5 + 0.03) * t
		t = (1 - k * hard * 0.6) * (0.42 + 0.58 * ao)
		cr, cg, cb = cr * t, cg * t, cb * t
		if cover > 0.02 then
			local grown = clamp((cover + (r - 0.5) * 0.55 + (wide - 0.5) * 0.5 - 0.42) * 7, 0, 1)
			t = 0.4 + 0.65 * (r * 0.6 + fine * 0.4)
			cr, cg, cb = cr + (mossR * t - cr) * grown, cg + (mossG * t - cg) * grown, cb + (mossB * t - cb) * grown
			shiny *= 1 - grown
		end
		buffer.writeu8(out, at * 4, byte(cr))
		buffer.writeu8(out, at * 4 + 1, byte(cg))
		buffer.writeu8(out, at * 4 + 2, byte(cb))
		buffer.writeu8(rough, at, floor((0.95 - 0.8 * clamp(shiny, 0, 1)) * 255))
		if shine > 0.02 then
			bright = true
			buffer.writeu8(glow, at, floor(clamp(shine, 0, 1) * 255))
		end
	end

	-- First what is inside the triangles, then a little past their edges
	local done = buffer.create(size * size)
	for pass = 1, 2 do
		local past = if pass == 1 then 0.001 else max(1.5, PAD * size / Shapes.SIZE + 0.5)
		for _, s in g.solids do
			local v, t = s.mesh.v, s.mesh.i
			if not v[1][14] then
				continue
			end
			for i = 1, #t, 3 do
				if i % 90 == 1 then
					pause()
				end
				local A, B, C = v[t[i] + 1], v[t[i + 1] + 1], v[t[i + 2] + 1]
				local ax, ay, bx, by, cx, cy = A[14] * size - 0.5, A[15] * size - 0.5, B[14] * size - 0.5, B[15] * size - 0.5, C[14] * size - 0.5, C[15] * size - 0.5
				local area = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
				if abs(area) < 1e-6 then
					continue
				end
				-- how much more or less than its share a corner may have: `past` points beyond the side across from it
				local la, lb, lc = -past * sqrt((cx - bx) ^ 2 + (cy - by) ^ 2) / abs(area), -past * sqrt((ax - cx) ^ 2 + (ay - cy) ^ 2) / abs(area), -past * sqrt((bx - ax) ^ 2 + (by - ay) ^ 2) / abs(area)
				for py = max(0, math.ceil(min(ay, by, cy) - past)), min(size - 1, floor(max(ay, by, cy) + past)) do
					for px = max(0, math.ceil(min(ax, bx, cx) - past)), min(size - 1, floor(max(ax, bx, cx) + past)) do
						local at = py * size + px
						if buffer.readu8(done, at) ~= 0 then
							continue
						end
						local p = ((bx - px) * (cy - py) - (by - py) * (cx - px)) / area
						local q = ((cx - px) * (ay - py) - (cy - py) * (ax - px)) / area
						local o = 1 - p - q
						if p < la or q < lb or o < lc then
							continue
						end
						buffer.writeu8(done, at, 1)
						shade(at, A[1] * p + B[1] * q + C[1] * o, A[2] * p + B[2] * q + C[2] * o, A[3] * p + B[3] * q + C[3] * o, A[4] * p + B[4] * q + C[4] * o, A[5] * p + B[5] * q + C[5] * o, A[6] * p + B[6] * q + C[6] * o,
							A[7] * p + B[7] * q + C[7] * o, A[8] * p + B[8] * q + C[8] * o, A[9] * p + B[9] * q + C[9] * o, A[10] * p + B[10] * q + C[10] * o, A[11] * p + B[11] * q + C[11] * o, A[12] * p + B[12] * q + C[12] * o, A[13] * p + B[13] * q + C[13] * o)
					end
				end
			end
		end
	end

	-- The strips
	local by = size / Shapes.SIZE
	for i, e in Shapes.strips(d) do
		local left, top, wide, high = Shapes.strip(i)
		for px = left * by, (left + wide) * by - 1 do
			local t = clamp((px + 0.5 - (left + 8) * by) / ((wide - 16) * by), 0, 1)
			local c = e[1]:Lerp(e[2], t)
			local shine = e[4] + (e[5] - e[4]) * t
			bright = bright or shine > 0.02
			for py = top * by, (top + high) * by - 1 do
				local at = py * size + px
				-- (a little brighter than in the browser, whose sky adds to what is polished)
				buffer.writeu8(out, at * 4, clamp(floor(c.X * 255 + 0.5), 0, 255))
				buffer.writeu8(out, at * 4 + 1, clamp(floor(c.Y * 255 + 0.5), 0, 255))
				buffer.writeu8(out, at * 4 + 2, clamp(floor(c.Z * 255 + 0.5), 0, 255))
				buffer.writeu8(rough, at, floor((0.95 - 0.8 * e[3]) * 255))
				buffer.writeu8(glow, at, floor(clamp(shine, 0, 1) * 255))
			end
		end
	end

	-- Rough and bright in half the size, as pictures
	local half = size // 2
	local function small(from: buffer): buffer
		local to = buffer.create(half * half * 4)
		for y = 0, half - 1 do
			if y % 32 == 0 then
				pause()
			end
			for x = 0, half - 1 do
				local at = y * 2 * size + x * 2
				local v = (buffer.readu8(from, at) + buffer.readu8(from, at + 1) + buffer.readu8(from, at + size) + buffer.readu8(from, at + size + 1)) // 4
				buffer.writeu32(to, (y * half + x) * 4, 0xff000000 + v * 0x10101)
			end
		end
		return to
	end
	return out, small(rough), if bright then small(glow) else nil
end

return Paint
