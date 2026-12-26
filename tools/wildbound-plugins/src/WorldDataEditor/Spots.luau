-- The places in Data/Mainland (and the battle spots, which are parts): what there is, where it may go, and writing it.
-- An entry is a row as in the file: grounds, trees and bushes { x, z }; signs { zone, x, z, dx, dz }; posts and battle spots { x, z, dx, dz }; bridges { x, z, y, x2, z2, y2 }.
local Core = script.Parent.Core
local BattleSpot, Data, Ground, Land, Literal, Source = require(Core.BattleSpot), require(Core.Data), require(Core.Ground), require(Core.Land), require(Core.Literal), require(Core.Source)
local Spots = {}

local HEAD = "local Mainland = {"
-- list: many in each zone. mine: its name in Protect. room: studs to keep free round it, beyond the other thing's own. skip: what it may stand in or beside.
-- models: names in Workspace.Wilds that move with it, seen and unseen
Spots.KINDS = {
	areas = { words = "Creature grounds", one = "creature ground", list = true, room = 75, skip = { tree = true, bush = true } },
	trees = { words = "Trees to chop", one = "choppable tree", list = true, counted = true, room = 4, skip = { area = true } },
	forage = { words = "Berry bushes", one = "berry bush", list = true, counted = true, room = 4, skip = { area = true } },
	signs = { words = "Zone signs", room = 6, skip = { town = true, harbour = true, outpost = true }, models = { ZoneSign = true, SignPost = true, zone_sign = true } },
	posts = { words = "Travel posts", room = 6, skip = { outpost = true }, models = { TravelPost = true, PostBase = true, PostLight = true, travel_post = true } },
	bridges = { words = "Bridges", room = 0, skip = {}, models = { Bridge = true, Rail = true, Post = true, bridge_section = true } },
	spots = { words = "Battle spots", room = 30, skip = { area = true } },
}
Spots.ORDER = { "areas", "trees", "forage", "signs", "posts", "bridges", "spots" }

-- Everything of one kind: { kind, path, entry, zone, words, part }
function Spots.items(map: any, names: any, kind: string, zone: string): { any }
	local out = {}
	local function put(item)
		item.kind = kind
		table.insert(out, item)
	end
	if Spots.KINDS[kind].list then
		for i, entry in map[kind][zone] do
			local note = if kind ~= "areas" then "" elseif i == 1 then ", the nearest to town" elseif i == #map.areas[zone] then ", the alpha's" else ""
			put({ path = { kind, zone, i }, entry = entry, zone = zone, words = `{Spots.KINDS[kind].one} {i} in {names[zone]}{note}` })
		end
	elseif kind == "signs" then
		for i, entry in map.signs do
			put({ path = { "signs", i }, entry = entry, zone = entry[1], words = `sign {i}, for {names[entry[1]]}` })
		end
	elseif kind == "posts" then
		for _, id in map.ids do
			if map.posts[id] then
				put({ path = { "posts", id }, entry = map.posts[id], zone = id, words = `travel post in {names[id]}` })
			end
		end
	elseif kind == "bridges" then
		for i, entry in map.bridges do
			put({ path = { "bridges", i }, entry = entry, words = `bridge {i}` })
		end
	else
		local arenas = workspace:FindFirstChild("BattleArenas")
		for _, part in if arenas then arenas:GetChildren() else {} do
			if part:IsA("BasePart") then
				local look = part.CFrame.LookVector
				local long = math.max(math.sqrt(look.X ^ 2 + look.Z ^ 2), 1e-3)
				put({ part = part, entry = { part.Position.X, part.Position.Z, look.X / long, look.Z / long }, zone = names[part.Name] and part.Name, words = `battle spot for {names[part.Name] or "the " .. part.Name}` })
			end
		end
	end
	return out
end

---------------------------------------------------------------- Where it is

-- The middle, which way it points, and half its length: x, z, dx, dz, half
function Spots.pose(kind: string, e: { any }): (number, number, number?, number?, number?)
	if kind == "signs" then
		return e[2], e[3], e[4], e[5]
	elseif kind == "bridges" then
		local dx, dz = e[4] - e[1], e[5] - e[2]
		local long = math.sqrt(dx * dx + dz * dz)
		return (e[1] + e[4]) / 2, (e[2] + e[5]) / 2, dx / long, dz / long, long / 2
	end
	return e[1], e[2], e[3], e[4]
