-- A small stand-in for Roblox Studio, for test.mjs: instances, a plugin window, scripts to edit, and land described by LAND.
local clock, waiting, editing, settingsKept, scriptsById = 0, {}, true, {}, {}
local os = { clock = function() clock += 0.0005 return clock end, date = function(how) return if how == "%Y-%m-%d" then "2026-12-27" else "2026-12-27 14:05" end }
local function go(f, ...) local t = coroutine.create(f) local ok, why = coroutine.resume(t, ...) assert(ok, why) end
local task = { wait = function() table.insert(waiting, coroutine.running()) coroutine.yield() end }
local function tick(most) local n = 0 while #waiting > 0 and n < (most or 1e9) do n += 1 local now = waiting waiting = {} for _, t in now do local ok, why = coroutine.resume(t) assert(ok, why) end end end
local function signal() local s = { list = {} } function s:Connect(f) table.insert(self.list, f) return { Disconnect = function() end } end function s:Fire(...) for _, f in self.list do go(f, ...) end end return s end

local V = {} V.__index = function(v, k) if k == "Magnitude" then return math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) end return nil end
local function vec(x, y, z) return setmetatable({ X = x, Y = y, Z = z }, V) end
V.__add = function(a, b) return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end V.__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V.__mul = function(a, b) if type(a) == "number" then a, b = b, a end return vec(a.X * b, a.Y * b, a.Z * b) end
local Vector3 = { new = function(x, y, z) assert(x == x and y == y and z == z, "not a number") return vec(x or 0, y or 0, z or 0) end }
local C = {} -- a frame that can only turn about Y
C.__index = function(c, k) local s, o = math.sin(c.a), math.cos(c.a) if k == "UpVector" then return vec(0, 1, 0) elseif k == "RightVector" then return vec(o, 0, -s) elseif k == "LookVector" then return c.look or vec(-s, 0, -o) end return nil end
local function frame(p, a, look) return setmetatable({ Position = p, a = a or 0, look = look }, C) end
C.__mul = function(c, b) local s, o, isV = math.sin(c.a), math.cos(c.a), getmetatable(b) == V local p = if isV then b else b.Position local q = vec(c.Position.X + p.X * o + p.Z * s, c.Position.Y + p.Y, c.Position.Z - p.X * s + p.Z * o) return if isV then q else frame(q, c.a + b.a) end
local CFrame = { new = function(x, y, z) return frame(if getmetatable(x) == V then x else vec(x or 0, y or 0, z or 0)) end, lookAt = function(a, b) local d = b - a return frame(a, 0, d * (1 / d.Magnitude)) end }
local Region3 = { new = function(a, b) return { a = a, b = b } end }
local function pack(...) return { ... } end
local Vector2 = { new = pack }
local UDim2, UDim, DockWidgetPluginGuiInfo, Color3 = { new = pack, fromScale = pack, fromOffset = pack }, { new = pack }, { new = pack }, { fromRGB = pack }
local Enum = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, n) return k .. "." .. n end }) end })
local RaycastParams, OverlapParams = { new = function() return {} end }, { new = function() return {} end }

local I, D, methods = {}, setmetatable({}, { __mode = "k" }), {}
local GUI = { Frame = true, TextLabel = true, TextButton = true, ScrollingFrame = true, TextBox = true }
local PARTS = { Part = true, MeshPart = true }
local EVENTS = { Activated = true, Click = true }
local START = { Enabled = false, Transparency = 0, CanCollide = true, Visible = true, Source = "" }
local function make(class) local o = setmetatable({}, I) D[o] = { class = class, name = class, kids = {}, props = {}, events = {} } return o end
I.__index = function(o, k)
	local d = D[o] if k == "Name" then return d.name elseif k == "ClassName" then return d.class elseif k == "Parent" then return d.parent elseif methods[k] then return methods[k] end
	if EVENTS[k] then d.events[k] = d.events[k] or signal() return d.events[k] end if k == "Position" and PARTS[d.class] then return d.props.CFrame.Position end
	if d.props[k] ~= nil then return d.props[k] end for _, c in d.kids do if D[c].name == k then return c end end
	if START[k] ~= nil then return START[k] end error(`{k} is not a valid member of {d.class} "{d.name}"`, 0)
