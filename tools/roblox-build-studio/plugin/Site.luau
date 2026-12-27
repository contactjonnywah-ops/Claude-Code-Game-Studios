--[[
	What is being built and what a click does: the browser version's rules for choosing a place, the hammer, copies and examples.
	Nothing here touches the place; the caller shows `pieces`, and the blueprint that aim() returns.
]]
local L = require(script.Parent.Lists)
for _, name in { "lib", "land", "plan", "examples", "decor", "copies", "shapes", "styles", "colours", "extras", "looks", "join", "places", "walk", "aim" } do -- the translated building code, in the order of the page
	if name ~= "examples" or script.Parent:FindFirstChild(name) then -- players build in the game without them
		require(script.Parent[name])
	end
end
local S = L.town
local Site = {}
Site.__index = Site
Site.S, Site.L = S, L
Site.EXAMPLES = { "Cottage", "Twin towers", "Old keep", "Star spire", "Lantern shrine", "Grove house" }
Site.NOWHERE = -5000 -- the height of the ground where there is none
local REACH, MOST = 260, 1000 -- shortcut: one text value of 200,000 letters holds the plan, use several when someone needs more pieces in one place
local TURNABLE = { wall = true, door = true, window = true, arch = true, bay = true, half = true, low = true, stairs = true, straight = true, spiral = true, tower = true, roof = true, sign = true, planter = true, banner = true }

function Site.new(ground: (number, number) -> number)
	S.setLand(ground, -1e9)
	return setmetatable({ pieces = {}, nextId = 1, tool = "build", kind = "foundation", style = "wood", turn = 0, paint = {}, lining = {}, ground = ground }, Site)
end

function Site.index(self: any): any
	if self.of ~= self.pieces then
		self.of, self.ix, self.spots, self.rest = self.pieces, S.indexed(self.pieces), {}, nil
	end
	return self.ix
end
local function find(self, id): any
	for _, p in self.pieces do
		if p.id == id then
			return p
		end
	end
	return nil
end
-- What stands there without the decoration that is being moved
local function others(self): any
	local ix = self:index()
	if not self.moving then
		return ix
	end
	if not self.rest then
		self.rest = S.indexed(L.filter(self.pieces, function(p)
			return p.id ~= self.moving
		end))
	end
	return self.rest
end

-- A piece in the style and colours chosen
function Site.dress(self: any, p: any): any
	local q = table.clone(p)
	q.style, q.paint, q.lining = self.style, self.paint[self.style], nil
	local part = S.liningOf(q)
	if part and (self.lining[part] or 0) > 0 then
		q.lining = self.lining[part]
	end
	return q
end
local function asChosen(self, p)
	local q = self:dress(p)
	return q.style == p.style and q.paint == p.paint and q.lining == p.lining
end
local function sameRoof(p, ix)
	local set, queue = { [p] = true }, { p }
	while #queue > 0 do
		local r = table.remove(queue)
		for _, e in S.sides(r.v) do
			for _, o in ix.on("r", e[1], e[2], r.y) do
				if not set[o] and o.style == p.style then
					set[o] = true
					table.insert(queue, o)
				end
			end
		end
	end
	return set
end
local function matchRoof(self, list, p) -- a roof has one colour
	if not S.isRoof(p) then
		return list
	end
	local set = sameRoof(p, S.indexed(list))
	return L.map(list, function(q)
		return if set[q] then self:dress(q) else q
	end)
end
local function change(self, list)
	self.pieces = S.settleDecor(list)
	self.rise, self.moving = nil, nil
end

-- The height where the mouse passes the middle of the pinned foundation, or nil when it points straight down
local function height(r, ray)
	local eye, dir = ray[1], ray[2]
	local flat = dir[1] * dir[1] + dir[3] * dir[3]
	return if flat > 1e-6 then eye[2] + dir[2] * ((r.x - eye[1]) * dir[1] + (r.z - eye[3]) * dir[3]) / flat else nil
end
-- A pinned foundation at its height
local function pinned(self)
	local r = self.rise
	local function at(lift)
		return S.loose(r.kind, r.x, r.z, r.angle + self.turn * math.pi / 12, self.ground, lift)
	end
	local range = S.liftOf(at(0).v, self.ground)
	r.lift = math.clamp(r.lift, range[1], range[2])
	return at(math.round(r.lift))
end

