--[[
	Roblox Terrain Studio plugin: generates landscapes straight into Studio's terrain and sculpts them.
	Built into TerrainStudio.rbxmx by build.mjs; edit this file, not that one.
]]
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local CoreGui = game:GetService("CoreGui")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local StudioService = game:GetService("StudioService")

if RunService:IsRunning() then
	return -- terrain is edited in Edit mode only
end

local Generator = require(script:WaitForChild("Generator"))
local Data = HttpService:JSONDecode(require(script:WaitForChild("Data"))) -- presets, landforms, ranges and biomes from the browser app

local CELL = 4 -- studs per voxel
local HEIGHT = Generator.HEIGHT
local BLOCK = 32 -- columns written at a time
local MAP_ATTRIBUTE = "TerrainStudio" -- on Terrain: where the last map is and how its materials were chosen
local CHANNELS = { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" }
local AIR = Enum.Material.Air
local M = Enum.Material

-- soft ground, rock, bare earth, sand, snow, basalt, lava
local BIOME_MATERIALS = {
	meadow = { M.Grass, M.Rock, M.Ground, M.Sand, M.Snow, M.Basalt, M.CrackedLava },
	alpine = { M.Grass, M.Rock, M.Ground, M.Sand, M.Snow, M.Basalt, M.CrackedLava },
	desert = { M.Sand, M.Sandstone, M.Ground, M.Sand, M.Snow, M.Basalt, M.CrackedLava },
	autumn = { M.LeafyGrass, M.Rock, M.Ground, M.Sand, M.Snow, M.Basalt, M.CrackedLava },
	ash = { M.Ground, M.Rock, M.Mud, M.Sand, M.Snow, M.Basalt, M.CrackedLava },
}
local MATERIAL_NAMES = { "Soft ground", "Rock", "Bare earth", "Sand", "Snow", "Basalt", "Lava" }
local TOOLS = {
	{ "raise", "Raise", "Hold to push the surface out." },
	{ "lower", "Lower", "Hold to wear it away." },
	{ "smooth", "Smooth", "Softens edges and ledges." },
	{ "flatten", "Flatten", "Levels to the height where you start." },
	{ "cliff", "Cliff", "Pulls up a sheer-sided block. Drag to extend it." },
	{ "dig", "Dig", "Cuts caves, arches and overhangs." },
	{ "paint", "Paint", "Covers the surface with one material." },
}
local HELD = { raise = true, lower = true, smooth = true } -- these keep working while the mouse is held still
local DOWNWARD = { canyon = true, valley = true, basin = true }

local terrain = workspace.Terrain
local project, place -- place = centre of the map in voxels
local selected = 1
local tool = nil -- a brush name, or "place" while choosing where a landform goes
local brush = { r = 9, k = 0.5, mat = 1 }
local job = nil -- the build in progress
local status = ""
local openChoice = nil
local redraw, showGuides, build

---------------------------------------------------------------- Project

local function number(range, value)
	return if type(value) == "number" and value == value then math.clamp(value, range[1], range[2]) else range[4]
end

local function findIn(list, key)
	for i, item in list do
		if item[1] == key then
			return item, i
		end
	end
	return nil
end

-- Checks a saved or imported project and fills in anything missing. Returns nil if it is not one.
local function conform(raw)
	if type(raw) ~= "table" or type(raw.landforms) ~= "table" then
		return nil
	end
	local function pick(ranges, from)
		local out = {}
		for key, range in ranges do
			out[key] = number(range, if type(from) == "table" then from[key] else nil)
		end
		return out
	end
	local out = {
		name = if findIn(Data.presets, raw.name) then raw.name else "",
		size = if raw.size == 128 or raw.size == 192 then raw.size else 256,
		biome = if BIOME_MATERIALS[raw.biome] then raw.biome else "meadow",
		global = pick(Data.global, raw.global),
		landforms = {},
		strokes = {},
	}
	for _, form in raw.landforms do
		if type(form) == "table" and findIn(Data.forms, form.type) and #out.landforms < 24 then
			local copy = pick(Data.form, form)
			copy.type = form.type
			table.insert(out.landforms, copy)
		end
	end
	for _, stroke in if type(raw.strokes) == "table" then raw.strokes else {} do
		local good = type(stroke) == "table" and findIn(TOOLS, stroke.tool) and type(stroke.at) == "table"
		for _, value in if good then stroke.at else {} do
			good = good and type(value) == "number"
		end
		if good then
			table.insert(out.strokes, {
				tool = stroke.tool,
				r = number({ 1, 40, 1, 8 }, stroke.r),
				k = number({ 0, 1, 0, 0.5 }, stroke.k),
				y = number({ 0, HEIGHT, 1, 0 }, stroke.y),
				mat = math.floor(number({ 0, 6, 1, 0 }, stroke.mat)),
				at = stroke.at,
			})
		end
	end
	return out
end

local function decode(text)
	local ok, raw = pcall(HttpService.JSONDecode, HttpService, text)
	return if ok then conform(raw) else nil
end

local function save()
	pcall(plugin.SetSetting, plugin, "project", HttpService:JSONEncode(project)) -- losing the autosave must not stop the work
	plugin:SetSetting("place", place)
end

local function changed()
	save()
	showGuides()
end

-- Where the map's corner goes, in voxels. Its ground level sits at height 0.
local function corner()
	return place.x - project.size / 2, -math.round(project.global.ground / CELL), place.z - project.size / 2
end

local function lastMap()
	local text = terrain:GetAttribute(MAP_ATTRIBUTE)
	local ok, map = pcall(HttpService.JSONDecode, HttpService, text or "")
	return if ok and type(map) == "table" and map.size then map else nil
end

local function region(x, y, z, w, h, d)
	local from = Vector3.new(x, y, z) * CELL
	return Region3.new(from, from + Vector3.new(w, h, d) * CELL)
end

---------------------------------------------------------------- Building

-- Runs `change` as one undo step. Returns whether it worked, and the error if it did not.
local function record(label, change)
	local id = ChangeHistoryService:TryBeginRecording(label)
	if not id then
		return false, "Studio is busy with another change. Try again."
	end
	local ok, message = pcall(change)
	ChangeHistoryService:FinishRecording(id, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
	return ok, message
end

local function setStatus(text)
	status = text
	redraw(true)
end

local function paletteFor(biome)
	local palette = table.clone(BIOME_MATERIALS[biome])
	palette.air = AIR
	return palette
end

local function applyColours(biome)
	local done = {}
	for i, hex in findIn(Data.biomes, biome)[3] do
		local material = BIOME_MATERIALS[biome][i]
		if not done[material] then
			done[material] = true
			terrain:SetMaterialColor(material, Color3.fromHex(hex))
		end
	end
end

local function viewMap()
	local x, y, z = corner()
	local half = project.size / 2
	local centre = Vector3.new(x + half, y + 34, z + half) * CELL
	local camera = workspace.CurrentCamera
	camera.CFrame = CFrame.lookAt(centre + Vector3.new(0.62, 0.42, 0.7) * project.size * CELL, centre)
	camera.Focus = CFrame.new(centre)
end

function build()
	local mine = { cancelled = false }
	job = mine
	local plan = conform(project) -- a copy, so later slider changes cannot reach a build in progress
	local x0, y0, z0 = corner()
	local slept = os.clock()
	local function pause(done)
		if os.clock() - slept > 0.04 then
			setStatus(`Building {math.floor(done * 100)}%`)
			task.wait()
			slept = os.clock()
		end
		if mine.cancelled then
			error("cancelled", 0)
		end
	end
	setStatus("Building 0%")
	task.spawn(function()
		local ok, result = pcall(Generator.build, plan, function(done)
			pause(done * 0.7)
		end)
		if ok then
			local map, palette = result, paletteFor(plan.biome)
			ok, result = record("Generate terrain", function()
				local function empty(x, y, z, size)
					for a = 0, size - 1, 64 do
						for b = 0, size - 1, 64 do
							terrain:FillRegion(region(x + a, y, z + b, 64, HEIGHT, 64), CELL, AIR)
						end
					end
				end
				local old = lastMap()
				if old and old.x + old.size / 2 == place.x and old.z + old.size / 2 == place.z then
					empty(old.x, old.y, old.z, old.size) -- a rebuild in the same spot replaces the last one, whatever its size
				end
				empty(x0, y0, z0, plan.size)
				for x = 0, plan.size - 1, BLOCK do
					for z = 0, plan.size - 1, BLOCK do
						pause(0.7 + 0.3 * (x + z / plan.size * BLOCK) / plan.size)
						local channels, high = Generator.voxels(map, plan.global, palette, x, z, BLOCK)
						if channels then
							terrain:WriteVoxelChannels(region(x0 + x, y0, z0 + z, BLOCK, high, BLOCK), CELL, channels)
						end
					end
				end
				terrain:SetAttribute(MAP_ATTRIBUTE, HttpService:JSONEncode({
					x = x0, y = y0, z = z0, size = plan.size, biome = plan.biome, water = plan.global.water, snow = plan.global.snow,
				}))
			end)
		end
		job = nil
		if ok then
			if plugin:GetSetting("colours") ~= false then
				applyColours(plan.biome)
			end
			local eye = workspace.CurrentCamera.CFrame.Position / CELL - Vector3.new(x0, y0, z0)
			if eye.X > 0 and eye.Z > 0 and eye.X < plan.size and eye.Z < plan.size and eye.Y < HEIGHT then
				viewMap() -- the camera would be inside the rock
			end
			setStatus("Done. Undo removes it.")
		elseif result == "cancelled" then
			setStatus("Cancelled. Nothing was changed.")
		else
			setStatus(`Nothing was changed: {result}`)
		end
	end)
end

---------------------------------------------------------------- Guides in the 3D view

local guides = Instance.new("Folder")
guides.Name = "TerrainStudioGuides"
guides.Archivable = false
guides.Parent = CoreGui
local frame = Instance.new("WireframeHandleAdornment")
frame.Adornee = terrain
frame.AlwaysOnTop = true
frame.Thickness = 2
frame.Color3 = Color3.fromRGB(232, 176, 74)
frame.Visible = false
frame.Parent = guides
local ball = Instance.new("SphereHandleAdornment")
ball.Adornee = terrain
ball.Transparency = 0.75
ball.Color3 = Color3.fromRGB(232, 176, 74)
ball.Visible = false
ball.Parent = guides

-- Outlines the map, and marks the selected landform with a circle and a pole.
function showGuides()
	frame:Clear()
	local x, y, z = corner()
	local size, from = project.size * CELL, Vector3.new(x, y, z) * CELL
	local base = from + Vector3.new(0, project.global.ground, 0)
	frame:AddPath({ base, base + Vector3.new(size, 0, 0), base + Vector3.new(size, 0, size), base + Vector3.new(0, 0, size) }, true)
	local form = project.landforms[selected]
	if form then
		local centre, reach, circle = base + Vector3.new(form.x * size, 0, form.z * size), form.size * size / 2, {}
		for i = 0, 47 do
			local a = i / 48 * math.pi * 2
			table.insert(circle, centre + Vector3.new(math.cos(a) * reach, 0, math.sin(a) * reach))
		end
		frame:AddPath(circle, true)
		frame:AddLine(centre, centre + Vector3.new(0, if DOWNWARD[form.type] then -form.height else form.height, 0))
	end
end

---------------------------------------------------------------- Mouse tools

local mouse = plugin:GetMouse()
local stroking = false
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { terrain }
rayParams.IgnoreWater = true

local function aim()
	local ray = mouse.UnitRay
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 10000, rayParams)
	return if hit then hit.Position else nil, ray
end

-- The rule a generated map uses, for ground a brush has just exposed or built. Other terrain keeps its own materials.
local function materialFor(map, palette, old, x, y, z, i, j, k, up)
	local below = nil
	for step = 0, 3 do
		local m = old[i][math.max(1, j - step)][k]
		if m ~= AIR then
			below = m
			break
		end
	end
	if map and x >= map.x and z >= map.z and x < map.x + map.size and z < map.z + map.size and y >= map.y and y < map.y + HEIGHT then
		local hot = if below == M.Basalt or below == M.CrackedLava then 1 else 0
		return palette[Generator.material(map, x - map.x, y - map.y, z - map.z, up, hot)]
	end
	return below or (if up > 0.7 then palette[1] else palette[2])
end

-- One touch of the brush at a world position: reads the voxels around it, changes them and writes them back.
local function touch(stroke, position)
	local map = lastMap()
	local palette = paletteFor(if map and BIOME_MATERIALS[map.biome] then map.biome else project.biome)
	local at = position / CELL - Vector3.one / 2 -- voxel values sit at voxel centres
	local r = math.ceil(stroke.r) + 2
	local x0, z0, w = math.floor(at.X) - r, math.floor(at.Z) - r, 2 * r + 2
	local y0, y1 = math.floor(at.Y) - r, math.floor(at.Y) + r + 1
	if stroke.tool == "cliff" then
		y0, y1 = y0 - r - 8, math.max(y1, math.ceil(stroke.y) + 4) -- deep enough to stand on ground that falls away
	end
	local h = y1 - y0 + 1
	local box = region(x0, y0, z0, w, h, w)
	local voxels = terrain:ReadVoxelChannels(box, CELL, CHANNELS)
	local solid, fill, liquid = voxels.SolidMaterial, voxels.SolidOccupancy, voxels.LiquidOccupancy
	local D, paint = Generator.distances(fill, w, h, w), buffer.create(w * h * w)
	Generator.dab(Generator.volume(D, paint, x0, y0, z0, w, h, w), stroke, at.X, at.Y, at.Z)

	local row, layer = w * 4, w * w * 4
	local touched = false
	for y = h - 1, 2, -1 do -- downwards, so water runs into what is dug
		for x = 2, w - 1 do
			for z = 2, w - 1 do
				local i = (y - 1) * layer + (z - 1) * row + (x - 1) * 4
				local was, now = fill[x][y][z], math.clamp(buffer.readf32(D, i) + 0.5, 0, 1)
				if stroke.tool == "paint" then
					local painted = buffer.readu8(paint, i // 4)
					if painted > 0 and was > 0 then
						solid[x][y][z] = palette[painted]
						touched = true
					end
				elseif math.abs(now - was) > 0.004 then
					touched = true
					if now > 0 then
						local a = buffer.readf32(D, i - 4) - buffer.readf32(D, i + 4)
						local b = buffer.readf32(D, i - layer) - buffer.readf32(D, i + layer)
						local c = buffer.readf32(D, i - row) - buffer.readf32(D, i + row)
						solid[x][y][z] = materialFor(map, palette, solid, x0 + x - 1, y0 + y - 1, z0 + z - 1, x, y, z, b / math.max(1e-6, math.sqrt(a * a + b * b + c * c)))
					else
						solid[x][y][z] = AIR
					end
					fill[x][y][z] = now
					if now < was and liquid[x][y][z] == 0 then
						local wet = math.max(liquid[x - 1][y][z], liquid[x + 1][y][z], liquid[x][y][z - 1], liquid[x][y][z + 1])
						liquid[x][y][z] = if liquid[x][y + 1][z] > 0 then 1 else wet
					elseif now >= 1 then
						liquid[x][y][z] = 0
					end
				end
			end
		end
	end
	if touched then
		terrain:WriteVoxelChannels(box, CELL, { SolidMaterial = solid, SolidOccupancy = fill, LiquidOccupancy = liquid })
	end
end

local function stopTool()
	stroking = false
	tool = nil
	ball.Visible = false
end

local function setTool(name)
	if tool == name or not name then
		stopTool()
		plugin:Deactivate()
	else
		plugin:Activate(true)
		tool = name
	end
	redraw()
end

local function paintStroke()
	local start = aim()
	if not start or job then
		return
	end
	stroking = true
	local stroke = { tool = tool, r = brush.r, k = brush.k, mat = brush.mat - 1, y = start.Y / CELL - 0.5 }
	if tool == "cliff" then
		stroke.y += 4 + brush.k * 34
	end
	local ok, message = record(`{findIn(TOOLS, tool)[2]} terrain`, function()
		local last = nil
		local gap = math.max(1, stroke.r * 0.22) * CELL
		while stroking do
			local position = aim()
			if position then
				ball.CFrame = CFrame.new(position)
				if not last or HELD[stroke.tool] then
					touch(stroke, position)
					last = position
				elseif (position - last).Magnitude >= gap then
					local steps = math.min(12, (position - last).Magnitude // gap)
					for i = 1, steps do
						touch(stroke, last:Lerp(position, i / steps))
					end
					last = position
				end
			end
			task.wait(0.07)
		end
		local map = lastMap()
		if map and not map.sculpted then
			map.sculpted = true
			terrain:SetAttribute(MAP_ATTRIBUTE, HttpService:JSONEncode(map))
		end
	end)
	stroking = false
	if not ok then
		setStatus(`That stroke was not applied: {message}`)
	end
end

mouse.Button1Down:Connect(function()
	if tool == "place" then
		local form = project.landforms[selected]
		local position, ray = aim()
		if not position and ray.Direction.Y < -0.01 then
			position = ray.Origin - ray.Direction * (ray.Origin.Y / ray.Direction.Y) -- no terrain yet: use height 0
		end
		if form and position then
			local x, _, z = corner()
			form.x = math.round(math.clamp((position.X / CELL - x) / project.size, 0, 1) * 1000) / 1000
			form.z = math.round(math.clamp((position.Z / CELL - z) / project.size, 0, 1) * 1000) / 1000
			setTool(nil)
			changed()
			setStatus("Moved. Press Build to see it.")
		end
	elseif tool and not stroking then
		task.spawn(paintStroke)
	end
end)
mouse.Button1Up:Connect(function()
	stroking = false
end)
mouse.Move:Connect(function()
	if tool and tool ~= "place" then
		local position = aim()
		ball.Visible = position ~= nil
		ball.Radius = brush.r * CELL
		if position then
			ball.CFrame = CFrame.new(position)
		end
	end
end)
plugin.Deactivation:Connect(function() -- another tool was picked in Studio
	stopTool()
	redraw()
end)

---------------------------------------------------------------- Window

local toolbar = plugin:CreateToolbar("Terrain Studio")
local button = toolbar:CreateButton("TerrainStudioWindow", "Generate and sculpt terrain", "", "Terrain Studio")
local widget = plugin:CreateDockWidgetPluginGui(
	"TerrainStudio",
	DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Right, false, false, 340, 700, 280, 360)
)
widget.Name, widget.Title = "TerrainStudio", "Terrain Studio"

local head, body, statusLabel
local order = 0

local function color(name)
	return settings().Studio.Theme:GetColor(Enum.StudioStyleGuideColor[name])
end

local function make(class, properties, parent)
	local item = Instance.new(class)
	for key, value in properties do
		item[key] = value
	end
	item.Parent = parent
	return item
end

local function nextOrder()
	order += 1
	return order
end

local function label(text, parent, style)
	return make("TextLabel", {
		Text = text,
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Font = if style == "title" then Enum.Font.SourceSansBold else Enum.Font.SourceSans,
		TextSize = if style == "title" then 18 else 16,
		TextColor3 = color(if style == "dim" then "DimmedText" else "MainText"),
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, parent)
end

local function textButton(text, parent, on, onClick)
	local item = make("TextButton", {
		Text = text,
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundColor3 = color(if on then "DialogMainButton" else "Button"),
		BorderSizePixel = 0,
		Font = Enum.Font.SourceSans,
		TextSize = 16,
		TextColor3 = color(if on then "DialogMainButtonText" else "MainText"),
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, parent)
	item.Activated:Connect(onClick)
	return item
end

-- Buttons side by side, `columns` to a row. items = { { text, isOn, onClick }, ... }
local function buttonGrid(items, columns, parent)
	local grid = make("Frame", {
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, 0, 0, math.ceil(#items / columns) * 32 - 4),
		BackgroundTransparency = 1,
	}, parent)
	make("UIGridLayout", {
		CellSize = UDim2.new(1 / columns, -4, 0, 28),
		CellPadding = UDim2.fromOffset(4, 4),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, grid)
	for _, item in items do
		textButton(item[1], grid, item[2], item[3])
	end
end

-- A button showing the current value; clicking it lists the others underneath.
local function choice(name, value, options, onPick)
	local current = ""
	for _, option in options do
		if option[1] == value then
			current = option[2]
		end
	end
	textButton(`{name}: {current}  {if openChoice == name then "▴" else "▾"}`, body, false, function()
		openChoice = if openChoice == name then nil else name
		redraw()
	end)
	if openChoice == name then
		for _, option in options do
			textButton(option[2], body, option[1] == value, function()
				openChoice = nil
				onPick(option[1])
				changed()
				redraw()
			end)
		end
	end
end

local function slider(holder, key, name, range, show, onChange)
	local low, high, step = range[1], range[2], range[3]
	local row = make("Frame", { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1 }, body)
	make("TextLabel", {
		Text = name,
		Size = UDim2.new(0, 104, 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.SourceSans,
		TextSize = 16,
		TextColor3 = color("MainText"),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, row)
	local track = make("TextButton", {
		Text = "",
		AutoButtonColor = false,
		Position = UDim2.fromOffset(108, 0),
		Size = UDim2.new(1, -172, 1, 0),
		BackgroundTransparency = 1,
	}, row)
	make("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(1, 0, 0, 4),
		BackgroundColor3 = color("DimmedText"),
		BorderSizePixel = 0,
	}, track)
	local knob = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(10, 18),
		BackgroundColor3 = color("DialogMainButton"),
		BorderSizePixel = 0,
	}, track)
	local box = make("TextBox", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 56, 1, 0),
		ClearTextOnFocus = false,
		BackgroundColor3 = color("InputFieldBackground"),
		BorderColor3 = color("InputFieldBorder"),
		TextColor3 = color("MainText"),
		Font = Enum.Font.SourceSans,
		TextSize = 16,
	}, row)
	local percent = show == "%"
	local function update()
		local value = holder[key]
		knob.Position = UDim2.fromScale((value - low) / (high - low), 0.5)
		box.Text = if percent then `{math.round(value * 100)}%` elseif show then show(value) else tostring(value)
	end
	local function set(value)
		value = math.clamp(low + math.round((value - low) / step) * step, low, high)
		holder[key] = math.round(value * 1000) / 1000
		update()
	end
	update()
	track.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		while input.UserInputState ~= Enum.UserInputState.End and track.Parent do
			set(low + (high - low) * math.clamp((widget:GetRelativeMousePosition().X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1))
			task.wait()
		end
		if onChange then
			onChange()
		end
	end)
	box.FocusLost:Connect(function()
		local typed = tonumber((string.gsub(box.Text, "[^%d%.%-]", "")))
		if typed then
			set(if percent then typed / 100 else typed)
			if onChange then
				onChange()
			end
		else
			update()
		end
	end)
end

local function drawBody()
	local g = project.global
	local function global(key, name, show)
		slider(g, key, name, Data.global[key], show, changed)
	end
	label("Landscape", body, "title")
	local presets = {}
	for _, preset in Data.presets do
		table.insert(presets, { preset[1], preset[1] })
	end
	choice("Start from", if project.name ~= "" then project.name else nil, presets, function(name)
		local size, seed = project.size, g.seed
		project = conform(findIn(Data.presets, name)[2])
		project.size, project.global.seed = size, seed
		selected = 1
	end)
	choice("Map size", project.size, { { 128, "512 studs" }, { 192, "768 studs" }, { 256, "1,024 studs" } }, function(size)
		project.size = size
	end)
	buttonGrid({
		{ "New variation", false, function()
			g.seed = math.random(0, 9999)
			changed()
			setStatus(`Variation {g.seed} is ready to build.`)
		end },
		{ "Open project", false, function()
			local file = StudioService:PromptImportFile({ "json" })
			if not file then
				return
			end
			local opened = decode(file:GetBinaryContents())
			if opened then
				project, selected = opened, 1
				changed()
				redraw()
				setStatus("Project opened. Press Build.")
			else
				setStatus("That is not a Terrain Studio project. Use Save in the browser app to make one.")
			end
		end },
		{ "Centre on view", false, function()
			local camera = workspace.CurrentCamera.CFrame
			local reach = if camera.LookVector.Y < -0.05 then math.min(2000, math.max(0, camera.Position.Y) / -camera.LookVector.Y) else 0
			local spot = (camera.Position + camera.LookVector * reach) / CELL
			place = { x = math.round(spot.X), z = math.round(spot.Z) }
			changed()
		end },
		{ "Centre on world", false, function()
			place = { x = 0, z = 0 }
			changed()
		end },
	}, 2, body)
	if #project.strokes > 0 then
		textButton("Clear browser sculpting", body, false, function()
			project.strokes = {}
			changed()
			redraw()
		end)
	end

	label("Landforms", body, "title")
	local forms = {}
	for i, form in project.landforms do
		table.insert(forms, { findIn(Data.forms, form.type)[2], i == selected, function()
			selected = i
			changed()
			redraw()
		end })
	end
	if #forms > 0 then
		buttonGrid(forms, 2, body)
	end
	local kinds = {}
	for _, form in Data.forms do
		table.insert(kinds, { form[1], form[2] })
	end
	if #project.landforms < 24 then
		choice("Add landform", nil, kinds, function(kind)
			local info = findIn(Data.forms, kind)
			table.insert(project.landforms, { type = kind, x = 0.5, z = 0.5, height = info[3], size = info[4], turn = 0, vary = #project.landforms % 21 })
			selected = #project.landforms
		end)
	end
	local form = project.landforms[selected]
	if form then
		slider(form, "height", if DOWNWARD[form.type] then "Depth" else "Height", Data.form.height, nil, changed)
		slider(form, "size", "Size", Data.form.size, "%", changed)
		slider(form, "turn", "Turn", Data.form.turn, nil, changed)
		slider(form, "vary", "Variation", Data.form.vary, nil, changed)
		buttonGrid({
			{ "Move", tool == "place", function()
				setTool("place")
				if tool then
					setStatus("Click in the 3D view where this landform should go.")
				end
			end },
			{ "Duplicate", false, function()
				if #project.landforms < 24 then
					local copy = table.clone(form)
					copy.x, copy.vary = math.min(1, copy.x + 0.12), (copy.vary + 1) % 21
					table.insert(project.landforms, copy)
					selected = #project.landforms
					changed()
					redraw()
				end
			end },
			{ "Remove", false, function()
				table.remove(project.landforms, selected)
				selected = math.max(1, selected - 1)
				changed()
				redraw()
			end },
		}, 3, body)
	end

	label("Rock and weather", body, "title")
	global("cliffs", "Cliffs", "%")
	global("ledge", "Ledge height")
	global("relief", "Rock relief", "%")
	global("erosion", "Rain erosion", "%")
	global("scree", "Fallen rock", "%")
	global("rough", "Bumpiness", "%")
	global("ground", "Ground depth")

	label("Look", body, "title")
	local biomes = {}
	for _, biome in Data.biomes do
		table.insert(biomes, { biome[1], biome[2] })
	end
	choice("Biome", project.biome, biomes, function(biome)
		project.biome = biome
	end)
	global("water", "Water level", function(value)
		return if value < 4 then "Off" else tostring(value)
	end)
	global("snow", "Snow above", function(value)
		return if value >= 500 then "Off" else tostring(value)
	end)
	local colours = plugin:GetSetting("colours") ~= false
	textButton(`Set material colours: {if colours then "On" else "Off"}`, body, false, function()
		plugin:SetSetting("colours", not colours)
		redraw()
	end)
	label("Material colours apply to all terrain in the place, not just this map.", body, "dim")
end

local function drawTools()
	label("Sculpt", body, "title")
	local buttons, note = {}, nil
	for _, entry in TOOLS do
		if entry[1] == tool then
			note = entry[3]
		end
		table.insert(buttons, { entry[2], entry[1] == tool, function()
			setTool(entry[1])
		end })
	end
	buttonGrid(buttons, 4, body)
	if not note then
		label("Pick a brush, then drag in the 3D view. Brushes work on any terrain in the place.", body, "dim")
		return
	end
	label(`{note} Click the brush again to put it away.`, body, "dim")
	slider(brush, "r", "Brush radius", { 2, 20, 1 }, function(value)
		return tostring(value * CELL)
	end)
	if tool == "cliff" then
		slider(brush, "k", "Cliff height", { 0.05, 1, 0.05 }, function(value)
			return tostring(math.round((4 + value * 34) * CELL))
		end)
	elseif tool == "paint" then
		local names = {}
		for i, name in MATERIAL_NAMES do
			table.insert(names, { i, name })
		end
		choice("Material", brush.mat, names, function(material)
			brush.mat = material
		end)
	elseif tool ~= "dig" then
		slider(brush, "k", "Strength", { 0.05, 1, 0.05 }, "%")
	end
end

local function clear(parent)
	for _, child in parent:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local confirming = false
local drawnJob = nil -- the build the Cancel button belongs to
local function drawHead()
	clear(head)
	local map = lastMap()
	if job then
		textButton("Cancel", head, false, function()
			if job then
				job.cancelled = true
			end
		end)
	else
		textButton(if confirming then "Build and lose sculpting" else "Build terrain", head, true, function()
			local x, _, z = corner()
			local overlaps = map and map.sculpted and math.abs(map.x + map.size / 2 - x - project.size / 2) < (map.size + project.size) / 2
				and math.abs(map.z + map.size / 2 - z - project.size / 2) < (map.size + project.size) / 2
			if overlaps and not confirming then
				confirming = true
				setStatus("Building replaces the brush work on this map. Press again to go ahead.")
				return
			end
			confirming = false
			setTool(nil)
			build()
		end)
	end
	drawnJob = job
	statusLabel = label(status, head, "dim")
end

-- Redraws the window. `headOnly` leaves the controls alone, so a build in progress does not disturb them.
function redraw(headOnly)
	if not head then
		return
	end
	if headOnly and job and drawnJob == job then
		statusLabel.Text = status
		return
	end
	if not headOnly then
		confirming = false
	end
	drawHead()
	if headOnly then
		return
	end
	local scroll = body.CanvasPosition
	clear(body)
	order = 0
	drawTools()
	drawBody()
	body.CanvasPosition = scroll
end

local function open()
	widget:ClearAllChildren()
	local root = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color("MainBackground"), BorderSizePixel = 0 }, widget)
	make("UIPadding", {
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 8),
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
	}, root)
	head = make("Frame", { Size = UDim2.new(1, 0, 0, 72), BackgroundTransparency = 1 }, root)
	body = make("ScrollingFrame", {
		Position = UDim2.fromOffset(0, 76),
		Size = UDim2.new(1, 0, 1, -76),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = color("DimmedText"),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, root)
	for _, parent in { head, body } do
		make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, parent)
	end
	make("UIPadding", { PaddingRight = UDim.new(0, 12), PaddingBottom = UDim.new(0, 8) }, body)
	redraw()
end

local function refresh()
	button:SetActive(widget.Enabled)
	frame.Visible = widget.Enabled
	if widget.Enabled then
		showGuides()
		open()
	else
		setTool(nil)
	end
end

project = decode(plugin:GetSetting("project") or "") or conform(Data.presets[1][2])
place = plugin:GetSetting("place") or { x = 0, z = 0 }
status = "Building fills the outlined square and replaces any terrain inside it."
button.Click:Connect(function()
	widget.Enabled = not widget.Enabled
end)
widget:GetPropertyChangedSignal("Enabled"):Connect(refresh)
settings().Studio.ThemeChanged:Connect(function()
	if widget.Enabled then
		open()
	end
end)
plugin.Unloading:Connect(function()
	if job then
		job.cancelled = true
	end
	stroking = false
	guides:Destroy()
end)
refresh()
