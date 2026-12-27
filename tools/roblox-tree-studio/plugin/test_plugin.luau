-- What the stand-in for Studio in ../../wildbound-plugins/test_studio.luau lacks for Tree Studio: frames that turn any way, meshes, pictures and uploads
math.randomseed(1) os.clock = function() clock += 0.01 return clock end
local uploaded, meshes, images, delayed = {}, 0, 0, {}
for k, v in { Anchored = false, CanTouch = true, CanQuery = true, CastShadow = true, LocalTransparencyModifier = 0, Color = "white", Material = "", MaterialVariant = "", TextureID = "", TextureContent = "none", Archivable = true } do START[k] = v end
for _, n in { "FocusLost", "InputBegan", "InputChanged", "InputEnded" } do EVENTS[n] = true end Vector2.zero = pack(0, 0)
local index = V.__index V.__index = function(v, k)
	if k == "Unit" then return v * (1 / v.Magnitude) elseif k == "Cross" then return function(a, b) return vec(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end elseif k == "Lerp" then return function(a, b, t) return a + (b - a) * t end end return index(v, k) end
V.__unm = function(a) return a * -1 end V.__div = function(a, b) return a * (1 / b) end local times = V.__mul V.__mul = function(a, b) if getmetatable(a) == V and getmetatable(b) == V then return vec(a.X * b.X, a.Y * b.Y, a.Z * b.Z) end return times(a, b) end
V.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
Vector3.zero, Vector3.one, Vector3.xAxis, Vector3.yAxis = vec(0, 0, 0), vec(1, 1, 1), vec(1, 0, 0), vec(0, 1, 0)
local F = {} -- r, u, b: the three directions of a frame
local function full(p, r, u, b) return setmetatable({ Position = p, r = r, u = u, b = b, X = p.X, Y = p.Y, Z = p.Z }, F) end
local function turn(c, v) return c.r * v.X + c.u * v.Y + c.b * v.Z end local function dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end local function into(c, v) return vec(dot(c.r, v), dot(c.u, v), dot(c.b, v)) end
F.__mul = function(c, o) if getmetatable(o) == V then return c.Position + turn(c, o) end return full(c.Position + turn(c, o.Position), turn(c, o.r), turn(c, o.u), turn(c, o.b)) end
F.__index = function(_, k)
	if k == "UpVector" then return function() end end
	return ({ PointToObjectSpace = function(c, p) return into(c, p - c.Position) end, VectorToObjectSpace = into, ToObjectSpace = function(c, o) return full(into(c, o.Position - c.Position), into(c, o.r), into(c, o.u), into(c, o.b)) end,
		Lerp = function(a, b, t) return full(a.Position + (b.Position - a.Position) * t, a.r + (b.r - a.r) * t, a.u + (b.u - a.u) * t, a.b + (b.b - a.b) * t) end })[k] end
CFrame = { new = function(x, y, z, a, b, c, d)
	if getmetatable(x) == V then x, y, z = x.X, x.Y, x.Z end x, y, z = x or 0, y or 0, z or 0 assert(x == x and y == y and z == z) if not d then return full(vec(x, y, z), vec(1, 0, 0), vec(0, 1, 0), vec(0, 0, 1)) end
	assert(math.abs(a * a + b * b + c * c + d * d - 1) < 0.01, "not a turn")
	return full(vec(x, y, z), vec(1 - 2 * (b * b + c * c), 2 * (a * b + c * d), 2 * (a * c - b * d)), vec(2 * (a * b - c * d), 1 - 2 * (a * a + c * c), 2 * (b * c + a * d)), vec(2 * (a * c + b * d), 2 * (b * c - a * d), 1 - 2 * (a * a + b * b))) end,
	fromMatrix = function(p, r, u) return full(p, r, u, r:Cross(u)) end, lookAt = function(a, b) local z = (a - b).Unit local r = Vector3.yAxis:Cross(z).Unit return full(a, r, z:Cross(r), z) end }
local function colour(r, g, b) return { ToHSV = function() local v = math.max(r, g, b) local c = v - math.min(r, g, b) local h = if c == 0 then 0 elseif v == r then (g - b) / c % 6 elseif v == g then (b - r) / c + 2 else (r - g) / c + 4 return h / 6, if v == 0 then 0 else c / v, v end, r = r, g = g, b = b, R = r, G = g, B = b, ToHex = function() return string.format("%02x%02x%02x", math.round(r * 255), math.round(g * 255), math.round(b * 255)) end } end
Color3.new = function(r, g, b) return colour(r or 0, g or 0, b or 0) end Color3.fromRGB = function(r, g, b) return colour(r / 255, g / 255, b / 255) end
Color3.fromHex = function(h) local a, b, c = string.match(h, "^#?(%x%x)(%x%x)(%x%x)$") assert(a, h) return Color3.fromRGB(tonumber(a, 16), tonumber(b, 16), tonumber(c, 16)) end
local Content = { fromObject = function(o) assert(not o.gone) return { object = o } end, fromUri = function(u) return { uri = u } end }
services.AssetService = {
	CreateEditableMesh = function() meshes += 1 local n, m = 0, { kind = "mesh", corners = 0, faces = 0, low = vec(9, 9, 9), high = vec(-9, -9, -9) } local function add() n += 1 return n end
		function m:AddVertex(p) assert(p.X == p.X and p.Magnitude < 90, "corner") m.corners += 1 local a, b = m.low, m.high m.low, m.high = vec(math.min(a.X, p.X), math.min(a.Y, p.Y), math.min(a.Z, p.Z)), vec(math.max(b.X, p.X), math.max(b.Y, p.Y), math.max(b.Z, p.Z)) return add() end
		function m:AddNormal(p) assert(p.Magnitude > 0.5, "normal") return add() end function m:AddUV(p) assert(p[1] == p[1] and p[2] == p[2]) return add() end function m:AddColor(c, a) assert(c.R >= 0 and c.R <= 1 and a == 1) return add() end
		function m:AddTriangle(a, b, c) assert(a and b and c) m.faces += 1 assert(m.faces <= 20000 and m.corners <= 60000, "too big for Roblox") return add() end function m:SetFaceNormals(_, l) assert(#l == 3) end m.SetFaceUVs, m.SetFaceColors = m.SetFaceNormals, m.SetFaceNormals function m:Destroy() m.gone = true end return m end,
	CreateEditableImage = function(_, o) images += 1 return { kind = "image", Size = o.Size, WritePixelsBuffer = function(me, _, _, b) assert(buffer.len(b) == o.Size[1] * o.Size[2] * 4) local s, clear = 0, 0 for i = 0, buffer.len(b) - 4, 404 do s += buffer.readu8(b, i) clear += if buffer.readu8(b, i + 3) < 40 then 1 else 0 end me.sum, me.clear = s, clear / (buffer.len(b) / 404) end } end,
	CreateDataModelContentAsync = function(_, c) return Enum.CreateContentResult.Success, { object = { kind = "mesh", low = c.object.low, high = c.object.high } } end,
	CreateMeshPartAsync = function(_, c) assert(c.uri or not c.object.gone) local p = make("MeshPart") local o = c.object or uploaded[tonumber(string.match(c.uri, "%d+")) - 1000] p.Size = o.high - o.low p.CFrame = CFrame.new() return p end,
	CreateSurfaceAppearanceAsync = function(_, o) assert(o.ColorMap.object.kind == "image") local s = make("SurfaceAppearance") s.ColorMap = o.ColorMap return s end,
	CreateAssetAsync = function(_, object, kind, o) assert(ALLOWED, "uploaded without being asked") assert(string.find(o.Name, "Tree Studio") and kind == (if object.kind == "mesh" then "AssetType.Mesh" else "AssetType.Image")) table.insert(uploaded, object) return Enum.CreateAssetResult.Success, 1000 + #uploaded end,
}
function methods:GetAttribute(n) return D[self].props["@" .. n] end function methods:SetAttribute(n, v) assert(not D[self].dead) D[self].props["@" .. n] = v end
function methods:FindFirstChildOfClass(n) for _, c in D[self].kids do if D[c].class == n then return c end end return nil end
function methods:IsDescendantOf(o) local p = self.Parent while p do if p == o then return true end p = p.Parent end return false end
function methods:GetPivot() return D[self].props.WorldPivot or D[self].props.CFrame end
function methods:CaptureFocus() end local moved = 0 function methods:BulkMoveTo(l, at) assert(self == workspace and #l == #at) for i, p in l do moved += 1 p.CFrame = at[i] end end
services.HttpService = JSON
local selected = {} services.Selection = { SelectionChanged = signal(), Get = function() return selected end } services.Selection.Set = function(_, l) selected = l services.Selection.SelectionChanged:Fire() end
for _, n in { "OnUndo", "OnRedo" } do services.ChangeHistoryService[n] = signal() end game.CreatorType, game.CreatorId = "CreatorType.User", 5
function methods:Raycast(from, d) if d.Y >= 0 then return nil end return { Position = vec(from.X, LAND.height(from.X, from.Z), from.Z), Normal = vec(0, 1, 0), Instance = terrain, Material = if LAND.water(from.X, from.Z) then Enum.Material.Water else Enum.Material.Grass } end
local house = vec(1050, 20, 0) function methods:GetPartBoundsInBox(c, _, params) assert(table.find(params.FilterDescendantsInstances, terrain)) return if (c.Position - house).Magnitude < 15 then { { Transparency = 0, CanCollide = true } } else {} end
CFrame.Angles = function(a, b, c) assert(a == 0 and c == 0) return CFrame.new(0, 0, 0, 0, math.sin(b / 2), 0, math.cos(b / 2)) end
function methods:ScaleTo(k) for _, p in self:GetChildren() do p.Size *= k p.CFrame = CFrame.new(self.WorldPivot.Position + (p.CFrame.Position - self.WorldPivot.Position) * k) end self.Scale = k end function methods:GetScale() return self.Scale end START.Scale = 1
function methods:PivotTo(c) for _, p in self:GetChildren() do p.CFrame = c * self.WorldPivot:ToObjectSpace(p.CFrame) end self.WorldPivot = c end
Color3.fromHSV = function(h, s, v) assert(h >= 0 and h <= 1 and s <= 1 and v <= 1) local function f(n) local k = (n + h * 6) % 6 return v - v * s * math.max(0, math.min(k, 4 - k, 1)) end return Color3.new(f(5), f(3), f(1)) end
for _, n in { "Clear", "AddPath", "AddLine" } do methods[n] = function(self) assert(self.ClassName == "WireframeHandleAdornment") self.lines = if n == "Clear" then 0 else self.lines + 1 end end START.lines = 0
local mouse = { UnitRay = { Origin = vec(-9000, 200, 0), Direction = vec(0, -1, 0) }, Button1Down = signal(), Button1Up = signal(), Move = signal() } plugin.GetMouse = function() return mouse end plugin.Activate = function(_, on) assert(on) end plugin.Deactivation = signal() plugin.Deactivate = function() plugin.Deactivation:Fire() end
local beats = signal() local link = beats.Connect beats.Connect = function(s, f) link(s, f) return { Disconnect = function() table.remove(s.list, table.find(s.list, f)) end } end services.RunService.Heartbeat, services.RunService.PreRender = beats, beats
task.spawn = go task.delay = function(_, f) table.insert(delayed, f) end
local function late() local l = delayed delayed = {} for _, f in l do go(f) end tick() end
local warned local function warn(t) warned = t end
local me = make("Player") me.Character = make("Model") thing("Part", "HumanoidRootPart", me.Character, vec(0, 20, 0)) services.Players = { LocalPlayer = me, GetPlayers = function() return { me } end }
--- the plugin
local function start() go(function() loaders.TreeStudio(pluginScript) end) end
if GAME then
	local gc = folder("GameCore", services.ReplicatedStorage) folder("CreatureKit", services.ReplicatedStorage) folder("TurnKit", services.ReplicatedStorage) folder("Wilds", workspace) folder("Town", workspace)
	local data = folder("Data", services.ReplicatedStorage.GameCore) module("Mainland", data, function() return { AREA = 75, ids = { "meadow" }, areas = { meadow = { { 1500, 0 } } }, trees = { meadow = { { 1300, 0 } } }, forage = {}, posts = {}, signs = {}, bridges = {}, causeway = { 90000, 0, 5, 90100, 0, 5 } } end) module("Caves", data, function() return { HALF = 236, list = {} } end) module("WildZones", data, function() return { { id = "meadow", name = "Meadowlands" } } end)
	local trees = folder("TreeModels", services.ServerStorage) for _, id in { "Pine1", "Oak1", "elderwood" } do local m = make("Model") m.Name, m.WorldPivot, m.Parent = id, CFrame.new(), trees thing("MeshPart", "Wood", m, vec(0, 5, 0), vec(2, 10, 2), { CanCollide = false }) local l = thing("MeshPart", "Leaves", m, vec(0, 7, 0), vec(6, 6, 6), { CanCollide = false }) make("SurfaceAppearance").Parent = l end
	for _, id in { "PaleOak", "PalePine", "SnowPine" } do local s = make("SurfaceAppearance") s.Name, s.Parent = id, trees end
end
start() widget.Enabled = true
local function panel(words) for _, o in widget:GetDescendants() do local t = D[o].props.Text if type(t) == "string" and string.find(t, words, 1, true) then return o end end return nil end
local function press(words) for _, whole in { true, false } do for _, o in widget:GetDescendants() do if o.ClassName == "TextButton" and (if whole then o.Text == words else string.find(o.Text, words, 1, true)) then o.Activated:Fire() tick() return end end end error("no button " .. words) end
local function code() for _, o in widget:GetDescendants() do if o.ClassName == "TextBox" and string.find(o.Text, "TREE1:", 1, true) then return o end end error("no code") end
local function saw(words) assert(panel(words), `the window doesn't say "{words}"`) end
local function made() local out = {} for _, o in workspace:GetChildren() do if o.ClassName == "Model" and o:GetAttribute("TreeCode") then table.insert(out, o) end end return out end
local Tree, Fell = require(pluginScript.Tree), require(pluginScript.Fell)
assert((panel("Wildbound's forests") ~= nil) == GAME)

-- planted where you look; another wood; the code, there and back; one step of undo for each
camera.CFrame = { Position = vec(0, 60, 0), LookVector = vec(0, -1, 0), RightVector = vec(1, 0, 0) } press("Plant it where I'm looking") saw("This is a preview")
local tree = made()[1] assert(#made() == 1 and tree.Wood and tree.Leaves:FindFirstChildOfClass("SurfaceAppearance") and #undo.done == 1 and not tree.Archivable) assert(tree:GetPivot().Position.Y == 20)
local foot = tree.Wood.CFrame.Position.Y - tree.Wood.Size.Y / 2 assert(foot < 20 and foot > 17.5, "the tree doesn't stand on the ground") local picture = tree.Leaves.SurfaceAppearance.ColorMap.object assert(picture.clear > 0.15 and picture.clear < 0.95, "the leaf picture has nothing to see through")
if not GAME and not PAINT then press(Tree.S.WOODS.softwood.name) late() assert(#made() == 1 and made()[1] ~= tree and Tree.read(made()[1]:GetAttribute("TreeCode")).wood == "softwood") tree = made()[1]
local text = code() assert(text.Text == tree:GetAttribute("TreeCode")) for _, w in { "hardwood", "glowroot" } do for seed = 1, 3 do local d = Tree.S.design(w, seed) d.girth = 1.25 local again = Tree.read(Tree.code(d)) for k, v in d do assert(again[k] == v, k) end end end
assert(Tree.read("TREE1:nonsense") == nil and Tree.read("print(1)") == nil) text.Text = "TREE1:!!" text.FocusLost:Fire() saw("isn't a tree code")
code().Text = Tree.code(Tree.S.design("glowroot", 5)) code().FocusLost:Fire() late() assert(Tree.read(made()[1]:GetAttribute("TreeCode")).seed == 5) end

-- chopped: it moves, falls over, comes apart, sheds leaves, and stands there again
local count = 0 if not GAME and not PAINT then local before = #undo.done press("Chop it down") saw("Chopping") tree = made()[1] local rig = workspace:FindFirstChild("FallingTree") assert(rig and tree.Wood.LocalTransparencyModifier == 1 and not rig.Archivable) count = #rig:GetChildren()
local tall = tree.Wood.Size.Y local function top() local y = -99 for _, p in rig:GetChildren() do y = math.max(y, p.CFrame.Position.Y - 20) end return y end local high, most = top(), 0
for i = 1, 14 * 30 + 10 do beats:Fire(1 / 30) if i == 9 * 30 then assert(top() < high * 0.62, `still {top()} high of {high}`) for _, p in rig:GetChildren() do assert(p.CFrame.Position.Y > 17, p.Name .. " fell through the ground") end end if rig.Parent then most = math.max(most, #rig:GetChildren()) end end
assert(most > count + 8 and most <= count + 70, `{most - count} loose leaves`) assert(not workspace:FindFirstChild("FallingTree") and tree.Wood.LocalTransparencyModifier == 0 and #beats.list == 0 and #undo.done == before) end

-- a set of variations: the first is the design, the others stay inside their ranges; uploaded only after a yes
do local d, wide = Tree.S.design("hardwood", 7), { height = 0.5, count = 0.5, light = 0.4 } for _ = 1, 30 do local v = Tree.vary(d, wide) assert(v.girth == d.girth and v.bark == d.bark and math.abs(v.height - d.height) <= 9.51 and v.height * 2 % 1 == 0 and v.count % 1 == 0) assert(Tree.read(Tree.code(v)).light == v.light) end end
if PAINT then saw("6. Paint trees") saw("Make a set first") local h = code().Text local sets, was, base = services.ServerStorage, #uploaded, Tree.read(h) press("Make a set where I'm looking") saw("Click one of them")
local row = workspace.TreeSetPreview:GetChildren() assert(#row == 5 and not workspace.TreeSetPreview.Archivable) local seen = {} for i, t in row do local text = t:GetAttribute("TreeCode") assert(not seen[text]) seen[text] = true if i > 1 then local step = t.WorldPivot.Position - row[i - 1].WorldPivot.Position assert(step.Magnitude > 15) end end assert(row[1]:GetAttribute("TreeCode") == h)
services.Selection:Set({ row[3] }) assert(code().Text == row[3]:GetAttribute("TreeCode")) row[5].Parent = nil services.Selection:Set({ row[2] }) press("Upload and keep these 4") saw("This uploads") assert(#uploaded == was) ALLOWED = true press("Yes, keep the set") ALLOWED = false saw("ready for the brush") assert(not workspace:FindFirstChild("TreeSetPreview")) local kept = sets.TreeSets:GetChildren()[1] assert(#kept:GetChildren() == 4 and kept:GetChildren()[1].Trunk.CanCollide)
-- painted: apart, in other sizes, one undo step; rubbed out; nothing in water or on protected land
local function stroke(x0, x1) mouse.UnitRay = { Origin = vec(x0, 200, 0), Direction = vec(0, -1, 0) } mouse.Move:Fire() mouse.Button1Down:Fire() for x = x0, x1, 10 do mouse.UnitRay = { Origin = vec(x, 200, 0), Direction = vec(0, -1, 0) } tick(1) end mouse.Button1Up:Fire() tick() end
local Brush, dabs = require(pluginScript.Brush), nil do local new = Brush.new Brush.new = function(sets, set, why) dabs = set return new(sets, set, why) end end local function dabsTo(v) press("Rub out") mouse.Button1Down:Fire() mouse.Button1Up:Fire() tick() dabs.clumps = v end
local function painted() local f = workspace:FindFirstChild("PlantedTrees") return if f then f:GetChildren() else {} end local steps = #undo.done
dabsTo(0) press("Plant") saw("Drag over the ground") stroke(1000, 1100) if GAME then saw("Nothing has changed yet") assert(#painted() == 0) press("Plant these") end saw("Planted") for _, t in painted() do assert((t.WorldPivot.Position - house).Magnitude > 13, "a tree in the house") end
local all, sizes = painted(), {} assert(#all > 20 and #undo.done == steps + 1, `{#all} trees`) for i, a in all do sizes[a.Scale] = true assert(a.Scale >= 0.79 and a.Scale <= 1.26 and not a:GetAttribute("TreeCode") and math.abs(a.WorldPivot.Position.Y - 20) < 0.01) for j = 1, i - 1 do assert((a.WorldPivot.Position - all[j].WorldPivot.Position).Magnitude >= 18, "too close") end end local n = 0 for _ in sizes do n += 1 end assert(n > 10)
press("Rub out") stroke(1000, 1010) if panel("Take away these") then press("Take away these") end assert(#painted() < #all and #painted() > 0) for _, t in painted() do assert((t.WorldPivot.Position - vec(1000, 20, 0)).Magnitude >= 40) end
press("Plant") local count_ = #painted() LAND.water = function(x) return if x > 4000 then 21 else nil end stroke(4200, 4250) saw("Nothing fits there") assert(#painted() == count_) if GAME then stroke(1480, 1520) saw("close to a creature ground") stroke(0, 20) saw("close to the town") assert(#painted() == count_) end LAND.water = function() return nil end
-- two sets mixed: about as many of each as asked for; clumps leave gaps, the same ones every time, and keep a set together
do local function set(name, n) local out = { name = name, trees = {} } for i = 1, n do local t = make("Model") t.Name = name out.trees[i] = t end return out end local oak, pine = set("oak", 5), set("pine", 2)
	local function wood(clumps, share) math.randomseed(3) local got = Brush.new({ oak, pine }, { radius = 100, gap = 12, small = 1, big = 1, steepest = 35, clumps = clumps, share = { oak = 1, pine = share } }, function() return nil end) for i = 0, 5 do got:dab({ Position = vec(9000 + i * 50, 20, 9000), Instance = terrain }) end
		local pines, same = 0, 0 for i, a in got.spots do pines += if a.tree.Name == "pine" then 1 else 0 local best, who = 1e9, nil for j, b in got.spots do local d = (a.x - b.x) ^ 2 + (a.z - b.z) ^ 2 if i ~= j and d < best then best, who = d, b end end same += if who.tree.Name == a.tree.Name then 1 else 0 end return #got.spots, pines / #got.spots, same / #got.spots end
	local n, half, near_ = wood(0, 1) assert(half > 0.35 and half < 0.65, half) local _, few = wood(0, 0.2) assert(few > 0.05 and few < 0.3, few) local m, _, together = wood(1, 1) assert(m > n * 0.15 and m < n * 0.75, `{m} of {n}`) assert(together > near_ + 0.1, `{together} {near_}`) end
do local other = kept:Clone() other.Name, other.Parent = "Pine set 1", sets.TreeSets press("Rub out") press("Pine set 1") saw("How much Pine set 1") press("Pine set 1") assert(not panel("How much")) press(kept.Name) saw("One set has to stay") end
press("Put away") saw("put away") stroke(1000, 1100) assert(#painted() == count_ and #plugin.Deactivation.list == 1) local mesh = kept:GetChildren()[1].Wood assert(painted()[1].Wood.ClassName == mesh.ClassName)
return `{#all} trees painted, {#uploaded} files uploaded` end

-- kept: only after a yes, and only once
assert(#uploaded == 0) press("Upload and keep") saw("This uploads 4 files") ALLOWED = true press("Yes, keep it") saw("Kept: it is saved") assert(#uploaded == 4 and #made() == 1) tree = made()[1] assert(string.find(tree.Wood.TextureID, "rbxassetid://") and string.find(tree.Leaves.SurfaceAppearance.ColorMap, "rbxassetid://") and tree.Archivable)
press("Leave this one") assert(#made() == 2) services.Selection:Set({ tree.Leaves }) saw("This tree is kept") ALLOWED = false
if not GAME then return `{meshes} meshes, {images} pictures, {#uploaded} files uploaded, {count} moving parts` end

-- into the forest: the same height as the game's own, with its pale and snowy leaves; and back
local trees, was = services.ServerStorage.TreeModels, services.ServerStorage.TreeModels.Pine1 press("Pine1") press("Make this the game's Pine1") saw("This uploads 2 files") ALLOWED = true press("Yes, replace it") saw("Pine1 is this tree now")
local new = trees.Pine1 assert(new ~= was and was.Parent.Name == "BeforeTreeStudio" and new:GetAttribute("Design") and new.Leaves:GetAttribute("Design") == "Pine1") assert(math.abs(new.Wood.CFrame.Position.Y + new.Wood.Size.Y / 2 - 10) < 0.01, "not 10 studs tall") assert(trees["Pine1 PalePine"].ColorMap ~= trees["Pine1 SnowPine"].ColorMap) assert(#uploaded == 6)
press("Bring the game's own Pine1 back") assert(trees.Pine1 == was and not trees:FindFirstChild("Pine1 PalePine")) press("Make this the game's Pine1") press("Yes, replace it") assert(#uploaded == 6)
press("Copy summary for Claude") assert(string.find(panel("were made by the plugin").Text, "Nothing else in the game was changed"))

-- players: the kit in the game, on one player's device
services.ServerScriptService, services.StarterPlayer = make("ServerScriptService"), make("StarterPlayer") for _, n in { "ServerScriptService", "StarterPlayer" } do services[n].Parent = game end
press("Put the falling into the game") press("Yes, put it in") saw("is missing") assert(not services.ReplicatedStorage:FindFirstChild("TreeKit")) -- a game without the scripts: nothing happens
local kit = folder("TreeKit", services.ReplicatedStorage) for _, n in { "Lists", "core", "Shapes", "Upload", "Fell", "Chop" } do pluginScript[n]:Clone().Parent = kit end local value = make("StringValue") value.Name, value.Value, value.Parent = "Pine1", trees.Pine1:GetAttribute("Design"), folder("Designs", kit)
local forest, effects, logs, heard, shook = folder("Forest", workspace), folder("Effects", workspace), {}, 0, 0
local function plant(x) local m = trees.Pine1:Clone() local k = 1.7 m.WorldPivot = CFrame.new(x, 20, 0) for _, n in { "Wood", "Leaves" } do m[n].CFrame = CFrame.new(m[n].CFrame.Position * k + vec(x, 20, 0)) m[n].Size *= k end m.Parent = forest return m end
local function removeLog(key) if logs[key] then logs[key].model:Destroy() logs[key] = nil end end
local chop = require(kit.Chop).start({ folder = effects, logs = logs, removeLog = removeLog, treeFolders = function() return { forest } end, copyTree = function(m) m:SetAttribute("Falling", true) local c = m:Clone() c.Parent = effects return c end,
	sound = function(id) assert(id) heard += 1 end, dust = function(at) assert(at.Magnitude) end, shake = function() shook += 1 end, config = { TREE_LAND_SOUND = "a", TREE_CRACK_SOUND = "b" } })
local one, old = plant(12), thing("Model", "Old", forest, vec(30, 20, 0)) old.WorldPivot = CFrame.new(30, 20, 0) thing("MeshPart", "Wood", old, vec(30, 25, 0)) thing("MeshPart", "Leaves", old, vec(30, 25, 0))
assert(not chop.strike(one, "a", vec(5, 20, 0)), "nothing is ready yet: the game does it") for _ = 1, 3000 do tick(1) end assert(warned == nil, warned) assert(not chop.strike(old, "b", vec(5, 20, 0)) and not chop.fell(old, "b", {}), "the game's own trees fall as before")
assert(chop.strike(one, "a", vec(5, 20, 0))) assert(one.Wood.LocalTransparencyModifier == 1) local stands = effects.FallingTree local bark for _, p in stands:GetChildren() do if p.Name == "bark" and (not bark or p.Size.Y > bark.Size.Y) then bark = p end end
for _ = 1, 20 do beats:Fire(1 / 60) end for _ = 1, 13 * 60 do beats:Fire(1 / 60) end assert(one.Wood.LocalTransparencyModifier == 0 and not effects:FindFirstChild("FallingTree"), "it doesn't stand again")
assert(chop.strike(one, "a", vec(5, 20, 0))) local a, b = vec(13, 21, 0), vec(13 + 0.8 * 17, 21, 0) assert(chop.fell(one, "a", { dir = vec(1, 0, 0), a = a, b = b, radius = 1.4, treeId = "softwood", seconds = 120 })) assert(#effects:GetChildren() == 1 and not logs.a)
for _ = 1, 6 * 60 do beats:Fire(1 / 60) tick(1) end local l = logs.a assert(l and l.model == effects.FallingTree and l.model.FallenTrunk and heard > 1 and shook > 0) assert(math.abs(l.expires - os.clock() - 116) < 60)
-- the trunk that players see lies where the game thinks it is
local off = 0 for i, p in l.rig.kit.parts do if p.log and p.log > 0 and p.kind == "bark" then local at = l.rig.parts[i].CFrame.Position local d = at - a local side = math.abs(d.Z) assert(d.X > -1.5 and side < 3 and at.Y < 27, `log {p.log} lies at {at.X} {at.Y} {at.Z}`) off = math.max(off, side) end end
chop.jolt(l) beats:Fire(1 / 60) assert(chop.split(l)) removeLog("a") local pieces = effects.FallingTree for _ = 1, 40 do beats:Fire(1 / 60) end assert(pieces.Parent) for _ = 1, 400 do beats:Fire(1 / 60) end assert(#effects:GetChildren() == 0, "something was left behind")
return `{meshes} meshes, {images} pictures, {#uploaded} files uploaded, logs at most {string.format("%.1f", off)} studs beside the line`
