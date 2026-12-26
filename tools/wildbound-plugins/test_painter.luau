-- Ground Painter: every tool on made-up land. x is what changes: flat, a 20 degree slope, a 45 degree slope, a lake, two greens beside rock.
local function text(o) local t = D[o].props.Text return if type(t) == "string" then t else "" end
local function panel(words) for _, o in widget:GetDescendants() do if text(o):find(words, 1, true) then return o end end return nil end
local function exact(words) for _, o in widget:GetDescendants() do if text(o) == words then return o end end return nil end
local function press(words) assert(words == "Paint" and exact(words) or panel(words), "no button " .. words) local o = exact(words) or panel(words) o.Activated:Fire() end
local GRASS = { [2] = true, [14] = true, [19] = true, [23] = true, [30] = true } for _, n in { 33, 26 } do GRASS[n] = false end
function methods:GetMaterialSlot(n) if unset[n] then return nil end return if GRASS[n] then Enum.Material.Grass elseif n == 8 or n == 61 then Enum.Material.Slate else Enum.Material.Ground, "", { "tint" } end
for _, n in { "Clear", "AddPath" } do methods[n] = function(self) assert(self.ClassName == "WireframeHandleAdornment") self.paths = if n == "Clear" then 0 else self.paths + 1 end end START.paths = 0
V.__div = function(a, b) return a * (1 / b) end task.spawn = go EVENTS.InputBegan = true services.ChangeHistoryService.OnUndo, services.ChangeHistoryService.OnRedo = signal(), signal()
local mouse = { Button1Down = signal(), Button1Up = signal(), Move = signal() } plugin.GetMouse = function() return mouse end plugin.Activate = function(_, on) assert(on) end plugin.Deactivation = signal() plugin.Deactivate = function() plugin.Deactivation:Fire() end
start() assert(panel("only works in your game's place") and not panel("Put away")) plugin.Unloading:Fire()
for _, o in widget:GetChildren() do o:Destroy() end cache, studio.ThemeChanged.list, button.Click.list, plugin.Unloading.list = {}, {}, {}, {}

