--!native
--!optimize 2
--[[
	Decides which furniture goes into a room and where. Everything keeps clear of the doors and of the spot of whoever runs the room, and after each piece it walks
	through the room again: from the door you still have to reach that spot, every other door and the front of every piece. Nothing here touches the place.
]]
local Room = require(script.Parent.Room)
local Pieces = require(script.Parent.Pieces)
local L = require(script.Parent.Lists)
local Layout = {}
local Q, W = Room.Q, Room.W
local STEPS = { W, -W, 1, -1 }
local abs, max, min = math.abs, math.max, math.min

--[[
	What a room can be: { name, words of buildings it suits, counter = goods on it, first = one of each while they fit, more = again and again until it is full, hang, rug }
]]
Layout.ROOMS = {
	home = { name = "Home", words = {}, first = { "fireplace", "bed", "dining", "wardrobe", "low:book", "armchair", "plant" }, more = { "chest", "low:pot", "shelf:book", "clock", "plant", "armchair", "barrels" }, hang = { "painting", "wallshelf:plant", "herbs" }, rug = "ruggreen" },
	feed = { name = "Feed store", words = { "feed", "seed", "farm", "stable" }, counter = "sack", first = { "shelf:sack", "bales", "sacks", "low:plant", "rack:tool" }, more = { "shelf:sack", "sacks", "bales", "barrels", "crates", "table:fruit" }, hang = { "toolboard", "herbs", "bannergold" } },
	tools = { name = "Tool store", words = { "tool", "hardware" }, counter = "tool", first = { "rack:tool", "shelf:tool", "bench:tool", "grindstone", "crates" }, more = { "shelf:tool", "rack:tool", "low:tool", "table:tool", "barrels" }, hang = { "toolboard", "bannergold" } },
	gear = { name = "Equipment store", words = { "equipment", "armour", "armor", "outfitter", "weapon", "gear" }, counter = "gear", first = { "rack:arms", "armour", "shelf:gear", "low:gear", "chest" }, more = { "armour", "rack:arms", "table:gear", "shelf:gear", "crates" }, hang = { "shield", "bannerred" }, rug = "rugred" },
	bakery = { name = "Bakery", words = { "bakery", "baker", "bread" }, counter = "bread", first = { "oven", "shelf:bread", "table:bread", "sacks" }, more = { "low:bread", "shelf:bread", "barrels", "bench:bread" }, hang = { "wallshelf:pot", "herbs" } },
	grocer = { name = "Grocer", words = { "grocer", "general", "fruit" }, counter = "fruit", first = { "table:fruit", "shelf:bottle", "low:fruit", "sacks", "barrels" }, more = { "table:fruit", "shelf:pot", "crates", "low:cheese", "shelf:bread" }, hang = { "wallshelf:bottle", "herbs", "bannergreen" } },
	cheese = { name = "Cheese shop", words = { "cheese", "dairy" }, counter = "cheese", first = { "shelf:cheese", "table:cheese", "low:cheese", "barrels" }, more = { "shelf:cheese", "low:bottle", "crates", "table:cheese" }, hang = { "wallshelf:cheese", "bannergold" } },
	florist = { name = "Florist", words = { "florist", "flower", "herbalist", "sapling", "garden" }, counter = "plant", first = { "table:plant", "low:plant", "plant", "shelf:plant", "sacks" }, more = { "plant", "low:plant", "table:plant", "crates", "bench:pot" }, hang = { "herbs", "wallshelf:plant" } },
	tea = { name = "Tea house", words = { "tea", "cafe", "coffee" }, counter = "mug", first = { "fireplace", "dining", "shelf:pot", "low:mug", "plant" }, more = { "small", "dining", "plant", "small", "low:pot", "clock" }, hang = { "painting", "wallshelf:mug" }, rug = "ruggreen" },
	fish = { name = "Fishmonger", words = { "fish" }, counter = "fish", first = { "table:fish", "low:fish", "barrels", "trough" }, more = { "table:fish", "crates", "barrels", "shelf:bottle" }, hang = { "bannerblue", "trophy" } },
	toys = { name = "Toy shop", words = { "toy" }, counter = "toy", first = { "shelf:toy", "table:toy", "low:toy", "chest" }, more = { "shelf:toy", "low:toy", "table:toy", "armchair" }, hang = { "wallshelf:toy", "bannergold" }, rug = "rugred" },
	sweets = { name = "Sweet shop", words = { "sweet", "candy" }, counter = "bottle", first = { "shelf:bottle", "table:bottle", "low:bottle", "barrels" }, more = { "shelf:bottle", "low:bottle", "table:cheese", "plant" }, hang = { "wallshelf:bottle", "bannerplum" }, rug = "rugplum" },
	heroes = { name = "Hall of heroes", words = { "heroes", "trophy", "museum" }, first = { "hero", "statue", "armour", "table:gem", "low:gear", "rack:arms" }, more = { "hero", "armour", "candles", "statue", "hero", "low:fossil", "rack:arms", "table:gear", "plant" }, hang = { "bannerred", "shield", "trophy", "painting" }, rug = "rugred" },
	training = { name = "Training hall", words = { "training", "battle", "guard", "barracks" }, first = { "dummy", "rack:arms", "armour", "barrels" }, more = { "dummy", "rack:arms", "low:gear", "chest", "crates" }, hang = { "shield", "bannerred" } },
	science = { name = "Observatory", words = { "observatory", "star", "lens" }, first = { "telescope", "orrery", "desk:scroll", "shelf:book", "globe" }, more = { "shelf:scroll", "shelf:book", "low:book", "drafting", "candles" }, hang = { "map", "bannerblue" }, rug = "rugblue" },
	lab = { name = "Creature research lab", words = { "research", "lab", "creature" }, first = { "tank", "bench:flask", "desk:paper", "shelf:fossil", "table:fossil" }, more = { "tank", "shelf:flask", "low:fossil", "bench:flask", "shelf:book", "plant" }, hang = { "notice", "map" } },
	alchemy = { name = "Alchemist", words = { "alchemist", "alchemy", "potion", "magic", "witch" }, counter = "flask", first = { "cauldron", "shelf:flask", "bench:flask", "low:plant", "shelf:book" }, more = { "low:flask", "shelf:bottle", "candles", "barrels", "chest" }, hang = { "herbs", "wallshelf:flask" }, rug = "rugplum" },
	books = { name = "Bookshop", words = { "book", "library", "scholar", "school" }, counter = "book", first = { "shelf:book", "armchair", "globe", "table:book", "low:book" }, more = { "shelf:book", "low:book", "shelf:scroll", "armchair", "candles" }, hang = { "map", "painting" }, rug = "rugblue" },
	maps = { name = "Expeditions office", words = { "expedition", "map", "travel" }, counter = "scroll", first = { "shelf:scroll", "globe", "drafting", "chest", "crates" }, more = { "low:scroll", "crates", "shelf:gear", "desk:scroll", "barrels" }, hang = { "map", "notice", "bannergreen" }, rug = "ruggreen" },
	architect = { name = "Architect", words = { "architect", "builder" }, counter = "scroll", first = { "drafting", "shelf:scroll", "desk:paper", "table:scroll", "globe" }, more = { "drafting", "shelf:book", "low:scroll", "plant" }, hang = { "map", "painting" }, rug = "rugblue" },
	clocks = { name = "Clockmaker", words = { "clock", "watch" }, counter = "clock", first = { "clock", "bench:tool", "shelf:clock", "low:clock" }, more = { "clock", "low:clock", "shelf:clock", "table:clock" }, hang = { "wallshelf:clock", "toolboard" }, rug = "ruggold" },
	forge = { name = "Forge", words = { "forge", "blacksmith", "smithy", "smith" }, first = { "forge", "anvil", "trough", "bench:tool", "grindstone", "rack:arms" }, more = { "barrels", "rack:tool", "crates", "armour", "low:tool" }, hang = { "toolboard", "shield" } },
	crafts = { name = "Crafting shop", words = { "craft", "carpenter", "rope", "wood", "workshop" }, counter = "log", first = { "bench:log", "rack:tool", "shelf:log", "grindstone", "crates" }, more = { "bench:tool", "shelf:tool", "low:log", "barrels", "table:log" }, hang = { "toolboard", "notice" } },
	jewels = { name = "Jeweller", words = { "jewel", "glass", "gem" }, counter = "gem", first = { "table:gem", "shelf:gem", "low:gem", "chest", "candles" }, more = { "low:gem", "table:gem", "shelf:gem", "plant" }, hang = { "wallshelf:gem", "bannerplum" }, rug = "rugplum" },
	tailor = { name = "Tailor", words = { "tailor", "banner", "cloth", "boot", "weaver" }, counter = "cloth", first = { "shelf:cloth", "gown", "table:cloth", "wardrobe" }, more = { "gown", "low:cloth", "shelf:cloth", "chest", "low:hat" }, hang = { "wallshelf:cloth", "bannerplum" }, rug = "rugplum" },
	hats = { name = "Hat maker", words = { "hat " }, counter = "hat", first = { "shelf:hat", "table:hat", "gown", "low:hat" }, more = { "shelf:hat", "low:cloth", "table:hat", "chest" }, hang = { "wallshelf:hat", "bannergold" }, rug = "ruggold" },
	potter = { name = "Potter", words = { "potter", "pottery" }, counter = "pot", first = { "wheel", "shelf:pot", "oven", "table:pot" }, more = { "shelf:pot", "low:pot", "barrels", "wheel", "table:pot" }, hang = { "wallshelf:pot" } },
	candles = { name = "Candle maker", words = { "candle" }, counter = "candle", first = { "shelf:candle", "cauldron", "low:candle", "candles" }, more = { "low:candle", "table:candle", "candles", "barrels" }, hang = { "wallshelf:candle", "herbs" } },
	guild = { name = "League of explorers", words = { "league", "guild", "explorer", "adventur" }, counter = "scroll", first = { "fireplace", "long", "shelf:scroll", "globe", "rack:arms" }, more = { "long", "armchair", "low:fossil", "chest", "shelf:book", "crates", "dining" }, hang = { "notice", "map", "trophy", "bannergreen" }, rug = "ruggreen" },
	tavern = { name = "Tavern", words = { "tavern", "inn", "pub" }, counter = "mug", first = { "kegs", "fireplace", "dining", "long", "barrels" }, more = { "dining", "small", "long", "small", "barrels", "low:mug", "crates" }, hang = { "trophy", "painting", "wallshelf:mug", "bannerred" } },
	hall = { name = "Town hall", words = { "town hall", "hall", "council", "office" }, first = { "desk:paper", "long", "shelf:book", "statue", "plant" }, more = { "long", "low:scroll", "shelf:scroll", "candles", "clock", "plant", "desk:paper", "armchair" }, hang = { "bannerblue", "notice", "painting" }, rug = "rugblue" },
	temple = { name = "Temple", words = { "temple", "chapel", "shrine", "church" }, first = { "altar", "pew", "candles" }, more = { "candles", "plant", "statue" }, hang = { "bannergold", "bannerblue" }, rug = "ruggold" },
}

