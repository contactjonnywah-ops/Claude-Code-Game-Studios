-- The plugin's own buttons on gentle land of slot 23, with a small village so that it stays quick. GAME: is the place Wildbound?
math.randomseed(1)
LAND.height = function(x, z) return 20 + 6 * math.sin(x / 70) * math.cos(z / 90) end
local store, uploaded, meshes, images = {}, {}, 0, 0 -- voxels that were written: "x,y,z" -> { slot, solid, water }
local function natural(x, y, z) local f = math.clamp(LAND.height(x * 4 + 2, z * 4 + 2) / 4 - y, 0, 1) return { if f > 0 then 23 else 0, f, 0 } end
local function voxel(x, y, z) return store[`{x},{y},{z}`] or natural(x, y, z) end
local BASE = { Grass = 2, LeafyGrass = 18, Rock = 40, Ground = 26, Sand = 6, Air = 0 }
local function each(r, f) for a = 1, (r.b.X - r.a.X) / 4 do for y = 1, (r.b.Y - r.a.Y) / 4 do for c = 1, (r.b.Z - r.a.Z) / 4 do f(a, y, c, r.a.X / 4 + a - 1, r.a.Y / 4 + y - 1, r.a.Z / 4 + c - 1) end end end end
local function set(x, y, z, v) assert(undo.open, "land changed outside an undo step") assert(v[1] == v[1] and v[2] >= 0 and v[2] <= 1 and (v[2] > 0) == (v[1] ~= 0), `bad voxel {v[1]} {v[2]} {v[3]}`) store[`{x},{y},{z}`] = v end
local function grid(r) local t = {} for a = 1, (r.b.X - r.a.X) / 4 do t[a] = {} for y = 1, (r.b.Y - r.a.Y) / 4 do t[a][y] = {} end end return t end
function methods:ReadVoxelChannels(r, size, names) assert(size == 4 and #names == 3) local out = { SolidMaterialIndex = grid(r), SolidOccupancy = grid(r), LiquidOccupancy = grid(r) } each(r, function(a, y, c, X, Y, Z) local v = voxel(X, Y, Z) out.SolidMaterialIndex[a][y][c], out.SolidOccupancy[a][y][c], out.LiquidOccupancy[a][y][c] = v[1], v[2], v[3] end) return out end
function methods:WriteVoxelChannels(r, size, ch) assert(size == 4 and r.a.X % 4 == 0 and r.a.Y % 4 == 0 and r.a.Z % 4 == 0, "not on the grid") each(r, function(a, y, c, X, Y, Z) local s if ch.SolidMaterial then s = assert(BASE[ch.SolidMaterial[a][y][c]:sub(10)]) else s = ch.SolidMaterialIndex[a][y][c] end set(X, Y, Z, { s, ch.SolidOccupancy[a][y][c], ch.LiquidOccupancy[a][y][c] }) end) end
function methods:FillRegion(r, size, material) assert(material == "Material.Air" and size == 4) each(r, function(_, _, _, X, Y, Z) set(X, Y, Z, { 0, 0, 0 }) end) end
local Vector3int16, Region3int16 = { new = vec }, { new = function(a, b) return { a = a, b = b } end }
function methods:CopyRegion(r) local o = make("TerrainRegion") local held = {} for x = r.a.X, r.b.X do for y = r.a.Y, r.b.Y do for z = r.a.Z, r.b.Z do table.insert(held, { x - r.a.X, y - r.a.Y, z - r.a.Z, voxel(x, y, z) }) end end end o.Held = held return o end
function methods:PasteRegion(o, c, all) assert(all == true) for _, v in o.Held do set(c.X + v[1], c.Y + v[2], c.Z + v[3], v[4]) end end
local function same() for key, v in store do local x, y, z = string.match(key, "(%S+),(%S+),(%S+)") local w = natural(tonumber(x), tonumber(y), tonumber(z)) if v[1] ~= w[1] or math.abs(v[2] - w[2]) > 1e-6 then return false end end return true end
function methods:GetAttribute(n) return D[self].props["@" .. n] end function methods:SetAttribute(n, v) D[self].props["@" .. n] = v end

V.__div = function(a, b) return a * (1 / b) end Vector3.one, Vector3.zero = vec(1, 1, 1), vec(0, 0, 0) task.spawn = go
CFrame.fromMatrix = function(p, r, u) local function dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end assert(math.abs(r.Magnitude - 1) < 1e-6 and math.abs(u.Magnitude - 1) < 1e-6 and math.abs(dot(r, u)) < 1e-6, "not a turned box") return frame(p, math.atan2(-r.Z, r.X)) end
CFrame.Angles = function(_, a) return frame(vec(0, 0, 0), a) end Vector2.zero = { 0, 0 } Color3.new = pack
EVENTS.FocusLost, EVENTS.InputBegan = true, true START.CanvasPosition = 0
local content = { fromObject = function(o) return { object = assert(o) } end, fromUri = function(u) return { uri = u } end } local Content = content
services.AssetService = {
	CreateEditableMesh = function() meshes += 1 local n, m = 0, { kind = "mesh", corners = 0, faces = 0 } local function add() n += 1 return n end
		function m:AddVertex(p) assert(p.X == p.X and p.Magnitude < 700, `corner {p.X} {p.Y} {p.Z}`) m.corners += 1 return add() end function m:AddNormal(p) assert(p.Magnitude > 0.5, `normal {p.X} {p.Y} {p.Z}`) return add() end function m:AddUV() return add() end function m:AddColor(c, a) assert(c[1] >= 0 and c[1] <= 1 and a == 1, `colour {c[1]}`) return add() end
		function m:AddTriangle(a, b, c) assert(a and b and c) m.faces += 1 assert(m.faces <= 20000 and m.corners <= 60000, "too big for Roblox") return add() end function m:SetFaceNormals(_, l) assert(#l == 3) end m.SetFaceUVs, m.SetFaceColors = m.SetFaceNormals, m.SetFaceNormals function m:Destroy() m.gone = true end return m end,
	CreateEditableImage = function(_, o) images += 1 return { kind = "image", Size = o.Size, WritePixelsBuffer = function(_, _, _, b) assert(buffer.len(b) == 1024 * 1024 * 4) end } end,
	CreateMeshPartAsync = function(_, c, o) assert(o.CollisionFidelity == "CollisionFidelity.Box") assert(c.uri or not c.object.gone) return make("MeshPart") end,
	CreateAssetAsync = function(_, object, kind, o) assert(ALLOWED, "uploaded without being asked") assert(o.Name:find("Town Studio") and kind == (if object.kind == "mesh" then "AssetType.Mesh" else "AssetType.Image")) table.insert(uploaded, object) return Enum.CreateAssetResult.Success, 1000 + #uploaded end,
}
JSON.GenerateGUID = function() clock += 1 return "id" .. math.floor(clock) end services.HttpService = JSON
local imported services.StudioService = { PromptImportFile = function() return imported and { GetBinaryContents = function() return imported end } end }
local selected = {} services.Selection = { SelectionChanged = signal(), Get = function() return selected end } local function pickIt(o) selected = { o } services.Selection.SelectionChanged:Fire() end
for _, n in { "OnUndo", "OnRedo" } do services.ChangeHistoryService[n] = signal() end
local mouse = { Button1Down = signal(), Move = signal() } plugin.GetMouse = function() return mouse end plugin.Activate = function() end plugin.Deactivation = signal() plugin.Deactivate = function() end
game.CreatorType, game.CreatorId = "CreatorType.User", 5
if GAME then
	local gc = folder("GameCore", services.ReplicatedStorage) folder("CreatureKit", services.ReplicatedStorage) folder("TurnKit", services.ReplicatedStorage) folder("Wilds", workspace) folder("Town", workspace) local data = folder("Data", gc)
	module("Mainland", data, function() return { AREA = 75, ids = { "meadow" }, areas = { meadow = { { 3000, 0 } } }, trees = {}, forage = {}, posts = {}, signs = {}, bridges = {}, causeway = { 9000, 0, 0, 9001, 0 } } end)
	module("Caves", data, function() return { HALF = 236, list = {} } end) module("WildZones", data, function() return { { id = "meadow", name = "the Meadowlands" } } end)
end
start() widget.Enabled = true
local function panel(words) for _, o in widget:GetDescendants() do local t = D[o].props.Text if type(t) == "string" and t:find(words, 1, true) then return o end end return nil end
local function press(words) for _, o in widget:GetDescendants() do if D[o].props.Text == words and o.ClassName == "TextButton" then o.Activated:Fire() return end end assert(panel(words), "no button " .. words).Activated:Fire() end
local function look(x, z) camera.CFrame = frame(vec(x, 200, z), 0, vec(0, -1, 0)) end
local function root() for _, c in workspace:GetChildren() do if c:GetAttribute("TownStudio") then return c end end return nil end
local function wait(words) tick() if not panel(words) then local seen = {} for _, o in widget:GetDescendants() do local t = D[o].props.Text if type(t) == "string" and #t > 12 then table.insert(seen, t) end end error(`expected "{words}", the window says: {table.concat(seen, " | ")}`, 0) end end

-- Nothing happens before a place is chosen; a file that is no town is refused
press("Preview town") assert(panel("Choose where the town goes first") and #undo.done == 0)
imported = '{"q":{"theme":"moon"}}' press("Open a town") assert(panel("That file is not a town"))
imported = '{"v":4,"q":{"theme":"hill","seed":7,"land":3,"size":12,"whimsy":0.5,"steep":0.8,"kept":[{"kind":"shop","x":1}]},"changes":{"2":{"seed":5},"x":{"seed":1}},"held":false,"textures":{}}' press("Open a town") assert(panel("Opened"))
if GAME then
	assert(not panel("Its own land"), "Wildbound keeps its land") look(0, 0) press("Put it where") press("Preview town") tick() wait("This town would touch the town") assert(#undo.done == 0 and next(store) == nil and not root())
	look(3000, 0) press("Move it to where") press("Preview town") wait("This town would touch a creature ground in the Meadowlands") assert(#undo.done == 0 and not root())
	look(1500, 0) press("Move it to where")
else
	press("Use my land") look(400, 80) press("Put it where") press("Preview town") tick(30) press("Cancel") wait("Cancelled") assert(#undo.done == 0 and next(store) == nil and not root())
end
press("Preview town") wait("This is a preview") assert(#undo.done == 1 and #uploaded == 0 and images == 1)
local town, homes = root(), services.ServerStorage.TownStudio local models = town:GetChildren() assert(#models > 8 and #homes:GetChildren() == 1) for _, m in models do assert(m.Archivable == false) end
local walls, looks, spots = 0, 0, 0 for _, o in town:GetDescendants() do if o.Name == "Wall" then walls += 1 assert(o.Transparency == 1 and o.Anchored and o.CanCollide ~= false) elseif o.ClassName == "MeshPart" then looks += 1 assert(o.CanCollide == false and o.CanQuery == false and o.Anchored) elseif o:IsA("BasePart") and o:GetAttribute("Spot") then spots += 1 end end assert(walls > 100 and looks > 10 and spots >= 1)
local far = 0 for key, v in store do local x, _, z = string.match(key, "(%S+),(%S+),(%S+)") local cx = if GAME then 1500 else 400 local cz = if GAME then 0 else 80 assert(math.abs(tonumber(x) * 4 + 2 - cx) < 224 and math.abs(tonumber(z) * 4 + 2 - cz) < 224, "land outside the square") assert(v[1] == 0 or v[1] == 23, "ground of another kind") far += 1 end assert(far > 0 and not same())

-- One building: another design replaces only that one
local shop for _, m in models do if m.Name:find("%d+ [A-Z]") and m:GetAttribute("Building") >= 0 and panel(m.Name) == nil then shop = shop or m end end
pickIt(shop) press("Another design") wait("This is a preview") assert(#undo.done == 2) local now = town:GetChildren() assert(#now == #models and shop.Parent == nil) for _, m in models do assert(m == shop or m.Parent == town, "another building changed too") end

-- Moving asks before it does anything
local before = #undo.done local b for _, m in town:GetChildren() do if m:GetAttribute("Building") == shop:GetAttribute("Building") then b = m end end pickIt(b) press("Move") local at = assert(b:GetDescendants()[1]).Position
local tried = 0 repeat tried += 1 mouse.UnitRay = { Origin = vec(at.X + tried * 14, 300, at.Z + 20), Direction = vec(0, -1, 0) } mouse.Move:Fire() mouse.Button1Down:Fire() tick() until panel("Place here") or tried > 8
assert(panel("Place here"), "no place to move to") assert(#undo.done == before and services.CoreGui:FindFirstChild("TownStudioGhosts")) press("Cancel") -- the first Cancel is hidden with the progress bar
for _, o in widget:GetDescendants() do if D[o].props.Text == "Cancel" and panel("Place here") then o.Activated:Fire() end end assert(panel("Nothing was moved") and not services.CoreGui:FindFirstChild("TownStudioGhosts") and #undo.done == before)

-- Keeping asks first, uploads each file once, and is one undo step
press("Upload and keep") assert(panel("This uploads"), "does not say what it uploads") assert(#uploaded == 0) press("No") assert(not panel("This uploads")) press("Upload and keep") ALLOWED = true press("Yes, upload") wait("is kept") local files = #uploaded assert(files > 10 and #undo.done == 3, `{files} files, {#undo.done} undo steps`)
for _, m in town:GetChildren() do assert(m.Archivable == true and m:GetAttribute("Kept") == true) end for _, o in town:GetDescendants() do if o.Name == "Look" then assert(o.TextureID:find("rbxassetid://")) end end
ALLOWED = false press("Upload and keep") assert(panel("Everything is uploaded already")) press("Yes, upload") wait("is kept") assert(#uploaded == files)

-- After Studio starts again the town can still be changed, and removing it puts the land back
services.ChangeHistoryService.OnUndo:Fire() assert(panel("Edit this town's buildings")) press("Edit this town's buildings") wait("Ready.")
press("Remove town") assert(root()) press("Yes, remove the town") assert(not root() and #homes:GetChildren() == 0 and same(), "the old land is not back")
if not GAME then -- its own land, once
	imported = '{"v":4,"q":{"theme":"cliff","seed":2,"land":2,"size":10,"whimsy":0.5,"steep":0.6,"kept":[]},"changes":{},"held":false}' press("Open a town") look(-800, 0) press("Put it where") press("Preview town") wait("This is a preview") local wet, sand = 0, 0 for _, v in store do if v[3] > 0 then wet += 1 end if v[1] == 6 then sand += 1 end end assert(wet > 100 and sand > 10, "no sea") press("Remove town") press("Yes, remove") assert(not root(), "still there") assert(same(), "its own land is still there")
end
return `{#models} models, {looks} meshes, {walls} hidden boxes, {files} files uploaded once`
