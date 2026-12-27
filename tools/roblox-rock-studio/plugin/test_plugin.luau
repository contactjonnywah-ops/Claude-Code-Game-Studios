-- What Rock Studio needs besides the stand-in of ../../roblox-tree-studio/plugin/test_plugin.luau
Vector3.zAxis = vec(0, 0, 1) local AS = services.AssetService AS.CreateSurfaceAppearanceAsync = function(_, o) assert(o.ColorMap.object.kind == "image" and o.RoughnessMap.object.kind == "image" and (not o.EmissiveMask or o.EmissiveMask.object.kind == "image")) local s = make("SurfaceAppearance") s.ColorMap, s.EmissiveMaskContent = o.ColorMap, o.EmissiveMask return s end
local meshPart = AS.CreateMeshPartAsync AS.CreateMeshPartAsync = function(a, c, o) assert(o.CollisionFidelity == Enum.CollisionFidelity.Hull) return meshPart(a, c) end
START.EmissiveStrength, START.Size, START.Transparency = 1, START.Size, START.Transparency or 0
local far = V.__index V.__index = function(v, k) if k == "Dot" then return function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end end return far(v, k) end
local function mixed(make) return function(...) local c = make(...) c.Lerp = function(a, b, t) return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t) end return c end end for _, n in { "new", "fromRGB", "fromHex", "fromHSV" } do Color3[n] = mixed(Color3[n]) end
function methods:GetExtentsSize() return self.Mesh.Size end
--- the plugin
local function start() go(function() loaders.RockStudio(pluginScript) end) end local gold
if GAME then
	local gc = folder("GameCore", services.ReplicatedStorage) folder("CreatureKit", services.ReplicatedStorage) folder("TurnKit", services.ReplicatedStorage) folder("Wilds", workspace) folder("Town", workspace)
	local data = folder("Data", gc) module("Mainland", data, function() return { AREA = 75, ids = { "meadow" }, areas = { meadow = { { 1500, 0 } } }, trees = { meadow = { { 1300, 0 } } }, forage = {}, posts = {}, signs = {}, bridges = {}, causeway = { 90000, 0, 5, 90100, 0, 5 } } end) module("Caves", data, function() return { HALF = 236, list = {} } end) module("WildZones", data, function() return { { id = "meadow", name = "Meadowlands" } } end)
	gold = make("Model") gold.Name, gold.WorldPivot, gold.Parent = "gold_vein", CFrame.new(), folder("Nodes", folder("GameAssets", services.ReplicatedStorage)) thing("MeshPart", "Mesh", gold, vec(0, 2, 0), vec(5, 4, 5))
end
start() widget.Enabled = true
local function panel(words) for _, o in widget:GetDescendants() do local t = D[o].props.Text if type(t) == "string" and string.find(t, words, 1, true) then return o end end return nil end
local function press(words) for _, whole in { true, false } do for _, o in widget:GetDescendants() do if o.ClassName == "TextButton" and (if whole then o.Text == words else string.find(o.Text, words, 1, true)) then o.Activated:Fire() tick() return end end end error("no button " .. words) end
local function code() for _, o in widget:GetDescendants() do if o.ClassName == "TextBox" and string.find(o.Text, "ROCK1:", 1, true) then return o end end error("no code") end
local function status() for _, o in widget:GetDescendants() do local t = D[o].props.Text if type(t) == "string" and string.find(t, "not changed", 1, true) then return t end end return "" end
local function saw(words) assert(panel(words), `the window doesn't say "{words}" {status()}`) end
local function made() local out = {} for _, o in workspace:GetChildren() do if o.ClassName == "Model" and o:GetAttribute("RockCode") then table.insert(out, o) end end return out end
local Rock, Shapes = require(pluginScript.Rock), require(pluginScript.Shapes) local S = Rock.S
assert((panel("Wildbound's mine") ~= nil) == GAME)