-- What suits a building of this name: the longest word that is in it. A plain house is a home.
function Layout.kindFor(name: string): string
	local words = string.lower(name) .. " "
	local best, most = if string.find(words, "shop") or string.find(words, "store") or string.find(words, "market") then "grocer" else "home", 0
	for _, e in L.entries(Layout.ROOMS) do
		for _, word in e[2].words do
			if #word > most and string.find(words, word, 1, true) then
				best, most = e[1], #word
			end
		end
	end
	return best
end

local DISK = {} -- someone walking needs 3 studs
for i = -3, 3 do
	for j = -3, 3 do
		if i * i + j * j <= 8 then
			table.insert(DISK, i * W + j)
		end
	end
end

-- The squares under a piece w wide and d deep that looks to nx, nz
local function under(x, z, nx, nz, w, d): { number }
	local out, seen = {}, {}
	w, d = w + 0.4, max(0.2, d - 0.3) -- a hand's width at its sides; its back may touch the wall
	local a, b = max(1, math.ceil(w / 0.4)), max(1, math.ceil(d / 0.4))
	for i = 0, a do
		local u = (i / a - 0.5) * w
		for j = 0, b do
			local v = (j / b - 0.5) * d
			local c = Room.at(x + nz * u + nx * v, z - nx * u + nz * v)
			if not seen[c] then
				seen[c] = true
				table.insert(out, c)
			end
		end
	end
	return out
