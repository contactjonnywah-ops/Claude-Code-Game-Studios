--!optimize 2
--[[
	The furniture, drawn by code in the style of Town Studio's buildings and with the same surfaces. Nothing here touches the place.
	A piece stands on y = 0, its middle at x = 0, z = 0, and its front is drawn at +z, which the Kit turns to -z: the way a part looks in Roblox. Its id is "name" or "name:goods", such as "shelf:book"; for what has a chimney "name:height", such as "forge:12".
]]
local L = require(script.Parent.Lists)
for _, name in { "lib", "kit" } do
	require(script.Parent[name])
end
local S = L.town -- the translated generator
local Pieces = {}
local TAU, sin, cos = math.pi * 2, math.sin, math.cos
local hx = S.hx

local C = { oak = hx("#8a5c3b"), light = hx("#bd8a58"), dark = hx("#5f4030"), iron = hx("#4b4a55"), steel = hx("#9aabb8"), brass = hx("#c79a4e"), cream = hx("#f3e6c8"), white = hx("#fbf4e6"), stone = hx("#aba392"), clay = hx("#c4683f"), hay = hx("#e3bd5b"), rope = hx("#e2cd94"), sack = hx("#d8bd8a"), warm = hx("#ffcf86"), fire = hx("#ff9a3c"), paper = hx("#f0e3c0"), leather = hx("#a0623c"), glass = hx("#bfe3e6") }
local CLOTH = { red = hx("#b5523f"), blue = hx("#4c6f96"), green = hx("#5c8550"), gold = hx("#d2a044"), plum = hx("#8a5a86") }
local BRIGHT = { hx("#c9573a"), hx("#3d918b"), hx("#e0a03c"), hx("#4a71a8"), hx("#8fa85a"), hx("#a86a94") }
local LEAF = { "#3c7a48", "#83ad55" }
local FLOWERS = { "#e0707f", "#f0cc6a", "#fdf6ea", "#a894d6", "#e58a5c" }

local function wood(col, vary: number?): any
	return { mat = "wood", col = col or C.oak, vary = vary or 0.08 }
end
local function metal(col, shine: number?): any
	return { col = col or C.iron, shine = shine or 0.4, vary = 0.05 }
end
local function plain(col, glow: number?): any
	return { col = col, vary = 0.06, glow = glow }
end
local function legs(k, w, d, h, t, col)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			k:box({ x * (w / 2 - t), h / 2, z * (d / 2 - t) }, { t, h, t }, wood(col))
		end
	end
end
local function barrel(k, x, y, z, s)
	k:turned({ x, y, z }, { { 0.02, 0 }, { 0.85 * s, 0 }, { 1.1 * s, 1.3 * s }, { 0.85 * s, 2.6 * s }, { 0.02, 2.55 * s } }, 9, wood(C.light))
	for _, h in { 0.6, 2 } do
		k:turned({ x, y + h * s, z }, { { s, -0.14 }, { 1.11 * s, -0.12 }, { 1.11 * s, 0.12 }, { s, 0.14 } }, 9, metal())
	end
end
local function crate(k, x, y, z, s, a)
	k:within(x, y, z, a, function()
		k:box({ 0, s * 0.45, 0 }, { s, s * 0.9, s * 0.92 }, wood(C.light))
		for _, e in { -1, 1 } do
			k:box({ e * s * 0.45, s * 0.45, 0 }, { s * 0.13, s * 0.96, s * 0.99 }, wood(C.oak))
		end
	end)
end
local function sack(k, x, y, z, s)
	k:turned({ x, y, z }, { { 0.1, 0 }, { 0.95 * s, 0.1 }, { 1.05 * s, 0.8 * s }, { 0.8 * s, 1.6 * s }, { 0.35 * s, 1.95 * s }, { 0.55 * s, 2.3 * s }, { 0.1, 2.3 * s } }, 8, plain(C.sack))
end
local function flame(k, x, y, z, s)
	for i = 0, 4 do
		local a = i * 2.4
		k:gem({ x + cos(a) * 0.5 * s, y + 0.35 * s, z + sin(a) * 0.35 * s }, 0.42 * s, (0.9 + 0.5 * (i % 3)) * s, plain(if i % 2 == 0 then C.fire else C.warm, 2), nil, 5)
	end
	k:lamp({ x, y + 1.2 * s, z }, { 1, 0.62, 0.3 }, 0.9)
end
-- A chimney goes on to a ceiling higher than 9
local function flue(k, high: string?, w, d, z, o)
	local top = tonumber(high)
	if top then
		k:box({ 0, (8.9 + top) / 2, z }, { w, top - 8.9, d }, o)
	end
end
local function book(k, x, y, z, h, t, d, col)
	k:box({ x, y + h / 2, z }, { t, h, d }, plain(col))
end

---------------------------------------------------------------- Goods: one of a kind on a board, about 1 stud wide and 1.4 high. r: dice

