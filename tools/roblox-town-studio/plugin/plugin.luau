--[[
	Roblox Town Studio plugin: plans fantasy towns and villages on Studio's terrain and builds them, with buildings players can walk into.
	The generator is translated from ../index.html by build.mjs, so both make the same towns. Built into TownStudio.rbxmx; edit this file, not that one.
]]
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local CoreGui = game:GetService("CoreGui")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local Selection = game:GetService("Selection")
local ServerStorage = game:GetService("ServerStorage")
local StudioService = game:GetService("StudioService")

if RunService:IsRunning() then
	return -- towns are built in Edit mode only
end

local Core = script:WaitForChild("Core") -- shared with the Wildbound plugins
local Ui, Protect = require(Core.Ui), require(Core.Protect)
local WILDBOUND = require(Core.Place)()
local Town = require(script:WaitForChild("Town"))
local Land = require(script:WaitForChild("Land"))
local Ground = require(script:WaitForChild("Ground"))
local Build = require(script:WaitForChild("Build"))
local L, S = Town.L, Town.S
local STORE = "TownStudio" -- the folder in ServerStorage that remembers each town and the land from before it
local terrain = workspace.Terrain

local town = Town.new()
local id, at, landText = nil, nil, nil -- of the town that is open: its name in STORE, where its middle is, and the land it was planned on
local plan, waiting = nil, nil -- its plan as built; a move that is not agreed to yet
local picked, job, moving, asking = nil, nil, nil, nil
local level = false -- is `at` the town's height 0 already, or still the spot you pointed at?
local uploads = plugin:GetSetting("townUploads") or plugin:GetSetting("uploads") -- World Studio uses the second name too, and saved plugins may share one file of settings
uploads = if type(uploads) == "table" then uploads else {}
local ui = Ui.new(plugin, "TownStudio", "Town Studio", "Plans a fantasy town on your land and builds it, with buildings players can walk into.")
local page, status, bar, redraw = nil, nil, nil, nil
local ghosts = nil

---------------------------------------------------------------- Small things

local function say(text)
	status.Text = text
end
local function remember()
	pcall(plugin.SetSetting, plugin, "townUploads", uploads)
