--[[
	Ground Painter: paints and gently shapes Wildbound's land without losing the game's ground pictures.
	Built into GroundPainter.rbxmx by build.mjs; edit the files in src, not that one.
]]
local RunService = game:GetService("RunService")
if RunService:IsRunning() then
	return
end
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local CoreGui = game:GetService("CoreGui")
local Core = script:WaitForChild("Core")
local Data, Place, Protect, Record, Slots, Ui, Zones = require(Core.Data), require(Core.Place), require(Core.Protect), require(Core.Record), require(Core.Slots), require(Core.Ui), require(Core.Zones)
local Brush, Repair = require(script.Brush), require(script.Repair)

local CELL = 4
local CHANNELS = { "SolidMaterialIndex", "SolidOccupancy", "LiquidOccupancy" }
local TOOLS = { { "paint", "Paint" }, { "raise", "Raise" }, { "lower", "Lower" }, { "flatten", "Flatten" }, { "smooth", "Smooth" }, { "off", "Put away" } }
local HELD = { raise = true, lower = true, smooth = true } -- these keep working while the mouse is held still
local READY, KEPT = Color3.fromRGB(255, 205, 70), Color3.fromRGB(255, 50, 50)
local terrain = workspace.Terrain

local ui = Ui.new(plugin, "GroundPainter", "Ground Painter", "It paints and gently shapes the land with the game's own grounds. Every stroke is one undo step.")
local ok, why = Place()
if not ok then
	ui:text(`{why} Ground Painter only works in your game's place.`)
	plugin.Unloading:Connect(function()
		ui.changed:Disconnect()
	end)
	return
end

local map, names = Data("GameCore.Data.Mainland"), {}
for _, zone in Data("GameCore.Data.WildZones") do
	names[zone.id] = zone.name
end
local tool, zone, slot, radius, strength = "off", map.ids[1], nil, 16, 0.4
local steepRock, allowKept, stroking, busy, cancelled = true, false, false, false, false
local places = {} -- ground to repair, found but not yet repaired
local protect = nil -- read again each time the panel opens
local function keepOff(position: Vector3, reach: number): string?
	protect = protect or Protect.new()
	return protect:why(position, reach)
end

---------------------------------------------------------------- In the 3D view (never part of the place)

local marks = Instance.new("Folder")
marks.Name, marks.Archivable, marks.Parent = "WildboundGroundPainterMarks", false, CoreGui
local ball = Instance.new("SphereHandleAdornment")
ball.Adornee, ball.Transparency, ball.Color3, ball.Visible, ball.Parent = terrain, 0.75, READY, false, marks
local outline = Instance.new("WireframeHandleAdornment")
outline.Adornee, outline.AlwaysOnTop, outline.Thickness, outline.Color3, outline.Parent = terrain, true, 3, Color3.fromRGB(255, 70, 160), marks

local mouse = plugin:GetMouse()
local params = RaycastParams.new()
params.FilterType, params.IgnoreWater = Enum.RaycastFilterType.Include, true
params.FilterDescendantsInstances = { terrain }
local function under(origin: Vector3, direction: Vector3): Vector3?
	local hit = workspace:Raycast(origin, direction * 5000, params)
	return if hit then hit.Position else nil
end
local function aim(): Vector3?
	return under(mouse.UnitRay.Origin, mouse.UnitRay.Direction)
end

---------------------------------------------------------------- Panel

local result, showTool, showZone, grounds, more, repairBox
local everything = false -- also show the other zones' grounds