local GOODS: { [string]: (any, number, number, number, () -> number) -> () } = {
	sack = function(k, x, y, z, r)
		sack(k, x, y, z, 0.46 + 0.1 * r())
	end,
	tool = function(k, x, y, z, r)
		if r() < 0.5 then
			k:box({ x, y + 0.35, z }, { 0.95, 0.7, 0.7 }, wood(BRIGHT[1 + math.floor(r() * 6)]))
			k:tube({ { x - 0.35, y + 0.65, z }, { x, y + 1.05, z }, { x + 0.35, y + 0.65, z } }, 0.06, 4, metal())
		else
			k:bar({ x - 0.1, y + 0.05, z }, { x + 0.15, y + 1.3, z - 0.2 }, 0.14, 0.14, wood(C.light))
			k:box({ x + 0.15, y + 1.25, z - 0.2 }, { 0.75, 0.3, 0.3 }, metal(C.steel, 0.5))
		end
	end,
	bottle = function(k, x, y, z, r)
		local col = BRIGHT[1 + math.floor(r() * 6)]
		local h = 0.9 + 0.35 * r()
		k:turned({ x, y, z }, { { 0.3, 0 }, { 0.34, 0.1 }, { 0.32, h * 0.55 }, { 0.13, h * 0.75 }, { 0.13, h } }, 7, { col = col, shine = 0.7 })
		k:turned({ x, y + h, z }, { { 0.16, 0 }, { 0.14, 0.16 }, { 0.01, 0.17 } }, 6, wood(C.light))
	end,
	flask = function(k, x, y, z, r)
		local col = ({ hx("#7be06a"), hx("#c86ae0"), hx("#ff9a4a"), hx("#5fc7e0") })[1 + math.floor(r() * 4)]
		if r() < 0.5 then
			k:turned({ x, y, z }, { { 0.1, 0 }, { 0.38, 0.18 }, { 0.42, 0.45 }, { 0.14, 0.8 }, { 0.14, 1.15 }, { 0.22, 1.2 } }, 7, { col = col, shine = 0.8, glow = 0.4 })
		else
			k:turned({ x, y, z }, { { 0.42, 0 }, { 0.4, 0.1 }, { 0.12, 0.85 }, { 0.12, 1.1 }, { 0.2, 1.15 } }, 7, { col = col, shine = 0.8, glow = 0.4 })
		end
	end,
	book = function(k, x, y, z, r)
		if r() < 0.2 then
			for i = 0, 2 do
				k:box({ x, y + 0.13 + i * 0.25, z }, { 0.9 - i * 0.1, 0.24, 0.8 }, plain(BRIGHT[1 + math.floor(r() * 6)]))
			end
			return
		end
		for i = 0, 3 do
			book(k, x - 0.38 + i * 0.25, y, z - 0.1, 1 + 0.3 * r(), 0.22, 0.8, BRIGHT[1 + math.floor(r() * 6)])
		end
	end,
	scroll = function(k, x, y, z, r)
		for i = 0, 2 do
			local X, Y = x - 0.25 + (i % 2) * 0.45 + (if i == 2 then 0.0 else 0), y + 0.18 + (if i == 2 then 0.32 else 0)
			k:tube({ { X, Y, z - 0.5 }, { X, Y, z + 0.5 } }, 0.18, 6, plain(if r() < 0.7 then C.paper else C.sack))
			k:tube({ { X, Y, z + 0.02 }, { X, Y, z + 0.14 } }, 0.2, 6, plain(CLOTH.red))
		end
	end,
	bread = function(k, x, y, z, r)
		if r() < 0.5 then
			k:turned({ x, y, z }, { { 0.42, 0 }, { 0.5, 0.2 }, { 0.36, 0.5 }, { 0.02, 0.6 } }, 8, plain(hx("#cf9147")))
		else
			k:tube({ { x - 0.35, y + 0.24, z + 0.25 }, { x, y + 0.27, z }, { x + 0.3, y + 0.24, z - 0.3 } }, 0.24, 6, plain(hx("#d9a35a")))
		end
	end,
	cheese = function(k, x, y, z, r)
		k:turned({ x, y, z }, { { 0.4, 0 }, { 0.46, 0.1 }, { 0.46, 0.45 }, { 0.4, 0.55 }, { 0.01, 0.55 } }, 10, plain(if r() < 0.5 then hx("#ecc65a") else hx("#c9573a")))
		if r() < 0.5 then
			k:turned({ x, y + 0.55, z }, { { 0.34, 0 }, { 0.36, 0.3 }, { 0.01, 0.36 } }, 9, plain(hx("#f0d98a")))
		end
	end,
	fruit = function(k, x, y, z, r)
		k:turned({ x, y, z }, { { 0.34, 0 }, { 0.48, 0.4 }, { 0.44, 0.42 } }, 8, wood(C.light))
		local col = ({ hx("#d2483a"), hx("#e8a03a"), hx("#7fae4a"), hx("#8a5a9a") })[1 + math.floor(r() * 4)]
		for i = 0, 5 do
			local a = i * 1.26
			k:gem({ x + (if i == 5 then 0 else cos(a) * 0.26), y + (if i == 5 then 0.66 else 0.45), z + (if i == 5 then 0 else sin(a) * 0.26) }, 0.19, 0.2, plain(col), nil, 6)
		end
	end,
	cloth = function(k, x, y, z, r)
		for i = 0, 2 do
			local X, Y = x - 0.24 + (i % 2) * 0.48 + (if i == 2 then 0.24 else 0), y + 0.24 + (if i == 2 then 0.4 else 0)
			k:tube({ { X, Y, z - 0.55 }, { X, Y, z + 0.5 } }, 0.24, 7, plain(BRIGHT[1 + math.floor(r() * 6)]))
		end
	end,
	pot = function(k, x, y, z, r)
		local col = ({ C.clay, C.cream, hx("#6f97a0"), hx("#a8a06a") })[1 + math.floor(r() * 4)]
		k:turned({ x, y, z }, if r() < 0.5 then { { 0.26, 0 }, { 0.46, 0.45 }, { 0.38, 0.8 }, { 0.2, 1 }, { 0.28, 1.15 } } else { { 0.22, 0 }, { 0.3, 0.3 }, { 0.48, 0.65 }, { 0.42, 0.66 } }, 9, { col = col, shine = 0.3 })
	end,
	gear = function(k, x, y, z, r)
		if r() < 0.6 then
			k:turned({ x, y, z }, { { 0.42, 0 }, { 0.45, 0.4 }, { 0.3, 0.8 }, { 0.03, 0.95 } }, 8, metal(C.steel, 0.6))
			k:box({ x, y + 0.42, z + 0.42 }, { 0.12, 0.6, 0.12 }, metal(C.brass, 0.5))
		else
			for _, s in { -0.22, 0.22 } do
				k:turned({ x + s, y, z }, { { 0.2, 0 }, { 0.16, 0.5 }, { 0.24, 0.9 } }, 6, plain(C.leather))
			end
		end
	end,
	gem = function(k, x, y, z, r)
		local col = ({ hx("#5fc7e0"), hx("#e36a9a"), hx("#8fdc7a"), hx("#ffcf5a") })[1 + math.floor(r() * 4)]
		k:turned({ x, y, z }, { { 0.4, 0 }, { 0.36, 0.25 }, { 0.02, 0.26 } }, 8, plain(CLOTH.plum))
		k:gem({ x, y + 0.6, z }, 0.3, 0.42, { col = col, shine = 0.9, glow = 0.45 }, nil, 6)
	end,
	toy = function(k, x, y, z, r)
		local col = BRIGHT[1 + math.floor(r() * 6)]
		if r() < 0.5 then -- a little bear
			k:gem({ x, y + 0.4, z }, 0.36, 0.4, plain(col), nil, 8)
			k:gem({ x, y + 0.9, z }, 0.28, 0.28, plain(col), nil, 8)
			for _, s in { -0.2, 0.2 } do
				k:gem({ x + s, y + 1.15, z }, 0.1, 0.12, plain(col), nil, 5)
			end
		else -- a cart
			k:box({ x, y + 0.42, z }, { 0.9, 0.4, 0.6 }, wood(col))
			for _, s in { -0.28, 0.28 } do
				k:tube({ { x + s, y + 0.2, z - 0.36 }, { x + s, y + 0.2, z + 0.36 } }, 0.2, 7, wood(C.light))
			end
		end
	end,
	candle = function(k, x, y, z, r)
		for i, h in { 0.9, 0.55, 0.7 } do
			local X, Z = x - 0.3 + i * 0.2 + 0.1 * (i - 2), z + (if i == 2 then 0.22 else -0.12)
			k:turned({ X, y, Z }, { { 0.17, 0 }, { 0.16, h }, { 0.01, h } }, 7, plain(if r() < 0.6 then C.cream else BRIGHT[1 + math.floor(r() * 6)]))
			k:gem({ X, y + h + 0.12, Z }, 0.05, 0.16, plain(C.warm, 2), nil, 4)
		end
	end,
	plant = function(k, x, y, z, r)
		k:turned({ x, y, z }, { { 0.26, 0 }, { 0.38, 0.5 }, { 0.3, 0.5 } }, 8, plain(C.clay))
		k:bunch({ x, y + 0.85, z }, 0.42, 4, LEAF, { flower = FLOWERS[1 + math.floor(r() * 5)] })
	end,
	fish = function(k, x, y, z, r)
		for i = -1, 1 do
			k:tube({ { x + i * 0.3, y + 0.14, z - 0.45 }, { x + i * 0.3, y + 0.17, z }, { x + i * 0.3, y + 0.12, z + 0.5 } }, function(t)
				return 0.03 + 0.13 * sin(math.pi * math.min(1, t * 0.8 + 0.1))
			end, 6, metal(if r() < 0.5 then hx("#8fb0c0") else hx("#d98a78"), 0.6))
		end
	end,
	fossil = function(k, x, y, z, r)
		if r() < 0.5 then
			local pts = {}
			for i = 0, 12 do
				local a, R = i * 0.75, 0.08 + i * 0.032
				pts[i + 1] = { x + cos(a) * R, y + 0.5 + sin(a) * R, z }
			end
			k:tube(pts, function(t)
				return 0.05 + 0.1 * t
			end, 5, plain(hx("#cdbb94")))
		else
			k:turned({ x, y, z }, { { 0.24, 0 }, { 0.38, 0.35 }, { 0.3, 0.75 }, { 0.02, 1 } }, 8, plain(({ hx("#b8d0c4"), hx("#e2c9a0"), hx("#a8b4d0") })[1 + math.floor(r() * 3)]))
		end
	end,
	mug = function(k, x, y, z, r)
		if r() < 0.6 then
			k:turned({ x, y, z }, { { 0.26, 0 }, { 0.28, 0.65 }, { 0.22, 0.66 }, { 0.02, 0.6 } }, 7, wood(C.light))
			k:tube({ { x + 0.26, y + 0.15, z }, { x + 0.5, y + 0.33, z }, { x + 0.26, y + 0.5, z } }, 0.05, 4, metal())
		else
			k:turned({ x, y, z }, { { 0.4, 0.06 }, { 0.44, 0.12 }, { 0.02, 0.08 } }, 9, plain(C.cream))
			k:gem({ x, y + 0.24, z }, 0.22, 0.2, plain(hx("#c98a4a")), nil, 6)
		end
	end,
	paper = function(k, x, y, z, r)
		k:box({ x, y + 0.06, z }, { 0.9, 0.1, 0.7 }, plain(C.paper))
		if r() < 0.5 then
			k:turned({ x + 0.3, y, z - 0.45 }, { { 0.14, 0 }, { 0.16, 0.25 }, { 0.08, 0.3 } }, 6, plain(C.iron))
			k:bar({ x + 0.3, y + 0.25, z - 0.45 }, { x + 0.55, y + 1, z - 0.6 }, 0.1, 0.03, plain(C.white))
		end
	end,
	hat = function(k, x, y, z, r)
		local col = BRIGHT[1 + math.floor(r() * 6)]
		k:turned({ x, y, z }, { { 0.12, 0 }, { 0.1, 0.5 } }, 6, wood(C.light))
		k:turned({ x, y + 0.45, z }, { { 0.52, 0 }, { 0.5, 0.06 }, { 0.28, 0.12 }, { 0.24, 0.5 }, { 0.02, 0.56 } }, 9, plain(col))
	end,
	clock = function(k, x, y, z, r)
		k:box({ x, y + 0.5, z }, { 0.75, 1, 0.5 }, wood(BRIGHT[1 + math.floor(r() * 6)]))
		k:tube({ { x, y + 0.55, z + 0.2 }, { x, y + 0.55, z + 0.3 } }, 0.28, 9, plain(C.white))
		k:bar({ x, y + 0.55, z + 0.4 }, { x + 0.12, y + 0.72, z + 0.4 }, 0.05, 0.05, plain(C.iron))
	end,
	log = function(k, x, y, z, r)
		k:bar({ x - 0.35, y + 0.2, z }, { x + 0.4, y + 0.2, z + 0.1 }, 0.35, 0.3, wood(C.light))
		k:box({ x + 0.1, y + 0.55, z - 0.1 }, { 0.6, 0.36, 0.6 }, wood(C.oak))
	end,
}
-- A row of goods on a board from x0 to x1
local function row(k, goods, x0, x1, y, z, r, step: number?)
	local n = math.max(1, math.floor((x1 - x0) / (step or 1.12)))
	for i = 1, n do
		if n < 3 or r() < 0.9 then
			GOODS[goods](k, x0 + (i - 0.5) * (x1 - x0) / n, y, z, r)
		end
	end
end

---------------------------------------------------------------- What hangs or stands with tools and arms

local ARMS: { [string]: (any, number, number, number, number) -> () } = { -- (kit, x, y of its foot, z, which)
	arms = function(k, x, y, z, i)
		if i % 3 == 0 then -- a spear
			k:bar({ x, y, z }, { x, y + 4.4, z }, 0.14, 0.14, wood(C.light))
			k:gem({ x, y + 4.5, z }, 0.2, 0.7, metal(C.steel, 0.7), nil, 4)
		elseif i % 3 == 1 then -- a sword
			k:box({ x, y + 1.9, z }, { 0.32, 2.6, 0.1 }, metal(C.steel, 0.7))
			k:box({ x, y + 3.25, z }, { 1, 0.16, 0.2 }, metal(C.brass))
			k:bar({ x, y + 3.3, z }, { x, y + 4, z }, 0.18, 0.18, plain(C.leather))
		else -- an axe
			k:bar({ x, y + 0.4, z }, { x, y + 4, z }, 0.16, 0.16, wood(C.oak))
			k:box({ x + 0.32, y + 3.5, z }, { 0.7, 0.95, 0.14 }, metal(C.steel, 0.6))
		end
	end,
	tool = function(k, x, y, z, i)
		k:bar({ x, y + 0.2, z }, { x, y + 4.1, z }, 0.17, 0.17, wood(C.light))
		if i % 4 == 0 then
			k:box({ x, y + 0.5, z + 0.03 }, { 0.75, 1, 0.1 }, metal(C.steel, 0.5)) -- a spade
		elseif i % 4 == 1 then
			k:box({ x, y + 4.05, z + 0.25 }, { 0.8, 0.14, 0.6 }, metal()) -- a hoe
		elseif i % 4 == 2 then
			for s = -1, 1 do -- a fork
				k:bar({ x + s * 0.26, y - 0.1, z }, { x + s * 0.26, y + 0.8, z }, 0.09, 0.09, metal())
			end
			k:box({ x, y + 0.8, z }, { 0.65, 0.1, 0.1 }, metal())
		else
			k:bar({ x - 0.65, y + 3.75, z }, { x + 0.65, y + 3.95, z }, 0.28, 0.22, metal(C.steel, 0.5)) -- a pick
		end
	end,
}