-- put where you look; another kind; the code, there and back; one step of undo for each
camera.CFrame = { Position = vec(0, 60, 0), LookVector = vec(0, -1, 0), RightVector = vec(1, 0, 0) } press("Put it where I'm looking") saw("This is a preview")
local rock = made()[1] assert(#made() == 1 and rock.Mesh:FindFirstChildOfClass("SurfaceAppearance") and #undo.done == 1 and not rock.Archivable) assert(rock:GetPivot().Position.Y == 20)
local foot = rock.Mesh.CFrame.Position.Y - rock.Mesh.Size.Y / 2 assert(foot < 20.05 and foot > 17.5, "the rock doesn't lie on the ground")
if not GAME and not PAINT then press("Amber Deposit") late() assert(#made() == 1 and made()[1] ~= rock) rock = made()[1] assert(Rock.read(rock:GetAttribute("RockCode")).kind == "amber_deposit" and rock:FindFirstChild("Glass") and rock.Mesh.SurfaceAppearance.EmissiveMaskContent)
	local text = code() assert(text.Text == rock:GetAttribute("RockCode")) for kind in S.ROCKS do local d = S.design(kind, 3) d.width = 5.5 local again = Rock.read(Rock.code(d)) for k, v in d do assert(again[k] == v, k) end end
	assert(Rock.read("ROCK1:nonsense") == nil and Rock.read("TREE1:e30=") == nil) text.Text = "ROCK1:!!" text.FocusLost:Fire() saw("isn't a rock code")
	local wild = Shapes.clean({ kind = "rock", width = 1e9, height = 0 / 0, light = "red", body = "x", ores = 5, seed = -3 }) assert(wild.width == S.SLIDERS.width[3] and wild.height == S.design("rock", 1).height and wild.light == S.design("rock", 1).light and wild.body == "boulder" and wild.seed == 1)
	code().Text = Rock.code(S.design("gold_vein", 5)) code().FocusLost:Fire() late() rock = made()[1] assert(Rock.read(rock:GetAttribute("RockCode")).seed == 5) end

-- struck: the pieces fly, come to rest on the ground, and it stands there again
local count = 0 if not GAME and not PAINT then local before = #undo.done press("Strike it until it breaks") saw("It takes") local rig = workspace:FindFirstChild("BreakingRock") assert(rig and rock.Mesh.LocalTransparencyModifier == 1 and not rig.Archivable) count = #rig:GetChildren() assert(count >= 10, count)
	local from = {} for i, p in rig:GetChildren() do from[i] = p.CFrame.Position end local hits = S.strikes(S.design("gold_vein", 5), S.pickFor("gold_vein")) local seconds = 0.4 + hits * 0.7 + 5
	for i = 1, math.floor((seconds - 1.1) * 30) do beats:Fire(1 / 30) end local moved = 0 for i, p in rig:GetChildren() do local at = p.CFrame.Position moved += if (at - from[i]).Magnitude > 1 then 1 else 0 assert(at.Y > 19.5 and at.Y < 20 + 6, `a piece at {at.Y}`) end assert(moved > count * 0.7, `{moved} of {count} moved`)
	for _ = 1, 60 do beats:Fire(1 / 30) end assert(not workspace:FindFirstChild("BreakingRock") and rock.Mesh.LocalTransparencyModifier == 0 and #beats.list == 0 and #undo.done == before) end

-- a set of variations; uploaded only after a yes; painted, rubbed out, mixed like a mine
if PAINT then saw("6. Paint rocks") saw("Make a set first") local h = code().Text local sets, was = services.ServerStorage, #uploaded press("Make a set where I'm looking") saw("Click one of them")
	local row = workspace.RockSetPreview:GetChildren() assert(#row == 5 and not workspace.RockSetPreview.Archivable) local seen = {} for _, t in row do local text = t:GetAttribute("RockCode") assert(not seen[text]) seen[text] = true end assert(row[1]:GetAttribute("RockCode") == h)
	services.Selection:Set({ row[3] }) for k, v in Rock.read(row[3]:GetAttribute("RockCode")) do assert(Rock.read(code().Text)[k] == v, k) end
	for _ = 1, 2 do local r = workspace.RockSetPreview:GetChildren() r[#r].Parent = nil end services.Selection:Set({ row[2] })
	press("Upload and keep these 3") saw("This uploads") assert(#uploaded == was)
	ALLOWED = true press("Yes, keep the set") ALLOWED = false saw("ready for the brush")
	assert(not workspace:FindFirstChild("RockSetPreview")) local kept = sets.RockSets:GetChildren()[1] assert(kept.Name == "Rock set 1", kept.Name) assert( #kept:GetChildren() == 3, `{#kept:GetChildren()} kept`) assert(kept:GetChildren()[1].Mesh.CanCollide, "not solid")
	local function stroke(x0, x1) mouse.UnitRay = { Origin = vec(x0, 200, 0), Direction = vec(0, -1, 0) } mouse.Move:Fire() mouse.Button1Down:Fire() for x = x0, x1, 5 do mouse.UnitRay = { Origin = vec(x, 200, 0), Direction = vec(0, -1, 0) } tick(1) end mouse.Button1Up:Fire() tick() end
	local function painted() local f = workspace:FindFirstChild("PaintedRocks") return if f then f:GetChildren() else {} end local steps = #undo.done
	press("Paint") saw("Drag over the ground") stroke(1000, 1100) if GAME and panel("Nothing has changed yet") then assert(#painted() == 0) press("Paint these") end saw("Painted") local all = painted() assert(#all > 8 and #undo.done == steps + 1, `{#all} rocks`)
	for i, a in all do assert((a.WorldPivot.Position - house).Magnitude > 13) assert(a.Scale >= 0.59 and a.Scale <= 1.41 and not a:GetAttribute("RockCode") and a.WorldPivot.Position.Y < 20.01 and a.WorldPivot.Position.Y > 17) for j = 1, i - 1 do assert((a.WorldPivot.Position - all[j].WorldPivot.Position).Magnitude >= 9, "too close") end end
	press("Rub out") stroke(1000, 1005) if panel("Take away these") then press("Take away these") end assert(#painted() < #all and #painted() > 0) press("Paint") local n = #painted() if GAME then stroke(1480, 1520) saw("close to a creature ground") assert(#painted() == n) end
	-- on a slope it leans that way, half as far when asked for half
	local Brush = require(pluginScript.Brush) local model = kept:GetChildren()[1] local up = vec(0.5, math.sqrt(0.75), 0) for _, e in { { 0, 0 }, { 1, 0.5 } } do local got = Brush.new({ { name = "a", trees = { model } } }, { radius = 30, gap = 9, small = 1, big = 1, steepest = 60, clumps = 0, lean = e[1], share = { a = 1 } }, function() return nil end)
		local ray = methods.Raycast methods.Raycast = function(...) local r = ray(...) if r then r.Normal = up end return r end got:dab({ Position = vec(9000, 20, 9000), Instance = terrain, Normal = up }) methods.Raycast = ray assert(#got.spots > 0) for _, s in got.spots do assert(math.abs(s.frame.u.X - e[2]) < 1e-6, `leans {s.frame.u.X}`) end end
	do local other = kept:Clone() other.Name, other.Parent = "Copper Vein set 1", sets.RockSets press("Rub out") press("The Quarry") saw("How much Copper Vein set 1") saw("How much Rock set 1") press("Crystal Depths") saw("None of your sets") press("Fossil Cliffs") saw("How much Rock set 1") end
	press("Put away") saw("put away") return `{#all} rocks painted, {#uploaded} files uploaded` end

-- kept: only after a yes, and only once
if GAME then press("Gold Vein") late() end rock = made()[1]
assert(#uploaded == 0) press("Upload and keep") saw("This uploads 4 files") ALLOWED = true press("Yes, keep it") saw("Kept: it is saved") assert(#uploaded == 4 and #made() == 1) rock = made()[1] assert(string.find(rock.Mesh.SurfaceAppearance.ColorMap, "rbxassetid://") and rock.Archivable and rock.Mesh.CanCollide)
press("Leave this one") assert(#made() == 2) services.Selection:Set({ rock.Mesh }) saw("This rock is kept") ALLOWED = false
if not GAME then return `{meshes} meshes, {images} pictures, {#uploaded} files uploaded, {count} pieces` end

-- into the mine: as wide as the game's own; and back
local nodes = services.ReplicatedStorage.GameAssets.Nodes press("Make this the game's Gold Vein") saw("Everything is uploaded already") press("Yes, replace it") saw("Gold Vein is this rock now")
local new = nodes.gold_vein assert(new ~= gold and gold.Parent.Name == "BeforeRockStudio" and new:GetAttribute("Design") and new:GetChildren()[1].Name == "Mesh") assert(math.abs(math.max(new.Mesh.Size.X, new.Mesh.Size.Z) - 5) < 0.01, "not as wide") local size = new:GetAttribute("Size")
press("Bring the game's own Gold Vein back") assert(nodes.gold_vein == gold) for _ = 1, 2 do press("Make this the game's Gold Vein") press("Yes, replace it") assert(math.abs(nodes.gold_vein:GetAttribute("Size") - size) < 1e-9 and #uploaded == 4) end press("Copy summary for Claude") assert(string.find(panel("were made by the plugin").Text, "Nothing else in the game was changed"))
services.StarterPlayer = make("StarterPlayer") services.StarterPlayer.Parent = game press("Put the breaking into the game") press("Yes, put it in") saw("is missing") assert(not services.ReplicatedStorage:FindFirstChild("RockKit")) -- a game without the script: nothing happens

-- players: the kit in the game, on one player's device
local kit = folder("RockKit", services.ReplicatedStorage) for _, n in { "Lists", "core", "Shapes", "Upload", "Crumble" } do pluginScript[n]:Clone().Parent = kit end
local mine, effects = folder("Mine", workspace), folder("Effects", workspace) local function stand(kind, x, n) local m = nodes[kind]:Clone() m:PivotTo(CFrame.new(x, 20, 0)) m.Name = `Rock_1_{n}` m:SetAttribute("Kind", kind) m.Parent = mine return m end local one = stand("gold_vein", 12, 3)
local Crumble = require(kit.Crumble) local d, def = { zone = 1, node = 3, kind = "gold_vein", at = CFrame.new(12, 20, 0) }, { color = { 240, 190, 60 } } Crumble.start() assert(Crumble.crack(d, def, effects) == nil, "nothing is ready yet: the game does it")
for _ = 1, 4000 do tick(1) end assert(warned == nil, warned) local r = Crumble.crack(d, def, effects) assert(r and r.model == one and one.Mesh.LocalTransparencyModifier == 1 and #r.pieces == r.total and r.total >= 10 and #effects:GetChildren() == r.total)
local low, high = vec(999, 999, 999), vec(-999, -999, -999) for _, p in r.pieces do assert(p.Anchored and not p.CanCollide and p:FindFirstChildOfClass("SurfaceAppearance") and r.home[p] == p.CFrame) local at, h = p.CFrame.Position, p.Size * 0.5 low, high = vec(math.min(low.X, at.X - h.X), math.min(low.Y, at.Y - h.Y), math.min(low.Z, at.Z - h.Z)), vec(math.max(high.X, at.X + h.X), math.max(high.Y, at.Y + h.Y), math.max(high.Z, at.Z + h.Z)) end
local box, at = one.Mesh.Size, one.Mesh.CFrame.Position assert((high - low - box).Magnitude < 0.05 and ((high + low) * 0.5 - at).Magnitude < 0.05, "the pieces don't fill the rock") assert(r.pieces[r.total].CFrame.Position.Y > r.pieces[1].CFrame.Position.Y, "the top doesn't go first")
-- a rock painted for another layout is left to the game
nodes.gold_vein:SetAttribute("Charts", 99) assert(Crumble.crack({ zone = 1, node = 1, kind = "copper_vein", at = d.at }, def, effects) == nil)
return `{meshes} meshes, {images} pictures, {#uploaded} files uploaded, {r.total} pieces for players`
