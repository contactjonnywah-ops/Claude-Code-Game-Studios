-- The plugin's own buttons and mouse, on gentle land. GAME: is the place Wildbound?
LAND.height = function(x, z) return 20 + 3 * math.sin(x / 40) * math.cos(z / 50) + 0.4 * math.clamp(x - (if GAME then 1548 else 348), 0, 26) end -- with a slope
local uploaded, meshes, images, dug = {}, 0, 0, 0
function methods:GetAttribute(n) return D[self].props["@" .. n] end function methods:SetAttribute(n, v) D[self].props["@" .. n] = v end
local lengthOf = V.__index V.__index = function(v, k) if k == "Unit" then return v * (1 / v.Magnitude) end return lengthOf(v, k) end V.__div = function(a, b) return a * (1 / b) end Vector3.one, Vector3.zero = vec(1, 1, 1), vec(0, 0, 0) task.spawn = go
CFrame.fromMatrix = function(p, r, u) local function dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end assert(math.abs(r.Magnitude - 1) < 1e-6 and math.abs(u.Magnitude - 1) < 1e-6 and math.abs(dot(r, u)) < 1e-6, "not a turned box") return frame(p, math.atan2(-r.Z, r.X)) end
CFrame.Angles = function(_, a) return frame(vec(0, 0, 0), a) end Vector2.zero = { 0, 0 } Color3.new = pack
EVENTS.FocusLost, EVENTS.InputBegan = true, true START.CanvasPosition, PARTS.WedgePart = 0, true Color3.fromHex = function(h) assert(#h == 7) return { h } end
local content = { fromObject = function(o) return { object = assert(o) } end, fromUri = function(u) return { uri = u } end } local Content = content
services.AssetService = {
	CreateEditableMesh = function() meshes += 1 local n, m = 0, { kind = "mesh", corners = 0, faces = 0 } local function add() n += 1 return n end
		function m:AddVertex(p) assert(p.X == p.X and p.Magnitude < 1200, `corner {p.X} {p.Y} {p.Z}`) m.corners += 1 return add() end function m:AddNormal(p) assert(p.Magnitude > 0.5, `normal {p.X} {p.Y} {p.Z}`) return add() end function m:AddUV() return add() end function m:AddColor(c, a) assert(c[1] >= 0 and c[1] <= 1 and a == 1, `colour {c[1]}`) return add() end
		function m:AddTriangle(a, b, c) assert(a and b and c) m.faces += 1 assert(m.faces <= 20000 and m.corners <= 60000, "too big for Roblox") return add() end function m:SetFaceNormals(_, l) assert(#l == 3) end m.SetFaceUVs, m.SetFaceColors = m.SetFaceNormals, m.SetFaceNormals function m:Destroy() m.gone = true end return m end,
	CreateEditableImage = function(_, o) images += 1 return { kind = "image", Size = o.Size, WritePixelsBuffer = function(_, _, _, b) assert(buffer.len(b) == 1024 * 1024 * 4) end } end,
	CreateMeshPartAsync = function(_, c, o) assert(o.CollisionFidelity == "CollisionFidelity.Box") assert(c.uri or not c.object.gone) return make("MeshPart") end,
	CreateAssetAsync = function(_, object, kind, o) assert(ALLOWED, "uploaded without being asked") assert(o.Name:find("Build Studio") and kind == (if object.kind == "mesh" then "AssetType.Mesh" else "AssetType.Image")) table.insert(uploaded, object) return Enum.CreateAssetResult.Success, 1000 + #uploaded end,
}
services.HttpService = JSON services.UserInputService = { InputBegan = signal() } services.RunService.Heartbeat = signal()
function methods:PivotTo(c) D[self].props.Pivot = c end function methods:ReadVoxelChannels(r, size, names) assert(size == 4 and #names == 3) for _, e in { r.a, r.b } do assert(e.X % 4 == 0 and e.Y % 4 == 0 and e.Z % 4 == 0, "not on the grid") end local out = {} for n, name in names do out[name] = {} for a = 1, (r.b.X - r.a.X) / 4 do out[name][a] = {} for y = 1, (r.b.Y - r.a.Y) / 4 do out[name][a][y] = {} for c = 1, (r.b.Z - r.a.Z) / 4 do local f = math.clamp((LAND.height(r.a.X + a * 4 - 2, r.a.Z + c * 4 - 2) - 2 - r.a.Y) / 4 - y + 1, 0, 1) out[name][a][y][c] = if n == 1 then (if f > 0 then 23 else 0) elseif n == 2 then f else 0 end end end end return out end
function methods:WriteVoxelChannels(r, _, ch) assert(undo.open and not ch.SolidMaterial) dug += 1 local old = LAND.height local solid = ch.SolidOccupancy for a, s in solid do for y, l in s do for c, f in l do assert(ch.SolidMaterialIndex[a][y][c] == (if f > 0 then 23 else 0), "another ground") end end end
	LAND.height = function(x, z) local a, c = (x - r.a.X) // 4 + 1, (z - r.a.Z) // 4 + 1 if not solid[a] or not solid[a][1][c] then return old(x, z) end local h = r.a.Y + 2 for y = 1, #solid[a] do h += solid[a][y][c] * 4 end return math.min(h, old(x, z)) end end
local drawn = 0 function methods:AddLines(l) assert(#l % 2 == 0) drawn = #l // 2 end function methods:Clear() drawn = 0 end
function methods:Raycast(from, d, params) assert(params.FilterType == "RaycastFilterType.Exclude") local h = LAND.height(from.X, from.Z) if d.X == 0 and d.Z == 0 then return { Position = vec(from.X, h, from.Z) } end for t = 0, 1, 0.001 do local p = from + d * t if p.Y < LAND.height(p.X, p.Z) then return { Position = p } end end return nil end
local imported services.StudioService = { PromptImportFile = function() return imported and { GetBinaryContents = function() return imported end } end }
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
local function wait(words) tick() if not panel(words) then local seen = {} for _, o in widget:GetDescendants() do local t = D[o].props.Text if type(t) == "string" and #t > 12 then table.insert(seen, t) end end error(`expected "{words}", the window says: {table.concat(seen, " | ")}`, 0) end end
local function root() for _, c in workspace:GetChildren() do if c:GetAttribute("BuildStudio") then return c end end return nil end
local X = if GAME then 1500 else 300
local function point(x, y, z) local eye = vec(X + 30, 70, 60) local d = vec(X + x, y, z) - eye mouse.UnitRay = { Origin = eye, Direction = d * (1 / d.Magnitude) } mouse.Move:Fire() clock += 1 services.RunService.Heartbeat:Fire() end
local function click(x, y, z) point(x, y, z) mouse.Button1Down:Fire() tick() end
local function pieces() local p = root() and root():FindFirstChild("Plan") return if p then JSON:JSONDecode(p.Value) else {} end
local function models() local n = {} for _, m in root():GetChildren() do if m.ClassName == "Model" then table.insert(n, m) end end return n end

-- The first foundation is pinned, raised with the mouse, and placed by a second click
press("Start building") point(0, 20, 0) assert(drawn > 8, "no blueprint") assert(#undo.done == 0)
click(0, 20, 0) assert(not root()) wait("Move the mouse up or down") point(0, 24, 0) wait("studs above the ground") click(0, 24, 0) wait("1 pieces") assert(#undo.done == 1 and #pieces() == 1, "one undo step, one piece")
for _, m in models() do assert(m.Archivable == false) end assert(panel("This is a preview") and #uploaded == 0 and images > 0)
services.UserInputService.InputBegan:Fire({ KeyCode = "KeyCode.Escape" }, false)
local top = pieces()[1].y

-- Sunk into the ground, the land inside is dug out in the same step
click(60, 20, -40) point(60, -20, -40) wait("into the ground") click(60, -20, -40) wait("2 pieces") assert(dug == 1 and #undo.done == 2, `dug {dug}`) press("Change") local q = pieces()[2] click((q.v[1][1] + q.v[3][1]) / 2 - X, q.y, (q.v[1][2] + q.v[3][2]) / 2) wait("Foundation, Wood. Support") press("Remove") wait("1 pieces") press("Build") press("Foundation") undo.done = { 1 }

-- A wall on it, a door beside it, and what can't be is refused
press("Wall") for a = 0, 40 do if #pieces() < 2 then click(math.cos(a) * 6, top + 1, math.sin(a) * 6) end end assert(#pieces() == 2 and pieces()[2].kind == "wall") local before = #undo.done
press("Doorway") for a = 0, 40 do if #pieces() < 3 then click(math.cos(a) * 6, top + 1, math.sin(a) * 6) end end assert(#pieces() == 3 and pieces()[3].kind == "door", "no door") assert(#undo.done == before + 1)
local leaf for _, o in root():GetDescendants() do if o.Name == "Door" and o.ClassName == "Model" then leaf = o end end assert(leaf and leaf.PrimaryPart and math.abs(leaf:GetAttribute("Turn")) > 0.5 and not leaf:GetAttribute("Open"))
press("Roof") click(0, 20, 45) assert(#pieces() == 3 and #undo.done == before + 1, "a roof in the air")

-- Undo by Studio: the plan in the place counts
local plan = root():FindFirstChild("Plan") local kept = plan.Value plan.Value = JSON:JSONEncode({ pieces()[1] }) services.ChangeHistoryService.OnUndo:Fire() assert(panel("1 pieces")) plan.Value = kept services.ChangeHistoryService.OnRedo:Fire() assert(panel("3 pieces"))

-- The hammer
press("Change") assert(panel("Click a piece in the place")) local m = nil for _, p in pieces() do if p.kind == "door" then m = p end end local mx, mz = (m.v[1][1] + m.v[2][1]) / 2 - X, (m.v[1][2] + m.v[2][2]) / 2 click(mx, top + 11, mz) assert(panel("Doorway, Wood. Support") or panel("Wall, Wood. Support"), "nothing picked") press("Stone") press("Restyle the whole building") tick() for _, p in pieces() do assert(p.style == "stone", p.style) end
click(mx, top + 11, mz) press("Remove") tick() assert(#pieces() == 2) local n = #undo.done press("Remove") assert(panel("Click a piece") and #undo.done == n)

-- A ready-made house; only its own blocks are new
press("Wood") local old = models() camera.CFrame = frame(vec(X, 200, 130), 0, vec(0, -1, 0)) press("Cottage, where I'm looking") wait("Cottage: 45 pieces") local same = 0 for _, o in old do if o.Parent == root() then same += 1 end end assert(same == #old, `only {same} of {#old} blocks were left alone`)
local walls, looks, glass = 0, 0, 0 for _, o in root():GetDescendants() do if o.Name == "Wall" then walls += 1 assert(o.Transparency == 1 and o.Anchored and o.CanCollide ~= false) elseif o.ClassName == "MeshPart" then looks += 1 assert(o.CanCollide == false and o.CanQuery == false and o.Anchored) if o.Name == "Glass" then glass += 1 end end end assert(walls > 40 and looks > 8 and glass > 0)
press("Cottage, where I'm looking") assert(panel("It can't stand there"), "two cottages in one place")
if GAME then n = #undo.done camera.CFrame = frame(vec(0, 200, 0), 0, vec(0, -1, 0)) press("Star spire, where") assert(panel("This would touch the town") and #undo.done == n) camera.CFrame = frame(vec(3000, 200, 0), 0, vec(0, -1, 0)) press("Star spire, where") assert(panel("This would touch a creature ground") and #undo.done == n) end

-- A copy of the house, and a file from the browser
n = #pieces() press("Change") click(0, top + 1, 130) assert(panel("Copy this house"), "no house picked") press("Copy this house") assert(panel("Point where it should go") and #pieces() == n) click(-60, 20, 60) assert(#pieces() > n + 20, "the copy was not placed") assert(#settingsKept.houseCopies == 1)
imported = '{"x":1}' press("Open a file") assert(panel("does not hold a building")) imported = JSON:JSONEncode({ pieces = { { kind = "foundation", style = "grove", y = 30, v = { { 0, 0 }, { 12, 0 }, { 12, 12 }, { 0, 12 } } }, { kind = "nonsense", style = "wood", y = 1, v = {} }, { kind = "wall", style = "wood", y = 30, v = { { 0, 0 }, { 12, 0 } } }, { kind = "wall", style = "wood", y = 30, v = { { 0, 0 }, { 50, 0 } } } } }) press("Open a file") n = #pieces() click(-75, 20, 0) assert(#pieces() == n + 2, `{#pieces()} not {n + 2}`)

-- Keeping asks first, uploads each file once, and is one undo step
press("Upload and keep") assert(panel("This uploads up to") and #uploaded == 0) press("No") press("Upload and keep") ALLOWED, n = true, #undo.done press("Yes, upload and keep") wait("Everything is kept") local files = #uploaded assert(files > 8 and #undo.done == n + 1)
for _, o in models() do assert(o.Archivable == true and o:GetAttribute("Kept") == true) end assert(root():FindFirstChild("Doors").Source:find("PivotTo"))
if GAME then assert(panel("Copy summary for Claude")) end

-- Studio starts again: the plan is read back and only changed blocks are uploaded
ALLOWED = false services.ChangeHistoryService.OnUndo:Fire() assert(panel("Everything is kept")) press("Build") n = #uploaded press("Remove everything") assert(#pieces() > 0) press("Yes, remove every building") wait("Everything is gone") assert(#pieces() == 0 and #uploaded == n)
return `{#old} blocks for the first pieces, {looks} meshes, {walls} hidden boxes, {files} files uploaded, land dug {dug} times`