---------------------------------------------------------------- The pieces

--[[
	place: where it goes. "wall": its back to a wall; "corner"; "middle": free on all sides; "counter": before whoever runs the room; "hang": on a wall; "rug".
	w, d, h: how wide, deep and tall. front: how much floor stays free before it. walk: players walk through it. goods: what stands on it when you choose it by hand; of: the goods it can hold. y: how high it hangs. draw(kit, goods, dice).
]]
local P: { [string]: any } = {}
Pieces.P = P

local function counter(w)
	return { name = if w > 6 then "Counter" else "Small counter", goods = "bottle", place = "counter", w = w, d = 2.4, h = 3.5, front = 2.6, draw = function(k, goods, r)
		k:box({ 0, 1.5, 0 }, { w - 0.5, 3, 1.7 }, wood(C.oak))
		k:box({ 0, 3.2, 0 }, { w, 0.4, 2.4 }, wood(C.light))
		k:box({ 0, 0.2, 0.05 }, { w - 0.3, 0.4, 2 }, wood(C.dark))
		local n = math.floor(w / 2)
		for i = 0, n - 1 do
			k:box({ (i - (n - 1) / 2) * (w - 0.8) / n, 1.65, 0.88 }, { (w - 0.8) / n - 0.35, 1.9, 0.12 }, wood(C.light))
		end
		row(k, goods, w * 0.08, w / 2 - 0.4, 3.4, -0.1, r)
		-- the till and a little lamp
		k:box({ -w / 2 + 1.3, 3.8, -0.2 }, { 1.2, 0.8, 0.9 }, metal(C.brass))
		k:box({ -w / 2 + 1.3, 4.35, -0.35 }, { 1, 0.4, 0.4 }, metal(C.brass))
	end }
end
P.counter = counter(8)
P.counterS = counter(5.4)

local function case(k, w, h, d, boards, back)
	for _, s in { -1, 1 } do
		k:box({ s * (w / 2 - 0.15), h / 2, 0 }, { 0.3, h, d }, wood(C.oak))
	end
	k:box({ 0, h / 2, -d / 2 + 0.1 }, { w - 0.4, h, 0.14 }, wood(back or C.dark))
	for _, y in boards do
		k:box({ 0, y - 0.1, 0.03 }, { w - 0.5, 0.2, d - 0.1 }, wood(C.light))
	end
end
local function shelf(w)
	return { name = if w > 4 then "Tall shelf" else "Narrow shelf", goods = "book", place = "wall", w = w, d = 1.7, h = 7.9, front = 2.4, draw = function(k, goods, r)
		local boards = { 0.5, 2.2, 3.9, 5.6 }
		case(k, w, 7.2, 1.7, boards)
		k:box({ 0, 7.25, 0.08 }, { w + 0.4, 0.3, 2 }, wood(C.oak))
		k:web(10, 1, function(u, v) -- a rounded crest
			local x = u * 2 - 1
			return { x * w / 2, 7.4 + (1 - v) * 0.65 * (1 - x * x) ^ 0.7, 0.75 }
		end, wood(C.oak))
		for _, y in boards do
			row(k, goods, 0.3 - w / 2, w / 2 - 0.3, y, 0, r)
		end
	end }
end
P.shelf = shelf(5)
P.narrow = shelf(3)
P.low = { name = "Low shelf", goods = "pot", place = "wall", w = 4.6, d = 1.7, h = 3.2, low = true, front = 2.2, draw = function(k, goods, r)
	case(k, 4.6, 3, 1.6, { 0.4, 1.7 })
	k:box({ 0, 3.1, 0.03 }, { 4.9, 0.25, 1.8 }, wood(C.light))
	for _, y in { 0.4, 1.7 } do
		row(k, goods, -2, 2, y, 0, r)
	end
	row(k, goods, -2, 2, 3.22, 0, r)
end }
P.table = { name = "Show table", goods = "fruit", place = "middle", w = 5.6, d = 3.2, h = 2.8, front = 2.2, draw = function(k, goods, r)
	legs(k, 5.4, 3, 2.5, 0.35, C.oak)
	k:box({ 0, 2.6, 0 }, { 5.6, 0.3, 3.2 }, wood(C.light))
	k:box({ 0, 2.25, 1.35 }, { 4.8, 0.45, 0.14 }, wood(C.oak))
	k:box({ 0, 2.25, -1.35 }, { 4.8, 0.45, 0.14 }, wood(C.oak))
	for _, z in { -0.75, 0.75 } do
		row(k, goods, -2.5, 2.5, 2.75, z, r)
	end
end }
local function stool(k, x, z)
	k:turned({ x, 0, z }, { { 0.45, 0 }, { 0.3, 0.8 }, { 0.62, 1.55 }, { 0.72, 1.75 }, { 0.02, 1.85 } }, 9, wood(C.oak))
end
P.dining = { name = "Round table", goods = "mug", place = "middle", w = 7.4, d = 7.4, h = 3.2, front = 1.6, draw = function(k, goods, r)
	k:turned({ 0, 0, 0 }, { { 1.2, 0 }, { 0.9, 0.3 }, { 0.35, 0.7 }, { 0.35, 2 }, { 0.9, 2.5 } }, 9, wood(C.oak))
	k:turned({ 0, 2.5, 0 }, { { 2, 0 }, { 2.2, 0.08 }, { 2.2, 0.28 }, { 0.02, 0.32 } }, 16, wood(C.light))
	for i = 0, 3 do
		local a = i * TAU / 4 + 0.6
		stool(k, cos(a) * 3, sin(a) * 3)
		GOODS[goods or "mug"](k, cos(a) * 1.4, 2.8, sin(a) * 1.4, r)
	end
	GOODS.candle(k, 0, 2.8, 0, r)
end }
P.small = { name = "Little table", goods = "mug", place = "middle", w = 6.2, d = 3, h = 3.2, front = 1.2, draw = function(k, goods, r)
	k:turned({ 0, 0, 0 }, { { 0.9, 0 }, { 0.7, 0.25 }, { 0.28, 0.6 }, { 0.28, 2 }, { 0.7, 2.5 } }, 9, wood(C.oak))
	k:turned({ 0, 2.5, 0 }, { { 1.35, 0 }, { 1.5, 0.08 }, { 1.5, 0.26 }, { 0.02, 0.3 } }, 14, wood(C.light))
	for _, s in { -1, 1 } do
		stool(k, s * 2.3, 0)
		GOODS[goods or "mug"](k, s * 0.8, 2.8, 0, r)
	end
	GOODS.candle(k, 0, 2.8, 0, r)
end }
P.long = { name = "Long table and benches", goods = "mug", place = "middle", w = 9.6, d = 6.8, h = 3, front = 1.8, draw = function(k, goods, r)
	for _, x in { -3.6, 3.6 } do
		k:box({ x, 1.25, 0 }, { 0.45, 2.5, 1.9 }, wood(C.oak))
		for _, z in { -2.6, 2.6 } do
			k:box({ x, 0.7, z }, { 0.4, 1.4, 1 }, wood(C.oak))
		end
	end
	k:box({ 0, 0.9, 0 }, { 7.2, 0.35, 0.35 }, wood(C.oak))
	k:box({ 0, 2.6, 0 }, { 9.6, 0.32, 3 }, wood(C.light))
	for _, z in { -2.6, 2.6 } do
		k:box({ 0, 1.5, z }, { 9, 0.26, 1.3 }, wood(C.light))
	end
	for _, z in { -0.95, 0.95 } do
		row(k, goods or "mug", -4.4, 4.4, 2.76, z, r, 2)
	end
	for _, x in { -2.2, 2.2 } do
		GOODS.candle(k, x, 2.76, 0, r)
	end
end }

