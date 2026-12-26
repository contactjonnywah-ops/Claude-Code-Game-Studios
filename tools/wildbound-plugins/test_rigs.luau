-- Creatures in the stand-in, on top of test_light.luau and test_frames.luau: bones, scaling, the kit (KITCODE) as modules, and a few real models
local now = 0 os.clock = function() return now end
for k, v in { Archivable = true, Massless = false, CanTouch = true, CanQuery = true, CastShadow = true, PivotOffset = CFrame.new(), Scale = 1, Transform = CFrame.new(), Anchored = false, lines = 0 } do START[k] = v end PARTS.Part = true CFrame.identity = CFrame.new() Vector3.zero = vec(0, 0, 0)
local function euler(x, y, z) local cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z) return CFrame.fromMatrix(vec(0, 0, 0), vec(cy * cz + sy * sx * sz, cx * sz, cy * sx * sz - sy * cz), vec(sy * sx * cz - cy * sz, cx * cz, sy * sz + cy * sx * cz), vec(sy * cx, -sx, cy * cx)) end
CFrame.fromEulerAnglesYXZ = euler CFrame.Angles = function(x, y, z) return euler(x, 0, 0) * euler(0, y, 0) * euler(0, 0, z) end
-- Bones: a frame seen from what holds them
local read_, write_ = I.__index, I.__newindex
local function world(b) local p = b.Parent return (if p.ClassName == "Bone" then world(p) else p.CFrame) * b.CFrame end
local function moved(b) local p = b.Parent return (if p.ClassName == "Bone" then moved(p) else p.CFrame) * b.CFrame * b.Transform end
I.__index = function(o, k) if D[o].class == "Bone" then if k == "Position" then return D[o].props.CFrame.Position elseif k == "WorldCFrame" then return world(o) elseif k == "TransformedWorldCFrame" then return moved(o) end end return read_(o, k) end
I.__newindex = function(o, k, v) if D[o].class == "Bone" and k == "Position" then k, v = "CFrame", CFrame.new(v) end write_(o, k, v) end
function methods:GetPivot() local p = D[self].props.PrimaryPart return if p then p.CFrame * p.PivotOffset else D[self].props.Pivot or CFrame.new() end
function methods:PivotTo(c) local was = self:GetPivot() for _, p in self:GetDescendants() do if PARTS[p.ClassName] then p.CFrame = c * was:ToObjectSpace(p.CFrame) end end if not D[self].props.PrimaryPart then self.Pivot = c end end
function methods:GetScale() return self.Scale end function methods:ScaleTo(k) local by, at = k / self.Scale, self:GetPivot().Position for _, p in self:GetDescendants() do if PARTS[p.ClassName] then p.Size = p.Size * by p.CFrame = p.CFrame + (p.CFrame.Position - at) * (by - 1) elseif p.ClassName == "Bone" then p.CFrame = p.CFrame + p.CFrame.Position * (by - 1) end end self.Scale = k end
function methods:GetExtentsSize() local low, high = vec(1e9, 1e9, 1e9), vec(-1e9, -1e9, -1e9) for _, p in self:GetDescendants() do if PARTS[p.ClassName] then local c, s = bounds(p) low = vec(math.min(low.X, c.X - s.X), math.min(low.Y, c.Y - s.Y), math.min(low.Z, c.Z - s.Z)) high = vec(math.max(high.X, c.X + s.X), math.max(high.Y, c.Y + s.Y), math.max(high.Z, c.Z + s.Z)) end end return high - low end
function methods:FindFirstAncestorWhichIsA() return nil end EVENTS.DescendantAdded, EVENTS.DescendantRemoving = true, true
local heard = {} function methods:GetAttributeChangedSignal(k) heard[self] = heard[self] or signal() return heard[self] end local set_ = methods.SetAttribute function methods:SetAttribute(k, v) set_(self, k, v) if heard[self] then heard[self]:Fire() end end
local tagged, added = {}, signal() services.CollectionService = { AddTag = function(_, o) tagged[o] = true end, RemoveTag = function(_, o) tagged[o] = nil end, GetTagged = function() local out = {} for o in tagged do table.insert(out, o) end return out end, GetInstanceAddedSignal = function() return added end, GetInstanceRemovedSignal = function() return signal() end }
services.Players = { LocalPlayer = {} } services.RunService.PreRender = signal()
for _, n in { "Clear", "AddPath", "AddLine" } do methods[n] = function(self) assert(self.ClassName == "WireframeHandleAdornment") self.lines = if n == "Clear" then 0 else self.lines + 1 end end
local mouse, active = { Button1Down = signal(), Button1Up = signal(), Move = signal() }, 0 plugin.GetMouse = function() return mouse end plugin.Activate = function() active += 1 end plugin.Deactivation = signal() plugin.Deactivate = function() active -= 1 plugin.Deactivation:Fire() end
local function kitWorld()
	folder("GameCore", services.ReplicatedStorage) folder("TurnKit", services.ReplicatedStorage) folder("Town", workspace) folder("Wilds", workspace) local ck = folder("CreatureKit", services.ReplicatedStorage) local dirs = { Data = folder("Data", ck), Engine = folder("Engine", ck) }
	for path, f in KITCODE do local dir, name = path:match("^(%a+)/(%a+)$") module(name or path, if dir then dirs[dir] else ck, f) end
	return ck, dirs
end
local function realModels(ck, dirs)
	local parts = folder("CreatureParts", folder("GameAssets", services.ReplicatedStorage)) local Skeleton = require(ck.Skeleton) local kitSpecies = require(dirs.Data.Species)
	local function give(holder, body) local b, made = Skeleton.bones(body), {} for _, name in b.order do local at, p = b.at[name], b.parent[name] local from = if p then b.at[p] else { 0, 0, 0 } local bone = make("Bone") bone.Name = name bone.CFrame = CFrame.new(-(at[1] - from[1]), at[2] - from[2], -(at[3] - from[3])) bone.Parent = if p then made[p] else holder made[name] = bone end end
	for id, body in { raptor = "biped", eagle = "avian" } do local m = make("Model") m.Name, m.Parent = id, parts local r = thing("Part", "RootPart", m, vec(5, 1, 3), vec(1, 1, 1)) give(r, body) thing("MeshPart", id .. "_mesh", m, vec(5, 3, 3), vec(3, 6, 8)) end
	for _, id in { "wolf", "deer" } do for _, slot in { "body", "head", "horns", "tail", "frontL", "frontR", "hindL", "hindR" } do if id == "deer" or slot ~= "horns" then local m = thing("MeshPart", `{id}_{slot}`, parts, vec(2, 2, 2), vec(1, 2, 3)) give(m, "quadruped") end end local p = make("SurfaceAppearance") p.Name, p.Parent = id .. "_paint", parts end do local p = make("SurfaceAppearance") p.Name, p.Parent = "wolf_pale", parts end
	return parts, Skeleton, kitSpecies
end
