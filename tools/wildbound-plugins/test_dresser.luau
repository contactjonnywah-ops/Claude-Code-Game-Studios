-- Set Dresser on made-up hills: a road, a lake, a cliff, a creature ground, choppable trees, a town and an outpost
math.randomseed(7)
for k, v in { Anchored = false, CanTouch = true, CanQuery = true, CastShadow = true, PivotOffset = CFrame.new(), Scale = 1 } do START[k] = v end PARTS.Part = true GUI.ViewportFrame = true
function methods:IsA(n) local c = D[self].class return c == n or n == "BasePart" and PARTS[c] == true or n == "PVInstance" and (PARTS[c] == true or c == "Model") or n == "GuiObject" and GUI[c] == true end
function methods:IsDescendantOf(o) local p = self.Parent while p do if p == o then return true end p = p.Parent end return false end
function methods:GetPivot() if self:IsA("Model") then return D[self].props.Pivot end return self.CFrame * self.PivotOffset end
function methods:PivotTo(c) if self:IsA("Model") then local was = self.Pivot for _, k in self:GetDescendants() do if PARTS[k.ClassName] then k.CFrame = c * was:ToObjectSpace(k.CFrame) end end self.Pivot = c else self.CFrame = c * self.PivotOffset:Inverse() end end
function methods:GetScale() return self.Scale end function methods:ScaleTo(k) local by = k / self.Scale for _, p in self:GetDescendants() do if PARTS[p.ClassName] then p.Size = p.Size * by p.CFrame = CFrame.new(self.Pivot.Position + (p.CFrame.Position - self.Pivot.Position) * by) end end self.Scale = k end
function methods:GetExtentsSize() return vec(6, 10, 6) * self.Scale end function methods:GetBoundingBox() return self.Pivot * CFrame.new(0, 5 * self.Scale, 0), self:GetExtentsSize() end
for _, n in { "Clear", "AddPath", "AddLine" } do methods[n] = function(self) assert(self.ClassName == "WireframeHandleAdornment") self.lines = if n == "Clear" then 0 else self.lines + 1 end end START.lines = 0
local mouse = { Button1Down = signal(), Button1Up = signal(), Move = signal() } plugin.GetMouse = function() return mouse end plugin.Activate = function(_, on) assert(on) end plugin.Deactivation = signal() plugin.Deactivate = function() plugin.Deactivation:Fire() end
local taken = {} services.Selection = { SelectionChanged = signal(), Get = function() return taken end, Set = function(self, l) taken = l self.SelectionChanged:Fire() end } services.Stats = { SceneTriangleCount = 400000, SceneDrawcallCount = 800 }
start() assert(panel("only works in your game's place") and not panel("Scatter")) plugin.Unloading:Fire()
for _, o in widget:GetChildren() do o:Destroy() end D[widget].events, cache, studio.ThemeChanged.list, button.Click.list, plugin.Unloading.list = {}, {}, {}, {}, {}

local rows = {} for k = 1, 60 do rows[k] = string.rep("1", 60) end
local map = { AREA = 75, CELL = 64, X0 = 640, Z0 = -1920, ids = { "meadow", "forest" }, rows = rows, areas = { meadow = { { 1000, 600 } }, forest = {} }, trees = { meadow = { { 1500, 0 }, { 1560, 60 }, { 1440, -60 } }, forest = {} }, forage = { meadow = { { 1500, 90 } }, forest = {} }, posts = { meadow = { 1400, 300, 1, 0 } }, signs = {}, bridges = {}, causeway = { 90000, 0, 5, 90100, 0, 5 }, zoneAt = function(x, z) return if x < 640 then nil else "meadow" end }
local gc = folder("GameCore", services.ReplicatedStorage) folder("CreatureKit", services.ReplicatedStorage) folder("TurnKit", services.ReplicatedStorage) local data = folder("Data", gc)
module("Mainland", data, function() return map end) module("Caves", data, function() return { HALF = 236, list = {} } end) module("WildZones", data, function() return { { id = "meadow", name = "Meadowlands" }, { id = "forest", name = "Whisperwood" } } end) module("ZoneLooks", data, function() return { zones = { meadow = { leaves = { col(0.4, 0.6, 0.3), col(0.5, 0.6, 0.3) } } } } end)
local townBuildings = folder("Buildings", folder("Town", workspace)) local wilds = folder("Wilds", workspace) local meadow = folder("meadow", wilds) local home = folder("meadow", folder("Outposts", workspace)) local homeBuildings = folder("Buildings", home) thing("Part", "Slab", home, vec(2600, 40, 0), vec(40, 1, 40))
local function hill(x, z) return 40 + math.sin(x / 60) * 6 + math.cos(z / 45) * 5 end
LAND.height = function(x, z) if x > 2000 and x < 2100 then return hill(2000, z) - (x - 2000) end return if (x - 1700) ^ 2 + z * z < 900 then 10 else hill(x, z) end LAND.water = function(x, z) return if (x - 1700) ^ 2 + z * z < 900 then 30 else nil end
LAND.slot = function(x, z) return if math.abs(z - 40) < 8 then 33 elseif x > 2300 and x < 2400 then 26 elseif x >= 2400 and x < 2500 then 36 else 23 end