local function drawGrounds()
	if more then
		ui:remove(more)
	end
	more = ui:group(grounds)
	local near, rest, belongs = {}, {}, false
	for n = 2, 63 do
		local ground = Slots[n]
		local material, _, tint = terrain:GetMaterialSlot(n)
		if material and not ground.unused and not ground.cave then
			local own = ground.zones ~= nil and table.find(ground.zones, zone) ~= nil
			belongs = belongs or own and n == slot
			table.insert(if own then near else rest, { n, ground.name, tint })
		end
	end
	if not belongs and not everything then
		slot = near[1] and near[1][1]
		for _, item in near do -- its main grass, earth or stone
			if string.find(Slots[item[1]].role, "main", 1, true) then
				slot = item[1]
				break
			end
		end
	end
	local note
	local showNear, showRest
	local function pick(n)
		slot = n
		showNear(n)
		if showRest then
			showRest(n)
		end
		note.Text = `{Slots[n].name}: {Slots[n].role}. Slot {n}.`
	end
	showNear = ui:choice(near, slot, pick, more, 2)
	note = ui:text("", "dim", more)
	ui:button(if everything then "Hide the other grounds" else "Show town, paths and other zones", false, function()
		everything = not everything
		drawGrounds()
	end, more)
	if everything then
		showRest = ui:choice(rest, slot, pick, more, 2)
	end
	if slot then
		pick(slot)
	end
end

local function forget() -- what was found may no longer be true
	places = {}
	outline:Clear()
	if repairBox then
		ui:remove(repairBox)
		repairBox = nil
	end
end

local function setTool(name: string)
	stroking = false
	tool, ball.Visible = name, false
	showTool(name)
	if name == "off" then
		plugin:Deactivate()
	else
		plugin:Activate(true)
		result.Text = if name == "paint" then "Drag over the land to paint." else "Drag over the land. Water and land touching it stay as they are."
	end
end

---------------------------------------------------------------- Brushes

local function touch(stroke: any, position: Vector3)
	local kept = keepOff(position, stroke.radius * CELL)
	if kept and (stroke.tool ~= "paint" or not allowKept) then
		stroke.kept = kept
		return
	end
	local at = position / CELL - Vector3.new(0.5, 0.5, 0.5) -- voxel values sit at voxel centres
	local r = math.ceil(stroke.radius) + Brush.REACH + 1
	local x0, y0, z0, size = math.floor(at.X) - r, math.floor(at.Y) - r, math.floor(at.Z) - r, 2 * r + 2
	local from = Vector3.new(x0, y0, z0) * CELL
	local region = Region3.new(from, from + Vector3.new(size, size, size) * CELL)
	local v = terrain:ReadVoxelChannels(region, CELL, CHANNELS)
	local box = { slots = v.SolidMaterialIndex, fill = v.SolidOccupancy, water = v.LiquidOccupancy, w = size, h = size, d = size, x0 = x0, y0 = y0, z0 = z0 }
	local changed, note
	if stroke.tool == "paint" then
		stroke.rock = if steepRock then Zones.cliff(map.zoneAt(position.X, position.Z) or zone) else nil
		changed, note = Brush.paint(box, stroke, at.X, at.Y, at.Z)
		stroke.path = stroke.path or note
	else
		changed, note = Brush.shape(box, stroke, at.X, at.Y, at.Z)
		stroke.water = stroke.water or note
	end
	if changed > 0 then
		stroke.changed += changed
		terrain:WriteVoxelChannels(region, CELL, { SolidMaterialIndex = box.slots, SolidOccupancy = box.fill, LiquidOccupancy = box.water })
	end
end

