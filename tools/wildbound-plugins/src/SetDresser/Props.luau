-- The game's own props: which there are, how each stands on the land, where it may stand, and making one.
-- A prop is a MeshPart in ServerStorage.TownModels or a tree in ServerStorage.TreeModels; its pivot is at its foot and its front is -Z.
local ServerStorage = game:GetService("ServerStorage")
local Core = script.Parent.Core
local Ground, Land, Slots = require(Core.Ground), require(Core.Land), require(Core.Slots)
local Props = {}
local terrain = workspace.Terrain

Props.GROUPS = { { "wild", "The Wilds" }, { "tree", "Trees" }, { "ruin", "Ruins" }, { "mine", "Mines and caves" }, { "camp", "Camps" }, { "town", "Town" }, { "house", "Buildings" }, { "sea", "Harbour" }, { "exp", "Expeditions" }, { "other", "Other" } }
local START = { wild = "wild", ruin = "ruin", mine = "mine", camp = "camp", town = "house", out = "house", exp = "exp", prop = "town" } -- by the first word of the id; it is left out of the name
local GROUP = { tree_hollow = "wild", tree_wishing = "wild", geode = "mine", buried_skeleton = "mine", great_amber = "mine", crystal_heart = "mine", sealed_reliquary = "mine", relic_pedestal = "exp",
	rope_bridge = "camp", canvas_tent = "camp", bone_arch = "camp", galleon = "sea", fishing_boat = "sea", ferry_boat = "sea", pier_section = "sea", harbour_gate = "sea",
	market_stall = "town", vendor_stall = "town", market_booth = "town", store_counter = "town", arena_desk = "town", league_desk = "town", architect_desk = "town", travel_post = "town", zone_sign = "town",
	signpost = "town", street_lantern = "town", island_portal = "town", bridge_section = "town", causeway_section = "town" }
local AFLOAT = { galleon = true, fishing_boat = true, ferry_boat = true } -- these stand on the water, not under it
local EMPTY = { travel_post = "a travel post", zone_sign = "a zone sign", island_portal = "a portal", street_lantern = "a lantern that lights up" } -- the working parts of these are unseen and aren't made here
local USUAL = { Pine = 1.8, Oak = 1.6 } -- how big scenery trees are (MainlandBuilder); the rare ones 0.9 (Forest)
local WIDE = { petrified = 3.9, glowroot = 3.6, emberwood = 3.7, elderwood = 4.4 } -- the rare trees' trunks in studs (Forest); others 2.6
-- Unseen parts that make the world work: whatever they belong to is never moved
local HELPERS = { TravelPost = true, PostLight = true, ZoneSign = true, Counter = true, Slab = true, Orb = true, Lantern = true, MineSign = true, RockSpot = true }

local function isTree(model: Instance): boolean
	return model:IsA("Model") and model:FindFirstChild("Wood") ~= nil and model:FindFirstChild("Leaves") ~= nil
end

-- { { id, name, group, source, tree, note } } in the order of their names, and the same by id
function Props.list(): ({ any }, { [string]: any })
	local out, byId = {}, {}
	local function add(prop)
		local name = string.gsub(prop.name, "_", " ")
		prop.name = string.upper(string.sub(name, 1, 1)) .. string.sub(name, 2)
		table.insert(out, prop)
		byId[prop.id] = prop
	end
	local models, trees = ServerStorage:FindFirstChild("TownModels"), ServerStorage:FindFirstChild("TreeModels")
	for _, source in if models then models:GetChildren() else {} do
		if source:IsA("MeshPart") then
			local id = source.Name
			local first, rest = string.match(id, "^(%a+)_(.+)$")
			local group = GROUP[id] or first and START[first]
			add({ id = id, name = if not GROUP[id] and group then rest else id, group = group or "other", source = source, foot = Props.foot(source),
				note = if EMPTY[id] then `This is only the look. It won't work as {EMPTY[id]}.` else nil })
		end
	end
	for _, source in if trees then trees:GetChildren() else {} do
		if isTree(source) then
			local kind = string.match(source.Name, "^(%a+)") :: string
			local usual = USUAL[kind] or 0.9
			local size = source:GetExtentsSize() * usual
			add({ id = source.Name, name = source.Name, group = "tree", source = source, tree = kind, usual = usual,
				foot = { x = 1.3, z = 1.3, cx = 0, cz = 0, tall = size.Y },
				note = if WIDE[kind] then "Players can chop trees like this one elsewhere, so they may try." else nil })
		end
	end
	table.sort(out, function(a, b)
		return a.name < b.name or a.name == b.name and a.id < b.id
	end)
	return out, byId
