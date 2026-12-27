--[[
	The rules for building at home, the same on the server and on a player's device: what fits where, and what it costs.
	A saved piece is { kind, style, y, v, turn, paint, lining, open, b } in the island's own studs. b: who built it, if not the owner.
	Nothing here changes a save.
]]
local GameCore = game:GetService("ReplicatedStorage"):WaitForChild("GameCore")
local Config = require(GameCore.Config)
local Base = require(GameCore.Engine.Base)
local Construct = require(GameCore.Engine.Construct)
local Land = require(GameCore.Engine.Land)
local BuildPieces = require(GameCore.Data.BuildPieces)
local BuildStyles = require(GameCore.Data.BuildStyles)
local Buildings = require(GameCore.Data.Buildings)
local Pieces, Site = require(script.Parent.Pieces), require(script.Parent.Site)
local L, S = Site.L, Site.S
local GRID = Config.GRID
local Rules = { S = S, L = L, Site = Site, pieces = {}, byId = {} } -- pieces: what stands on this island, by id

S.LEGS, S.DIG = Config.MAX_LEGS, Config.MAX_LEGS
for i, def in Pieces.list do
	def.order = i
	Rules.byId[def.id] = def
	BuildPieces.byId["home_" .. def.id] = { id = "home_" .. def.id, name = def.name, units = def.units } -- so that Construct.cost and its skills count for them too
end
for from, to in Pieces.same do
	Rules.byId[from] = Rules.byId[to]
end
for _, e in Pieces.extra do
	for at, colour in e.choices do
		S.PAINT[e.look][e.part][2][at] = colour
	end
end
for _, s in BuildStyles.list do
	assert(Pieces.styles[s.id], `The building style {s.id} has no look in HomeKit.Pieces`)
end

---------------------------------------------------------------- What is there

-- A saved piece as the building code wants it: the look of its style, in the style's colours unless the player chose others
function Rules.look(p: any, id: any): any
	local style = Pieces.styles[p.style]
	local paint = {}
	for i = 1, #style.paint do
		local own = if p.paint then string.sub(p.paint, i, i) else "0"
		paint[i] = if own == "0" or own == "" then string.sub(style.paint, i, i) else own
	end
	local text = table.concat(paint)
	return { id = id, kind = p.kind, style = style.look, y = p.y, v = p.v, turn = p.turn or 0, lining = p.lining, open = p.open, paint = if tonumber(text) ~= 0 then text else nil }
end

local list, plain
-- Call this after every change to Rules.pieces
function Rules.changed()
	list, plain = nil, nil
end
function Rules.list(): { any }
	if not list then
		list = {}
		local ids = {}
		for id in Rules.pieces do
			table.insert(ids, id)
		end
		table.sort(ids, function(a, b)
			return tonumber(a) < tonumber(b)
		end)
		for i, id in ids do
			list[i] = Rules.look(Rules.pieces[id], id)
		end
	end
	return list
end
function Rules.index(): any
	plain = plain or S.indexed(Rules.list())
	return plain
end

-- An object of the game as a piece of furniture, w by d studs, so that the building code keeps walls and stairs clear of it
local function thing(w, d, x, y, z, id)
	local kind = `thing{w}x{d}`
	if not S.DECOR[kind] then
		local def = { label = "Object", on = "floor", w = w, d = d, h = 6 }
		S.DECOR[kind], S.KINDS[kind] = def, def
	end
	local cell = L.find(Rules.list(), function(p)
		return S.isFloor(p) and p.y == y and S.within({ x, z }, p.v)
	end)
	return { id = id, kind = kind, style = "wood", y = y, v = if cell then cell.v else S.square(x, z), turn = 0, spot = { x, z, 0 } }
end
local function things(base)
	local out = {}
	for uid, b in base.buildings do
		if b.l then
			local x0, z0, x1, z1 = Base.rect(b)
			table.insert(out, thing((x1 - x0) * GRID, (z1 - z0) * GRID, (x0 + x1) / 2 * GRID, b.l, (z0 + z1) / 2 * GRID, uid))
		end
	end
	return out
end
-- Everything, with the objects that stand on floors
function Rules.furnished(base: any): any
	local more = things(base)
	return if #more > 0 then S.indexed(L.cat(Rules.list(), more)) else Rules.index()
end

local function box(v)
	local x0, z0, x1, z1 = math.huge, math.huge, -math.huge, -math.huge
	for _, c in v do
		x0, z0, x1, z1 = math.min(x0, c[1]), math.min(z0, c[2]), math.max(x1, c[1]), math.max(z1, c[2])
	end
	return x0, z0, x1, z1