end
I.__newindex = function(o, k, v) local d = D[o] assert(not d.dead, "changed after Destroy")
	if k == "Name" then d.name = v elseif k == "Parent" then if d.parent then local l = D[d.parent].kids table.remove(l, table.find(l, o)) end d.parent = v if v then table.insert(D[v].kids, o) end else d.props[k] = v if d.events[k .. "Changed"] then d.events[k .. "Changed"]:Fire() end end end
function methods:GetChildren() return table.clone(D[self].kids) end
function methods:GetDescendants() local out = {} local function walk(o) for _, c in D[o].kids do table.insert(out, c) walk(c) end end walk(self) return out end
function methods:IsA(n) local c = D[self].class return c == n or n == "BasePart" and PARTS[c] == true or n == "GuiObject" and GUI[c] == true end
function methods:FindFirstChild(n, deep) for _, c in if deep then self:GetDescendants() else D[self].kids do if D[c].name == n then return c end end return nil end
function methods:WaitForChild(n) return assert(self:FindFirstChild(n), n) end
function methods:GetFullName() return if self.Parent and self.Parent.ClassName ~= "DataModel" then self.Parent:GetFullName() .. "." .. self.Name else self.Name end
function methods:GetPropertyChangedSignal(k) local d = D[self] d.events[k .. "Changed"] = d.events[k .. "Changed"] or signal() return d.events[k .. "Changed"] end
function methods:Destroy() for _, c in self:GetChildren() do c:Destroy() end self.Parent = nil D[self].dead = true end
function methods:Clone() local d = D[self] local o = make(d.class) D[o].name, D[o].props, D[o].from = d.name, table.clone(d.props), d.from or self for _, c in d.kids do c:Clone().Parent = o end return o end
function methods:GetPivot() return D[self].props.Pivot or D[self].props.CFrame end
function methods:GetBoundingBox() local p = self:GetDescendants()[1] return p.CFrame, p.Size end
function methods:SetActive() end
local Instance = { new = function(class) return make(class) end }

local game, services = make("DataModel"), {}
for _, n in { "ReplicatedStorage", "ServerStorage", "Workspace", "CoreGui", "MaterialService" } do services[n] = make(n) services[n].Parent = game end
local workspace, undo = services.Workspace, { open = nil, done = {} }
services.RunService = { IsRunning = function() return false end, IsEdit = function() return editing end }
services.ChangeHistoryService = { TryBeginRecording = function(_, n) if undo.open then return nil end undo.open = n return n end, FinishRecording = function(_, id, how) assert(id == undo.open) undo.open = nil table.insert(undo.done, how) end }
services.ScriptEditorService = { GetEditorSource = function(_, s) return s.Source end, UpdateSourceAsync = function(_, s, f) local new = f(s.Source) if new then s.Source = (services.garble or function(t) return t end)(new) end end }
function methods:GetService(n) return assert(services[n], n) end