end

local function round(value: number, parts: number): number
	return math.round(value * parts) / parts + 0 -- (never -0)
end

-- The same row somewhere else, turned by `degrees`, in the file's own rounding. A bridge keeps its length; its ends go to the land's height.
function Spots.moved(kind: string, e: { any }, x: number, z: number, degrees: number): { any }
	local _, _, dx, dz, half = Spots.pose(kind, e)
	if not dx then
		return { math.round(x) + 0, math.round(z) + 0 }
	end
	local c, s = math.cos(math.rad(degrees)), math.sin(math.rad(degrees))
	local tx, tz = dx * c - dz * s, dx * s + dz * c
	if kind == "bridges" then
		local ax, az, bx, bz = round(x - tx * half, 10), round(z - tz * half, 10), round(x + tx * half, 10), round(z + tz * half, 10)
		return { ax, az, round(Ground(ax, az) or e[3], 10), bx, bz, round(Ground(bx, bz) or e[6], 10) }
	end
	if degrees ~= 0 then
		dx, dz = round(tx, 100), round(tz, 100)
	end
	x, z = round(x, 10), round(z, 10)
	return if kind == "signs" then { e[1], x, z, dx, dz } else { x, z, dx, dz }
end

local function frame(kind: string, e: { any }): CFrame
	if kind == "bridges" then
		local a, b = Vector3.new(e[1], e[3], e[2]), Vector3.new(e[4], e[6], e[5])
		return CFrame.lookAt((a + b) * 0.5, b)
	end
	local x, z, dx, dz = Spots.pose(kind, e)
	local y = Ground(x, z) or 0
	return CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(x + dx, y, z + dz))
end

-- What stands in the world for this item: the part, or its models and their unseen helpers
function Spots.things(item: any): { any }
	local models, out, taken = Spots.KINDS[item.kind].models, {}, {}
	if item.part then
		return { item.part }
	end
	local wilds = models and workspace:FindFirstChild("Wilds")
	if not wilds then
		return out
	end
	local x, z, dx, dz, half = Spots.pose(item.kind, item.entry)
	for _, thing in wilds:GetDescendants() do
		if models[thing.Name] and (thing:IsA("Model") or thing:IsA("BasePart")) and not taken[thing.Parent] then
			local p = thing:GetPivot().Position
			local along = math.clamp((p.X - x) * dx + (p.Z - z) * dz, -(half or 0), half or 0)
			if (p.X - x - dx * along) ^ 2 + (p.Z - z - dz * along) ^ 2 < 12 ^ 2 then
				table.insert(out, thing)
			end
			taken[thing] = true -- what is inside it moves along
		elseif taken[thing.Parent] then
			taken[thing] = true
		end
	end
	return out
end

-- Where each of them goes: { { thing, from, to } }
function Spots.moves(item: any, entry: { any }): { any }
	local out, things = {}, Spots.things(item)
	if #things > 0 then
		local from, to = frame(item.kind, item.entry), frame(item.kind, entry)
		for _, thing in things do
			local now = thing:GetPivot()
			table.insert(out, { thing = thing, from = now, to = to:ToWorldSpace(from:ToObjectSpace(now)) })
		end
	end
	return out
end

---------------------------------------------------------------- Is it a good place?

-- The land round a place, with where you can walk (from the edges of what is read: an estimate)
local function survey(map: any, x: number, z: number, reach: number): any
	local blocks, i, k = {}, (x - map.X0) // map.CELL, (z - map.Z0) // map.CELL
	for a = i - reach, i + reach do
		for c = k - reach, k + reach do
			table.insert(blocks, { a, c })
		end
	end
	local function pause() end
	local land = Land.read(map, blocks, {}, pause)
	land:decks(map)
	land:walk({}, true, pause)
	return land
end

