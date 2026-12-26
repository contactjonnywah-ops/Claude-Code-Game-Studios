-- The land plugins must leave alone (production document, section 7). Protect.new() reads the live place and data;
-- protect:why(position, radius) gives nil, or a plain reason such as "a creature ground in the Tar Pits".
local Data = require(script.Parent.Data)
local Protect = {}
Protect.__index = Protect
local TOWN = { x0 = -330, z0 = -340, x1 = 260, z1 = 340 }

local function boundsOf(folder: Instance): { x0: number, z0: number, x1: number, z1: number }?
	local box = nil
	for _, part in folder:GetDescendants() do
		if part:IsA("BasePart") then
			local p, r = part.Position, part.Size.Magnitude / 2
			box = box or { x0 = math.huge, z0 = math.huge, x1 = -math.huge, z1 = -math.huge }
			box.x0, box.z0 = math.min(box.x0, p.X - r), math.min(box.z0, p.Z - r)
			box.x1, box.z1 = math.max(box.x1, p.X + r), math.max(box.z1, p.Z + r)
		end
	end
	return box
end

function Protect.new()
	local map, caves, names = Data("GameCore.Data.Mainland"), Data("GameCore.Data.Caves"), {}
	for _, zone in Data("GameCore.Data.WildZones") do
		names[zone.id] = zone.name
	end
	local rounds, boxes, lines = {}, { { box = TOWN, gap = 0, what = "the town" } }, {}
	local function round(x, z, r, what)
		table.insert(rounds, { x = x, z = z, r = r, what = what })
	end
	local function box(folder, gap, what)
		local b = folder and boundsOf(folder)
		if b then
			table.insert(boxes, { box = b, gap = gap, what = what })
		end
	end
	for _, id in map.ids do
		for _, kind in { { map.areas, map.AREA, "a creature ground" }, { map.trees, 6, "a choppable tree" }, { map.forage, 6, "a berry bush" } } do
			for _, p in kind[1][id] or {} do
				round(p[1], p[2], kind[2], `{kind[3]} in {names[id]}`)
			end
		end
		local post = map.posts[id]
		if post then
			round(post[1], post[2], 20, `the travel post in {names[id]}`)
		end
	end
	for _, s in map.signs do
		round(s[2], s[3], 20, `a sign for {names[s[1]]}`)
	end
	for _, c in caves.list do
		table.insert(boxes, { box = { x0 = c.cx - caves.HALF, z0 = c.cz - caves.HALF, x1 = c.cx + caves.HALF, z1 = c.cz + caves.HALF }, gap = 0, what = "a cave" })
		round(c.x, c.z, 80, "the way into a cave")
	end
	for _, b in map.bridges do
		table.insert(lines, { b[1], b[2], b[4], b[5], what = "a bridge" })
	end
	local c = map.causeway
	table.insert(lines, { c[1], c[2], c[4], c[5], what = "the causeway" })
	local town, outposts, arenas = workspace:FindFirstChild("Town"), workspace:FindFirstChild("Outposts"), workspace:FindFirstChild("BattleArenas")
	box(town and town:FindFirstChild("Harbour"), 0, "the harbour")
	for _, home in if outposts then outposts:GetChildren() else {} do
		box(home, 20, `the outpost in {names[home.Name] or home.Name}`)
	end
	for _, spot in if arenas then arenas:GetChildren() else {} do
		if spot:IsA("BasePart") then
			round(spot.Position.X, spot.Position.Z, 45, "a battle spot")
		end
	end
	return setmetatable({ map = map, rounds = rounds, boxes = boxes, lines = lines }, Protect)
end

-- shortcut: looks through all 2,300 or so places each time; sort them into squares if a brush ever feels slow
function Protect.why(self: any, position: Vector3, radius: number?): string?
	local x, z, r = position.X, position.Z, radius or 0
	for _, q in self.boxes do
		local dx, dz = math.max(q.box.x0 - x, 0, x - q.box.x1), math.max(q.box.z0 - z, 0, z - q.box.z1)
		if dx * dx + dz * dz <= (q.gap + r) ^ 2 then
			return q.what
		end
	end
	for _, q in self.rounds do
		if (q.x - x) ^ 2 + (q.z - z) ^ 2 < (q.r + r) ^ 2 then
			return q.what
		end
	end
	for _, q in self.lines do
		local ax, az = q[3] - q[1], q[4] - q[2]
		local t = math.clamp(((x - q[1]) * ax + (z - q[2]) * az) / (ax * ax + az * az), 0, 1)
		if (q[1] + ax * t - x) ^ 2 + (q[2] + az * t - z) ^ 2 < (20 + r) ^ 2 then
			return q.what
		end
	end
	return nil
end

return Protect
