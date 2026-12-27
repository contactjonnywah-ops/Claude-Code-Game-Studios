--[[
	Roblox Build Studio plugin: build houses piece by piece in Studio's own view, with a blueprint that snaps into place.
	The rules and the drawing are translated from ../index.html by build.mjs, so both build the same. Built into BuildStudio.rbxmx; edit this file, not that one.
]]
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local CoreGui = game:GetService("CoreGui")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local StudioService = game:GetService("StudioService")
local UserInputService = game:GetService("UserInputService")

if RunService:IsRunning() then
	return -- edit mode only
end

local Core = script:WaitForChild("Core") -- shared with the Wildbound plugins
local Ui, Protect, Record = require(Core.Ui), require(Core.Protect), require(Core.Record)
local WILDBOUND = require(Core.Place)()
local Game = if WILDBOUND then require(script:WaitForChild("Game")) else nil
local Site, House, Build = require(script:WaitForChild("Site")), require(script:WaitForChild("House")), require(script:WaitForChild("Build"))
local Upload = require(script:WaitForChild("Upload"))
local L, S = Site.L, Site.S
local LOOK = { textures = {}, roof = "house" }
local PICTURE = Build.pictureKey(LOOK.textures, LOOK.roof)
Build.TOOL = "Build Studio"
local terrain = workspace.Terrain

local uploads = plugin:GetSetting("houseUploads")
uploads = if type(uploads) == "table" then uploads else {}
local copies = {}
do
	local kept = plugin:GetSetting("houseCopies")
	for _, c in if type(kept) == "table" then kept else {} do
		local list = type(c) == "table" and Site.read(c.pieces)
		if list then
			table.insert(copies, { name = tostring(c.name), pieces = list })
		end
	end
end
local ui = Ui.new(plugin, "BuildStudio", "Build Studio", "Build houses piece by piece: point at a place, see the blueprint, click.")
local page, status, bar, note, redraw = nil, nil, nil, nil, nil
local job, active, asking, ghost, dirty, looked, shown = nil, false, nil, nil, false, 0, nil
local decorations = false -- which list of pieces is open
local protect = nil

local function say(text)
	status.Text = text
end
local function rootOf(make)
	for _, child in workspace:GetChildren() do
		if child:IsA("Folder") and child:GetAttribute("BuildStudio") then
			return child
		end
	end
	if not make then
		return nil
	end
	local root = Instance.new("Folder")
	root.Name = "Built with Build Studio"
	root:SetAttribute("BuildStudio", true)
	root.Parent = workspace
	return root
end

local params = RaycastParams.new()
params.FilterType, params.IgnoreWater, params.RespectCanCollide = Enum.RaycastFilterType.Exclude, true, true
local function ground(x, z)
	local hit = workspace:Raycast(Vector3.new(x, 4000, z), Vector3.new(0, -8000, 0), params)
	return if hit then hit.Position.Y else Site.NOWHERE
end
local site = Site.new(ground)

---------------------------------------------------------------- Putting it in the place

local function planOf(root)
	local text = root and root:FindFirstChild("Plan")
	local ok, o = pcall(HttpService.JSONDecode, HttpService, if text then text.Value else "")
	return if ok then Site.read(o) else nil
end
local function standing(root)
	local out = {}
	for _, model in if root then root:GetChildren() else {} do
		local id = model:GetAttribute("Building")
		if id then
			out[id] = model
		end
	end
	return out
end