-- The models: a mesh whose middle is its frame and whose pivot is its foot; trees with a wood and leaves
local models, trees = folder("TownModels", services.ServerStorage), folder("TreeModels", services.ServerStorage)
for id, s in { wild_boulder = { 9, 7, 8 }, wild_reeds = { 6, 8, 6 }, town_bakery = { 37, 32, 30 }, ruin_arch = { 24, 20, 5 }, travel_post = { 5, 12, 5 }, ferry_boat = { 13, 14, 6 }, odd_thing = { 2, 2, 2 } } do thing("MeshPart", id, models, vec(0, 0, 0), vec(s[1], s[2], s[3]), { PivotOffset = CFrame.new(0, -s[2] / 2, 0) }) end
for _, id in { "Pine1", "Oak1", "Oak2", "emberwood" } do local m = make("Model") m.Name, m.Pivot, m.Parent = id, CFrame.new(), trees thing("MeshPart", "Wood", m, vec(0, 5, 0), vec(2, 10, 2)) local l = thing("MeshPart", "Leaves", m, vec(0, 7, 0), vec(6, 6, 6)) make("SurfaceAppearance").Parent = l end
for _, id in { "PaleOak", "PalePine", "SnowPine" } do local s = make("SurfaceAppearance") s.Name, s.Parent = id, trees end

