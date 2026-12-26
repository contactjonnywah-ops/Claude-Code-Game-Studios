-- Model Intake: a prop, a building, a rock, a crop and a creature as Import 3D leaves them, next to finished ones.
-- Real turning, in every direction, in place of the stand-in's frames
V.__div = function(a, b) return a * (1 / b) end V.__eq = function(a, b) return math.abs(a.X - b.X) + math.abs(a.Y - b.Y) + math.abs(a.Z - b.Z) < 1e-6 end
local F = {} local function fr(p, r) return setmetatable({ Position = p, r = r }, F) end local ONE = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
local function turned(r, v) return vec(r[1] * v.X + r[2] * v.Y + r[3] * v.Z, r[4] * v.X + r[5] * v.Y + r[6] * v.Z, r[7] * v.X + r[8] * v.Y + r[9] * v.Z) end
local function times(a, b) local o = {} for i = 0, 2 do for k = 1, 3 do o[i * 3 + k] = a[i * 3 + 1] * b[k] + a[i * 3 + 2] * b[3 + k] + a[i * 3 + 3] * b[6 + k] end end return o end
F.__index = function(c, k) local r = c.r if k == "RightVector" then return vec(r[1], r[4], r[7]) elseif k == "UpVector" then return vec(r[2], r[5], r[8]) elseif k == "LookVector" then return vec(-r[3], -r[6], -r[9]) elseif k == "Rotation" then return fr(vec(0, 0, 0), r) end return F[k] end
F.__mul = function(a, b) if getmetatable(b) == V then return a.Position + turned(a.r, b) end return fr(a.Position + turned(a.r, b.Position), times(a.r, b.r)) end
function F.Inverse(c) local r = c.r local t = { r[1], r[4], r[7], r[2], r[5], r[8], r[3], r[6], r[9] } return fr(turned(t, c.Position) * -1, t) end
CFrame.new = function(x, y, z) return fr(if getmetatable(x) == V then x else vec(x or 0, y or 0, z or 0), ONE) end
CFrame.Angles = function(x, y) local a, b, s, o = math.cos(x), math.sin(x), math.sin(y), math.cos(y) return fr(vec(0, 0, 0), times({ 1, 0, 0, 0, a, -b, 0, b, a }, { o, 0, s, 0, 1, 0, -s, 0, o })) end
CFrame.lookAt = function(p, q) local d = q - p d = d * (1 / d.Magnitude) assert(math.abs(d.Y) < 1e-6) return fr(p, { -d.Z, 0, -d.X, 0, 1, 0, d.X, 0, -d.Z }) end
local function same(a, b) if a.Position ~= b.Position then return false end for i = 1, 9 do if math.abs(a.r[i] - b.r[i]) > 1e-6 then return false end end return true end
Color3.new = pack EVENTS.InputBegan = true

for k, v in { Anchored = false, TextureID = "", ColorMap = "", MaterialVariant = "", Reflectance = 0, Massless = false, CanTouch = true, CanQuery = true, CastShadow = true, DoubleSided = false, CollisionFidelity = "Default", RenderFidelity = "Automatic", Material = "Material.Plastic", PivotOffset = CFrame.new() } do START[k] = v end
function methods:IsA(n) local c = D[self].class return c == n or n == "BasePart" and PARTS[c] == true or n == "JointInstance" and c == "Motor6D" or n == "GuiObject" and GUI[c] == true end
function methods:FindFirstChildOfClass(n) for _, c in D[self].kids do if c.ClassName == n then return c end end return nil end
function methods:SetAttribute(k, v) local a = D[self].props.attributes or {} D[self].props.attributes = a a[k] = v end function methods:GetAttribute(k) local a = D[self].props.attributes return a and a[k] end
function methods:GetPivot() local p = if self:IsA("Model") then D[self].props.PrimaryPart or self:GetDescendants()[1] else self return p.CFrame * p.PivotOffset end
function methods:ScaleTo(k) D[self].props.scale = k for _, p in self:GetDescendants() do if p:IsA("BasePart") then p.Size, p.CFrame, p.PivotOffset = p.Size * k, fr(p.CFrame.Position * k, p.CFrame.r), fr(p.PivotOffset.Position * k, p.PivotOffset.r) end end end
for _, n in { "Clear", "AddPath" } do methods[n] = function(self, points) assert(self.ClassName == "WireframeHandleAdornment") if n == "Clear" then self.path = {} else self.path = points end end end
V.__unm = nil task.spawn = go services.ChangeHistoryService.OnUndo, services.ChangeHistoryService.OnRedo = signal(), signal()
local chosen = {} services.Selection = { SelectionChanged = signal(), Get = function() return chosen end } services.Selection.Set = function(_, l) chosen = l services.Selection.SelectionChanged:Fire() end
Content = { fromUri = function(id) return id end } local faces = 900 services.AssetService = { CreateEditableMeshAsync = function(_, id) assert(id:find("mesh")) if faces == 0 then error("not yours") end return { GetFaces = function() return table.create(faces, 1) end, Destroy = function() end } end }

