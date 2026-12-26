-- Map Doctor on a small made-up world: 40 by 20 squares, the town in the west, then the Meadowlands, then Whisperwood.
local function text(o) local t = D[o].props.Text return if type(t) == "string" then t else "" end
local function panel(words, last) local found for _, o in widget:GetDescendants() do if text(o):find(words, 1, true) and (last or not found) then found = o end end return found end
local function press(words) assert(panel(words), "no button " .. words).Activated:Fire() end
start() assert(panel("ReplicatedStorage.GameCore is missing") and not panel("Check"), "must refuse another place")
for _, o in widget:GetChildren() do o:Destroy() end plugin.Unloading:Fire() plugin.Unloading.list, cache = {}, {} studio.ThemeChanged.list, button.Click.list = {}, {}

local rows = {} for k = 1, 20 do rows[k] = if k == 1 or k == 20 then string.rep("0", 40) else string.rep("0", 14) .. string.rep("1", 12) .. string.rep("2", 13) .. "0" end
local map map = { AREA = 75, CELL = 64, X0 = -448, Z0 = -448, ids = { "meadow", "forest", "fern", "tarpits", "caves", "marsh", "volcano", "frost", "ruins" }, rows = rows, areas = { meadow = { { 700, 0 }, { 900, 300 } }, forest = { { 1500, 0 } } }, trees = { meadow = { { 600, 100 } }, forest = { { 1700, 200 } } },
	forage = { meadow = { { 640, -100 } }, forest = {} }, signs = { { "forest", 1230, 0, 1, 0 } }, posts = { meadow = { 520, 0, 1, 0 }, forest = { 1300, 40, 1, 0 } }, bridges = { { 1140, -300, 20, 1140, -250, 20 } }, causeway = { 1900, -300, 20, 1900, -250, 20 },
	zoneAt = function(x, z) local row = rows[(z + 448) // 64 + 1] local n = row and tonumber(row:sub((x + 448) // 64 + 1, (x + 448) // 64 + 1)) return map.ids[n] end }
for _, id in map.ids do for _, list in { map.areas, map.trees, map.forage } do list[id] = list[id] or {} end end
local gc = folder("GameCore", services.ReplicatedStorage) local data = folder("Data", gc) folder("CreatureKit", services.ReplicatedStorage) folder("TurnKit", services.ReplicatedStorage)
module("Mainland", data, function() return map end)
module("Caves", data, function() return { HALF = 236, FLOORS = { -52, -114, -180 }, list = { { id = "amber", x = 1000, y = 20, z = -350, angle = 0, sky = { 1200, -350 }, names = { "The Root Halls" }, cx = 1295, cz = -350 } } } end)
module("BattleScene", data, function() return { slot = function(side, i, n) return (i - (n + 1) / 2) * 5, if side == "hero" then 6 else -13 end, trainer = function(i) return if i % 2 == 1 then -15 else 15, -2 end } end)
module("WildZones", data, function() return { { id = "meadow", name = "the Meadowlands" }, { id = "forest", name = "Whisperwood" } } end)
folder("Town", workspace) local wilds = folder("Wilds", workspace) local meadow, forest = folder("meadow", wilds), folder("forest", wilds) local arenas = folder("BattleArenas", workspace)
local function hill(x, z) return 20 + math.sin(x / 90) * 5 + math.cos(z / 70) * 5 end
local function inBox(x, z, cx, cz, half) return math.abs(x - cx) < half and math.abs(z - cz) < half end
local function near(x, z, cx, cz, r) return (x - cx) ^ 2 + (z - cz) ^ 2 < r * r end
local function cliffSide(x, z) return x > 996 and math.abs(z + 350) < 60 end -- the hill the cave runs into
local function ground(x, z) if inBox(x, z, 1000, 220, 40) then return 24 end if x > 900 and x < 1260 and math.abs(z + 350) < 60 then return if cliffSide(x, z) then 60 else 20 end return hill(x, z) end
LAND.height = ground LAND.slot = function(x, z) return if x < 1216 then 23 else 30 end LAND.tunnel = function(x, y, z) return math.abs(z + 350) < 9 and y > 18 and y < 36 and x > 980 and x < 1150 end
for id, p in map.posts do thing("Part", "TravelPost", wilds, vec(p[1], ground(p[1], p[2]) + 6, p[2]), vec(3, 12, 3)) end
local spot = thing("Part", "meadow", arenas, vec(1000, 25, 220), vec(30, 1, 30))
local tree = thing("Model", "SceneryOak", meadow, vec(0, 0, 0)) tree.Pivot = CFrame.new(620, hill(620, 60) - 0.4, 60) thing("Part", "Wood", tree, vec(620, hill(620, 60) + 9, 60), vec(3, 20, 3))
local board = thing("Part", "ZoneSign", forest, vec(1230, hill(1230, 0) + 6, 0), vec(13, 4.6, 0.6)) thing("Part", "SignPost", forest, vec(1230, hill(1230, 0) + 3.5, 0.5), vec(0.8, 9, 0.8)) -- held up by its post

start() for _, o in widget:GetDescendants() do local c = D[o].props.TextColor3 assert(not c or c:find("^dark"), "colours come from the theme") end
theme = "light" studio.ThemeChanged:Fire() for _, o in widget:GetDescendants() do local c = D[o].props.TextColor3 assert(not c or c:find("^light"), "the panel must follow the theme") end
local before = #game:GetDescendants()
local function whole() press("The whole map") press("Check") tick() return text(assert(panel("Checked") or panel("The check stopped"))) end
local clean = whole() assert(clean == "Checked. Nothing wrong found on the whole map.", clean .. " " .. (function() local t = {} for _, o in widget:GetDescendants() do table.insert(t, text(o)) end return table.concat(t, "\n") end)())
editing = false press("Check") tick() assert(panel("Stop the game first")) editing = true

-- Faults made on purpose
local function lake(x, z) return near(x, z, 1500, 0, 70) end
LAND.water = function(x, z) return if lake(x, z) then 24 else nil end
LAND.slot = function(x, z) if inBox(x, z, 700, 260, 14) then return 7 elseif inBox(x, z, 800, -200, 18) then return 24 elseif inBox(x, z, 1300, -300, 6) then return 47 elseif x > 1500 and x < 1700 and z > 380 and z < 500 then return 61 elseif inBox(x, z, 1800, 300, 6) then return 45 end return if x < 1216 then 23 else 30 end
LAND.height = function(x, z)
	if lake(x, z) then return 0 elseif inBox(x, z, 562, 302, 4) then return 50 elseif inBox(x, z, 800, 400, 16) then return 0 elseif inBox(x, z, 1700, 200, 30) then return 90 elseif inBox(x, z, 1300, -300, 6) then return -40
	elseif near(x, z, 900, 300, 76) then return 30 + (x - 900) * 1.3 elseif x > 1500 and x < 1700 and z > 380 and z < 500 then return 30 + math.min(z - 380, 500 - z) elseif inBox(x, z, 1000, 220, 40) then return if x > 1005 then 30 else 24 end
	return ground(x, z) end
unset[45] = true D[services.MaterialService:FindFirstChild("Picture30")].name = "Gone"
LAND.tunnel = function() return false end -- the cave's mouth has filled up
tree.Pivot = CFrame.new(620, hill(620, 60) + 6, 60) tree.Wood.CFrame = CFrame.new(620, hill(620, 60) + 16, 60)
thing("MeshPart", "wild_crystals", forest, vec(1400, hill(1400, 300) - 7, 300), vec(6, 9, 6)) thing("Part", "Crate", workspace.Town, vec(1002, 27, 214), vec(4, 4, 4))
for _, o in wilds:GetChildren() do if o.Name == "TravelPost" and o.Position.X < 600 then o:Destroy() end end thing("MeshPart", "travel_post", forest, vec(1600, hill(1600, -200), -200), vec(4, 9, 4))
for _, o in wilds:GetChildren() do if o.Name == "TravelPost" then o.Transparency = 1 end end
before = #workspace:GetDescendants()
press("Check") tick(3) assert(panel("Cancel") and panel("Reading the land")) press("Cancel") tick() assert(panel("Cancelled")) assert(#waiting == 0)
local first = whole() local function all() local t = {} for _, o in widget:GetDescendants() do table.insert(t, text(o)) end return table.concat(t, "\n") end local list = all()
for _, words in { "slot 7, plain planks, isn't used", "slot 45 isn't set", "Picture30, isn't in this place", "Fernwild grass (slot 24) in the Meadowlands", "SceneryOak in the Meadowlands floats 6.0", "wild_crystals in Whisperwood is 7.0 studs deep", "a thin column at height 50",
	"the Meadowlands: a hollow about 32", "Whisperwood: Green-grey cliff (slot 61), about", "of a creature ground is too steep", "of a creature ground is under water", "no way found to walk to a choppable tree", "the Meadowlands: uneven by 6.0", "Crate is in the way", "The Root Halls: the way in looks blocked",
	"you can see into a cave from above", "a TravelPost with nothing to see beside it", "the Meadowlands: the travel post has no TravelPost part", "a travel post model with no TravelPost part" } do assert(list:find(words, 1, true), `not found: {words}\n{list}`) end
whole() assert(all() == list, "twice on the same land must give the same list") assert(#workspace:GetDescendants() == before and reads > 0 and #undo.done == 0, "it must change nothing")

-- Going there, and "This is fine"
press("a thin column at height 50") local m = services.CoreGui.WildboundMapDoctorMark assert(m.Visible and math.abs(m.CFrame.Position.X - 562) < 5 and camera.CFrame.Position.Y > 60)
local n = tonumber(first:match("%d+")) assert(n >= 19 and n <= 24, `{n} findings\n{list}`)
local row = panel("a thin column at height 50").Parent row["TextButton"].Activated:Fire() for _, b in row:GetChildren() do if text(b) == "This is fine" then b.Activated:Fire() break end end
assert(not panel("a thin column at height 50") and panel('Show the 1 marked')) whole() assert(not panel("a thin column at height 50"), "fine must be remembered") press('Show the 1 marked') assert(panel("a thin column at height 50"))
camera.CFrame = frame(vec(700, 200, 240), 0, vec(0, -1, 0)) press("This view") press("Check") tick() assert(panel("slot 7, plain") and not panel("slot 45") and not panel("no way found to walk to a choppable"), all())
press("This zone") press("Check") tick() assert(panel("a hollow about 32") and not panel("slot 61"), all())
plugin.Unloading:Fire() assert(#services.CoreGui:GetChildren() == 0)
return `{n} faults found twice, none on clean land`