--[[
	Where the mouse points: eye and dir are { x, y, z }. Returns nil, or { key, why, note, lines = pieces to draw, around, target, piece, list }.
	key says whether anything changed since last time; why: the reason it can't go there, or "".
]]
function Site.aim(self: any, eye: any, dir: any): any
	local ix = self:index()
	self.ray = { eye, dir }
	if self.tool == "change" then
		local piece = S.trace(eye, dir, REACH, ix, false, true).piece
		if not piece then
			return { key = "none", why = "" }
		end
		return { key = `at {piece.id}`, why = "", target = piece.id, lines = { piece }, around = ix, mark = true, note = self:about(piece) }
	elseif self.tool == "paste" then
		local c = S.proposeCopy(self.copy, eye, dir, REACH, ix, self.turn, self.ground)
		local first = c.list[1]
		local q = first.v[1]
		return { key = `copy {q[1]} {q[2]} {first.y} {first.v[2][1]} {c.why}`, why = c.why, list = c.list, lines = c.list }
	end
	local kind, p = self.kind, nil
	if self.rise then
		local y = height(self.rise, self.ray)
		self.rise.lift = self.rise.hold or if y then y - (self.rise.from or y) else 0
		p = pinned(self)
	elseif S.DECOR[kind] then
		p = S.proposeDecor(kind, eye, dir, REACH, others(self), self.turn)
	else
		self.spots[kind] = self.spots[kind] or S.sockets(kind, ix)
		p = S.propose(kind, eye, dir, REACH, ix, self.turn, self.spots[kind])
	end
	if p.y < Site.NOWHERE / 2 then
		return { key = "none", why = "There is no ground here", note = "" }
	end
	local around = others(self)
	local why = S.refusal(p, around, self.ground) or ""
	local all = S.indexed(L.cat(around.pieces, { p }))
	local note = ""
	if why == "" and not p.spot then
		local s = L.get(S.strength(all), p) or 0
		if s < 0.35 then
			note = `Weak support, {math.round(s * 100)}%`
		elseif S.isBase(p) then
			local deep = math.round(p.y - L.max(S.under(p.v, self.ground)))
			note = if deep > 0 and self.rise then `{deep} studs above the ground` elseif deep < 0 then `{-deep} studs into the ground` else ""
		end
	end
	local spot = p.spot or {}
	local draft = { kind = p.kind, y = p.y, v = p.v, turn = p.turn or 0, spot = p.spot, id = 0 }
	return { key = `{p.kind} {p.v[1][1]} {p.v[1][2]} {p.v[2][1]} {p.v[2][2]} {p.y} {p.turn} {spot[1]} {spot[2]} {spot[3]} {why} {self.style} {self.paint[self.style]}`,
		why = why, note = note, piece = draft, free = p.free, lines = { self:dress(draft) }, around = S.indexed(L.cat(around.pieces, { draft })) }
end

function Site.about(self: any, p: any): string
	local ix = self:index()
	local words = `{S.KINDS[p.kind].label}, {S.STYLES[p.style].label}`
	return if S.DECOR[p.kind] then words else `{words}. Support {math.round((L.get(S.strength(ix), p) or 0) * 100)}%`
end

-- A click. Returns what to say, and whether the pieces changed.
function Site.click(self: any, ghost: any): (string, boolean)
	if not ghost then
		return "", false
	elseif ghost.why ~= "" then
		return ghost.why, false
	elseif self.tool == "change" then
		self.picked = ghost.target
		return if ghost.target then self:about(find(self, ghost.target)) else "Click a piece to change it.", false
	elseif self.tool == "paste" then
		local list = table.clone(self.pieces)
		for _, p in ghost.list do
			if not L.has(self:index().at, S.slot(p)) then
				local q = table.clone(p)
				q.id = self.nextId
				self.nextId += 1
				table.insert(list, q)
			end
		end
		if #list > MOST then
			return `That is more than {MOST} pieces in one place.`, false
		end
		change(self, list)
		self.tool = "build"
		return `{#ghost.list} pieces placed.`, true
	end
	local p = ghost.piece
	if ghost.free and not self.rise then
		local a, b, m = p.v[1], p.v[2], S.mid(p.v)
		self.rise = { kind = p.kind, x = m[1], z = m[2], angle = math.atan2(b[2] - a[2], b[1] - a[1]) - self.turn * math.pi / 12, lift = 0 }
		self.rise.from = height(self.rise, self.ray)
		return "Move the mouse up or down to set the height, then click again.", false
	end
	local old = self.moving and find(self, self.moving)
	if old then
		local new = table.clone(old)
		new.y, new.v, new.turn, new.spot = p.y, p.v, p.turn, p.spot
		change(self, L.map(self.pieces, function(q)
			return if q == old then new else q
		end))
		self.tool = "change"
		return "Moved.", true
	elseif #self.pieces >= MOST then
		return `There are {MOST} pieces already, which is the most for one place.`, false
	end
	local new = self:dress(p)
	new.id = self.nextId
	self.nextId += 1
	change(self, matchRoof(self, L.cat(self.pieces, { new }), new))
	return "", true
