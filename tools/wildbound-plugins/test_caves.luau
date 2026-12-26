-- Cave Editor in one of the game's caves (KIT), its rocks standing as CaveBuilder.fill puts them; the game's own Mine and Visuals pick and show them
os.time = function() return 1e9 end
local function euler(x, y, z) local cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
	return CFrame.fromMatrix(vec(0, 0, 0), vec(cy * cz, sx * sy * cz + cx * sz, sx * sz - cx * sy * cz), vec(-cy * sz, cx * cz - sx * sy * sz, cx * sy * sz + sx * cz), vec(sy, -sx * cy, cx * cy)) end CFrame.Angles = euler
local enums = Enum Enum = setmetatable({}, { __index = function(_, k) if k == "Material" then return setmetatable({}, { __index = function(_, n) return "Material." .. n end }) end return enums[k] end })
for k, v in { Archivable = true, Anchored = false, CanTouch = true, CanQuery = true, CastShadow = true, PivotOffset = CFrame.new(), CFrame = CFrame.new(), lines = 0, texts = 0 } do START[k] = v end
function methods:IsDescendantOf(o) local p = self.Parent while p do if p == o then return true end p = p.Parent end return false end function methods:PivotTo(c) local was = D[self].props.Pivot or CFrame.new() for _, p in self:GetDescendants() do if PARTS[p.ClassName] then p.CFrame = c * was:ToObjectSpace(p.CFrame) end end self.Pivot = c end
for _, n in { "Clear", "AddPath", "AddLine", "AddText" } do methods[n] = function(self) assert(self.ClassName == "WireframeHandleAdornment") if n == "Clear" then self.lines, self.texts = 0, 0 elseif n == "AddText" then self.texts += 1 else self.lines += 1 end end end
local picked = {} services.Selection = { SelectionChanged = signal(), Get = function() return picked end } services.Selection.Set = function(_, l) picked = l services.Selection.SelectionChanged:Fire() end
local mouse, active = { Button1Down = signal(), Button1Up = signal(), Move = signal() }, 0 plugin.GetMouse = function() return mouse end plugin.Activate = function() active += 1 end plugin.Deactivation = signal() plugin.Deactivate = function() active -= 1 plugin.Deactivation:Fire() end
start() assert(panel("only works in your game's place") and not panel("The Quarry")) plugin.Unloading:Fire()
for _, o in widget:GetChildren() do o:Destroy() end D[widget].events, cache, studio.ThemeChanged.list, button.Click.list, plugin.Unloading.list = {}, {}, {}, {}, {}
local kitf = folder("CreatureKit", services.ReplicatedStorage) folder("TurnKit", services.ReplicatedStorage) folder("Town", workspace) folder("Wilds", workspace)
local gc = folder("GameCore", services.ReplicatedStorage) local under = { ["GameCore/Data"] = folder("Data", gc), ["GameCore/Engine"] = folder("Engine", gc), GameCore = gc, ["CreatureKit/Engine"] = folder("Engine", kitf) }
local function real_(s) return assert(compile("local script, require, game, Instance, Color3, Vector3, CFrame, Enum = ... " .. s.Source, s.Name))(s, require, game, Instance, Color3, Vector3, CFrame, Enum) end
for path, code in FILES do local at, n = path:match("^(.*)/([^/]+)$") module(n, under[at], real_).Source = code loaders[at:match("[^/]+$") .. "/" .. n] = nil end

