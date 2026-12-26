--!native
--!optimize 2
-- Everything Map Doctor looks for. Checks.run(scope, spot, progress) reads the place and returns the findings; it changes nothing.
local MaterialService = game:GetService("MaterialService")
local Core = script.Parent.Core
local Data, Ground, Slots = require(Core.Data), require(Core.Ground), require(Core.Slots)
local Land = require(script.Parent.Land)
local terrain = workspace.Terrain
local Checks = {}

-- In the order they are listed. Each: what it is called, and what to do about it.
Checks.KINDS = {
	{ "lost", "Lost ground pictures", "Ground nothing in the game uses, so it shows as plain Roblox material." },
	{ "place", "Out of place ground", "Ground of one zone, far inside another." },
	{ "float", "Floating or buried", "A thing whose foot is over 1.5 studs above the ground, or 3 below it." },
	{ "spike", "Spikes and slivers", "Thin columns standing over 8 studs above everything round them." },
	{ "pit", "Pits", "Hollows you can't walk or jump out of, without water. An estimate." },
	{ "lean", "Leaning rock", "Large rock slopes that are neither cliff nor hill (35 to 65 degrees)." },
	{ "area", "Creature grounds", "Too steep, under water, or no way to walk there from a road." },
	{ "point", "Trees, bushes and posts", "Not on dry ground you can walk to." },
	{ "battle", "Battle spots", "Where the creatures line up: uneven, wet, or something is in the way." },
	{ "cave", "Caves", "A blocked way in, or a hole in the roof that shouldn't be there." },
	{ "helper", "Helpers", "A travel post you can see but not use, or the reverse." },
}

local EDGE = 250 -- studs that a zone's ground may wander over its border
local ROCK = { [3] = true, [8] = true, [13] = true, [21] = true, [29] = true, [34] = true, [57] = true, [58] = true, [61] = true, [62] = true }
local LOST, DAYLIGHT, PLACE, SPIKE, PIT, LEAN, LEAN_SOFT = 1, 2, 3, 4, 5, 6, 7
local LEAST = { [LOST] = 1, [DAYLIGHT] = 1, [PLACE] = 3, [SPIKE] = 1, [PIT] = 1, [LEAN] = 150, [LEAN_SOFT] = 600 } -- cells, 16 square studs each
local LEAN_FROM, LEAN_TO = math.tan(math.rad(35)) ^ 2, math.tan(math.rad(65)) ^ 2

-- What is wrong with each slot, if anything. missing: slots that are set, but whose picture has gone.
local function slotFaults(): ({ [number]: string }, { [number]: string })
	local lost, missing = {}, {}
	for slot = 2, 63 do
		local known, material, picture = Slots[slot], terrain:GetMaterialSlot(slot)
		if not material then
			lost[slot] = `slot {slot} isn't set to anything`
		elseif known.unused then
			lost[slot] = `slot {slot}, {string.lower(known.name)}, isn't used by any zone`
		elseif picture and picture ~= "" and not MaterialService:FindFirstChild(picture, true) then
			missing[slot] = picture
		end
	end
	return lost, missing
end