P.barrels = { name = "Barrels", place = "corner", w = 4.6, d = 2.6, h = 3.4, front = 1, draw = function(k)
	barrel(k, -1.1, 0, -0.1, 1)
	barrel(k, 1.2, 0, 0, 0.86)
	k:turned({ -1.1, 2.6, -0.1 }, { { 0.3, 0 }, { 0.42, 0.5 }, { 0.36, 0.52 } }, 8, wood(C.oak))
end }
P.crates = { name = "Crates", place = "corner", w = 4.6, d = 3, h = 3.7, front = 1, draw = function(k)
	crate(k, -1.1, 0, -0.2, 2.2, 0.06)
	crate(k, 1.2, 0, 0, 1.8, -0.15)
	crate(k, -0.8, 2, -0.2, 1.6, 0.25)
end }
P.sacks = { name = "Sacks", place = "corner", w = 4.4, d = 3, h = 2.5, front = 1, draw = function(k)
	sack(k, -1.15, 0, -0.35, 1.02)
	sack(k, 1, 0, -0.45, 0.95)
	sack(k, 0.05, 0, 0.55, 0.8)
end }
P.bales = { name = "Hay bales", place = "corner", w = 5.6, d = 2.2, h = 3.9, front = 1, draw = function(k)
	for _, b in { { -1.4, 0 }, { 1.4, 0 }, { 0.1, 1.95 } } do
		k:box({ b[1], b[2] + 0.95, 0 }, { 2.6, 1.9, 1.9 }, { mat = "thatch", col = C.hay })
		for _, s in { -0.6, 0.6 } do
			k:box({ b[1] + s, b[2] + 0.96, 0 }, { 0.16, 2, 2 }, plain(C.leather))
		end
	end
end }
P.plant = { name = "Plant in a pot", place = "corner", w = 2.6, d = 2.6, h = 4.6, front = 0, draw = function(k)
	k:turned({ 0, 0, 0 }, { { 0.65, 0 }, { 1, 1 }, { 0.88, 1.55 }, { 1.05, 1.75 }, { 0.75, 1.75 } }, 10, plain(C.clay))
	k:bunch({ 0, 2.6, 0 }, 1.15, 7, LEAF, {})
	k:bunch({ 0.1, 3.5, 0 }, 0.85, 5, LEAF, {})
end }
P.chest = { name = "Chest", place = "wall", w = 3.6, d = 2.2, h = 2.4, low = true, front = 2, draw = function(k)
	k:box({ 0, 0.75, 0 }, { 3.4, 1.5, 2 }, wood(C.oak))
	k:web(3, 6, function(u, v)
		local a = v * math.pi
		return { (u - 0.5) * 3.4, 1.5 + sin(a) * 0.85, cos(a) * 1 }
	end, wood(C.light))
	for _, s in { -1, 1 } do
		k:start({ s * 1.7, 1.8, 0 }, wood(C.light))
		local pts = {}
		for i = 0, 6 do
			pts[i + 1] = { s * 1.7, 1.5 + sin(i / 6 * math.pi) * 0.85, cos(i / 6 * math.pi) }
		end
		k:face(pts, { s, 0, 0 })
		k:box({ s * 1.2, 0.8, 1.02 }, { 0.3, 1.6, 0.1 }, metal(C.brass))
	end
	k:box({ 0, 1.45, 1.05 }, { 0.6, 0.7, 0.16 }, metal(C.brass, 0.6))
end }

P.rack = { name = "Rack", goods = "arms", of = ARMS, place = "wall", w = 5, d = 1.5, h = 5.4, front = 2.4, draw = function(k, goods)
	for _, s in { -1, 1 } do
		k:box({ s * 2.35, 2.4, -0.35 }, { 0.32, 4.8, 0.5 }, wood(C.oak))
		k:box({ s * 2.35, 0.2, 0.05 }, { 0.4, 0.4, 1.4 }, wood(C.oak))
	end
	for _, y in { 0.35, 3.9 } do
		k:box({ 0, y, -0.4 }, { 4.8, 0.32, 0.4 }, wood(C.light))
	end
	k:box({ 0, 0.3, 0.3 }, { 4.6, 0.3, 0.5 }, wood(C.light))
	for i = 0, 5 do
		ARMS[goods](k, -1.85 + i * 0.74, 0.5, 0.02, i)
	end
end }
P.armour = { name = "Suit of armour", place = "wall", w = 2.6, d = 2.2, h = 6.6, front = 2, draw = function(k)
	k:turned({ 0, 0, 0 }, { { 1.05, 0 }, { 1, 0.3 }, { 0.2, 0.4 }, { 0.2, 2.6 } }, 8, wood(C.oak))
	local steel = metal(C.steel, 0.65)
	k:turned({ 0, 2.1, 0 }, { { 0.85, 0 }, { 0.62, 0.7 }, { 0.95, 1.9 }, { 0.8, 2.3 }, { 0.28, 2.5 } }, 9, steel)
	k:turned({ 0, 4.7, 0 }, { { 0.42, 0 }, { 0.52, 0.5 }, { 0.4, 1 }, { 0.03, 1.25 } }, 8, steel)
	k:box({ 0, 5.2, 0.5 }, { 0.6, 0.1, 0.1 }, plain(C.iron))
	k:box({ 0, 3.2, 0.72 }, { 0.6, 0.9, 0.3 }, plain(CLOTH.red))
	for _, s in { -1, 1 } do
		k:turned({ s * 1.02, 3.6, 0 }, { { 0.3, 0 }, { 0.48, 0.4 }, { 0.3, 0.75 }, { 0.02, 0.85 } }, 7, steel)
		k:bar({ s * 1.05, 3.7, 0 }, { s * 0.95, 2.2, 0.2 }, 0.4, 0.4, steel)
	end
end }

P.anvil = { name = "Anvil", place = "middle", by = "forge", w = 4.3, d = 2.6, h = 3.4, front = 2.2, draw = function(k)
	k:turned({ 0, 0, 0 }, { { 1.15, 0 }, { 1.05, 0.8 }, { 1.1, 1.6 }, { 0.02, 1.6 } }, 9, wood(C.oak))
	local o = metal(hx("#5a5f6b"), 0.5)
	k:box({ 0, 1.85, 0 }, { 1.5, 0.5, 1 }, o)
	k:box({ 0, 2.3, 0 }, { 0.9, 0.5, 0.7 }, o)
	k:box({ -0.15, 2.8, 0 }, { 2.2, 0.6, 1 }, o)
	k:gem({ 1.25, 2.85, 0 }, 0.36, 0.9, o, { 1, 0.06, 0 }, 6)
	k:bar({ -0.8, 3.2, 0.2 }, { 0.6, 3.25, -0.3 }, 0.16, 0.16, wood(C.light))
	k:box({ -0.85, 3.3, 0.2 }, { 0.45, 0.45, 0.9 }, metal())
end }
P.forge = { name = "Forge fire", place = "wall", w = 7, d = 4, h = 9, front = 3, light = true, flue = true, draw = function(k, high)
	local brick = { mat = "block", col = hx("#b0705a"), vary = 0.05 }
	k:box({ 0, 1.3, 0 }, { 6.8, 2.6, 3.8 }, brick)
	k:box({ 0, 2.75, 0 }, { 7, 0.35, 4 }, { mat = "stone", col = C.stone })
	k:box({ 0, 2.95, 0.2 }, { 4.4, 0.2, 2.6 }, plain(C.iron))
	flame(k, 0, 2.95, 0.1, 1.3)
	k:box({ 0, 5.2, -1.6 }, { 6.4, 4.8, 0.6 }, brick)
	for _, s in { -1, 1 } do
		k:box({ s * 3, 4.6, -0.4 }, { 0.7, 3.4, 2.8 }, brick)
	end
	k:loft({ { { -3.4, 6.2, -1.8 }, { 3.4, 6.2, -1.8 }, { 3.4, 6.2, 1.4 }, { -3.4, 6.2, 1.4 } }, { { -1.3, 8.4, -1.8 }, { 1.3, 8.4, -1.8 }, { 1.3, 8.4, 0 }, { -1.3, 8.4, 0 } }, { { -1.2, 9, -1.8 }, { 1.2, 9, -1.8 }, { 1.2, 9, -0.1 }, { -1.2, 9, -0.1 } } }, metal(hx("#6b625c"), 0.25))
	k:bar({ 2.7, 3, 1.5 }, { 1.4, 3.3, 0.4 }, 0.14, 0.14, metal())
	flue(k, high, 2.4, 1.7, -0.95, metal(hx("#6b625c"), 0.25))
end }
P.trough = { name = "Water trough", place = "wall", w = 4.4, d = 2, h = 2, low = true, front = 1.6, draw = function(k)
	for _, z in { -0.8, 0.8 } do
		k:box({ 0, 0.95, z }, { 4.2, 1.9, 0.3 }, wood(C.oak))
	end
	for _, x in { -2, 2 } do
		k:box({ x, 0.95, 0 }, { 0.3, 2, 1.9 }, wood(C.oak))
		k:box({ x * 0.55, 0.9, 0 }, { 0.25, 0.3, 2 }, metal())
	end
	k:box({ 0, 0.8, 0 }, { 3.9, 1.5, 1.4 }, { col = hx("#5f9fb0"), shine = 0.8 })
end }
P.bench = { name = "Workbench", goods = "tool", place = "wall", w = 6.4, d = 2.6, h = 3.4, low = true, front = 2.6, draw = function(k, goods, r)
	legs(k, 6.2, 2.4, 2.7, 0.45, C.oak)
	k:box({ 0, 2.85, 0 }, { 6.4, 0.4, 2.6 }, wood(C.light))
	k:box({ 0, 0.75, 0 }, { 5.6, 0.2, 2 }, wood(C.light))
	k:box({ -1.4, 2.25, 0.1 }, { 2.4, 0.8, 2.1 }, wood(C.oak))
	k:gem({ -1.4, 2.25, 1.25 }, 0.13, 0.1, metal(C.brass, 0.6), { 0, 0, 1 }, 6)
	crate(k, 1.4, 0.85, 0, 1.3, 0.1)
	if goods == "log" or goods == "tool" then -- a vice
		k:box({ 2.6, 3.3, 1 }, { 0.8, 0.6, 0.35 }, metal())
		k:box({ 2.6, 3.3, 1.5 }, { 0.8, 0.6, 0.25 }, metal())
		k:bar({ 2.1, 3.2, 1.75 }, { 3.1, 3.2, 1.75 }, 0.1, 0.1, metal(C.steel))
	end
	row(k, goods, -2.8, 2, 3.05, -0.3, r, 1.3)
end }
P.grindstone = { name = "Grindstone", place = "wall", w = 3.4, d = 2.6, h = 3.4, low = true, front = 2, draw = function(k)
	for _, s in { -1, 1 } do
		k:bar({ s * 0.75, 0, -1.1 }, { s * 0.6, 2, 0 }, 0.3, 0.3, wood(C.oak))
		k:bar({ s * 0.75, 0, 1.1 }, { s * 0.6, 2, 0 }, 0.3, 0.3, wood(C.oak))
	end
	k:tube({ { -0.28, 2, 0 }, { 0.28, 2, 0 } }, 1.25, 16, { mat = "stone", col = C.stone })
	k:bar({ -1, 2, 0 }, { 1.3, 2, 0 }, 0.2, 0.2, metal())
	k:bar({ 1.3, 2, 0 }, { 1.3, 2.8, 0.3 }, 0.16, 0.16, metal())
end }