-- game: { map, names, scene, protect }. Returns why it can't go there, or nil; and what to look at.
function Spots.check(item: any, entry: { any }, game: any): (string?, { string })
	local kind, map, names, notes = Spots.KINDS[item.kind], game.map, game.names, {}
	local x, z, dx, dz = Spots.pose(item.kind, entry)
	if not Ground(x, z) and item.kind ~= "bridges" then
		return "there is no land", notes
	end
	local zone = map.zoneAt(x, z)
	if item.zone and item.zone ~= zone and item.kind ~= "signs" then -- (a sign can stand just outside its zone)
		local where = if zone then `that is in {names[zone]}, not in {names[item.zone]}` else "that isn't in any zone"
		if item.kind ~= "spots" then
			return where, notes
		end
		table.insert(notes, `{string.upper(string.sub(where, 1, 1))}{string.sub(where, 2)}.`)
	end
	local ends = if item.kind == "bridges" then { { entry[1], entry[2] }, { entry[4], entry[5] } } else { { x, z } }
	local degrees = if zone == "volcano" then 50 else 40
	for n, at in if item.kind == "spots" then {} else ends do
		local land = survey(map, at[1], at[2], if item.kind == "areas" then 3 else 2)
		local i, side = land:cell(at[1], at[2]), if #ends == 2 then `One end` else "It"
		if not i then
			return `{string.lower(side)} has no land under it`, notes
		end
		local steep, wet = land:lie(at[1], at[2], if item.kind == "areas" then map.AREA else 6, degrees)
		if item.kind == "areas" then
			if wet > 0.3 then
				table.insert(notes, `{math.round(wet * 100)}% of it is under water.`)
			end
			if steep > 0.25 then
				table.insert(notes, `{math.round(steep * 100)}% of it is too steep.`)
			end
		elseif land:is(i, Land.WET) then
			return `{string.lower(side)} is in the water`, notes
		elseif steep > 0.5 and item.kind ~= "bridges" then
			table.insert(notes, "It is on a steep slope.")
		end
		if not land:reachable(at[1], at[2], if item.kind == "areas" then 24 else 9) then
			table.insert(notes, `{side} can't be walked to, as far as I can tell.`)
		end
		if item.kind == "posts" then -- HubServer lands travellers 10 studs on
			local step = land:cell(at[1] + dx * 10, at[2] + dz * 10)
			if not step or land:is(step, Land.WET) then
				table.insert(notes, "Travellers land 10 studs in front of it, and there is no dry land there.")
			end
		end
	end
	if item.kind == "spots" then
		for _, problem in BattleSpot(frame("spots", entry), game.scene, { workspace:FindFirstChild("BattleArenas") :: any, workspace.Terrain }) do
			table.insert(notes, `The battle: {problem}.`)
		end
	end
	local ox, oz = Spots.pose(item.kind, item.entry)
	for _, at in ends do
		local near = game.protect:why(Vector3.new(at[1], 0, at[2]), kind.room, function(q)
			local itself = if q.kind == "bridge" then item.kind == "bridges" and q[1] == item.entry[1] and q[2] == item.entry[2] else not item.new and q.x == ox and q.z == oz
			return itself or kind.skip[q.kind] == true or q.kind == "town" and item.kind == "spots" and not item.zone -- (the town's own arena)
		end)
		if near then
			table.insert(notes, `It is on or close to {near}.`)
			break
		end
	end
	if item.kind == "posts" and (x ~= ox or z ~= oz) then
		table.insert(notes, "The outpost and its paths don't move with it.")
	end
	return nil, notes
end

-- The first ground should be the nearest to town and the last, the alpha's, the farthest
function Spots.order(list: { any }): { string }
	local near, far, notes = 1, 1, {}
	for i, p in list do
		local d = p[1] ^ 2 + p[2] ^ 2
		near = if d < list[near][1] ^ 2 + list[near][2] ^ 2 then i else near
		far = if d > list[far][1] ^ 2 + list[far][2] ^ 2 then i else far
	end
	if near ~= 1 then
		table.insert(notes, `Ground {near} is now nearer to town than ground 1.`)
	end
	if far ~= #list then
		table.insert(notes, `Ground {far} is now farther from town than the alpha's, ground {#list}.`)
	end
	return notes
end

---------------------------------------------------------------- Writing

local function copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for key, each in value do
		out[key] = copy(each)
	end
	return out
end
local function same(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b or type(a) == "function" and type(b) == "function"
	end
	for key, each in a do
		if not same(each, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end
local function inList(data: any, path: { any }): (any, any)
	for i = 1, #path - 1 do
		data = data[path[i]]
	end
	return data, path[#path]
end

local function written(value: number, direction: boolean): string
	return if direction then string.format("%.2f", value) else (string.gsub(string.format("%.1f", value), "%.0$", ""))
end

-- The part of the text that differs, with a neighbour on each side, long enough to be there only once: old, new
local function piece(text: string, new: string): (string, string)
	local function agree(most: number, look: (string, number) -> string): number
		local low, high = 0, most
		while low < high do
			local middle = (low + high + 1) // 2
			if look(text, middle) == look(new, middle) then
				low = middle
			else
				high = middle - 1
			end
		end
		return low
	end
	local short = math.min(#text, #new)
	local head = agree(short, function(t, n)
		return string.sub(t, 1, n)
	end)
	local tail = agree(short - head, function(t, n)
		return string.sub(t, #t - n + 1)
	end)
	local from, to, rounds = head + 1, #text - tail, 0
	while rounds < 2 or string.find(text, string.sub(text, from, to), from + 1, true) or string.find(text, string.sub(text, from, to), 1, true) ~= from do
		rounds += 1
		repeat
			from -= 1
		until from <= 1 or string.sub(text, from, from) == "{"
		repeat
			to += 1
		until to >= #text or string.sub(text, to, to) == "}"
		from, to = math.max(from, 1), math.min(to, #text)
	end
	return string.sub(text, from, to), string.sub(new, from, #new - (#text - to))
end

-- steps: { path, entry } changes a row's numbers, { path, entry, add = true } adds it at the end of its list, { path, remove = true } takes it out.
-- Returns what was written, for Spots.back; or nil and why not.
function Spots.save(map: any, steps: { any }, entry: { plugin: string, what: string }): (any, string?)
	local target = game:GetService("ReplicatedStorage").GameCore.Data.Mainland
	local text, after = game:GetService("ScriptEditorService"):GetEditorSource(target), copy(map)
	local new = text
	for _, step in steps do
		local list, key = inList(after, step.path)
		local listPath = { table.unpack(step.path, 1, #step.path - 1) }
		if step.add then
			new = Literal.add(new, HEAD, listPath, `\{ {written(step.entry[1], false)}, {written(step.entry[2], false)} \}`)
			table.insert(list, step.entry)
			continue
		end
		for n, value in list[key] do -- does the file still say what this panel shows?
			local path = table.clone(step.path)
			table.insert(path, n)
			local fine, said = pcall(Literal.find, new, HEAD, path)
			if type(value) == "number" and not (fine and tonumber(said) == value) then
				return nil, "Data/Mainland has been changed since this panel read it. Put it back, then try again."
			elseif not step.remove and step.entry[n] ~= value then
				new = Literal.put(new, HEAD, path, written(step.entry[n], step.path[1] ~= "bridges" and n >= #step.entry - 1 and #step.entry > 2))
			end
		end
		if step.remove then
			new = Literal.remove(new, HEAD, step.path)
			table.remove(list, key)
		else
			list[key] = step.entry
		end
	end
	if new == text then
		return nil, "It is still in the same place."
	end
	local old, put = piece(text, new)
	local fine, why = Source.replace(target, old, put, entry, function()
		return if same(Data("GameCore.Data.Mainland"), after) then nil else "The game's own copy of the data doesn't agree"
	end)
	return if fine then { target = target, old = old, new = put, map = map } else nil, why
end

function Spots.back(saved: any, entry: { plugin: string, what: string }): (boolean, string?)
	return Source.replace(saved.target, saved.new, saved.old, entry, function()
		return if same(Data("GameCore.Data.Mainland"), saved.map) then nil else "The game's own copy of the data doesn't agree"
	end)
end

return Spots
