--[[
	Decoration Designer: turns something built in Studio into a decoration players can craft and place.
	Built into DecorationDesigner.rbxmx by build.mjs; edit the files in src, not that one.
]]
local RunService = game:GetService("RunService")
if RunService:IsRunning() then
	return
end
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local Selection = game:GetService("Selection")
local Core = script:WaitForChild("Core")
local ChangeLog, Place, Record, Ui = require(Core.ChangeLog), require(Core.Place), require(Core.Record), require(Core.Ui)
local Entry, Pad = require(script.Entry), require(script.Pad)

local NAME = "Decoration Designer"
local ui = Ui.new(plugin, "DecorationDesigner", NAME, "It turns something you built from parts, or a model, into a decoration players can craft and place.")
local ok, why = Place()
if not ok then
	ui:text(`{why} {NAME} only works in your game's place.`)
	plugin.Unloading:Connect(function()
		ui.changed:Disconnect()
	end)
	return
end

local EMPTY = { name = "", materials = "", set = "none", makes = "1", time = "", points = "", level = "1" }
local form = table.clone(EMPTY)
local world = nil :: any -- the game's data when the panel was opened or something was checked
local checked = nil :: any -- { plan, found }: what the last check found, until something changes
local last = nil :: any -- what Entry.back needs
local examples = false -- is the list of the game's own shown
local result, holder, page, report
local draw

local function tell(words: string)
	result.Text, result.Visible = words, words ~= ""
end

---------------------------------------------------------------- The lines on the pad (never saved with the place)

local marks = Instance.new("Folder")
marks.Name, marks.Archivable, marks.Parent = "WildboundDecorationMarks", false, game:GetService("CoreGui")
local function wire(thick: number, colour: Color3): any
	local item = Instance.new("WireframeHandleAdornment")
	item.Adornee, item.AlwaysOnTop, item.Thickness, item.Color3, item.Parent = workspace.Terrain, false, thick, colour, marks
	return item
end
local thin, thick, front = wire(1, Color3.fromRGB(150, 160, 175)), wire(3, Color3.fromRGB(230, 235, 245)), wire(4, Color3.fromRGB(255, 70, 160))
local watching = nil :: RBXScriptConnection?

local function lines()
	thin:Clear()
	thick:Clear()
	front:Clear()
	if watching then
		watching:Disconnect()
		watching = nil
	end
	local pad = Pad.find()
	if not pad or not ui.widget.Enabled then
		return
	end
	local origin = Pad.origin(pad)
	local w, d = Pad.cells(pad)
	local function at(x, z)
		return origin * Vector3.new(x, 0.03, z)
	end
	for x = -w * 2, w * 2 do
		local item = if (x + w * 2) % 4 == 0 then thick else thin
		item:AddLine(at(x, -d * 2), at(x, d * 2))
	end
	for z = -d * 2, d * 2 do
		local item = if (z + d * 2) % 4 == 0 then thick else thin
		item:AddLine(at(-w * 2, z), at(w * 2, z))
	end
	local z = -d * 2
	front:AddPath({ at(0, z), at(0, z - 3), at(-0.8, z - 2), at(0, z - 3), at(0.8, z - 2) }, false)
	front:AddText(at(0, z - 3.6), "Front", 24)
	watching = pad.Pad:GetPropertyChangedSignal("CFrame"):Connect(lines)
end

---------------------------------------------------------------- Changing the pad

local function unchecked()
	checked = nil
	if report then
		ui:remove(report)
		report = nil
	end
end

local function act(label: string, change: () -> (), words: string)
	local done, problem = Record(label, change)
	unchecked()
	tell(if done then words else `Nothing was changed. {problem}`)
	draw()
end

local function ahead(): Vector3
	local at = workspace.CurrentCamera.CFrame
	return at.Position + at.LookVector * 24
end

local function load(): boolean
	local fine, answer = pcall(Entry.read)
	if fine then
		world = answer
	else
		tell(`The game's data couldn't be read. {answer}`)
	end
	return fine
end

local function selected(): { Instance }
	return Selection:Get()
end

---------------------------------------------------------------- The check

local SIDES = { { "From the front", Vector3.new(0.35, 0.35, -1) }, { "From its right", Vector3.new(1, 0.35, 0.35) }, { "From behind", Vector3.new(-0.35, 0.35, 1) }, { "From its left", Vector3.new(-1, 0.35, -0.35) } }

