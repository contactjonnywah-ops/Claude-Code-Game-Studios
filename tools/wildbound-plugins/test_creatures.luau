-- Creature Workshop with the game's own CreatureKit and CreatureMotion (KIT): what it shows, shapes and saves is what the game then plays
start() assert(panel("only works in your game's place") and not panel("Line-up")) plugin.Unloading:Fire()
for _, o in widget:GetChildren() do o:Destroy() end D[widget].events, cache, studio.ThemeChanged.list, button.Click.list, plugin.Unloading.list = {}, {}, {}, {}, {}

-- The kit as modules. Attacks and Species answer with what their text says now.
local ck, dirs = kitWorld()
local function parse(text, head) local i = select(2, text:find(head, 1, true)) local function space() while true do i = text:match("^%s*()", i) if text:sub(i, i + 1) ~= "--" then return end i = text:find("\n", i, true) end end
	local function value() space() local n, to = text:match("^(%-?[%d%.]+)()", i) if n then i = to return assert(tonumber(n)) end local s s, to = text:match('^"([^"]*)"()', i) if s then i = to return s end
		assert(text:sub(i, i) == "{", "the file is broken at " .. text:sub(i, i + 30)) i += 1 local out = {} while true do space() if text:sub(i, i) == "}" then i += 1 return out end local k, from = text:match("^([%a_][%w_]*)%s*=()", i) if not k then k, from = text:match('^%["([^"]*)"%]%s*=()', i) end if k then i = from end local v = value() if k then out[k] = v else table.insert(out, v) end space() if text:sub(i, i) == "," then i += 1 else assert(text:sub(i, i) == "}", "a comma is missing") end end end return value() end
loaders.Attacks = function(s) return { moves = parse(s.Source, "Attacks.moves = {"), of = parse(s.Source, "Attacks.of = {"), HIT = 0.5 } end loaders.Species = function(s) return parse(s.Source, "return {") end dirs.Data.Attacks.Source, dirs.Data.Species.Source = TEXT.Attacks, TEXT.Species
-- Real models: one in one piece from Import 3D (raptor, eagle), and the wolf and deer as separate pieces, bones facing backwards
local parts, Skeleton, kitSpecies = realModels(ck, dirs)

camera.CFrame = CFrame.lookAt(vec(0, 26, 0), vec(0, 24, -100))

