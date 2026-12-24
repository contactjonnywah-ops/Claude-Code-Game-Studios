--!strict
-- The colour engine of ../index.html in Luau. test.mjs checks that both give the same colours.
local Colour = {}

type RGB = { number }
local S = 32

local function sat(v: number): number
	return if v < 0 then 0 elseif v > 1 then 1 else v
end
local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end
local function step(a: number, b: number, v: number): number
	v = sat((v - a) / (b - a))
	return v * v * (3 - 2 * v)
end
local function luma(c: RGB): number
	return c[1] * 0.2126 + c[2] * 0.7152 + c[3] * 0.0722
end
local function map(c: RGB, f: (number, number) -> number): RGB
	return { f(c[1], 1), f(c[2], 2), f(c[3], 3) }
end
local function mix(a: RGB, b: RGB, t: number): RGB
	return { lerp(a[1], b[1], t), lerp(a[2], b[2], t), lerp(a[3], b[3], t) }
end
local function unit(hex: string): RGB
	return { tonumber(hex:sub(2, 3), 16) :: number / 255, tonumber(hex:sub(4, 5), 16) :: number / 255, tonumber(hex:sub(6, 7), 16) :: number / 255 }
end
local function toned(c: RGB, low: RGB, high: RGB, k: number): RGB
	local y = luma(c)
	local t = mix(low, high, step(0, 0.55, y))
	local ty = luma(t)
	if ty == 0 then
		ty = 1e-3
	end
	return mix(c, map(t, function(v)
		return v / ty * y
	end), k * (1 - math.abs(2 * y - 1) ^ 4 * 0.7))
end
local function gray(c: RGB, k: number): RGB
	local y = luma(c)
	return map(c, function(v)
		return y + (v - y) * k
	end)
end
local function con(c: RGB, k: number): RGB
	return map(c, function(v)
		return 0.5 + (v - 0.5) * k
	end)
end
local function curve(v: number): number
	v = sat(v)
	return v * v * (3 - 2 * v)
end

local FILMS: { [string]: (RGB) -> RGB } = {
	["None"] = function(c)
		return c
	end,
	["Teal and orange"] = function(c)
		return con(toned(gray(c, 1.12), { 0.10, 0.42, 0.52 }, { 1, 0.66, 0.40 }, 0.42), 1.1)
	end,
	["Golden film"] = function(c)
		return map(con(toned(c, { 0.42, 0.28, 0.20 }, { 1, 0.80, 0.48 }, 0.34), 0.96), function(v, i)
			return v * ({ 1.04, 1, 0.9 })[i] + 0.015
		end)
	end,
	["Faded film"] = function(c)
		return map(gray(c, 0.78), function(v, i)
			return ({ 0.09, 0.085, 0.11 })[i] + v * ({ 0.83, 0.84, 0.78 })[i]
		end)
	end,
	["Bleach bypass"] = function(c)
		local g = curve(luma(c))
		return con(mix(c, { g, g, g }, 0.55), 1.18)
	end,
	["Vivid cartoon"] = function(c)
		local q = map(c, curve)
		local y, s = luma(q), math.max(q[1], q[2], q[3]) - math.min(q[1], q[2], q[3])
		return map(mix(c, map(q, function(v)
			return y + (v - y) * (1.45 - 0.35 * s)
		end), 0.9), function(v)
			return v * 1.02 + 0.01
		end)
	end,
	["Painted wilds"] = function(c)
		local q = toned(c, { 0.30, 0.52, 0.62 }, { 1, 0.90, 0.62 }, 0.3)
		local y = luma(q)
		return map(gray(q, 1.1), function(v)
			return v * (1 - 0.1 * y) + 0.055 * (1 - y)
		end)
	end,
	["Candy"] = function(c)
		return map(toned(gray(c, 1.2), { 0.55, 0.36, 0.80 }, { 1, 0.80, 0.86 }, 0.35), function(v)
			return 0.06 + v * 0.94
		end)
	end,
	["Moonlight"] = function(c)
		local y = luma(c)
		return map(mix(gray(c, 0.45), { y * 0.55, y * 0.78, y * 1.25 }, 0.62), function(v)
			return v * 0.86
		end)
	end,
	["Toxic"] = function(c)
		return con(toned(c, { 0.16, 0.34, 0.12 }, { 0.86, 1, 0.36 }, 0.5), 1.08)
	end,
	["Cross process"] = function(c)
		local r, g, b = sat(c[1]), sat(c[2]), sat(c[3])
		return { curve(r), g * 0.35 + curve(g) * 0.65, 0.14 + b * 0.7 }
	end,
	["Infrared"] = function(c)
		local r, g, b = c[1], c[2], c[3]
		return mix(c, { g * 1.15 + 0.12, r * 0.42 + 0.1, b * 0.7 + 0.2 }, sat((g - math.max(r * 0.85, b)) * 4))
	end,
	["Sepia"] = function(c)
		local y = luma(c) ^ 0.95
		return { y * 1.05 + 0.04, y * 0.88 + 0.025, y * 0.68 }
	end,
	["Noir"] = function(c)
		local y = curve(c[1] * 0.4 + c[2] * 0.45 + c[3] * 0.15)
		return { y, y, y * 1.02 }
	end,
}