P.fireplace = { name = "Fireplace", place = "wall", w = 6.6, d = 2.4, h = 9, front = 3.4, light = true, flue = true, draw = function(k, high, r)
	local stone = { mat = "block", col = hx("#b3a68f"), vary = 0.05 }
	k:box({ 0, 0.2, 0.2 }, { 6.6, 0.4, 2.4 }, { mat = "stone", col = C.stone })
	for _, s in { -1, 1 } do
		k:box({ s * 2.4, 2.4, -0.2 }, { 1.4, 4.6, 1.9 }, stone)
	end
	k:box({ 0, 4.8, -0.2 }, { 6.2, 1, 1.9 }, stone)
	k:box({ 0, 2.4, -1 }, { 3.6, 4.6, 0.3 }, plain(hx("#3a3130")))
	k:box({ 0, 5.45, 0 }, { 6.6, 0.35, 2.3 }, wood(C.oak))
	k:loft({ { { -2.6, 5.6, -1.1 }, { 2.6, 5.6, -1.1 }, { 2.6, 5.6, 0.5 }, { -2.6, 5.6, 0.5 } }, { { -1.6, 7.4, -1.1 }, { 1.6, 7.4, -1.1 }, { 1.6, 7.4, 0.2 }, { -1.6, 7.4, 0.2 } }, { { -1.5, 9, -1.1 }, { 1.5, 9, -1.1 }, { 1.5, 9, 0.1 }, { -1.5, 9, 0.1 } } }, { mat = "plaster", col = C.cream, vary = 0.02 })
	for i = -1, 1 do
		k:tube({ { -1, 0.65 + (i == 0 and 0.3 or 0), i * 0.35 }, { 1, 0.65 + (i == 0 and 0.3 or 0), i * 0.35 + 0.1 } }, 0.24, 6, wood(C.dark))
	end
	flame(k, 0, 0.9, 0, 0.95)
	flue(k, high, 3, 1.2, -0.5, { mat = "plaster", col = C.cream, vary = 0.02 })
	GOODS.candle(k, -2.4, 5.62, 0.2, r)
	GOODS.pot(k, 2.2, 5.62, 0.2, r)
	GOODS.clock(k, 0, 5.62, 0.75, r)
end }
P.oven = { name = "Bread oven", place = "wall", w = 6.6, d = 4, h = 9, front = 3, light = true, flue = true, draw = function(k, high, r)
	k:box({ 0, 1.3, 0 }, { 6.4, 2.6, 3.8 }, { mat = "block", col = hx("#c08a6a"), vary = 0.05 })
	k:box({ 0, 2.75, 0 }, { 6.6, 0.3, 4 }, { mat = "stone", col = C.stone })
	k:web(12, 6, function(u, v)
		local a, b = u * math.pi, v * math.pi / 2
		return { cos(a) * cos(b) * 2.9, 2.9 + sin(b) * 3, -1.9 + sin(a) * cos(b) * 3.2 }
	end, { mat = "plaster", col = C.cream, vary = 0.02, up = true })
	k:web(8, 1, function(u, v)
		local a = u * math.pi
		return { cos(a) * (1.35 + v * 0.45), 2.9 + sin(a) * (1.5 + v * 0.45), 1.35 }
	end, { mat = "stone", col = C.stone })
	local pts = { { -1.35, 2.9, 1.3 }, { 1.35, 2.9, 1.3 } }
	for i = 1, 7 do
		table.insert(pts, { cos(i / 8 * math.pi) * 1.35, 2.9 + sin(i / 8 * math.pi) * 1.5, 1.3 })
	end
	k:start({ 0, 3.6, 1.3 }, plain(hx("#4a2f26")))
	k:face(pts, { 0, 0, 1 })
	flame(k, 0, 2.95, 1.35, 0.5)
	k:turned({ 0, 5.6, -1.1 }, { { 0.8, 0 }, { 0.7, 0.4 }, { 0.7, 3.4 } }, 9, { mat = "plaster", col = C.cream, vary = 0.02 })
	flue(k, high, 1.2, 1.2, -1.1, { mat = "plaster", col = C.cream, vary = 0.02 })
	row(k, "bread", -3, -1.7, 2.9, 1.2, r)
	row(k, "bread", 1.8, 3.1, 2.9, 1.2, r)
end }
P.kegs = { name = "Kegs", place = "wall", w = 6.4, d = 3, h = 6, front = 2.4, draw = function(k)
	for _, s in { -1, 1 } do
		k:box({ s * 3, 2.7, 0 }, { 0.35, 5.4, 2.4 }, wood(C.oak))
	end
	for _, y in { 0.4, 3.1 } do
		k:box({ 0, y, 0 }, { 6, 0.3, 2.4 }, wood(C.oak))
		for _, x in { -1.5, 1.5 } do
			k:tube({ { x, y + 1.35, -1.2 }, { x, y + 1.35, -0.6 }, { x, y + 1.35, 0 }, { x, y + 1.35, 0.6 }, { x, y + 1.35, 1.2 } }, function(t)
				return 0.98 + 0.22 * sin(t * math.pi)
			end, 11, wood(C.light))
			for _, z in { -0.8, 0.8 } do
				k:tube({ { x, y + 1.35, z - 0.1 }, { x, y + 1.35, z + 0.1 } }, 1.17, 11, metal())
			end
			k:bar({ x, y + 0.75, 1.5 }, { x, y + 0.75, 1.9 }, 0.2, 0.2, metal(C.brass))
			k:bar({ x, y + 0.75, 1.75 }, { x, y + 1.05, 1.75 }, 0.12, 0.3, metal(C.brass))
		end
	end
end }

P.bed = { name = "Bed", place = "corner", w = 4.8, d = 7.6, h = 4, front = 1, draw = function(k)
	k:box({ 0, 1, 0 }, { 4.4, 0.8, 7.2 }, wood(C.oak))
	k:box({ 0, 1.6, 0.05 }, { 4.1, 0.7, 6.9 }, plain(C.white))
	k:web(6, 8, function(u, v)
		local x = u * 2 - 1
		return { x * 2.3, 2.15 - 0.95 * math.abs(x) ^ 6 + 0.06 * sin(v * 9 + x * 3), -1.3 + v * 4.95 }
	end, { col = CLOTH.blue, vary = 0.04, up = true })
	k:box({ 0, 2.12, -1.1 }, { 4.5, 0.2, 0.9 }, plain(C.cream))
	for _, x in { -1, 1 } do
		k:box({ x, 2.2, -2.6 }, { 1.7, 0.6, 1.2 }, { col = C.white, soft = 0.9, vary = 0.02 })
	end
	k:box({ 0, 1.9, -3.6 }, { 4.6, 3.8, 0.35 }, wood(C.oak))
	k:turned({ 0, 3.4, -3.6 }, { { 0.02, 0 }, { 0.5, 0.3 }, { 0.02, 0.6 } }, 8, wood(C.light))
	k:box({ 0, 1.2, 3.65 }, { 4.6, 2.2, 0.3 }, wood(C.oak))
end }
P.wardrobe = { name = "Wardrobe", place = "wall", w = 4.6, d = 2.2, h = 7.8, front = 2.4, draw = function(k)
	k:box({ 0, 3.6, 0 }, { 4.2, 6.8, 2 }, wood(C.oak))
	k:box({ 0, 7.1, 0.05 }, { 4.6, 0.35, 2.2 }, wood(C.dark))
	k:web(8, 1, function(u, v)
		local x = u * 2 - 1
		return { x * 2.1, 7.25 + (1 - v) * 0.55 * (1 - x * x), 0.95 }
	end, wood(C.oak))
	for _, s in { -1, 1 } do
		k:box({ s * 1.02, 4.2, 1.02 }, { 1.85, 5, 0.14 }, wood(C.light))
		k:gem({ s * 0.25, 4, 1.18 }, 0.13, 0.12, metal(C.brass, 0.6), { 0, 0, 1 }, 6)
	end
	k:box({ 0, 1, 1.02 }, { 3.9, 1, 0.14 }, wood(C.light))
end }
P.desk = { name = "Desk and chair", goods = "paper", place = "wall", w = 5.4, d = 4.4, h = 3.2, low = true, front = 1.4, draw = function(k, goods, r)
	for _, s in { -1, 1 } do
		k:box({ s * 1.9, 1.3, -1 }, { 1.3, 2.6, 2 }, wood(C.oak))
		for y = 0, 2 do
			k:box({ s * 1.9, 0.6 + y * 0.8, 0.03 }, { 1.05, 0.6, 0.1 }, wood(C.light))
		end
	end
	k:box({ 0, 2.75, -1 }, { 5.4, 0.3, 2.4 }, wood(C.light))
	row(k, goods or "paper", -2.4, 2.4, 2.9, -1.1, r, 1.2)
	k:box({ 0, 1.55, 1 }, { 1.7, 0.25, 1.6 }, wood(C.oak))
	k:within(0, 0, 1, 0, function()
		legs(k, 1.6, 1.5, 1.5, 0.22, C.oak)
	end)
	k:box({ 0, 2.6, 1.75 }, { 1.7, 1.6, 0.2 }, wood(C.light))
end }
P.armchair = { name = "Armchair", place = "corner", w = 3.4, d = 3.2, h = 3.8, front = 1.6, draw = function(k)
	local soft = { col = CLOTH.green, vary = 0.04, soft = 0.8 }
	k:box({ 0, 1.1, 0.1 }, { 2.4, 1.1, 2.5 }, soft)
	k:box({ 0, 2.4, -1.15 }, { 2.9, 2.7, 0.75 }, soft)
	for _, s in { -1, 1 } do
		k:box({ s * 1.35, 1.4, 0 }, { 0.65, 1.7, 2.7 }, soft)
	end
	k:box({ 0, 1.85, 0.1 }, { 1.9, 0.5, 2 }, { col = C.cream, soft = 0.9 })
	legs(k, 2.9, 2.9, 0.6, 0.3, C.dark)
end }
P.clock = { name = "Tall clock", place = "wall", w = 2.2, d = 1.7, h = 8, front = 1.6, draw = function(k)
	k:box({ 0, 0.7, 0 }, { 2.1, 1.4, 1.6 }, wood(C.oak))
	k:box({ 0, 3.4, 0 }, { 1.4, 4.2, 1.2 }, wood(C.oak))
	k:box({ 0, 3.3, 0.6 }, { 0.8, 3, 0.1 }, plain(hx("#3a2c28")))
	k:bar({ 0, 4.6, 0.72 }, { 0.15, 2.5, 0.72 }, 0.08, 0.05, metal(C.brass, 0.6))
	k:tube({ { 0.15, 2.4, 0.68 }, { 0.15, 2.4, 0.8 } }, 0.3, 10, metal(C.brass, 0.7))
	k:box({ 0, 6.3, 0 }, { 2.1, 1.9, 1.5 }, wood(C.oak))
	k:tube({ { 0, 6.35, 0.7 }, { 0, 6.35, 0.8 } }, 0.75, 14, plain(C.white))
	k:bar({ 0, 6.35, 1.18 }, { 0.3, 6.75, 1.18 }, 0.08, 0.04, plain(C.iron))
	k:bar({ 0, 6.35, 1.18 }, { -0.1, 5.8, 1.18 }, 0.08, 0.04, plain(C.iron))
	k:gem({ 0, 7.35, 0 }, 0.9, 0.7, wood(C.light), nil, 4)
end }