end
Layout.under = under

-- The spot of whoever runs the room, and the way they look: given, or before the wall opposite the widest way in
function Layout.keeper(room: any, look: boolean): any
	local main = room.doors[1]
	for _, d in room.doors do
		if d.beyond > main.beyond or d.beyond == main.beyond and d.w > main.w then
			main = d
		end
	end
	if look then
		for _, d in room.doors do -- the door they look at
			if d.nz > 0.5 and (main.nz < 0.5 or d.beyond > main.beyond) then
				main = d
			end
		end
		return { x = 0, z = 0, lx = 0, lz = -1, door = main }
	end
	local b, lx, lz = room.box, 0, -1
	if main then
		lx, lz = -main.nx, -main.nz
	end
	local mx, mz = (b[1] + b[2]) / 2, (b[3] + b[4]) / 2
	local x = if lx > 0.5 then b[1] + 4 elseif lx < -0.5 then b[2] - 4 else mx
	local z = if lz > 0.5 then b[3] + 4 elseif lz < -0.5 then b[4] - 4 else mz
	return { x = x, z = z, lx = lx, lz = lz, door = main }
end

--[[
	kind: a key of ROOMS. full: 0 to 1. dice: a function that gives numbers from 0 to 1.
	Returns { { id, x, y, z, nx, nz } }: the middle of its foot in room.frame, and the way it looks.
]]
function Layout.plan(room: any, kind: string, full: number, keeper: any, dice: () -> number, pause: () -> ()): { any }
	local R, inside, walk = Layout.ROOMS[kind], room.inside, room.walk
	local space = if room.area < 260 then 0.45 else 1 -- little rooms are narrower between the pieces
	local solid, clear, tall, near = {}, {}, {}, {} -- a piece stands there; keep it free; it reaches head height; how many blocked squares are within a step
	local lx, lz, door = keeper.lx, keeper.lz, keeper.door
	for _, c in room.list do
		local n = 0
		for _, d in DISK do
			if not walk[c + d] then
				n += 1
			end
		end
		near[c] = n
	end
	local function keep(x, z, nx, nz, w, d)
		for _, c in under(x, z, nx, nz, w, d) do
			clear[c] = true
		end
	end
	keep(keeper.x, keeper.z, lx, lz, 3, 3)
	for _, d in room.doors do
		local deep = if d == door then math.clamp(math.sqrt((d.x - keeper.x) ^ 2 + (d.z - keeper.z) ^ 2) - 4.7, 2.8, 5.6) else 3
		keep(d.x + d.nx * deep / 2, d.z + d.nz * deep / 2, d.nx, d.nz, d.w + 0.8, deep)
	end
	local start = if door then Room.at(door.x + door.nx * 1.8, door.z + door.nz * 1.8) else Room.at(keeper.x, keeper.z)

	-- where you can walk from the door as things stand
	local function reach(): { [number]: boolean }
		local seen, todo = { [start] = true }, { start }
		while #todo > 0 do
			local c = table.remove(todo) :: number
			for _, d in STEPS do
				local to = c + d
				if inside[to] and not seen[to] and near[to] == 0 then
					seen[to] = true
					table.insert(todo, to)
				end
			end
		end
		return seen
	end
	local function by(seen, x, z, r): boolean -- is anywhere within r of x, z reached?
		for i = -r, r, Q do
			for j = -r, r, Q do
				if seen[Room.at(x + i, z + j)] then
					return true
				end
			end
		end
		return false
	end
	local goals, first = {}, reach()
	local function goal(x, z, r) -- only what can be reached in the empty room
		if by(first, x, z, r) then
			table.insert(goals, { x, z, r })
		end
	end
	goal(keeper.x, keeper.z, 1)
	for _, d in room.doors do
		goal(d.x + d.nx * 1.8, d.z + d.nz * 1.8, 1)
	end

	local out, used, walls = {}, 0, room.walls
	local function free(cells, high): boolean
		for _, c in cells do
			if not inside[c] or solid[c] or clear[c] or high and (room.glass[c] or tall[c]) then
				return false
			end
		end
		return true
	end
	local function open(cells): boolean -- the floor before it may be kept free for more than one
		for _, c in cells do
			if not inside[c] or solid[c] then
				return false
			end
		end
		return true
	end
	local function mark(cells, by_)
		for _, c in cells do
			if not solid[c] == (by_ > 0) then
				solid[c] = if by_ > 0 then true else nil
				for _, d in DISK do
					near[c + d] = (near[c + d] or 0) + by_
				end
			end
		end
	end
	-- Puts a piece there if everything can still be reached
	local function put(id, p, x, z, nx, nz): boolean
		local cells = under(x, z, nx, nz, p.w, p.d)
		local fresh = {}
		for _, c in cells do
			if not solid[c] then
				table.insert(fresh, c)
			end
		end
		mark(fresh, 1)
		local seen = reach()
		local fine = true
		for _, g in goals do
			fine = fine and by(seen, g[1], g[2], g[3])
		end
		local fx, fz = x + nx * (p.d / 2 + 1.8), z + nz * (p.d / 2 + 1.8)
		local serves = p.place ~= "corner"
		fine = fine and (not serves or by(seen, fx, fz, 1.5))
		if not fine then
			mark(fresh, -1)
			return false
		end
		if serves then
			table.insert(goals, { fx, fz, 1.5 })
		end
		for _, c in cells do
			tall[c] = tall[c] or p.h > 3.8 or nil
		end
		local front = p.front * space
		for _, side in if p.place == "middle" then { 0, 1, 2, 3 } else { 0 } do
			local sx, sz, deep, wide = nx, nz, p.d, p.w
			for _ = 1, side do
				sx, sz, deep, wide = sz, -sx, wide, deep
			end
			keep(x + sx * (deep + front) / 2, z + sz * (deep + front) / 2, sx, sz, wide - 0.6, front)
		end
		used += p.w * p.d
		table.insert(out, { id = id, x = x, y = 0, z = z, nx = nx, nz = nz })
		return true
	end
	local function best(tries: { any }, id, p): boolean
		table.sort(tries, function(a, b)
			return a[1] > b[1]
		end)
		for i = 1, min(#tries, 12) do
			local t = tries[i]
			if put(id, p, t[2], t[3], t[4], t[5]) then
				return true
			end
		end
		return false
	end

	local function twin(id, x, z): boolean -- does the same piece stand on the other side of the aisle?
		local off = (x - keeper.x) * lz - (z - keeper.z) * lx
		local mx, mz = x - 2 * off * lz, z + 2 * off * lx
		for _, o in out do
			if o.id == id and abs(o.x - mx) < 0.6 and abs(o.z - mz) < 0.6 then
				return abs(off) > 1
			end
		end
		return false
	end
	local function atWall(id, p): boolean
		local tries, high, front = {}, p.h > 3.8, p.front * space
		local b = room.box
		local half = max(1, (if abs(lx) > 0.5 then b[4] - b[3] else b[2] - b[1]) / 2)
		local mid = if abs(lx) > 0.5 then (b[3] + b[4]) / 2 else (b[1] + b[2]) / 2
		for _, w in walls do
			local nx, nz = w.nx, w.nz
			for push = 0, if room.round then 1.5 else 0.25, 0.25 do
				local off = p.d / 2 + 0.05 + push
				local x, z = w.x + nx * off, w.z + nz * off
				if not free(under(x, z, nx, nz, p.w, p.d), high) then
					continue
				end
				if p.front > 0 and not open(under(x + nx * (p.d + front) / 2, z + nz * (p.d + front) / 2, nx, nz, p.w - 1, front)) then
					break
				end
				local touch, corner = 0, false
				for s = -1, 1, 2 do
					local u = s * (p.w / 2 + 0.45)
					local c = Room.at(x + nz * u, z - nx * u)
					if not inside[c] and not walk[c] then
						touch, corner = touch + 1, true
					elseif solid[c] then
						touch += 1
					end
				end
				local back = nx * lx + nz * lz -- 1: the wall behind whoever runs the room
				local score = dice() * 0.7 + touch * (if p.place == "corner" then 0.8 else 0.45) + (if corner and p.place == "corner" then 0.7 else 0)
				if high then
					score += back * 0.35
				elseif p.low then
					score -= back * 0.2 -- under the windows at the front
				end
				if p.light or p.place == "wall" and p.w > 6 then -- a fire or an altar stands in the middle of its wall
					local along = if abs(nx) > abs(nz) then z - (b[3] + b[4]) / 2 else x - (b[1] + b[2]) / 2
					score += 1.2 - 1.6 * abs(along) / half - touch * 0.45
				end
				if id == "altar" then
					score += back * 6 - 3 * abs((if abs(lx) > 0.5 then z else x) - mid) / half
				end
				if twin(id, x, z) then
					score += 0.6
				end
				table.insert(tries, { score, x, z, nx, nz })
				break
			end
		end
		return best(tries, id, p)
	end
	local function inMiddle(id, p): boolean
		local tries = {}
		for _, c in room.list do
			local x, z = Room.spot(c)
			if x % 1.5 ~= 0 or z % 1.5 ~= 0 then
				continue
			end
			for turn = 0, if p.w == p.d then 0 else 1 do
				local nx, nz = if turn == 0 then lx else -lz, if turn == 0 then lz else lx
				if free(under(x, z, nx, nz, p.w, p.d), false) and open(under(x, z, nx, nz, p.w + 2 * p.front * space - 0.4, p.d + 2 * p.front * space)) then
					local score = dice() * 0.6 + (if turn == 0 then 0.15 else 0) + (if twin(id, x, z) then 1 else 0)
					for _, o in out do -- in line with the others
						if Pieces.get(o.id).place == "middle" and (abs(o.x - x) < 0.3 or abs(o.z - z) < 0.3) then
							score += 0.5
							break
						end
					end
					for _, o in if p.by then out else {} do
						if string.find(o.id, p.by, 1, true) == 1 then
							score -= 0.3 * math.sqrt((o.x - x) ^ 2 + (o.z - z) ^ 2)
						end
					end
					table.insert(tries, { score, x, z, nx, nz })
				end
			end
			if #tries % 40 == 0 then
				pause()
			end
		end
		return best(tries, id, p)
	end
	local function inRows(id, p): boolean -- both sides of an aisle, looking at whoever runs the room
		local n, any = max(1, math.ceil(full * 6)), false
		for r = 0, n - 1 do
			for s = -1, 1, 2 do
				local a, along = s * (p.w / 2 + 1.8), 8 + r * 4.4
				local x, z = keeper.x + lx * along - lz * a, keeper.z + lz * along + lx * a
				if free(under(x, z, -lx, -lz, p.w, p.d), false) then
					any = put(id, p, x, z, -lx, -lz) or any
				end
			end
		end
		return any
	end
	local function add(id): boolean
		pause()
		local p = Pieces.get(id)
		if p.flue and room.high > 9.4 then
			id ..= ":" .. math.ceil(room.high)
		end
		if p.h > room.high + 0.5 then
			return false
		end
		local name, goods = string.match(id, "^(%a+):?(%w*)$")
		if p.place == "middle" and inMiddle(id, p) then
			return true
		elseif p.place == "rows" then
			return inRows(id, p)
		end
		return atWall(id, p) or (name == "shelf" or name == "low") and atWall("narrow:" .. goods, Pieces.get("narrow:" .. goods))
	end

	if R.counter and room.area > 160 then
		for _, name in { "counter", "counterS" } do
			local p, stood = Pieces.get(`{name}:{R.counter}`), false
			for _, shift in { 0, 1.5, -1.5, 3, -3 } do
				local x, z = keeper.x + lx * 3.2 - lz * shift, keeper.z + lz * 3.2 + lx * shift
				if not stood and free(under(x, z, lx, lz, p.w, p.d), false) and open(under(x + lx * 2.4, z + lz * 2.4, lx, lz, p.w - 1, 2.4)) then
					stood = put(`{name}:{R.counter}`, p, x, z, lx, lz)
				end
			end
			if stood then
				break
			end
		end
	end
	if door then -- a straight way in
		local tx, tz = keeper.x + lx * 5.5, keeper.z + lz * 5.5
		local dx, dz = tx - door.x, tz - door.z
		local long = math.sqrt(dx * dx + dz * dz)
		if long > 1 then
			keep((door.x + tx) / 2, (door.z + tz) / 2, dx / long, dz / long, 2.4, long)
		end
	end
	local want = (0.07 + 0.3 * full) * room.area
	for i, id in R.first do
		if i <= 2 or used < want then
			add(id)
		end
	end
	local misses, i, count, most = 0, 0, {}, 2 + room.area // 400 -- not too many of one kind
	while used < want and misses < #R.more and #out < 60 do
		i += 1
		local id = R.more[(i - 1) % #R.more + 1]
		count[id] = (count[id] or 0) + 1
		misses = if count[id] <= most and add(id) then 0 else misses + 1
	end

	-- on the walls, above what is low
	for k = 1, math.floor(full * #walls * Q / 9 + 0.5) do
		pause()
		local id = R.hang[(k - 1) % #R.hang + 1]
		local p, tries = Pieces.get(id), {}
		if p.y + p.h > room.high then
			continue
		end
		for _, w in walls do
			local x, z = w.x + w.nx * (p.d / 2 + 0.04), w.z + w.nz * (p.d / 2 + 0.04)
			local fine = true
			for _, c in under(w.x + w.nx * 0.5, w.z + w.nz * 0.5, w.nx, w.nz, p.w + 0.6, 0.9) do
				fine = fine and inside[c] and not tall[c] and not room.glass[c]
			end
			if fine then
				table.insert(tries, { dice(), x, z, w.nx, w.nz })
			end
		end
		table.sort(tries, function(a, b)
			return a[1] > b[1]
		end)
		local t = tries[1]
		if t then
			table.insert(out, { id = id, x = t[2], y = p.y, z = t[3], nx = t[4], nz = t[5] })
			for _, c in under(t[2] + t[4] * 0.4, t[3] + t[5] * 0.4, t[4], t[5], p.w + 0.6, 1) do
				tall[c] = true
			end
		end
	end
	if R.rug then -- where there is the most room
		local p, top = Pieces.get(R.rug), nil
		for _, c in room.list do
			local x, z = Room.spot(c)
			if x % 1 == 0 and z % 1 == 0 then
				for turn = 0, 1 do
					local nx, nz = if turn == 0 then lx else -lz, if turn == 0 then lz else lx
					if open(under(x, z, nx, nz, p.w, p.d)) then
						local score = -abs((x - keeper.x) * lz - (z - keeper.z) * lx) - 0.4 * abs((x - keeper.x) * lx + (z - keeper.z) * lz - 9) - turn
						if not top or score > top[1] then
							top = { score, x, z, nx, nz }
						end
					end
				end
			end
		end
		if top then
			table.insert(out, { id = R.rug, x = top[2], y = 0.02, z = top[3], nx = top[4], nz = top[5] })
		end
	end
	return out
end

return Layout