-- Reads a colour out of a 32 x 32 x 32 LUT, blending between neighbours
local function sample(lut: buffer, c: RGB): RGB
	local i, t = {}, {}
	for k = 1, 3 do
		local f = sat(c[k]) * (S - 1)
		i[k] = math.min(S - 2, math.floor(f))
		t[k] = f - i[k]
	end
	local out = { 0, 0, 0 }
	for k = 0, 7 do
		local x, y, z = k % 2, k // 2 % 2, k // 4
		local w = (if x == 1 then t[1] else 1 - t[1]) * (if y == 1 then t[2] else 1 - t[2]) * (if z == 1 then t[3] else 1 - t[3])
		if w > 0 then
			local at = ((i[3] + z) * S * S + (i[2] + y) * S + i[1] + x) * 3
			for j = 1, 3 do
				out[j] += buffer.readu8(lut, at + j - 1) / 255 * w
			end
		end
	end
	return out
end

-- The whole colour chain for one pixel, 0 to 1 in and out. own: a LUT for "Your own".
function Colour.grader(p: any, own: buffer?): (RGB) -> RGB
	local film = if p.lut == "Your own" and own
		then function(c: RGB): RGB
			return sample(own, c)
		end
		else FILMS[p.lut] or FILMS["None"]
	local low, high, shade = unit(p.low), unit(p.high), unit(p.shade)
	local warm = { 1 + 0.22 * p.temp + 0.08 * p.tint, 1 - 0.16 * p.tint, 1 - 0.26 * p.temp + 0.08 * p.tint }
	local wl = luma(warm)
	local slope = if p.contrast < 0 then 1 + p.contrast * 0.8 else 1 + p.contrast * 1.6
	return function(c)
		if p.lut ~= "None" and p.lutMix > 0 then
			c = mix(c, map(film(c), sat), p.lutMix)
		end
		if p.temp ~= 0 or p.tint ~= 0 then
			c = map(c, function(v, i)
				return v * warm[i] / wl
			end)
		end
		if p.gamma ~= 1 then
			c = map(c, function(v)
				return sat(v) ^ (1 / p.gamma)
			end)
		end
		c = map(c, function(v)
			v = 0.5 + (v - 0.5) * slope + p.bright * 0.6
			return if p.shoulder > 0 and v > 0.6 then lerp(v, 0.6 + 0.4 * (1 - math.exp(-(v - 0.6) / 0.4)), p.shoulder) else v
		end)
		local k = 1 + p.saturation * (if p.saturation > 0 then 1.2 else 1)
		if p.vibrance ~= 0 then
			k *= 1 + p.vibrance * (1 - sat(math.max(c[1], c[2], c[3]) - math.min(c[1], c[2], c[3]))) * 0.9
		end
		if k ~= 1 then
			c = gray(c, k)
		end
		if p.split > 0 then
			c = toned(map(c, sat), low, high, p.split * 0.8)
		end
		c = map(c, sat)
		if p.bands > 1 then
			local y, n = math.max(luma(c), 1e-3), p.bands
			local t = y ^ 0.75 * n
			local f = math.min(math.floor(t), n - 1)
			local e, u = 0.5 * p.bandSoft + 0.02, t - f
			local q = (f + 0.5 + (if f < n - 1 then 0.5 * step(1 - e, 1, u) else 0) - (if f > 0 then 0.5 * (1 - step(0, e, u)) else 0)) / n
			local b = q ^ (1 / 0.75)
			local flat = map(c, function(v)
				return v * b / y
			end)
			local over = math.max(1, flat[1], flat[2], flat[3])
			flat = map(flat, function(v)
				return v / over
			end)
			local d = 1 - step(0.15, 0.62, b)
			c = mix(c, mix(flat, map(flat, function(v, i)
				return v * shade[i] * 1.5
			end), d * p.shadeMix), p.bandMix)
		end
		if p.fade > 0 then
			c = map(c, function(v)
				return p.fade + v * (1 - p.fade)
			end)
		end
		return map(c, sat)
	end