-- The land. LAND.height(x, z), LAND.slot(x, z), LAND.water(x, z) or nil; LAND.tunnel(x, y, z): dug out under the surface
local LAND = { height = function() return 20 end, slot = function() return 23 end, water = function() return nil end, tunnel = function() return false end }
local terrain, unset = make("Terrain"), {} terrain.Parent = workspace
function methods:GetMaterialSlot(n) assert(self == terrain) if unset[n] then return nil end return "Enum", if n % 2 == 0 then "Picture" .. n else "", nil end
for n = 2, 62, 2 do local v = make("MaterialVariant") v.Name = "Picture" .. n v.Parent = services.MaterialService end
local reads = 0
function methods:ReadVoxelChannels(r, size, names)
	assert(self == terrain and size == 4 and #names == 2) reads += 1
	for _, e in { r.a, r.b } do assert(e.X % 4 == 0 and e.Y % 4 == 0 and e.Z % 4 == 0, "not on the grid") end
	local S, L = {}, {}
	for a = 1, (r.b.X - r.a.X) / 4 do S[a], L[a] = {}, {}
		for y = 1, (r.b.Y - r.a.Y) / 4 do S[a][y], L[a][y] = {}, {} end
		for c = 1, (r.b.Z - r.a.Z) / 4 do local x, z = r.a.X + a * 4 - 2, r.a.Z + c * 4 - 2 local h, slot, w = LAND.height(x, z), LAND.slot(x, z), LAND.water(x, z)
			for y = 1, (r.b.Y - r.a.Y) / 4 do local bottom = r.a.Y + y * 4 - 4 local solid = bottom < h - 2 S[a][y][c] = if solid then slot else 0 L[a][y][c] = if not solid and w and bottom < w then 1 else 0 end end end
	return { SolidMaterialIndex = S, LiquidOccupancy = L, Size = r }
end
local function bounds(p) local c, s = p.CFrame, p.Size local u, r, l = c.UpVector, c.RightVector, c.LookVector return c.Position, vec(math.abs(r.X) * s.X + math.abs(l.X) * s.Z, s.Y, math.abs(r.Z) * s.X + math.abs(l.Z) * s.Z) * 0.5 end
local function parts(params) local out = {} for _, p in workspace:GetDescendants() do if PARTS[p.ClassName] then local skip, q = false, p while q do skip = skip or table.find(params.FilterDescendantsInstances, q) ~= nil q = q.Parent end if not skip then table.insert(out, p) end end end return out end
function methods:Raycast(from, d, params)
	local list = params.FilterDescendantsInstances local include = params.FilterType == "RaycastFilterType.Include"
	if d.X == 0 and d.Z == 0 then assert(include and list[1] == terrain) local h = LAND.height(from.X, from.Z) local w = not params.IgnoreWater and LAND.water(from.X, from.Z)
		if not h or from.Y < h then return nil end if w and w > h then h = w end if from.Y + d.Y > h then return nil end return { Position = vec(from.X, h, from.Z), Material = if w == h then "Material.Water" else "Material.Grass" } end
	local long, others = d.Magnitude, if include then {} else parts(params)
	for t = 0, long, 1 do local p = from + d * (t / long) local h = LAND.height(p.X, p.Z)
		if h and p.Y < h and not LAND.tunnel(p.X, p.Y, p.Z) then return { Position = p } end
		for _, o in others do local c, s = bounds(o) if o.CanCollide and math.abs(p.X - c.X) < s.X and math.abs(p.Y - c.Y) < s.Y and math.abs(p.Z - c.Z) < s.Z then return { Position = p } end end end
	return nil
end
function methods:GetPartBoundsInBox(c, size, params) local out, q, s = {}, bounds({ CFrame = c, Size = size }) for _, o in parts(params) do local p, t = bounds(o) if math.abs(p.X - q.X) < t.X + s.X and math.abs(p.Y - q.Y) < t.Y + s.Y and math.abs(p.Z - q.Z) < t.Z + s.Z then table.insert(out, o) end end return out end
function methods:GetPartBoundsInRadius(at, r, params) return self:GetPartBoundsInBox(CFrame.new(at), vec(r * 2, r * 2, r * 2), params) end
local camera = make("Camera") camera.CFrame = CFrame.new(0, 100, 0) camera.Parent = workspace workspace.CurrentCamera = camera

local widget, button, theme = make("DockWidgetPluginGui"), make("PluginToolbarButton"), "dark"
local plugin = { Unloading = signal(), CreateToolbar = function(_, n) assert(n == "Wildbound") return { CreateButton = function() return button end } end, CreateDockWidgetPluginGuiAsync = function() return widget end,
	GetSetting = function(_, k) return settingsKept[k] end, SetSetting = function(_, k, v) settingsKept[k] = v end }
local studio = { ThemeChanged = signal(), Theme = { GetColor = function(_, c) assert(c) return theme .. c end } } local function settings() return { Studio = studio } end

local loaders, cache = {}, {}
local function require(m) assert(m.ClassName == "ModuleScript", "not a module") if cache[m] == nil then local f = m.Parent and loaders[m.Parent.Name .. "/" .. m.Name] or loaders[D[m].from and D[m].from.Name or m.Name] cache[m] = f(m) end return cache[m] end
local function thing(class, name, parent, at, size, more) local o = make(class) o.Name = name if class ~= "Folder" then o.CFrame = CFrame.new(at) o.Size = size or vec(4, 4, 4) for k, v in more or {} do o[k] = v end end o.Parent = parent return o end
local function folder(name, parent) return thing("Folder", name, parent) end
local function module(name, parent, f) local o = make("ModuleScript") o.Name = name o.Parent = parent loaders[name] = f return o end