end

-- A part's outline round its pivot, seen from above: half its width and depth, the middle, and its height
function Props.foot(part: any): any
	local box, s = part.PivotOffset:Inverse(), part.Size / 2
	local r, u, l = box.RightVector, box.UpVector, box.LookVector
	local x, z = math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z, math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z
	local tall = box.Position.Y + math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z
	return { x = x, z = z, cx = box.Position.X, cz = box.Position.Z, tall = tall }
end
function Props.scaled(foot: any, k: number): any
	local out = {}
	for key, value in foot do
		out[key] = value * k
	end
	return out
end

---------------------------------------------------------------- Standing on the land

-- The land's rise per stud towards +X and +Z, over the width of the thing
local function rise(x: number, z: number, reach: number): (number, number)
	local r = math.clamp(reach, 2, 8)
	local a, b, c, d = Ground(x - r, z), Ground(x + r, z), Ground(x, z - r), Ground(x, z + r)
	return if a and b then (b - a) / (2 * r) else 0, if c and d then (d - c) / (2 * r) else 0
end
function Props.slope(x: number, z: number, foot: any): number -- in degrees
	local gx, gz = rise(x, z, math.max(foot.x, foot.z))
	return math.deg(math.atan(math.sqrt(gx * gx + gz * gz)))
end

-- How it is turned: `yaw` in degrees, leaning with the slope by `lean` (0 to 1)
function Props.turned(x: number, z: number, foot: any, yaw: number, lean: number): CFrame
	local gx, gz = rise(x, z, math.max(foot.x, foot.z))
	local up = Vector3.new(-gx * lean, 1, -gz * lean).Unit
	local look = Vector3.new(-math.sin(math.rad(yaw)), 0, -math.cos(math.rad(yaw)))
	local right = look:Cross(up).Unit
	return CFrame.fromMatrix(Vector3.new(0, 0, 0), right, up, right:Cross(up))
end

-- Where it stands at x, z: low enough that no edge hangs in the air. Also how deep that puts its foot. nil: no land.
function Props.sit(x: number, z: number, foot: any, turn: CFrame, afloat: boolean?): (CFrame?, number)
	local y = Ground(x, z)
	if not y then
		return nil, 0
	end
	if afloat then
		local top = Land.toWater(x, z)
		return turn + Vector3.new(x, if top then top.Position.Y else y, z), 0
	end
	local sink = 0
	for a = -1, 1 do
		for b = -1, 1 do
			local p = turn * Vector3.new(foot.cx + a * foot.x, 0, foot.cz + b * foot.z)
			sink = math.max(sink, y + p.Y - (Ground(x + p.X, z + p.Z) or y))
		end
	end
	return turn + Vector3.new(x, y - sink, z), sink
end

-- A tree stands a little in the ground, like the game's own
function Props.stand(prop: any, x: number, z: number, foot: any, yaw: number, lean: number): (CFrame?, number)
	local frame, sink = Props.sit(x, z, foot, Props.turned(x, z, foot, yaw, if prop.tree then 0 else lean), AFLOAT[prop.id])
	return if frame and prop.tree then frame - Vector3.new(0, 0.4, 0) else frame, sink
end

---------------------------------------------------------------- Where it may stand

Props.DEEP = 2.5 -- studs its foot may go into a slope; Map Doctor calls 3 buried

local function slotAt(p: Vector3): number
	local x, y, z = p.X // 4 * 4, p.Y // 4 * 4, p.Z // 4 * 4
	local column = terrain:ReadVoxelChannels(Region3.new(Vector3.new(x, y - 8, z), Vector3.new(x + 4, y + 4, z + 4)), 4, { "SolidMaterialIndex", "LiquidOccupancy" }).SolidMaterialIndex[1]
	for n = 3, 1, -1 do
		if column[n][1] >= 2 then
			return column[n][1]
		end
	end
	return 0
end

