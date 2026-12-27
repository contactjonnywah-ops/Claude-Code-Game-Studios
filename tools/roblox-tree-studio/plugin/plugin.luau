--[[
	Roblox Tree Studio plugin: designs trees, lets you chop them to see them fall, and puts them into the place or into Wildbound's forests.
	The generator and the physics are translated from ../index.html by build.mjs, so both make the same tree for the same code. Built into TreeStudio.rbxmx; edit this file, not that one.
]]
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local Selection = game:GetService("Selection")

if RunService:IsRunning() then
	return -- trees are made in Edit mode only
end

local Core = script:WaitForChild("Core") -- shared with the Wildbound plugins
local Ui, Record, ChangeLog = require(Core.Ui), require(Core.Record), require(Core.ChangeLog)
local WILDBOUND = require(Core.Place)()
local Tree, Fell = require(script:WaitForChild("Tree")), require(script.Fell)
local Game = if WILDBOUND then require(script.Game) else nil
local S, L = Tree.S, Tree.L

local uploads = plugin:GetSetting("treeUploads")
uploads = if type(uploads) == "table" then uploads else {}
local ui = Ui.new(plugin, "TreeStudio", "Tree Studio", "Designs trees that shed leaves when struck and fall with real physics.")
local page, status, bar, redraw = nil, nil, nil, nil
local design, tree = S.design("hardwood", 1), nil -- what the panel shows; the model of it in the place
local job, asking, chop = nil, nil, nil -- the work going on; the question that waits for a yes; the falling that is shown
local part, slot = "shape", nil -- the page of sliders; the game's tree to replace
local PAGES = { { "shape", "Shape" }, { "branches", "Branches" }, { "leaves", "Leaves" }, { "chop", "Chopping" } }
-- How the game sizes its trees: ServerScriptService.Forest's MODEL_SCALE, and how far from the middle of the trunk its glowing spots are
local SCALES, WIDE = { Pine = 1.7, Oak = 1.4 }, { petrified = 1.95, glowroot = 1.8, emberwood = 1.85, elderwood = 2.2 }

---------------------------------------------------------------- Small things

local function say(text: string)
	status.Text = text
end
local store = { uploads = uploads, remember = function()
	pcall(plugin.SetSetting, plugin, "treeUploads", uploads)
end }
local function busy(): boolean
	if job then
		say("Wait until this is done, or press Cancel.")
	end
	return job ~= nil
end
local function stop() -- the falling that is shown
	if chop then
		chop.link:Disconnect()
		if chop.rig then
			chop.rig:destroy()
		end
		if chop.tree.Parent then
			for _, name in { "Wood", "Leaves" } do
				chop.tree[name].LocalTransparencyModifier = 0
			end
		end
		chop = nil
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
	local ok, why = Record(`Tree Studio: {label}`, change)
	if not ok then
		error(why, 0)
	end
end

---------------------------------------------------------------- The tree in the place

local PREVIEW = "This is a preview, and it isn't saved with the place until you press Upload and keep."

-- Puts the design in the place at `frame`, instead of `old`
local function put(frame, old, keep, words)
	local d = table.clone(design)
	work(function(stage, rest)
		stage(if keep then "Uploading" else "Growing", 0.3)
		local model = Tree.make(d, frame, if keep then store else nil, rest)
		record(if keep then "keep a tree" else "a tree", function()
			if old then
				old.Parent = nil -- not Destroy, so that Undo can bring it back
			end
			model.Parent = workspace
		end)
		tree = model
		Selection:Set({ model })
		return words
	end)
end
local turn = 0
local function changed() -- the design is another one now: draw it once the hand rests
	turn += 1
	local mine = turn
	if not tree then
		return
	end
	stop()
	task.delay(0.35, function()
		while job do
			task.wait(0.1)
		end
		if mine == turn and tree and tree.Parent then
			put(tree:GetPivot(), tree, false, PREVIEW)
		end
	end)
end
-- On the ground in the middle of the view
local function ahead(): CFrame?
	local camera = workspace.CurrentCamera.CFrame
	local hit = workspace:Raycast(camera.Position, camera.LookVector * 2000)
	return if hit then CFrame.new(hit.Position) else nil
end