local rows = {} for k = 1, 60 do rows[k] = string.rep("1", 45) .. string.rep("2", 15) end
local map = { AREA = 75, CELL = 64, X0 = 640, Z0 = -1920, ids = { "meadow", "forest", "fern", "tarpits", "caves", "marsh", "volcano", "frost", "ruins" }, rows = rows, areas = { meadow = { { 1000, 600 } } }, trees = {}, forage = {}, posts = {}, signs = {}, bridges = {}, causeway = { 90000, 0, 5, 90100, 0, 5 }, zoneAt = function(x, z) return if x < 640 then nil elseif x < 640 + 45 * 64 then "meadow" else "forest" end }
local gc = folder("GameCore", services.ReplicatedStorage) folder("CreatureKit", services.ReplicatedStorage) folder("TurnKit", services.ReplicatedStorage) folder("Town", workspace) folder("Wilds", workspace) local data = folder("Data", gc)
module("Mainland", data, function() return map end) module("Caves", data, function() return { HALF = 236, list = {} } end) module("WildZones", data, function() return { { id = "meadow", name = "the Meadowlands" }, { id = "forest", name = "Whisperwood" }, { id = "fern", name = "Fernwild" }, { id = "tarpits", name = "Tar Pits" }, { id = "caves", name = "Crystal Caves" }, { id = "marsh", name = "Mistmarsh" }, { id = "volcano", name = "Cinder Peak" }, { id = "frost", name = "Frostfang Reach" }, { id = "ruins", name = "Sunken Ruins" } } end)
LAND.height = function(x, z) if z > 200 and z < 400 then if x > 1000 and x < 1100 then return 40 + (x - 1000) * math.tan(math.rad(20)) elseif x > 1200 and x < 1300 then return 40 + (x - 1200) elseif x >= 1300 and x < 1400 then return 140 end end return if x > 1600 and x < 1700 and math.abs(z) < 50 then 10 else 40 end
LAND.water = function(x, z) return if x > 1600 and x < 1700 and math.abs(z) < 50 then 34 else nil end
LAND.slot = function(x, z) return if x > 1800 and x < 1816 then 8 elseif x >= 1816 and x < 1900 then 2 else 23 end
start() widget.Enabled = true assert(next(store) == nil and #undo.done == 0, "opening changes nothing")

local steps = 0
local function drag(x, z, x1) steps += 1 mouse.UnitRay = { Origin = vec(x, 500, z), Direction = vec(0, -1, 0) } mouse.Move:Fire() mouse.Button1Down:Fire() tick(2) if x1 then mouse.UnitRay = { Origin = vec(x1, 500, z), Direction = vec(0, -1, 0) } tick(3) end mouse.Button1Up:Fire() tick() end
local function fresh() table.clear(store) end
local function shapeKept() for key, v in store do local x, y, z = key:match("(%-?%d+),(%-?%d+),(%-?%d+)") local now = store[key] store[key] = nil local was = voxel(tonumber(x), tonumber(y), tonumber(z)) store[key] = now assert(was[2] == v[2] and was[3] == v[3], "painting must not move land or water") end end
local function xs(slot) local low, high, n = math.huge, -math.huge, 0 for key, v in store do if v[1] == slot then local x = tonumber(key:match("%-?%d+")) * 4 + 2 low, high, n = math.min(low, x), math.max(high, x), n + 1 end end return low, high, n end

-- Paint: plain names of the zone first, an uneven edge, three voxels deep
assert(panel("Mossy meadow") and panel("Meadowlands cliff") and not panel("Deep woodland grass") and not panel("Cave wall") and not panel("Plain planks")) press("Show town") assert(panel("Deep woodland grass") and panel("Warm cobbles")) press("Hide the other")
drag(1500, 800) assert(next(store) == nil, "no tool yet") steps -= 1
press("Mossy meadow") press("Paint") drag(1500, 800) local n = count() assert(n[14] > 60 and next(n, next(n)) == nil, "only mossy meadow") shapeKept()
local edge, deep = {}, {} for key in store do local x, y, z = key:match("(%-?%d+),(%-?%d+),(%-?%d+)") local far = math.sqrt((x * 4 + 2 - 1500) ^ 2 + (z * 4 + 2 - 800) ^ 2) assert(far < 16 + 8, far) deep[y] = true edge[z] = math.max(edge[z] or -1e9, tonumber(x)) end local levels = 0 for _ in deep do levels += 1 end assert(levels == 3, `{levels} deep`)
local crooked = 0 for z, x in edge do local mirror = edge[tostring(399 - tonumber(z))] if mirror and mirror ~= x then crooked += 1 end end assert(crooked >= 2, "the edge must be uneven")
fresh() drag(1500, 800, 1560) local low, high = xs(14) assert(low < 1490 and high > 1566, "dragging paints a band") assert(panel("Painted Mossy meadow."))
-- Rock where it's steep
fresh() drag(1050, 300) n = count() assert(n[14] and not n[8], "20 degrees is grass") fresh() drag(1250, 300) n = count() assert(n[8] and n[8] > 40 and not n[14], `45 degrees is rock, not {n[14]}`) shapeKept()
fresh() drag(1385, 300) assert(voxel(346, 34, 75)[1] == 14 and voxel(349, 34, 75)[1] == 8 and voxel(349, 33, 75)[1] == 8, "the last voxel before a drop is rock") press("Rock where it's steep: On") fresh() drag(1385, 300) assert(voxel(349, 34, 75)[1] == 14 and not count()[8]) press("Rock where it's steep: Off")
-- One green beside rock
fresh() press("Clover meadow") drag(1795, 700) for key, v in store do assert(v[1] == 2) end press("Mossy meadow") fresh() drag(1822, 700) for x = 1818, 1822, 4 do assert(voxel(x // 4, 8, 175)[1] == 14, "clover left beside the rock") end
-- Paths are only a warning
fresh() press("Village dirt road") drag(1500, 800) press("Mossy meadow") drag(1500, 800) assert(panel("Some of that was a path"))

-- Shaping: own slots, water and its shore untouched, one step each
local function volume() local sum = 0 for key, v in store do local x, y, z = key:match("(%-?%d+),(%-?%d+),(%-?%d+)") local now = store[key] store[key] = nil sum += v[2] - voxel(tonumber(x), tonumber(y), tonumber(z))[2] store[key] = now end return sum end
for name, want in { Raise = 1, Lower = -1, Flatten = 0, Smooth = 0 } do press(name) fresh() drag(1500, 800) for slot in count() do assert(slot == 0 or slot == 23, `{name} made slot {slot}`) end local v = volume() assert(if want == 0 then math.abs(v) < 2 else v * want > 5, `{name}: {v}`)
	fresh() drag(1700, 0) for key, v in store do local x, y, z = key:match("(%-?%d+),(%-?%d+),(%-?%d+)") assert(v[3] == 0 and tonumber(x) >= 425, `{name} touched the lake`) end end
press("Raise") fresh() drag(1700, 0) assert(panel("Land touching water was left as it is"))
press("Flatten") fresh() drag(1290, 300, 1330) assert(volume() ~= 0)

-- Protected land
press("Raise") fresh() drag(1000, 600) assert(next(store) == nil and panel("Left alone: a creature ground in the Meadowlands")) local ball for _, o in services.CoreGui:GetDescendants() do if o.ClassName == "SphereHandleAdornment" then ball = o end end assert(ball.Color3[1] == 255 and ball.Color3[2] == 50, "the brush turns red")
press("Paint") drag(1000, 600) assert(next(store) == nil) press("Allow painting on protected land: Off") drag(1000, 600) assert(count()[14] and ball.Color3[2] == 205) press("Raise") fresh() drag(1000, 600) assert(next(store) == nil, "never shaped")
widget.Enabled = false widget.Enabled = true assert(panel("Allow painting on protected land: Off") and not ball.Visible) drag(1500, 800) steps -= 1 assert(next(store) == nil, "closing puts the brush away")
assert(#undo.done == steps, `{steps} strokes, {#undo.done} undo steps`) for _, how in undo.done do assert(how:find("Commit")) end
press("Paint") editing = false drag(1500, 800) assert(next(store) == nil and panel("Stop the game first")) editing = true undo.open = "other" drag(1500, 800) assert(next(store) == nil and panel("Studio is busy")) undo.open = nil

-- Repair
local function lookAt(x, z) camera.CFrame = frame(vec(x, 300, z), 0, vec(0, -1, 0)) press("Look for lost ground") tick() end
lookAt(1400, -800) assert(panel("No lost ground found") and next(store) == nil)
local plain = LAND.slot LAND.slot = function(x, z) if math.abs(x - 1400) < 10 and math.abs(z + 800) < 10 then return 7 elseif math.abs(x - 1500) < 14 and math.abs(z + 700) < 14 then return 55 elseif math.abs(x - 1500) < 6 and math.abs(z + 900) < 6 then return 60 elseif math.abs(x - 1000) < 6 and math.abs(z - 600) < 6 then return 11 elseif x > 1350 and x < 1450 and z < -780 then return 26 end return plain(x, z) end unset[60] = true
lookAt(1400, -800) assert(panel("Found 3 places to repair") and next(store) == nil, text(panel("ound"))) local wires for _, o in services.CoreGui:GetDescendants() do if o.ClassName == "WireframeHandleAdornment" then wires = o end end assert(wires.paths == 3 and panel("becomes Bare earth") and panel("becomes Meadow grass"))
services.ChangeHistoryService.OnUndo:Fire() assert(not panel("Repair 3 places") and wires.paths == 0, "an undo makes the list old") lookAt(1400, -800) local before = #undo.done press("Repair 3 places") assert(#undo.done == before + 1 and panel("Repaired 3 places")) n = count() assert(n[26] and n[23] and not n[7] and not n[55] and not n[60]) shapeKept() assert(voxel(350, 8, -200)[1] == 26, "under the surface too")
lookAt(1400, -800) assert(panel("No lost ground found")) lookAt(1000, 600) assert(panel("1 more on protected land") and not panel("Repair 1")) press("Allow painting") lookAt(1000, 600) assert(panel("Repair 1 place"))
camera.CFrame = frame(vec(1400, 300, -800), 0, vec(0, -1, 0)) press("Look for lost ground") press("Cancel") tick() assert(panel("Cancelled"))
plugin.Unloading:Fire() assert(#services.CoreGui:GetChildren() == 0) return `{steps} strokes, each one undo step`