-- The squares of the zone map to read. scope: "view" (about 1,000 studs round the spot), "zone" (the spot's) or "map"
local function squares(map: any, scope: string, spot: Vector3): { { number } }
	local si, sk = (spot.X - map.X0) // map.CELL, (spot.Z - map.Z0) // map.CELL
	local wide, deep, list = #map.rows[1], #map.rows, {}
	local function zone(i, k)
		local row = map.rows[k + 1]
		return if row and i >= 0 and i < wide then string.byte(row, i + 1) - 48 else 0
	end
	local here = zone(si, sk)
	for k = 0, deep - 1 do
		for i = 0, wide - 1 do
			local take
			if scope == "view" then
				take = math.abs(i - si) <= 8 and math.abs(k - sk) <= 8
			elseif scope == "zone" then
				take = here > 0 and zone(i, k) == here
			else -- all land, the shore next to it, and the town
				take = math.abs(map.X0 + (i + 0.5) * map.CELL) < 400 and math.abs(map.Z0 + (k + 0.5) * map.CELL) < 400
				for a = i - 1, i + 1 do
					for b = k - 1, k + 1 do
						take = take or zone(a, b) > 0
					end
				end
			end
			if take then
				table.insert(list, { i, k })
			end
		end
	end
	return list
end

-- Everything standing on the land: a Model, or a part straight in a folder. Doesn't look inside models.
local function eachThing(root: Instance?, loose: boolean, visit: (Instance, boolean) -> ())
	for _, item in if root then root:GetChildren() else {} do
		if item:IsA("Model") then
			visit(item, true)
		elseif item:IsA("BasePart") then
			if loose or item:IsA("MeshPart") then
				visit(item, item:IsA("MeshPart"))
			end
		elseif item:IsA("Folder") then
			eachThing(item, loose, visit)
		end
	end
end

-- scope: "view", "zone" or "map"; spot: where you are looking. progress(words, done 0-1) is called often and may stop the check with an error.
function Checks.run(scope: string, spot: Vector3, progress: (string, number) -> ()): { any }
	local rested = os.clock()
	local function pause(words, done)
		if os.clock() - rested > 0.03 then
			progress(words, done)
			task.wait()
			rested = os.clock()
		end
	end
	local map, caves, scene, names = Data("GameCore.Data.Mainland"), Data("GameCore.Data.Caves"), Data("GameCore.Data.BattleScene"), {}
	for _, zone in Data("GameCore.Data.WildZones") do
		names[zone.id] = zone.name
	end
	local findings = {}
	local function report(kind: string, text: string, at: Vector3)
		table.insert(findings, { kind = kind, text = text, at = at, key = `{kind}:{math.round(at.X / 4)}:{math.round(at.Z / 4)}` })
	end
	local function placeName(x: number, z: number): string
		local id = map.zoneAt(x, z)
		return if id then names[id] or id elseif math.abs(x) < 400 and math.abs(z) < 400 then "the town" else "the sea"
	end

	local blocks = squares(map, scope, spot)
	if #blocks == 0 then
		error("You aren't looking at any zone. Move the camera over one, or choose The whole map.", 0)
	end
	local lost, missing = slotFaults()
	local land = Land.read(map, blocks, lost, function(n, of)
		pause("Reading the land", n / of * 0.6)
	end)
	local wide, slots, flags, heights = land.wide, land.slots, land.flags, land.heights

	-- Walking: bridges first, then everywhere you can get to from the posts, the signs and the town
	for _, b in map.bridges do
		land:deck({ b[1], b[3], b[2] }, { b[4], b[6], b[5] }, 6)
	end
	local c = map.causeway
	land:deck({ c[1], math.max(c[3], 7), c[2] }, { c[4], math.max(c[6], 7), c[5] }, 7)
	local seeds = {}
	local function seed(x, z)
		local i = land:cell(x, z)
		if i then
			table.insert(seeds, i)
		end
	end
	seed(0, 30)
	for _, p in map.posts do
		seed(p[1], p[2])
	end
	for _, s in map.signs do
		seed(s[2], s[3])
	end
	land:walk(seeds, scope ~= "map", function(done, of)
		pause("Working out where you can walk", 0.6 + done / of * 0.15)
	end)
	for _, cave in caves.list do -- the holes that should be there
		for _, hole in { { cave.x, cave.z, 95 }, { cave.sky[1], cave.sky[2], 40 } } do
			land:around(hole[1], hole[2], hole[3], function(i)
				land:set(i, Land.HOLE)
			end)
		end
	end

	-- The ground itself, one cell at a time
	local allowed, bit = {}, {} -- which zones lie within EDGE of each square
	for n, id in map.ids do
		bit[id] = 2 ^ n
	end
	local belongs, shown = {}, {}
	for slot, s in Slots do
		local bits = 0
		for _, id in s.zones or {} do
			bits += bit[id]
		end
		belongs[slot] = if s.built or s.unused or s.cave then 0 else bits
	end
	local ring = math.ceil(EDGE / map.CELL)
	local function zonesNear(x: number, z: number): number
		local i, k = (x - map.X0) // map.CELL, (z - map.Z0) // map.CELL
		local key = k * 4096 + i
		if not allowed[key] then
			local bits = 0
			for a = i - ring, i + ring do
				for b = k - ring, k + ring do
					local row = map.rows[b + 1]
					local digit = if row and a >= 0 and a < #row then string.byte(row, a + 1) - 48 else 0
					if digit > 0 then
						bits = bit32.bor(bits, 2 ^ digit)
					end
				end
			end
			allowed[key] = bits
		end
		return allowed[key]
	end
	local function tall(i: number): number
		return buffer.readi16(heights, i * 2)
	end
	local THIN = 8 * 8 -- 8 studs, in the grid's eighths
	local function isSpike(i: number, h: number): boolean -- one or two cells wide each way
		local under = h - THIN
		if not ((tall(i - 1) < under or tall(i + 1) < under) and (tall(i - wide) < under or tall(i + wide) < under)) then
			return false
		end
		for corner = 0, 3 do
			local from, clear = i - corner % 2 - corner // 2 * wide, true -- the 2 by 2 square's first cell
			for a = -1, 2 do
				for b = -1, 2 do
					if a == -1 or a == 2 or b == -1 or b == 2 then
						local n = from + b * wide + a
						clear = clear and buffer.readu8(slots, n) > 0 and tall(n) < under
					end
				end
			end
			if clear then
				return true
			end
		end
		return false
	end
	local marks = buffer.create(land.size)
	for i = 0, land.size - 1 do
		local slot = buffer.readu8(slots, i)
		if slot > 0 then
			local flag, code, a, row = buffer.readu8(flags, i), 0, i % wide, i // wide
			local wet, hole = bit32.btest(flag, Land.WET), bit32.btest(flag, Land.HOLE)
			local known = Slots[slot]
			if missing[slot] and not shown[slot] then
				shown[slot] = true
				report("lost", `{known.name} (slot {slot}): its picture, {missing[slot]}, isn't in this place`, land:at(i))
			end
			if buffer.readu8(land.bad, i) > 0 then
				code = LOST
			elseif known and known.cave then
				code = if hole then 0 else DAYLIGHT
			elseif known and belongs[slot] > 0 then
				local x, z = land.x0 + a * 4 + 2, land.z0 + row * 4 + 2
				if bit32.band(zonesNear(x, z), belongs[slot]) == 0 and map.zoneAt(x, z) then -- (the sea bed and the town belong to no zone)
					code = PLACE
				end
			end
			if code == 0 and not wet and not hole and a > 2 and a < wide - 3 and row > 2 and row < land.deep - 3 and not bit32.btest(flag, Land.DECK) then
				if isSpike(i, tall(i)) then
					code = SPIKE
				elseif bit32.btest(flag, Land.REACHED) and not bit32.btest(flag, Land.RETURNS) then
					code = PIT
				elseif ROCK[slot] and buffer.readu8(slots, i - 1) > 0 and buffer.readu8(slots, i + 1) > 0 and buffer.readu8(slots, i - wide) > 0 and buffer.readu8(slots, i + wide) > 0 then
					local slope = ((tall(i + 1) - tall(i - 1)) / 64) ^ 2 + ((tall(i + wide) - tall(i - wide)) / 64) ^ 2
					if slope > LEAN_FROM and slope < LEAN_TO then
						code = if map.zoneAt(land.x0 + a * 4 + 2, land.z0 + row * 4 + 2) == "volcano" then LEAN_SOFT else LEAN
					end
				end
			end
			buffer.writeu8(marks, i, code)
		end
		if i % 5000 == 0 then
			pause("Looking at the ground", 0.75 + i / land.size * 0.12)
		end
	end
	land:groups(marks, function(code, cells, i)
		if cells < LEAST[code] then
			return
		end
		local at, slot = land:at(i), buffer.readu8(slots, i)
		local where, name = placeName(at.X, at.Z), if Slots[slot] then `{Slots[slot].name} (slot {slot})` else "Ground"
		local across = math.round(math.sqrt(cells)) * 4
		if code == LOST then
			report("lost", `{where}: {lost[buffer.readu8(land.bad, i)]}, about {across} studs across`, at)
		elseif code == DAYLIGHT then
			report("cave", `{where}: you can see into a cave from above, where there's no skylight`, at)
		elseif code == PLACE then
			report("place", `{name} in {where}, about {across} studs across`, at)
		elseif code == SPIKE then
			report("spike", `{where}: a thin column at height {math.round(at.Y)}`, at)
		elseif code == PIT then
			report("pit", `{where}: a hollow about {across} studs across`, at)
		else
			report("lean", `{where}: {name}, about {across} studs across`, at)
		end
	end, function(done, of)
		pause("Looking at the ground", 0.87 + done / of * 0.03)
	end)

	-- Creature grounds, trees, bushes, posts and signs
	local function reachable(x: number, z: number, radius: number): boolean
		local yes = false
		land:around(x, z, radius, function(i)
			yes = yes or land:is(i, Land.REACHED)
		end)
		return yes
	end
	for _, id in map.ids do
		local limit = math.tan(math.rad(if id == "volcano" then 50 else 40)) ^ 2
		for _, p in map.areas[id] or {} do
			if land:cell(p[1], p[2]) then
				local cells, steep, wet = 0, 0, 0
				land:around(p[1], p[2], map.AREA, function(i)
					local a, row = i % wide, i // wide
					cells += 1
					if land:is(i, Land.WET) then
						wet += 1
					elseif a > 0 and a < wide - 1 and row > 0 and row < land.deep - 1
						and buffer.readu8(slots, i - 1) > 0 and buffer.readu8(slots, i + 1) > 0 and buffer.readu8(slots, i - wide) > 0 and buffer.readu8(slots, i + wide) > 0
						and ((tall(i + 1) - tall(i - 1)) / 64) ^ 2 + ((tall(i + wide) - tall(i - wide)) / 64) ^ 2 > limit then
						steep += 1
					end
				end)
				local at = land:at(land:cell(p[1], p[2]))
				if steep / cells > 0.25 then
					report("area", `{names[id]}: {math.round(steep / cells * 100)}% of a creature ground is too steep`, at)
				end
				if wet / cells > 0.3 then
					report("area", `{names[id]}: {math.round(wet / cells * 100)}% of a creature ground is under water`, at)
				end
				if not reachable(p[1], p[2], 24) then
					report("area", `{names[id]}: no way found to walk to a creature ground`, at)
				end
			end
		end
		for _, kind in { { map.trees[id], "a choppable tree" }, { map.forage[id], "a berry bush" }, { { map.posts[id] }, "the travel post" } } do
			for _, p in kind[1] or {} do
				local i = land:cell(p[1], p[2])
				if i and land:is(i, Land.WET) then
					report("point", `{names[id]}: {kind[2]} is in the water`, land:at(i))
				elseif i and not reachable(p[1], p[2], 9) then
					report("point", `{names[id]}: no way found to walk to {kind[2]}`, land:at(i))
				elseif not i and scope == "map" then
					report("point", `{names[id]}: {kind[2]} has no land under it`, Vector3.new(p[1], 0, p[2]))
				end
			end
		end
	end

	-- Things standing in the world
	local touching = OverlapParams.new()
	touching.FilterType = Enum.RaycastFilterType.Exclude
	local function isHeld(item: Instance, frame: CFrame, size: Vector3): boolean -- does its lower end touch anything else?
		touching.FilterDescendantsInstances = { item, terrain }
		local low = math.min(size.Y, 3)
		return #workspace:GetPartBoundsInBox(frame * CFrame.new(0, (low - size.Y) / 2 - 1, 0), Vector3.new(size.X + 1, low + 2, size.Z + 1), touching) > 0
	end
	local function nearBridge(p: Vector3): boolean
		local i = land:cell(p.X, p.Z)
		local yes = false
		if i then
			land:around(p.X, p.Z, 12, function(n)
				yes = yes or land:is(n, Land.DECK)
			end)
		end
		return yes
	end
	local seen = 0
	local function look(item: any, hasFoot: boolean)
		seen += 1
		if seen % 50 == 0 then
			pause(`Looking at things: {seen}`, 0.9 + math.min(seen / 40000, 1) * 0.09)
		end
		local foot = item:GetPivot().Position
		local i = land:cell(foot.X, foot.Z)
		if not i or (item:IsA("BasePart") and item.Transparency >= 1) then
			return
		end
		local frame, size
		if item:IsA("Model") then
			frame, size = item:GetBoundingBox()
		else
			frame, size = item.CFrame, item.Size
		end
		if size.X > 200 or size.Z > 200 then
			return -- a whole place, not a thing
		end
		local ground = Ground(foot.X, foot.Z)
		if not ground then
			return
		end
		local up, right, front = frame.UpVector, frame.RightVector, frame.LookVector
		local half = (math.abs(up.Y) * size.Y + math.abs(right.Y) * size.X + math.abs(front.Y) * size.Z) / 2
		local low, high = frame.Position.Y - half, frame.Position.Y + half
		local over = (if hasFoot then math.min(foot.Y, low) else low) - ground
		if over > 1.5 then
			if not land:is(i, Land.WET) and not nearBridge(foot) and not isHeld(item, frame, size) then
				report("float", `{item.Name} in {placeName(foot.X, foot.Z)} floats {string.format("%.1f", over)} studs up`, foot)
			end
		elseif (if hasFoot then foot.Y < ground - 3 else high < ground) then
			local params = RaycastParams.new() -- under an arch or an overhang there is a second floor below the land's top
			params.FilterType, params.IgnoreWater = Enum.RaycastFilterType.Include, true
			params.FilterDescendantsInstances = { terrain }
			if not workspace:Raycast(Vector3.new(foot.X, foot.Y + 5, foot.Z), Vector3.new(0, -8, 0), params) then
				report("float", `{item.Name} in {placeName(foot.X, foot.Z)} is {string.format("%.1f", ground - foot.Y)} studs deep in the ground`, foot)
			end
		end
	end
	local wilds = workspace:FindFirstChild("Wilds")
	eachThing(wilds, true, look)
	eachThing(workspace:FindFirstChild("Town"), false, look)
	eachThing(workspace:FindFirstChild("Outposts"), false, look)

	-- Battle spots: where five creatures a side and four players stand
	local arenas = workspace:FindFirstChild("BattleArenas")
	for _, mark in if arenas then arenas:GetChildren() else {} do
		if mark:IsA("BasePart") and land:cell(mark.Position.X, mark.Position.Z) then
			local name, low, high, wet = names[mark.Name] or mark.Name, math.huge, -math.huge, false
			local function stand(x, z)
				local p = mark.CFrame * Vector3.new(x, 0, z)
				local y, water = Ground(p.X, p.Z), Land.toWater(p.X, p.Z)
				if y then
					low, high = math.min(low, y), math.max(high, y)
				end
				wet = wet or water ~= nil and water.Material == Enum.Material.Water
			end
			for i = 1, 5 do
				stand(scene.slot("hero", i, 5))
				stand(scene.slot("enemy", i, 5))
			end
			for i = 1, 4 do
				stand(scene.trainer(i))
			end
			if high - low > 3 then
				report("battle", `{name}: uneven by {string.format("%.1f", high - low)} studs`, mark.Position)
			end
			if wet then
				report("battle", `{name}: some of them stand in water`, mark.Position)
			end
			if high >= low then
				touching.FilterDescendantsInstances = { arenas, terrain }
				local floor = CFrame.new(0, low - mark.Position.Y, 0) * mark.CFrame
				local inWay = {}
				for _, part in workspace:GetPartBoundsInBox(floor * CFrame.new(0, 6.5, -3), Vector3.new(34, 9, 26), touching) do
					if part.Transparency < 1 then
						table.insert(inWay, if part.Parent and part.Parent:IsA("Model") then part.Parent.Name else part.Name)
					end
				end
				if #inWay > 0 then
					table.sort(inWay)
					report("battle", `{name}: {inWay[1]} is in the way{if #inWay > 1 then `, and {#inWay - 1} more` else ""}`, mark.Position)
				end
			end
		end
	end

	-- The ways into the caves: something you can walk through, 10 studs wide
	local through = RaycastParams.new()
	through.FilterType, through.IgnoreWater, through.RespectCanCollide = Enum.RaycastFilterType.Exclude, true, true
	through.FilterDescendantsInstances = { arenas }
	for _, cave in caves.list do
		if land:cell(cave.x, cave.z) then
			local dx, dz, open = math.cos(math.rad(cave.angle)), math.sin(math.rad(cave.angle)), false
			for _, side in { 0, -4, 4 } do
				for _, up in { 4, 7 } do
					local from = Vector3.new(cave.x - dx * 12 - dz * side, cave.y + up, cave.z - dz * 12 + dx * side)
					open = open or not workspace:Raycast(from, Vector3.new(dx * 26, 0, dz * 26), through)
				end
			end
			if not open then
				report("cave", `{cave.names[1]}: the way in looks blocked`, Vector3.new(cave.x, cave.y, cave.z))
			end
		end
	end

	-- Travel posts: HubServer puts the menu on parts called TravelPost straight in Wilds
	local helpers = {}
	for _, item in if wilds then wilds:GetChildren() else {} do
		if item.Name == "TravelPost" and item:IsA("BasePart") then
			table.insert(helpers, item)
			if land:cell(item.Position.X, item.Position.Z) and item.Transparency >= 1 then
				local shown = false
				touching.FilterDescendantsInstances = { item, terrain }
				for _, part in workspace:GetPartBoundsInRadius(item.Position, 6, touching) do
					shown = shown or part.Transparency < 1
				end
				if not shown then
					report("helper", `{placeName(item.Position.X, item.Position.Z)}: a TravelPost with nothing to see beside it`, item.Position)
				end
			end
		end
	end
	local function helped(p: Vector3): boolean
		for _, item in helpers do
			if (item.Position.X - p.X) ^ 2 + (item.Position.Z - p.Z) ^ 2 < 25 ^ 2 then
				return true
			end
		end
		return false
	end
	local reported = {}
	for id, p in map.posts do
		local i = land:cell(p[1], p[2])
		if i and not helped(land:at(i)) then
			reported[id] = land:at(i)
			report("helper", `{names[id]}: the travel post has no TravelPost part, so it can't be used`, land:at(i))
		end
	end
	eachThing(wilds, true, function(item: any)
		if item.Name == "travel_post" then
			local at = item:GetPivot().Position
			local zone = reported[map.zoneAt(at.X, at.Z)]
			if land:cell(at.X, at.Z) and not helped(at) and not (zone and (zone.X - at.X) ^ 2 + (zone.Z - at.Z) ^ 2 < 25 ^ 2) then
				report("helper", `{placeName(at.X, at.Z)}: a travel post model with no TravelPost part, so it can't be used`, at)
			end
		end
	end)

	local order = {}
	for n, kind in Checks.KINDS do
		order[kind[1]] = n
	end
	table.sort(findings, function(a, b) -- the same list every time
		if a.kind ~= b.kind then
			return order[a.kind] < order[b.kind]
		elseif a.at.Z ~= b.at.Z then
			return a.at.Z < b.at.Z
		elseif a.at.X ~= b.at.X then
			return a.at.X < b.at.X
		end
		return a.text < b.text
	end)
	progress("Done", 1)
	return findings
end

return Checks