end
Rules.box = box
function Rules.highest(v: any, ground: (number, number) -> number): number
	return L.max(S.under(v, ground))
end
local function rectangle(x0, z0, x1, z1) -- its corners, the way round that cells go
	local a, b = { x0, z0 }, { x1, z0 }
	local n = S.left(a, b)
	return if n[2] > 0 then { a, b, { x1, z1 }, { x0, z1 } } else { b, a, { x0, z1 }, { x1, z1 } }
end

-- For GameCore's Base: why an object can't stand on this rectangle, in cells. l: nil on the ground, or the height of the floor it stands on.
function Rules.clash(x0: number, z0: number, x1: number, z1: number, l: number?): string?
	local a, b, c, d = x0 * GRID, z0 * GRID, x1 * GRID, z1 * GRID
	if l == nil then
		local rect = rectangle(a + 0.05, b + 0.05, c - 0.05, d - 0.05)
		for _, p in Rules.list() do
			if S.isBase(p) and S.overlap(p.v, rect) then
				return "A foundation is in the way"
			end
		end
		return nil
	end
	local why = S.decorWhy(thing(c - a, d - b, (a + c) / 2, l, (b + d) / 2, "new"), Rules.index())
	return if L.yes(why) then why else nil
end

---------------------------------------------------------------- What fits

local function same(v, w)
	if #v ~= #w then
		return false
	end
	for _, a in v do
		local found = false
		for _, b in w do
			found = found or a[1] == b[1] and a[2] == b[2]
		end
		if not found then
			return false
		end
	end
	return true
end

