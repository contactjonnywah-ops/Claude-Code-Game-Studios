-- Battle Stage Director against the game's own BattleScreen (KIT): the same places, sizes, camera and view as a real battle's first frame
function methods:GetBoundingBox() local low, high = vec(1e9, 1e9, 1e9), vec(-1e9, -1e9, -1e9) for _, p in self:GetDescendants() do if PARTS[p.ClassName] then local c, s = bounds(p) low = vec(math.min(low.X, c.X - s.X), math.min(low.Y, c.Y - s.Y), math.min(low.Z, c.Z - s.Z)) high = vec(math.max(high.X, c.X + s.X), math.max(high.Y, c.Y + s.Y), math.max(high.Z, c.Z + s.Z)) end end return CFrame.new((low + high) * 0.5), high - low end
function methods:HasTag() return false end function methods:ClearAllChildren() for _, c in self:GetChildren() do c:Destroy() end end methods.AddText = function() end
function methods:FindFirstAncestorWhichIsA(n) local o = self.Parent while o and o.ClassName ~= n do o = o.Parent end return o end
function methods:IsDescendantOf(o) local p = self.Parent while p do if p == o then return true end p = p.Parent end return false end
UDim2.new, UDim2.fromScale = function(a, b, c, d) return { a, b, c, d } end, function(x, y) return { x, y } end
local ray_ = methods.Raycast function methods:Raycast(from, d, params) -- what a slanting ray meets, too
	if d.X == 0 and d.Z == 0 then return ray_(self, from, d, params) end
	for t = 0, d.Magnitude, 0.5 do local p = from + d * (t / d.Magnitude) if p.Y < LAND.height(p.X, p.Z) then return { Position = p, Instance = terrain } end
		for _, o in parts(params) do local c, s = bounds(o) if math.abs(p.X - c.X) < s.X and math.abs(p.Y - c.Y) < s.Y and math.abs(p.Z - c.Z) < s.Z then return { Position = p, Instance = o } end end end
	return nil
end
camera.ViewportSize, camera.FieldOfView = vec(1920, 1080, 0), 70 os.date = function() return "2026-12-27 10:00" end

start() assert(panel("only works in your game's place") and not panel("Battle spot")) plugin.Unloading:Fire()
for _, o in widget:GetChildren() do o:Destroy() end D[widget].events, cache, studio.ThemeChanged.list, button.Click.list, plugin.Unloading.list = {}, {}, {}, {}, {}
local ck, dirs = kitWorld() realModels(ck, dirs) local data = folder("Data", services.ReplicatedStorage.GameCore) for name, f in REAL do module(name, data, f) end
local file = data.BattleScene file.Source = TEXT loaders.BattleScene = function(s) return compile(s.Source, "BattleScene")() end
local map, names = REAL.Mainland(), {} for _, z in REAL.WildZones() do names[z.id] = z.name end
-- Gentle land, and a spot for each zone at a creature ground, all turned differently
LAND.height = function(x, z) return 20 + 0.6 * math.sin(x / 40) + 0.5 * math.cos(z / 30) end
local arenas = folder("BattleArenas", workspace) local n = 0
for _, id in map.ids do n += 1 local a = map.areas[id][3] local p = vec(a[1], LAND.height(a[1], a[2]) + 1, a[2]) local s = thing("Part", id, arenas, p) s.CFrame = CFrame.lookAt(p, p + vec(math.cos(n), 0.05, math.sin(n))) s.Transparency, s.CanCollide = 1, false end
do local s = thing("Part", "arena", arenas, vec(0, 21, 0)) s.Transparency = 1 end