-- Three blows, the fall and the split, in front of you. Nothing in the place changes.
local function try()
	local model, d = tree, table.clone(design)
	work(function(stage, rest)
		stage("Making the moving parts", 0.2)
		local key = Tree.code(d)
		if not Fell.ready(key) then
			Fell.forget()
			Fell.prepare(key, d, model.Wood, model.Leaves, 2.4, rest)
		end
		local mine = { tree = model }
		mine.rig = Fell.new(key, model.Wood, model.Leaves, { parent = workspace, ignore = { model }, on = function() end })
		mine.rig.model.Archivable = false
		model.Wood.LocalTransparencyModifier, model.Leaves.LocalTransparencyModifier = 1, 1
		local eye, foot = workspace.CurrentCamera.CFrame.Position, model:GetPivot().Position
		local away = Vector3.new(foot.X - eye.X, 0, foot.Z - eye.Z)
		away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
		local time, step = 0, 0
		local plan = { { 0.2, "strike" }, { 1.2, "strike" }, { 2.2, "strike" }, { 3, "fell" }, { 10, "split" }, { 14, "end" } }
		mine.link = RunService.Heartbeat:Connect(function(dt)
			time += dt
			if not model.Parent or not mine.rig.model.Parent then
				stop()
				return
			end
			while plan[step + 1] and time >= plan[step + 1][1] do
				step += 1
				local act = plan[step][2]
				if act == "strike" then
					mine.rig:strike(foot - away * 5)
				elseif act == "fell" then
					mine.rig:fell(away)
				elseif act == "split" then
					mine.rig:split()
				else
					stop()
					return
				end
			end
			mine.rig:fade(math.clamp((time - 13) / 1, 0, 1))
			mine.rig:step(dt)
		end)
		chop = mine
		return "Chopping. It stands again afterwards."
	end)
end

---------------------------------------------------------------- Wildbound

local function family(name: string): string
	return string.match(name, "^(%a+)%d*$") or name
