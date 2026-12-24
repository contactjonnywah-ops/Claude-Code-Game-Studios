--!native
--!optimize 2
--[[
	Painted textures: a port of paintTexture() and paintRock() in ../index.html, with a small painter in place of the
	browser's canvas. Uses no Roblox services. Pictures are 512 x 512 buffers of red, green, blue and alpha bytes.
]]
local Paint = {}

local Flora = require(script.Parent:WaitForChild("Flora"))
local SIZE = 512
local H = SIZE / 2
Paint.SIZE = SIZE

local TAU, GOLD = math.pi * 2, 2.399963
local sin, cos, floor, ceil, max, min = math.sin, math.cos, math.floor, math.ceil, math.max, math.min
local readu8, writeu8 = buffer.readu8, buffer.writeu8
local vec = vector.create -- colours, 0 to 255

local function clamp(v, a, b)
	return if v < a then a elseif v > b then b else v
end

local function blend(a, b, t)
	return a + (b - a) * t
end

local function rgb(hex)
	return vec(tonumber(string.sub(hex, 2, 3), 16), tonumber(string.sub(hex, 4, 5), 16), tonumber(string.sub(hex, 6, 7), 16))
end
Paint.rgb = rgb

---------------------------------------------------------------- Painter

local pixels -- the picture being painted
local cx, cy, ca, sa = 0, 0, 1, 0 -- where points go: turned, then moved
local left, right, top, bottom = 0, SIZE, 0, SIZE -- nothing is painted outside this box
local atop = false -- paint only where there already is paint
local cover = table.create(SIZE + 2, 0)

local function clip(x, y, w, h)
	left, right, top, bottom = x, x + w, y, y + h
end

local function place(x, y, angle)
	cx, cy, ca, sa = x, y, cos(angle), sin(angle)
end

local function dab(i, r, g, b, a)
	local under = readu8(pixels, i + 3) / 255
	if atop then
		a *= under
	end
	local out = a + under * (1 - a)
	if out <= 0 then
		return
	end
	local k = a / out
	local function mix(j, v)
		local was = readu8(pixels, i + j)
		writeu8(pixels, i + j, clamp(was + (v - was) * k + 0.5, 0, 255))
	end
	mix(0, r)
	mix(1, g)
	mix(2, b)
	if not atop then
		writeu8(pixels, i + 3, min(255, out * 255 + 0.5))
	end
end

-- Fills a closed outline { x1, y1, x2, y2, ... } with smooth edges
local function fill(points, colour, alpha)
	local n, xs, ys = #points // 2, {}, {}
	local y0, y1, x0, x1 = math.huge, -math.huge, math.huge, -math.huge
	for i = 1, n do
		local px, py = points[i * 2 - 1], points[i * 2]
		local x, y = cx + px * ca - py * sa, cy + px * sa + py * ca
		xs[i], ys[i] = x, y
		x0, x1, y0, y1 = min(x0, x), max(x1, x), min(y0, y), max(y1, y)
	end
	if x1 <= left or x0 >= right then
		return
	end
	local r, g, b = colour.X, colour.Y, colour.Z
	local first, last = max(left, floor(x0)), min(right - 1, floor(x1))
	local cuts = {}
	for row = max(top, floor(y0)), min(bottom - 1, floor(y1)) do
		for k = first - left + 1, last - left + 1 do
			cover[k] = 0
		end
		for sub = 0, 3 do
			local y, count = row + 0.125 + sub * 0.25, 0
			local j = n
			for i = 1, n do
				local ya, yb = ys[i], ys[j]
				if (ya > y) ~= (yb > y) then
					count += 1
					cuts[count] = xs[i] + (y - ya) / (yb - ya) * (xs[j] - xs[i])
				end
				j = i
			end
			for i = 2, count do -- few crossings, so insertion sort
				local v, k = cuts[i], i - 1
				while k > 0 and cuts[k] > v do
					cuts[k + 1] = cuts[k]
					k -= 1
				end
				cuts[k + 1] = v
			end
			for i = 1, count - 1, 2 do
				local a, z = max(cuts[i], left), min(cuts[i + 1], right)
				if z > a then
					for x = floor(a), min(last, ceil(z) - 1) do
						local k = x - left + 1
						cover[k] += (min(z, x + 1) - max(a, x)) * 0.25
					end
				end
			end
		end
		for x = first, last do
			local c = cover[x - left + 1]
			if c > 0.002 then
				dab((row * SIZE + x) * 4, r, g, b, min(1, c) * alpha)
			end
		end
	end