-- Land that comes up through a floor is dug out. Only how full each cube of land is changes, so the ground keeps its own pictures.
-- shortcut: it stays dug when the foundation is removed later; only Undo brings it back.
local CELL, CHANNELS = 4, { "SolidMaterialIndex", "SolidOccupancy", "LiquidOccupancy" }
local function dig(list)
	for _, p in list do
		local top = if S.isBase(p) then L.max(S.under(p.v, ground)) else -math.huge
		if top <= p.y - 0.4 then
			continue
		end
		local x0, z0, x1, z1 = math.huge, math.huge, -math.huge, -math.huge
		for _, c in p.v do
			x0, z0, x1, z1 = math.min(x0, c[1]), math.min(z0, c[2]), math.max(x1, c[1]), math.max(z1, c[2])
		end
		local X, Y, Z = x0 // CELL, (p.y - 8) // CELL, z0 // CELL
		local box = Region3.new(Vector3.new(X, Y, Z) * CELL, Vector3.new(math.ceil(x1 / CELL), math.ceil((top + 4) / CELL), math.ceil(z1 / CELL)) * CELL)
		local was = terrain:ReadVoxelChannels(box, CELL, CHANNELS)
		local slots, solid = was.SolidMaterialIndex, was.SolidOccupancy
		for i, sheet in solid do
			for j, column in sheet do
				for k, full in column do
					local want = math.clamp((p.y - 2.5) / CELL - (Y + j - 1), 0, 1) -- the land shows about 2 studs above its cubes
					if full > want and S.within({ (X + i - 0.5) * CELL, (Z + k - 0.5) * CELL }, p.v) then
						column[k] = want
						slots[i][j][k] = if want == 0 then 0 else slots[i][j][k]
					end
				end
			end
		end
		terrain:WriteVoxelChannels(box, CELL, { SolidMaterialIndex = slots, SolidOccupancy = solid, LiquidOccupancy = was.LiquidOccupancy })
	end
end

local function finish(text)
	if text ~= "" then
		say(text)
	end
end

--[[
	Makes the place show site.pieces, as one undo step. Only blocks that differ are made again. before: the pieces to go back to if it fails.
	keep: upload the meshes, so that they are saved with the place.
]]
local function show(text, before, keep)
	local mine = { cancelled = false }
	job = mine
	local words, done, slept, began = "Drawing", 0, os.clock(), os.clock()
	local function rest()
		if mine.cancelled then
			error("Cancelled.", 0)
		end
		if os.clock() - slept > 0.03 then
			if keep or os.clock() - began > 1 then
				bar.set(words, done)
			end
			task.wait()
			slept = os.clock()
		end
	end
	L.rest = rest
	task.spawn(function()
		local ok, why = pcall(function()
			local root = rootOf(false)
			params.FilterDescendantsInstances = if root then { root } else {}
			local new = House.blocks(site.pieces, shown, ground)
			local stand, make, stay = standing(root), {}, {}
			for id, block in new.blocks do
				block.key ..= " " .. PICTURE
				local was = stand[id]
				if was and was:GetAttribute("Key") == block.key and (was:GetAttribute("Kept") or not keep) then
					stay[was] = true
				else
					table.insert(make, block)
				end
			end
			local models = {}
			for i, block in make do
				words, done = if keep then "Uploading and placing" else "Drawing", (i - 1) / #make
				local piece = block.make()
				piece.key = block.key
				table.insert(models, Build.make(piece, Vector3.zero, LOOK, keep == true, uploads, function()
					pcall(plugin.SetSetting, plugin, "houseUploads", uploads)
				end, rest))
			end
			local fine, problem = Record("Build Studio: build", function()
				root = rootOf(true)
				local plan = root:FindFirstChild("Plan")
				if not plan then
					plan = Instance.new("StringValue")
					plan.Name, plan.Parent = "Plan", root
				end
				plan.Value = HttpService:JSONEncode(site.pieces)
				for _, model in stand do
					if not stay[model] then
						model.Parent = nil -- not Destroy, so that Undo can bring it back
					end
				end
				for _, model in models do
					model.Parent = root
				end
				local doors = root:FindFirstChild("Doors")
				if keep and not doors then
					doors = Instance.new("Script")
					doors.Name, doors.Source, doors.Parent = "Doors", require(script.Doors), root
				end
				dig(site.pieces)
			end)
			if not fine then
				error(problem, 0)
			end
			shown = new
			params.FilterDescendantsInstances = { root }
		end)
		L.rest, job = nil, nil
		bar.hide()
		if ok then
			finish(text)
		else
			site:load(before)
			say(`Nothing was changed. {why}`)
		end
		dirty = true
		redraw()
	end)
end

