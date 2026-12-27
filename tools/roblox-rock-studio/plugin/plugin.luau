--[[
	Roblox Rock Studio plugin: designs breakable rocks, lets you strike them to see them come apart, makes variations, and puts them into the place, one by one or with a brush, or into Wildbound's mine.
	The generator and the physics are translated from ../index.html by build.mjs, so both make the same rock for the same code. Built into RockStudio.rbxmx; edit this file, not that one.
]]
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local CoreGui = game:GetService("CoreGui")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local Selection = game:GetService("Selection")

if RunService:IsRunning() then
	return -- rocks are made in Edit mode only
end

local Core = script:WaitForChild("Core") -- shared with the Wildbound plugins
local Ui, Record, ChangeLog = require(Core.Ui), require(Core.Record), require(Core.ChangeLog)
local WILDBOUND = require(Core.Place)()
local Rock, Shapes, Smash = require(script:WaitForChild("Rock")), require(script.Shapes), require(script.Smash)
local Brush = require(script.Brush)
Brush.SETS, Brush.PLANTED, Brush.PART, Brush.CODE = "RockSets", "PaintedRocks", "Mesh", "RockCode"
local Game = if WILDBOUND then require(script.Game) else nil
local S, L = Rock.S, Rock.L

local uploads = plugin:GetSetting("rockUploads")
uploads = if type(uploads) == "table" then uploads else {}
local ui = Ui.new(plugin, "RockStudio", "Rock Studio", "Designs breakable rocks with veins and ore, and paints them into the place.")
local page, status, bar, redraw = nil, nil, nil, nil
local design, rock = S.design("rock", 1), nil -- what the panel shows; the model of it in the place
local job, asking, smash = nil, nil, nil -- the work going on; the question that waits for a yes; the breaking that is shown
local part, slot = "shape", nil -- the page of sliders; the game's rock to replace
local PAGES = { { "shape", "Shape" }, { "ore", "Ore" }, { "surface", "Surface" }, { "break", "Breaking" } }

-- Variations: how much each group of sliders and the colours may vary (0 to 1), and how many rocks there are in a set
local vary, many, ROW = { shape = 0.35, ore = 0.35, surface = 0.2, colours = 0.25 }, 5, "RockSetPreview"
-- The brush: "paint", "rub" or nil; is the button down; what it has collected
local tool, holding, plan = nil, false, nil
local dabs = { radius = 14, gap = 9, small = 0.6, big = 1.4, steepest = 40, clumps = 0.5, lean = 0.6, share = {} } -- share: by name, how much there is of each set it plants
local MANY = 20 -- in Wildbound, more than this waits for a button

---------------------------------------------------------------- Small things

local function say(text: string)
	status.Text = text
end
local store = { uploads = uploads, remember = function()
	pcall(plugin.SetSetting, plugin, "rockUploads", uploads)
end }
local function busy(): boolean
	if job then
		say("Wait until this is done, or press Cancel.")
	end
	return job ~= nil
end
local function stop() -- the breaking that is shown
	if smash then
		smash.link:Disconnect()
		smash.rig:destroy()
		for _, part in smash.rock:GetChildren() do
			part.LocalTransparencyModifier = 0
		end
		smash = nil
	end
end

-- Runs a long job without freezing Studio. run(stage, rest) returns what to say afterwards.
local function work(run)
	if busy() then
		return
	end
	stop()
	local mine = { cancelled = false }
	job = mine
	local words, done, slept = "Starting", 0, os.clock()
	local function rest()
		if mine.cancelled then
			error("cancelled", 0)
		end
		if os.clock() - slept > 0.03 then
			bar.set(words, done)
			task.wait()
			slept = os.clock()
			if mine.cancelled then
				error("cancelled", 0)
			end
		end
	end
	local function stage(new, share)
		words, done = new, share
		rest()
	end
	L.rest = rest
	task.spawn(function()
		local ok, result = pcall(run, stage, rest)
		L.rest, job = nil, nil
		bar.hide()
		redraw()
		say(if ok then result elseif result == "cancelled" then "Cancelled. The place was not changed." else `The place was not changed. {result}`)
	end)