start() widget.Enabled = true assert(not workspace:FindFirstChild("WildboundCreatureStage") and #undo.done == 0, "opening shows nothing")
local function stage() return assert(workspace:FindFirstChild("WildboundCreatureStage"), "no stage") end
local function step(dt) now += dt tick(1) end
-- The line-up: at true size, on the ground, side by side, none saved with the place
press("Line-up") press("Raptor") press("Beetle") step(0.1) assert(#stage():GetChildren() == 4 and panel("Raptor:") and panel("Simple shapes only") and next(tagged) == nil) local xs = {}
for _, m in stage():GetChildren() do for _, d in m:GetDescendants() do assert(not d.Archivable) end assert(math.abs(m:GetPivot().Position.Y - (if m.Name == "Person" then 23 - 3 else 20)) < 3.1, `{m.Name} is off the ground`) table.insert(xs, m:GetPivot().Position.X) end for i = 2, 4 do assert(math.abs(xs[i] - xs[i - 1]) > 3, "they overlap") end
for _, p in stage().Raptor:GetDescendants() do if p.ClassName == "MeshPart" then assert(not p.Anchored, "an anchored mesh lets go of its bones") end end assert(stage().Raptor.PrimaryPart.Anchored)
local function frames(model) local out = {} for _, b in model:GetDescendants() do if b.ClassName == "Bone" then out[b.Name] = b.CFrame * b.Transform end end return out end
local function far(a, b) local most, where = 0, nil for k, f in a do local g = b[k] local d = (f.Position - g.Position).Magnitude + (f.UpVector - g.UpVector).Magnitude + (f.LookVector - g.LookVector).Magnitude if d > most then most, where = d, k end end return most, where end
local still = frames(stage().Raptor) press("Run") step(0.2) assert(far(still, frames(stage().Raptor)) > 0.2) press("Pause") local held = frames(stage().Raptor) step(0.2) assert(far(held, frames(stage().Raptor)) < 1e-9) slide("Time", 0.5) step(0.1) assert(panel("Time: 50%") and far(held, frames(stage().Raptor)) > 0.01)
press("Albino") assert(panel("No pale picture") and text(panel("No pale picture")):find("Raptor") and not text(panel("No pale picture")):find("Wolf")) assert(stage().Wolf.wolf_body:FindFirstChild("wolf_pale") and #stage():GetChildren() == 4) press("All of them") assert(#stage():GetChildren() == 26) press("None") press("Raptor") press("Normal")
local before = stage().Raptor:GetExtentsSize().Y slide("Size next to a wolf", 1.2 / 3.7) assert(math.abs(stage().Raptor:GetExtentsSize().Y / before - 1.5 / 1.1) < 0.02 and panel("it was 1.1")) press("Save the Raptor's size") assert(dirs.Data.Species.Source:find("raptor = { name = \"Raptor\", body = \"biped\", size = 1.5,", 1, true) and not panel("it was 1.1"))

-- Shaping: a ring turns its joint, and what hangs from it, by just the angle it was dragged
press("Attacks") assert(active == 1) press("Raptor") assert(panel("Used by: Raptor")) press("Drawn back") step(0.1)
local Rings = require(pluginScript.Rings)
local function joint(name) for _, b in stage():GetDescendants() do if b.ClassName == "Bone" and b.Name == name then return b.WorldCFrame.Position end end end
local function aim(p, eye) mouse.UnitRay = { Origin = eye, Direction = (p - eye).Unit } end
local function pickJoint(name) local p = joint(name) aim(p, p + vec(7, 5, 9)) mouse.Button1Down:Fire() mouse.Button1Up:Fire() step(0.1) end
local Creatures = require(pluginScript.Creatures) local function spin(v, axis, a) return v * math.cos(a) + axis:Cross(v) * math.sin(a) + axis * (axis:Dot(v) * (1 - math.cos(a))) end
local turned, axes_ = 0, nil local joint_ = Creatures.joint Creatures.joint = function(...) local c, a = joint_(...) axes_ = a return c, a end local function LAST_AXES() step(0.01) return axes_ end
for _, c in { { "Neck", "Neck2" }, { "FrontUpperR", "FrontLowerR" }, { "FrontUpperL", "FrontLowerL" }, { "Tail1", "Tail2" }, { "HindUpperL", "HindLowerL" } } do for i = 1, 3 do
	pickJoint(c[1]) assert(panel("drag a ring")) local from = joint(c[1]) local rest = joint(c[2]) - from
	-- the axis of ring i, from the plugin's own maths, checked by what then really moves
	local kitS, r = require(ck.Skeleton), nil local bones = {} for _, b in stage():GetDescendants() do if b.ClassName == "Bone" then bones[b.Name] = b end end
	local axis = LAST_AXES()[i] local eye = from + axis * 9 + vec(0.5, 0.4, 0.3) local a = Rings.points(from, axis, 0.9 * 1.5)
	aim(a[3], eye) mouse.Button1Down:Fire() aim(a[6], eye) mouse.Move:Fire() mouse.Button1Up:Fire() step(0.1) local angle = 3 / 32 * 2 * math.pi
	local got, want = joint(c[2]) - joint(c[1]), spin(rest, axis, angle) assert((got - want).Magnitude < 0.03 * rest.Magnitude + 0.01, `{c[1]} ring {i}: {(got - want).Magnitude}`) turned += 1
end end
assert(panel("Forget these changes")) press("Eagle") assert(panel("Save or forget your changes")) press("Forget these changes") assert(not panel("Forget these changes"))
pickJoint("FrontUpperL") press("Only this side") slide("Turn left (green)", 0.6) press("Both sides") press("Forget these changes") pickJoint("Neck") slide("Nod up (red)", 0.6) pickJoint("Jaw") slide("Nod up (red)", 0.4) press("The blow") slide("Turn the whole creature", 0.55) press("Save for: Raptor") assert(panel("Saved.") and not panel("Forget these changes"), text(panel("saved") or panel("Saved")))
local file = dirs.Data.Attacks.Source assert(file:find("turn = 0.31", 1, true) and file:find("Jaw = { -0.63, 0, 0 }", 1, true), file:match("claw = .-\n\t},"))

-- The game's own code now plays the saved attack as the plugin does
local random = math.random math.random = function(a) return if a then a else 0 end press("Play it") local mine, theirs = stage().Raptor, nil
cache = {} local kitNow = require(ck.Assembly) theirs = kitNow.build(require(dirs.Engine.Genome).fromSpecies("raptor")) theirs.Parent = workspace for _, o in { theirs } do assert(tagged[o]) end theirs.Root.CFrame = mine.Root.CFrame MOTION() step(0) local worst = 0
services.RunService.PreRender:Fire(1e-9) theirs:SetAttribute("Act", "strike 0.95 1") for i = 1, 18 do services.RunService.PreRender:Fire(0.05) step(0.05) local d, where = far(frames(theirs), frames(mine)) assert(d < 1e-6, `{where} is {d} apart after {i * 0.05} seconds`) worst = math.max(worst, d) end math.random = random theirs:Destroy()

-- An attack of its own; giving it back; a stale file; Studio playing
press("Wolf") assert(panel("Used by:") and text(panel("Used by:")):find("T. rex")) press("The blow") step(0.1) pickJoint("Head") slide("Roll (blue)", 0.55) assert(panel("Save for: ")) press("Save as the Wolf's own attack") assert(panel('"wolfStrike"') and dirs.Data.Attacks.Source:find('wolf = "wolfStrike"', 1, true)) local saved = dirs.Data.Attacks.Source
press("gore") press("Make this the Wolf's attack") assert(dirs.Data.Attacks.Source:find('wolf = "gore"', 1, true)) press("Take the last save back") assert(dirs.Data.Attacks.Source == saved, "not as it was")
press("wolfStrike") press("The blow") step(0.1) pickJoint("Neck") slide("Roll (blue)", 0.6) editing = false press("Save") assert(panel("Stop the game first")) editing = true dirs.Data.Attacks.Source = saved:gsub("wolfStrike = {", "wolfStrike = { x = 1,", 1) press("Save") assert(panel("has been changed since")) dirs.Data.Attacks.Source = saved press("Forget these changes")

-- Cross-breeds: the child between its parents, and its real parts hung on the shared skeleton
press("Cross-breeds") assert(active == 0) step(0.1) assert(panel("Real parts on the skeleton") and #stage():GetChildren() == 5) local found = 0 for _ = 1, 6 do press("Another child") press("Walk") step(0.3) local rig = stage():FindFirstChild("Skeleton") for _, m in rig:GetDescendants() do if m.ClassName == "MeshPart" then found += 1 assert(not m.Anchored) end end end assert(found > 20)
for _, o in stage().Skeleton:GetDescendants() do if o.ClassName == "Bone" then assert((o.Transform.Position).Magnitude < 1e-9) end end
press("Put away") assert(not workspace:FindFirstChild("WildboundCreatureStage") and #waiting == 1) tick() assert(#waiting == 0) press("Attacks") widget.Enabled = false tick() assert(active == 0 and not workspace:FindFirstChild("WildboundCreatureStage") and #undo.done == 0) plugin.Unloading:Fire() assert(not services.CoreGui:FindFirstChild("WildboundCreatureMarks"))
return table.concat({ `25 species side by side, {turned} rings turned their joints as dragged, a saved attack plays as in the game's own code`, dirs.Data.Attacks.Source, dirs.Data.Species.Source }, "\1")
