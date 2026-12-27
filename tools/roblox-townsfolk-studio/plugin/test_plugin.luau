-- The plugin's own buttons, then the script it puts in the place. GAME: is the place Wildbound?
math.randomseed(1) os.clock = function() clock += 0.01 return clock end
local uploaded, meshes, images, taken = {}, 0, 0, {}
function methods:GetAttribute(n) return D[self].props["@" .. n] end function methods:SetAttribute(n, v) assert(not D[self].dead) D[self].props["@" .. n] = v end
function methods:IsDescendantOf(o) local p = self.Parent while p do if p == o then return true end p = p.Parent end return false end
function methods:FindFirstAncestorOfClass(n) local p = self.Parent while p do if p.ClassName == n then return p end p = p.Parent end return nil end
function methods:GetPivot() local d = D[self] if d.class == "Model" then return d.props.PrimaryPart:GetPivot() end return if d.props.PivotOffset then d.props.CFrame * d.props.PivotOffset else d.props.Pivot or d.props.CFrame end
function methods:GetScale() return D[self].props.Scale or 1 end function methods:ScaleTo(s) D[self].props.Scale = s end
V.__unm = function(a) return a * -1 end V.__div = function(a, b) return a * (1 / b) end Vector3.one, Vector3.zero = vec(1, 1, 1), vec(0, 0, 0) task.spawn = go Vector2.zero = { 0, 0 }
local index = V.__index V.__index = function(v, k) if k == "Unit" then return v * (1 / v.Magnitude) end return index(v, k) end
CFrame.lookAt = function(a, b) local d = b - a assert(d.Magnitude > 0.5) return frame(a, math.atan2(-d.X, -d.Z)) end CFrame.fromOrientation = function(_, a) return frame(vec(0, 0, 0), a) end
local old = C.__index C.__index = function(c, k) if k == "Rotation" then return frame(vec(0, 0, 0), c.a) elseif k == "PointToObjectSpace" then return function(_, p) local d, s, o = p - c.Position, math.sin(c.a), math.cos(c.a) return vec(d.X * o - d.Z * s, d.Y, d.X * s + d.Z * o) end end return old(c, k) end
C.__add = function(c, v) return frame(c.Position + v, c.a) end
local function colour(r, g, b) return { r, g, b } end Color3.new = colour Color3.fromHex = function(h) assert(string.match(h, "^#%x%x%x%x%x%x$"), h) return { h } end
EVENTS.FocusLost, EVENTS.RenderStepped = true, true
local Content = { fromObject = function(o) return { object = assert(o) } end, fromUri = function(u) return { uri = u } end }
services.AssetService = {
	CreateEditableMesh = function() meshes += 1 local n, m = 0, { kind = "mesh", corners = 0, faces = 0 } local function add() n += 1 return n end
		function m:AddVertex(p) assert(p.X == p.X and p.Magnitude < 20, `corner {p.X} {p.Y} {p.Z}`) m.corners += 1 return add() end function m:AddNormal(p) assert(p.Magnitude > 0.5, "normal") return add() end function m:AddUV() return add() end function m:AddColor(c, a) assert(c[1] >= 0 and c[1] <= 1 and a == 1) return add() end
		function m:AddTriangle(a, b, c) assert(a and b and c) m.faces += 1 assert(m.faces <= 20000 and m.corners <= 60000, "too big for Roblox") return add() end function m:SetFaceNormals(_, l) assert(#l == 3) end m.SetFaceUVs, m.SetFaceColors = m.SetFaceNormals, m.SetFaceNormals function m:Destroy() m.gone = true end return m end,
	CreateEditableImage = function(_, o) images += 1 return { kind = "image", Size = o.Size, WritePixelsBuffer = function(_, _, _, b) assert(buffer.len(b) == 256 * 256 * 4) end } end,
	CreateMeshPartAsync = function(_, c) assert(c.uri or not c.object.gone) local p = make("MeshPart") p.Size = vec(1, 1, 1) return p end,
	CreateAssetAsync = function(_, object, kind, o) assert(ALLOWED, "uploaded without being asked") assert(o.Name:find("Townsfolk") and kind == (if object.kind == "mesh" then "AssetType.Mesh" else "AssetType.Image")) table.insert(uploaded, object) return Enum.CreateAssetResult.Success, 1000 + #uploaded end,
}
local tags = setmetatable({}, { __mode = "k" }) services.CollectionService = { AddTag = function(_, o, t) assert(t == "Townsfolk") tags[o] = true end, HasTag = function(_, o) return tags[o] == true end, GetTagged = function() local out = {} for _, o in game:GetDescendants() do if tags[o] then table.insert(out, o) end end return out end }
local selected = {} services.Selection = { SelectionChanged = signal(), Get = function() return selected end } services.Selection.Set = function(_, l) selected = l services.Selection.SelectionChanged:Fire() end local function pick(o) services.Selection:Set({ o }) end
for _, n in { "OnUndo", "OnRedo" } do services.ChangeHistoryService[n] = signal() end game.CreatorType, game.CreatorId = "CreatorType.User", 5
function methods:Raycast(from, d) local h = LAND.height(from.X, from.Z) if d.Y >= 0 then return nil end return { Position = vec(from.X, h, from.Z) } end
-- a town from Town Studio with an open bakery, an open building that is unknown to the jobs, and a closed house
local town = folder("Hill", workspace) town:SetAttribute("TownStudio", "Town 1")
for i, name in { "3 Bakery", "4 Mystery", "5 House" } do local m = make("Model") m.Name, m.Parent = name, town if i < 3 then local spot = thing("Part", "KeeperSpot", m, vec(i * 40, 22, 0)) spot:SetAttribute("Spot", "keeper") spot.CFrame = frame(vec(i * 40, 22, 0), i) end end
if GAME then
	local gc = folder("GameCore", services.ReplicatedStorage) folder("CreatureKit", services.ReplicatedStorage) folder("TurnKit", services.ReplicatedStorage) folder("Wilds", workspace) local spots = folder("Spots", folder("Town", workspace)) local data = folder("Data", gc)
	module("Vendors", data, function() return { general = { name = "General Store", stock = { {} } }, fern = { name = "Exotic Seeds", stock = { {} } }, helper = function() end } end)
	thing("Part", "GeneralStore", spots, vec(300, 21, 0)) thing("Part", "Pier", spots, vec(300, 21, 90)) local fern = make("Model") fern.Name, fern.Parent = "fern", folder("Outposts", workspace) for _, n in { "Supplies", "Special" } do local m = make("Model") m.Name, m.Parent = n, fern thing("Part", "Counter", m, vec(600, 22, if n == "Special" then 30 else 0)) end
	services.ServerScriptService = make("ServerScriptService") services.ServerScriptService.Parent = game local v = make("Script") v.Name, v.Source, v.Parent = "VendorServer", if VENDOR ~= "" then VENDOR else 'local Vendors = {}\nlocal function open() end\nlocal AT = require(script.Parent.World).spot("GeneralStore", CFrame.new(60, 1.5, 40))\n', services.ServerScriptService
end
start() widget.Enabled = true
local function panel(words) for _, o in widget:GetDescendants() do local t = D[o].props.Text if type(t) == "string" and t:find(words, 1, true) then return o end end return nil end
local function press(words) for _, whole in { true, false } do for _, o in widget:GetDescendants() do if o.ClassName == "TextButton" and (if whole then o.Text == words else o.Text:find(words, 1, true)) then o.Activated:Fire() return end end end error("no button " .. words) end
local function type_(name, words) for _, o in widget:GetDescendants() do if o.ClassName == "TextLabel" and tostring(D[o].props.Text):find(name, 1, true) then for _, b in o.Parent:GetChildren() do if b.ClassName == "TextBox" then b.Text = words b.FocusLost:Fire() return end end end end error("no field " .. name) end
local function wait(words) tick() if not panel(words) then local seen = {} for _, o in widget:GetDescendants() do local t = D[o].props.Text if type(t) == "string" and #t > 12 then table.insert(seen, t) end end error(`expected "{words}", the window says: {table.concat(seen, " | ")}`, 0) end end
local function folk() local out = {} for _, o in (workspace:FindFirstChild("Townsfolk") or folder("none")):GetChildren() do if o.ClassName == "Model" then table.insert(out, o) end end return out end

-- One person where you look: a preview, one undo step, nothing uploaded
camera.CFrame = frame(vec(0, 100, 0), 0, vec(0, 1, 0)) press("Add someone") assert(panel("Look at the ground") and #folk() == 0 and #undo.done == 0)
camera.CFrame = frame(vec(0, 100, 0), 0, vec(0.1, -1, 0)) press("Add someone") tick(1) press("Cancel") wait("Cancelled") assert(#folk() == 0 and #undo.done == 0)
press("Add someone") wait("This is a preview") assert(#undo.done == 1 and #uploaded == 0 and images == 1)
local one = folk()[1] assert(#folk() == 1 and one.Archivable == false and one.PrimaryPart.Name == "Stand" and math.abs(one:GetPivot().Position.Y - 20) < 1e-6, "not on the ground")
for _, n in { "Body", "Head", "Right", "Left", "Lids" } do local p = one[n] assert(p.Anchored and not p.CanCollide and not p.CanQuery and p:GetAttribute("Rest") and p:GetAttribute("Joint"), n) end assert(one.Stand.Talk.ActionText == "Talk" and one.Lids.Transparency == 1)
local mover = workspace.Townsfolk.Moves assert(mover.RunContext == "RunContext.Client" and mover.Source:find("RenderStepped"))

-- Changing them: stands where they stood, keeps their name and lines
local code = one:GetAttribute("Code") local name = one:GetAttribute("FolkName") type_("What they say", "Hello!  | How are you?") assert(one:GetAttribute("Lines") == "Hello!\nHow are you?") type_("Name", "Mossy") assert(one.Name:find("Mossy the ") and one.Stand.Talk.ObjectText == "Mossy")
one:ScaleTo(1.5) press("Hat") press("Pointed hat") wait("This is a preview") local two = folk()[1] assert(#folk() == 1 and two ~= one and one.Parent == nil and two:GetAttribute("Code"):find("%.wizard%.") and two:GetAttribute("Lines") == "Hello!\nHow are you?" and two:GetScale() == 1.5 and (two:GetPivot().Position - one:GetPivot().Position).Magnitude < 1e-6)
press("Clothes colour") press("3") wait("This is a preview") assert(string.split(folk()[1]:GetAttribute("Code"), ".")[11] == "2") press("Job") press("Guard") wait("This is a preview") local guard = folk()[1] assert(guard.Name == "Mossy the Guard" and #folk() == 1)
type_("Code (", "nonsense") assert(panel("That code isn't complete")) type_("Code (", code) wait("This is a preview") assert(folk()[1]:GetAttribute("Code") == code)
press("Stands at a desk") assert(not folk()[1].Stand:FindFirstChild("Talk")) press("Players talk to them") assert(folk()[1].Stand.Talk) press("Remove this person") assert(#folk() == 0 and panel("Click a person"))

-- Somebody for every empty place: asks with a list first, and never twice
local steps = #undo.done press("Someone for every empty place") wait("Bakery: Baker") assert(panel("Mystery: Shopkeeper") and not panel("House") and #undo.done == steps) press("No") assert(not panel("Bakery: Baker")) press("Someone for every empty place") tick() press("Yes, put them there") wait("came.")
local many = if GAME then 5 else 2 assert(#folk() == many and #undo.done == steps + 1, `{#folk()} people`) local bakers, desks = 0, 0 for _, m in folk() do if m.Name:find("the Baker") then bakers += 1 assert(math.abs(m:GetPivot().a - 1) < 1e-6, "looks the wrong way") end if m:GetAttribute("Desk") then desks += 1 assert(not m.Stand:FindFirstChild("Talk")) local at = m:GetPivot().Position assert(math.abs(at.Z % 30 - 2.8) < 1e-6, "not behind the desk") end end assert(bakers == 1 and desks == many - 2)
press("Someone for every empty place") wait(if GAME then "has somebody already" else "No empty places")

-- Keeping asks first, uploads each file once
press(`Upload and keep {many} people`) assert(panel(`This uploads {many * 4 + 2} files`) and #uploaded == 0) press("No") press(`Upload and keep {many} people`) ALLOWED = true press("Yes, upload and keep") wait("Kept:") assert(#uploaded == many * 4 + 2, `{#uploaded} files`) ALLOWED = false
for _, m in folk() do assert(m.Archivable and m:GetAttribute("Kept") and m.Head.TextureID:find("rbxassetid://")) end assert(panel("Everybody is kept"))

-- Shops
if GAME then
	local target = services.ServerScriptService.VendorServer local was = target.Source local seller for _, m in folk() do if m.Name:find("the Baker") then seller = m end end pick(seller) press("Exotic Seeds") assert(seller:GetAttribute("Shop") == "fern" and panel("once you press Link shops") and seller.Stand.Talk)
	press("Link shops") assert(target.Source == was) press("Yes, add them") wait("Linked.") assert(#target.Source > #was and services.ServerStorage.WildboundTools.ChangeLog.Source:find("Townsfolk Studio")) assert(not panel("Link shops"))
	local lines = string.match(target.Source, "(for _, folk in ipairs.-\nend)\n\nlocal AT") local opened = {} assert(loadLink(lines, { fern = { name = "Exotic Seeds" } }, function(id, n, stand) table.insert(opened, id .. n .. stand.Name) end)) assert(#opened == 1 and opened[1] == "fernExotic SeedsStand" and not seller.Stand:FindFirstChild("Talk"))
else assert(not panel("Shops")) end

-- The game: they move, look at a player who is near, and speak
local hero, said, step = make("Player"), {}, nil local character = make("Model") character.Parent = workspace hero.Character = character local near = folk()[1] thing("Part", "HumanoidRootPart", character, near:GetPivot() * vec(4, 2, -5)) camera.CFrame = frame(near:GetPivot().Position + vec(0, 5, 20))
services.Players = { LocalPlayer = hero } services.ProximityPromptService = { PromptTriggered = signal() } services.TextChatService = { DisplayBubble = function(_, p, t) table.insert(said, { p, t }) end } services.RunService.RenderStepped = { Connect = function(_, f) step = f end } local moved, turned = 0, nil workspace.BulkMoveTo = function(_, p, f) assert(#p == #f) moved = #p for i, q in p do if q == near.Head then turned = f[i].a end end end
clock += 100 runMoves() for _ = 1, 60 do clock += 0.05 step(0.05) end assert(moved >= 5 and moved % 5 == 0, "nobody moves") local want = near:GetPivot().a local off = turned - want assert(off < -0.4 and off > -1.4, `the head turns {off}`)
local prompt = make("ProximityPrompt") prompt.Parent = near.Stand local function use(p) services.ProximityPromptService.PromptTriggered:Fire(p, hero) end use(prompt) assert(#said == 1 and said[1][1] == near.Head and near:GetAttribute("Lines"):find(said[1][2], 1, true)) use(prompt) assert(#said == 1, "talks over itself") clock += 5 use(prompt) assert(#said == 2 and said[2][2] ~= said[1][2]) step(0.05)
if GAME then local desk for _, m in folk() do if m:GetAttribute("Desk") then desk = m end end local counter = thing("Part", "Desk", workspace, desk:GetPivot() * vec(0, 1, -3)) local p = make("ProximityPrompt") p.Parent = counter use(p) assert(#said == 3 and said[3][1] == desk.Head, "the one at the desk is silent") end
return `{#undo.done} undo steps, {#uploaded} files uploaded once, {moved // 5} people moving`