-- Runs a change of the pieces and shows it. act returns what to say and whether anything changed.
local function change(act)
	if job then
		say("Wait until this is drawn.")
		return
	end
	local before = site.pieces
	local text, changed = act()
	if changed and WILDBOUND then
		protect = protect or Protect.new()
		local was = {}
		for _, p in before do
			was[p] = true
		end
		for _, p in site.pieces do
			local m = S.mid(p.v)
			local why = not was[p] and protect:why(Vector3.new(m[1], p.y, m[2]), 9)
			if why then
				site:load(before)
				changed, text = false, `This would touch {why}. Build somewhere else.`
				break
			end
		end
	end
	if changed then
		show(text, before)
	else
		finish(text)
		dirty = true
		redraw()
	end
end

-- How many files Keep would upload. The keys are only known once the blocks are drawn, so blocks that are not kept count as they stand.
local function missing()
	local keys = {}
	for _, model in standing(rootOf(false)) do
		if not model:GetAttribute("Kept") then
			for _, part in model:GetDescendants() do
				if part:IsA("MeshPart") then
					table.insert(keys, `new {#keys}`)
				end
			end
		end
	end
	if #keys > 0 then
		table.insert(keys, PICTURE)
	end
	return Upload.missing(keys, uploads)
end

---------------------------------------------------------------- The blueprint

local lines = Instance.new("WireframeHandleAdornment")
lines.Name, lines.Archivable, lines.Adornee, lines.Thickness, lines.AlwaysOnTop, lines.Parent = "BuildStudioBlueprint", false, terrain, 2, true, CoreGui
local BLUE, RED, ORANGE = Color3.fromRGB(70, 160, 255), Color3.fromRGB(255, 80, 60), Color3.fromRGB(255, 177, 74)
local function clear()
	lines:Clear()
	ghost = nil
end
local function outline(list) -- a copy is too much to draw at every move of the mouse
	local out = {}
	for _, p in list do
		if not p.spot then
			local tall = if S.isWall(p) then S.wallTop(p) else 0
			for _, e in S.sides(p.v) do
				local a, b = Vector3.new(e[1][1], p.y, e[1][2]), Vector3.new(e[2][1], p.y, e[2][2])
				local up = Vector3.new(0, tall, 0)
				for _, q in if tall > 0 then { a, b, a + up, b + up, a, a + up, b, b + up } else { a, b } do
					table.insert(out, q)
				end
			end
		end
	end
	return out
end
local mouse = plugin:GetMouse()
local function aim()
	local ray = mouse.UnitRay
	local o, d = ray.Origin, ray.Direction
	local new = site:aim({ o.X, o.Y, o.Z }, { d.X, d.Y, d.Z })
	note.Text = if not new then "" elseif new.why ~= "" then new.why else new.note or ""
	if ghost and new and ghost.key == new.key then
		ghost = new
		return
	end
	clear()
	ghost = new
	if not new or not new.lines then
		return
	end
	local points
	if new.list then
		points = outline(new.list)
	else
		points = {}
		for i, c in House.lines(new.lines, new.around, ground) do
			points[i] = Vector3.new(c[1], c[2], c[3])
		end
	end
	lines.Color3 = if new.mark then ORANGE elseif new.why ~= "" then RED else BLUE
	if #points > 0 then
		lines:AddLines(points)
	end
end
mouse.Move:Connect(function()
	dirty = true
end)
local beat = RunService.Heartbeat:Connect(function()
	if active and dirty and not job and os.clock() - looked > 0.04 then
		dirty = false
		aim()
		looked = os.clock()
	end
end)
mouse.Button1Down:Connect(function()
	if active and not job then
		aim()
		change(function()
			return site:click(ghost)
		end)
	end
end)
local function turn()
	if site.tool == "change" then
		change(function()
			return site:hammer("turn")
		end)
	else
		site.turn = (site.turn + 1) % 24
		dirty = true
	end
end
local keys = UserInputService.InputBegan:Connect(function(input, used)
	if not active or used then
		return
	elseif input.KeyCode == Enum.KeyCode.R then
		turn()
	elseif input.KeyCode == Enum.KeyCode.Escape and site:stop() then
		dirty = true
		redraw()
	end
end)

local function start(on)
	active = on
	if on then
		local root = rootOf(false)
		params.FilterDescendantsInstances = if root then { root } else {}
		plugin:Activate(true)
		dirty = true
	else
		site:stop()
		clear()
		note.Text = ""
		plugin:Deactivate()
	end