end
local function record(label, change)
	local ok, why = Record(`Rock Studio: {label}`, change)
	if not ok then
		error(why, 0)
	end
end

---------------------------------------------------------------- The rock in the place

local PREVIEW = "This is a preview, and it isn't saved with the place until you press Upload and keep."

-- Puts the design in the place at `frame`, instead of `old`
local function put(frame, old, keep, words)
	local d = table.clone(design)
	work(function(stage, rest)
		stage(if keep then "Uploading" else "Growing", 0.3)
		local model = Rock.make(d, frame, if keep then store else nil, rest)
		record(if keep then "keep a rock" else "a rock", function()
			local home = if old and not keep then old.Parent else workspace -- a kept one leaves the row of a set: that row isn't saved
			if old then
				old.Parent = nil -- not Destroy, so that Undo can bring it back
			end
			model.Parent = home
		end)
		rock = model
		Selection:Set({ model })
		return words
	end)
end
local turn = 0
local function changed() -- the design is another one now: draw it once the hand rests
	turn += 1
	local mine = turn
	if not rock then
		return
	end
	stop()
	task.delay(0.35, function()
		while job do
			task.wait(0.1)
		end
		if mine == turn and rock and rock.Parent then
			put(rock:GetPivot(), rock, false, PREVIEW)
		end
	end)
end
-- On the ground in the middle of the view
local function ahead(): CFrame?
	local camera = workspace.CurrentCamera.CFrame
	local hit = workspace:Raycast(camera.Position, camera.LookVector * 2000)
	return if hit then CFrame.new(hit.Position) else nil
end

-- The strikes that it takes with the first pickaxe that is good enough, in front of you. Nothing in the place changes.
local function try()
	local model, d = rock, table.clone(design)
	work(function(stage, rest)
		stage("Making the pieces", 0.2)
		local hits = S.strikes(d, S.pickFor(d.kind))
		local mine = { rock = model, rig = Smash.new(Shapes.grow(d), model, hits, rest) }
		for _, part in model:GetChildren() do
			part.LocalTransparencyModifier = 1
		end
		local time, struck, over = 0, 0, 0.4 + hits * 0.7 + 5
		mine.link = RunService.Heartbeat:Connect(function(dt)
			time += dt
			if not model.Parent or not mine.rig.model.Parent or time > over then
				stop()
				return
			end
			if struck < hits and time > 0.4 + struck * 0.7 then
				struck += 1
				mine.rig:strike(workspace.CurrentCamera.CFrame.Position)
			end
			if time > over - 1 then
				mine.rig:fade(time - over + 1)
			end
			mine.rig:step(dt)
		end)
		smash = mine
		return `It takes {hits} {if hits == 1 then "strike" else "strikes"} here. It stands there again afterwards.`
	end)
end

---------------------------------------------------------------- A set of variations

local function rowRocks(): ({ Model }, { any }) -- the rocks that stand in a row now, and their designs
	local rocks, designs, row = {}, {}, workspace:FindFirstChild(ROW)
	for _, model in if row then row:GetChildren() else {} do
		local _, d = Rock.of(model)
		if d then
			table.insert(rocks, model)
			table.insert(designs, d)
		end
	end
	return rocks, designs
end
local function makeSet()
	local middle = ahead()
	if not middle then
		say("Look at the ground where the row should stand, then press this again.")
		return
	end
	local designs, right = { table.clone(design) }, workspace.CurrentCamera.CFrame.RightVector
	for i = 2, many do
		designs[i] = S.varied(design, vary, math.random)
	end
	right = Vector3.new(right.X, 0, right.Z)
	right = if right.Magnitude > 0.01 then right.Unit else Vector3.xAxis
	work(function(stage, rest)
		local row = Instance.new("Folder")
		row.Name, row.Archivable = ROW, false
		local first
		for i, d in designs do
			stage(`Making rock {i} of {many}`, (i - 1) / many)
			local at = middle.Position + right * ((i - (many + 1) / 2) * design.width * 1.6)
			local hit = workspace:Raycast(at + Vector3.new(0, 60, 0), Vector3.new(0, -160, 0))
			local model = Rock.make(d, CFrame.new(if hit then hit.Position else at), nil, rest)
			model.Parent = row
			first = first or model
		end
		record("a set of rocks", function()
			local old = workspace:FindFirstChild(ROW)
			if old then
				old.Parent = nil
			end
			row.Parent = workspace
		end)
		rock = first
		Selection:Set({ first })
		return "Click one of them to change it, or delete it. Then upload the set to paint with it."
	end)