local function text(o) local t = D[o].props.Text return if type(t) == "string" then t else "" end
local function panel(words) for _, o in widget:GetDescendants() do if text(o):find(words, 1, true) then return o end end return nil end
local function press(words) local hit for _, o in widget:GetDescendants() do if o.ClassName == "TextButton" and text(o):sub(1, #words) == words then hit = hit or o end end assert(hit, "no button " .. words).Activated:Fire() end
start() assert(panel("only works in your game's place") and not panel("Creature")) plugin.Unloading:Fire()
for _, o in widget:GetChildren() do o:Destroy() end cache, studio.ThemeChanged.list, button.Click.list, plugin.Unloading.list = {}, {}, {}, {}

local RS, SS = services.ReplicatedStorage, services.ServerStorage
local gc, ck = folder("GameCore", RS), folder("CreatureKit", RS) folder("TurnKit", RS) folder("Town", workspace) folder("Wilds", workspace) local data = folder("Data", gc)
module("Buildings", data, function() return { list = { { id = "field", name = "Field", kind = "field", w = 2, d = 2 }, { id = "well", name = "Well", kind = "well", w = 2, d = 2 }, { id = "nest", name = "Nest", w = 2, d = 2 } } } end)
module("MineNodes", data, function() return { rock = { name = "Rock" }, iron_vein = { name = "Iron Vein" } } end) module("Crops", data, function() return { wheat = { name = "Wheat" }, corn = { name = "Corn" } } end)
module("Species", folder("Data", ck), function() return { deer = { name = "Deer", body = "quadruped" }, ape = { name = "Ape", body = "biped" }, frog = { name = "Frog", body = "quadruped" }, lizard = { name = "Lizard", body = "quadruped" }, shark = { name = "Shark", body = "serpent" } } end)
local function mesh(name, parent, size, more) local p = thing("MeshPart", name, parent, vec(0, 0, 0), size) p.MeshId, p.TextureID = "mesh" .. name, "picture" .. name for k, v in more or {} do p[k] = v end return p end
local FINISHED = { Anchored = true, Material = "Material.Plaster", Color = { 1, 1, 1 }, CollisionFidelity = "Precise", CastShadow = true, RenderFidelity = "Performance" }
local town, assets = folder("TownModels", SS), folder("GameAssets", RS) local buildings, nodes, crops, creatures = folder("Buildings", assets), folder("Nodes", assets), folder("Crops", assets), folder("CreatureParts", assets)
mesh("town_bank", town, vec(33, 37, 30), FINISHED) mesh("town_inn", town, vec(35, 42, 30), FINISHED) mesh("odd", town, vec(1, 1, 1), { CollisionFidelity = "Box", MaterialVariant = "Bark" })
local function holder(name, parent, size, more) local m = make("Model") m.Name = name m.PrimaryPart = mesh(name, m, size, more) m.Parent = parent return m end
holder("field", buildings, vec(8, 1, 8), { Anchored = true, CanTouch = false }):SetAttribute("CropLift", 0.4) holder("rock", nodes, vec(6, 4, 6), { Anchored = true, Material = "Material.Slate" }) mesh("corn", crops, vec(2, 4, 2), { Anchored = true, CanCollide = false, CanQuery = false })
local BACK = CFrame.Angles(0, math.pi)
local function beast(name, parent, high, half) local m = make("Model") m.Name = name local root = thing("Part", "RootPart", m, vec(0, 0, 0), vec(1, 1, 1)) mesh(name .. "_skin", m, vec(2, high, 5)) mesh(name .. "_eyes", m, vec(0.5, 0.5, 0.5), { TextureID = "picture" .. name .. "_skin" }) local at = root for _, b in { "Root", "Hips", "Spine", "Chest", "Neck", "Head" } do local bone = make("Bone") bone.Name = b bone.WorldCFrame = if half then CFrame.new() else BACK bone.Parent = at at = bone end m.Parent = parent return m end
for _, p in beast("frog", creatures, 4):GetChildren() do p.CanQuery = false p.Anchored = true end mesh("deer_body", creatures, vec(2, 4, 5)) local coat = make("SurfaceAppearance") coat.Name, coat.ColorMap, coat.Roughness, coat.Parent = "deer_paint", "pictureDeer", 0.8, creatures
start() widget.Enabled = true assert(#undo.done == 0)

local arrow for _, o in services.CoreGui:GetDescendants() do if o.ClassName == "WireframeHandleAdornment" then arrow = o end end
local function import(o) o.Parent = workspace services.Selection:Set({ o }) return o end
-- What a finished one has, property by property
local function like(made, other) for _, k in { "Anchored", "Material", "MaterialVariant", "CanCollide", "CanTouch", "CanQuery", "CastShadow", "CollisionFidelity", "RenderFidelity", "DoubleSided" } do assert(made[k] == other[k], `{made.Name}: {k} is {made[k]}, not {other[k]}`) end assert(made.Color[1] == 1 and made.Color[3] == 1) end
local function foot(p, want) assert(same(p.CFrame * p.PivotOffset, CFrame.new()) , "its pivot is at 0, 0, 0, facing the front") assert(math.abs(p.CFrame.Position.Y - p.Size.Y / 2) < 1e-6 and (p.Size - want).Magnitude < 0.01, `{p.Size.X}, {p.Size.Y}, {p.Size.Z}`) end

-- A prop: its name chooses it, the arrow shows the front, one click
assert(panel("Town bakery") and not panel("Town bank")) press("Show the 3") assert(panel("Town bank")) press("Hide those")
local loose = make("Model") loose.Name = "Town Bakery" local m = mesh("Mesh_0", loose, vec(3.7, 3.2, 3), { CFrame = CFrame.new(50, 9, 20), TextureID = "", CollisionFidelity = "Default" }) local skin = make("SurfaceAppearance") skin.ColorMap = "pictureBakery" skin.Parent = m
import(loose) assert(panel("Its name says it is Town bakery") and panel("Prepare Town bakery") and panel("900 triangles") and panel("Good: It will be 37 wide, 32 high, 30 deep"), "looked at") assert(not panel("Stops it") and #undo.done == 0 and #town:GetChildren() == 3)
press("Prepare Town bakery") local made = town.town_bakery assert(#undo.done == 1 and undo.done[1]:find("Commit") and loose.Parent == nil and panel("Done: ServerStorage.TownModels.town_bakery"))
like(made, town.town_bank) foot(made, vec(37, 32, 30)) assert(made.TextureID == "pictureBakery" and #made:GetChildren() == 0 and made.PivotOffset.LookVector == vec(0, 0, 1), "its back was to the front") assert(chosen[1] == made and not panel("Prepare "))
-- A quarter turn, no resizing, and the old one kept
local again = import(mesh("town_bakery", workspace, vec(30, 32, 37))) assert(panel("Its shape is different") and panel("Copies already standing")) local tip = arrow.path[2] assert(tip.Z > 18 and math.abs(tip.X) < 1e-6) press("Turn the arrow") tip = arrow.path[2] assert(math.abs(tip.Z) < 1e-6 and math.abs(tip.X) > 15 and not panel("Its shape is different")) local sign = math.sign(tip.X)
press("Make it the expected size: On") press("Prepare Town bakery") assert(town.town_bakery ~= made and panel("Done") and made.Name == "town_bakery 2026-12-27" and made.Parent == SS.WildboundTools.Replaced and panel('kept as "town_bakery 2026-12-27"')) made = town.town_bakery local v = made.PivotOffset.LookVector assert(same(made.CFrame * made.PivotOffset, CFrame.new()), "pivot") assert(v == vec(sign, 0, 0) and #town:GetChildren() == 4, `{v.X} {v.Z} {sign} {#town:GetChildren()}`)
-- What stops it
local two = make("Model") two.Name = "town_inn" mesh("a", two, vec(3, 3, 3), { TextureID = "" }) mesh("b", two, vec(3, 3, 3)) import(two) assert(panel("Stops it: It has 2 pieces") and panel("Stops it: 1 of its 2 pieces have no picture") and not panel("Prepare "))
import(thing("Part", "town_inn", nil, vec(0, 0, 0))) assert(panel("Select the imported model itself")) mesh("shop", workspace.Town, vec(3, 3, 3)) services.Selection:Set({ workspace.Town.shop }) assert(not panel("Prepare ")) services.Selection:Set({ two }) services.Selection:Set({ workspace.Town.shop }) assert(panel("part of the game's world (Town)")) services.Selection:Set({ two }) services.Selection:Set({ town.town_bank }) assert(panel("put in Workspace")) services.Selection:Set({ two, two }) assert(not panel("Stops it"))
faces = 20000 import(mesh("town_inn", nil, vec(35, 42, 30), { MeshId = "mesh big" })) assert(panel("20000 triangles is heavy. About 55")) faces = 0 import(mesh("town_inn", nil, vec(35, 42, 30), { MeshId = "mesh theirs" })) assert(panel("wouldn't count")) faces = 900
-- A building of two pieces, and a field with its soil
two = make("Model") two.Name = "well" mesh("a", two, vec(3, 6, 4), { CFrame = CFrame.new(10, 3, 5) }) mesh("b", two, vec(3, 3.5, 4), { CFrame = CFrame.new(13, 1.75, 5) }) import(two) assert(panel("Planned: 6 wide, 7 high, 5 deep")) press("Prepare Well") local w = buildings.well assert(w:GetAttribute("Height") == 7 and w:GetAttribute("CropLift") == nil and w.PrimaryPart == w.a and #w:GetChildren() == 2) like(w.b, buildings.field.field) assert(same(w:GetPivot(), CFrame.new()) and math.abs(w.a.CFrame.Position.X - 1.75) < 1e-6 and math.abs(w.b.CFrame.Position.X + 1.75) < 1e-6 and math.abs(w.b.CFrame.Position.Y - 1.75 * 7 / 6) < 1e-6, "turned round together, on its foot")
import(holder("field", nil, vec(12, 1, 8))) assert(panel("Like the present one: 8 wide") and panel("0.4 studs higher")) press("Make it the expected size: On") assert(panel("sticks out of its place on the grid, which is 8 by 8")) press("Prepare Field") assert(buildings.field:GetAttribute("CropLift") == 0.4 and buildings.field:GetAttribute("Height") == 1)
-- A rock chosen by hand, a crop, and a crop lying down
import(holder("Export_7", nil, vec(5, 4, 5))) assert(not panel("Prepare ")) press("Rock to mine") press("Iron Vein") assert(panel("no planned size")) press("Prepare Iron Vein") assert(nodes.iron_vein.PrimaryPart.Material == "Material.Slate") foot(nodes.iron_vein.PrimaryPart, vec(5, 4, 5))
import(mesh("wheat", nil, vec(0.5, 1.5, 0.5), { CFrame = CFrame.Angles(math.pi / 2, 0) })) assert(panel("Stops it: It lies on its side")) import(mesh("wheat", nil, vec(0.5, 1.5, 0.5))) press("Prepare Wheat") like(crops.wheat, crops.corn) foot(crops.wheat, vec(1, 3, 1))
-- A creature: live the moment it is there, so it goes last
local b = beast("lizard", nil, 8) for _, n in { "AnimationController", "Folder" } do local o = make(n) o.Name = if n == "Folder" then "InitialPoses" else n o.Parent = b end local joint = make("Motor6D") joint.Name = "J" joint.Parent = b.lizard_skin
import(b) assert(panel("Its main bones are there") and panel("Like a usual quadruped: 2 wide, 4 high, 5 deep") and panel("Look at this: It will be 2 wide, 8 high") and not panel("Turn the arrow") and panel("uses it from that moment")) assert(arrow.path[2].Z < -2, "a creature's front is told by its Root bone") press("Make it the expected size: Off")
local order = {} local put = I.__newindex I.__newindex = function(o, k, v) if k == "Parent" and v == creatures then table.insert(order, o.Name) end put(o, k, v) end press("Prepare Lizard") I.__newindex = put
local l = creatures.lizard assert(order[1] == "lizard_paint" and order[2] == "lizard" and #order == 2) assert(l.ClassName == "Model" and D[l].props.scale == nil and #l:GetChildren() == 3 and l.RootPart.Root.Hips and l.lizard_skin.Size.Y == 4 and not l:FindFirstChild("J", true)) like(l.lizard_skin, setmetatable({ CanCollide = false, CanTouch = false }, { __index = creatures.frog.frog_skin }))
assert(creatures.lizard_paint.ColorMap == "picturelizard_skin" and creatures.lizard_paint.Roughness == 0.8 and creatures.deer_paint.ColorMap == "pictureDeer")
import(beast("shark", nil, 4, true)) assert(panel("no shared skeleton for serpents") and arrow.path[2].Z > 2) import(mesh("ape", nil, vec(2, 4, 2))) assert(panel("Stops it: It has no RootPart")) import(beast("deer", nil, 4)) assert(panel("Its old loose pieces stay")) press("Prepare Deer") assert(creatures.deer and creatures.deer_body and creatures.deer_paint.ColorMap == "picturedeer_skin" and SS.WildboundTools.Replaced["deer_paint 2026-12-27"])
-- Undo, Play, and leaving
services.ChangeHistoryService.OnUndo:Fire() assert(panel("so I looked again")) import(mesh("town_inn", nil, vec(35, 42, 30))) editing = false press("Prepare Town inn") assert(panel("Nothing was changed. Stop the game first") and workspace:FindFirstChild("town_inn")) editing = true theme = "light" studio.ThemeChanged:Fire()
widget.Enabled = false assert(#arrow.path == 0) plugin.Unloading:Fire() assert(#services.CoreGui:GetChildren() == 0) return `{#undo.done} models prepared`
