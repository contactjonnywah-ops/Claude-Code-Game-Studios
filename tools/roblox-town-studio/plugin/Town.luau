-- The town you are working on, as data: its choices, what you changed on single buildings, and what is drawn for each of them. Same rules as ../index.html.
local L = require(script.Parent.Lists)
local S = L.town
for _, name in { "lib", "plan", "kit", "charm", "rooms", "build", "districts", "walk" } do
	require(script.Parent[name])
end
local Shape = require(script.Parent.Shape)
local Solid = require(script.Parent.Solid)
local Town = {}
Town.S, Town.L = S, L
Town.THEMES = { { "hill", "Hillside village" }, { "cliff", "Cliffside town" }, { "tree", "Treetop village" } }
Town.SURFACES = { { "wood", "Wood" }, { "block", "Stone blocks" }, { "stone", "Smooth stone" }, { "plaster", "Plaster" }, { "tile", "Roof tiles" }, { "thatch", "Thatch" }, { "cobble", "Cobbles" }, { "dirt", "Dirt paths" } }

function Town.new(): any
	return { q = { theme = "hill", seed = 1, land = 1, size = 46, whimsy = 0.6, steep = 0.8, districts = true, kept = {} }, changes = {}, held = false, textures = {}, own = false }
end

local function number(v: any, low: number, high: number, other: number): number
	return if type(v) == "number" and v == v then math.clamp(v, low, high) else other
end
local function list(v: any): { any }
	return if type(v) == "table" then v else {}
end
local function spot(p: any): any
	return if type(p) == "table" and #p == 2 and type(p[1]) == "number" and type(p[2]) == "number" then { math.clamp(p[1], -206, 206), math.clamp(p[2], -206, 206) } else nil
end
local NEED = { "x", "z", "w", "d", "dx", "dz", "y", "street", "set", "up", "low", "floors", "seed", "door", "doorX", "cols", "far" }
local function fits(b: any): boolean
	if type(b) ~= "table" or not S.KINDS[b.kind] then
		return false
	end
	for _, k in NEED do
		if type(b[k]) ~= "number" or b[k] ~= b[k] then
			return false
		end
	end
	if b.kind == "hut" then
		for _, k in { "x", "z", "r", "k", "R", "y" } do
			if type(b.tree) ~= "table" or type(b.tree[k]) ~= "number" then
				return false
			end
		end
		if type(b.angle) ~= "number" then
			return false
		end
	end
	return math.abs(b.x) < S.AREA and math.abs(b.z) < S.AREA and b.w > 4 and b.w < 110 and b.d > 4 and b.d < 110 and (b.kind ~= "arena" or b.w > 100) and b.floors < 8 and b.cols < 12
end

-- A file may hold anything: only what fits is taken. Returns the town, or nil when this is not one. Works for the browser's files and the plugin's own.
function Town.read(o: any): any
	local s = if type(o) == "table" then o.q else nil
	if type(s) ~= "table" or not S.THEMES[s.theme] then
		return nil
	end
	local town, old = Town.new(), o.v ~= 4 -- older files numbered their buildings another way
	local q = {
		theme = s.theme, seed = math.round(number(s.seed, 0, 1e6, 1)), land = math.round(number(s.land, 0, 1e6, 1)), size = number(s.size, 10, 60, 30), whimsy = number(s.whimsy, 0, 1, 0.6),
		steep = number(s.steep, 0.3, 1.2, 0.8), districts = s.districts == true or nil, centre = spot(s.centre), kept = {},
	} :: any
	for _, b in list(s.kept) do
		if fits(b) and #q.kept < 80 then
			b.blind = {}
			b.district = if type(b.district) == "string" and S.DISTRICTS[b.district] then b.district else nil
			b.trade = if type(b.trade) == "string" then string.sub(b.trade, 1, 40) else nil
			table.insert(q.kept, b)
		end
	end
	local gates = {}
	for _, g in list(s.gates) do
		local p = spot(g)
		if p and #gates < 6 then
			table.insert(gates, p)
		end
	end
	q.gates = if #gates > 0 then gates else nil
	for id in S.DISTRICTS do
		local p = spot(list(s.spots)[id])
		if p then
			q.spots = q.spots or {}
			q.spots[id] = p
		end
	end
	if not old then
		for _, m in list(s.moves) do
			if type(m) == "table" and type(m.id) == "number" and spot({ m.x, m.z }) and #list(q.moves) < 200 then
				q.moves = q.moves or {}
				table.insert(q.moves, { id = m.id, x = m.x, z = m.z })
			end
		end
		if q.moves then
			q.gone = {}
			for _, id in list(s.gone) do
				if type(id) == "number" then
					table.insert(q.gone, id)
				end
			end
		end
		for id, c in list(o.changes) do
			if tonumber(id) and type(c) == "table" then
				local function yes(v)
					return if type(v) == "boolean" then v else nil
				end
				town.changes[tostring(id)] = { seed = if type(c.seed) == "number" then c.seed else nil, lock = yes(c.lock), open = yes(c.open), gone = c.gone == true or nil }
			end
		end
	end
	town.q, town.held = q, o.held == true
	for name, id in list(o.ids) do -- only the plugin's own towns have these
		if type(name) == "string" and type(id) == "string" and string.match(id, "^%d+$") then
			town.textures[name] = id
		end
	end
	return town