end

-- Adds a curve to an outline, from its last point through one or two control points
local function curve(path, x1, y1, x2, y2, x3, y3)
	local x0, y0 = path[#path - 1], path[#path]
	if not x3 then -- one control point
		x1, y1, x2, y2, x3, y3 = x0 + (x1 - x0) * 2 / 3, y0 + (y1 - y0) * 2 / 3, x2 + (x1 - x2) * 2 / 3, y2 + (y1 - y2) * 2 / 3, x2, y2
	end
	for i = 1, 8 do
		local t = i / 8
		local s = 1 - t
		local a, b, c, d = s * s * s, 3 * s * s * t, 3 * s * t * t, t * t * t
		table.insert(path, a * x0 + b * x1 + c * x2 + d * x3)
		table.insert(path, a * y0 + b * y1 + c * y2 + d * y3)
	end
	return path
end

-- A line of one width along a path, with round ends when `round` is set
local function stroke(path, width, colour, alpha, round)
	local n, half, out = #path // 2, width / 2, {}
	local function side(from, to, way)
		for i = from, to, way do
			local a, b = max(1, i - 1), min(n, i + 1)
			local dx, dy = path[b * 2 - 1] - path[a * 2 - 1], path[b * 2] - path[a * 2]
			local l = math.sqrt(dx * dx + dy * dy)
			if l > 0 then
				table.insert(out, path[i * 2 - 1] - dy / l * half * way)
				table.insert(out, path[i * 2] + dx / l * half * way)
				if round and i == to then
					for k = 1, 3 do -- half a circle around the end
						local turn = math.atan2(dx * way, -dy * way) - k * math.pi / 4
						table.insert(out, path[i * 2 - 1] + cos(turn) * half)
						table.insert(out, path[i * 2] + sin(turn) * half)
					end
				end
			end
		end
	end
	side(1, n, 1)
	side(n, 1, -1)
	fill(out, colour, alpha)
end

local function box(x, y, w, h, colour, alpha)
	fill({ x, y, x + w, y, x + w, y + h, x, y + h }, colour, alpha)
end

---------------------------------------------------------------- Pictures of your own

-- Copies a picture { size = Vector2-like, data = buffer } over a square, turned a quarter or flipped upside down
local function paste(picture, x0, y0, w, h, way)
	local pw, ph = picture.w, picture.h
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local u, v = (x + 0.5) / w, (y + 0.5) / h
			if way == "turn" then
				u, v = v, 1 - u
			elseif way == "flip" then
				v = 1 - v
			end
			-- average of a few points, so large pictures shrink without speckle
			local r, g, b, a = 0, 0, 0, 0
			for k = 0, 3 do
				local px = clamp(floor((u + (k % 2 - 0.5) / w / 2) * pw), 0, pw - 1)
				local py = clamp(floor((v + (k // 2 - 0.5) / h / 2) * ph), 0, ph - 1)
				local i = (py * pw + px) * 4
				local alpha = readu8(picture.data, i + 3)
				r += readu8(picture.data, i) * alpha
				g += readu8(picture.data, i + 1) * alpha
				b += readu8(picture.data, i + 2) * alpha
				a += alpha
			end
			if a > 0 then
				dab(((y0 + y) * SIZE + x0 + x) * 4, r / a, g / a, b / a, a / 1020)
			end
		end
	end
end

local function wipe(x, y, w, h)
	for row = y, y + h - 1 do
		buffer.fill(pixels, (row * SIZE + x) * 4, 0, w * 4)
	end
end

local function begin()
	pixels = buffer.create(SIZE * SIZE * 4)
	atop = false
	clip(0, 0, SIZE, SIZE)
	place(0, 0, 0)
end

---------------------------------------------------------------- Plant sheets

--[[
	The texture sheet of a plant. kind = { group, art }. pictures may hold leaf, bark and blade: a leaf has its stem at the
	bottom, a blade its root. Returns the pixels. The picture has see-through parts only when kind.art is not "none".
]]
function Paint.sheet(plant, kind, pictures, pause)
	begin()
	local r = Flora.rng(plant.vary * 31 + 5)
	local art, light, dark, accent, bark = kind.art, rgb(plant.light), rgb(plant.dark), rgb(plant.accent), rgb(plant.bark)
	local function tone(k) -- shade, light, then a touch of the accent
		return if k < 0.8 then blend(dark, light, k / 0.8) else blend(light, accent, (k - 0.8) * 1.6)
	end
	local ox = 0
	local function leaf(x, y, a, L, w, k, tip)
		tip = tip or 0.5
		place(ox + x, y, a)
		local lower = curve(curve({ 0, 0 }, L * 0.25, -w, L * tip + L * 0.2, -w * 0.9, L, 0), L * tip + L * 0.2, w * 0.9, L * 0.25, w, 0, 0)
		fill(lower, tone(k), 1)
		fill(curve({ 0, 0, L, 0 }, L * tip + L * 0.2, w * 0.9, L * 0.25, w, 0, 0), tone(k - 0.16), 0.55)
		stroke({ L * 0.08, 0, L * 0.82, 0 }, max(1, w * 0.13), tone(k + 0.2), 0.7, true)
	end
	local function cell(k, draw)
		pause()
		ox = k * H
		clip(ox, 0, H, H)
		place(ox, 0, 0)
		draw()
	end

	if art == "round" or art == "willow" or art == "petal" then
		for side = 0, 1 do
			cell(side, function()
				if side == 1 and art == "willow" then
					for _, y in { H * 0.28, H * 0.52, H * 0.76 } do
						place(ox, 0, 0)
						stroke(curve({ 0, y }, H * 0.3, y - 10, H * 0.6, y + 12, H * 0.94, y), 3, tone(0.3), 1, true)
						for i = 0, 23 do
							local s = i / 24
							local up = if i % 2 == 1 then 1 else -1
							leaf(H * 0.94 * s, y + sin(s * 5) * 5, up * (0.55 + 0.25 * r()), H * (0.17 - 0.07 * s), 7, 0.25 + 0.55 * r() + 0.2 * s)
						end
					end
					return
				end
				local petal = art == "petal"
				local n = if petal then 58 else 84
				for i = 0, n - 1 do
					local s = i / n
					local a = s * n * GOLD + side
					local d = (1 - s) ^ 0.62 * H * (0.27 + 0.075 * sin(a * 3 + side * 2) + 0.05 * sin(a * 5 + 1))
					local L = H * (if petal then 0.085 else 0.125) * (0.8 + 0.45 * r())
					local x, y = H / 2 + cos(a) * d, H / 2 + sin(a) * d
					local lit = (if petal then 0.38 + 0.22 * s else 0.14 + 0.5 * s) + 0.36 * r() - 0.16 * sin(a)
					if petal then
						for j = 0, 4 do
							leaf(x, y, a + j * TAU / 5, L * 0.85, L * 0.36, clamp(lit + 0.08 * (j % 2), 0, 1), 0.65)
						end
						place(ox + x, y, 0)
						local ring = {}
						for j = 0, 7 do
							table.insert(ring, cos(j / 8 * TAU) * L * 0.1)
							table.insert(ring, sin(j / 8 * TAU) * L * 0.1)
						end
						fill(ring, blend(dark, light, 0.35), 1)
					else
						leaf(x - cos(a) * L * 0.4, y - sin(a) * L * 0.4, a + (r() - 0.5) * 2.4, L, L * 0.37, clamp(lit, 0, 1))
					end
				end
			end)
		end
	elseif art == "pine" then
		for side = 0, 1 do
			cell(side, function()
				local y = H / 2
				for q = 0, 2 do
					for i = 0, 45 do
						local s = i / 46
						local half = H * 0.44 * sin(math.pi * clamp(0.2 + 0.72 * s, 0, 1)) ^ 0.8 * (1 - 0.12 * q)
						local up, bx, L = if i % 2 == 1 then 1 else -1, H * (0.02 + 0.9 * s), half * (0.8 + 0.25 * r())
						local colour = tone(clamp(0.1 + 0.3 * q + 0.25 * r(), 0, 1))
						stroke(curve({ bx, y }, bx + L * 0.42, y + up * L * 0.62, bx + L * (0.34 + 0.1 * r()), y + up * L), 6.5 - q * 1.2, colour, 1, true)
					end
				end
				stroke({ 0, y, H * 0.9, y }, 6, blend(bark, dark, 0.4), 1, true)
			end)
		end
	elseif art == "palm" or art == "fern" then
		cell(0, function()
			local y, palm = H / 2, art == "palm"
			local n = if palm then 24 else 17
			for up = -1, 1, 2 do
				for i = 0, n - 1 do
					local s = i / n
					local L = H * (if palm then 0.46 else 0.4) * sin(math.pi * clamp(0.16 + 0.8 * s, 0, 1)) ^ 0.7
					local k = clamp(0.3 + 0.35 * r() + 0.25 * s + (if up < 0 then 0.1 else -0.08), 0, 1)
					leaf(H * (0.03 + 0.86 * s), y, up * (if palm then 0.85 - 0.35 * s else 1.25 - 0.45 * s), L, if palm then 5.5 else 7.5 - 3 * s, k, 0.35)
				end
			end
			place(ox, 0, 0)
			stroke({ 0, y, H * 0.93, y }, 4, tone(0.75), 1, true)
		end)
	elseif art == "broad" then
		cell(0, function()
			local y = H / 2
			fill(curve(curve({ 0, y }, H * 0.2, -H * 0.08, H * 0.8, H * 0.05, H * 0.98, y), H * 0.8, H * 0.95, H * 0.2, H * 1.08, 0, y), tone(0.45), 1)
			atop = true
			for row = 0, H - 1 do -- lighter along the top, darker along the bottom
				local t = (row + 0.5) / H * 2 - 1
				box(0, row, H, 1, if t < 0 then tone(0.75) else tone(0.1), if t < 0 then -t * 0.8 else t * 0.7)
			end
			for i = 1, 7 do
				for up = -1, 1, 2 do
					stroke(curve({ H * i / 9, y }, H * (i / 9 + 0.09), y + up * H * 0.2, H * (i / 9 + 0.2), y + up * H * 0.36), 3, accent, 0.75, true)
				end
			end
			stroke({ 0, y, H * 0.95, y }, 6, accent, 0.75, true)
			atop = false
		end)
	end

	-- Bark: broad vertical strokes; birch is pale with dark dashes, palm has rings
	pause()
	clip(0, H, H, H)
	place(0, 0, 0)
	box(0, H, H, H, bark, 1)
	local pale, ringed = plant.type == "birch", plant.type == "palm"
	for _ = 1, 150 do
		local x = r() * H
		local y = H + r() * H
		local colour = if r() < 0.5 then blend(bark, vec(34, 26, 38), 0.15 + 0.4 * r() * (if pale then 0.35 else 1)) else blend(bark, vec(255, 236, 200), 0.1 + 0.28 * r())
		local width = 3 + r() * 9
		if ringed then
			stroke(curve({ x - 40, y }, x, y + 8, x + 40, y), width, colour, 0.5, true)
		else
			local x1 = x + r() * 10 - 5
			local x2 = x + r() * 14 - 7
			local x3 = x + r() * 16 - 8
			stroke(curve({ x, y }, x1, y + 20, x2, y + 40, x3, y + 50 + r() * 50), width, colour, 0.5, true)
		end
	end
	if pale then
		for _ = 1, 26 do
			local x = r() * H
			local y = H + r() * H
			local w = 10 + r() * 34
			local tall = 2 + r() * 4
			place(x, y, r() * 0.2 - 0.1)
			local ring = {}
			for j = 0, 11 do
				table.insert(ring, cos(j / 12 * TAU) * w / 2)
				table.insert(ring, sin(j / 12 * TAU) * tall)
			end
			fill(ring, vec(52, 44, 46), 0.85)
		end
		place(0, 0, 0)
	elseif ringed then
		for y = H, SIZE - 1, 22 do
			box(0, y, H, 4, blend(bark, vec(50, 36, 30), 0.55), 0.7)
		end
	end

	-- Strips: colours running down the picture, t = 0 at the top
	clip(H, H, H, H)
	local function strip(x, w, stops)
		for row = 0, H - 1 do
			local t = (row + 0.5) / H * (#stops - 1)
			local i = min(#stops - 1, floor(t) + 1)
			local c = blend(stops[i], stops[i + 1], t - i + 1)
			for px = x, x + w - 1 do
				local at = ((H + row) * SIZE + px) * 4
				writeu8(pixels, at, clamp(c.X + 0.5, 0, 255))
				writeu8(pixels, at + 1, clamp(c.Y + 0.5, 0, 255))
				writeu8(pixels, at + 2, clamp(c.Z + 0.5, 0, 255))
				writeu8(pixels, at + 3, 255)
			end
		end
	end
	for c = 0, 15 do -- blades: cool and deep on one side to dry and yellow on the other
		local v = c / 15 * 2 - 1
		local stops = { blend(dark, vec(20, 40, 30), 0.25), dark, blend(dark, light, 0.62), light, blend(light, vec(255, 250, 205), 0.3) }
		for i, s in stops do
			stops[i] = if v < 0 then blend(s, blend(dark, vec(40, 110, 96), 0.35), -v * 0.42) else blend(s, blend(light, vec(226, 190, 104), 0.6), v * 0.5)
		end
		strip(H + c * 4, 4, stops)
	end
	if kind.group == "flower" or plant.type == "mushroom" then
		strip(H + 64, 64, { blend(accent, vec(90, 40, 70), 0.35), accent, accent, blend(accent, vec(255, 255, 240), 0.3) })
	else
		strip(H + 64, 64, { blend(accent, dark, 0.5), accent, blend(accent, vec(255, 250, 220), 0.35) })
	end
	if kind.group == "rock" then
		strip(H + 128, 64, { blend(dark, vec(52, 36, 24), 0.75), blend(dark, vec(70, 50, 30), 0.5) })
	else
		strip(H + 128, 64, { blend(bark, vec(60, 40, 20), 0.35), bark, blend(bark, vec(255, 250, 220), 0.3) })
	end
	strip(H + 192, 64, { blend(dark, vec(20, 34, 44), 0.45), blend(dark, vec(20, 34, 44), 0.15), blend(dark, light, 0.15) })

	-- Your pictures go over the painted ones
	pause()
	local under = blend(dark, light, 0.35)
	if pictures.bark then
		paste(pictures.bark, 0, H, H, H)
	end
	if pictures.blade then
		paste(pictures.blade, H, H, H / 4, H, "flip")
	end
	if pictures.leaf and art ~= "none" then
		local along = art ~= "round" and art ~= "petal"
		for side = 0, 1 do
			if art ~= "willow" or side == 1 then
				wipe(side * H, 0, H, H)
				paste(pictures.leaf, side * H, 0, H, H, if along then "turn" else nil)
			end
		end
		local sum, n = vec(0, 0, 0), 0
		for i = 0, H * H - 1, 7 do
			local at = ((i // H) * SIZE + H + i % H) * 4
			if readu8(pixels, at + 3) > 200 then
				sum, n = sum + vec(readu8(pixels, at), readu8(pixels, at + 1), readu8(pixels, at + 2)), n + 1
			end
		end
		under = if n > 0 then sum / n else under
	end
	for at = 0, SIZE * SIZE * 4 - 4, 4 do -- leaf colour under the clear parts, so edges do not go dark
		if readu8(pixels, at + 3) < 8 then
			writeu8(pixels, at, under.X)
			writeu8(pixels, at + 1, under.Y)
			writeu8(pixels, at + 2, under.Z)
			writeu8(pixels, at + 3, 0)
		end
	end
	return pixels
end

-- Rock paint: repeats in both directions; broad flat strokes, a few cracks with a lit edge
function Paint.rock(plant, pictures, pause)
	begin()
	if pictures.rock then
		paste(pictures.rock, 0, 0, SIZE, SIZE)
		return pixels
	end
	local r, light, dark = Flora.rng(plant.vary * 53 + 17), rgb(plant.accent), rgb(plant.bark)
	local function wrap(x, y, reach, angle, draw)
		for a = -SIZE, SIZE, SIZE do
			for b = -SIZE, SIZE, SIZE do
				if x + a > -reach and x + a < SIZE + reach and y + b > -reach and y + b < SIZE + reach then
					place(x + a, y + b, angle)
					draw()
				end
			end
		end
	end
	box(0, 0, SIZE, SIZE, blend(dark, light, 0.55), 1)
	for i = 0, 619 do
		if i % 60 == 0 then
			pause()
		end
		local s = 1 - i / 620
		local x = r() * SIZE
		local y = r() * SIZE
		local k = clamp(0.55 + 0.32 * sin(y / SIZE * TAU * 2 + sin(x / SIZE * TAU) * 1.4) + (r() - 0.5) * 0.7, 0, 1)
		local w = 10 + s * 44 * r()
		local L = 24 + s * 120 * r()
		local a = (r() - 0.5) * 0.5 + (if r() < 0.22 then math.pi / 2 else 0)
		local colour = if r() < 0.12 then blend(light, vec(196, 170, 120), 0.4) else blend(dark, light, k)
		wrap(x, y, L / 2 + w, a, function()
			local path = curve({ -L / 2, -w / 2 }, 0, -w * 0.62, L / 2, -w * 0.35)
			table.insert(path, L * 0.44)
			table.insert(path, w * 0.4)
			fill(curve(path, 0, w * 0.55, -L * 0.46, w * 0.45), colour, 0.32)
		end)
	end
	for _ = 1, 16 do
		local x = r() * SIZE
		local y = r() * SIZE
		local a = if r() < 0.6 then (r() - 0.5) * 0.5 else math.pi / 2 + (r() - 0.5) * 0.7
		local lit, crack = { 0, 2.5 }, { 0, 0 }
		for k = 1, 5 do
			local px = crack[k * 2 - 1] + 14 + r() * 20
			local py = crack[k * 2] + (r() - 0.5) * 18
			table.insert(crack, px)
			table.insert(crack, py)
			table.insert(lit, px)
			table.insert(lit, py + 2.5)
		end
		wrap(x, y, 180, a, function()
			stroke(lit, 3, blend(light, vec(255, 250, 235), 0.35), 0.4)
			stroke(crack, 2.6, blend(dark, vec(30, 26, 34), 0.45), 0.6)
		end)
	end
	return pixels
end

return Paint
