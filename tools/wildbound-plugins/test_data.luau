-- World Data Editor on the game's real Data/Mainland (KIT), on made-up flat land: drag one of each kind with the mouse, save, and take back
local FM = {} -- frames that turn every way: position, and the right, up and back axes
local function cross(a, b) return vec(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end local function dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end local function unit(a) return a * (1 / a.Magnitude) end
local function mk(p, r, u, b) return setmetatable({ Position = p, RightVector = r, UpVector = u, LookVector = b * -1, b = b }, FM) end local function turn(c, v) return c.RightVector * v.X + c.UpVector * v.Y + c.b * v.Z end local function un(c, v) return vec(dot(c.RightVector, v), dot(c.UpVector, v), dot(c.b, v)) end
FM.__index = { ToWorldSpace = function(a, b) return a * b end, ToObjectSpace = function(a, b) return mk(un(a, b.Position - a.Position), un(a, b.RightVector), un(a, b.UpVector), un(a, b.b)) end } FM.__mul = function(a, b) if getmetatable(b) == V then return a.Position + turn(a, b) end return mk(a.Position + turn(a, b.Position), turn(a, b.RightVector), turn(a, b.UpVector), turn(a, b.b)) end
CFrame.new = function(x, y, z) return mk(if getmetatable(x) == V then x else vec(x or 0, y or 0, z or 0), vec(1, 0, 0), vec(0, 1, 0), vec(0, 0, 1)) end CFrame.lookAt = function(a, b) local back = unit(a - b) local right = unit(cross(vec(0, 1, 0), back)) return mk(a, right, cross(back, right), back) end
local plain = V.__index V.__index = function(v, k) return if k == "Dot" then dot else plain(v, k) end
function methods:PivotTo(c) assert(undo.open, "moved outside an undo step") if PARTS[self.ClassName] then self.CFrame = c else local was = self.Pivot for _, k in self:GetDescendants() do if PARTS[k.ClassName] then k.CFrame = c * was:ToObjectSpace(k.CFrame) end end self.Pivot = c end end
local wires = {} for _, n in { "Clear", "AddPath", "AddLine", "AddText" } do methods[n] = function(self, a, b) assert(self.ClassName == "WireframeHandleAdornment") local w = wires[self] or {} wires[self] = w if n == "Clear" then table.clear(w) else table.insert(w, if n == "AddText" then b else n) end end end
local mouse = { Button1Down = signal(), Button1Up = signal(), Move = signal(), X = 0, Y = 0 } local active = 0 plugin.GetMouse = function() return mouse end plugin.Activate = function(_, on) assert(on) active += 1 end plugin.Deactivation = signal() plugin.Deactivate = function() plugin.Deactivation:Fire() end
start() assert(panel("only works in your game's place") and not panel("Put away")) plugin.Unloading:Fire()
for _, o in widget:GetChildren() do o:Destroy() end D[widget].events, cache, studio.ThemeChanged.list, button.Click.list, plugin.Unloading.list = {}, {}, {}, {}, {}

local gc = folder("GameCore", services.ReplicatedStorage) folder("CreatureKit", services.ReplicatedStorage) folder("TurnKit", services.ReplicatedStorage) folder("Town", workspace) local data = folder("Data", gc)
for name, f in REAL do module(name, data, f) end local file = data.Mainland file.Source = TEXT
loaders.Mainland = function(script) -- what the file's text says now
	local text = script.Source local i = select(2, text:find("local Mainland = ", 1, true)) + 1
	local function space() while true do i = text:match("^%s*()", i) if text:sub(i, i + 1) ~= "--" then return end i = text:find("\n", i, true) end end
	local function value() space() local n, to = text:match("^(%-?[%d%.]+)()", i) if n then i = to return assert(tonumber(n)) end local s s, to = text:match('^"([^"]*)"()', i) if s then i = to return s end
		assert(text:sub(i, i) == "{", "the file is broken at " .. text:sub(i, i + 30)) i += 1 local out = {} while true do space() if text:sub(i, i) == "}" then i += 1 return out end local k, from = text:match("^([%a_][%w_]*)%s*=()", i) if k then i = from end local v = value() if k then out[k] = v else table.insert(out, v) end space() if text:sub(i, i) == "," then i += 1 else assert(text:sub(i, i) == "}", "a comma is missing") end end end
	local map = value() map.zoneAt = function(x, z) local row = map.rows[math.floor((z - map.Z0) / map.CELL) + 1] local c = math.floor((x - map.X0) / map.CELL) + 1 return row and map.ids[tonumber(row:sub(c, c)) or 0] end return map end
local map = loaders.Mainland(file) local lake = nil LAND.water = function(x, z) return if lake and (x - lake[1]) ^ 2 + (z - lake[2]) ^ 2 < 400 then 30 else nil end
LAND.height = function(x, z) return if lake and (x - lake[1]) ^ 2 + (z - lake[2]) ^ 2 < 400 then 10 else 20 end

-- The world: a sign, a post and a bridge with their unseen helpers, and a battle spot turned a quarter
local wilds = folder("Wilds", workspace) local s, p, b = map.signs[2], map.posts.ruins, map.bridges[2]
local sign = thing("MeshPart", "zone_sign", wilds, vec(s[2], 20, s[3])) local words = thing("Part", "ZoneSign", wilds, vec(s[2] + 1, 26, s[3])) local farSign = thing("MeshPart", "zone_sign", wilds, vec(s[2] + 300, 20, s[3])) local lamp = thing("Part", "Lantern", wilds, vec(s[2], 20, s[3]))
local postModel = thing("Model", "travel_post", wilds, vec(0, 0, 0)) postModel.Pivot = CFrame.new(p[1], 20, p[2]) local inner = thing("Part", "PostLight", postModel, vec(p[1], 34, p[2])) local helper = thing("Part", "TravelPost", wilds, vec(p[1], 26, p[2]))
local mid = vec((b[1] + b[4]) / 2, (b[3] + b[6]) / 2, (b[2] + b[5]) / 2) local deck = thing("MeshPart", "bridge_section", wilds, mid) local farEnd = thing("Part", "Post", wilds, vec(b[4], b[6], b[5]))
local arenas = folder("BattleArenas", workspace) local a = map.areas.fern[4] local spot = thing("Part", "fern", arenas, vec(a[1], 21, a[2])) spot.CFrame = CFrame.lookAt(spot.Position, spot.Position + vec(1, 0, 0)) thing("Part", "arena", arenas, vec(0, 21, 0))

-- Every place there is today passes the checks a moved one must pass (six trees stand just over their zone's border)
local Spots, Protect = require(pluginScript.Spots), require(core.Protect) local names = {} for _, z in REAL.WildZones() do names[z.id] = z.name end
local game_, hard, noted, seen = { map = map, names = names, scene = REAL.BattleScene(), protect = Protect.new() }, 0, 0, 0
for _, kind in Spots.ORDER do for _, zone in if Spots.KINDS[kind].list then map.ids else { "" } do for i, item in Spots.items(map, names, kind, zone) do if not Spots.KINDS[kind].list or i % (if kind == "areas" then 6 else 30) == 0 then local why, notes = Spots.check(item, item.entry, game_) seen += 1 if why then hard += 1 assert(kind == "trees" and why:find("that is", 1, true), `{item.words}: {why}`) end noted += #notes end end end end
for _, id in map.ids do assert(#Spots.order(map.areas[id]) == 0) end

start() widget.Enabled = true assert(#undo.done == 0 and file.Source == TEXT and #services.ServerStorage:GetChildren() == 0 and services.CoreGui.WildboundWorldDataMarks.Archivable == false, "opening changes nothing")
local function ray(x, z) mouse.UnitRay = { Origin = vec(x, 500, z), Direction = vec(0, -1, 0) } mouse.X, mouse.Y = x, z end
local function drag(x, z, x1, z1) ray(x, z) mouse.Button1Down:Fire() ray(x1, z1) mouse.Move:Fire() mouse.Button1Up:Fire() end
local function near(a, b) return (a - b).Magnitude < 0.06 end
local all = services.CoreGui.WildboundWorldDataMarks:GetChildren()[1]

-- One of each kind
press("Creature grounds") assert(active == 1 and table.find(wires[all], "1, nearest to town") and table.find(wires[all], "18, alpha")) ray(252, -764) mouse.Button1Down:Fire() mouse.Button1Up:Fire() assert(panel("Creature ground 2 in Meadowlands") and not panel("Save it here") and not panel("Turn it left") and not panel("Take this one out") and panel("Swap it"))
drag(252, -764, 312.4, -724.3) assert(panel("This is a good place")) mouse.Button1Down:Fire() ray(9, 9) assert(file.Source == TEXT, "nothing before Save") press("Save it here") mouse.Button1Up:Fire() assert(file.Source ~= TEXT and panel("Moved. Now press Copy"))
press("Trees to chop") press("Fernwild") local t = map.trees.fern[170] drag(t[1], t[2], t[1] + 30, t[2] - 10) press("Save it here") press("Berry bushes") drag(5108, 908, 5128, 928) press("Save it here")
press("Zone signs") assert(not panel("Whisperwood")) drag(s[2], s[3], s[2] + 20, s[3] + 20) press("Turn it left") assert(panel("Sign 2, for ")) press("Save it here") assert(panel("Moved, with 2 parts")) assert(near(sign.Position, vec(1090.6, 20, -4110.3)) and lamp.Position.X == s[2] and farSign.Position.X == s[2] + 300)
local c, n = math.cos(math.rad(-15)), math.sin(math.rad(-15)) assert(near(words.Position, vec(1090.6 + c, 26, -4110.3 + n)), "the words turn with the sign")
press("Travel posts") drag(p[1], p[2], p[1] + 20, p[2] + 10) assert(panel("don't move with it")) press("Save it here") assert(panel("Moved, with 2 parts") and near(helper.Position, vec(p[1] + 20, 26, p[2] + 10)) and near(inner.Position, vec(p[1] + 20, 34, p[2] + 10)))
press("Bridges") drag(mid.X, mid.Z, mid.X + 40, mid.Z + 30) press("Save it here") assert(near(deck.Position, vec(mid.X + 40, 20, mid.Z + 30)) and (farEnd.Position - vec(1648, 20, -933.2)).Magnitude < 0.2) local moved = file.Source
press("Battle spots") drag(a[1], a[2], a[1] + 25, a[2]) press("Turn it right") press("Save it here") assert(file.Source == moved and near(spot.Position, vec(a[1] + 25, 21, a[2])) and math.abs(spot.CFrame.LookVector.Z - 0.26) < 0.01 and panel("Undo puts it back"))
local log = services.ServerStorage.WildboundTools.ChangeLog.Source assert(select(2, log:gsub("when = ", "")) == 6 and #log < 4000 and log:find("Moved creature ground 2 in Meadowlands", 1, true)) for _, how in undo.done do assert(how:find("Commit")) end assert(#undo.done == 4)
press("Take the last save back") assert(near(spot.Position, vec(a[1], 21, a[2])) and spot.CFrame.LookVector.Z == 0 and not panel("Take the last save back"))

-- Places it won't go, and places it warns about
press("Trees to chop") t = map.trees.fern[1] drag(t[1], t[2], t[1], 9000) assert(panel("It can't go there: ") and not panel("Save it here")) press("Put it back") lake = { t[1] + 100, t[2] } drag(t[1], t[2], t[1] + 100, t[2]) assert(panel("in the water") and not panel("Save it here")) local other = map.trees.fern[2] ray(other[1], other[2]) mouse.Button1Down:Fire() mouse.Button1Up:Fire() assert(panel("Save this one first") and panel("Choppable tree 1 in")) drag(t[1] + 100, t[2], other[1] + 5, other[2]) assert(panel("close to a choppable tree in Fernwild") and panel("Save it here")) press("Put it back") lake = nil assert(file.Source == moved)

-- Counts, swapping, and a file changed by somebody else
press("Add a choppable tree") assert(panel("has 170 now") and panel("Make it 171?")) press("No") press("Add a choppable tree") camera.CFrame = CFrame.lookAt(vec(t[1] + 50, 300, t[2]), vec(t[1] + 50.01, 20, t[2])) press("Yes, add one") press("Save it here") local now = loaders.Mainland(file) assert(#now.trees.fern == 171 and now.trees.fern[171][1] == math.round(t[1] + 50) and #now.trees.frost == 170) press("Take the last save back") assert(file.Source == moved)
for _, i in { 5, 170 } do t = loaders.Mainland(file).trees.fern[i] ray(t[1], t[2]) mouse.Button1Down:Fire() mouse.Button1Up:Fire() press("Take this one out") press("Yes, take it out") now = loaders.Mainland(file) assert(#now.trees.fern == 169 and (now.trees.fern[i] == nil or now.trees.fern[i][1] ~= t[1])) press("Take the last save back") assert(file.Source == moved) end
press("Creature grounds") press("Meadowlands") local one, two = map.areas.meadow[1], map.areas.meadow[7] ray(one[1], one[2]) mouse.Button1Down:Fire() mouse.Button1Up:Fire() press("Swap it with another") ray(two[1], two[2]) mouse.Button1Down:Fire() mouse.Button1Up:Fire() assert(panel("changes places with creature ground 7") and panel("Ground 7 is now nearer to town than ground 1")) press("Save it here") now = loaders.Mainland(file).areas.meadow assert(now[1][1] == two[1] and now[7][2] == one[2] and #now == 18) press("Take the last save back") assert(file.Source == moved)
drag(one[1], one[2], one[1] + 10, one[2]) file.Source = moved:gsub("{ %-572, 452 }", "{ -570, 452 }") press("Save it here") assert(panel("has been changed since") and file.Source:find("{ -570, 452 }", 1, true)) file.Source = moved services.garble = function(x) return if x:find("-562, 452", 1, true) and not x:find("when = ", 1, true) then x:gsub("CELL = 64", "CELL = 65") else x end press("Save it here") assert(panel("Nothing was saved")) services.garble, file.Source = nil, moved press("Put it back")

-- Studio busy: neither the data nor the model moves. Then Next, another tool, closing
press("Zone signs") drag(1090.6, -4110.3, 1100, -4100) undo.open = "other" press("Save it here") assert(panel("Studio is busy") and file.Source == moved and near(sign.Position, vec(1090.6, 20, -4110.3))) undo.open = nil press("Put it back") editing = false press("Turn it left") press("Save it here") assert(panel("Stop the game first") and file.Source == moved) editing = true
press("Bridges") press("Next") assert(panel("Bridge 1") and panel("No model of it was found")) press("Next") assert(panel("Bridge 2") and panel("2 parts standing there")) for _ = 1, 7 do press("Next") end assert(panel("Bridge 1"))
plugin.Deactivation:Fire() assert(not panel("Next") and #wires[all] == 0) press("Bridges") widget.Enabled = false assert(#wires[all] == 0) plugin.Unloading:Fire() assert(not services.CoreGui:FindFirstChild("WildboundWorldDataMarks"))
return `{seen} of today's places checked ({hard} just over a border, {noted} notes), one of each kind moved\1{moved}`