P.drafting = { name = "Drawing table", place = "wall", w = 5, d = 3.4, h = 5, front = 2.2, draw = function(k)
	for _, s in { -1, 1 } do
		k:bar({ s * 1.9, 0, 1.2 }, { s * 1.9, 3.8, -1 }, 0.3, 0.3, wood(C.oak))
		k:bar({ s * 1.9, 0, -1.2 }, { s * 1.9, 3, 0.4 }, 0.3, 0.3, wood(C.oak))
	end
	local c, s = cos(0.7), sin(0.7)
	local tilt = { { 1, 0, 0 }, { 0, c, s }, { 0, -s, c } }
	k:box({ 0, 3.5, 0 }, { 5, 0.25, 3.2 }, { mat = "wood", col = C.light, rot = tilt })
	k:box({ 0, 3.5 + 0.16 * c, 0.16 * s }, { 4, 0.06, 2.5 }, { col = hx("#4a7fae"), rot = tilt })
	for _, l in { { 0, 0.5, 2.6, 0.08 }, { 0, -0.5, 2.6, 0.08 }, { -1.3, 0, 0.08, 1 }, { 1.3, 0, 0.08, 1 }, { 0, -0.9, 1.4, 0.08 } } do
		k:box({ l[1], 3.5 + 0.2 * c - l[2] * s, 0.2 * s + l[2] * c }, { l[3], 0.05, l[4] }, { col = C.white, rot = tilt })
	end
end }
P.globe = { name = "Globe", place = "corner", w = 2.8, d = 2.8, h = 4.6, front = 0.8, draw = function(k)
	k:turned({ 0, 0, 0 }, { { 1, 0 }, { 0.9, 0.3 }, { 0.2, 0.6 }, { 0.2, 1.7 } }, 9, wood(C.oak))
	local ring = {}
	for i = 0, 12 do
		local a = i / 12 * math.pi - math.pi / 2 - 0.4
		ring[i + 1] = { cos(a) * 1.35, 3.1 + sin(a) * 1.35, 0 }
	end
	k:tube(ring, 0.09, 5, metal(C.brass, 0.6))
	k:turned({ 0, 1.95, 0 }, { { 0.02, 0 }, { 0.6, 0.17 }, { 1.03, 0.6 }, { 1.18, 1.15 }, { 1.03, 1.7 }, { 0.6, 2.13 }, { 0.02, 2.3 } }, 14, { col = hx("#5f97ad"), shine = 0.4 })
	for i = 0, 6 do
		local a, y = i * 2.4, -0.6 + (i % 4) * 0.42
		local R = math.sqrt(1.21 - y * y)
		k:gem({ cos(a) * R, 3.1 + y, sin(a) * R }, 0.5, 0.12, plain(hx("#a8b36a")), { cos(a) * R, y, sin(a) * R }, 7)
	end
end }
P.telescope = { name = "Telescope", place = "middle", w = 5, d = 5, h = 8, front = 2, draw = function(k)
	for i = 0, 2 do
		local a = i * TAU / 3 + 0.5
		k:bar({ cos(a) * 2, 0, sin(a) * 2 }, { 0, 4, 0 }, 0.32, 0.32, wood(C.oak))
	end
	k:turned({ 0, 3.8, 0 }, { { 0.5, 0 }, { 0.5, 0.6 }, { 0.2, 0.9 } }, 9, metal(C.brass, 0.6))
	local function at(t)
		return { 0, 4.9 + t * 0.62, t * 0.78 }
	end
	k:tube({ at(-2.6), at(-1) }, 0.42, 10, metal(C.brass, 0.6))
	k:tube({ at(-1), at(1.4) }, 0.62, 12, { col = CLOTH.blue, shine = 0.3 })
	k:tube({ at(1.4), at(3.4) }, 0.82, 12, metal(C.brass, 0.6))
	k:tube({ at(3.45), at(3.5) }, 0.7, 12, { col = C.glass, shine = 0.9 })
	k:tube({ at(-3), at(-2.6) }, 0.26, 8, plain(C.iron))
end }
P.orrery = { name = "Model of the planets", place = "middle", w = 5, d = 5, h = 6, front = 2, light = true, draw = function(k)
	k:turned({ 0, 0, 0 }, { { 1.5, 0 }, { 1.4, 0.4 }, { 0.4, 0.8 }, { 0.3, 3 }, { 0.6, 3.3 } }, 10, wood(C.oak))
	k:gem({ 0, 4.1, 0 }, 0.7, 0.75, plain(hx("#ffcf5a"), 2), nil, 9)
	k:lamp({ 0, 4.1, 0 }, { 1, 0.8, 0.45 }, 0.6)
	for i, p in { { 1.3, 0.2, 0.24, "#c9573a" }, { 1.8, 2.4, 0.34, "#5f97ad" }, { 2.3, 4.2, 0.44, "#d9b36a" } } do
		local R, a = p[1] :: number, p[2] :: number
		local ring = {}
		for j = 0, 20 do
			local g = j / 20 * TAU
			ring[j + 1] = { cos(g) * R, 4.1 + sin(g + i) * 0.35, sin(g) * R }
		end
		k:tube(ring, 0.06, 4, metal(C.brass, 0.7))
		k:gem({ cos(a) * R, 4.1 + sin(a + i) * 0.35, sin(a) * R }, p[3], p[3], { col = hx(p[4]), shine = 0.4 }, nil, 8)
	end
end }
P.cauldron = { name = "Cauldron", place = "middle", w = 3.2, d = 3.2, h = 3.6, front = 2, light = true, draw = function(k)
	for i = 0, 6 do
		local a = i * TAU / 7
		k:gem({ cos(a) * 1.25, 0.2, sin(a) * 1.25 }, 0.36, 0.3, { mat = "stone", col = C.stone }, nil, 6)
	end
	flame(k, 0, 0.1, 0, 0.6)
	k:turned({ 0, 0.8, 0 }, { { 0.2, 0 }, { 1.2, 0.5 }, { 1.45, 1.3 }, { 1.15, 2.1 }, { 1.35, 2.35 }, { 1.05, 2.35 } }, 12, metal(C.iron, 0.3))
	k:turned({ 0, 2.75, 0 }, { { 1.12, 0 }, { 0.02, 0.08 } }, 12, plain(hx("#7be06a"), 1.4))
	for i = 0, 3 do
		k:gem({ cos(i * 2.4) * 0.55, 2.9 + 0.1 * i, sin(i * 2.4) * 0.5 }, 0.2, 0.2, plain(hx("#b4f59a"), 1.2), nil, 7)
	end
	k:bar({ 0.3, 2.4, 0.2 }, { 1.3, 4.1, -0.6 }, 0.16, 0.16, wood(C.light))
end }
P.tank = { name = "Specimen tank", place = "wall", w = 3.6, d = 3.2, h = 7, front = 2, light = true, draw = function(k)
	k:turned({ 0, 0, 0 }, { { 1.55, 0 }, { 1.55, 0.9 }, { 1.3, 1.1 } }, 12, metal(C.brass))
	k:turned({ 0, 1, 0 }, { { 1.25, 0 }, { 1.3, 2.4 }, { 1.25, 4.6 } }, 12, { col = hx("#7fd0c4"), glow = 0.7, shine = 0.8 })
	k:turned({ 0, 5.5, 0 }, { { 1.55, 0 }, { 1.55, 0.6 }, { 0.8, 1.2 }, { 0.25, 1.45 }, { 0.02, 1.5 } }, 12, metal(C.brass))
	for i = 0, 3 do
		local a = i * TAU / 4 + 0.4
		k:bar({ cos(a) * 1.4, 0.8, sin(a) * 1.4 }, { cos(a) * 1.4, 5.7, sin(a) * 1.4 }, 0.16, 0.16, metal(C.brass))
	end
	k:lamp({ 0, 3.4, 0 }, { 0.5, 1, 0.9 }, 0.5)
end }

