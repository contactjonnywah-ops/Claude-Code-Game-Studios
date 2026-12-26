-- The plugin's own buttons and brushes, on flat land of slot 23. GAME: is the place Wildbound?
local store = {} -- voxels that were written: "x,y,z" -> { slot, solid, water }
local BASE = { Grass = 2, LeafyGrass = 18, Rock = 40, Ground = 26, Sand = 6, Snow = 10, Basalt = 13, CrackedLava = 15 } -- the slot a plain material lands in
local top, colourCalls, cleared = 20, 0, 0
local function voxel(x, y, z) return store[`{x},{y},{z}`] or { if y * 4 < top - 2 then 23 else 0, if y * 4 < top - 2 then 1 else 0, 0 } end
local function each(r, f) for a = 1, (r.b.X - r.a.X) / 4 do for y = 1, (r.b.Y - r.a.Y) / 4 do for c = 1, (r.b.Z - r.a.Z) / 4 do f(a, y, c, `{r.a.X / 4 + a - 1},{r.a.Y / 4 + y - 1},{r.a.Z / 4 + c - 1}`, r.a.X / 4 + a - 1, r.a.Y / 4 + y - 1, r.a.Z / 4 + c - 1) end end end end
function methods:ReadVoxelChannels(r, size, names) assert(size == 4 and names[1] == "SolidMaterialIndex") local out = { Size = r } for n, name in names do local t = {} out[name] = t each(r, function(a, y, c, _, i, j, k) t[a] = t[a] or {} t[a][y] = t[a][y] or {} t[a][y][c] = voxel(i, j, k)[n] end) end return out end
function methods:WriteVoxelChannels(r, size, ch) assert(size == 4 and undo.open and not ch.Size) assert(not (ch.SolidMaterial and ch.SolidMaterialIndex)) local s = ch.SolidMaterialIndex or ch.SolidMaterial
	each(r, function(a, y, c, key) local v = s[a][y][c] if type(v) == "string" then v = if v == "Material.Air" then 0 else assert(BASE[v:sub(10)], v) end assert(v == 0 or v >= 2 and v <= 63) store[key] = { v, ch.SolidOccupancy[a][y][c], ch.LiquidOccupancy[a][y][c] } end) end
function methods:FillRegion() cleared += 1 end function methods:SetMaterialColor() assert(not GAME, "Wildbound's ground colours") colourCalls += 1 end
function methods:GetAttribute(n) return D[self].props["@" .. n] end function methods:SetAttribute(n, v) D[self].props["@" .. n] = v end
function methods:ClearAllChildren() for _, c in self:GetChildren() do c:Destroy() end end
for _, n in { "Clear", "AddPath", "AddLine" } do methods[n] = function() end end
V.__div = function(a, b) return a * (1 / b) end Vector3.one, Vector3.yAxis = vec(1, 1, 1), vec(0, 1, 0) task.spawn, task.defer = go, go
EVENTS.FocusLost, EVENTS.InputBegan = true, true START.CanvasPosition = 0
services.HttpService = JSON services.StudioService = {} for _, n in { "OnUndo", "OnRedo" } do services.ChangeHistoryService[n] = signal() end
local mouse = { Button1Down = signal(), Button1Up = signal(), Move = signal(), UnitRay = nil } plugin.GetMouse = function() return mouse end plugin.Activate = function() end plugin.Deactivate = function() end plugin.Deactivation = signal()
plugin.CreateDockWidgetPluginGui = function() return widget end plugin.CreateToolbar = function() return { CreateButton = function() return button end } end Color3.fromHex = function(h) return h end
loaders.Kit = function() return { has = function() return false end, clear = function() end, root = function() return nil end, missing = function() return 0 end } end loaders.Grass = function() return {} end
if GAME then
	local gc = folder("GameCore", services.ReplicatedStorage) folder("CreatureKit", services.ReplicatedStorage) folder("TurnKit", services.ReplicatedStorage) folder("Wilds", workspace) folder("Town", workspace) local data = folder("Data", gc)
	module("Mainland", data, function() return { AREA = 75, ids = { "meadow" }, areas = { meadow = { { 3000, 0 } } }, trees = {}, forage = {}, posts = {}, signs = {}, bridges = {}, causeway = { 9000, 0, 5, 9100, 0, 5 }, zoneAt = function() return "meadow" end } end)
	module("Caves", data, function() return { HALF = 236, list = {} } end) module("WildZones", data, function() return { { id = "meadow", name = "the Meadowlands" } } end)
end
-- an old choice from another place must not count
settingsKept.place = { x = 0, z = 0 }
start() widget.Enabled = true
local function panel(words) for _, o in widget:GetDescendants() do local t = D[o].props.Text if type(t) == "string" and t:find(words, 1, true) then return o end end return nil end
local function press(words) assert(panel(words), "no button " .. words).Activated:Fire() end
local function drag(x, z) mouse.UnitRay = { Origin = vec(x, 500, z), Direction = vec(0, -1, 0) } mouse.Button1Down:Fire() tick(2) mouse.Button1Up:Fire() tick() end
function methods:Raycast(from, d) return if from.Y > top then { Position = vec(from.X, top, from.Z), Material = "Material.Grass" } else nil end
local function count() local n = {} for _, v in store do n[v[1]] = (n[v[1]] or 0) + 1 end return n end

-- Nothing is chosen at first, and building asks
assert(not panel("Build terrain") and panel("Put the map where I'm looking")) press("Move") assert(panel("Choose where the map goes first"))
press("Plants") press("Remove from map") assert(panel("Choose where the map is first")) press("Land")
camera.CFrame = frame(vec(if GAME then 100 else 5000, 100, 0), 0, vec(0, -1, 0)) press("Put the map where") assert(cleared == 0) press("Build terrain")
if GAME then assert(panel("Can't build here: the square is on or too close to the town"), "town") assert(cleared == 0) else
	assert(panel("removes ALL terrain in the outlined square, 1024 studs wide around 5000, 0")) press("New variation") assert(panel("Build terrain"), "a change must ask again") press("Build terrain") assert(cleared == 0) press("Clear the square and build") assert(panel("Cancel")) press("Cancel") tick() assert(panel("Cancelled")) end

-- Brushes keep the ground's own slot
press("Raise") drag(6000, 0) local n = count() assert(n[23] > 100, "raised ground") for slot in n do assert(slot == 0 or slot == 23, `raising made slot {slot}`) end
store = {} press("Smooth") drag(6000, 0) for slot in count() do assert(slot == 0 or slot == 23) end
store = {} press("Cliff") drag(6000, 0) n = count() if GAME then assert(n[8] and n[8] > 100 and n[23], "a Wildbound cliff has the zone's rock") for slot in n do assert(slot == 0 or slot == 23 or slot == 8, `{slot}`) end else assert(n[40], "rock elsewhere") end
store = {} press("Paint") drag(6000, 0) n = count() if GAME then assert(n[23] and not n[2]) press("Ground: Meadow grass") press("Mossy meadow (14)") store = {} drag(6000, 0) n = count() assert(n[14] and n[14] > 30 and n[23] and not n[2]) else assert(n[2] and n[2] > 30 and n[23], "painted with plain grass, the rest kept") end
if GAME then for _, x in { 100, 3070 } do store = {} drag(x, 0) assert(next(store) == nil, "protected land") assert(panel(if x == 100 then "keep the town as it is" else "keep a creature ground in the Meadowlands as it is")) end assert(panel("never changed") and not panel("Set material colours")) press("Textures") assert(not panel("Use on the ground")) end
return `{#undo.done} recordings`