-- Where a prop standing here belongs, or nil: the town, an outpost, or the zone's part of the Wilds
function Props.home(game_: any, x: number, z: number): Instance?
	for _, q in game_.protect.boxes do
		if q.kind ~= "cave" and x >= q.box.x0 - q.gap and x <= q.box.x1 + q.gap and z >= q.box.z0 - q.gap and z <= q.box.z1 + q.gap then
			local place = if q.kind == "outpost" then q.folder else workspace:FindFirstChild("Town")
			return place and place:FindFirstChild("Buildings")
		end
	end
	local zone, wilds = game_.map.zoneAt(x, z), workspace:FindFirstChild("Wilds")
	return zone and wilds and wilds:FindFirstChild(zone)
end

-- game_: { map, protect }. itself: the prop when it is in the world already. Returns why it can't stand there, or nil;
-- what to look at; and whether the ground is one that some paths are made of.
function Props.check(prop: any, frame: CFrame, sink: number, foot: any, game_: any, itself: Instance?): (string?, { string }, boolean)
	local p, notes = frame.Position, {}
	if not Props.home(game_, p.X, p.Z) then
		return "that isn't in any zone, the town or an outpost", notes, false
	end
	local reach = if prop.tree then foot.x else math.sqrt((foot.x + math.abs(foot.cx)) ^ 2 + (foot.z + math.abs(foot.cz)) ^ 2) -- to its corners
	local kept = game_.protect:why(p, reach, function(q) -- (a prop is welcome in the town and the outposts, and on the land above a cave)
		return q.kind == "town" or q.kind == "harbour" or q.kind == "outpost" or q.kind == "cave" and q.box ~= nil or q.kind == "tree"
	end) or game_.protect:why(p, if prop.tree then 24 else math.max(reach, 4), function(q) -- 6 studs are kept round these already
		return q.kind ~= "tree"
	end)
	if kept then
		return `it is on or close to {kept}`, notes, false
	end
	local maybe = false
	for _, at in { { 0, 0 }, { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local q = frame * Vector3.new(foot.cx + at[1] * foot.x, 0, foot.cz + at[2] * foot.z)
		local y = Ground(q.X, q.Z)
		local known = y and Slots[slotAt(Vector3.new(q.X, y, q.Z))]
		if known and known.road then
			return "it is on a road", notes, false
		end
		maybe = maybe or known ~= nil and string.find(known.role or "", "path", 1, true) ~= nil
	end
	if sink > Props.DEEP then
		table.insert(notes, `The land is too uneven for it: one side goes {string.format("%.1f", sink)} studs into the ground.`)
	end
	if not AFLOAT[prop.id] then
		local ground, water = Ground(p.X, p.Z), Land.toWater(p.X, p.Z)
		if ground and water and water.Material == Enum.Material.Water and water.Position.Y - ground > (if game_.map.zoneAt(p.X, p.Z) == "marsh" then 3 else 0.6) then
			table.insert(notes, "It stands in water.")
		end
	end
	local around = OverlapParams.new()
	around.FilterType = Enum.RaycastFilterType.Exclude
	around.FilterDescendantsInstances = { terrain, itself :: any }
	local tall = math.min(foot.tall, 12)
	for _, part in workspace:GetPartBoundsInBox(frame * CFrame.new(foot.cx, tall / 2 + 0.5, foot.cz), Vector3.new(foot.x * 1.8, tall, foot.z * 1.8), around) do
		local top = part.Parent
		table.insert(notes, `It runs into {if top and top:IsA("Model") then top.Name else part.Name}.`)
		break
	end
	return nil, notes, maybe
end

---------------------------------------------------------------- Making and changing (call inside Record)

-- looks: Data/ZoneLooks.zones, for the colour of a tree's leaves
function Props.make(prop: any, frame: CFrame, k: number, home: Instance, looks: any): Instance
	local item = prop.source:Clone()
	if prop.tree then
		item.Name = `Scenery{string.upper(string.sub(prop.tree, 1, 1))}{string.sub(prop.tree, 2)}`
		item:ScaleTo(prop.source:GetScale() * prop.usual * k)
		item:PivotTo(frame)
		for _, part in item:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
			end
		end
		local look, leaves = looks[home.Name], item:FindFirstChild("Leaves")
		local old = look and look.leaves and USUAL[prop.tree] and leaves:FindFirstChildOfClass("SurfaceAppearance")
		local pale = if prop.tree == "Oak" then "PaleOak" elseif home.Name == "frost" then "SnowPine" else "PalePine"
		local own = leaves and leaves:GetAttribute("Design") -- made with Tree Studio: its leaves have their own picture
		local skin = old and prop.source.Parent:FindFirstChild(if own then `{own} {pale}` else pale)
		if skin then -- the zone's own leaves, as Forest.tint gives the trees you can chop
			skin = skin:Clone()
			if pale ~= "SnowPine" then
				local c = look.leaves[if math.random() < 0.62 then 1 else 2]
				skin.Color = Color3.new(math.min(1, c.R * 1.22), math.min(1, c.G * 1.22), math.min(1, c.B * 1.22))
			end
			old:Destroy()
			skin.Parent = leaves
		end
		local trunk, wide = Instance.new("Part"), (WIDE[prop.tree] or 2.6) * k
		trunk.Name, trunk.Size, trunk.CFrame, trunk.Anchored = "Collider", Vector3.new(wide, 14 * k, wide), frame * CFrame.new(0, 7 * k, 0), true
		trunk.Transparency, trunk.CastShadow, trunk.Parent = 1, false, item
	else
		item.Size *= k
		item.PivotOffset = item.PivotOffset.Rotation + item.PivotOffset.Position * k
		item.Anchored = true
		item:PivotTo(frame)
	end
	item:SetAttribute("Dressed", true)
	item.Parent = home
	return item
end

-- Is this one of the props standing in the world? Returns { prop, foot, k }, or nil and why it is left alone.
function Props.placed(item: any, byId: any): (any, string?)
	local prop, foot, k = byId[item.Name], nil, 1
	local kind = item:IsA("Model") and string.match(item.Name, "^Scenery(%a+)$")
	if kind then
		if not item:FindFirstChild("Wood") then
			return nil, "a bush"
		end
		prop = byId[kind .. "1"] or byId[string.lower(kind)]
		if prop then
			foot, k = prop.foot, item:GetScale() / (prop.source:GetScale() * prop.usual)
		end
	elseif prop and item:IsA("MeshPart") then
		foot, k = Props.foot(item), item.Size.Y / prop.source.Size.Y
	end
	if not foot then
		return nil, "not a prop"
	end
	local wilds = workspace:FindFirstChild("Wilds")
	if not item:GetAttribute("Dressed") and not (wilds and item:IsDescendantOf(wilds)) then
		return nil, "part of the town or an outpost"
	end
	local around = OverlapParams.new()
	around.FilterType = Enum.RaycastFilterType.Exclude
	around.FilterDescendantsInstances = { terrain, item }
	local frame, size = item:GetPivot(), Vector3.new(foot.x * 2 + 2, foot.tall + 2, foot.z * 2 + 2)
	for _, part in workspace:GetPartBoundsInBox(frame * CFrame.new(foot.cx, foot.tall / 2, foot.cz), size, around) do
		if HELPERS[part.Name] and not item:GetAttribute("Dressed") then
			return nil, `it has an unseen working part, {part.Name}`
		end
	end
	if frame.UpVector.Y < 0.8 then
		return nil, "lying on its side"
	end
	return { item = item, prop = prop, foot = foot, k = k }, nil
end

-- On the ground where it is, or on the flattest of the good spots within 24 studs. Returns the frame, or nil if it should stay.
function Props.settle(one: any, slide: boolean, game_: any): CFrame?
	local now = one.item:GetPivot()
	local x, z, turn = now.Position.X, now.Position.Z, now.Rotation
	local function try(px, pz)
		local frame, sink = Props.sit(px, pz, one.foot, turn, AFLOAT[one.prop.id])
		return if frame and one.prop.tree then frame - Vector3.new(0, 0.4, 0) else frame, sink
	end
	local best, least = try(x, z)
	if not slide then
		return best
	end
	for ring = 1, if least > 0.6 then 6 else 0 do
		for n = 1, 8 do
			local a = n * math.pi / 4 + ring
			local px, pz = x + math.cos(a) * ring * 4, z + math.sin(a) * ring * 4
			local frame, sink = try(px, pz)
			if frame and sink < least - 0.3 and Props.home(game_, px, pz) == one.item.Parent then
				local hard, notes = Props.check(one.prop, frame, sink, one.foot, game_, one.item)
				if not hard and #notes == 0 then
					best, least = frame, sink
				end
			end
		end
		if least < 0.6 then
			break
		end
	end
	return best
end

return Props
