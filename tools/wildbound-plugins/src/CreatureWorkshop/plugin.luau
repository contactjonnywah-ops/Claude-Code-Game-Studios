--[[
	Creature Workshop: see Wildbound's creatures side by side, moving and attacking, and shape their attacks.
	Built into CreatureWorkshop.rbxmx by build.mjs; edit the files in src, not that one.
]]
local RunService = game:GetService("RunService")
if RunService:IsRunning() then
	return
end
local CoreGui = game:GetService("CoreGui")
local Core = script:WaitForChild("Core")
local ChangeLog, Ground, Place, Same, Ui = require(Core.ChangeLog), require(Core.Ground), require(Core.Place), require(Core.Same), require(Core.Ui)
local Creatures, Moves, Rings = require(script.Creatures), require(script.Moves), require(script.Rings)

local NAME = "Creature Workshop"
local BLUE, WHITE, RINGS = Color3.fromRGB(90, 230, 255), Color3.fromRGB(255, 255, 255), { Color3.fromRGB(255, 80, 80), Color3.fromRGB(90, 230, 90), Color3.fromRGB(90, 140, 255) }
local NUMBERS = { "Nod up (red)", "Turn left (green)", "Roll (blue)" }
local REST = 0.6 -- seconds it stands between two attacks
local LOOKS = { normal = {}, shiny = { "shiny" }, albino = { "albino" } }
-- Movements to play: words, how long one round takes, walk (0 to 2), and for an attack its name (the times are the battle's)
local PLAYS = { stand = { "Stand", 4, 0 }, walk = { "Walk", 0, 1 }, run = { "Run", 0, 2 }, strike = { "Attack", 0.95, 0, "strike" }, cast = { "Cast", 1, 0, "cast" }, hurt = { "Hurt", 0.55, 0, "hurt" } }

local ui = Ui.new(plugin, "CreatureWorkshop", NAME, "It shows the creatures side by side, moving and attacking, and lets you shape their attacks.")
local ok, why = Place()
if ok and not Creatures.pieces() then
	ok, why = false, "ReplicatedStorage.GameAssets.CreatureParts is missing."
end
if not ok then
	ui:text(`{why} {NAME} only works in your game's place.`)
	plugin.Unloading:Connect(function()
		ui.changed:Disconnect()
	end)
	return
end

local kit = nil :: any
local tab, look, playing, speed, paused, turn = "off", "normal", "stand", 1, false, 30
local chosen = { "wolf" } :: { string } -- the line-up
local parents, child = { "wolf", "deer" }, nil :: any
local cast = {} :: { any } -- what is on the stage
local clock = 0 -- seconds of movement so far
local spot = nil :: any -- { centre, look }: where the stage is
-- The attack being shaped. was: as the file has it; key: "wind", "hit" or "play"; bone: the joint picked
local edit = { species = "wolf", name = nil :: string?, was = nil :: any, key = "play", bone = nil :: string?, both = true, sizes = {} } -- sizes: what each species has in the file
local last = nil :: any -- the last save, for taking it back
local ring = nil :: any -- the ring being dragged
local cross = { worn = {}, missing = {}, why = nil :: string? } -- the parts of the cross-breed on the shared skeleton
local result, showTab, timeline, holder, saving
local draw, stage

---------------------------------------------------------------- On the stage (never saved with the place)

local folder = nil :: Folder?
local marks = Instance.new("Folder")
marks.Name, marks.Archivable, marks.Parent = "WildboundCreatureMarks", false, CoreGui
local wire = Instance.new("WireframeHandleAdornment")
wire.Adornee, wire.AlwaysOnTop, wire.Thickness, wire.Parent = workspace.Terrain, true, 2, marks

local function clear()
	for _, one in cast do
		one.model:Destroy()
	end
	cast = {}
	wire:Clear()
	if folder then
		folder:Destroy()
		folder = nil
	end
end

local function genome(id: string): any
	local g = kit.Genome.fromSpecies(id)
	g.mutations = table.clone(LOOKS[look])
	return g
end

-- Stands everything in a row in front of the camera, at true size, each on the ground
stage = function()
	clear()
	if tab == "off" or not ui.widget.Enabled then
		return
	end
	folder = Instance.new("Folder")
	folder.Name, folder.Archivable, folder.Parent = "WildboundCreatureStage", false, workspace
	if tab == "lineup" then
		for _, id in chosen do
			table.insert(cast, kit:build(genome(id)))
		end
	elseif tab == "attack" then
		table.insert(cast, kit:build(genome(edit.species)))
	else
		table.insert(cast, kit:build(genome(parents[1])))
		table.insert(cast, kit:build(child))
		local shared, worn, missing = kit:skeleton(child, parents[1], parents[2])
		cross = if shared then { worn = worn, missing = missing } else { why = worn }
		if shared then
			table.insert(cast, shared)
		end
		table.insert(cast, kit:build(genome(parents[2])))
	end
	if tab ~= "attack" then
		table.insert(cast, { model = Creatures.person() })
	end
	local width = 0
	for _, one in cast do
		if one.shared then
			one.size = cast[2].size -- (its own box is only the little part that holds the bones)
		else
			one.size = one.model:GetExtentsSize()
		end
		one.wide = math.max(one.size.X, one.size.Z) + 2
		width += one.wide
	end
	if not spot then
		local at = workspace.CurrentCamera.CFrame
		local flat = Vector3.new(at.LookVector.X, 0, at.LookVector.Z)
		flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
		spot = { centre = at.Position + flat * (width * 0.6 + 12), look = flat }
	end
	local side, x = spot.look:Cross(Vector3.new(0, 1, 0)), -width / 2
	for _, one in cast do
		local p = spot.centre + side * (x + one.wide / 2)
		x += one.wide
		p = Vector3.new(p.X, Ground(p.X, p.Z) or spot.centre.Y - 8, p.Z)
		one.feet = CFrame.lookAt(p, p - spot.look) * CFrame.Angles(0, math.rad(turn), 0)
		if one.shared then
			one.model.CFrame = one.feet
		else
			one.model:PivotTo(one.feet)
		end
		one.model.Parent = folder
	end
end

---------------------------------------------------------------- Movement

-- What is played now: the seconds one round takes, how much of it is movement, the walk, and the attack
local function plays(): (number, number, number, string?)
	if tab == "attack" then
		local seconds = if edit.name == "hurt" then PLAYS.hurt[2] elseif edit.name == "cast" then PLAYS.cast[2] else PLAYS.strike[2]
		return seconds + REST, seconds, 0, edit.name
	end
	local p = PLAYS[playing] :: any
	return p[2] + (if p[4] then REST else 0), p[2], p[3], p[4]
end

-- When in a movement a key pose is reached (Skeleton.act: drawn back 0.12 before the blow)
local function moment(key: string): number
	return if key == "wind" then kit.Attacks.HIT - 0.12 else kit.Attacks.HIT
end

local function turns(name: string): { number } -- all the turns of a joint in the key pose shown
	local pose = kit.Skeleton.pose(cast[1].body, 0, 0, { 0, 0 }, 0)
	kit.Skeleton.act(pose, edit.name, moment(edit.key))
	return pose[name] or { 0, 0, 0 }
end

local joints, rings = {}, {} -- what the mouse can pick: points by joint, and by ring
local function drawJoints()
	wire:Clear()
	joints, rings = {}, {}
	local one = cast[1]
	if tab ~= "attack" or edit.key == "play" or not one or not one.body then
		return
	end
	for name, notes in one.bones do
		if name ~= "Root" then
			local p, r = notes[1].bone.WorldCFrame.Position, 0.06 * one.scale
			joints[name] = { p }
			wire.Color3 = if name == edit.bone then BLUE else WHITE
			for _, way in { Vector3.new(r, 0, 0), Vector3.new(0, r, 0), Vector3.new(0, 0, r) } do
				wire:AddLine(p - way, p + way)
			end
		end
	end
	if edit.bone then
		local centre, axes = Creatures.joint(one, edit.bone, turns(edit.bone))
		for i, axis in axes do
			local points = Rings.points(centre, axis, 0.9 * one.scale)
			rings[i] = points
			wire.Color3 = RINGS[i]
			wire:AddPath(points, true)
		end
	end
end

local function show()
	local round, seconds, walk, act = plays()
	if tab == "attack" and edit.key ~= "play" then
		if cast[1] then
			kit:show(cast[1], 0, 0, 0, { edit.name, moment(edit.key) })
		end
		drawJoints()
		return
	end
	wire:Clear()
	local share
	for _, one in cast do
		if one.body then
			local step = if walk > 0 then clock * kit:pace(one, walk) else 0
			local name = if act == "strike" then kit.Attacks.of[one.species] else act
			kit:show(one, clock, walk, step, if name then { name, clock % round / seconds } else nil)
			share = share or (if walk > 0 then step % 1 elseif act then math.min(clock % round / seconds, 1) else clock % round / round)
			if one.shared then
				wire.Color3 = BLUE
				for _, line in Creatures.lines(one) do
					wire:AddLine(line[1], line[2])
				end
			end
		end
	end
	if timeline and share then
		timeline(share)
	end
end

-- Goes to a place in the round, 0 to 1
local function scrub(share: number)
	local round, seconds, walk, act = plays()
	if walk > 0 then
		for _, one in cast do
			if one.body then
				round = 1 / kit:pace(one, walk)
				break
			end
		end
	end
	paused, clock = true, share * (if act then seconds else round)
end

local running = 0
local function run() -- only while there is something on the stage
	running += 1
	local this = running
	task.spawn(function()
		local before = os.clock()
		while this == running and folder do
			local now = os.clock()
			if not paused then
				clock += math.min(now - before, 0.25) * speed
			end
			before = now
			show()
			task.wait()
		end
	end)
end

---------------------------------------------------------------- Shaping an attack

local function dirty(): boolean
	return edit.name ~= nil and not Same(kit.Attacks.moves[edit.name], edit.was)
end
local function guard(): boolean -- true when there are changes that would be lost
	if dirty() then
		result.Text = "Save or forget your changes to this attack first."
		return true
	end
	return false
end

local function take(species: string, name: string?)
	edit.species, edit.name = species, name or kit.Attacks.of[species] or "bite"
	edit.was = Moves.copy(kit.Attacks.moves[edit.name])
	edit.bone = nil
end

local function names(ids: { string }): string
	local out = {}
	for _, id in ids do
		table.insert(out, kit.Species[id].name)
	end
	return table.concat(out, ", ")
end

-- "FrontUpperR": "Front upper, right"
local function plain(bone: string): string
	local base, side = string.match(bone, "^(.*%l)([RL])$")
	local words = string.lower((string.gsub(string.gsub(base or bone, "(%l)(%u)", "%1 %2"), "(%a)(%d)", "%1 %2")))
	return string.upper(string.sub(words, 1, 1)) .. string.sub(words, 2) .. (if side == "R" then ", right" elseif side == "L" then ", left" else "")
end

-- Adds to one number of the joint picked. start: what the movement had there; nil: what it has now
local function bend(i: number, amount: number, start: { number }?)
	local bones = kit.Attacks.moves[edit.name][edit.key]
	local key, mirror = Moves.key(bones, edit.bone :: string, edit.both)
	local r = table.clone(start or bones[key] or { 0, 0, 0 })
	r[i] = math.clamp(Moves.round(r[i] + amount * (if i > 1 then mirror else 1)), -3.14, 3.14)
	bones[key] = if r[1] ~= 0 or r[2] ~= 0 or r[3] ~= 0 then r else nil
end

local function saved(done: any, problem: string?, words: string)
	if done then
		last = done
	end
	result.Text = if done then `{words} Now press Copy summary for Claude at the bottom.` else `Nothing was saved. {problem}`
	draw()
end

local function order(): { string }
	return kit.Skeleton.bones(kit.Species[edit.species].body).order
end

local function save()
	local move = kit.Attacks.moves[edit.name]
	Moves.prune(move)
	local done, problem = Moves.save(kit, edit.name :: string, move, edit.was, nil, order(), NAME)
	if done then
		edit.was = Moves.copy(move)
	end
	saved(done, problem, "Saved.")
end
local function saveOwn()
	local name, move = Moves.own(kit, edit.species), Moves.copy(kit.Attacks.moves[edit.name])
	Moves.prune(move)
	local done, problem = Moves.save(kit, name, move, nil, edit.species, order(), NAME)
	if done then
		kit.Attacks.moves[edit.name], kit.Attacks.moves[name], kit.Attacks.of[edit.species] = edit.was, move, name
		take(edit.species, name)
	end
	saved(done, problem, `The {kit.Species[edit.species].name} has its own attack now, "{name}".`)
end
local function assign()
	local done, problem = Moves.save(kit, edit.name :: string, nil, nil, edit.species, order(), NAME)
	if done then
		kit.Attacks.of[edit.species] = edit.name
	end
	saved(done, problem, `The {kit.Species[edit.species].name} strikes with "{edit.name}" now.`)
end
local function reload()
	kit = Creatures.new()
	take(edit.species, if edit.name and kit.Attacks.moves[edit.name] then edit.name else nil)
	child = nil
end

---------------------------------------------------------------- Panel

local function row(parent: Instance, count: number): Instance
	local frame = ui:add("Frame", parent, { Size = UDim2.new(1, 0, 0, math.ceil(count / 3) * 38 - 6), BackgroundTransparency = 1 })
	ui:add("UIGridLayout", frame, { CellSize = UDim2.new(1 / 3, -6, 0, 32), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	return frame
end

local function drawPlaying(box: Instance, choose: boolean)
	ui:text("Movement", "section", box)
	if choose then
		local options = {}
		for _, id in { "stand", "walk", "run", "strike", "cast", "hurt" } do
			table.insert(options, { id, PLAYS[id][1] })
		end
		ui:choice(options, playing, function(id)
			playing, clock, paused = id, 0, false
		end, box, 3)
	end
	ui:slider("Speed", 0.1, 2, 0.1, speed, function(value)
		return `{math.round(value * 100)}% of the game's`
	end, function(value)
		speed = value
	end, box)
	local ready = false
	timeline = ui:slider("Time", 0, 1, 0.01, 0, function(value)
		return `{math.round(value * 100)}% through it`
	end, function(value)
		if ready then
			scrub(value)
		end
	end, box)
	ready = true
	ui:button("Pause or go on", false, function()
		paused = not paused
	end, box)
end

local function drawStage(box: Instance)
	ui:slider("Turn them", 0, 355, 5, turn, function(value)
		return `{value} degrees`
	end, function(value)
		if value ~= turn then
			turn = value
			stage()
		end
	end, box)
	ui:button("Bring them in front of me", false, function()
		spot = nil
		stage()
	end, box)
end

-- The buttons that save, drawn again by themselves so that a slider being dragged stays
local function drawSaving()
	if saving.box then
		ui:remove(saving.box)
	end
	saving.box = ui:group(saving.holder)
	saving.draw(saving.box)
end

local function drawLineup(box: Instance)
	ui:text("Creatures", "section", box)
	local cells = row(box, #kit.order)
	for _, id in kit.order do
		local at = table.find(chosen, id)
		ui:button(kit.Species[id].name, at ~= nil, function()
			if at then
				table.remove(chosen, at)
			else
				table.insert(chosen, id)
			end
			stage()
			draw()
		end, cells)
	end
	local pair = row(box, 2)
	ui:button("All of them", false, function()
		chosen = table.clone(kit.order)
		stage()
		draw()
	end, pair)
	ui:button("None", false, function()
		chosen = {}
		stage()
		draw()
	end, pair)
	for i, id in chosen do
		local one = cast[i]
		if one and one.size then
			ui:text(`{kit.Species[id].name}: {string.format("%.1f", one.size.Y)} studs tall, {string.format("%.1f", one.size.Z)} long.{if one.body then "" else " Simple shapes only, so it can't move."}`, "dim", box)
		end
	end
	ui:text("The person is 5.2 studs tall, about a player's height.", "dim", box)
	drawPlaying(box, true)
	drawStage(box)

	ui:text("Colours", "section", box)
	ui:choice({ { "normal", "Normal" }, { "shiny", "Shiny" }, { "albino", "Albino" } }, look, function(id)
		look = id
		stage()
		draw()
	end, box, 3)
	local plainOnes, pale = kit:pictures()
	if #pale > 0 then
		ui:text(`No pale picture, so an albino keeps its usual colours: {table.concat(pale, ", ")}.`, nil, box)
	end
	if #plainOnes > 0 then
		ui:text(`No picture to tint, so a shiny one keeps its usual colours: {table.concat(plainOnes, ", ")}.`, nil, box)
	end

	ui:text("Size", "section", box)
	if #chosen ~= 1 then
		ui:text("Choose just one creature to change its size.", "dim", box)
		return
	end
	local id = chosen[1]
	local species = kit.Species[id]
	local was = edit.sizes[id] or species.size
	edit.sizes[id] = was
	saving = { holder = ui:group(box) }
	ui:slider("Size next to a wolf", 0.3, 4, 0.05, species.size, function(value)
		return string.format("%.2f", value)
	end, function(value)
		value = Moves.round(value)
		if math.abs(value - species.size) > 0.02 then
			species.size = value
			stage()
			drawSaving()
		end
	end, box)
	saving.draw = function(box)
		if species.size == was then
			return
		end
		ui:button(`Save the {species.name}'s size (it was {was})`, true, function()
			local done, problem = Moves.size(id, was, species.size, NAME)
			if done then
				edit.sizes[id] = species.size
			end
			saved(done, problem, "Saved. It changes only how big it looks, not its strength.")
		end, box)
		ui:button("Forget the new size", false, function()
			species.size = was
			stage()
			draw()
		end, box)
	end
	drawSaving()
end

local function drawAttack(box: Instance)
	ui:text("Creature", "section", box)
	local real = {}
	for _, id in kit.order do
		if kit:real(id) then
			table.insert(real, { id, kit.Species[id].name })
		end
	end
	ui:choice(real, edit.species, function(id)
		if not guard() then
			take(id)
			clock = 0
			stage()
		end
		draw()
	end, box, 3)

	ui:text("Attack", "section", box)
	local all = {}
	for name in kit.Attacks.moves do
		table.insert(all, { name, name })
	end
	table.sort(all, function(a, b)
		return a[1] < b[1]
	end)
	ui:choice(all, edit.name, function(name)
		if not guard() then
			take(edit.species, name)
			clock = 0
		end
		draw()
	end, box, 3)
	local own, users = kit.Attacks.of[edit.species], Moves.users(kit, edit.name :: string)
	local everyone = edit.name == "cast" or edit.name == "hurt"
	ui:text(if everyone then "Every creature uses this one." elseif #users > 0 then `Used by: {names(users)}.` else "No creature uses this one.", "dim", box)

	ui:text("Shape it", "section", box)
	saving = {}
	ui:choice({ { "wind", "Drawn back" }, { "hit", "The blow" }, { "play", "Play it" } }, edit.key, function(key)
		edit.key, paused, clock = key, false, 0
		draw()
	end, box, 3)
	if edit.key == "play" then
		drawPlaying(box, false)
		ui:text("In a battle it also runs in and hops back. That part isn't shown here.", "dim", box)
	else
		local bones = kit.Attacks.moves[edit.name][edit.key]
		if edit.bone then
			local key, mirror = Moves.key(bones, edit.bone, edit.both)
			ui:text(`{plain(edit.bone)}: drag a ring in the view, or a slider here.`, nil, box)
			if string.match(edit.bone, "%l[RL]$") then
				ui:choice({ { "both", "Both sides" }, { "one", "Only this side" } }, if edit.both then "both" else "one", function(id)
					edit.both = id == "both"
					draw()
				end, box, 2)
			end
			for i, words in NUMBERS do
				local sign = if i > 1 then mirror else 1
				ui:slider(words, -3.14, 3.14, 0.01, (bones[key] or { 0, 0, 0 })[i] * sign, function(value)
					return `{math.round(math.deg(value))} degrees`
				end, function(value)
					local now = (bones[key] or { 0, 0, 0 })[i] * sign
					if math.abs(value - now) > 0.006 then
						bend(i, value - now)
						drawSaving()
					end
				end, box)
			end
			if bones[key] then
				ui:button("Straighten this joint", false, function()
					bones[key] = nil
					draw()
				end, box)
			end
		else
			ui:text("Click a joint in the view: the small white crosses.", nil, box)
		end
		ui:slider("Turn the whole creature", -3.14, 3.14, 0.01, bones.turn or 0, function(value)
			return `{math.round(math.deg(value))} degrees`
		end, function(value)
			if math.abs(value - (bones.turn or 0)) > 0.006 then
				value = Moves.round(value)
				bones.turn = if value ~= 0 then value else nil
				drawSaving()
			end
		end, box)
	end
	saving.draw = function(box)
		if not dirty() then
			if not everyone and own ~= edit.name then
				ui:button(`Make this the {kit.Species[edit.species].name}'s attack`, true, assign, box)
			end
			return
		end
		ui:button(if everyone then "Save for every creature" elseif #users > 0 then `Save for: {names(users)}` else "Save it", true, save, box)
		if not everyone and not (#users == 1 and own == edit.name) then
			ui:button(`Save as the {kit.Species[edit.species].name}'s own attack`, false, saveOwn, box)
		end
		ui:button("Forget these changes", false, function()
			kit.Attacks.moves[edit.name] = Moves.copy(edit.was)
			draw()
		end, box)
	end
	saving.holder = ui:group(box)
	drawSaving()
	drawStage(box)
end

local function breed()
	child = kit.Fusion.fuse(kit.Genome.fromSpecies(parents[1]), kit.Genome.fromSpecies(parents[2]), { seed = math.random(1, 1000000) })
end

local function drawCross(box: Instance)
	for i, words in { "First parent", "Second parent" } do
		ui:text(words, "section", box)
		local options = {}
		for _, id in kit.order do
			table.insert(options, { id, kit.Species[id].name })
		end
		ui:choice(options, parents[i], function(id)
			parents[i] = id
			breed()
			stage()
			draw()
		end, box, 3)
	end
	ui:button("Another child of these two", true, function()
		breed()
		stage()
		draw()
	end, box)
	ui:text(`{child.name}: {kit.Species[parents[1]].name}, child, {if kit.Bodies[child.body] then "its parts on the shared skeleton, " else ""}{kit.Species[parents[2]].name}, person.`, nil, box)
	if cross.why then
		ui:text(cross.why, nil, box)
	else
		ui:text(`Real parts on the skeleton: {if #cross.worn > 0 then table.concat(cross.worn, ", ") else "none"}.`, nil, box)
		if #cross.missing > 0 then
			ui:text(`Not as separate models yet: {table.concat(cross.missing, ", ")}.`, nil, box)
		end
	end
	ui:text("In the game a cross-breed is made of simple shapes, like the child here. The skeleton shows where real parts would sit.", "dim", box)
	drawPlaying(box, true)
	drawStage(box)
end

draw = function()
	timeline = nil
	if holder then
		ui:remove(holder)
	end
	holder = ui:group(ui.tabHolder)
	if tab == "lineup" then
		drawLineup(holder)
	elseif tab == "attack" then
		drawAttack(holder)
	elseif tab == "cross" then
		drawCross(holder)
	end
	if last and tab ~= "off" then
		ui:button("Take the last save back", false, function()
			if guard() then
				return
			end
			local done, problem = Moves.back(last, NAME)
			if done then
				last = nil
				edit.sizes = {}
				reload()
				breed()
				stage()
			end
			result.Text = if done then "The last save is taken back." else `Couldn't take it back. {problem}`
			draw()
		end, holder)
	end
end

local function setTab(new: string)
	local fine, problem = pcall(function()
		if new ~= "off" and not kit then
			reload()
		end
		if new == "cross" and not child then
			breed()
		end
	end)
	if not fine then
		showTab(tab)
		result.Text = tostring(problem)
		return
	end
	local before = tab
	tab, ring = new, nil
	if new == "attack" and not kit:real(edit.species) then
		for _, id in kit.order do
			if kit:real(id) then
				take(id)
				break
			end
		end
	end
	if new == "attack" and before ~= "attack" then
		plugin:Activate(true)
	end
	clock, paused, spot = 0, false, nil
	showTab(new)
	stage()
	draw()
	run()
	result.Text = if new == "off" then "Pick what you want to see." else "They stand in front of you. They aren't part of your place and are never saved."
	if new ~= "attack" and before == "attack" then
		plugin:Deactivate()
	end
end

---------------------------------------------------------------- The mouse, for the joints

local mouse = plugin:GetMouse()
mouse.Button1Down:Connect(function()
	if tab ~= "attack" or edit.key == "play" then
		return
	end
	local ray = mouse.UnitRay
	local i, off = Rings.under(ray.Origin, ray.Direction, rings)
	local bone, near = Rings.under(ray.Origin, ray.Direction, joints)
	if i and off <= near then
		local centre, axes = Creatures.joint(cast[1], edit.bone :: string, turns(edit.bone :: string))
		local bones = kit.Attacks.moves[edit.name][edit.key]
		local start = bones[(Moves.key(bones, edit.bone :: string, edit.both))]
		ring = { i = i, centre = centre, axis = axes[i], from = Rings.angle(ray.Origin, ray.Direction, centre, axes[i]), start = table.clone(start or { 0, 0, 0 }) }
		if not ring.from then
			ring = nil
			result.Text = "You see that ring from its edge. Look from another side, or use the slider."
		end
		return
	end
	if bone then
		edit.bone = bone
		draw()
	end
end)
mouse.Move:Connect(function()
	if ring then
		local ray = mouse.UnitRay
		local now = Rings.angle(ray.Origin, ray.Direction, ring.centre, ring.axis)
		if now then
			bend(ring.i, (now - ring.from + math.pi) % (2 * math.pi) - math.pi, ring.start)
		end
	end
end)
mouse.Button1Up:Connect(function()
	if ring then
		ring = nil
		draw() -- the sliders follow, and the save button appears
	end
end)
plugin.Deactivation:Connect(function() -- another tool was picked in Studio
	if tab == "attack" then
		setTab("off")
	end
end)

showTab = ui:choice({ { "lineup", "Line-up" }, { "attack", "Attacks" }, { "cross", "Cross-breeds" }, { "off", "Put away" } }, "off", setTab, nil, 2)
result = ui:text("Pick what you want to see.")
ui.tabHolder = ui:group()
ui:summary(ChangeLog.summary)

local shown = ui.widget:GetPropertyChangedSignal("Enabled"):Connect(function()
	if not ui.widget.Enabled and tab ~= "off" then
		setTab("off")
	end
end)
plugin.Unloading:Connect(function()
	running += 1
	shown:Disconnect()
	ui.changed:Disconnect()
	clear()
	marks:Destroy()
end)