end
local function record(label, change)
	local step = ChangeHistoryService:TryBeginRecording(label)
	if not step then
		error("Studio is busy with another change. Try again.", 0)
	end
	local ok, message = pcall(change)
	ChangeHistoryService:FinishRecording(step, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
	if not ok then
		error(message, 0)
	end
end

-- Runs a long job without freezing Studio. run(stage) calls stage(words, 0 to 1) as it goes on; the generator rests by itself.
local function work(run)
	if job then
		return
	end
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
	local function stage(new, part)
		words, done = new, part
		rest()
	end
	L.rest = rest
	bar.set(words, 0)
	task.spawn(function()
		local ok, result = pcall(run, stage, rest)
		L.rest, job = nil, nil
		bar.hide()
		redraw()
		if ok then
			say(result)
		elseif result == "cancelled" then
			say("Cancelled. The place was not changed.")
		else
			say(`The place was not changed. {result}`)
		end
	end)
end

local function store(make)
	local all = ServerStorage:FindFirstChild(STORE)
	if not all and make then
		all = Instance.new("Folder")
		all.Name, all.Parent = STORE, ServerStorage
	end
	return all
end
local function saved(of)
	local all = store(false)
	return all and of and all:FindFirstChild(of)
end
local function rootOf(of)
	for _, child in workspace:GetChildren() do
		if of and child:IsA("Folder") and child:GetAttribute("TownStudio") == of then
			return child
		end
	end
	return nil
end

-- What the place says about a town. Read again after Undo, so that the window and the place never disagree.
local function open(of)
	local home = saved(of)
	local text = home and home:FindFirstChild("Plan")
	local ok, o = pcall(HttpService.JSONDecode, HttpService, text and text.Value or "")
	local new = ok and Town.read(o)
	if not new or type(o.at) ~= "table" or not (tonumber(o.at.x) and tonumber(o.at.y) and tonumber(o.at.z)) then
		return false
	end
	new.own = o.own == true
	town, id, at, landText = new, of, Vector3.new(o.at.x, o.at.y, o.at.z), if type(o.land) == "string" then o.land else nil
	plan, waiting, picked, asking, level = nil, nil, nil, nil, true
	return true
end
local function write(home)
	local text = home:FindFirstChild("Plan")
	if not text then
		text = Instance.new("StringValue")
		text.Name, text.Parent = "Plan", home
	end
	local o = Town.write(town)
	o.at, o.own, o.land = { x = at.X, y = at.Y, z = at.Z }, town.own, landText
	text.Value = HttpService:JSONEncode(o)
end

---------------------------------------------------------------- Planning and building

local function roofOf()
	return if town.q.theme == "tree" then "thatch" else "tile"
end

-- In Wildbound: why this town can't stand here, or nil
local function against(new, H, old)
	if not WILDBOUND then
		return nil
	end
	local protect = Protect.new()
	for k = 1, #H, 1 do
		local i, j = (k - 1) % Land.N, (k - 1) // Land.N
		if math.abs(H[k] - old[k]) > 0.3 or new.PD[(j * 2 + 1) * S.GN + i * 2 + 2] < 2 then
			L.pulse()
			local why = protect:why(Vector3.new(at.X - 222 + i * 4, 0, at.Z - 222 + j * 4), 6)
			if why then
				return why
			end
		end
	end
	for _, b in new.plots do
		L.pulse()
		local why = not b.gone and protect:why(Vector3.new(at.X + b.x, 0, at.Z + b.z), S.hypot(b.w, b.d) / 2)
		if why then
			return why
		end
	end
	return nil
end

-- The land before the town: read once, and kept with the town
local function landUnder(stage)
	if town.own then
		return nil, nil
	end
	local H = Land.read(landText)
	if not H then
		local base
		H, base = Ground.read(at.X, at.Z, function(done)
			stage("Reading the land", done * 0.05)
		end)
		landText, at = Land.write(H), Vector3.new(at.X, base, at.Z)
		H = Land.read(landText) -- the same rounding every time, so the same town every time
	end
	return Land.wild(H), H
end

local function makePlan(stage, of)
	local wild, old = landUnder(stage)
	stage("Planning streets and houses", 0.1)
	return Town.plan(of or town, wild), old
end

-- Builds what differs from what stands there. one: only this building looks different; the plan is still right.
local function build(keep, one)
	work(function(stage, rest)
		local first = { id = id, at = at, land = landText, level = level }
		local function run()
			local old = if town.own then nil else Land.read(landText)
			if not plan then
				one = nil
				plan, old = makePlan(stage)
			end
			if #plan.plots < 2 then
				error("There is no room for a town here: the land is too steep or too wet. Pick another place.", 0)
			end
			stage("Shaping the land", 0.25)
			local H = Land.under(plan)
			if town.own and not level then -- its middle comes at the height you pointed at
				at = Vector3.new(at.X, math.round((at.Y - plan.square.y) / 4) * 4, at.Z)
				level = true
			end
			local why = if one then nil else against(plan, H, old or H)
			if why then
				error(`This town would touch {why}. Put it somewhere else, or make it smaller.`, 0)
			end
			stage("Drawing the buildings", 0.3)
			local pieces = Town.draw(town, plan, one)
			local root, stand = rootOf(id), {}
			for _, model in if root then root:GetChildren() else {} do
				local n = model:GetAttribute("Building")
				if n then
					stand[n] = model
				end
			end
			local look, new, stay = { textures = town.textures, roof = roofOf() }, {}, {}
			local picture = Build.pictureKey(look.textures, look.roof)
			for i, p in pieces do
				p.key = `{p.key} {picture}`
				local was = stand[p.id]
				if was and was:GetAttribute("Key") == p.key and (was:GetAttribute("Kept") or not keep) then
					stay[was] = true
				else
					stage(if keep then `Uploading and placing {p.name}` else `Placing {p.name}`, 0.4 + 0.55 * i / #pieces)
					table.insert(new, Build.make(p, at, look, keep, uploads, remember, rest))
				end
				p.chunks, p.boxes = nil, nil
			end
			stage("Putting it in the place", 0.97)
			record("Town Studio: build", function()
				id = id or `Town {HttpService:GenerateGUID(false)}`
				local home, landKey = saved(id), Land.write(H)
				if not home then
					home = Instance.new("Folder")
					home.Name, home.Parent = id, store(true)
				end
				if home:GetAttribute("Shaped") ~= landKey then
					local before = home:FindFirstChild("Before")
					if before then
						Ground.restore(before)
						before.Parent = nil
					end
					local where = { x = at.X, y = at.Y, z = at.Z }
					local y0, y1 = Ground.span(where, old, H)
					if y1 > y0 then -- else the land is right as it is
						Ground.keep(where, y0, y1).Parent = home
						if old then
							Ground.shape(where, old, H)
						else
							Ground.fill(where, plan, H, y0, y1)
						end
					end
					home:SetAttribute("Shaped", landKey)
				end
				write(home)
				if not root then
					root = Instance.new("Folder")
					root:SetAttribute("TownStudio", id)
					root.Parent = workspace
				end
				root.Name = plan.name
				for n, model in stand do
					if not stay[model] and (not one or n == one) then
						model.Parent = nil -- not Destroy, so that Undo can bring it back
					end
				end
				for _, model in new do
					model.Parent = root
				end
			end)
			local count = 0
			for _, b in plan.plots do
				count += if b.gone then 0 else 1
			end
			return if keep then `{plan.name} is kept: it is saved when you save the place.` else `{plan.name} stands: {count} buildings. This is a preview, and the buildings are not saved with the place until you press Upload and keep.`
		end
		local ok, result = pcall(run)
		if not ok then
			plan, id, at, landText, level = nil, first.id, first.at, first.land, first.level
			error(result, 0)
		end
		return result
	end)
end

-- Files that still have to be uploaded for the town that stands there
local function missing()
	local keys = { Build.pictureKey(town.textures, roofOf()) }
	local root = rootOf(id)
	for _, model in if root then root:GetChildren() else {} do
		for key in string.gmatch(model:GetAttribute("Key") or "", "%S+") do
			if #key > 16 and string.match(key, "^%x+$") then
				table.insert(keys, key)
			end
		end
	end
	return require(script.Upload).missing(keys, uploads)
end

local function remove()
	record("Town Studio: remove", function()
		local home, root = saved(id), rootOf(id)
		local before = home and home:FindFirstChild("Before")
		if before then
			Ground.restore(before)
		end
		if root then
			root.Parent = nil
		end
		if home then
			home.Parent = nil
		end
	end)
	id, landText, plan, picked, waiting = nil, nil, nil, nil, nil
end

---------------------------------------------------------------- Moving a building: first its ghost, then what it changes, then the real thing

local function clearGhosts()
	if ghosts then
		ghosts:Destroy()
		ghosts = nil
	end
end
local function ghost(b, colour)
	if not ghosts then
		ghosts = Instance.new("Folder")
		ghosts.Name, ghosts.Archivable, ghosts.Parent = "TownStudioGhosts", false, CoreGui
	end
	local box = Instance.new("BoxHandleAdornment")
	local tall = b.floors * 10 + 6
	box.Adornee, box.Size, box.Color3, box.Transparency = terrain, Vector3.new(b.w, tall, b.d), colour, 0.45
	box.CFrame = CFrame.fromMatrix(at + Vector3.new(b.x, b.y + tall / 2, b.z), Vector3.new(b.dx, 0, b.dz), Vector3.new(0, 1, 0))
	box.Parent = ghosts
end
local BLUE, RED = Color3.fromRGB(70, 160, 255), Color3.fromRGB(255, 80, 60)
local mouse = plugin:GetMouse()
local function pointed()
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { terrain }
	local ray = mouse.UnitRay
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 10000, params)
	return hit and hit.Position
end

local function stopMoving()
	moving = nil
	clearGhosts()
	plugin:Deactivate()
end
mouse.Move:Connect(function()
	local p = moving and not job and pointed()
	if p then
		local pose = Town.pose(town, plan, moving, p.X - at.X, p.Z - at.Z, false)
		clearGhosts()
		ghost(pose, if L.yes(pose.bad) then RED else BLUE)
		say(if L.yes(pose.bad) then pose.bad else "Click to see what this place would change.")
	end
end)
mouse.Button1Down:Connect(function()
	local p = moving and not job and pointed()
	if not p then
		return
	end
	local b = moving
	local pose = Town.pose(town, plan, b, p.X - at.X, p.Z - at.Z, true)
	if L.yes(pose.bad) then
		say(pose.bad)
		return
	end
	stopMoving()
	work(function(stage)
		local to, settle = Town.moved(town, plan, b, pose)
		local new = makePlan(stage, to)
		local mine, why = settle(new)
		if not mine then
			return why
		end
		local goes, comes = Town.compare(plan, b, new, mine)
		clearGhosts()
		ghost(mine, BLUE)
		for _, o in goes do
			ghost(o, RED)
		end
		for _, o in comes do
			ghost(o, BLUE)
		end
		waiting = { town = to, plan = new }
		redraw()
		local function many(n, one, more)
			return if n == 1 then `1 building {one}` else `{n} buildings {more}`
		end
		return if #goes + #comes == 0 then "No other building changes place. Press Place here." else `If you place it here, {many(#goes, "goes", "go")} (red) and {many(#comes, "comes", "come")} (blue).`
	end)
end)
plugin.Deactivation:Connect(function()
	if moving then
		moving = nil
		clearGhosts()
		redraw()
	end
end)

---------------------------------------------------------------- The window

local function busy()
	if job then
		say("Wait until this is done, or press Cancel.")
	end
	return job ~= nil
end

local function place()
	local camera = workspace.CurrentCamera
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { terrain }
	local hit = workspace:Raycast(camera.CFrame.Position, camera.CFrame.LookVector * 10000, params)
	if not hit and not town.own then
		say("Look at the land where the town should go, then press this again.")
		return
	end
	local p = if hit then hit.Position else Vector3.zero
	at, landText, plan = Vector3.new(math.round(p.X / 4) * 4, p.Y, math.round(p.Z / 4) * 4), nil, nil
	level = false
	redraw()
	say(`The middle of the town comes at {at.X}, {at.Z}. The land up to 224 studs each way may change.`)
end

-- A change of the whole plan. What stands there stays until you press Preview.
local function choose(key, value)
	if town.q[key] == value or busy() then
		return
	end
	Town.choose(town, plan, key, value)
	plan, waiting, asking = nil, nil, nil
	clearGhosts()
	say("Press Preview town to build it.")
end

local function button(words, main, run, parent, width)
	return ui:button(words, main, function()
		if not busy() then
			run()
		end
	end, parent, width)
end

-- Works out the plan of a town that already stands
local function edit()
	work(function(stage)
		plan = makePlan(stage)
		return "Ready. Click a building to change it."
	end)
end

local function card(group)
	local b = plan and picked and plan.plots[picked + 1]
	if not b or b.gone then
		ui:text(if plan or rootOf(id) then "Click a building in the place to change it." else "Press Preview town first. Then click a building to change it.", "dim", group)
		if not plan and rootOf(id) then
			button("Edit this town's buildings", false, edit, group)
		end
		return
	end
	local n = b.id
	ui:text(Town.nameOf(b), "section", group)
	if waiting then
		button("Place here", true, function()
			town, plan, waiting = waiting.town, waiting.plan, nil
			clearGhosts()
			build(false)
		end, group)
		button("Cancel", false, function()
			waiting = nil
			clearGhosts()
			redraw()
			say("Nothing was moved.")
		end, group)
		return
	end
	button("Another design", false, function()
		Town.change(town, n, "seed", math.random(0, 999999))
		b.seed = town.changes[tostring(n)].seed
		build(false, n)
	end, group)
	if b.rooms and #b.rooms.rects > 0 then
		button(if b.open then "Close it" else "Open it, so players can walk in", false, function()
			b.open = not b.open
			Town.change(town, n, "open", b.open)
			build(false, n)
		end, group)
	end
	button(if Town.locked(town, b) then "Let it change with the town" else "Keep it when the town changes", false, function()
		Town.change(town, n, "lock", not Town.locked(town, b))
		redraw()
		say(if Town.locked(town, b) then "It stays when the town changes." else "It may change with the town again.")
	end, group)
	if b.kind ~= "hut" then
		button(if moving then "Stop moving" else "Move", false, function()
			if moving then
				stopMoving()
				redraw()
				return
			end
			moving = b
			plugin:Activate(true)
			redraw()
			say("Point at its new place and click.")
		end, group)
	end
	button("Remove", false, function()
		Town.change(town, n, "gone", true)
		Town.change(town, n, "lock", false)
		b.gone, picked = true, nil
		build(false)
	end, group)
end

function redraw()
	if page then
		ui:remove(page)
	end
	page = ui:group()
	local q, standing = town.q, rootOf(id) ~= nil
	ui:text("1. Place", "section", page)
	if not standing then
		if WILDBOUND then
			ui:text("The town uses the land that is there, and stays off the land Wildbound needs.", "dim", page)
		else
			ui:choice({ { false, "Use my land" }, { true, "Its own land" } }, town.own, function(own)
				if busy() then
					return
				end
				town.own, landText, plan = own, nil, nil
				redraw()
			end, page)
			if town.own then
				ui:text("Its own land replaces ALL terrain in a square of 448 studs. Remove town or Undo brings the old land back.", "dim", page)
			end
		end
		button(if at then `In the middle of {at.X}, {at.Z}. Move it to where I'm looking` else "Put it where I'm looking", not at, place, page)
	else
		ui:text(`{rootOf(id).Name} stands around {at.X}, {at.Z}.`, "dim", page)
	end
	ui:text("2. Town", "section", page)
	ui:choice(Town.THEMES, q.theme, function(v)
		choose("theme", v)
	end, page, 1)
	ui:choice({ { true, "With districts" }, { false, "One village" } }, L.yes(q.districts), function(v)
		choose("districts", v or nil)
	end, page)
	local ready = false -- the sliders call back once while they are made
	local function slider(name, key, low, high, step, show)
		ui:slider(name, low, high, step, q[key], show, function(v)
			if ready and math.abs(town.q[key] - v) > step / 2 then
				choose(key, v)
			end
		end, page)
	end
	local function percent(v)
		return `{math.round(v * 100)}%`
	end
	slider("Houses", "size", 10, 60, 2, function(v)
		return tostring(math.round(v))
	end)
	slider("Whimsy", "whimsy", 0, 1, 0.05, percent)
	if town.own then
		slider("Steepness", "steep", 0.3, 1.2, 0.05, percent)
	end
	ready = true
	button("New town", false, function()
		choose("seed", math.random(1, 999999))
		if town.own and not standing then
			choose("land", math.random(1, 999999))
		end
		if at then
			build(false)
		else
			say("Choose where the town goes first.")
		end
	end, page)
	button("Preview town", true, function()
		if at then
			build(false)
		else
			say("Choose where the town goes first.")
		end
	end, page)
	ui:text("3. Buildings", "section", page)
	ui:choice({ { false, "Town replans round a move" }, { true, "Other buildings stay" } }, town.held, function(v)
		if not busy() then
			town.held = v
		end
	end, page, 1)
	card(page)
	ui:text("4. Keep", "section", page)
	local count = if standing then missing() else 0
	if asking == "keep" then
		ui:text(if count == 0 then "Everything is uploaded already. Keep the town as it stands?" else `This uploads {count} {if count == 1 then "file" else "files"} (shapes and one picture) to {if game.CreatorType == Enum.CreatorType.Group then "this place's group" else "your account"}. Do it?`, nil, page)
		button("Yes, upload and keep", true, function()
			asking = nil
			build(true)
		end, page)
		button("No", false, function()
			asking = nil
			redraw()
		end, page)
	else
		button("Upload and keep", false, function()
			if not standing then
				say("Press Preview town first.")
			else
				asking = "keep"
				redraw()
			end
		end, page)
	end
	if standing then
		button(if asking == "remove" then "Yes, remove the town and put the old land back" else "Remove town", false, function()
			if asking ~= "remove" then
				asking = "remove"
				redraw()
				return
			end
			asking = nil
			local ok, why = pcall(remove)
			redraw()
			say(if ok then "The town is gone and the land is as it was. Undo brings it back." else why)
		end, page)
		button("Start another town", false, function()
			local own = town.own
			town, id, at, landText, plan, picked, waiting, asking = Town.new(), nil, nil, nil, nil, nil, nil, nil
			town.own, town.q.seed, town.q.land = own, math.random(1, 999999), math.random(1, 999999)
			redraw()
			say("The first town stays as it is. Click one of its buildings to go back to it.")
		end, page)
	end
	ui:text("5. More", "section", page)
	button("Open a town from the browser version", false, function()
		local file = StudioService:PromptImportFile({ "json" })
		if not file then
			return
		end
		local ok, o = pcall(HttpService.JSONDecode, HttpService, file:GetBinaryContents())
		local new = ok and Town.read(o)
		if not new then
			say("That file is not a town from Town Studio.")
			return
		end
		local pictures = type(o.textures) == "table" and next(o.textures) ~= nil
		new.own = not WILDBOUND
		town, id, at, landText, plan, picked, waiting, asking = new, nil, nil, nil, nil, nil, nil, nil
		redraw()
		say((if WILDBOUND then "Opened. It will be planned again for the land that is there." else "Opened, with its own land, so it looks the same as in the browser.") .. (if pictures then " Its own pictures could not come along: upload them to Roblox and enter their ids below." else ""))
	end, page)
	ui:text("Your own pictures: the Roblox id of an image you uploaded. Empty means the painted one.", "dim", page)
	for _, s in Town.SURFACES do
		ui:field(s[2], town.textures[s[1]] or "", function(text)
			if busy() then
				return
			end
			local number = string.match(text, "%d+")
			town.textures[s[1]] = number
			say(if number or text == "" then "Press Preview town to see it." else "That is not a Roblox image id.")
		end, page)
	end
end

bar = ui:progress(function()
	if job then
		job.cancelled = true
	end
end)
status = ui:text("Choose where the town goes.")

Selection.SelectionChanged:Connect(function()
	if job or moving or waiting then
		return
	end
	local item = Selection:Get()[1]
	while item and item ~= workspace and item ~= game do
		local n, root = item:GetAttribute("Building"), item.Parent
		local of = root and root:GetAttribute("TownStudio")
		if of then
			if of ~= id and not open(of) then
				say("What is known of this town is gone, so it can't be changed any more.")
				return
			end
			picked = if n and n >= 0 then n else nil
			redraw()
			return
		end
		item = root
	end
end)
local function undone()
	clearGhosts()
	if id and not job then
		if not open(id) then
			id, landText, plan, picked, waiting = nil, nil, nil, nil, nil
		end
		redraw()
	end
end
ChangeHistoryService.OnUndo:Connect(undone)
ChangeHistoryService.OnRedo:Connect(undone)
plugin.Unloading:Connect(function()
	clearGhosts()
	ui.changed:Disconnect()
	if job then
		job.cancelled = true
	end
end)

do -- the town that already stands in this place, if there is one
	for _, child in workspace:GetChildren() do
		local of = child:IsA("Folder") and child:GetAttribute("TownStudio")
		if of and open(of) then
			break
		end
	end
end
redraw()
