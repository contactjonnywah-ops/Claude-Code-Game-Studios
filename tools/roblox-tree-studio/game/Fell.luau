--!native
--!optimize 2
--[[
	A tree that shakes, falls and comes apart on this device, with the physics of ../index.html. Shared by the plugin and the game.
		Fell.prepare(key, design, wood, leaves, low, pause)   makes the moving parts once for each design; takes a while
		Fell.new(key, wood, leaves, options) -> rig           a copy of them in the place of a standing tree
		rig:strike(from) rig:fell(dir, a, b) rig:jolt() rig:split() rig:step(dt) rig:destroy()
	Works in the tree's own studs, so that a scaled tree moves like the one in the browser.
]]
local AssetService = game:GetService("AssetService")
local Shapes, Upload = require(script.Parent.Shapes), require(script.Parent.Upload)
local L, S = Shapes.L, Shapes.S
local Fell = {}
Fell.__index = Fell
local STEP, FINE = 1 / 30, 4 -- seconds of one step of the physics, and small steps in each. Half as fine as in the browser, so that phones keep up; what is drawn glides between them.
local LEAVES = 70 -- loose leaves for each tree
local LONGEST = 9 -- seconds until a fallen tree lies still whatever happens
local GRID = 1.5 -- studs between the places where the ground is measured
local WIND = 0.5
local ready = {} -- by key: { g, parts, cuts, leaf, holder }

local function freeze(mesh) -- a finished mesh takes less of a device's memory
	local content = Content.fromObject(mesh)
	local ok, result, solid = pcall(AssetService.CreateDataModelContentAsync, AssetService, content)
	if ok and result == Enum.CreateContentResult.Success then
		mesh:Destroy()
		return solid
	end
	return content
end
local function still(part, name)
	part.Name, part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = name, true, false, false, false
end

function Fell.ready(key: string): boolean
	return ready[key] ~= nil
end
-- design: from Shapes.clean. wood, leaves: the parts of a standing tree, whose looks are used. low: how high it is cut, in the tree's own studs.
function Fell.prepare(key: string, design: any, wood: any, leaves: any, low: number, pause: () -> ())
	local g = S.grow(design)
	local drawn, cuts = Shapes.parts(g, math.clamp(low, 0.9, g.top * 0.3))
	local parts, holder = {}, Instance.new("Folder")
	local heart = Color3.fromHex(design.heart)
	local function make(sheet, kind)
		local mesh, middle = Upload.toMesh(sheet, pause)
		local part = Upload.meshPart(freeze(mesh))
		local like = if kind == "leaf" then leaves else wood
		still(part, kind)
		part.DoubleSided = true -- a torn end shows some of its inside
		if kind == "wood" then
			part.Color, part.Material = heart, Enum.Material.Wood
		else
			part.Color, part.Material, part.MaterialVariant, part.TextureContent = like.Color, like.Material, like.MaterialVariant, like.TextureContent
		end
		part.Parent = holder
		pause()
		return part, middle
	end
	for i, p in drawn do
		local part, middle = make(p.sheet, p.kind)
		parts[i] = { part = part, middle = middle, body = p.body, kind = p.kind, log = p.log, keep = p.keep }
	end
	local leaf = make(Shapes.leaf(), "leaf")
	ready[key] = { g = g, parts = parts, cuts = cuts, leaf = leaf, holder = holder }
end

function Fell.forget() -- the parts of all designs
	for _, kit in ready do
		kit.holder:Destroy()
	end
	table.clear(ready)
end

-- The ground around a tree, measured where something comes near it
local function groundOf(frame: CFrame, s: number, params: RaycastParams): (number, number) -> number
	local known = {}
	local function at(i, j)
		local key = i * 10000 + j
		if not known[key] then
			local from = frame * Vector3.new(i * GRID * s, 0, j * GRID * s)
			local hit = workspace:Raycast(from + Vector3.new(0, 14, 0), Vector3.new(0, -80, 0), params)
			known[key] = ((if hit then hit.Position.Y else from.Y - 60) - frame.Y) / s
		end
		return known[key]
	end
	return function(x, z)
		x, z = x / GRID, z / GRID
		local i, j = math.floor(x), math.floor(z)
		x, z = x - i, z - j
		return (at(i, j) * (1 - x) + at(i + 1, j) * x) * (1 - z) + (at(i, j + 1) * (1 - x) + at(i + 1, j + 1) * x) * z
	end
end