start() widget.Enabled = true tick(1) assert(panel("In view: 0.40 million") and not panel("THAT IS HEAVY") and #undo.done == 0 and #meadow:GetChildren() == 0, "opening changes nothing") services.Stats.SceneTriangleCount = 1200000 tick(1) assert(panel("THAT IS HEAVY"))
local function ray(x, z) mouse.UnitRay = { Origin = vec(x, 500, z), Direction = vec(0, -1, 0) } mouse.Move:Fire() end
local function click(x, z) ray(x, z) mouse.Button1Down:Fire() mouse.Button1Up:Fire() end
local function drag(x, z, x1) ray(x, z) mouse.Button1Down:Fire() tick(2) for i = 1, 6 do ray(x + (x1 - x) * i / 6, z) tick(2) end mouse.Button1Up:Fire() tick(2) end
local function sits(item) local p = item:GetPivot().Position local over = p.Y - LAND.height(p.X, p.Z) assert(over < 0.01 and over > -3, `{item.Name} stands {over} from the ground`) end

-- Placing one: on the land, in the right folder, named by id; refused on roads, protected land and in the sea
press("Place one") assert(panel("Boulder") and panel("Reeds") and not panel("Bakery")) click(800, 0) assert(panel("Choose a picture first")) press("Boulder") click(800, 0) local rock = meadow:GetChildren()[1] assert(rock.Name == "wild_boulder" and rock.Anchored and taken[1] == rock and #undo.done == 1 and rock:GetAttribute("Dressed")) sits(rock)
slide("Size", 0.7625) slide("Turn", 90 / 355) click(850, 0) local big = meadow:GetChildren()[2] assert(math.abs(big.Size.Y - 14) < 0.01 and math.abs(big.PivotOffset.Position.Y + 7) < 0.01 and math.abs(big:GetPivot().LookVector.X + 1) < 0.01) sits(big) slide("Size", 0.285)
for _, c in { { 900, 40, "on a road" }, { 1000, 530, "a creature ground" }, { 1505, 8, "a choppable tree" }, { 1400, 315, "the travel post" }, { 500, 0, "isn't in any zone" } } do click(c[1], c[2]) assert(panel("Not placed: ") and panel(c[3]), c[3]) end assert(#meadow:GetChildren() == 2 and #undo.done == 2)
click(1700, 0) assert(panel("stands in water")) click(850, 4) assert(panel("runs into wild_boulder")) click(2450, 150) assert(panel("Some paths are made of this ground")) click(2620, 0) assert(homeBuildings:FindFirstChild("wild_boulder")) press("Buildings") press("Bakery") click(0, 0) assert(townBuildings.town_bakery and panel("town_bakery") == nil)
press("Harbour") press("Ferry boat") click(1700, 5) assert(math.abs(meadow.ferry_boat:GetPivot().Position.Y - 30) < 0.01, "a boat floats") press("Town") press("Travel post") assert(panel("only the look")) press("Other") assert(panel("Odd thing"))
press("Trees") press("Emberwood") assert(panel("may try")) press("Pine1") click(1520, 0) assert(panel("a choppable tree"), "a tree keeps farther from the real ones") click(1000, 0) local pine = meadow.SceneryPine assert(math.abs(pine.Scale - 1.8) < 0.01 and pine.Collider.Transparency == 1 and not pine.Wood.CanCollide and pine.Leaves:GetChildren()[1].Name == "PalePine" and pine.Leaves:GetChildren()[1].Color.G > 0.7) sits(pine)
undo.open = "other" click(1100, 0) assert(panel("Studio is busy")) undo.open = nil editing = false click(1100, 0) assert(panel("Stop the game first")) editing = true

-- Scattering: shown first, then a hundred and more in one undo step, none floating, none where they mustn't be
for _, o in meadow:GetChildren() do o:Destroy() end local steps = #undo.done press("Scatter") press("The Wilds") press("Boulder") press("Reeds") assert(panel("Chosen: Pine1, Boulder, Reeds")) slide("Spacing", 0.1) slide("Groups with gaps between", 0.3) slide("Lean with the slope", 0.5) local marks = services.CoreGui.WildboundSetDresserMarks:GetChildren()[2]
drag(800, 0, 1300) assert(panel("Nothing is placed yet") and #meadow:GetChildren() == 0 and marks.lines > 0) press("Forget these") assert(marks.lines == 0 and not panel("Place 1"))
for _, z in { 0, 120, -120 } do drag(700, z, 2550, z) end drag(1300, 60, 1600) for _, o in widget:GetDescendants() do if text(o):find("^Place %d") then o.Activated:Fire() break end end local all, kinds = meadow:GetChildren(), {} assert(#all >= 100 and #undo.done == steps + 1, `{#all} placed`)
local protect = require(core.Protect).new() local near = 1e9
for i, a in all do kinds[a.Name] = true sits(a) local p = a:GetPivot().Position assert(not protect:why(p, 4, function(q) return q.kind == "outpost" end), `{a.Name}: {protect:why(p, 4)}`) assert(math.abs(p.Z - 40) > 8, "on the road") assert((p.X - 1700) ^ 2 + p.Z ^ 2 > 900, "in the lake") assert(p.X < 2003 or p.X > 2097, `on the cliff at {p.X}`)
	for n = i + 1, #all do local q = all[n]:GetPivot().Position near = math.min(near, math.sqrt((p.X - q.X) ^ 2 + (p.Z - q.Z) ^ 2)) end end assert(near >= 9.9 and kinds.wild_boulder and kinds.wild_reeds and kinds.SceneryPine, `{near} apart`)
assert(panel("Placed ")) local scattered = #all

-- Tidying: only props, never one with an unseen working part; many ask first
press("Put away") local up = {} for _, a in all do if a.Name ~= "SceneryPine" and #up < 25 then a:PivotTo(a:GetPivot() + vec(0, 9, 0)) table.insert(up, a) end end steps = #undo.done
local sign = thing("MeshPart", "travel_post", wilds, vec(700, hill(700, 300) + 20, 300), vec(5, 12, 5), { PivotOffset = CFrame.new(0, -6, 0) }) thing("Part", "TravelPost", wilds, vec(700, hill(700, 300) + 20, 300), vec(3, 12, 3)) local wall = thing("Part", "Wall", townBuildings, vec(0, 0, 0)) local list = table.clone(up) table.insert(list, sign) table.insert(list, wall)
services.Selection:Set(list) assert(panel("25 props selected") and panel("unseen working part, TravelPost") and panel("1 left alone: not a prop")) press("Settle on the ground") assert(panel("That is 25 props") and #undo.done == steps) press("Yes") assert(panel("Settled 25 of 25") and #undo.done == steps + 1) for _, a in up do sits(a) end assert(math.abs(sign.CFrame.Position.Y - hill(700, 300) - 20) < 0.01)
local edge = thing("MeshPart", "wild_boulder", meadow, vec(2006, 0, 300), vec(9, 7, 8), { PivotOffset = CFrame.new(0, -3.5, 0) }) services.Selection:Set({ edge }) press("Slide to flatter") sits(edge) assert(edge:GetPivot().Position.X < 1999 and panel("Moved 1 of 1"), tostring(edge:GetPivot().Position.X))
press("Place one") press("Ruins") press("Arch") local close, far = thing("MeshPart", "wild_boulder", meadow, vec(1512, 40, 0), vec(9, 7, 8), { PivotOffset = CFrame.new(0, -3.5, 0) }), thing("MeshPart", "wild_boulder", meadow, vec(1200, 40, -300), vec(18, 14, 16), { PivotOffset = CFrame.new(0, -7, 0) }) services.Selection:Set({ close, far }) press("Swap for: Arch") assert(panel("Swapped 1 of 2. The others would be too close"), text(panel("Swapped"))) local arch = taken[1] assert(arch.Name == "ruin_arch" and math.abs(arch.Size.Y - 40) < 0.01 and close.Parent == meadow and far.Parent == nil and arch.CFrame.Position.X - 1200 < 3) sits(taken[1])

plugin.Deactivation:Fire() assert(panel("Pick a tool")) widget.Enabled = false tick(3) assert(#waiting == 0, "the count stops when the panel closes") plugin.Unloading:Fire() assert(not services.CoreGui:FindFirstChild("WildboundSetDresserMarks"))
return `{scattered} props scattered in one step, {string.format("%.1f", near)} studs apart or more, none floating or on protected land`