end

-- Stops pinning, moving or placing a copy. Returns whether there was anything to stop.
function Site.stop(self: any): boolean
	local was = self.rise ~= nil or self.moving ~= nil or self.tool == "paste"
	if self.moving then
		self.tool = "change"
	elseif self.tool == "paste" then
		self.tool = "build"
	end
	self.rise, self.moving = nil, nil
	return was
end

---------------------------------------------------------------- The hammer: what = remove, turn, move, open, restyle, or all (the whole building)

function Site.hammer(self: any, what: string): (string, boolean)
	local p = find(self, self.picked)
	if not p then
		return "Click a piece first.", false
	end
	local ix = self:index()
	local function swap(new)
		return L.map(self.pieces, function(q)
			return if q == p then new else q
		end)
	end
	if what == "remove" then
		local rest = S.without(self.pieces, { p })
		local fell = #self.pieces - #rest - 1
		change(self, rest)
		self.picked = nil
		return if fell > 0 then `Removed. {fell} more {if fell == 1 then "piece" else "pieces"} lost support and went too. Undo brings everything back.` else "Removed.", true
	elseif what == "move" then
		if not S.DECOR[p.kind] then
			return "Only decorations can be moved.", false
		end
		self.tool, self.kind, self.moving, self.rest = "build", p.kind, p.id, nil
		self.turn = if S.DECOR[p.kind].on == "wall" then p.turn else 0
		return "Point at its new place and click.", false
	elseif what == "open" then
		if not S.opens(p) then
			return "This does not open.", false
		end
		local new = table.clone(p)
		new.open = if p.open then nil else true
		change(self, swap(new))
		return if new.open then "Open." else "Closed.", true
	elseif what == "turn" then
		local new = table.clone(p)
		local D = S.DECOR[p.kind]
		if D and D.on ~= "wall" then
			new.spot = { p.spot[1], p.spot[2], p.spot[3] + math.pi / (if S.inGarden(p) then 12 else 4) }
			new = S.fitDecor(new, ix)
			if L.yes(S.decorWhy(new, ix)) then
				return "There is no room to turn it.", false
			end
		elseif not TURNABLE[string.gsub(p.kind, "3", "")] then
			return "This piece looks the same from every side.", false
		elseif S.isStairs(p) then
			local ways = if p.kind == "tower" then S.towerFaces(p, S.indexed(L.filter(self.pieces, function(q)
					return q ~= p
				end))) else S.stairFaces(p, ix)
			if #ways < 2 then
				return "There is no room to wind the other way.", false
			end
			local at = L.findIndex(ways, function(q)
				return S.vk(q.v[1]) == S.vk(p.v[1]) and q.turn == p.turn
			end)
			new = table.clone(ways[(at + 1) % #ways + 1])
		else
			new.turn = ((p.turn or 0) + 1) % S.turnsOf(p.kind)
			if S.isRoof(p) then
				local set = sameRoof(p, ix)
				change(self, L.map(self.pieces, function(q)
					if not set[q] then
						return q
					end
					local r = table.clone(q)
					r.turn = new.turn
					return r
				end))
				return "Turned.", true
			end
		end
		change(self, swap(new))
		return "Turned.", true
	elseif what == "all" then
		local of = S.buildings(ix)
		local mine = L.get(of, p)
		change(self, L.map(self.pieces, function(q)
			return if L.get(of, q) == mine then self:dress(q) else q
		end))
		return `The whole building is {S.STYLES[self.style].label} now.`, true
	end
	if asChosen(self, p) then
		return `This is {S.STYLES[p.style].label} in these colours already.`, false
	end
	local new = self:dress(p)
	change(self, matchRoof(self, swap(new), new))
	return `Now {S.STYLES[self.style].label}.`, true
end

---------------------------------------------------------------- Examples, copies and files

function Site.example(self: any, name: string, x: number, z: number, angle: number): (string, boolean)
	local e = S.EXAMPLES[name]
	local y = -math.huge
	for _, p in S.design(x, z, angle, 0, e[2], e[1]) do
		if S.isBase(p) then
			y = math.max(y, L.max(S.under(p.v, self.ground)))
		end
	end
	if y < Site.NOWHERE / 2 then
		return "There is no ground there.", false
	end
	local list = S.design(x, z, angle, math.ceil(y + 0.2), e[2], e[1])
	for _, p in list do
		p.style = p.style or e[1]
	end
	local why = S.copyWhy(list, self:index(), self.ground)
	if L.yes(why) then
		return `It can't stand there: {why}.`, false
	end
	local all = table.clone(self.pieces)
	for _, p in list do
		p.id = self.nextId
		self.nextId += 1
		table.insert(all, p)
	end
	change(self, all)
	return `{name}: {#list} pieces.`, true
end

function Site.take(self: any, what: string): any -- a copy of the "room" or "house" the picked piece belongs to, or nil
	local p = find(self, self.picked)
	local list = if p then S.takeCopy((if what == "room" then S.roomOf else S.houseOf)(p, self:index())) else {}
	return if #list > 0 then { name = `{S.STYLES[p.style].label} {what}, {#list} pieces`, pieces = list } else nil
end
function Site.paste(self: any, list: any)
	self:stop()
	self.tool, self.copy, self.turn = "paste", list, 0
end

-- Reads pieces from saved text that was decoded, and leaves out whatever is not right. nil: it holds no building.
function Site.read(o: any): any
	local list = if type(o) == "table" then o.pieces or o else nil
	if type(list) ~= "table" then
		return nil
	end
	local function number(v, most)
		return type(v) == "number" and v == v and math.abs(v) < most
	end
	local ok, used = {}, {}
	for i, p in ipairs(list) do
		local D = type(p) == "table" and S.DECOR[p.kind]
		local kind = type(p) == "table" and S.KINDS[p.kind]
		if i > MOST or not kind or not S.STYLES[p.style] or not number(p.y, 1e5) or type(p.v) ~= "table" then
			continue
		end
		local n = if D and D.on ~= "wall" then (if #p.v == 3 then 3 else 4) else kind.cell or 2
		local v, good = {}, #p.v == n
		for k = 1, n do
			local c = p.v[k]
			good = good and type(c) == "table" and number(c[1], 1e5) and number(c[2], 1e5)
			v[k] = if good then S.pt(c[1], c[2]) else nil
		end
		if not good then
			continue
		end
		for _, e in S.sides(v) do
			good = good and math.abs(S.hypot(e[1][1] - e[2][1], e[1][2] - e[2][2]) - S.S) < 1
		end
		local q = { id = #ok + 1, kind = p.kind, style = p.style, y = S.q8(p.y), v = v, turn = if number(p.turn, 1e5) then math.floor(math.abs(p.turn)) % S.turnsOf(p.kind) else 0 } :: any
		if D then
			local s = p.spot
			good = good and type(s) == "table" and number(s[1], 1e5) and number(s[2], 1e5) and number(s[3], 500) and (D.on ~= "wall" or math.abs(s[3]) == 1)
			if good then
				q.spot = { s[1], s[2], s[3] }
				q.off = if p.off == true and D.use then true else nil
				q.v = if D.on == "ground" then S.square(s[1], s[2]) else v
			end
		end
		if not good then
			continue
		end
		q.open = if p.open == true and S.opens(q) then true else nil
		local part = S.liningOf(q)
		q.lining = if part and number(p.lining, 100) and S.LININGS[part][p.lining] then p.lining else nil
		q.paint = if type(p.paint) == "string" and string.match(p.paint, "^[0-6]+$") and #p.paint == #S.PAINT[p.style] and tonumber(p.paint) ~= 0 then p.paint else nil
		local slot = S.slot(q)
		if not used[slot] then
			used[slot] = true
			table.insert(ok, q)
		end
	end
	local rest = S.settleDecor(S.without(ok, {}))
	return if #rest > 0 then rest else nil
end
function Site.load(self: any, list: any)
	self.pieces, self.nextId, self.picked = list or {}, 1, nil
	self:stop()
	for _, p in self.pieces do
		self.nextId = math.max(self.nextId, p.id + 1)
	end
end

return Site