end
local function intoGame(name)
	local d = table.clone(design)
	work(function(stage, rest)
		stage("Uploading", 0.3)
		local model = Tree.make(d, CFrame.new(), store, rest)
		local skins = {}
		for i, look in Game.looks(name) do
			stage("Uploading the leaves for other zones", 0.6 + i * 0.1)
			skins[look] = Tree.skin(d, look, store, rest)
		end
		local why = Game.put(name, model, HttpService:JSONEncode(d), skins)
		if why then
			error(why, 0)
		end
		local wood = model.Wood
		local k = 10 / (wood.Position.Y + wood.Size.Y / 2) * (SCALES[family(name)] or 0.9)
		local thick, want = S.grow(d).radius(3 / k) * k, WIDE[name] or 1.1
		local fits = math.clamp(math.round(d.girth * want / thick * 20) / 20, S.SLIDERS.girth[2], S.SLIDERS.girth[3])
		return `{name} is this tree now. {if math.abs(thick - want) > 0.3 then `Its trunk is {string.format("%.1f", thick)} studs from middle to bark at chest height, and the game puts the glowing spots at {want}: a trunk thickness of about {fits} would fit better.` else "Its trunk fits the game's glowing spots."}`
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
	if part == "branches" then
		ui:text("Crown", "dim", group)
		ui:choice(named(S.CROWNS), design.crown, function(v)
			set("crown", v)
		end, group, 3)
	elseif part == "leaves" then
		ui:text("Leaf", "dim", group)
		ui:choice(named(S.LEAVES), design.leaves, function(v)
			set("leaves", v)
		end, group, 3)
	end
	for _, e in L.entries(S.SLIDERS) do
		local key, s = e[1], e[2]
		if s[6] == part and not (key == "wind") then -- the wind blows in the browser version only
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
		if part == "leaves" and (e[1] == "light" or e[1] == "dark") or part == "shape" and (e[1] == "bark" or e[1] == "groove" or e[1] == "heart") then
			ui:colourField(e[2], Color3.fromHex(design[e[1]]), function(c)
				set(e[1], "#" .. string.lower(c:ToHex()))
			end, group)
		end
	end
	if part == "chop" and WILDBOUND then
		ui:text("In Wildbound the game decides how many strikes a tree takes.", "dim", group)
	end
end

local function forest(group)
	ui:text("5. Wildbound's forests", "section", group)
	local list = Game.trees()
	if #list == 0 then
		ui:text("ServerStorage.TreeModels isn't there.", "dim", group)
		return
	end
	local options, own = {}, {}
	for i, t in list do
		options[i], own[t.name] = { t.name, if t.own then `{t.name} (yours)` else t.name }, t.own
	end
	slot = if slot and own[slot] ~= nil then slot else list[1].name
	ui:text("Which of the game's trees this design replaces. It gets the same height as before.", "dim", group)
	ui:choice(options, slot, function(name)
		slot, asking = name, nil
		redraw()
	end, group, 2)
	if not ask("forest", `{files(Tree.missing(design, Game.looks(slot), uploads))} Every {slot} that players find from then on is this tree, and the game's own one is kept in ServerStorage.TreeModels.BeforeTreeStudio. Do it?`, "Yes, replace it", function()
		intoGame(slot)
	end, group) then
		asks(`Make this the game's {slot}`, "forest", group)
	end
	if own[slot] then
		button(`Bring the game's own {slot} back`, false, function()
			did(Game.back(slot), `{slot} is the game's own tree again.`)
		end, group)
	end
	ui:text("Falling", "section", group)
	if not Game.installed() then
		ui:text("Your trees fall the stiff way until you put the falling in.", "dim", group)
		if not ask("kit", `This adds the folder ReplicatedStorage.TreeKit and makes small edits in: {table.concat(Game.scripts(), ", ")}. Do it?`, "Yes, put it in", function()
			did(Game.install(), "It is in the game. Try it in a practice copy first. Before you publish: Experience Settings, Security, Allow Mesh / Image APIs.")
		end, group) then
			asks("Put the falling into the game", "kit", group)
		end
	else
		ui:text("It is in the game. Trees that aren't yours fall as before.", "dim", group)
		button("Take the falling out again", false, function()
			did(Game.remove(), "Taken out. The game's scripts are as they were.")
		end, group)
		button("Update it to this plugin's version", false, function()
			did(Game.update(), "Updated.")
		end, group)
	end
	ui:summary(function()
		return `Tree Studio: trees marked with a Design attribute in ServerStorage.TreeModels were made by the plugin; their names are the same as before, and "<name> PalePine", "<name> PaleOak" and "<name> SnowPine" beside them are their leaves for Forest.tint. {if Game.installed() then "ReplicatedStorage.TreeKit draws how they fall (Chop is called from GameCoreClient): add that folder to src as it is." else "Nothing else in the game was changed."}\n\n{ChangeLog.summary()}`
	end, group)
end

function redraw()
	if page then
		ui:remove(page)
	end
	page = ui:group()
	ui:text("1. Choose the wood", "section", page)
	ui:choice(named(S.WOODS), design.wood, function(wood)
		design = S.design(wood, design.seed)
		redraw()
		changed()
	end, page, 2)
	button(if tree then "Grow another one of these here" else "Plant it where I'm looking", true, function()
		local frame = ahead()
		if tree then
			design.seed = math.random(1, 99999)
			put(tree:GetPivot(), tree, false, PREVIEW)
		elseif frame then
			put(frame, nil, false, `{PREVIEW} Move it with Studio's own tools.`)
		else
			say("Look at the ground where it should stand, then press this again.")
		end
	end, page)
	if tree then
		button("Leave this one, and plant the next where I'm looking", false, function()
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
	ui:field("Code (the same as in the browser version)", Tree.code(design), function(text)
		local new = Tree.read(text)
		if not new then
			redraw()
			say("That isn't a tree code. Copy it again.")
		elseif not busy() then
			design = new
			redraw()
			changed()
		end
	end, page)
	ui:text("3. Try it", "section", page)
	if tree then
		button("Chop it down", true, try, page)
	else
		ui:text("Plant it first.", "dim", page)
	end
	ui:text("4. Keep it in this place", "section", page)
	if not tree then
		ui:text("Nothing to keep yet.", "dim", page)
	elseif tree:GetAttribute("Kept") then
		ui:text("This tree is kept, and saved when you save the place.", "dim", page)
	elseif not ask("keep", `{files(Tree.missing(design, {}, uploads))} Do it?`, "Yes, keep it", function()
		put(tree:GetPivot(), tree, true, "Kept: it is saved when you save the place.")
	end, page) then
		asks("Upload and keep", "keep", page)
	end
	if WILDBOUND then
		forest(page)
	end
end

bar = ui:progress(function()
	if job then
		job.cancelled = true
	end
end)
status = ui:text("Choose a wood, then plant it.")

Selection.SelectionChanged:Connect(function()
	if job then
		return
	end
	local model, d = Tree.of(Selection:Get()[1])
	if model and d and model ~= tree then
		stop()
		turn += 1
		tree, design = model, d
		redraw()
	end
end)
local function undone()
	if not job then
		stop()
		turn += 1
		if tree and not tree:IsDescendantOf(workspace) then
			tree = nil
		end
		asking = nil
		redraw()
	end
end
ChangeHistoryService.OnUndo:Connect(undone)
ChangeHistoryService.OnRedo:Connect(undone)
plugin.Unloading:Connect(function()
	ui.changed:Disconnect()
	stop()
	if job then
		job.cancelled = true
	end
end)
redraw()