end
plugin.Deactivation:Connect(function()
	if active then
		active = false
		site:stop()
		clear()
		redraw()
	end
end)

---------------------------------------------------------------- The window

local function button(words, main, run, parent, width)
	return ui:button(words, main, function()
		if job then
			say("Wait until this is done, or press Cancel.")
		else
			run()
		end
	end, parent, width)
end
local function pick(act)
	return function(v)
		if not job then
			act(v)
			dirty = true
		end
	end
end

local function colour(hex)
	return Color3.fromHex(if type(hex) == "table" then hex[1] else hex)
end
local function colours(parent)
	local parts = S.PAINT[site.style]
	for i, part in parts do
		ui:text(part[1], "dim", parent)
		local from = part[3][1]
		local options = { { 0, "", colour(from) } }
		for k, c in part[2] do
			options[k + 1] = { k, "", colour(c) }
		end
		local now = site.paint[site.style] or string.rep("0", #parts)
		ui:choice(options, tonumber(string.sub(now, i, i)), pick(function(k)
			local old = site.paint[site.style] or string.rep("0", #parts)
			local new = string.sub(old, 1, i - 1) .. k .. string.sub(old, i + 1)
			site.paint[site.style] = if tonumber(new) ~= 0 then new else nil
		end), parent)
	end
	for _, e in { { "wall", "Inside walls" }, { "floor", "Floors" } } do
		ui:text(e[2], "dim", parent)
		local options = { { 0, "As it comes" } }
		for k, name in S.LININGS[e[1]] do
			options[k + 1] = { k, name }
		end
		ui:choice(options, site.lining[e[1]] or 0, pick(function(k)
			site.lining[e[1]] = k
		end), parent, 2)
	end
end

local function keepCopies()
	local kept = {}
	for i, c in copies do
		kept[i] = { name = c.name, pieces = c.pieces }
	end
	pcall(plugin.SetSetting, plugin, "houseCopies", kept)
end
local function paste(list)
	site:paste(list)
	start(true)
	redraw()
	say("Point where it should go and click. R turns it.")
end
local function lookedAt()
	local camera = workspace.CurrentCamera
	local root = rootOf(false)
	params.FilterDescendantsInstances = if root then { root } else {}
	local hit = workspace:Raycast(camera.CFrame.Position, camera.CFrame.LookVector * 5000, params)
	return hit and hit.Position
end

local function count()
	local tris, doors = 0, 0
	for _, unit in if shown then L.values(shown.drawn) else {} do
		for _, m in unit.kit.mats do
			tris += #m.i / 3
		end
	end
	for _, p in site.pieces do
		doors += if p.kind == "door" or p.kind == "gate" then 1 else 0
	end
	return tris, doors
end

-- Building for the players of Wildbound
local function forPlayers()
	return `Build Studio put a new building system for players into the game: the folder ReplicatedStorage.HomeKit, whose modules start from BaseServer (Server) and GameCoreClient (Client), and small edits in {table.concat(Game.scripts(), ", ")}. Every edit is in ServerStorage.WildboundTools.ChangeLog with its old and new text: copy them into src, and add the HomeKit folder to src as it is. profile.base.structure is now \{ v = 2, pieces }; Construct.retire refunds houses from before it and keeps them as base.oldStructure. An object's l is now the height of its floor in studs. Tests that load a save with old pieces or place pieces through Construct need to expect that. Prices and looks are in HomeKit.Pieces.`
end
local function gamePage()
	ui:text("Building for players", "section", page)
	local function did(why, text)
		asking = nil
		redraw()
		say(why or text)
	end
	if not Game.installed() then
		ui:text("Puts this building system into the game in place of the old one. Players use their hammer as before, pay with the game's resources, and get no ready-made houses.", "dim", page)
		if asking ~= "game" then
			button("Put it into the game", true, function()
				asking = "game"
				redraw()
			end, page)
			return
		end
		ui:text(`This adds the folder ReplicatedStorage.HomeKit and makes small edits in: {table.concat(Game.scripts(), ", ")}. When a player next loads, their old house is taken down and refunded in full.`, nil, page)
		button("Yes, put it in", true, function()
			did(Game.install(), "It is in the game. Try it in a practice copy first. Before you publish: Experience Settings, Security, Allow Mesh / Image APIs.")
		end, page)
	elseif asking == "ungame" then
		ui:text("Players who already loaded the game with it keep their refund, but homes built with it can't be shown by the old system.", nil, page)
		button("Yes, take it out", true, function()
			did(Game.remove(), "Taken out. The game's scripts are as they were.")
		end, page)
	else
		ui:text("Players have it. Prices and styles are in ReplicatedStorage.HomeKit.Pieces.", "dim", page)
		button("Update it from this plugin", false, function()
			did(Game.update(), "Updated. Changes you made by hand in the HomeKit folder are gone; Undo brings them back.")
		end, page)
		button("Take it out again", false, function()
			asking = "ungame"
			redraw()
		end, page)
		return
	end
	button("No", false, function()
		asking = nil
		redraw()
	end, page)
end

local function buildPage()
	ui:choice({ { false, "Building" }, { true, "Decorations" } }, decorations, pick(function(v)
		decorations = v
		site:stop()
		site.kind, site.turn = if v then "table" else "foundation", 0
		redraw()
	end), page)
	local options = {}
	for _, e in L.entries(S.KINDS) do
		if (S.DECOR[e[1]] ~= nil) == decorations then
			table.insert(options, { e[1], e[2].label })
		end
	end
	ui:choice(options, site.kind, pick(function(kind)
		site:stop()
		site.kind, site.turn = kind, 0
		if not active then
			start(true)
			redraw()
		end
	end), page, 2)
	button("Turn it (R)", false, turn, page)
end
local function changePage()
	if not site.picked then
		ui:text(if active then "Click a piece in the place to change it." else "Press Start, then click a piece.", "dim", page)
		return
	end
	for _, e in { { "turn", "Turn it (R)" }, { "open", "Open or close" }, { "move", "Move decoration" }, { "remove", "Remove" } } do
		button(e[2], false, function()
			change(function()
				return site:hammer(e[1])
			end)
		end, page)
	end
	ui:text("With the style and colours chosen below:", "dim", page)
	button("Restyle this piece", false, function()
		change(function()
			return site:hammer("restyle")
		end)
	end, page)
	button("Restyle the whole building", false, function()
		change(function()
			return site:hammer("all")
		end)
	end, page)
	for _, what in { "room", "house" } do
		button(`Copy this {what}`, false, function()
			local copy = site:take(what)
			if not copy then
				say("There is no floor to copy here.")
				return
			end
			table.insert(copies, 1, copy)
			copies[25] = nil
			keepCopies()
			paste(copy.pieces)
		end, page)
	end
end

function redraw()
	local at = ui.page.CanvasPosition
	if page then
		ui:remove(page)
	end
	task.spawn(function() -- the window forgets how far it was scrolled when everything in it is new
		task.wait()
		ui.page.CanvasPosition = at
	end)
	page = ui:group()
	button(if active then "Stop building" else "Start building", not active, function()
		start(not active)
		redraw()
		say(if active then "Point at the ground and click." else "Stopped.")
	end, page)
	note = ui:text("", nil, page)
	ui:choice({ { "build", "Build" }, { "change", "Change" } }, if site.tool == "change" then "change" else "build", pick(function(tool)
		site:stop()
		site.tool, site.picked = tool, nil
		redraw()
	end), page)
	ui:text(if site.tool == "change" then "Change a piece" else "Piece", "section", page)
	if site.tool == "change" then
		changePage()
	else
		buildPage()
	end
	ui:text("Style", "section", page)
	local styles = {}
	for _, e in L.entries(S.STYLES) do
		table.insert(styles, { e[1], e[2].label })
	end
	ui:choice(styles, site.style, pick(function(style)
		site.style = style
		redraw()
	end), page, 3)
	colours(page)

	ui:text("Ready-made", "section", page)
	for _, name in Site.EXAMPLES do
		button(`{name}, where I'm looking`, false, function()
			local p = lookedAt()
			if not p then
				say("Look at the land first.")
				return
			end
			local look = workspace.CurrentCamera.CFrame.LookVector
			change(function()
				return site:example(name, p.X, p.Z, math.atan2(look.X, -look.Z))
			end)
		end, page)
	end
	button("Open a file from the browser version", false, function()
		local file = StudioService:PromptImportFile({ "json" })
		if not file then
			return
		end
		local ok, o = pcall(HttpService.JSONDecode, HttpService, file:GetBinaryContents())
		local list = ok and Site.read(o)
		if list then
			paste(list)
		else
			say("That file does not hold a building from Build Studio.")
		end
	end, page)
	for i, copy in copies do
		button(`Place: {copy.name}`, false, function()
			paste(copy.pieces)
		end, page)
		if asking == copy then
			button("Yes, delete this copy", true, function()
				asking = nil
				table.remove(copies, i)
				keepCopies()
				redraw()
			end, page)
		else
			button("Delete this copy", false, function()
				asking = copy
				redraw()
			end, page)
		end
	end

	if WILDBOUND then
		gamePage()
	end
	ui:text("Keep", "section", page)
	local root = rootOf(false)
	if #site.pieces == 0 then
		ui:text("Nothing is built yet.", "dim", page)
		if WILDBOUND and Game.installed() then
			ui:summary(forPlayers, page)
		end
		return
	end
	local unkept, some = false, next(standing(root)) ~= nil
	for _, model in standing(root) do
		unkept = unkept or not model:GetAttribute("Kept")
	end
	local tris = count()
	ui:text(`{#site.pieces} pieces{if tris > 0 then `, about {math.ceil(tris / 1000)} thousand triangles` else ""}.`, "dim", page)
	if not some then
		ui:text("The buildings are not drawn: a preview is not saved with the place.", "dim", page)
		button("Draw them again", true, function()
			show("Drawn. Upload and keep saves them with the place.", site.pieces)
		end, page)
	elseif asking == "keep" then
		local n = missing()
		ui:text(`This uploads up to {n} {if n == 1 then "file" else "files"} (shapes and one picture) to {if game.CreatorType == Enum.CreatorType.Group then "this place's group" else "your account"}. They stay there, and are used only once each.`, nil, page)
		button("Yes, upload and keep", true, function()
			asking = nil
			show("Kept: the buildings are saved when you save the place. Doors open by themselves for players.", site.pieces, true)
		end, page)
		button("No", false, function()
			asking = nil
			redraw()
		end, page)
	elseif unkept then
		ui:text("This is a preview. It is not saved with the place until you press Upload and keep.", "dim", page)
		button("Upload and keep", true, function()
			asking = "keep"
			redraw()
		end, page)
	else
		ui:text("Everything is kept.", "dim", page)
	end
	button(if asking == "clear" then "Yes, remove every building made here" else "Remove everything", false, function()
		if asking ~= "clear" then
			asking = "clear"
			redraw()
			return
		end
		asking = nil
		change(function()
			site:load(nil)
			return "Everything is gone. Undo brings it back.", true
		end)
	end, page)
	if WILDBOUND then
		ui:summary(function()
			local _, doors = count()
			return `Build Studio: Workspace."{root.Name}" holds {#site.pieces} building pieces with {doors} doors or gates. The models are made by the plugin from the text in its "Plan" value; do not edit them by hand. Its script "Doors" opens doors for players who come near. {if Game.installed() then forPlayers() else "Nothing else in the game was changed."}`
		end, page)
	end
end

bar = ui:progress(function()
	if job then
		job.cancelled = true
	end
end)
status = ui:text("Press Start building, then point at the ground.")

local function undone()
	if not job then
		site:load(planOf(rootOf(false)))
		shown = nil
		dirty = true
		redraw()
	end
end
ChangeHistoryService.OnUndo:Connect(undone)
ChangeHistoryService.OnRedo:Connect(undone)
plugin.Unloading:Connect(function()
	beat:Disconnect()
	keys:Disconnect()
	ui.changed:Disconnect()
	lines:Destroy()
	if job then
		job.cancelled = true
	end
end)
site:load(planOf(rootOf(false))) -- what already stands in this place
redraw()