local function drag()
	local start = aim()
	if not start or busy or (tool == "paint" and not slot) then
		return
	end
	stroking = true
	forget()
	local green, stone = {}, {}
	for n = 2, 63 do
		local material = terrain:GetMaterialSlot(n)
		green[n] = material == Enum.Material.Grass or material == Enum.Material.LeafyGrass
		stone[n] = material == Enum.Material.Slate or material == Enum.Material.Rock
	end
	local stroke = { tool = tool, slot = slot, radius = radius / CELL, k = strength, changed = 0, green = green, stone = stone,
		y = (start.Y - 2) / CELL - 0.5 } -- (terrain shows about 2 studs above its voxels)
	local done, message = Record(if tool == "paint" then `Paint {Slots[slot].name}` else "Shape the land", function()
		local last = nil
		local gap = math.max(1, stroke.radius * 0.25) * CELL
		while stroking do
			local position = aim()
			if position and (not last or HELD[stroke.tool]) then
				touch(stroke, position)
				last = position
			elseif position and (position - last).Magnitude >= gap then
				local steps = math.min(12, (position - last).Magnitude // gap)
				for i = 1, steps do
					touch(stroke, last + (position - last) * (i / steps))
				end
				last = position
			end
			task.wait(0.05)
		end
	end)
	stroking = false
	local said = {}
	if not done then
		table.insert(said, `That stroke was not applied. {message}`)
	elseif stroke.changed > 0 then
		table.insert(said, if stroke.tool == "paint" then `Painted {Slots[stroke.slot].name}.` else "Done.")
	elseif not stroke.kept and not stroke.water then
		table.insert(said, "Nothing needed changing there.")
	end
	if stroke.kept then
		table.insert(said, `Left alone: {stroke.kept}.`)
	end
	if stroke.water then
		table.insert(said, "Land touching water was left as it is.")
	end
	if stroke.path then
		table.insert(said, "Some of that was a path. Undo if you didn't mean to.")
	end
	result.Text = table.concat(said, " ")
end

mouse.Button1Down:Connect(function()
	if tool ~= "off" and not stroking then
		task.spawn(drag)
	end
end)
mouse.Button1Up:Connect(function()
	stroking = false
end)
mouse.Move:Connect(function()
	if tool == "off" then
		return
	end
	local position = aim()
	ball.Visible = position ~= nil
	if position then
		local kept = keepOff(position, radius)
		local blocked = kept and (tool ~= "paint" or not allowKept)
		ball.CFrame, ball.Radius, ball.Color3 = CFrame.new(position), radius, if blocked then KEPT else READY
		if blocked and not stroking then
			result.Text = `Protected: {kept}.`
		end
	end
end)
plugin.Deactivation:Connect(function() -- another tool was picked in Studio
	stroking = false
	tool, ball.Visible = "off", false
	showTool("off")
end)

---------------------------------------------------------------- Repair

local progress
local function look()
	if busy or stroking then
		return
	end
	forget()
	setTool("off")
	busy, cancelled = true, false
	protect = nil
	local eye = workspace.CurrentCamera.CFrame
	local spot = under(eye.Position, eye.LookVector) or eye.Position
	local rested = os.clock()
	local fine, found, kept, puzzling = pcall(Repair.find, map, spot, function(position, reach)
		return if allowKept then nil else keepOff(position, reach)
	end, function(done, of)
		if os.clock() - rested > 0.03 then
			progress.set("Looking at the ground", done / of)
			task.wait()
			rested = os.clock()
		end
		if cancelled then
			error("cancelled", 0)
		end
	end)
	busy = false
	progress.hide()
	if not fine then
		result.Text = if found == "cancelled" then "Cancelled. Nothing was changed." else `Couldn't look: {found}`
		return
	end
	places = found
	local said = if #places == 0 then "No lost ground found to repair within about 280 studs." else `Found {#places} place{if #places == 1 then "" else "s"} to repair, outlined in pink. Nothing has changed yet.`
	if kept > 0 then
		said ..= ` {kept} more on protected land.`
	end
	if puzzling > 0 then
		said ..= ` {puzzling} more with no good ground beside them: paint those.`
	end
	result.Text = said
	if #places == 0 then
		return
	end
	repairBox = ui:group(grounds.Parent)
	ui:button(`Repair {#places} place{if #places == 1 then "" else "s"}`, true, function()
		local list, changed = places, 0
		local done, message = Record("Repair lost ground", function()
			changed = Repair.apply(list)
		end)
		forget()
		result.Text = if done then `Repaired {#list} place{if #list == 1 then "" else "s"} ({changed} voxels). Undo puts them back.` else `Nothing was changed. {message}`
	end, repairBox)
	for n, item in places do
		local low, high = Vector3.new(math.huge, 0, math.huge), Vector3.new(-math.huge, 0, -math.huge)
		for _, cell in item.cells do
			low, high = Vector3.new(math.min(low.X, cell[1] - 2), 0, math.min(low.Z, cell[2] - 2)), Vector3.new(math.max(high.X, cell[1] + 2), 0, math.max(high.Z, cell[2] + 2))
		end
		local y = item.at.Y + 2
		outline:AddPath({ Vector3.new(low.X, y, low.Z), Vector3.new(high.X, y, low.Z), Vector3.new(high.X, y, high.Z), Vector3.new(low.X, y, high.Z) }, true)
		if n <= 30 then -- more lines would only slow the panel
			ui:button(`About {item.across} studs across, becomes {Slots[item.to].name}`, false, function()
				local camera = workspace.CurrentCamera
				camera.CFrame = CFrame.lookAt(item.at + Vector3.new(28, 34, 28), item.at)
				camera.Focus = CFrame.new(item.at)
			end, repairBox)
		elseif n == 31 then
			ui:text(`And {#places - 30} more.`, "dim", repairBox)
		end
	end
end
ChangeHistoryService.OnUndo:Connect(forget)
ChangeHistoryService.OnRedo:Connect(forget)

---------------------------------------------------------------- Putting the panel together

ui:text("Brush", "section")
showTool = ui:choice(TOOLS, tool, setTool, nil, 3)
result = ui:text("Pick a brush, then drag over the land.")
ui:slider("Size", 4, 60, 2, radius, function(value)
	return `{value} studs each way`
end, function(value)
	radius = value
end)
ui:slider("Strength of the shaping brushes", 0.1, 1, 0.1, strength, function(value)
	return `{math.round(value * 100)}%`
end, function(value)
	strength = value
end)

ui:text("Ground", "section")
local zoneList = {}
for _, id in map.ids do
	table.insert(zoneList, { id, names[id] })
end
showZone = ui:choice(zoneList, zone, function(id)
	zone = id
	drawGrounds()
end, nil, 2)
ui:button("The zone I'm looking at", false, function()
	local eye = workspace.CurrentCamera.CFrame
	local spot = under(eye.Position, eye.LookVector) or eye.Position
	local id = map.zoneAt(spot.X, spot.Z)
	if id then
		zone = id
		showZone(id)
		drawGrounds()
	else
		result.Text = "You aren't looking at any zone."
	end
end)
grounds = ui:group()
drawGrounds()
local function switch(words: string, get: () -> boolean, set: (boolean) -> ())
	local item
	item = ui:button("", false, function()
		set(not get())
		item.Text = `{words}: {if get() then "On" else "Off"}`
	end)
	item.Text = `{words}: {if get() then "On" else "Off"}`
	return item
end
switch("Rock where it's steep", function()
	return steepRock
end, function(on)
	steepRock = on
end)
local keptSwitch = switch("Allow painting on protected land", function()
	return allowKept
end, function(on)
	allowKept = on
end)
ui:text("The shaping brushes never work on protected land.", "dim")

ui:text("Repair", "section")
ui:text("Finds ground that lost its picture, or that belongs to another zone, round the middle of your view.", "dim")
ui:button("Look for lost ground", false, look)
progress = ui:progress(function()
	cancelled = true
end)

ui.widget:GetPropertyChangedSignal("Enabled"):Connect(function()
	protect = nil
	if not ui.widget.Enabled then
		cancelled = true
		setTool("off")
		forget()
		if allowKept then -- has to be chosen again each time
			allowKept = false
			keptSwitch.Text = "Allow painting on protected land: Off"
		end
	end
end)
plugin.Unloading:Connect(function()
	stroking, cancelled = false, true
	ui.changed:Disconnect()
	marks:Destroy()
end)