end
local function keepSet()
	local old, designs = rowRocks()
	work(function(stage, rest)
		local rocks = {}
		for i, d in designs do
			stage(`Uploading rock {i} of {#designs}`, (i - 1) / #designs)
			rocks[i] = Rock.make(d, CFrame.new(), store, rest)
		end
		local name
		record("keep a set of rocks", function()
			name = Brush.keep(rocks[1].Name, rocks)
			workspace:FindFirstChild(ROW).Parent = nil
		end)
		if rock and table.find(old, rock) then
			rock = nil
		end
		dabs.share = { [name] = 1 }
		return `{name} is in ServerStorage.RockSets, and ready for the brush.`
	end)
end

---------------------------------------------------------------- The brush

local marks = Instance.new("Folder") -- in the 3D view, never part of the place
marks.Name, marks.Archivable, marks.Parent = "RockStudioMarks", false, CoreGui
local function wires(): any
	local w = Instance.new("WireframeHandleAdornment")
	w.Adornee, w.AlwaysOnTop, w.Thickness, w.Parent = workspace.Terrain, true, 3, marks
	return w
end
local ring, dots = wires(), wires()
local function circle(w, at: Vector3, r: number)
	local points = {}
	for i = 1, 24 do
		points[i] = at + Vector3.new(math.cos(i * math.pi / 12) * r, 0.5, math.sin(i * math.pi / 12) * r)
	end
	w:AddPath(points, true)
end
local mouse, protect = plugin:GetMouse(), nil
local function blocked(p: Vector3): string? -- the land that Wildbound must keep
	return protect and (protect:why(p, 4) or protect:why(p, 10, function(q)
		return q.kind == "tree"
	end))
end
local function aim(): RaycastResult?
	local rays = RaycastParams.new()
	rays.FilterType, rays.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, Brush.through()
	local hit = workspace:Raycast(mouse.UnitRay.Origin, mouse.UnitRay.Direction * 5000, rays)
	ring:Clear()
	if hit then
		circle(ring, hit.Position, dabs.radius)
	end
	return hit
end
local function forget()
	plan = nil
	dots:Clear()
end
local function chosen(): ({ any }, { any }) -- the sets to paint with, and all there are
	local sets, out = Brush.sets(), {}
	for _, set in sets do
		if dabs.share[set.name] then
			table.insert(out, set)
		end
	end
	if #out == 0 and sets[1] then
		dabs.share[sets[1].name], out[1] = 1, sets[1]
	end
	return out, sets
end
local function pick(new: string?)
	if new and WILDBOUND then -- read again each time: an outpost may have moved
		local ok, why = pcall(function()
			protect = require(Core.Protect).new()
		end)
		if not ok then
			say(why)
			return
		end
	end
	if new and not tool then
		plugin:Activate(true)
	end
	local was = tool
	tool, holding = new, false
	forget()
	ring:Clear()
	if was and not new then
		plugin:Deactivate()
	end
	redraw()
	say(if new == "paint" then "Drag over the ground. The rocks lie there when you let go." elseif new == "rub" then "Drag over rocks that the brush painted." else "The brush is put away.")
end
local function finish()
	local p, n = plan, #plan.spots
	local rocks = `{n} rock{if n == 1 then "" else "s"}`
	local ok, why = Record(`Rock Studio: {if p.mix then "paint" else "rub out"} {rocks}`, function()
		p:commit()
	end)
	forget()
	redraw()
	say(if not ok then `The place was not changed. {why}` else `{if p.mix then "Painted" else "Took away"} {rocks}. Undo puts it back as it was.{if n >= Brush.MOST then ` {n} is the most for one go.` else ""}`)
end
local function drag()
	local mix = chosen()
	if busy() or holding then
		return
	elseif tool == "paint" and #mix == 0 then
		say("Make a set first.")
		return
	end
	holding = true
	plan = plan or Brush.new(if tool == "paint" then mix else nil, dabs, blocked)
	dots.Color3 = if tool == "paint" then Color3.fromRGB(90, 230, 255) else Color3.fromRGB(255, 80, 60)
	local last, mine = nil, plan
	while holding and plan == mine do
		local hit = aim()
		if hit and not (last and (hit.Position - last).Magnitude < dabs.radius * 0.3) then
			last = hit.Position
			for _, spot in mine:dab(hit) do
				circle(dots, spot.frame.Position, 2)
				dots:AddLine(spot.frame.Position, spot.frame.Position + Vector3.new(0, 4, 0))
			end
		end
		task.wait()
	end
	if plan ~= mine then
		return -- put away meanwhile
	elseif #mine.spots == 0 then
		forget()
		say(if tool == "rub" then "There are no rocks from the brush there." elseif mine.kept then `Nothing was painted: that is on or close to {mine.kept}.` else "Nothing fits there. Try less clumping, smaller spacing, a steeper slope or another spot.")
	elseif WILDBOUND and #mine.spots > MANY then
		redraw()
		say("Nothing has changed yet. Brush some more, or press the button under the brush.")
	else
		finish()
	end
end
mouse.Move:Connect(function()
	if tool and not holding then
		aim()
	end
end)
mouse.Button1Down:Connect(function()
	if tool then
		task.spawn(drag)
	end
end)
mouse.Button1Up:Connect(function()
	holding = false
end)
plugin.Deactivation:Connect(function() -- another tool was picked in Studio
	if tool then
		tool = nil
		pick(nil)
	end
end)

---------------------------------------------------------------- Wildbound

local function intoGame(kind)
	local d = table.clone(design)
	work(function(stage, rest)
		stage("Uploading", 0.3)
		local why = Game.put(kind, (Rock.make(d, CFrame.new(), store, rest)), HttpService:JSONEncode(d))
		if why then
			error(why, 0)
		end
		return `{S.ROCKS[kind].name} is this rock now{if Game.installed() then ", and breaks into its own pieces" else ". It breaks the game's way until you put the breaking in"}.`
	end)
end
local function did(why, words)
	redraw()
	say(why or words)
end

---------------------------------------------------------------- The window

local function button(words, main, run, parent)
	return ui:button(words, main, function()
		if not busy() then
			run()
		end
	end, parent)
end
local function ask(what, question, yes, run, parent) -- true while the question is open
	if asking ~= what then
		return false
	end
	ui:text(question, nil, parent)
	button(yes, true, function()
		asking = nil
		run()
	end, parent)
	button("No", false, function()
		asking = nil
		redraw()
	end, parent)
	return true
end
local function asks(words, what, parent)
	button(words, false, function()
		asking = what
		redraw()
	end, parent)
end
local function account(): string
	return if game.CreatorType == Enum.CreatorType.Group and game.CreatorId > 0 then "the group that owns this place" else "your Roblox account"
end
local function files(n: number): string
	return if n == 0 then "Everything is uploaded already." else `This uploads {n} {if n == 1 then "file" else "files"} to {account()}. Uploads can't be undone.`
end
local function named(list): { any }
	local out = {}
	for i, e in L.entries(list) do
		out[i] = { e[1], if type(e[2]) == "table" then e[2].name else e[2] }
	end
	return out
end
local function set(key, value)
	design[key] = value
	changed()
end

local function sliders(group)
	ui:choice(PAGES, part, function(key)
		part = key
		redraw()
	end, group, 2)
	if part == "shape" then
		ui:choice(named(S.BODIES), design.body, function(v)
			set("body", v)
		end, group, 3)
	elseif part == "ore" then
		ui:choice(named(S.ORES), design.ores, function(v)
			set("ores", v)
		end, group, 3)
	end
	for _, e in L.entries(S.SLIDERS) do
		local key, s = e[1], e[2]
		if s[6] == part then
			local started = false
			ui:slider(s[1], s[2], s[3], s[4], design[key], function(v)
				return if s[4] >= 1 then tostring(math.round(v)) else string.format("%.2f", v)
			end, function(v)
				if started then
					set(key, v)
				end
				started = true
			end, group)
		end
	end
	for _, e in L.entries(S.COLOURS) do
		if part == (if e[1] == "ore" or e[1] == "deep" or e[1] == "trim" then "ore" elseif e[1] == "inside" then "break" else "surface") then
			ui:colourField(e[2], Color3.fromHex(design[e[1]]), function(c)
				set(e[1], "#" .. string.lower(c:ToHex()))
			end, group)
		end
	end
	if part == "break" and WILDBOUND then
		ui:text("In Wildbound the game decides how many strikes a rock takes.", "dim", group)
	end
end

local function percent(v: number): string
	return `{math.round(v * 100)}%`
end
local function variations(group)
	ui:text("5. Make variations", "section", group)
	ui:text("The first rock of a set is the one above. The others differ from it by as much as you allow here. Every rock has pictures of its own, which players' devices have to load, so keep sets small.", "dim", group)
	for _, e in { PAGES[1], PAGES[2], PAGES[3], { "colours", "Colours" } } do
		ui:slider(e[2], 0, 1, 0.05, vary[e[1]], function(v)
			return if v == 0 then "the same" else percent(v)
		end, function(v)
			vary[e[1]] = v
		end, group)
	end
	ui:slider("Rocks in the set", 1, 8, 1, many, tostring, function(v)
		many = v
	end, group)
	local rocks, designs = rowRocks()
	button(if #rocks > 0 then "Make another set instead" else "Make a set where I'm looking", #rocks == 0, makeSet, group)
	if #rocks > 0 and not ask("set", `{files(Rock.missing(designs, uploads))} The {#rocks} rocks then move from the row to ServerStorage.RockSets. Do it?`, "Yes, keep the set", keepSet, group) then
		asks(`Upload and keep these {#rocks}`, "set", group)
	end
end
local function brushes(group)
	ui:text("6. Paint rocks", "section", group)
	local mix, sets = chosen()
	if #mix == 0 then
		ui:text("Make a set first, and upload it. A set of 1 works too.", "dim", group)
		return
	end
	ui:text("Click the sets to paint with. Several are mixed.", "dim", group)
	local triangles = 0
	for _, s in sets do
		local on = table.find(mix, s) ~= nil
		triangles += if on then s.triangles / #mix else 0
		button(`{s.name} ({#s.trees}){if on then ": painting" else ""}`, on, function()
			if on and #mix == 1 then
				say("One set has to stay. Click another one first.")
				return
			end
			dabs.share[s.name] = if on then nil else 1
			forget() -- what was collected is from the old mix
			redraw()
		end, group)
		if on and #mix > 1 then
			ui:slider(`How much {s.name}`, 0.1, 1, 0.1, dabs.share[s.name], percent, function(v)
				dabs.share[s.name] = v
			end, group)
		end
	end
	if #sets > 1 then
		ui:text("Or mix them like one of the mines:", "dim", group)
		local mines = {}
		for i, e in L.entries(S.MINES) do
			mines[i] = { e[1], e[2][1] }
		end
		ui:choice(mines, nil, function(mine)
			local share, most, weights = {}, 0, S.MINES[mine][2]
			for _, s in sets do
				for kind, weight in weights do
					if string.find(s.name, `{S.ROCKS[kind].name} set `, 1, true) == 1 then
						share[s.name], most = weight, math.max(most, weight)
					end
				end
			end
			if most == 0 then
				say("None of your sets is of a rock from that mine.")
				return
			end
			for name, weight in share do
				share[name] = math.max(0.1, math.round(weight / most * 10) / 10)
			end
			dabs.share = share
			forget()
			redraw()
		end, group, 2)
	end
	ui:text(`One of these rocks has about {math.round(triangles / 1000)},000 triangles, so 100 in view are {string.format("%.1f", triangles / 10000)} million. Roblox draws far ones simpler. Try crowded places on a phone.`, "dim", group)
	ui:choice({ { "paint", "Paint" }, { "rub", "Rub out" }, { "off", "Put away" } }, tool or "off", function(v)
		if not busy() then
			pick(if v == "off" then nil else v)
		end
	end, group, 3)
	if plan and not holding then
		button(`{if plan.mix then "Paint" else "Take away"} these {#plan.spots}`, true, finish, group)
		button("Forget these", false, function()
			forget()
			redraw()
			say("The place was not changed.")
		end, group)
	end
	for _, e in { { "Brush", "radius", 3, 60, 1, " studs" }, { "Spacing", "gap", 2, 40, 1, " studs" }, { "Smallest", "small", 0.2, 3, 0.05, " times" }, { "Largest", "big", 0.2, 3, 0.05, " times" }, { "Steepest slope", "steepest", 5, 80, 5, " degrees" }, { "Clumping", "clumps", 0, 1, 0.1, "" }, { "Lean with the slope", "lean", 0, 1, 0.1, "" } } do
		ui:slider(e[1] :: string, e[3] :: number, e[4] :: number, e[5] :: number, (dabs :: any)[e[2]], function(v)
			return if e[6] == "" then percent(v) else `{if e[5] == 0.05 then string.format("%.2f", v) else tostring(v)}{e[6]}`
		end, function(v)
			(dabs :: any)[e[2]] = v
		end, group)
	end
	ui:text("Clumping leaves gaps between groups of rocks, and keeps the rocks of a set together when you mix. The gaps stay when you paint over them again: set it to 0% to fill them.", "dim", group)
	if WILDBOUND then
		ui:text("The brush leaves the town, outposts, creature grounds, choppable trees and other protected places alone. It doesn't know roads: rub out what lands on one. Players can't mine painted rocks.", "dim", group)
	end
end

local function mine(group)
	ui:text("7. Wildbound's mine", "section", group)
	if not Game.there() then
		ui:text("ReplicatedStorage.GameAssets isn't there.", "dim", group)
		return
	end
	slot = slot or design.kind
	local options, about = {}, S.ROCKS[slot]
	for i, e in L.entries(S.ROCKS) do
		options[i] = { e[1], if Game.own(e[1]) then `{e[2].name} (yours)` else e[2].name }
	end
	ui:text("Which of the game's rocks this design replaces. It gets the same width as before, and players still get the same ore.", "dim", group)
	ui:choice(options, slot, function(kind)
		slot, asking = kind, nil
		redraw()
	end, group, 2)
	if not ask("mine", `{files(Rock.missing({ design }, uploads))} Every {about.name} that players find from then on is this rock, and the game's own one is kept in ServerStorage.BeforeRockStudio. Do it?`, "Yes, replace it", function()
		intoGame(slot)
	end, group) then
		asks(`Make this the game's {about.name}`, "mine", group)
	end
	if Game.own(slot) then
		button(`Bring the game's own {about.name} back`, false, function()
			did(Game.back(slot), `{about.name} is the game's own rock again.`)
		end, group)
	end
	ui:text("Breaking", "section", group)
	if not Game.installed() then
		ui:text("Your rocks burst into small copies, like the game's own, until you put the breaking in.", "dim", group)
		if not ask("kit", `This adds the folder ReplicatedStorage.RockKit and makes a small edit in: {table.concat(Game.scripts(), ", ")}. Do it?`, "Yes, put it in", function()
			did(Game.install(), "It is in the game. Try it in a practice copy first. Before you publish: Experience Settings, Security, Allow Mesh / Image APIs.")
		end, group) then
			asks("Put the breaking into the game", "kit", group)
		end
	else
		ui:text("It is in the game. Rocks that aren't yours break as before.", "dim", group)
		button("Take the breaking out again", false, function()
			did(Game.remove(), "Taken out. The game's script is as it was.")
		end, group)
		button("Update it to this plugin's version", false, function()
			did(Game.update(), "Updated.")
		end, group)
	end
	ui:summary(function()
		return `Rock Studio: rocks marked with a Design attribute in ReplicatedStorage.GameAssets.Nodes were made by the plugin; their names are the ids of Data/MineNodes. {if Game.installed() then "ReplicatedStorage.RockKit makes the pieces they break into (Crumble is called from GameCoreClient): add that folder to src as it is." else "Nothing else in the game was changed."}\n\n{ChangeLog.summary()}`
	end, group)
end

function redraw()
	if page then
		ui:remove(page)
	end
	page = ui:group()
	ui:text("1. Choose the rock", "section", page)
	ui:choice(named(S.ROCKS), design.kind, function(kind)
		design, slot, asking = S.design(kind, design.seed), kind, nil
		redraw()
		changed()
	end, page, 2)
	button(if rock then "Make another one of these here" else "Put it where I'm looking", true, function()
		local frame = ahead()
		if rock then
			design.seed = math.random(1, 99999)
			put(rock:GetPivot(), rock, false, PREVIEW)
		elseif frame then
			put(frame, nil, false, `{PREVIEW} Move it with Studio's own tools.`)
		else
			say("Look at the ground where it should stand, then press this again.")
		end
	end, page)
	if rock then
		button("Leave this one, and put the next where I'm looking", false, function()
			local frame = ahead()
			if frame then
				design.seed = math.random(1, 99999)
				put(frame, nil, false, PREVIEW)
			else
				say("Look at the ground where it should stand, then press this again.")
			end
		end, page)
	end
	ui:text("2. Change it", "section", page)
	sliders(page)
	ui:field("Code (the same as in the browser version)", Rock.code(design), function(text)
		local new = Rock.read(text)
		if not new then
			redraw()
			say("That isn't a rock code. Copy it again.")
		elseif not busy() then
			design = new
			redraw()
			changed()
		end
	end, page)
	ui:text("3. Try it", "section", page)
	if rock then
		button("Strike it until it breaks", true, try, page)
	else
		ui:text("Put one in the place first.", "dim", page)
	end
	ui:text("4. Keep it in this place", "section", page)
	if not rock then
		ui:text("Nothing to keep yet.", "dim", page)
	elseif rock:GetAttribute("Kept") then
		ui:text("This rock is kept, and saved when you save the place.", "dim", page)
	elseif not ask("keep", `{files(Rock.missing({ design }, uploads))} Do it?`, "Yes, keep it", function()
		put(rock:GetPivot(), rock, true, "Kept: it is saved when you save the place.")
	end, page) then
		asks("Upload and keep", "keep", page)
	end
	variations(page)
	brushes(page)
	if WILDBOUND then
		mine(page)
	end
end

bar = ui:progress(function()
	if job then
		job.cancelled = true
	end
end)
status = ui:text("Choose a rock, then put it in the place.")

Selection.SelectionChanged:Connect(function()
	if job then
		return
	end
	local model, d = Rock.of(Selection:Get()[1])
	if model and d and model ~= rock then
		stop()
		turn += 1
		rock, design = model, d
		redraw()
	end
end)
local function undone()
	if not job then
		stop()
		turn += 1
		if rock and not rock:IsDescendantOf(workspace) then
			rock = nil
		end
		asking, holding = nil, false
		forget()
		redraw()
	end
end
ChangeHistoryService.OnUndo:Connect(undone)
ChangeHistoryService.OnRedo:Connect(undone)
plugin.Unloading:Connect(function()
	ui.changed:Disconnect()
	stop()
	tool, holding = nil, false
	marks:Destroy()
	if job then
		job.cancelled = true
	end
end)
redraw()
