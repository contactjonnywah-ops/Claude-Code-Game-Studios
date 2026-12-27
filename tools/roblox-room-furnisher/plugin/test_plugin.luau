-- The plugin's own buttons, in a place with a small town of parts.
math.randomseed(1) os.clock = function() clock += 0.002 return clock end
local uploaded, ALLOWED, images = {}, false, 0
function methods:GetAttribute(n) return D[self].props["@" .. n] end function methods:SetAttribute(n, v) assert(not D[self].dead) D[self].props["@" .. n] = v end
function methods:GetScale() return D[self].props.Scale or 1 end function methods:ScaleTo(s) local k, at = s / self:GetScale(), self:GetPivot() assert(k > 0 and k < 1e4) D[self].props.Scale = s for _, p in self:GetDescendants() do if PARTS[p.ClassName] then p.Size *= k local o = p.CFrame p.CFrame = frame(at.Position + (o.Position - at.Position) * k, o.a) end end end
do local is = methods.IsA function methods:IsA(n) local c = self.ClassName return is(self, n) or n == "PVInstance" and (c == "Model" or PARTS[c] == true) or n == "LuaSourceContainer" and c == "Script" end end
CFrame.Angles = function(x, a, z) assert(x == 0 and z == 0) return frame(vec(0, 0, 0), a) end
do local index = C.__index C.__index = function(c, k) if k == "ToOrientation" then return function() return 0, c.a, 0 end elseif k == "Rotation" then return frame(vec(0, 0, 0), c.a) elseif k == "Inverse" then return function() return frame(c:PointToObjectSpace(vec(0, 0, 0)), -c.a) end end return index(c, k) end end
function methods:GetPivot() local d = D[self] if d.class == "Model" then return d.props.WorldPivot or frame(vec(0, 0, 0), 0) end return d.props.CFrame end
function methods:PivotTo(to) local d, from = D[self], self:GetPivot() assert(d.class == "Model") for _, p in self:GetDescendants() do if PARTS[p.ClassName] then local o = p.CFrame p.CFrame = to * frame(from:PointToObjectSpace(o.Position), o.a - from.a) end end d.props.WorldPivot = to end
do local clone = methods.Clone function methods:Clone() assert(D[self].props.Archivable ~= false, "a copy of what can't be copied") return clone(self) end end
START.CanQuery = true
task.spawn = go Vector2.zero = { 0, 0 } for _, n in { "FocusLost", "InputBegan", "InputChanged", "InputEnded" } do EVENTS[n] = true end START.CanvasPosition = 0
local function colour(r, g, b) assert(r <= 1 and g <= 1 and b <= 1) return { r, g, b } end Color3.new = colour
local A = services.AssetService local WINDOWS = true
A.CreateEditableMeshAsync = function(_, c) assert(WINDOWS, "no permission") return meshOf(c) end
A.CreateEditableMesh = function() local n, m = 0, { kind = "mesh", low = vec(0, 0, 0), high = vec(0, 0, 0) } local function add() n += 1 return n end
	function m:AddVertex(p) m.low, m.high = vec(math.min(m.low.X, p.X), math.min(m.low.Y, p.Y), math.min(m.low.Z, p.Z)), vec(math.max(m.high.X, p.X), math.max(m.high.Y, p.Y), math.max(m.high.Z, p.Z)) return add() end m.AddNormal, m.AddUV, m.AddColor, m.AddTriangle = add, add, add, add function m:SetFaceNormals(_, l) assert(#l == 3) end m.SetFaceUVs, m.SetFaceColors = m.SetFaceNormals, m.SetFaceNormals function m:Destroy() m.gone = true end return m end
A.CreateEditableImage = function(_, o) images += 1 return { kind = "image", Size = o.Size, WritePixelsBuffer = function() end } end
A.CreateMeshPartAsync = function(_, c, o) assert(o.CollisionFidelity == "CollisionFidelity.Box") assert(c.uri or not c.object.gone) local p = make("MeshPart") p.Size = if c.object then c.object.high - c.object.low else vec(1, 1, 1) return p end
A.CreateAssetAsync = function(_, object, kind, o) assert(ALLOWED, "uploaded without being asked") assert(o.Name:find("Room Furnisher") and kind == (if object.kind == "mesh" then "AssetType.Mesh" else "AssetType.Image")) table.insert(uploaded, object) return Enum.CreateAssetResult.Success, 1000 + #uploaded end
local selected = {} services.Selection = { SelectionChanged = signal(), Get = function() return selected end } services.Selection.Set = function(_, l) selected = l services.Selection.SelectionChanged:Fire() end local function pick(o) services.Selection:Set({ o }) end
for _, n in { "OnUndo", "OnRedo" } do services.ChangeHistoryService[n] = signal() end game.CreatorType, game.CreatorId = "CreatorType.User", 5
local function refresh() clearBlocks() for _, p in workspace:GetDescendants() do if PARTS[p.ClassName] and p.CanQuery and p.CanCollide then local c, s = p.CFrame, p.Size local r = c.RightVector addBlock({ x = c.Position.X, y = c.Position.Y, z = c.Position.Z, w = s.X, h = s.Y, d = s.Z, r = { r.X, 0, r.Z }, u = { 0, 1, 0 }, part = p }) end end end

-- Two open buildings, one closed, and a pavilion without walls; 20 by 18 inside, door at +z of the middle
local town = folder("Hill", workspace) town:SetAttribute("TownStudio", "Town 1") thing("Part", "Ground", workspace, vec(0, -1, 0), vec(600, 2, 600))
local function house(name, x, turn, keeper, walls) local at, m = frame(vec(x, 0, 0), turn), make("Model") m.Name, m.Parent = name, town local w = folder("Walls", m)
	for _, b in if walls then { { -10.5, 5, 0, 1, 10, 20 }, { 10.5, 5, 0, 1, 10, 20 }, { 0, 5, -9.5, 22, 10, 1 }, { -6.5, 5, 9.5, 9, 10, 1 }, { 6.5, 5, 9.5, 9, 10, 1 }, { 0, 8.5, 9.5, 4, 3, 1 }, { 0, 10.5, 0, 22, 1, 20 } } else {} do local p = thing("Part", "Wall", w, vec(0, 0, 0), vec(b[4], b[5], b[6]), { Transparency = 1 }) p.CFrame = at * CFrame.new(b[1], b[2], b[3]) end
	local look = thing("MeshPart", "Look", m, vec(x, 0, 0), vec(1, 1, 1), { CanQuery = false, CanCollide = false, MeshSize = vec(1, 1, 1), MeshContent = { corners = { { -90, 0, -90 }, { 90, 0, -90 }, { 0, 0, 90 } }, tris = { 1, 2, 3 } } }) -- nothing but a floor: windows all round
	if keeper then local spot = thing("Part", "KeeperSpot", m, vec(0, 0, 0), vec(4, 0.2, 4), { CanQuery = false, CanCollide = false }) spot.CFrame = at * frame(vec(0, 0.1, -5), math.pi) end return m end
house("3 Bakery", 0, 0, true, true) house("4 Blacksmith", 60, 0.5, true, true) house("5 House", 120, 0, false, true) house("2 Battlemaster", 180, 0, true, false) refresh()

start() widget.Enabled = true
local function panel(words) for _, o in widget:GetDescendants() do local t = D[o].props.Text if type(t) == "string" and t:find(words, 1, true) then return o end end return nil end
local function press(words) for _, whole in { true, false } do for _, o in widget:GetDescendants() do if o.ClassName == "TextButton" and (if whole then o.Text == words else o.Text:find(words, 1, true)) then o.Activated:Fire() return end end end error("no button " .. words) end
local function wait(words) tick() if not panel(words) then local seen = {} for _, o in widget:GetDescendants() do local t = D[o].props.Text if type(t) == "string" and #t > 12 then table.insert(seen, t) end end error(`expected "{words}", the window says: {table.concat(seen, " | ")}`, 0) end end
local function furnishings() local f = workspace:FindFirstChild("Furnishings") return if f then f:GetChildren() else {} end
local function look(from, to) camera.CFrame = frame(from, 0, (to - from).Unit) end
local function list(m) local out = {} for _, p in m:GetChildren() do table.insert(out, p:GetAttribute("Piece")) end return table.concat(out, " ") end

-- One building, from outside: a preview, one undo step, nothing uploaded
look(vec(0, 60, 0), vec(0, 200, 0)) press("Furnish the room I'm looking at") assert(panel("Look at the floor of a room") and #furnishings() == 0 and #undo.done == 0)
look(vec(0, 60, 40), vec(0, 5, 0)) press("Furnish the room I'm looking at") tick(1) press("Cancel") wait("Cancelled") assert(#furnishings() == 0 and #undo.done == 0)
press("Furnish the room I'm looking at") wait("pieces came.") local bakery = furnishings()[1] assert(#undo.done == 1 and bakery.Name == "Bakery" and bakery:GetAttribute("Kind") == "bakery" and list(bakery):find("counter:bread"), list(bakery)) assert(panel("Bakery") and images == 1)
for _, p in bakery:GetChildren() do assert(p.Archivable == false and p:GetAttribute("Kept") == false and p:GetAttribute("Triangles") > 10 and not p:FindFirstChild("Walls")) local at = p.Look.CFrame.Position assert(math.abs(at.X) < 10 and math.abs(at.Z) < 9.1 and at.Y > 0, "outside of the room") assert(p.Look.Anchored and p.Look.CanQuery) if p:GetAttribute("Piece"):find("shelf") == 1 then error("a tall shelf before a window") end end
local counter for _, p in bakery:GetChildren() do if p:GetAttribute("Piece") == "counter:bread" then counter = p end end assert(counter.Look.CanCollide and math.abs(counter:GetPivot().Position.Z + 1.8) < 0.3 and counter:GetPivot().LookVector.Z > 0.9, "the counter looks the wrong way")

-- Without a way to see the windows, tall pieces come too
WINDOWS = false press("Another layout") wait("pieces came.") WINDOWS = true local second = furnishings()[1] assert(#furnishings() == 1 and second ~= bakery and bakery.Parent == nil and #undo.done == 2 and second:GetAttribute("Seed") ~= bakery:GetAttribute("Seed") and list(second):find("shelf:bread"), list(second))

-- A piece of your own stands against the nearest wall and stays
look(vec(6, 8, 0), vec(8, 0, 4)) press("On a wall") press("Map") press("Put it where I'm looking") assert(panel("Look at a wall, then")) press("Against a wall") press("Chest") press("Put it where I'm looking") wait("It stays when") local chest = second:GetChildren()[#second:GetChildren()] assert(chest:GetAttribute("Piece") == "chest" and chest:GetAttribute("Own") and #undo.done == 3)
local c = chest:GetPivot() assert(math.abs(c.Position.X - (10 - 1.15)) < 0.01 and c.LookVector.X < -0.99, `the chest is at {c.Position.X}`) assert(panel("Take away: Chest")) refresh() press("Another layout") wait("pieces came.") local third = furnishings()[1] assert(third ~= second and chest.Parent == third) local mine = 0
for _, p in third:GetChildren() do if p ~= chest and p.Look.CanCollide then local q, r = p.Look.CFrame, p.Look.Size local u = q:PointToObjectSpace(c.Position) assert(math.abs(u.X) > r.X / 2 or math.abs(u.Z) > r.Z / 2, p.Name .. " stands on the chest") end end
look(vec(0, 5, 0), vec(-10, 5, 0)) press("On a wall") press("Shelf on the wall") press("Bottles") press("Put it where I'm looking") wait("It stays when") local hung = third:GetChildren()[#third:GetChildren()] assert(hung:GetAttribute("Piece") == "wallshelf:bottle" and not hung.Look.CanCollide and hung:GetPivot().LookVector.X > 0.99 and math.abs(hung:GetPivot().Position.X + 9.41) < 0.01, tostring(hung:GetPivot().Position.X)) press("Take away: Shelf on the wall") assert(hung.Parent == nil and panel("Gone."))

-- Another kind of room; emptying it
pick(third) press("Bookshop") wait("pieces came.") local books = furnishings()[1] assert(books:GetAttribute("Kind") == "books" and books:GetAttribute("Seed") == third:GetAttribute("Seed") and list(books):find("counter:book") and chest.Parent == books) press("Empty this room") assert(#furnishings() == 0 and panel("Undo brings the furniture back")) third.Parent = workspace.Furnishings

-- Every empty building asks with a list first, and leaves out what is furnished
WINDOWS = false local steps = #undo.done press("Every open building that is empty") assert(panel("Blacksmith: Forge") and not panel("Bakery: Bakery") and not panel("Battlemaster:") and not panel("House:") and #undo.done == steps) press("No") press("Every open building that is empty") press("Yes, furnish them") wait("came.") assert(#furnishings() == 2 and #undo.done == steps + 1) press("Every open building that is empty") assert(panel("No empty rooms"))
local forge = furnishings()[2] assert(list(forge):find("forge:10") and list(forge):find("anvil"), list(forge)) local lights = 0 for _, o in forge:GetDescendants() do if o.ClassName == "PointLight" then lights += 1 end end assert(lights > 0) for _, p in forge:GetChildren() do assert((p:GetPivot().Position - vec(60, 0, 0)).Magnitude < 16) end

-- A house without a keeper: look at its floor
refresh() look(vec(120, 8, 3), vec(121, 0, 0)) press("Furnish the room I'm looking at") wait("pieces came.") local home = furnishings()[3] assert(home.Name == "Room", home.Name) assert(home:GetAttribute("Kind") == "home" and home:GetAttribute("Look") == false) look(vec(120, 5, 0), vec(130, 5, 0)) press("Furnish the room I'm looking at") assert(panel("That is a wall")) look(vec(-200, 30, 0), vec(-190, 0, 0)) press("Furnish the room I'm looking at") wait("The place was not changed.") assert(#furnishings() == 3)

-- Keeping asks first and uploads each kind once
local all, kinds, files, chosen = 0, {}, 1, nil for _, m in furnishings() do for _, p in m:GetChildren() do all += 1 kinds[p:GetAttribute("Piece")] = p end end for _, p in kinds do for _, o in p:GetChildren() do if o.ClassName == "MeshPart" then files += 1 end end end
press(`Upload and keep {all} pieces`) assert(panel(`This uploads {files} files`) and #uploaded == 0, tostring(files)) press("No") press(`Upload and keep {all} pieces`) ALLOWED = true local where = furnishings()[1]:GetChildren()[1]:GetPivot().Position press("Yes, upload and keep") wait("Kept:") ALLOWED = false assert(#uploaded == files, `{#uploaded} files`)
local now = 0 for _, m in furnishings() do for _, p in m:GetChildren() do now += 1 assert(p.Archivable and p:GetAttribute("Kept") and p.Look.TextureID:find("rbxassetid://")) end end assert(now == all and panel("Everything is kept") and (furnishings()[1]:GetChildren()[1]:GetPivot().Position - where).Magnitude < 1e-6)
press("Another layout") wait("pieces came.") assert(panel("Upload and keep")) editing = false press("Empty this room") assert(panel("Stop the game first")) editing = true

-- Your own model for a piece: 2 wide, 4 high and 8 deep, off its pivot, with a script inside
local function mesh(name, parent, size) local m = make("Model") m.Name, m.Parent, m.WorldPivot = name, parent, frame(vec(300, 0, 0), 0) thing("MeshPart", "Mesh", m, vec(300, size.Y / 2, 50), size, { MeshId = "rbxassetid://7", MeshContent = {}, CanCollide = true }) make("Script").Parent = m return m end
local function part(p) return p:FindFirstChild("Mesh", true) end local function every(kind) local out = {} for _, m in furnishings() do for _, p in m:GetChildren() do if p:GetAttribute("Piece"):find(kind) == 1 then table.insert(out, p) end end end return out end
local function stands(p, w, h, d) local q, at = part(p), p:GetPivot() assert((q.Size - vec(w, h, d)).Magnitude < 0.01, `{q.Size.X} {q.Size.Y} {q.Size.Z}`) local u = at:PointToObjectSpace(q.CFrame.Position) assert(math.abs(u.X) + math.abs(u.Y - h / 2) + math.abs(u.Z) < 0.01, "off its place") return q end
A.CreateEditableMeshAsync = function(_, c) assert(not c.corners, "windows not seen") return { GetFaces = function() return { 1, 2, 3 } end, Destroy = function() end } end
refresh() pick(furnishings()[1]) press("Bookshop") wait("pieces came.") press("Against a wall") press("Tall shelf") local shelf = every("shelf")[1] assert(shelf and shelf:GetAttribute("Placeholder")) local before = shelf:GetPivot()
local count0, room0, steps0 = #every("shelf"), shelf.Parent, #undo.done services.Selection:Set({}) press("Use the selected model for every tall shelf") assert(panel("Select your model in Explorer") and #undo.done == steps0)
local import = mesh("whatever", workspace, vec(4, 7, 2)) pick(import) press("Use the selected model for every tall shelf") wait("in use.") assert(panel("1 script was left out") and panel(`{count0} pieces swapped`) and #undo.done == steps0 + 1 and import.Parent == workspace)
local store = services.ServerStorage:FindFirstChild("FurnitureModels") assert(store and store.shelf:GetAttribute("Triangles") == 3 and not store.shelf:FindFirstChild("Script", true)) assert(#every("shelf") == count0 and shelf.Parent == nil)
for _, p in every("shelf") do assert(not p:GetAttribute("Placeholder") and p.Archivable and p:GetAttribute("Kept")) local q = part(p) assert(q.Anchored and q.Size.X <= 4.01 and q.Size.Y > 3) stands(p, q.Size.X, q.Size.X * 7 / 4, q.Size.X / 2) end
local new for _, p in room0:GetChildren() do if p:GetAttribute("Piece"):find("shelf") == 1 and (p:GetPivot().Position - before.Position).Magnitude < 1 then new = p end end assert(new and math.abs(new:GetPivot().a - before.a) < 1e-6)
-- its back stays at the wall, whatever its depth
local function rear(p, deep) return p:GetPivot() * vec(0, 0, deep / 2) end assert((rear(new, part(new).Size.Z) - before * vec(0, 0, shelf:GetAttribute("Deep") / 2)).Magnitude < 0.01, "it left the wall")
press("Its own size") wait("It has its own size.") for _, p in every("shelf") do stands(p, 4, 7, 2) end press("Turn it a quarter") wait("Turned.") for _, p in every("shelf") do assert(math.abs(math.cos(part(p).CFrame.a - p:GetPivot().a)) < 0.01) end press("As big as the placeholder") wait("It fits")
-- a new layout uses it; one for a single kind of goods wins; back again
pick(room0) press("Another layout") wait("pieces came.") for _, p in every("shelf") do assert(part(p)) end
import.Name = "Tall shelf tools" local anvil, odd = mesh("anvil", workspace, vec(3, 3, 3)), mesh("Spaceship", workspace, vec(3, 3, 3)) services.Selection:Set({ import, anvil, odd }) press("Match models by name") assert(panel("Tall shelf tools: ") and panel("anvil: anvil") and panel("No piece is called: Spaceship")) press("Yes, use them") wait("2 models are in use") assert(store:FindFirstChild("shelf:tool") and store.anvil and store.shelf and #every("anvil") > 0 and part(every("anvil")[1]))
press("Back to the placeholder") wait("The placeholder is back.") assert(not store:FindFirstChild("shelf") and store:FindFirstChild("shelf:tool")) for _, p in every("shelf") do assert((part(p) ~= nil) == (p:GetAttribute("Piece") == "shelf:tool"), p.Name) end
-- by its id, and an empty one changes nothing
A.LoadAssetAsync = function(_, id) assert(id == 42, "no") return mesh("Loaded", nil, vec(2, 2, 2)) end local field for _, o in widget:GetDescendants() do if o.ClassName == "TextBox" then field = o end end local n = #undo.done field.Text = "41" field.FocusLost:Fire() wait("Model 41 could not be opened") assert(#undo.done == n and not store:FindFirstChild("shelf"))
for _, o in widget:GetDescendants() do if o.ClassName == "TextBox" then field = o end end field.Text = "https://create.roblox.com/store/asset/42/Name" field.FocusLost:Fire() wait("Your model is in use") assert(store:FindFirstChild("shelf")) local hollow = make("Model") hollow.Parent = workspace pick(hollow) n = #undo.done press("Use the selected model for every tall shelf") wait("There are no parts") assert(#undo.done == n and store:FindFirstChild("shelf"))
return `ok, {all} pieces of {files - 1} meshes`