local Cave, Walk = require(pluginScript.Cave), require(pluginScript.Walk) local world = Cave.game() local def, zone = world.caves.list[ONLY], world.zones[ONLY] local floors = world.caves.FLOORS
start() widget.Enabled = true press(zone.name) assert(panel("is missing, so there is nothing to edit") and #undo.done == 0)
local mine = folder("Mine", workspace) local cave = folder("Cave_" .. def.id, mine) local rocks = folder("Rocks", cave) folder("Scenery", cave) folder("WayIn", cave)
local plan, clear = SHAPE(def) local ray = RaycastParams.new() ray.FilterType, ray.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { terrain }
for n, s in plan.spots do local at = vec(s.x, s.y, s.z) -- as CaveBuilder.fill
	if s.nx then local out = vec(s.nx, s.ny, s.nz) local hit = workspace:Raycast(at + out * 5, out * -10, ray) at = CFrame.lookAt(if hit then hit.Position else at, (if hit then hit.Position else at) + out) * euler(-math.pi / 2, 0, 0) * CFrame.new(0, -0.5, 0)
	else local hit = workspace:Raycast(at + vec(0, 6, 0), vec(0, -14, 0), ray) at = CFrame.new(if hit then hit.Position else at) end
	local p = thing("Part", "RockSpot", rocks, vec(0, 0, 0), vec(3, 3, 3)) p.CFrame = at p:SetAttribute("Depth", s.depth) p:SetAttribute("Find", s.find or false) p:SetAttribute("Order", n) end
STRICT = true
local function settle(words) for _ = 1, 4000 do if panel(words) then return end tick(1) end error("never: " .. words .. " / " .. (panel("rocks. ") and text(panel("rocks. ")) or "")) end
local function count(words) local n = 0 for _, o in widget:GetDescendants() do if o.ClassName == "TextButton" and shown(o) and text(o):find(words, 1, true) then n += 1 end end return n end

-- Every rock of today is good, and there are 91 with three finds
press(zone.name) settle(" rocks, all good") assert(panel("91 rocks, all good.") and panel("All 91 rocks are good") and #undo.done == 0) local marks = services.CoreGui.WildboundCaveMarks assert(not marks.Archivable)
local finds, per = 0, { 0, 0, 0 } for _, s in plan.spots do if s.find then finds += 1 assert(s.depth > 1) else per[s.depth] += 1 end end assert(finds == 3) for i = 1, 3 do assert(panel(`Floor {i}, {def.names[i]}: {per[i]} rocks`)) end
local dots = 0 for _, o in marks:GetChildren() do if o.ClassName == "SphereHandleAdornment" then dots += 1 end end assert(dots == 91 and marks:GetChildren()[1].texts == 91 and marks:GetChildren()[2].lines == 0)
local spots, walk = Cave.spots(cave), Walk.new(def, cave, function() end) local stand = Walk.reach(walk, spots[1].foot, spots[1].up)

-- What they give: as mining them all with the game's own Mine, without luck
local gives, sums = Cave.gives(world, ONLY, spots), { {}, {}, {} } local best for id, p in world.Mine.pickaxeById do p.luck = 0 if not best or p.tier > best.tier then best = p end end local ROUNDS = 60
for try = 1, ROUNDS do local z = world.Mine.newZone(ONLY, world.Rng.new(try * 101), spots) local profile = { tools = { pickaxe = best.id }, skills = { xp = {}, perks = {} }, discoveries = {}, stats = {}, inventory = {}, items = {}, storage = {}, bag = {} } local session, now = { rng = world.Rng.new(try * 77) }, 0
	for i, node in z.nodes do if not node.find then repeat now += 100 profile.skills.xp = {} local r = world.Mine.hit(profile, session, z, i, now) assert(r.status == "hit" or r.status == "broken", r.status) until r.status == "broken" node.respawnAt = nil end end
	for i, node in z.nodes do if not node.find then node.hp = 1 profile.skills.xp = {} local r = world.Mine.hit(profile, session, z, i, now + i * 100) for item, n in r.drops do local name = world.items[item].name sums[node.depth][name] = (sums[node.depth][name] or 0) + n / ROUNDS end end end end
for depth, floor in gives do assert(floor.rocks == per[depth]) for _, each in floor.gives do local real_ = sums[depth][each[1]] or 0 if each[2] > 4 then assert(math.abs(real_ - each[2]) < each[2] * 0.3 + 1, `floor {depth} {each[1]}: {each[2]}, really {real_}`) end end end

-- Going there: a player's eyes, in the open, looking at it
press("Floor 2") local eye = workspace.CurrentCamera.CFrame assert(clear(eye.Position.X, eye.Position.Y, eye.Position.Z) > 0 and #picked == 1 and picked[1]:GetAttribute("Depth") == 2 and panel(`Floor 2, rock 1 of {per[2]}`) and panel("It can be reached on foot")) press("Hidden finds") assert(picked[1]:GetAttribute("Find") and panel("1 of 3"))
press("Players see them") local shown_ = workspace:FindFirstChild("Cave Editor rocks") assert(#shown_:GetChildren() == 91 and not shown_.Archivable) for _, m in shown_:GetChildren() do assert(m.Name == zone.find or world.nodes[m.Name]) end press("Dots") assert(not workspace:FindFirstChild("Cave Editor rocks"))

-- Adding: from where a player stands, at a wall, the floor and the ceiling
local tried, added = {}, 0 press("Add") assert(active == 1) local wait_ = 0
local function point(at, way) mouse.UnitRay = { Origin = at, Direction = way.Unit } mouse.Move:Fire() end
local open_ = {} for _, box in walk.boxes do for _, at in box do local ok = true for _, s in spots do ok = ok and (s.foot - at).Magnitude > 22 end if ok and clear(at.X, at.Y + 5, at.Z) > 1 then table.insert(open_, at) end end end table.sort(open_, function(a, b) return a.X * 3 + a.Z < b.X * 3 + b.Z end) assert(#open_ > 20, #open_)
for n = 1, #open_, 7 do local eye = open_[n] + vec(0, 5, 0) for name, way in { floor = vec(0.3, -1, 0.1), wall = vec(1, 0.05, 0.2), ceiling = vec(0.05, 1, 0) } do if not tried[name] then point(eye, way) local good = panel("Good here, on floor") if good then local ghost = workspace["Cave Editor rocks"]:GetChildren()[1] local up = ghost.Pivot.UpVector
	if name == "floor" and up.Y == 1 or name == "wall" and math.abs(up.Y) < 0.5 or name == "ceiling" and up.Y < -0.7 then local before = #undo.done mouse.Button1Down:Fire() added += 1 tried[name] = picked[1] assert(#undo.done == before + 1 and #rocks:GetChildren() == 91 + added and panel("Added.") and not panel("Look at these")) local new = picked[1]
		assert(new:GetAttribute("Order") == 91 + added and new.CFrame.UpVector:Dot(up) > 0.999 and new.Size.X == 3 and new.Shape == Enum.PartType.Ball and new:GetAttribute("Find") == false and clear(new.Position.X + up.X * 3, new.Position.Y + up.Y * 3, new.Position.Z + up.Z * 3) > 0) break end end end end end
assert(tried.floor and tried.wall and (tried.ceiling or def.id == "crystal" or def.id == "cliffs"), "a kind of place wasn't found")
-- Not on top of another; and never out of reach
local first = tried.wall point(first.Position + first.CFrame.UpVector * 6, first.CFrame.UpVector * -1) assert(panel("Here it stands in another rock")) local n = #rocks:GetChildren() mouse.Button1Down:Fire() assert(#rocks:GetChildren() == n and panel("Not here")) point(vec(def.x, def.y + 300, def.z) , vec(0, 1, 0)) mouse.Button1Down:Fire() assert(panel("There is no ground there"))
-- Moving: click it, then where it goes
local wall, other = tried.wall, tried.floor press("Move") point(wall.Position + wall.CFrame.UpVector * 6, wall.CFrame.UpVector * -1) mouse.Button1Down:Fire() assert(picked[1] == wall and panel("Now click where it goes")) local was = wall.CFrame.Position
local moved for n = #open_, 1, -5 do point(open_[n] + vec(0, 5, 0), vec(0.3, -1, 0.1)) if panel("Good here") and (open_[n] - was).Magnitude > 40 then mouse.Button1Down:Fire() moved = true break end end assert(moved and (wall.Position - was).Magnitude > 20 and #rocks:GetChildren() == n and wall:GetAttribute("Order") and active == 1)

-- Changing the selected one; Studio's own tools; and something out of reach
press("Put away") assert(active == 0) press("Make it a hidden find") assert(wall:GetAttribute("Find") == true and wall.Color == Cave.FIND) press("Make it an ordinary rock") local depth = wall:GetAttribute("Depth") press("Add more like it") assert(active == 1 and panel("What the new rock gives")) press("Put away")
wall.CFrame = wall.CFrame + vec(0, 25, 0) tick(1) tick(1) assert(panel("Look at these (1)") and marks:GetChildren()[2].lines == 1 and count(`Floor {depth}: `) == 1, "a moved rock wasn't noticed") STRICT = false press("Turn it to face out") STRICT = true assert(undo.done[#undo.done]:find("Commit") and (panel("grows straight out") or panel("stayed as they were"))) wall:SetAttribute("Depth", depth % 3 + 1) tick(1) tick(1) assert(panel("Look at these"), `depth {depth}: {Cave.problem(world, def, walk, Cave.spots(cave), Cave.spots(cave)[#Cave.spots(cave) - 1])}, {text(panel("rocks are good") or widget)}`)
local spot = spots[5] local cut = Cave.problem(world, def, walk, {}, { foot = spot.foot - spot.up * 4, up = spot.up, depth = spot.depth }) assert(cut) assert(Cave.problem(world, def, walk, {}, { foot = spot.foot, up = spot.up, depth = spot.depth % 3 + 1 }):find("gives what floor")) assert(Cave.problem(world, def, walk, {}, { foot = spot.foot, up = spot.up, depth = spot.depth }) == nil)
STRICT = false for _, p in { wall, tried.floor, tried.ceiling } do services.Selection:Set({ p }) press("Take this rock out") end assert(#rocks:GetChildren() == 91 and panel("All 91 rocks are good"))
editing = false services.Selection:Set({ rocks:GetChildren()[1] }) press("Take this rock out") assert(panel("Stop the game first") and #rocks:GetChildren() == 91) editing = true
cave.Parent = nil tick(1) tick(1) assert(panel("That cave's folder is gone")) assert(undo.open == nil) plugin.Unloading:Fire() assert(not services.CoreGui:FindFirstChild("WildboundCaveMarks") and not workspace:FindFirstChild("Cave Editor rocks"))
return `{def.id}: 91 rocks reached on foot from the mouth, {walk.count} places walked to; {added} added, one moved`
