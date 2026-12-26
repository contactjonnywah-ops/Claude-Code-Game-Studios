--[[
	Set Dresser: places and scatters Wildbound's own props so they sit on the land and stay out of the way.
	Built into SetDresser.rbxmx by build.mjs; edit the files in src, not that one.
]]
local RunService = game:GetService("RunService")
if RunService:IsRunning() then
	return
end
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local CoreGui = game:GetService("CoreGui")
local Selection = game:GetService("Selection")
local Core = script:WaitForChild("Core")
local Data, Place, Protect, Record, Ui = require(Core.Data), require(Core.Place), require(Core.Protect), require(Core.Record), require(Core.Ui)
local Props, Scatter = require(script.Props), require(script.Scatter)

local NAME = "Set Dresser"
local GOOD, CARE, WRONG = Color3.fromRGB(90, 230, 255), Color3.fromRGB(255, 205, 70), Color3.fromRGB(255, 50, 50)
local HEAVY = 1100000 -- triangles in view that still ran at 60 frames a second on Jonny's PC
local MANY = 20 -- more than this asks first
local terrain = workspace.Terrain

local ui = Ui.new(plugin, "SetDresser", NAME, "It places and scatters the game's own props, so they sit on the land and stay out of the way.")
local ok, why = Place()
local list, byId = Props.list()
if ok and #list == 0 then
	ok, why = false, "There are no models in ServerStorage.TownModels."
end
if not ok then
	ui:text(`{why} {NAME} only works in your game's place.`)
	plugin.Unloading:Connect(function()
		ui.changed:Disconnect()
	end)
	return
end

local game_, looks = nil :: any, nil :: any -- game_: { map, protect }, read again each time a tool is picked and after each change
local mode, group = "off", nil
local chosen = {} :: { any } -- one prop for placing, or the mix for scattering
local set = { yaw = 0, size = 1, small = 0.85, big = 1.2, lean = 0, radius = 40, gap = 16, steepest = 25, groups = 0.5 }
local plan, brushing = nil :: any, false
local asking = nil :: any -- { words, yes, act } something for more than MANY props, waiting for a yes
local result, load, showMode, tools, settings_, planned, tidying
local drawSettings, drawPlan, drawTidy

local function read()
	game_ = { map = Data("GameCore.Data.Mainland"), protect = Protect.new() }
	looks = Data("GameCore.Data.ZoneLooks").zones
end

---------------------------------------------------------------- In the 3D view (never part of the place)

local marks = Instance.new("Folder")
marks.Name, marks.Archivable, marks.Parent = "WildboundSetDresserMarks", false, CoreGui
local function wires(thickness: number): any
	local w = Instance.new("WireframeHandleAdornment")
	w.Adornee, w.AlwaysOnTop, w.Thickness, w.Parent = terrain, true, thickness, marks
	return w
end
local ghost, dots = wires(3), wires(2)

local function draw(w: any, frame: CFrame, foot: any, colour: Color3, whole: boolean) -- its outline; whole: as a box with an arrow at its front
	local function at(a, b, y)
		return frame * Vector3.new(foot.cx + a * foot.x, y, foot.cz + b * foot.z)
	end
	w.Color3 = colour
	for _, y in if whole then { 0.2, foot.tall } else { 0.5 } do
		w:AddPath({ at(-1, -1, y), at(1, -1, y), at(1, 1, y), at(-1, 1, y) }, true)
	end
	w:AddLine(at(0, 0, 0), at(0, 0, foot.tall))
	if whole then
		for _, c in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			w:AddLine(at(c[1], c[2], 0), at(c[1], c[2], foot.tall))
		end
		local tip, side = frame * Vector3.new(foot.cx, 0.5, foot.cz - foot.z - 4), math.min(foot.x, 2)
		w:AddPath({ at(0, -1, 0.5), tip, tip + frame.RightVector * side - frame.LookVector * side, tip, tip - frame.RightVector * side - frame.LookVector * side }, false)
	end