end

-- 32 cubed colours, 3 bytes each: red fastest, then green, then blue
function Colour.bake(fn: (RGB) -> RGB): buffer
	local out, at = buffer.create(S * S * S * 3), 0
	for b = 0, S - 1 do
		for g = 0, S - 1 do
			for r = 0, S - 1 do
				local c = fn({ r / 31, g / 31, b / 31 })
				for j = 1, 3 do
					buffer.writeu8(out, at, math.floor(sat(c[j]) * 255 + 0.5))
					at += 1
				end
			end
		end
	end
	return out
end

-- The closest Brightness, Contrast, Saturation and TintColor, for places without LUTs, and how far off they are
function Colour.fit(p: any, own: buffer?): ({ number }, number)
	local grade, points = Colour.grader(p, own), {}
	for b = 0, 6 do
		for g = 0, 6 do
			for r = 0, 6 do
				local c = { r / 6, g / 6, b / 6 }
				local t = grade(c)
				table.insert(points, { c[1], c[2], c[3], t[1], t[2], t[3], luma(c), 0.25 + (1 - math.max(c[1], c[2], c[3]) + math.min(c[1], c[2], c[3])) ^ 2 * 3 })
			end
		end
	end
	local function score(q: { number }): number
		local sum, weight = 0, 0
		for _, v in points do
			local y, k = v[7], v[8]
			for j = 1, 3 do
				local o = sat(((y + (v[j] - y) * (1 + q[3])) * q[3 + j] - 0.5) * (1 + q[2]) + 0.5 + q[1]) - v[3 + j]
				sum += o * o * k
			end
			weight += 3 * k
		end
		return sum / weight
	end
	local limit = { { -1, 1 }, { -1, 2 }, { -1, 2 }, { 0, 1 }, { 0, 1 }, { 0, 1 } }
	local q, h = { 0, 0, 0, 1, 1, 1 }, { 0.16, 0.3, 0.3, 0.2, 0.2, 0.2 }
	local best = score(q)
	for _ = 1, 90 do
		if math.max(table.unpack(h)) <= 0.002 then
			break
		end
		for k = 1, 6 do
			local hit = false
			for _, sign in { 1, -1 } do
				local n = table.clone(q)
				n[k] = math.clamp(n[k] + sign * h[k], limit[k][1], limit[k][2])
				local e = score(n)
				if e < best then
					best, q, hit = e, n, true
					break
				end
			end
			h[k] *= if hit then 1.25 else 0.55
		end
	end
	return q, math.sqrt(best)
end

local LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

function Colour.encode(data: buffer): string -- base64; the length has to be a multiple of 3
	local out = buffer.create(buffer.len(data) // 3 * 4)
	for i = 0, buffer.len(data) // 3 - 1 do
		local bits = buffer.readu8(data, i * 3) * 65536 + buffer.readu8(data, i * 3 + 1) * 256 + buffer.readu8(data, i * 3 + 2)
		for j = 0, 3 do
			buffer.writeu8(out, i * 4 + j, string.byte(LETTERS, bits // 64 ^ (3 - j) % 64 + 1) :: number)
		end
	end
	return buffer.tostring(out)
end

function Colour.decode(text: string): buffer?
	if #text ~= S * S * S * 4 or text:find("[^%w+/]") then
		return nil
	end
	local value, out = {}, buffer.create(S * S * S * 3)
	for i = 1, 64 do
		value[string.byte(LETTERS, i)] = i - 1
	end
	for i = 0, #text // 4 - 1 do
		local a, b, c, d = string.byte(text, i * 4 + 1, i * 4 + 4)
		local bits = value[a] * 262144 + value[b] * 4096 + value[c] * 64 + value[d]
		buffer.writeu8(out, i * 3, bits // 65536)
		buffer.writeu8(out, i * 3 + 1, bits // 256 % 256)
		buffer.writeu8(out, i * 3 + 2, bits % 256)
	end
	return out
end

-- One colour through a look, as text: "#c98f62" in, "#d8a06b" out
function Colour.through(grade: (RGB) -> RGB, hex: string): string
	local c = grade(unit(hex))
	return string.format("#%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end

return Colour