-- Is the place one that the building code offers? A player's device is not to be trusted with that.
local function snaps(p, ix, ground)
	for _, q in S.sockets(p.kind, ix) do
		if q.kind == p.kind and q.y == p.y and same(q.v, p.v) then
			if S.isStairs(p) then
				return L.some(if p.kind == "tower" then S.towerFaces(p, ix) else S.stairFaces(p, ix), function(f)
					return f.turn == p.turn and S.vk(f.v[1]) == S.vk(p.v[1])
				end)
			end
			return true
		end
	end
	if not S.isBase(p) or p.y ~= math.floor(p.y) then
		return false
	end
	local cell = S.cellOn(p.v[1], p.v[2], #p.v)
	if not same(cell, p.v) or math.abs(S.hypot(p.v[1][1] - p.v[2][1], p.v[1][2] - p.v[2][2]) - S.S) > 0.05 then
		return false
	end
	local range, rest = S.liftOf(p.v, ground), math.ceil(L.max(S.under(p.v, ground)) + 0.2)
	return p.y - rest >= range[1] and p.y - rest <= range[2]
end

-- The saved roofs that touch this one, by id. A joined roof has one style and one set of colours.
local function beside(v, y)
	local out = {}
	for _, e in S.sides(v) do
		for _, o in Rules.index().on("r", e[1], e[2], y) do
			out[o.id] = Rules.pieces[o.id]
		end
	end
	return out
end
-- What changes together with a piece: a joined roof, or only itself. { [id] = piece }
function Rules.together(id: any): any
	local p = Rules.pieces[id]
	local set, queue = { [id] = p }, if S.isRoof(p) then { p } else {}
	while #queue > 0 do
		local r = table.remove(queue) :: any
		for k, o in beside(r.v, r.y) do
			if not set[k] and Pieces.styles[o.style].look == Pieces.styles[p.style].look then
				set[k] = o
				table.insert(queue, o)
			end
		end
	end
	return set
end
-- Why a roof can't have this style here, or nil; and a roof it joins on to. but: the pieces that change with it.
function Rules.roof(p: any, but: any): (string?, any)
	local join
	for k, o in if S.isRoof(p) then beside(p.v, p.y) else {} do
		if not but[k] and Pieces.styles[o.style].look == Pieces.styles[p.style].look then
			if o.style ~= p.style then
				return `The roof next to it is {BuildStyles.byId[o.style].name}. Use the same style`
			end
			join = o
		end
	end
	return nil, join
end

-- Why this piece can't go there, or nil. base: the island. checked: the place comes from the building code itself.
function Rules.why(p: any, base: any, checked: boolean?): string?
	local map = Land.map(base)
	local function ground(x, z)
		return map:height(x, z)
	end
	local ix = Rules.furnished(base)
	if not checked and not snaps(p, ix, ground) then
		return "That doesn't fit there"
	end
	local x0, z0, x1, z1 = box(p.v)
	local size = base.size * GRID
	if x0 < 0 or z0 < 0 or x1 > size or z1 > size then
		return "Outside your base"
	end
	local why = S.refusal(p, ix, ground)
	if L.yes(why) then
		return if why == "A decoration is in the way" then "Something is in the way" else why
	end
	why = Rules.roof(p, {})
	if why then
		return why
	end
	if S.isBase(p) or p.kind == "steps" or p.kind == "porch" then
		if not S.isBase(p) then
			x0, z0, x1, z1 = x0 - 1, z0 - 1, x1 + 1, z1 + 1
		elseif base.seed and map:range(x0, z0, x1, z1) < Config.SEA_LEVEL + 1 then
			return "Too close to the water"
		end
		for _, b in base.buildings do
			if not b.l then
				local a, c, d, e = Base.rect(b)
				if S.overlap(if #p.v > 2 then p.v else rectangle(x0, z0, x1, z1), rectangle(a * GRID + 0.05, c * GRID + 0.05, d * GRID - 0.05, e * GRID - 0.05)) then
					return "Something is in the way"
				end
			end
		end
		return Land.inTheWay(base, x0, z0, x1, z1)
	end
	return nil
end

-- What else would come down with this piece, or nil
function Rules.rests(id: any, base: any): string?
	local p = L.find(Rules.list(), function(q)
		return q.id == id
	end)
	local rest = S.without(Rules.list(), { p })
	if #rest < #Rules.list() - 1 then
		return "Something is resting on it. Remove that first"
	end
	if S.isFloor(p) or S.isWall(p) then
		local ix = S.indexed(rest)
		for _, t in things(base) do
			if L.yes(S.decorWhy(t, ix)) and not L.yes(S.decorWhy(t, Rules.index())) then
				return "Something is standing on it. Move that first"
			end
		end
	end
	return nil
end

---------------------------------------------------------------- What it costs

-- Coins and materials for a piece in a style; its crafted item is not in it. profile: counts the owner's building skills.
function Rules.cost(kind: string, style: string, profile: any): { [string]: number }
	return Construct.cost("home_" .. Rules.byId[kind].id, style, profile)
end
-- The same with the crafted item, for a player with these things
function Rules.price(kind: string, style: string, profile: any, inventory: any): { [string]: number }
	local def, cost = Rules.byId[kind], table.clone(Rules.cost(kind, style, profile))
	if def.item then
		cost[if (inventory[def.item] or 0) < 1 and (inventory[def.other] or 0) > 0 then def.other else def.item] = 1
	end
	return cost
end
-- Coins and materials to give all of these pieces another style
function Rules.total(pieces: any, style: string, profile: any): { [string]: number }
	local sum = {}
	for _, p in pieces do
		for item, n in if p.style ~= style then Rules.cost(p.kind, style, profile) else {} do
			sum[item] = (sum[item] or 0) + n
		end
	end
	return sum
end
function Rules.refund(kind: string, style: string, whole: boolean): { [string]: number }
	local back = {}
	for item, n in Rules.cost(kind, style) do
		local r = math.floor(n * Config.PIECE_REFUND)
		if r > 0 then
			back[item] = r
		end
	end
	if whole and Rules.byId[kind].item then
		back[Rules.byId[kind].item] = 1
	end
	return back
end

---------------------------------------------------------------- Data from outside

local function number(v, most)
	return type(v) == "number" and v == v and math.abs(v) < most
end
-- A clean copy of a piece from a save or a player, or nil if it isn't one
function Rules.read(p: any): any
	local def = type(p) == "table" and Rules.byId[p.kind]
	local kind = def and S.KINDS[p.kind]
	local style = kind and Pieces.styles[p.style]
	if not style or not number(p.y, 1000) or type(p.v) ~= "table" or #p.v ~= (kind.cell or 2) then
		return nil
	end
	local v = {}
	for k, c in ipairs(p.v) do
		if type(c) ~= "table" or not number(c[1], 1e4) or not number(c[2], 1e4) then
			return nil
		end
		v[k] = S.pt(c[1], c[2])
	end
	local q = { kind = p.kind, style = p.style, y = S.q8(p.y), v = v, turn = if number(p.turn, 1e4) then math.floor(math.abs(p.turn)) % S.turnsOf(p.kind) else 0 } :: any
	local part = S.liningOf({ kind = p.kind, style = style.look })
	q.lining = if part and number(p.lining, 100) and S.LININGS[part][p.lining] then p.lining else nil
	q.paint = if type(p.paint) == "string" and string.match(p.paint, "^[0-6]+$") and #p.paint == #style.paint and tonumber(p.paint) ~= 0 then p.paint else nil
	q.open = if p.open == true and p.kind == "window" then true else nil
	q.b = if number(p.b, 1e15) then p.b else nil
	return q
end

return Rules
