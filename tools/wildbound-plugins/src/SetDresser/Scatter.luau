-- Works out where a brush drops props. It makes nothing: `spots` is the plan, for the plugin to show and then place.
local Props = require(script.Parent.Props)
local Scatter = {}
Scatter.__index = Scatter
Scatter.MOST = 400 -- in one plan, so a slip of the brush can't fill a zone
local SQUARE = 32

-- mix: props. set: { gap, small, big, lean, steepest, groups }, read afresh at every stamp. game_: { map, protect }
function Scatter.new(mix: { any }, set: any, game_: any)
	return setmetatable({ mix = mix, set = set, game = game_, spots = {}, squares = {}, known = {}, seed = math.random() * 1000, maybe = 0, tried = 0 }, Scatter)
end

-- own: part of this plan, so the spacing counts
function Scatter.note(self: any, x: number, z: number, reach: number, own: boolean)
	local key = x // SQUARE * 4096 + z // SQUARE
	self.squares[key] = self.squares[key] or {}
	table.insert(self.squares[key], { x, z, reach, own })
end
function Scatter.near(self: any, x: number, z: number, reach: number, gap: number): boolean
	local r = math.ceil((reach + gap + 30) / SQUARE)
	for a = x // SQUARE - r, x // SQUARE + r do
		for b = z // SQUARE - r, z // SQUARE + r do
			for _, q in self.squares[a * 4096 + b] or {} do
				if (q[1] - x) ^ 2 + (q[2] - z) ^ 2 < math.max(if q[4] then gap else 0, q[3] + reach) ^ 2 then
					return true
				end
			end
		end
	end
	return false
end

-- Everything that stands in a zone's folder already; looked up once
function Scatter.learn(self: any, home: Instance)
	if not self.known[home] then
		self.known[home] = true
		for _, item in home:GetChildren() do
			if item:IsA("PVInstance") then
				local p = (item :: any):GetPivot().Position
				self:note(p.X, p.Z, 2, false) -- (its true size is checked by Props.check)
			end
		end
	end
end

-- One dab of the brush. Returns how many it added.
function Scatter.stamp(self: any, x: number, z: number, radius: number): number
	local set, added = self.set, 0
	for _ = 1, math.clamp(math.ceil(3 * math.pi * radius * radius / (set.gap * set.gap)), 3, 60) do
		if #self.spots >= Scatter.MOST then
			break
		end
		local a, d = math.random() * 2 * math.pi, math.sqrt(math.random()) * radius
		local px, pz = x + math.cos(a) * d, z + math.sin(a) * d
		local prop = self.mix[math.random(#self.mix)]
		local k = set.small + (math.max(set.big, set.small) - set.small) * math.random()
		local foot = Props.scaled(prop.foot, k)
		local reach = math.max(foot.x, foot.z)
		self.tried += 1
		local wide = math.max(set.gap * 5, 40)
		local clump = math.noise(px / wide, pz / wide, self.seed) + 0.5
		local home = clump >= set.groups * 0.6 and Props.home(self.game, px, pz)
		if not home then
			continue
		end
		self:learn(home)
		if self:near(px, pz, reach, set.gap) or Props.slope(px, pz, foot) > set.steepest then
			continue
		end
		local frame, sink = Props.stand(prop, px, pz, foot, math.random() * 360, set.lean)
		if not frame then
			continue
		end
		local hard, notes, maybe = Props.check(prop, frame, sink, foot, self.game)
		if not hard and #notes == 0 then
			table.insert(self.spots, { prop = prop, frame = frame, k = k, foot = foot, home = home })
			self:note(px, pz, reach, true)
			self.maybe += if maybe then 1 else 0
			added += 1
		end
	end
	return added
end

return Scatter