P.statue = { name = "Statue", place = "wall", w = 3.4, d = 3, h = 8.6, front = 2.4, draw = function(k)
	local stone = { mat = "stone", col = hx("#d6cfbd"), vary = 0.03 }
	k:box({ 0, 0.3, 0 }, { 3.2, 0.6, 2.8 }, stone)
	k:box({ 0, 1.4, 0 }, { 2.5, 1.8, 2.2 }, stone)
	k:box({ 0, 2.4, 0 }, { 2.9, 0.35, 2.6 }, stone)
	k:box({ 0, 1.4, 1.14 }, { 1.4, 0.8, 0.1 }, metal(C.brass, 0.6))
	k:turned({ 0, 2.55, 0 }, { { 0.95, 0 }, { 0.75, 1.2 }, { 0.6, 2.2 }, { 0.8, 3.1 }, { 0.5, 3.6 }, { 0.2, 3.75 } }, 10, stone)
	k:turned({ 0, 6.2, 0 }, { { 0.18, 0 }, { 0.46, 0.4 }, { 0.42, 0.85 }, { 0.02, 1.15 } }, 9, stone)
	k:tube({ { 0.7, 5.6, 0 }, { 1.05, 4.7, 0.35 }, { 0.6, 4.2, 0.95 } }, 0.24, 6, stone)
	k:tube({ { -0.7, 5.6, 0 }, { -1.05, 4.7, 0.35 }, { -0.6, 4.2, 0.95 } }, 0.24, 6, stone)
	k:bar({ 0, 2.7, 1 }, { 0, 4.5, 1 }, 0.3, 0.12, metal(C.brass, 0.6))
	k:box({ 0, 4.5, 1 }, { 1.1, 0.16, 0.2 }, metal(C.brass, 0.6))
	k:web(4, 4, function(u, v)
		local a = math.pi * (1.15 + u * 0.7)
		return { cos(a) * (0.75 + v * 0.5), 5.9 - v * 3.2, sin(a) * (0.6 + v * 0.55) }
	end, stone)
end }
P.hero = table.clone(P.statue) -- free on all sides, for a hall
P.hero.name, P.hero.place = "Statue in the room", "middle"
P.altar = { name = "Altar", place = "wall", w = 7, d = 3, h = 8, front = 4, light = true, draw = function(k, _, r)
	local stone = { mat = "stone", col = hx("#d9d0ba"), vary = 0.03 }
	k:box({ 0, 0.25, 0 }, { 7, 0.5, 3 }, stone)
	k:box({ 0, 1.8, 0.2 }, { 5, 2.6, 1.7 }, stone)
	k:box({ 0, 3.25, 0.2 }, { 5.6, 0.35, 2.1 }, stone)
	k:box({ 0, 2.7, 0.24 }, { 1.7, 1.5, 2.14 }, plain(CLOTH.gold))
	local pts = { { -2, 3.4, -1 }, { 2, 3.4, -1 } }
	for i = 0, 10 do
		table.insert(pts, { cos(i / 10 * math.pi) * 2, 5.8 + sin(i / 10 * math.pi) * 2, -1 })
	end
	k:start({ 0, 5.4, -1 }, plain(hx("#4c6f96")))
	k:face(pts, { 0, 0, 1 })
	k:web(14, 1, function(u, v)
		local a = u * math.pi
		return { cos(a) * (2 + v * 0.35), 5.8 + sin(a) * (2 + v * 0.35), -0.92 }
	end, metal(C.brass, 0.5))
	for _, s in { -1, 1 } do
		k:box({ s * 2.18, 4.6, -0.95 }, { 0.35, 2.6, 0.3 }, metal(C.brass, 0.5))
		GOODS.candle(k, s * 2, 3.42, 0.3, r)
	end
	k:gem({ 0, 6, -0.9 }, 0.75, 0.3, plain(C.warm, 1.8), { 0, 0, 1 }, 12)
	for i = 0, 7 do
		local a = i * TAU / 8
		k:bar({ cos(a) * 0.95, 6 + sin(a) * 0.95, -0.9 }, { cos(a) * 1.5, 6 + sin(a) * 1.5, -0.9 }, 0.14, 0.08, metal(C.brass, 0.6))
	end
	k:lamp({ 0, 5, 0.6 }, { 1, 0.82, 0.5 }, 0.8)
end }
P.pew = { name = "Pew", place = "rows", w = 7, d = 2.4, h = 3.4, front = 1.4, draw = function(k)
	k:box({ 0, 1.5, 0.1 }, { 6.6, 0.28, 1.7 }, wood(C.light))
	k:box({ 0, 2.5, -0.85 }, { 6.6, 1.5, 0.22 }, wood(C.light))
	for _, s in { -1, 1 } do
		k:box({ s * 3.35, 1.4, -0.05 }, { 0.3, 2.8, 2 }, wood(C.oak))
		k:box({ s * 3.35, 2.95, -0.8 }, { 0.34, 0.8, 0.45 }, wood(C.oak))
	end
end }
P.candles = { name = "Candle stand", place = "corner", w = 1.8, d = 1.8, h = 5.6, front = 0.4, light = true, draw = function(k)
	k:turned({ 0, 0, 0 }, { { 0.75, 0 }, { 0.65, 0.2 }, { 0.12, 0.5 }, { 0.12, 4.2 }, { 0.3, 4.4 } }, 8, metal(C.brass, 0.5))
	for i = -1, 1 do
		k:tube({ { 0, 3.7, 0 }, { i * 0.5, 3.6, 0 }, { i * 0.65, 4.4, 0 } }, 0.07, 5, metal(C.brass, 0.5))
		k:turned({ i * 0.65, 4.4, 0 }, { { 0.15, 0 }, { 0.14, 0.7 }, { 0.01, 0.7 } }, 6, plain(C.cream))
		k:gem({ i * 0.65, 5.25, 0 }, 0.08, 0.22, plain(C.warm, 2), nil, 4)
	end
	k:lamp({ 0, 5.2, 0 }, { 1, 0.75, 0.42 }, 0.5)
end }
P.dummy = { name = "Training dummy", place = "middle", w = 3.4, d = 2.4, h = 6, front = 2.4, draw = function(k)
	k:box({ 0, 0.2, 0 }, { 2.4, 0.4, 0.5 }, wood(C.oak))
	k:box({ 0, 0.2, 0 }, { 0.5, 0.42, 2.2 }, wood(C.oak))
	k:bar({ 0, 0.3, 0 }, { 0, 4.6, 0 }, 0.4, 0.4, wood(C.oak))
	k:bar({ -1.65, 3.9, 0 }, { 1.65, 3.9, 0 }, 0.35, 0.35, wood(C.oak))
	k:turned({ 0, 2, 0 }, { { 0.5, 0 }, { 0.75, 0.8 }, { 0.85, 1.8 }, { 0.4, 2.3 } }, 9, plain(C.sack))
	k:gem({ 0, 5, 0 }, 0.6, 0.7, plain(C.sack), nil, 9)
	k:tube({ { 0, 3.1, 0.68 }, { 0, 3.1, 0.8 } }, 0.55, 12, plain(CLOTH.red))
	k:tube({ { 0, 3.1, 0.78 }, { 0, 3.1, 0.92 } }, 0.25, 10, plain(C.white))
end }
P.gown = { name = "Dress form", place = "corner", w = 2.6, d = 2.6, h = 5.6, front = 1.4, draw = function(k)
	k:turned({ 0, 0, 0 }, { { 0.8, 0 }, { 0.7, 0.2 }, { 0.12, 0.4 }, { 0.12, 1.4 } }, 8, wood(C.oak))
	k:turned({ 0, 1, 0 }, { { 1.2, 0 }, { 0.95, 1 }, { 0.5, 2.1 }, { 0.72, 3 }, { 0.6, 3.5 }, { 0.2, 3.75 } }, 12, plain(CLOTH.plum))
	k:turned({ 0, 3.05, 0 }, { { 0.54, 0 }, { 0.56, 0.1 }, { 0.53, 0.2 } }, 12, plain(CLOTH.gold))
	k:turned({ 0, 4.7, 0 }, { { 0.18, 0 }, { 0.2, 0.25 }, { 0.3, 0.4 }, { 0.02, 0.75 } }, 8, wood(C.light))
end }
P.wheel = { name = "Potter's wheel", place = "middle", w = 3.4, d = 3.4, h = 3, front = 2, draw = function(k, _, r)
	legs(k, 3.2, 2.8, 1.7, 0.3, C.oak)
	k:box({ 0, 1.75, 0 }, { 3.4, 0.25, 3 }, wood(C.light))
	k:turned({ 0, 1.85, 0 }, { { 0.95, 0 }, { 0.95, 0.18 }, { 0.02, 0.18 } }, 14, { mat = "stone", col = C.stone })
	k:turned({ 0, 0.35, 0 }, { { 1.2, 0 }, { 1.2, 0.3 }, { 0.02, 0.3 } }, 12, { mat = "stone", col = C.stone })
	k:turned({ 0, 2.03, 0 }, { { 0.35, 0 }, { 0.6, 0.5 }, { 0.4, 0.85 }, { 0.48, 1 }, { 0.36, 1 } }, 11, plain(C.clay))
	GOODS.pot(k, 1.2, 1.88, -1, r)
end }

for name, col in CLOTH do
	P["rug" .. name] = { name = `Rug, {name}`, place = "rug", w = 9, d = 6.4, h = 0.12, front = 0, walk = true, draw = function(k)
		local function oval(a, b)
			local out = {}
			for i = 0, 23 do
				local g = i / 24 * TAU
				local c, s = cos(g), sin(g)
				out[i + 1] = { a * math.sign(c) * math.abs(c) ^ 0.6, b * math.sign(s) * math.abs(s) ^ 0.6 }
			end
			return out
		end
		for i, e in { { 4.5, 3.2, col }, { 4, 2.7, C.cream }, { 3.75, 2.45, col }, { 1.9, 1.25, C.cream }, { 1.6, 0.95, CLOTH[if name == "gold" then "red" else "gold"] } } do
			k:plate(oval(e[1], e[2]), 0, 0.02 + i * 0.02, { col = e[3], vary = 0.02, under = false })
		end
	end }
	P["banner" .. name] = { name = `Banner, {name}`, place = "hang", w = 2.2, d = 0.4, h = 4.6, y = 3.8, walk = true, draw = function(k)
		k:bar({ -1.1, 4.45, 0 }, { 1.1, 4.45, 0 }, 0.16, 0.16, metal(C.brass, 0.5))
		k:web(4, 5, function(u, v)
			return { (u - 0.5) * 1.8, 4.4 - v * (3.6 + 0.8 * (1 - math.abs(u * 2 - 1))), 0.05 + 0.08 * sin(u * 6 + v * 3) }
		end, { col = col, vary = 0.02 })
		k:gem({ 0, 2.6, 0.12 }, 0.5, 0.08, metal(C.brass, 0.6), { 0, 0, 1 }, 8)
	end }
