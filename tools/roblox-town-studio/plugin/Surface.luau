--!native
--!optimize 2
-- The one picture that all buildings share: wood, stone, tiles and so on, each in its own part of it. build.mjs packs the pictures that
-- the browser version paints; a picture of your own takes the place of one of them.
local L = require(script.Parent.Lists)
local Shape = require(script.Parent.Shape)
local Surface = {}
Surface.SIZE = 1024
local LEVELS = 64
local floor, min, max, abs = math.floor, math.min, math.max, math.abs

-- text: what squeeze.mjs wrote. list: { { name, size, red, green, blue }, ... }. Returns { [name] = { size, grey, tint } }
function Surface.unpack(text: string, list: { any }): any
	text = string.gsub(text, "~", "]") -- a ] could end the text too early where it is written down
	local chances, range, code, at = table.create(256, 1024), 4294967295, 0, 0
	local held, count = {}, 0
	local function byte(): number
		if count == 0 then
			local a, b, c, d = string.byte(text, at + 1, at + 4)
			local v = if a then (a - 48) * 262144 + (b - 48) * 4096 + (c - 48) * 64 + d - 48 else 0
			at += 4
			held[3], held[2], held[1], count = v // 65536, v // 256 % 256, v % 256, 3
		end
		local v = held[count]
		count -= 1
		return v
	end
	for _ = 1, 4 do
		code = code * 256 + byte()
	end
	local function bit(i: number): boolean
		local p = chances[i]
		local b = range // 2048 * p
		local on = code >= b
		if on then
			range -= b
			code -= b
			chances[i] = p - p // 32
		else
			range = b
			chances[i] = p + (2048 - p) // 32
		end
		while range < 16777216 do
			range *= 256
			code = code * 256 + byte()
		end
		return on
	end
	local out = {}
	for _, picture in list do
		local n = picture[2]
		local g = buffer.create(n * n)
		for y = 0, n - 1 do
			L.pulse()
			for x = 0, n - 1 do
				local k = y * n + x
				local a = if x > 0 then buffer.readu8(g, k - 1) else 32
				local b = if y > 0 then buffer.readu8(g, k - n) else a
				local c = if x > 0 and y > 0 then buffer.readu8(g, k - n - 1) else b
				local guess = if c >= max(a, b) then min(a, b) elseif c <= min(a, b) then max(a, b) else a + b - c
				local i = min(7, abs(a - c) + abs(b - c)) * 32 + 1
				if bit(i) then
					local less, m = bit(i + 1), 0
					while bit(i + 2 + min(m, 29)) do
						m += 1
					end
					guess += if less then -m - 1 else m + 1
				end
				buffer.writeu8(g, k, guess)
			end
		end
		out[picture[1]] = { size = n, grey = g, tint = { picture[3], picture[4], picture[5] } }
	end
	return out
end

-- pictures: from unpack. own: { [surface] = { w, h, data = red, green, blue, alpha } }. roof: "tile" or "thatch". Returns the picture as red, green, blue, alpha.
function Surface.paint(pictures: any, own: any, roof: string): buffer
	local N = Surface.SIZE
	local out = buffer.create(N * N * 4)
	for name, cell in Shape.CELLS do
		local kind = if name == "roof" then roof else name
		local mine, art = own[kind], pictures[kind]
		local w = cell[3] * N // 4
		local x0, y0 = cell[1] * N // 4, cell[2] * N // 4
		for y = 0, w - 1 do
			L.pulse()
			local v = (((y + 0.5) / w - Shape.EDGE) / (1 - 2 * Shape.EDGE)) % 1
			for x = 0, w - 1 do
				local u = (((x + 0.5) / w - Shape.EDGE) / (1 - 2 * Shape.EDGE)) % 1
				local o = ((y0 + y) * N + x0 + x) * 4
				if mine then -- the average of what falls into this point, so a large picture does not sparkle
					local r, g, b = 0, 0, 0
					for j = 0, 1 do
						for i = 0, 1 do
							local k = (floor((v + j * 0.5 / w) % 1 * mine.h) * mine.w + floor((u + i * 0.5 / w) % 1 * mine.w)) * 4
							r += buffer.readu8(mine.data, k)
							g += buffer.readu8(mine.data, k + 1)
							b += buffer.readu8(mine.data, k + 2)
						end
					end
					buffer.writeu8(out, o, r // 4)
					buffer.writeu8(out, o + 1, g // 4)
					buffer.writeu8(out, o + 2, b // 4)
				else
					local n = art.size
					local fx, fy = u * n - 0.5, v * n - 0.5
					local i, j = floor(fx), floor(fy)
					local p, q = fx - i, fy - j
					local i0, i1, j0, j1 = i % n, (i + 1) % n, j % n * n, (j + 1) % n * n
					local g = art.grey
					local s = ((buffer.readu8(g, j0 + i0) * (1 - p) + buffer.readu8(g, j0 + i1) * p) * (1 - q) + (buffer.readu8(g, j1 + i0) * (1 - p) + buffer.readu8(g, j1 + i1) * p) * q) * 255 / (LEVELS - 1)
					buffer.writeu8(out, o, min(255, floor(s * art.tint[1] + 0.5)))
					buffer.writeu8(out, o + 1, min(255, floor(s * art.tint[2] + 0.5)))
					buffer.writeu8(out, o + 2, min(255, floor(s * art.tint[3] + 0.5)))
				end
				buffer.writeu8(out, o + 3, 255)
			end
		end
	end
	for y = 0, floor(N * Shape.EDGE / 2) - 1 do -- the white corner
		buffer.fill(out, y * N * 4, 255, floor(N * Shape.EDGE / 2) * 4)
	end
	return out
end

return Surface