camera.CFrame = CFrame.lookAt(vec(0, 90, 0), vec(0, 20, -100)) local mine = camera.CFrame
start() widget.Enabled = true assert(#undo.done == 0 and file.Source == TEXT and not workspace:FindFirstChild("Battle Stage Director") and camera.CFrame == mine and camera.FieldOfView == 70, "opening changes nothing")
local function crew() return assert(workspace:FindFirstChild("Battle Stage Director"), "no stage"):GetChildren() end
local function close(a, b, most) return (a - b).Magnitude < (most or 1e-3) end
local function same(a, b) return close(a.Position, b.Position) and close(a.LookVector, b.LookVector) and close(a.UpVector, b.UpVector) end

-- What the game itself would show at this spot with this line-up
local Genome, Assembly, Species = require(dirs.Engine.Genome), require(ck.Assembly), require(dirs.Data.Species)
local function compare(spot, heroes, enemies, alpha, wide, high)
	local ids = {} for _, m in crew() do if m.Name ~= "Person" then table.insert(ids, m) end end assert(#ids == heroes + enemies, `{#ids} creatures`)
	local looks, view = {}, {} for i, m in ids do local side, slot = if i <= heroes then "hero" else "enemy", if i <= heroes then i else i - heroes local id for k, s in Species do if s.name == m.Name then id = k end end
		local key = if side == "enemy" then "o" .. slot else "h" .. slot looks[key], view[key] = Genome.encode(Genome.fromSpecies(id)), { side = side, slot = slot } end
	local was = camera.CFrame local fighters, cf, fov, scale = GAME(spot.CFrame, looks, view, { hero = heroes, enemy = enemies }, alpha, Genome, Assembly, compile(file.Source, "scene")(), { X = wide, Y = high })
	for i, m in ids do local f = fighters[if i <= heroes then "h" .. i else "o" .. i - heroes] assert(same(m:GetPivot(), f.model:GetPivot()), `{m.Name} {i} stands elsewhere`) local _, a = m:GetBoundingBox() local _, b = f.model:GetBoundingBox() assert(close(a, b), `{m.Name} {i} is another size`) assert(not m.Archivable) end
	assert(same(camera.CFrame, cf), "another camera") assert(camera.CFrame == was) return fov, scale
end
local cases = 0
for _, spot in arenas:GetChildren() do press(names[spot.Name] or "The town's arena") cases += 1 assert(math.abs(camera.FieldOfView - compare(spot, 3, 3, false, 1920, 1080)) < 1e-6) end assert(cases == 10)
press("Fernwild") local spot = arenas.fern
local function pick(after, words) local on for _, o in widget:GetDescendants() do if text(o) == after then on = true elseif on and o.ClassName == "TextButton" and text(o) == words then o.Activated:Fire() return end end error("no " .. words) end
for i, size in { "Small", "Huge", "Mixed", "Wolf-sized", "Huge" } do pick("Your creatures", tostring(i)) pick("Enemies", tostring(6 - i)) pick("Your creatures", size) pick("Enemies", size) compare(spot, i, 6 - i, false, 1920, 1080) end
press("The first is an alpha") compare(spot, 5, 1, true, 1920, 1080) local people = 0 pick("Players watching", "4") for _, m in crew() do if m.Name == "Person" then people += 1 end end assert(people == 4)

-- Another screen: as wide as the game shows it, with the game's panels where the game puts them
local hud = services.CoreGui.WildboundBattleScreen assert(hud.Enabled) local function box(words) for _, f in hud:GetDescendants() do if f.ClassName == "TextLabel" and f.Text == words then return f.Parent end end error("no box " .. words) end
for id, size in { Computer = { 1920, 1080 }, Tablet = { 1024, 768 }, Phone = { 844, 390 } } do press(id) local fov, s = compare(spot, 5, 1, true, size[1], size[2]) local shape, own = size[1] / size[2], 1920 / 1080 local tall = math.min(1, own / shape)
	assert(math.abs(math.tan(math.rad(camera.FieldOfView / 2)) * tall - math.tan(math.rad(fov / 2))) < 1e-9, id) local w, h = size[1] / s, size[2] / s local wide = math.min(1, shape / own)
	local m = box("Health list") assert(math.abs(m.Position[1] - ((1 - wide) / 2 + (w - 710) / w * wide)) < 1e-9 and math.abs(m.Position[2] + m.Size[2] - ((1 - tall) / 2 + (h - 136) / h * tall)) < 1e-9) assert(math.abs(box("Turn order").Size[2] - 112 / h * tall) < 1e-9) end press("Computer")
camera.CFrame = mine assert(not hud.Enabled, "the boxes are only for the battle camera") press("Battle camera") assert(hud.Enabled) press("Ordinary enemies") pick("Your creatures", "3") pick("Enemies", "3") pick("Your creatures", "Wolf-sized") pick("Enemies", "Wolf-sized")

local function said() local out = {} for _, o in widget:GetDescendants() do if o.ClassName == "TextLabel" then table.insert(out, text(o)) end end return table.concat(out, " | ") end
-- What is wrong is said: water, a wall before the camera, uneven land, a marker in the air, another zone
local good = spot.CFrame assert(panel("Battle spot") and not panel("The ground is uneven") and not panel("hides")) local wall = thing("Part", "Wall", workspace, (good * CFrame.new(5, 0, 26)).Position + vec(0, 8, 0), vec(8, 16, 8)) press("From above") press("Battle camera") assert(panel("Wall hides"), "a wall in the way") wall.CanCollide = false wall.Transparency = 1 press("Battle camera") assert(not panel("Wall hides")) wall:Destroy()
local flat = LAND.height LAND.height = function(x, z) return flat(x, z) + (x - good.Position.X) * 0.3 end press("Battle camera") assert(panel("The ground is uneven by"), said()) LAND.height = flat LAND.water = function() return 30 end press("Battle camera") assert(panel("Some of them stand in water"), said()) LAND.water = function() return nil end
spot.CFrame = good + vec(0, 9, 0) assert(panel("studs above the ground"), "Studio's own tools are followed") press("Put it on the ground") assert(math.abs(spot.Position.Y - flat(spot.Position.X, spot.Position.Z) - 1) < 1e-6 and not panel("above the ground") and #undo.done == 1) compare(spot, 3, 3, false, 1920, 1080)

-- Turning and dragging: one undo step each, everyone comes along
local before = spot.CFrame press("Left 15°") assert(#undo.done == 2 and math.abs(math.deg(math.acos(spot.CFrame.LookVector:Dot(unit(vec(before.LookVector.X, 0, before.LookVector.Z))))) - 15) < 1e-3 and close(spot.Position, before.Position) and spot.CFrame.RightVector:Dot(before.LookVector) > 0) compare(spot, 3, 3, false, 1920, 1080)
press("Drag it") assert(active == 1) local p = spot.Position local function ray(x, z) mouse.UnitRay = { Origin = vec(x, 500, z), Direction = vec(0, -1, 0) } end
ray(p.X + 3, p.Z) mouse.Button1Down:Fire() ray(p.X + 23, p.Z - 10) mouse.Move:Fire() assert(close(spot.Position, p) and #undo.done == 2, "not moved until you let go") mouse.Button1Up:Fire() local q = spot.Position
assert(#undo.done == 3 and math.abs(q.X - p.X - 20) < 0.06 and math.abs(q.Z - p.Z + 10) < 0.06 and math.abs(q.Y - flat(q.X, q.Z) - 1) < 1e-6) compare(spot, 3, 3, false, 1920, 1080) mouse.Button1Down:Fire() mouse.Button1Up:Fire() assert(#undo.done == 3) press("Stop dragging") assert(active == 0)
undo.open = "busy" press("Right 5°") undo.open = nil assert(panel("Nothing was changed. Studio is busy") and close(spot.Position, q)) press("Check every spot") assert(panel("Fernwild: ") and panel("The town's arena: "))

-- The shared camera: tried here, saved for all only after a second yes, taken back
press("The camera (shared") assert(file.Source == TEXT and not panel("Save this camera")) slide("Lens", 0.5) assert(panel("Lens: how much it sees: 60°") and math.abs(camera.FieldOfView - 60) < 1e-6 and file.Source == TEXT) slide("Camera: how high", 0.625) local low = camera.CFrame.Position.Y
press("Save this camera") assert(file.Source == TEXT and panel("all 10 battle spots")) press("No") assert(file.Source == TEXT) press("Save this camera") press("Yes, change all") assert(panel("Saved for every battle spot")) local saved = file.Source local now = compile(saved, "saved")() assert(now.FOV == 60 and now.CAMERA.from[2] == 23 and now.CAMERA.from[1] == 7 and now.CAMERA.to[3] == -6)
assert(math.abs(camera.FieldOfView - compare(spot, 3, 3, false, 1920, 1080)) < 1e-6 and camera.CFrame.Position.Y == low) press("Take the saved camera back") assert(file.Source == TEXT and math.abs(camera.FieldOfView - 50) < 1e-6) slide("Looks at: how high", 1) assert(panel("Save this camera")) press("Put it back as it was") assert(not panel("Save this camera"))

-- Put away: your own view, and nothing left
press("Put away") assert(camera.CFrame == mine and camera.FieldOfView == 70 and not hud.Enabled and not workspace:FindFirstChild("Battle Stage Director")) press("Battle camera") widget.Enabled = false assert(camera.CFrame == mine and not workspace:FindFirstChild("Battle Stage Director")) plugin.Unloading:Fire() assert(not services.CoreGui:FindFirstChild("WildboundBattleScreen"))
return `10 spots and 6 line-ups stand, look and are framed as in the game's own battle screen, on 3 screens\1{saved}`