end

function Town.write(town: any): any
	local q = table.clone(town.q)
	q.wild = nil -- the land is saved apart
	return { v = 4, q = q, changes = town.changes, held = town.held, ids = town.textures }
end

local function changeOf(town: any, b: any): any
	return town.changes[tostring(b.id)] or {}
end
function Town.locked(town: any, b: any): boolean
	local c = changeOf(town, b)
	return if c.lock ~= nil then c.lock else L.yes(b.kept)
end
function Town.change(town: any, id: number, key: string, value: any)
	local c = town.changes[tostring(id)] or {}
	c[key] = value
	town.changes[tostring(id)] = c
end

-- wild: the land that is there, or nil for Town Studio's own
function Town.plan(town: any, wild: any): any
	local q = table.clone(town.q)
	q.wild = wild
	local plan = S.makePlan(q)
	for _, b in plan.plots do
		local c = changeOf(town, b)
		b.seed = c.seed or b.seed
		b.gone = c.gone or nil
		if c.open ~= nil then
			b.open = c.open
		end
	end
	return plan
end

-- What a building needs to be kept in the next plan
local function record(plan: any, b: any): any
	local o = table.clone(b)
	o.tree, o.rooms, o.rel = nil, nil, b.y - plan.wild(b.x, b.z)
	if b.tree then
		o.tree = { x = b.tree.x, z = b.tree.z, r = b.tree.r, k = b.tree.k, R = b.tree.R, y = b.tree.y }
	end
	for k, v in o do
		if type(v) == "table" and k ~= "tree" then
			o[k] = nil -- neighbours and the like: worked out again
		end
	end
	o.blind = {}
	return o
end
function Town.kept(town: any, plan: any, but: any): { any }
	local out = {}
	for _, b in if plan then plan.plots else {} do
		if b ~= but and Town.locked(town, b) and not b.gone then
			table.insert(out, record(plan, b))
		end
	end
	return out
end

-- Other choices make another plan; what you kept goes into it
function Town.choose(town: any, plan: any, key: string, value: any)
	town.q.kept = if key == "theme" or key == "land" then {} elseif plan then Town.kept(town, plan) else town.q.kept
	town.q[key], town.q.moves, town.q.gone = value, nil, nil
	if key == "theme" or key == "land" or key == "seed" or key == "districts" then
		town.q.centre, town.q.gates, town.q.spots = nil, nil, nil
	end
	town.changes = {}
end

-- Where b would stand near x, z: a copy of it, with `bad` saying why it can't
function Town.pose(town: any, plan: any, b: any, x: number, z: number, near: boolean): any
	x, z = math.clamp(x, -206, 206), math.clamp(z, -206, 206)
	local how = if town.held then {} else { loose = true, stays = function(o)
		return Town.locked(town, o)
	end }
	local pose = plan.stand(b, x, z, how)
	if near and L.yes(pose.bad) then
		for _, d in { 5, 10, 15 } do
			for k = 0, 7 do
				local p = plan.stand(b, x + math.cos(k * math.pi / 4) * d, z + math.sin(k * math.pi / 4) * d, how)
				if not L.yes(p.bad) then
					return p
				end
			end
		end
	end
	return pose
end