local function views(model: any, size: Vector3, middle: Vector3, box: Instance)
	local grid = ui:add("Frame", box, { Size = UDim2.new(1, 0, 0, 300), BackgroundTransparency = 1 })
	ui:add("UIGridLayout", grid, { CellSize = UDim2.new(0.5, -6, 0, 147), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	for _, side in SIDES do
		local view = ui:add("ViewportFrame", grid, { Ambient = Color3.fromRGB(170, 170, 180), LightDirection = Vector3.new(-1, -2, 1) }, { BackgroundColor3 = "InputFieldBackground" })
		local camera = Instance.new("Camera")
		camera.FieldOfView = 40
		camera.CFrame = CFrame.lookAt(middle + side[2].Unit * math.max(size.Magnitude * 1.5, 3), middle)
		camera.Parent = view
		view.CurrentCamera = camera
		model:Clone().Parent = view
		local words = ui:text(side[1], "dim", view)
		words.Position = UDim2.fromOffset(6, 4)
	end
end

local function check()
	unchecked()
	local pad = Pad.find()
	if not pad or not load() then
		return
	end
	local found = Pad.read(pad)
	report = ui:group(page)
	if #found.stop > 0 then
		ui:text("Must be put right first", "section", report)
		for _, words in found.stop do
			ui:text(words, nil, report)
		end
		tell("Not ready yet. Look below.")
		return
	end
	local plan, problem = Entry.plan(world, form, found)
	if not plan then
		tell(problem :: string)
		return
	end
	-- what the game makes of it. A model isn't in the game yet, so that one is shown as it stands on the pad.
	local built, differences
	if found.model then
		built = Instance.new("Model")
		for _, thing in found.things do
			local part = thing:Clone()
			part.CFrame = Pad.origin(pad):ToObjectSpace(part.CFrame)
			part.Parent = built
		end
	else
		built = plan.world.Visuals.build(plan.def)
		differences = Pad.compare(built, pad, found.things)
	end
	ui:text(if found.model then "Your model from four sides" else "Built by the game's own code, from four sides", "section", report)
	local tall = math.max(found.height, 1)
	views(built, Vector3.new(found.w * 4, tall, found.d * 4), Vector3.new(0, tall / 2, 0), report)
	built:Destroy()
	for _, words in differences or {} do
		ui:text(`Must be put right: {words}`, nil, report)
	end
	if differences and #differences == 0 then
		ui:text(`Good: all {#found.things} parts are the same as on the pad.`, "dim", report)
	end
	for _, words in found.warn do
		ui:text(`Look at this: {words}`, nil, report)
	end
	ui:text(`{plan.name}, with the id {plan.id}. Ids can never change later.`, nil, report)
	ui:text(`Workbench {plan.level}, {if plan.set then `the next piece of {plan.set}, {plan.points} knowledge points` else "no set, free to research"}. The materials are worth {plan.costs} coins, and {if plan.makes == 1 then "it sells" else "each sells"} for {plan.sells}, worked out by the game.`, nil, report)
	ui:text("For your main Claude chat to add to Data/Crafting", "section", report)
	for _, words in plan.lines do
		ui:text(words, "dim", report)
	end
	if differences and #differences > 0 then
		tell("The game would build it differently. Look below.")
		return
	end
	checked = { plan = plan, found = found }
	tell("Looks right? Then save it at the bottom.")
	ui:button(`Save {plan.name} in the game`, true, function()
		local now = Pad.find()
		local again = now and Pad.read(now)
		local new = again and #again.stop == 0 and Entry.plan(world, form, again)
		if not checked or not new or new.entry ~= checked.plan.entry or table.concat(new.lines) ~= table.concat(checked.plan.lines) then
			unchecked()
			tell("Something has changed since you checked it. Press Check it again.")
			return
		end
		local saved, trouble = Entry.save(world, new, now, again, NAME)
		if saved then
			last = saved
			unchecked()
			tell(`{new.name} is in the game's list of buildings. Players can't craft it yet: press Copy summary for Claude at the bottom, and paste it into your main Claude chat.`)
			draw()
		else
			tell(trouble :: string)
		end
	end, report)
end

---------------------------------------------------------------- The panel

local function drawStart(box: Instance)
	ui:text("The pad shows where it will stand and which side is its front. It is put in front of your camera.", nil, box)
	ui:button("Make a pad", true, function()
		local at = ahead()
		act("Make a decoration pad", function()
			Pad.make(at, 1, 1)
		end, "Add shapes with the buttons below, or put something you have on it.")
	end, box)
	local kept = Pad.kept()
	if #kept > 0 then
		ui:text("Put away earlier", "section", box)
		for _, pad in kept do
			ui:button(`Get out {pad.Name}`, false, function()
				act("Get out a decoration", function()
					Pad.back(pad)
				end, "Here it is again.")
				for key in EMPTY do
					form[key] = pad:GetAttribute("form_" .. key) or EMPTY[key]
				end
				draw()
			end, box)
		end
	end
end

local function drawExamples(pad: any, box: Instance)
	ui:button(if examples then "Hide the game's own" else "Start from one the game has", false, function()
		examples = not examples
		draw()
	end, box)
	if not examples then
		return
	end
	local list, byId = {}, {}
	for _, def in Entry.examples(world) do
		byId[def.id] = def
		table.insert(list, { def.id, def.name })
	end
	ui:choice(list, nil, function(id)
		local def = byId[id]
		examples = false
		act(`Start from {def.name}`, function()
			if #Pad.things(pad) > 0 then
				error("There is something on the pad. Put it away first.", 0)
			end
			Pad.size(pad, def.w, def.d)
			local built = world.Visuals.build(def)
			for _, part in built:GetChildren() do
				if part.Name ~= "Hitbox" then
					part.CFrame = Pad.origin(pad) * part.CFrame
					part.Parent = pad
				end
			end
			built:Destroy()
		end, `A copy of {def.name} is on the pad. Change it into something new. The game's own one stays as it is.`)
	end, box, 2)
end

local function drawPad(pad: any, box: Instance)
	local w, d = Pad.cells(pad)
	ui:text("1. Build it", "section", box)
	for i, words in { "Squares wide (4 studs each)", "Squares deep" } do
		ui:text(words, "dim", box)
		ui:choice({ { 1, "1" }, { 2, "2" }, { 3, "3" }, { 4, "4" } }, if i == 1 then w else d, function(n)
			act("Change the pad", function()
				Pad.size(pad, if i == 1 then n else w, if i == 1 then d else n)
			end, "The pad has a new size.")
		end, box)
	end
	ui:text("Add a shape, then move, stretch and colour it with Studio's own tools. The game only knows blocks, balls and cylinders. For a lamp, put a PointLight in the part that glows.", "dim", box)
	local shapes, show = { { "Block", "Block" }, { "Ball", "Ball" }, { "Cylinder", "Cylinder" } }, nil
	show = ui:choice(shapes, nil, function(shape)
		show(nil)
		local part
		act(`Add a {string.lower(shape)}`, function()
			part = Pad.add(pad, shape)
		end, `A {string.lower(shape)} is on the pad, and selected.`)
		if part then
			Selection:Set({ part })
		end
	end, box)
	ui:button("Copy what I selected onto the pad", false, function()
		local picked = selected()
		act("Copy onto the pad", function()
			Pad.copy(pad, picked)
		end, "A copy stands in the middle of the pad. If it has its back to the pink arrow, turn it.")
	end, box)
	ui:text("For parts you built elsewhere, or a model you brought in with Import 3D.", "dim", box)
	local function settle(words: string, turns: number, said: string)
		ui:button(words, false, function()
			act(words, function()
				local things = Pad.things(pad)
				if #things == 0 then
					error("There is nothing on the pad yet.", 0)
				end
				Pad.settle(pad, things, turns)
			end, said)
		end, box)
	end
	settle("Turn all of it a quarter", 1, "Turned.")
	settle("Stand it in the middle, on the ground", 0, "It stands in the middle.")
	drawExamples(pad, box)

	ui:text("2. Name and price", "section", box)
	local function field(key: string, words: string)
		local show
		show = ui:field(words, form[key], function(typed)
			form[key] = typed
			show(words, typed)
			unchecked()
		end, box)
	end
	field("name", "Its name in the game")
	field("materials", "Materials, for example: Softwood Log 4, Stone 2")
	field("makes", "How many one crafting makes")
	field("time", "Seconds to make")
	ui:text("Set", "dim", box)
	local sets = { { "none", "No set" } }
	for _, set in world.Crafting.sets do
		table.insert(sets, { set.id, set.name })
	end
	ui:choice(sets, form.set, function(id)
		form.set = id
		unchecked()
		draw()
	end, box, 2)
	if form.set == "none" then
		field("level", "Workbench level it needs (1 to 3)")
	else
		field("points", "Knowledge points to research it, after the last piece of the set")
	end

	ui:text("3. Look at it, then save", "section", box)
	ui:button("Check it", true, check, box)
	ui:text("The pad stands in your world until you put it away, so do that before you publish.", "dim", box)
	ui:button("Put the pad away for later", false, function()
		local name = string.match(form.name, "^%s*(.-)%s*$") :: string
		act("Put the pad away", function()
			for key, value in form do
				pad:SetAttribute("form_" .. key, value)
			end
			Pad.away(pad, if name == "" then "Unnamed decoration" else name)
			form = table.clone(EMPTY)
		end, "It is kept in ServerStorage.WildboundTools.Decorations. Your world has no pad in it now.")
	end, box)
end

function draw()
	report = nil
	if page then
		ui:remove(page)
	end
	page = ui:group(holder)
	lines()
	if not world then
		return
	end
	local pad = Pad.find()
	if pad then
		drawPad(pad, page)
	else
		drawStart(page)
	end
	if last then
		ui:button(`Take {last.name} out of the game again`, false, function()
			local problem = Entry.back(last, NAME)
			if not problem then
				last = nil
				load()
			end
			tell(problem or "It is out of the game's files again. What you built is still here.")
			draw()
		end, page)
	end
end

result = ui:text("")
result.Visible = false
holder = ui:group()
ui:text("Decorations are for looks only. They never give a bonus.", "dim")
ui:summary(ChangeLog.summary)

local function opened()
	if ui.widget.Enabled and (world or load()) then
		draw()
	else
		lines()
	end
end
local function undone()
	if ui.widget.Enabled then
		unchecked()
		draw()
	end
end
ui.widget:GetPropertyChangedSignal("Enabled"):Connect(opened)
local undo, redo = ChangeHistoryService.OnUndo:Connect(undone), ChangeHistoryService.OnRedo:Connect(undone)
opened()
plugin.Unloading:Connect(function()
	ui.changed:Disconnect()
	undo:Disconnect()
	redo:Disconnect()
	if watching then
		watching:Disconnect()
	end
	marks:Destroy()
end)