end
P.map = { name = "Map", place = "hang", w = 4.4, d = 0.3, h = 3.2, y = 4.3, walk = true, draw = function(k)
	k:box({ 0, 1.6, 0 }, { 4.2, 2.9, 0.1 }, plain(C.paper))
	for _, y in { 0.12, 3.08 } do
		k:bar({ -2.2, y, 0.03 }, { 2.2, y, 0.03 }, 0.2, 0.2, wood(C.oak))
	end
	for i, p in { { -1, 1.9, 0.75, "#a8b36a" }, { 0.7, 1.3, 0.9, "#c9b27a" }, { 1.2, 2.4, 0.4, "#a8b36a" } } do
		k:gem({ p[1], p[2], 0.05 }, p[3], 0.05, plain(hx(p[4])), { 0, 0, 1 }, 7 + i)
	end
	for i = 0, 5 do
		k:box({ -1.2 + i * 0.42, 1.7 + 0.35 * sin(i * 1.3), 0.12 }, { 0.22, 0.08, 0.04 }, plain(CLOTH.red))
	end
end }
P.painting = { name = "Painting", place = "hang", w = 3.4, d = 0.4, h = 2.6, y = 4.5, walk = true, draw = function(k)
	k:box({ 0, 1.3, 0 }, { 3.3, 2.5, 0.2 }, metal(C.brass, 0.3))
	for _, b in { { 1.75, 1.1, "#a9d0de" }, { 1.05, 0.6, "#8fae6a" }, { 0.55, 0.5, "#6f9455" } } do
		k:box({ 0, b[1], 0.1 }, { 2.7, b[2], 0.06 }, plain(hx(b[3])))
	end
	k:gem({ -0.6, 1.75, 0.13 }, 0.45, 0.04, plain(C.white), { 0, 0, 1 }, 9)
	k:box({ 0.7, 1.15, 0.14 }, { 0.5, 0.45, 0.04 }, plain(C.cream))
	k:gem({ 0.7, 1.45, 0.14 }, 0.36, 0.04, plain(CLOTH.red), { 0, 0, 1 }, 3)
end }
P.shield = { name = "Shield and swords", place = "hang", w = 3.2, d = 0.6, h = 3.4, y = 4.2, walk = true, draw = function(k)
	for _, s in { -1, 1 } do
		k:bar({ -s * 1.4, 0.2, -0.05 }, { s * 1.4, 3.2, -0.05 }, 0.24, 0.08, metal(C.steel, 0.7))
		k:bar({ -s * 1.15, 0.05, -0.02 }, { -s * 0.75, 1, -0.02 }, 0.16, 0.16, plain(C.leather))
	end
	k:gem({ 0, 1.75, 0 }, 1.15, 0.35, wood(CLOTH.blue), { 0, 0, 1 }, 14)
	k:gem({ 0, 1.75, 0.18 }, 0.4, 0.3, metal(C.brass, 0.7), { 0, 0, 1 }, 10)
end }
P.trophy = { name = "Trophy horns", place = "hang", w = 3.2, d = 0.9, h = 3, y = 4.6, walk = true, draw = function(k)
	k:gem({ 0, 0.8, 0 }, 0.8, 0.18, wood(C.oak), { 0, 0, 1 }, 10)
	for _, s in { -1, 1 } do
		k:tube({ { s * 0.2, 1, 0.15 }, { s * 0.95, 1.2, 0.35 }, { s * 1.4, 2, 0.3 }, { s * 1.2, 2.8, 0.15 } }, function(t)
			return 0.22 * (1 - t) + 0.03
		end, 6, plain(C.cream))
	end
	k:gem({ 0, 0.9, 0.25 }, 0.35, 0.3, metal(C.brass), { 0, 0, 1 }, 8)
end }
P.toolboard = { name = "Tool board", place = "hang", w = 4.8, d = 0.5, h = 3, y = 4.1, walk = true, draw = function(k)
	k:box({ 0, 1.5, -0.08 }, { 4.7, 2.9, 0.16 }, wood(C.light))
	for i = 0, 4 do
		local x = -1.8 + i * 0.9
		k:bar({ x, 0.5, 0.12 }, { x, 2.2, 0.12 }, 0.15, 0.13, wood(C.oak))
		if i % 2 == 0 then
			k:box({ x, 2.3, 0.14 }, { 0.75, 0.32, 0.2 }, metal(C.steel, 0.5))
		else
			k:box({ x, 0.75, 0.12 }, { 0.42, 1, 0.08 }, metal(C.steel, 0.5))
		end
	end
end }
P.notice = { name = "Notice board", place = "hang", w = 5, d = 0.4, h = 3.4, y = 3.9, walk = true, draw = function(k, _, r)
	k:box({ 0, 1.6, 0 }, { 4.8, 3.1, 0.16 }, wood(C.light))
	for _, y in { 0.08, 3.15 } do
		k:box({ 0, y, 0.05 }, { 5, 0.26, 0.3 }, wood(C.oak))
	end
	for i = 0, 6 do
		k:box({ -1.75 + (i % 4) * 1.15, if i < 4 then 2.25 else 0.95, 0.11 }, { 0.8, 0.95 + 0.15 * r(), 0.05 }, plain(if i % 3 == 0 then C.white else C.paper))
		k:gem({ -1.75 + (i % 4) * 1.15, if i < 4 then 2.6 else 1.3, 0.17 }, 0.08, 0.05, plain(BRIGHT[1 + i % 6]), { 0, 0, 1 }, 5)
	end
end }
P.herbs = { name = "Drying herbs", place = "hang", w = 4.4, d = 1.4, h = 2.2, y = 5, walk = true, draw = function(k)
	k:bar({ -2, 2, 0.2 }, { 2, 2, 0.2 }, 0.16, 0.16, wood(C.oak))
	for i = 0, 4 do
		local x = -1.6 + i * 0.8
		k:bar({ x, 2, 0.2 }, { x, 1.4, 0.2 }, 0.07, 0.07, plain(C.rope))
		k:bunch({ x, 0.85, 0.2 }, 0.6, 5, if i % 2 == 0 then LEAF else { "#a894d6", "#6f7a4a" }, {})
	end
end }
P.wallshelf = { name = "Shelf on the wall", goods = "bottle", place = "hang", w = 4, d = 1.1, h = 1.6, y = 4.6, walk = true, draw = function(k, goods, r)
	k:box({ 0, 0.1, 0 }, { 4, 0.2, 1.1 }, wood(C.light))
	for _, s in { -1, 1 } do
		k:bar({ s * 1.5, -0.7, -0.45 }, { s * 1.5, 0, 0.35 }, 0.18, 0.18, wood(C.oak))
	end
	row(k, goods, -1.8, 1.8, 0.2, 0, r)
end }

---------------------------------------------------------------- Drawing one

Pieces.GOODS = { arms = "Arms", tool = "Tools", sack = "Sacks", bottle = "Bottles", flask = "Potions", book = "Books", scroll = "Scrolls", bread = "Bread", cheese = "Cheese", fruit = "Fruit", cloth = "Cloth", pot = "Pots", gear = "Helmets and boots", gem = "Gems", toy = "Toys", candle = "Candles", plant = "Plants", fish = "Fish", fossil = "Fossils", mug = "Mugs and plates", paper = "Papers", hat = "Hats", clock = "Clocks", log = "Timber" }
function Pieces.goodsFor(name: string): { any } -- { { key, name } }, or none
	local p, out = P[name], {}
	for key in if p.goods then p.of or GOODS else {} do
		table.insert(out, { key, Pieces.GOODS[key] })
	end
	table.sort(out, function(a, b)
		return a[2] < b[2]
	end)
	return out
end
function Pieces.list(places: { string }): { any } -- { { key, name } }
	local out = {}
	for key, p in P do
		if table.find(places, p.place) then
			table.insert(out, { key, p.name })
		end
	end
	table.sort(out, function(a, b)
		return a[2] < b[2]
	end)
	return out
end
Pieces.VERSION = 1 -- raise this when a piece is drawn differently, so that old uploads are not used again

Pieces.own = {} :: { [string]: any } -- [id or name]: { w, d, h } of a model of yours that stands in for the drawing (Models)
function Pieces.placeholder(id: string): (any, string?)
	local name, goods = string.match(id, "^(%a+):?(%w*)$")
	return P[name or ""], if goods ~= "" then goods else nil
end
function Pieces.get(id: string): (any, string?)
	local p, goods = Pieces.placeholder(id)
	local own = p and (Pieces.own[id] or Pieces.own[string.match(id, "^%a+") :: string])
	if own then
		p = table.clone(p)
		p.w, p.d, p.h, p.flue = own.w, own.d, own.h, nil
	end
	return p, goods
end
function Pieces.title(id: string): string
	local p, goods = Pieces.placeholder(id)
	return if goods and not p.flue then `{p.name}: {string.lower(Pieces.GOODS[goods])}` else p.name
end
function Pieces.draw(id: string): any -- a Kit
	local p, goods = Pieces.placeholder(id)
	local seed = 7
	for i = 1, #id do
		seed = (seed * 31 + string.byte(id, i)) % 1000003
	end
	local kit = S.Kit.new()
	p.draw(kit, goods, S.rng(seed))
	return kit
end

return Pieces