-- The town with b in its new place. settle(plan) finds b again there, or says why it can't stand there.
function Town.moved(town: any, plan: any, b: any, pose: any): (any, (any) -> (any, string?))
	local to = table.clone(town)
	to.q = table.clone(town.q)
	if town.held then
		local moves, gone = {}, {}
		for _, m in town.q.moves or {} do
			if m.id ~= b.id then
				table.insert(moves, m)
			end
		end
		table.insert(moves, { id = b.id, x = pose.x, z = pose.z })
		for _, p in plan.plots do
			if p.gone then
				table.insert(gone, p.id)
			end
		end
		to.q.moves, to.q.gone, to.changes = moves, gone, table.clone(town.changes)
		local c = table.clone(changeOf(town, b))
		c.lock = true
		to.changes[tostring(b.id)] = c
	else
		local kept, mine = Town.kept(town, plan, b), record(plan, pose)
		mine.bad, mine.lane, mine.lifted, mine.rel = nil, nil, nil, pose.y - plan.wild(pose.x, pose.z)
		table.insert(kept, mine)
		to.q.kept, to.q.moves, to.q.gone, to.changes = kept, nil, nil, {}
		to.q.centre, to.q.gates = town.q.centre or { plan.square.x, plan.square.z }, town.q.gates or plan.gates
		if #plan.courts > 0 then
			to.q.spots = {}
			for _, c in plan.courts do
				to.q.spots[c.id] = { c.x, c.z }
			end
		end
	end
	return to, function(new)
		local found = nil
		if town.held then
			found = if L.yes(new.stuck) then nil else new.plots[b.id + 1]
		else
			for _, o in new.plots do
				if L.yes(o.kept) and o.seed == b.seed and S.hypot(o.x - pose.x, o.z - pose.z) < 1 then
					found = o
				end
			end
		end
		return found, if found then nil else if L.yes(new.stuck) then new.stuck else "The town cannot be planned round that place."
	end
end

-- Which buildings a move takes away and brings
function Town.compare(plan: any, b: any, new: any, mine: any): ({ any }, { any })
	local function others(a, not1, c, not2)
		local out = {}
		for _, o in a.plots do
			local same = L.yes(o.gone) or o == not1
			for _, n in if same then {} else c.plots do
				same = same or n ~= not2 and not L.yes(n.gone) and n.kind == o.kind and S.hypot(o.x - n.x, o.z - n.z) < 0.6
			end
			if not same then
				table.insert(out, o)
			end
		end
		return out
	end
	return others(plan, b, new, mine), others(new, mine, plan, b)
end

function Town.nameOf(b: any): string
	return b.trade or S.KINDS[b.kind]
end

local function spotsOf(plan: any, b: any): { any }
	local out = {}
	if b then
		if b.rooms and b.rooms.keeper and (b.open or b.kind == "master") then
			local k, s = b.rooms.keeper, b.rooms.s
			local at = S.world2(b, k[1] * s, k[2] * s)
			table.insert(out, { name = "KeeperSpot", x = at[1], y = b.y + b.rooms.y * s, z = at[2], turn = math.atan2(-b.dz, b.dx) }) -- looks out of the door
		end
	else
		for i, s in plan.pitches or {} do
			table.insert(out, { name = "PlayerStall" .. i, x = s.x, y = plan.square.y + 0.2, z = s.z, turn = -s.a + math.pi / 2 }) -- looks at the middle of the market
		end
	end
	return out
end

local function piece(town: any, plan: any, id: number, kit: any): any
	local b = if id >= 0 then plan.plots[id + 1] else nil
	local chunks = Shape.meshes(kit, town.textures)
	local boxes, spots, keys = Solid.boxes(plan, b, kit), spotsOf(plan, b), {}
	for _, c in chunks do
		table.insert(keys, c.key)
	end
	table.insert(keys, `{#boxes} {if b and b.open then "open" else "shut"} {#spots}`)
	return { id = id, name = if b then `{id} {Town.nameOf(b)}` else "Streets", key = table.concat(keys, " "), chunks = chunks, boxes = boxes, lamps = kit.lamps, smoke = kit.smoke, spots = spots }
end

-- Draws the whole town, or only building `one`
function Town.draw(town: any, plan: any, one: number?): { any }
	local out = {}
	if one then
		return { piece(town, plan, one, S.drawBuilding(S.Kit.new(), plan.plots[one + 1], plan.q)) }
	end
	for _, e in S.drawTown(plan) do
		table.insert(out, piece(town, plan, e[1], e[2]))
		e[2].mats = {} -- its memory is not needed again
	end
	return out
end

return Town