end

local params = RaycastParams.new()
params.FilterType, params.IgnoreWater = Enum.RaycastFilterType.Include, true
params.FilterDescendantsInstances = { terrain }
local mouse = plugin:GetMouse()
local function aim(): Vector3?
	local hit = workspace:Raycast(mouse.UnitRay.Origin, mouse.UnitRay.Direction * 5000, params)
	return if hit then hit.Position else nil
end

local function forget()
	plan = nil
	dots:Clear()
	drawPlan()
end

---------------------------------------------------------------- Placing one

local spot = nil :: any -- under the mouse: { x, z, frame, k, foot, hard, notes, maybe }
local function weigh(x: number, z: number)
	local prop = chosen[1]
	local foot = Props.scaled(prop.foot, set.size)
	local frame, sink = Props.stand(prop, x, z, foot, set.yaw, set.lean)
	ghost:Clear()
	spot = nil
	if frame then
		local hard, notes, maybe = Props.check(prop, frame, sink, foot, game_)
		spot = { x = x, z = z, frame = frame, foot = foot, k = set.size, hard = hard, notes = notes, maybe = maybe }
		draw(ghost, frame, foot, if hard then WRONG elseif #notes > 0 then CARE else GOOD, true)
	end
end
local function again() -- a slider moved: show it where it was
	if mode == "place" and spot then
		weigh(spot.x, spot.z)
	end
end

local function place()
	local prop, at = chosen[1], spot
	if not at then
		return
	elseif at.hard then
		result.Text = `Not placed: {at.hard}.`
		return
	end
	local made
	local done, message = Record(`Place {prop.name}`, function()
		made = Props.make(prop, at.frame, at.k, Props.home(game_, at.x, at.z) :: Instance, looks)
	end)
	if not done then
		result.Text = `Nothing was placed. {message}`
		return
	end
	Selection:Set({ made })
	local said = { `{prop.name} is in {made.Parent:GetFullName()}.` }
	for _, note in at.notes do
		table.insert(said, note)
	end
	if at.maybe then
		table.insert(said, "Some paths are made of this ground, so check that it isn't on one.")
	end
	table.insert(said, "Undo takes it away.")
	result.Text = table.concat(said, " ")
	drawTidy()
end

---------------------------------------------------------------- Scattering

local function brush()
	brushing = true
	plan = plan or Scatter.new(table.clone(chosen), set, game_)
	local last, stood = nil, #plan.spots
	while brushing do
		local at = aim()
		if at and (not last or (at - last).Magnitude > set.radius * 0.3) then
			last = at
			local from = #plan.spots
			plan:stamp(at.X, at.Z, set.radius)
			for i = from + 1, #plan.spots do
				draw(dots, plan.spots[i].frame, plan.spots[i].foot, GOOD, false)
			end
		end
		task.wait(0.05)
	end
	if #plan.spots == stood then
		result.Text = if #plan.spots >= Scatter.MOST then `That's {Scatter.MOST}, the most for one go. Place these first.` else "Nothing fits there with these settings. Try smaller spacing, a steeper slope or another spot."
	else
		result.Text = "Nothing is placed yet. Brush some more, or press the button below."
	end
	drawPlan()
end

local function placePlan()
	local spots = plan.spots
	local done, message = Record(`Scatter {#spots} props`, function()
		for _, s in spots do
			Props.make(s.prop, s.frame, s.k, s.home, looks)
		end
	end)
	if done then
		forget()
	end
	result.Text = if done then `Placed {#spots} props. Undo takes them all away.` else `Nothing was placed. {message}`
end

drawPlan = function()
	if planned then
		ui:remove(planned)
		planned = nil
	end
	if plan and #plan.spots > 0 then
		planned = ui:group(tools)
		if plan.maybe > 0 then
			ui:text(`{plan.maybe} of them stand on ground that some paths are made of. Look before you place them.`, nil, planned)
		end
		ui:button(`Place {#plan.spots} prop{if #plan.spots == 1 then "" else "s"}`, true, placePlan, planned)
		ui:button("Forget these", false, function()
			forget()
			result.Text = "Nothing was placed."
		end, planned)
	end
end

---------------------------------------------------------------- Tidying what is selected

local function picked(): ({ any }, { [string]: number })
	local out, left = {}, {}
	for _, item in Selection:Get() do
		if item:IsA("PVInstance") then
			local one, reason = Props.placed(item, byId)
			if one then
				table.insert(out, one)
			elseif reason then
				left[reason] = (left[reason] or 0) + 1
			end
		end
	end
	return out, left
end

local function change(label: string, act: ({ any }) -> number, words: string)
	local items = picked()
	local count = 0
	local done, message = Record(label, function()
		count = act(items)
	end)
	asking = nil
	result.Text = if done then `{words} {count} of {#items}. {if count < #items then (if string.find(label, "^Swap") then "The others would be too close to something. " else "The others were fine as they are. ") else ""}Undo puts them back.` else `Nothing was changed. {message}`
	drawTidy()
end
local function ask(label: string, act: ({ any }) -> number, words: string)
	local fine, problem = pcall(read)
	if not fine then
		result.Text = problem
	elseif #(picked()) > MANY then
		asking = { label = label, act = act, words = words }
		drawTidy()
	else
		change(label, act, words)
	end
end
local function settle(slide: boolean): ({ any }) -> number
	return function(items)
		local count = 0
		for _, one in items do
			local frame = Props.settle(one, slide, game_)
			if frame and (frame.Position - one.item:GetPivot().Position).Magnitude > 0.05 then
				one.item:PivotTo(frame)
				count += 1
			end
		end
		return count
	end
end
local function swap(prop: any): ({ any }) -> number
	return function(items)
		local made = {}
		for _, one in items do
			local now = one.item:GetPivot()
			local k, look = one.k, now.LookVector
			local foot = Props.scaled(prop.foot, k)
			local frame, sink = Props.stand(prop, now.Position.X, now.Position.Z, foot, math.deg(math.atan2(-look.X, -look.Z)), set.lean)
			if frame and not Props.check(prop, frame, sink, foot, game_, one.item) then
				table.insert(made, Props.make(prop, frame, k, one.item.Parent, looks))
				one.item.Parent = nil -- (not Destroy, so undo can bring it back)
			end
		end
		Selection:Set(made)
		return #made
	end
end

drawTidy = function()
	if tidying then
		ui:remove(tidying)
	end
	tidying = ui:group(ui.tidyHolder)
	local items, left = picked()
	if #items == 0 then
		ui:text("Select props in the view or the Explorer first. Drag a box round them to take many.", "dim", tidying)
	end
	for reason, n in left do
		ui:text(`{n} left alone: {reason}.`, "dim", tidying)
	end
	if #items == 0 then
		return
	end
	if asking then
		ui:text(`{asking.label}? That is {#items} props.`, nil, tidying)
		ui:button("Yes", true, function()
			local a = asking
			change(a.label, a.act, a.words)
		end, tidying)
		ui:button("No", false, function()
			asking = nil
			drawTidy()
		end, tidying)
		return
	end
	ui:text(`{#items} prop{if #items == 1 then "" else "s"} selected.`, "dim", tidying)
	ui:button("Settle on the ground", false, function()
		ask("Settle the selected props", settle(false), "Settled")
	end, tidying)
	ui:button("Slide to flatter ground", false, function()
		ask("Slide the selected props to flatter ground", settle(true), "Moved")
	end, tidying)
	local prop = chosen[1]
	if prop then
		ui:button(`Swap for: {prop.name}`, false, function()
			ask(`Swap the selected props for {prop.name}`, swap(prop), "Swapped")
		end, tidying)
	end
end

---------------------------------------------------------------- Panel

local cells = {} :: { [string]: any }
local function light() -- which pictures are chosen
	for id, cell in cells do
		local on = table.find(chosen, byId[id]) ~= nil
		ui.painted[cell] = if on then { BackgroundColor3 = "DialogMainButton", TextColor3 = "DialogMainButtonText" } else { BackgroundColor3 = "Button", TextColor3 = "ButtonText" }
		ui:colour(cell, ui.painted[cell])
	end
end

local function pick(prop: any)
	local at = table.find(chosen, prop)
	if mode == "scatter" then
		if at then
			table.remove(chosen, at)
		else
			table.insert(chosen, prop)
		end
		if plan then
			plan.mix = table.clone(chosen)
		end
	else
		chosen = { prop }
	end
	light()
	drawSettings()
	drawTidy()
end

local function picture(cell: Instance, prop: any)
	local view = ui:add("ViewportFrame", cell, { Size = UDim2.new(1, -8, 1, -34), Position = UDim2.fromOffset(4, 4), BackgroundTransparency = 1 })
	local shown = prop.source:Clone()
	shown:PivotTo(CFrame.new())
	shown.Parent = view
	local size, middle
	if shown:IsA("Model") then
		local frame
		frame, size = shown:GetBoundingBox()
		middle = frame.Position
	else
		size, middle = shown.Size, shown.Position
	end
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	camera.CFrame = CFrame.lookAt(middle + Vector3.new(0.55, 0.35, -0.8).Unit * size.Magnitude * 1.35, middle)
	camera.Parent = view
	view.CurrentCamera = camera
end

local grid
local function drawGroup() -- only one group's pictures at a time: each is a small 3D view
	if grid then
		for _, cell in cells do
			ui.painted[cell] = nil
		end
		ui:remove(grid)
	end
	cells = {}
	local shown = {}
	for _, prop in list do
		if prop.group == group then
			table.insert(shown, prop)
		end
	end
	grid = ui:add("Frame", ui.gridHolder, { Size = UDim2.new(1, 0, 0, math.ceil(#shown / 3) * 122), BackgroundTransparency = 1 })
	ui:add("UIGridLayout", grid, { CellSize = UDim2.new(1 / 3, -6, 0, 116), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	for _, prop in shown do
		local cell = ui:button(prop.name, false, function()
			pick(prop)
		end, grid)
		cell.TextYAlignment, cell.TextSize = Enum.TextYAlignment.Bottom, 14
		cells[prop.id] = cell
		picture(cell, prop)
	end
	light()
end

drawSettings = function()
	if settings_ then
		ui:remove(settings_)
	end
	settings_ = ui:group(ui.settingsHolder)
	local names = {}
	for _, prop in chosen do
		table.insert(names, prop.name)
	end
	ui:text(if #names == 0 then "Choose a picture above." else `Chosen: {table.concat(names, ", ")}`, nil, settings_)
	for _, prop in chosen do
		if prop.note then
			ui:text(prop.note, "dim", settings_)
		end
	end
	local function slider(words: string, key: string, low: number, high: number, step: number, show: (number) -> string)
		ui:slider(words, low, high, step, (set :: any)[key], show, function(value)
			(set :: any)[key] = value
			again()
		end, settings_)
	end
	local function times(value)
		return `{string.format("%.2f", value)} times`
	end
	local function studs(value)
		return `{value} studs`
	end
	local function share(value)
		return `{math.round(value * 100)}%`
	end
	if mode == "place" then
		slider("Turn", "yaw", 0, 355, 5, function(value)
			return `{value} degrees`
		end)
		slider("Size", "size", 0.4, 2.5, 0.05, times)
	elseif mode == "scatter" then
		slider("Brush", "radius", 10, 120, 5, studs)
		slider("Spacing", "gap", 4, 60, 2, studs)
		slider("Smallest", "small", 0.4, 2.5, 0.05, times)
		slider("Largest", "big", 0.4, 2.5, 0.05, times)
		slider("Steepest slope", "steepest", 5, 45, 1, function(value)
			return `{value} degrees`
		end)
		slider("Groups with gaps between", "groups", 0, 1, 0.1, share)
	end
	if mode ~= "off" then
		slider("Lean with the slope", "lean", 0, 1, 0.1, share)
	end
end

local function setMode(new: string)
	brushing = false
	if new ~= "off" then
		local fine, problem = pcall(read)
		if not fine then
			showMode(mode)
			result.Text = problem
			return
		end
		if mode == "off" then
			plugin:Activate(true)
		end
	end
	mode, spot = new, nil
	ghost:Clear()
	if mode == "place" then
		chosen = { chosen[1] }
	end
	light()
	forget()
	showMode(mode)
	drawSettings()
	drawTidy()
	result.Text = if mode == "place" then "Choose a picture, then click on the land." elseif mode == "scatter" then "Choose one or more pictures, then drag over the land. You see where they go before anything is placed." else "Pick a tool to begin."
	if mode == "off" then
		plugin:Deactivate()
	end
end

mouse.Move:Connect(function()
	if mode == "place" and chosen[1] and game_ then
		local at = aim()
		if at then
			weigh(at.X, at.Z)
		end
	end
end)
mouse.Button1Down:Connect(function()
	if mode == "off" or brushing then
		return
	elseif #chosen == 0 then
		result.Text = "Choose a picture first."
	elseif mode == "place" then
		local at = aim()
		if at then
			weigh(at.X, at.Z)
			place()
		end
	else
		task.spawn(brush)
	end
end)
mouse.Button1Up:Connect(function()
	brushing = false
end)
plugin.Deactivation:Connect(function() -- another tool was picked in Studio
	if mode ~= "off" then
		setMode("off")
	end
end)

load = ui:text("", "dim")
ui:text("Tool", "section")
showMode = ui:choice({ { "place", "Place one" }, { "scatter", "Scatter" }, { "off", "Put away" } }, "off", setMode, nil, 3)
result = ui:text("Pick a tool to begin.")
tools = ui:group()
ui:text("Props", "section")
local groups = {}
for _, each in Props.GROUPS do
	for _, prop in list do
		if prop.group == each[1] then
			table.insert(groups, each)
			break
		end
	end
end
group = groups[1][1]
ui:choice(groups, group, function(id)
	group = id
	drawGroup()
end, nil, 2)
ui.gridHolder = ui:group()
ui.settingsHolder = ui:group()
drawSettings()
ui:text("Tidy what is selected", "section")
ui.tidyHolder = ui:group()

-- The pictures and the count of triangles only while the panel is open
local run = 0
local function opened()
	run += 1
	local this = run
	if not ui.widget.Enabled then
		if mode ~= "off" then
			setMode("off")
		end
		return
	end
	drawGroup()
	drawTidy()
	task.spawn(function()
		local stats = game:GetService("Stats")
		while this == run do
			local n = stats.SceneTriangleCount
			load.Text = `In view: {string.format("%.2f", n / 1000000)} million triangles, drawn in {stats.SceneDrawcallCount} batches.{if n > HEAVY then " THAT IS HEAVY: above 1.1 million the game may run slowly. Place no more here." else ""}`
			task.wait(1)
		end
	end)
end
ui.widget:GetPropertyChangedSignal("Enabled"):Connect(opened)
local selected = Selection.SelectionChanged:Connect(function()
	if ui.widget.Enabled then
		asking = nil
		drawTidy()
	end
end)
if ui.widget.Enabled then
	opened()
end
local function undone()
	if mode ~= "off" and not brushing then -- an outpost or a battle spot may have changed
		pcall(read)
	end
end
local undo, redo = ChangeHistoryService.OnUndo:Connect(undone), ChangeHistoryService.OnRedo:Connect(undone)
plugin.Unloading:Connect(function()
	run += 1
	brushing = false
	for _, each in { selected, undo, redo, ui.changed } do
		each:Disconnect()
	end
	marks:Destroy()
end)