-- options: { parent, ignore = things that are not ground, on = function(kind, place, much, trunk) } on: "snap", "crack", "split" or "thud"
function Fell.new(key: string, wood: any, leaves: any, options: any): any
	local kit = ready[key]
	local s = wood.Size.Y / wood:GetAttribute("Tall")
	local frame = wood.CFrame * CFrame.new(-wood:GetAttribute("Middle") * s)
	local fall = S.Fall.new(kit.g, S.LANDS.flat)
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances, params.IgnoreWater = Enum.RaycastFilterType.Exclude, options.ignore, true
	local ground = groundOf(frame, s, params)
	fall.fine = FINE
	fall.ground = function(_, x, z)
		return ground(x, z)
	end
	local model = Instance.new("Model")
	model.Name = "FallingTree"
	local self = setmetatable({ kit = kit, fall = fall, s = s, frame = frame, model = model, on = options.on, parts = {}, list = {}, was = {}, now = {}, bodies = table.create(#kit.cuts, 1),
		litter = S.Litter.new(LEAVES), loose = {}, spare = {}, late = 0, awake = true, age = 0, wood = wood }, Fell)
	local skin = leaves:FindFirstChildOfClass("SurfaceAppearance") -- the zone's own leaves, if it has them
	self.skin = skin
	for i, p in kit.parts do
		local part = p.part:Clone()
		part.Size *= s
		if p.kind == "leaf" and skin then
			skin:Clone().Parent = part
		end
		part.Parent = model
		self.parts[i], self.list[i] = part, part
		if p.log == 2 and p.kind == "bark" then
			for _, light in leaves:GetChildren() do
				if light:IsA("Light") then
					light:Clone().Parent = part
				end
			end
		end
	end
	self:pose(self.now)
	self.was = table.clone(self.now)
	workspace:BulkMoveTo(self.list, self.now, Enum.BulkMoveMode.FireCFrameChanged)
	model.Parent = options.parent
	return self
end

-- Where all parts are now
function Fell.pose(self: any, out: { CFrame })
	local s, frame, bodies = self.s, self.frame, self.fall.b
	local at = {}
	for i, p in self.kit.parts do
		local id = if p.log and p.log > 0 then self.bodies[p.log] else p.body
		local place = at[id]
		if not place then
			local b = bodies[id + 1]
			place = frame * CFrame.new(b.x * s, b.y * s, b.z * s, b.qx, b.qy, b.qz, b.qw) * CFrame.new(-b.cx * s, -b.cy * s, -b.cz * s)
			at[id] = place
		end
		out[i] = place * CFrame.new(p.middle * s)
	end
end
function Fell.world(self: any, p: { number }): Vector3
	return self.frame * (Vector3.new(p[1], p[2], p[3]) * self.s)
end
local function flat(self, way: Vector3): { number } -- a direction over the ground, as the tree sees it
	local v = self.frame:VectorToObjectSpace(Vector3.new(way.X, 0, way.Z))
	v = if v.Magnitude > 0.01 then v.Unit else Vector3.xAxis
	return { v.X, v.Z }
end

-- A blow at the standing tree. from: where the axe comes from
function Fell.strike(self: any, from: Vector3)
	local f, way = self.fall, flat(self, from - self.frame.Position)
	local b, k = f.b[2], 0.5 + 0.35 * math.min(1, 1.4 / f.g.d.girth)
	f.calm, f.struck, self.awake, self.age = 0, f.time, true, 0
	b.wx -= way[2] * k
	b.wz += way[1] * k
	f:shake(1)
end

-- It goes over. dir: which way; a, b: the line its trunk comes to rest on, if someone else has chosen it
function Fell.fell(self: any, dir: Vector3, a: Vector3?, b: Vector3?)
	local f, way = self.fall, flat(self, dir)
	local cut, s = self.kit.cuts[1], self.s
	local function own(p: Vector3)
		local v = self.frame:PointToObjectSpace(p) / s
		return { v.X, v.Y, v.Z }
	end
	local out = dir * (f.g.radius(cut.y) * 1.2 * s) -- it lies beside its stump, not in it
	f.way = way
	f.lie = if a and b then { own(a + out), own(b + out) } else nil
	f:shake(1)
	f:fell(f.pieces[1], cut, { -way[1], -way[2] })
	self.awake, self.age = true, 0
end
-- Has the trunk come down?
function Fell.landed(self: any): boolean
	local f = self.fall
	return f.down and f.hinge == nil and f.time - f.fallen > 1 and math.abs(f.b[2].vy) < 3
end
-- A blow at the trunk that lies there
function Fell.jolt(self: any)
	local f = self.fall
	local b = f.b[2]
	b.vy += math.min(2.2, 3 * math.sqrt(b.im)) * 0.6
	f:shake(0.5)
	f.calm, self.awake, self.age = 0, true, 0
end
-- The trunk comes apart in logs
function Fell.split(self: any)
	local f, cuts = self.fall, self.kit.cuts
	f.hinge, f.lie = nil, nil
	for k = #cuts, 2, -1 do -- from the top down: each cut leaves the lower part what it was
		self.bodies[k] = #f.b
		f:split(f.pieces[1], cuts[k])
	end
	for k, id in self.bodies do
		local b, way = f.b[id + 1], (k - #self.bodies / 2 - 0.5) * 1.2
		b.vx, b.vy, b.vz = b.ax * way, 2 + 2 * f.r(), b.az * way
	end
	f.calm, self.awake, self.age, self.apart = 0, true, 0, true
end

local function happen(self)
	local f, litter, r = self.fall, self.litter, self.litter.r
	local design = f.g.d
	local size = 0.8 * design.leaf ^ 0.7 * (1 + 0.2 * design.style)
	self.size = size
	for _, e in f.events do
		local p = e.p
		if e.kind == "leaf" then
			litter:drop({ p[1] + (r() - 0.5) * 1.4, p[2] + (r() - 0.5) * 1.4, p[3] + (r() - 0.5) * 1.4 },
				{ e.v[1] * 0.45 + (r() - 0.5) * 5 * e.much, e.v[2] * 0.35 + (r() - 0.2) * 3 * e.much, e.v[3] * 0.45 + (r() - 0.5) * 5 * e.much }, 0, size, e.tone)
		elseif e.kind == "thud" then
			local big = if e.trunk then 1 else 0.35
			if e.much >= 0.12 then
				litter:gust(p, 3 + 7 * e.much * big, 13 * e.much * big)
				self.on("thud", self:world(p), e.much, e.trunk == true)
			end
		elseif e.kind ~= "chip" then
			self.on(e.kind, self:world(p), e.much, false)
		end
	end
	table.clear(f.events)
end

-- The loose leaves, one part for each
local function flutter(self, dt)
	local litter, loose = self.litter, self.loose
	local here = {}
	for _, o in litter.l do
		here[o] = true
	end
	for o, part in loose do
		if not here[o] then -- there are no more than LEAVES: a new one takes the part of one that is gone
			loose[o] = nil
			table.insert(self.spare, part)
		end
	end
	local moving = {}
	for _, o in litter.l do
		if o.rest and o.shown then
			continue
		end
		local part = loose[o] or table.remove(self.spare)
		if not part then
			part = self.kit.leaf:Clone()
			part.Size = Vector3.new(self.size, part.Size.Y, self.size) * self.s
			if self.skin then
				self.skin:Clone().Parent = part
			end
			part.Parent = self.model
		end
		loose[o] = part
		o.shown = o.rest
		moving[part] = o
	end
	if next(moving) then
		litter:step(dt, self.fall.time, WIND, self.fall)
		for part, o in moving do
			local up = Vector3.new(o.nx, o.ny, o.nz)
			local right = up:Cross(Vector3.new(math.cos(o.a), 0.13, math.sin(o.a)))
			right = if right.Magnitude > 0.01 then right.Unit else Vector3.xAxis
			part.CFrame = self.frame * CFrame.fromMatrix(Vector3.new(o.x, o.y, o.z) * self.s, right, up)
		end
	end
end

-- Call it for every frame that is drawn
function Fell.step(self: any, dt: number)
	dt = math.min(dt, 0.1)
	self.age += dt
	if self.awake then
		local f = self.fall
		self.late += dt
		while self.late >= STEP do
			self.late -= STEP
			self.was, self.now = self.now, self.was
			local going = f:step(STEP, WIND)
			happen(self)
			self:pose(self.now)
			if not going or self.age > LONGEST then
				self.awake, self.late = false, 0
				self.was = table.clone(self.now)
				break
			end
		end
		local part, between = self.late / STEP, table.create(#self.now)
		for i, at in self.now do
			between[i] = self.was[i]:Lerp(at, part)
		end
		workspace:BulkMoveTo(self.list, between, Enum.BulkMoveMode.FireCFrameChanged)
		for i, p in self.kit.parts do
			if p.keep and self.parts[i].Transparency < 1 and f.b[p.body + 1].left < p.keep then
				self.parts[i].Transparency = 1 -- these leaves are off
			end
		end
	end
	flutter(self, dt)
end

function Fell.fade(self: any, share: number)
	for _, part in self.model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Transparency = math.max(part.Transparency, share)
		end
	end
end
function Fell.destroy(self: any)
	self.model:Destroy()
end

return Fell
