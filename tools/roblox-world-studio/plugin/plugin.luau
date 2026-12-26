--[[
	Roblox World Studio plugin: generates landscapes straight into Studio's terrain, sculpts them, and plants them with grass,
	flowers, trees and rocks. Built into WorldStudio.rbxmx by build.mjs; edit this file, not that one.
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
local Planter = require(script:WaitForChild("Planter"))
local Grass = require(script:WaitForChild("Grass"))
local Kit = require(script:WaitForChild("Kit"))
local Core = script:WaitForChild("Core") -- shared with the Wildbound plugins: knows which land that game must keep
local Protect, Slots = require(Core.Protect), require(Core.Slots)
local WILDBOUND = require(Core.Place)()
local Data = HttpService:JSONDecode(require(script:WaitForChild("Data"))) -- presets, landforms, plants, ranges and biomes from the browser app

local CELL = 4 -- studs per voxel
local HEIGHT = Generator.HEIGHT
local BLOCK = 32 -- columns written at a time
local MAP_ATTRIBUTE = "TerrainStudio" -- on Terrain: where the last map is and how its materials were chosen
local CHANNELS = { "SolidMaterialIndex", "SolidOccupancy", "LiquidOccupancy" } -- the ground slot, not the material: a slot has a picture and tint of its own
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
local MATERIAL_NAMES = { "Grass", "Rock", "Ground", "Sand", "Snow", "Basalt", "Lava" }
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
local HEX = "^#%x%x%x%x%x%x$"
local REACH = { 50, 250, 10, 110 } -- how far grass is shown, in studs
local TILE_SIZE = { 4, 96, 1, 24 }
local DOWNWARD = { canyon = true, valley = true, basin = true }

local terrain = workspace.Terrain
local project, place -- place = centre of the map in voxels, nil until somebody chooses one
local selected = 1
local tool = nil -- a brush name, or "place" while choosing where a landform goes
local brush = { r = 9, k = 0.5, mat = 1, slot = 23 }
local confirming = false -- the main button was pressed once and waits for a second press
local protect = nil -- the land Wildbound must keep, read again each time the window opens
local job = nil -- the build in progress
local status = ""
local openChoice = nil
local tab = "land"
local picked = 1 -- the plant shown in the Plants tab
local uploads = {} -- what has been uploaded before, by what it looks like
local redraw, showGuides, build, showGrass, widgetOpen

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
		planting = if findIn(Data.plantings, raw.planting) then raw.planting else "",
		seed = math.floor(number({ 0, 9999, 1, 7 }, raw.seed)),
		wind = number({ 0, 1, 0.05, 0.5 }, raw.wind),
		reach = number(REACH, raw.reach),
		plants = {},
		skins = {},
		lost = 0, -- pictures inside a browser project, which a plugin cannot read
	}
	-- A picture is a Roblox image id here. The browser app keeps the picture itself, under a name that starts with a letter.
	local function image(value)
		if type(value) == "number" and value > 0 and value % 1 == 0 then
			return value
		end
		out.lost += if type(value) == "string" then 1 else 0
		return nil
	end
	local plants = if type(raw.plants) == "table" then raw.plants else findIn(Data.plantings, Data.suits[out.biome])[2]
	for _, plant in plants do
		local t = type(plant) == "table" and type(plant.type) == "string" and Data.types[plant.type]
		if t and plant.type ~= "fringe" and #out.plants < 16 then
			local copy = pick(Data.sliders, plant)
			copy.type, copy.tex = plant.type, {}
			copy.amount = number({ 0, 1, 0.05, 0.5 }, plant.amount)
			copy.vary = math.floor(number({ 0, 99, 1, 1 }, plant.vary))
			for _, colour in { "light", "dark", "accent", "bark" } do
				local hex = plant[colour]
				copy[colour] = if type(hex) == "string" and string.match(hex, HEX) then string.lower(hex) else t.size[colour]
			end
			for _, slot in t.slots do
				copy.tex[slot[1]] = image(type(plant.tex) == "table" and plant.tex[slot[1]] or nil)
			end
			table.insert(out.plants, copy)
		end
	end
	for i = 1, 7 do
		local skin = type(raw.skins) == "table" and (raw.skins[i] or raw.skins[tostring(i)])
		local id = type(skin) == "table" and image(skin.id)
		if id then
			out.skins[tostring(i)] = { id = id, size = number(TILE_SIZE, skin.size) } -- text keys, because saving drops gaps in a list
		end
	end
	for _, form in raw.landforms do
		if type(form) == "table" and type(form.type) == "string" and findIn(Data.forms, form.type) and #out.landforms < 24 then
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

-- Why this land must be left alone, or nil. Only Wildbound has such land.
local function keepOff(x, z, radius)
	if not WILDBOUND then
		return nil
	end
	protect = protect or Protect.new()
	return protect:why(Vector3.new(x, 0, z), radius)
end

local function save()
	pcall(plugin.SetSetting, plugin, "project", HttpService:JSONEncode(project)) -- losing the autosave must not stop the work
end

local function changed()
	save()
	showGuides()
	if confirming then -- what was agreed to is no longer what would happen
		confirming = false
		redraw(true)
	end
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

-- Runs long work in the background with a Cancel button. run(pause, plan) gets a copy of the project, so later slider changes
-- cannot reach it, and returns the message to show at the end.
local function work(label, run)
	local mine = { cancelled = false }
	job = mine
	local plan = conform(project)
	local slept = os.clock()
	local function pause(done, detail)
		if os.clock() - slept > 0.04 then
			setStatus(`{label} {math.floor(done * 100)}%{if detail then `: {detail}` else ""}`)
			task.wait()
			slept = os.clock()
		end
		if mine.cancelled then
			error("cancelled", 0)
		end
	end
	setStatus(`{label} 0%`)
	task.spawn(function()
		local ok, result = pcall(run, pause, plan)
		job = nil
		if ok then
			setStatus(result)
		elseif result == "cancelled" then
			setStatus("Cancelled. Nothing was changed.")
		else
			setStatus(`Nothing was changed: {result}`)
		end
	end)
end

local function mapName()
	return `Map {place.x} {place.z}`
end

function build()
	local x0, y0, z0 = corner()
	local name = mapName()
	work("Building", function(pause, plan)
		do
			local map, palette = Generator.build(plan, function(done)
				pause(done * 0.7)
			end), paletteFor(plan.biome)
			local hadPlants = Kit.has(name)
			local ok, result = record("Generate terrain", function()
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
					x = x0, y = y0, z = z0, size = plan.size, biome = plan.biome, water = plan.global.water, snow = plan.global.snow, turf = plan.global.turf,
				}))
				Kit.clear(name) -- they would be left standing in the air
				if not WILDBOUND and plugin:GetSetting("colours") ~= false then
					applyColours(plan.biome)
				end
			end)
			if not ok then
				error(result, 0)
			end
			showGrass()
			local eye = workspace.CurrentCamera.CFrame.Position / CELL - Vector3.new(x0, y0, z0)
			if eye.X > 0 and eye.Z > 0 and eye.X < plan.size and eye.Z < plan.size and eye.Y < HEIGHT then
				viewMap() -- the camera would be inside the rock
			end
			return if hadPlants then "Done. The old plants were removed with the old ground: plant again in the Plants tab." else "Done. Undo removes it. Add plants in the Plants tab."
		end
	end)
end

---------------------------------------------------------------- Planting

local plantRay = RaycastParams.new()
plantRay.FilterType = Enum.RaycastFilterType.Include
plantRay.FilterDescendantsInstances = { terrain }
plantRay.IgnoreWater = false -- nothing is planted under water

-- What to plant. Wildbound grows its own lawn and has its own trees, so there it's only the flowers, bushes and rocks.
local function kindsOf(plan)
	local list = {}
	for _, kind in Planter.kinds(plan, Data.types) do
		if not WILDBOUND or not (kind.use == "lawn" or kind.use == "tuft" or kind.use == "edge" or Data.types[kind.plant.type].group == "tree") then
			table.insert(list, kind)
		end
	end
	return list
end

local function plant(upload)
	local x, y, z = corner()
	local name, map = mapName(), lastMap()
	work(if upload then "Uploading" else "Planting", function(pause, plan)
		local kinds = kindsOf(plan)
		if #kinds == 0 then
			return if WILDBOUND then "Nothing to plant: Wildbound has its own grass and trees. Add flowers, bushes or rocks." else "There are no plants in the list. Add one first."
		end
		local keep = upload or Kit.missing(kinds, Data.types, uploads) == 0
		local soft = BIOME_MATERIALS[if map and BIOME_MATERIALS[map.biome] then map.biome else plan.biome][1]
		local function look(px, py, pz, depth)
			local hit = workspace:Raycast(Vector3.new(px, py, pz), Vector3.new(0, -depth, 0), plantRay)
			if not hit or hit.Material == M.Water or hit.Material == M.CrackedLava or keepOff(px, pz, 4) then
				return nil
			end
			local ground = Planter.OTHER
			if hit.Material == soft or hit.Material == M.Grass or hit.Material == M.LeafyGrass then
				ground = Planter.SOFT
			elseif hit.Material == M.Sand then
				ground = Planter.SAND
			end
			return hit.Position.Y, hit.Normal, ground
		end
		local made = Kit.make(kinds, Data.types, keep, uploads, function()
			pcall(plugin.SetSetting, plugin, "uploads", uploads)
		end, function(done, detail)
			pause(done * 0.6, detail)
		end)
		local area = { x = x * CELL, z = z * CELL, size = plan.size * CELL, top = (y + HEIGHT) * CELL + 50 }
		local layout = Planter.plan(plan, Data.types, kinds, area, look, function(done)
			pause(0.6 + done * 0.35)
		end)
		if #layout.singles + layout.patches == 0 then
			return "Nothing could grow there. Plants need grass or soft ground above water, inside the outlined square."
		end
		local ok, message = record("Plant the map", function()
			Kit.place(name, plan, Data.types, kinds, made, layout, keep, pause)
			local lawn = kinds[1].use == "lawn" and kinds[1].plant
			if lawn and (soft == M.Grass or soft == M.LeafyGrass) and not WILDBOUND and plugin:GetSetting("colours") ~= false then -- ground the colour of the grass hides the gaps between blades
				terrain:SetMaterialColor(soft, Color3.fromHex(lawn.dark):Lerp(Color3.fromHex(lawn.light), 0.45))
			end
		end)
		for _, items in made do
			for _, item in items do
				item.part:Destroy()
			end
		end
		if not ok then
			error(message, 0)
		end
		showGrass()
		local count = `{#layout.singles} trees, bushes and rocks, and {layout.patches} patches of grass and flowers.`
		return if keep then `{count} They are saved with the place.` else `{count} This is a preview: it is not saved and does not show in a play test until you press Upload and keep.`
	end)
end

---------------------------------------------------------------- Grass in the editor

local grassParts, stopGrass = nil, nil
-- Shows the planted grass around the camera while the window is open, the same way the game will
function showGrass()
	if stopGrass then
		stopGrass()
		grassParts:Destroy()
		stopGrass = nil
	end
	local root = Kit.root()
	if root and widgetOpen() and #root:GetChildren() > 0 then
		grassParts = Instance.new("Folder")
		grassParts.Name = "WorldStudioGrassPreview"
		grassParts.Archivable = false
		grassParts.Parent = workspace
		stopGrass = Grass.run(root, grassParts)
	end
end

for _, event in { ChangeHistoryService.OnUndo, ChangeHistoryService.OnRedo } do
	event:Connect(function()
		showGrass()
	end)
end

---------------------------------------------------------------- Guides in the 3D view

local guides = Instance.new("Folder")
guides.Name = "WorldStudioGuides"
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
	if not place then
		return
	end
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

-- The slot Roblox uses for a material here. It is found by writing one voxel, reading its slot back and restoring it.
local function slotFor(stroke, material, x, y, z)
	if not stroke.slots[material] then
		local spot = region(x, y, z, 1, 1, 1)
		local old = terrain:ReadVoxelChannels(spot, CELL, CHANNELS)
		terrain:WriteVoxelChannels(spot, CELL, { SolidMaterial = { { { material } } }, SolidOccupancy = { { { 1 } } }, LiquidOccupancy = { { { 0 } } } })
		stroke.slots[material] = terrain:ReadVoxelChannels(spot, CELL, CHANNELS).SolidMaterialIndex[1][1][1]
		terrain:WriteVoxelChannels(spot, CELL, { SolidMaterialIndex = old.SolidMaterialIndex, SolidOccupancy = old.SolidOccupancy, LiquidOccupancy = old.LiquidOccupancy })
	end
	return stroke.slots[material]
end

-- The cliff ground of the Wildbound zone at x, z
local function cliffSlot(x, z)
	local zone = protect and protect.map.zoneAt(x, z)
	for slot, ground in Slots do
		if zone and ground.role == "cliff" and table.find(ground.zones or {}, zone) then
			return slot
		end
	end
	return nil
end

-- The slot for ground a brush has just exposed or built: a generated map's own rule, elsewhere whatever ground is there already.
local function groundFor(map, slotOf, old, x, y, z, i, j, k, up)
	local below = nil
	for step = 0, if WILDBOUND then j - 1 else 3 do
		local slot = old[i][j - step] and old[i][j - step][k] or 0
		if slot > 1 then
			below = slot
			if WILDBOUND and step > 3 and up <= 0.7 then
				below = cliffSlot(x * CELL, z * CELL) or slot -- a new cliff face, not grass stretched down it
			end
			break
		end
	end
	if map and x >= map.x and z >= map.z and x < map.x + map.size and z < map.z + map.size and y >= map.y and y < map.y + HEIGHT then
		local hot = if below and (below == slotOf(6) or below == slotOf(7)) then 1 else 0
		return slotOf(Generator.material(map, x - map.x, y - map.y, z - map.z, up, hot))
	end
	return below or slotOf(if up > 0.7 then 1 else 2)
end

-- One touch of the brush at a world position: reads the voxels around it, changes them and writes them back.
local function touch(stroke, position)
	local why = keepOff(position.X, position.Z, (stroke.r + 2) * CELL)
	if why then
		stroke.kept = why
		return
	end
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
	local solid, fill, liquid = voxels.SolidMaterialIndex, voxels.SolidOccupancy, voxels.LiquidOccupancy
	local D, paint = Generator.distances(fill, w, h, w), buffer.create(w * h * w)
	Generator.dab(Generator.volume(D, paint, x0, y0, z0, w, h, w), stroke, at.X, at.Y, at.Z)

	local function slotOf(kind)
		return slotFor(stroke, palette[kind], x0, y0, z0)
	end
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
						solid[x][y][z] = if WILDBOUND then brush.slot else slotOf(painted)
						touched = true
					end
				elseif math.abs(now - was) > 0.004 then
					touched = true
					if now > 0 then
						local a = buffer.readf32(D, i - 4) - buffer.readf32(D, i + 4)
						local b = buffer.readf32(D, i - layer) - buffer.readf32(D, i + layer)
						local c = buffer.readf32(D, i - row) - buffer.readf32(D, i + row)
						solid[x][y][z] = groundFor(map, slotOf, solid, x0 + x - 1, y0 + y - 1, z0 + z - 1, x, y, z, b / math.max(1e-6, math.sqrt(a * a + b * b + c * c)))
					else
						solid[x][y][z] = 0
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
		terrain:WriteVoxelChannels(box, CELL, { SolidMaterialIndex = solid, SolidOccupancy = fill, LiquidOccupancy = liquid })
	end
end

local function stopTool()
	stroking = false
	tool = nil
	ball.Visible = false
end

local function setTool(name)
	if name == "place" and not place then
		setStatus("Choose where the map goes first.")
		return
	end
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
	local stroke = { tool = tool, r = brush.r, k = brush.k, mat = brush.mat - 1, y = start.Y / CELL - 0.5, slots = {} }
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
	elseif stroke.kept then
		setStatus(`Part of that stroke was left out, to keep {stroke.kept} as it is.`)
	elseif place and Kit.has(mapName()) then
		setStatus("When you are done sculpting, plant again to fit the plants to the new ground.")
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

local toolbar = plugin:CreateToolbar("World Studio")
local button = toolbar:CreateButton("WorldStudioWindow", "Generate, sculpt and plant terrain", "", "World Studio")
local widget = plugin:CreateDockWidgetPluginGui(
	"WorldStudio",
	DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Right, false, false, 340, 700, 280, 360)
)
widget.Name, widget.Title = "WorldStudio", "World Studio"
function widgetOpen()
	return widget.Enabled
end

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

local function drawLand()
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
		local size, seed, reach, skins = project.size, g.seed, project.reach, project.skins
		project = conform(findIn(Data.presets, name)[2])
		project.size, project.global.seed, project.reach, project.skins = size, seed, reach, skins
		selected, picked = 1, 1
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
				project, selected, picked = opened, 1, 1
				changed()
				redraw()
				setStatus(if opened.lost > 0 then `Project opened. {opened.lost} of your own pictures could not come along: upload them to Roblox and enter their ids in the Textures and Plants tabs.` else "Project opened. Press Build.")
			else
				setStatus("That is not a World Studio project. Use Save in the browser app to make one.")
			end
		end },
		{ "Centre on view", false, centreOnView },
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
	global("turf", "Grass climbs", "%")
	global("water", "Water level", function(value)
		return if value < 4 then "Off" else tostring(value)
	end)
	global("snow", "Snow above", function(value)
		return if value >= 500 then "Off" else tostring(value)
	end)
	if WILDBOUND then
		label("This is Wildbound, so its ground colours and pictures are never changed.", body, "dim")
		return
	end
	local colours = plugin:GetSetting("colours") ~= false
	textButton(`Set material colours: {if colours then "On" else "Off"}`, body, false, function()
		plugin:SetSetting("colours", not colours)
		redraw()
	end)
	label("Material colours apply to all terrain in the place, not just this map.", body, "dim")
end

-- A row with a name and a text box. check(text) returns what to show, or nil to put the old text back.
local function field(name, value, check, swatch)
	local row = make("Frame", { LayoutOrder = nextOrder(), Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1 }, body)
	make("TextLabel", {
		Text = name,
		Size = UDim2.new(0, 130, 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.SourceSans,
		TextSize = 16,
		TextColor3 = color("MainText"),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, row)
	local chip = swatch and make("Frame", {
		Position = UDim2.fromOffset(134, 4),
		Size = UDim2.fromOffset(20, 20),
		BackgroundColor3 = Color3.fromHex(value),
		BorderColor3 = color("InputFieldBorder"),
	}, row)
	local box = make("TextBox", {
		Text = value,
		PlaceholderText = if swatch then "#rrggbb" else "Image id",
		Position = UDim2.fromOffset(if swatch then 160 else 134, 0),
		Size = UDim2.new(1, if swatch then -160 else -134, 1, 0),
		ClearTextOnFocus = false,
		BackgroundColor3 = color("InputFieldBackground"),
		BorderColor3 = color("InputFieldBorder"),
		TextColor3 = color("MainText"),
		Font = Enum.Font.SourceSans,
		TextSize = 16,
	}, row)
	box.FocusLost:Connect(function()
		local good = check(box.Text)
		if good then
			value = good
			if chip then
				chip.BackgroundColor3 = Color3.fromHex(good)
			end
			changed()
			redraw(true)
		end
		box.Text = value
	end)
end

local function imageField(name, id, set)
	field(name, if id then tostring(id) else "", function(text)
		local digits = string.match(text, "%d+")
		if text ~= "" and not digits then
			return nil
		end
		set(tonumber(digits))
		return digits or ""
	end)
end

local function drawPlants()
	label("Plants", body, "title")
	local plantings = {}
	for _, planting in Data.plantings do
		table.insert(plantings, { planting[1], planting[1] })
	end
	choice("Start from", if project.planting ~= "" then project.planting else nil, plantings, function(name)
		local fresh = conform({ landforms = {}, plants = findIn(Data.plantings, name)[2] })
		project.plants, project.planting, picked = fresh.plants, name, 1
	end)
	local list = {}
	for i, item in project.plants do
		table.insert(list, { Data.types[item.type].label, i == picked, function()
			picked = i
			redraw()
		end })
	end
	if #list > 0 then
		buttonGrid(list, 2, body)
	end
	if #project.plants < 16 then
		local types = {}
		for _, name in Data.typeOrder do
			table.insert(types, { name, Data.types[name].label })
		end
		choice("Add plant", nil, types, function(name)
			table.insert(project.plants, conform({ landforms = {}, plants = { { type = name } } }).plants[1])
			picked = #project.plants
		end)
	end
	local item = project.plants[picked]
	if item then
		local t = Data.types[item.type]
		label(t.label, body, "title")
		slider(item, "amount", "Amount", { 0, 1, 0.05 }, "%", changed)
		for _, entry in t.sliders do
			slider(item, entry[1], entry[2], Data.sliders[entry[1]], "%", changed)
		end
		for _, entry in t.colours do
			field(entry[2], item[entry[1]], function(text)
				local hex = "#" .. string.lower((string.gsub(text, "[#%s]", "")))
				if not string.match(hex, HEX) then
					return nil
				end
				item[entry[1]] = hex
				return hex
			end, true)
		end
		for _, entry in t.slots do
			imageField(entry[2], item.tex[entry[1]], function(id)
				item.tex[entry[1]] = id
			end)
		end
		buttonGrid({
			{ "New shape", false, function()
				item.vary = (item.vary + 1) % 100
				changed()
				redraw(true)
				setStatus("Plant again to see the new shape.")
			end },
			{ "Duplicate", false, function()
				if #project.plants < 16 then
					local copy = table.clone(item)
					copy.tex, copy.vary = table.clone(item.tex), (item.vary + 1) % 100
					table.insert(project.plants, picked + 1, copy)
					picked += 1
					changed()
					redraw()
				end
			end },
			{ "Remove", false, function()
				table.remove(project.plants, picked)
				picked = math.max(1, picked - 1)
				changed()
				redraw()
			end },
		}, 3, body)
	end

	label("Grass and flowers", body, "title")
	local function tuned()
		changed()
		Kit.tune(project)
	end
	slider(project, "reach", "Shown within", REACH, nil, tuned)
	slider(project, "wind", "Wind", { 0, 1, 0.05 }, "%", tuned)
	slider(project.global, "edge", "Cliff edge", Data.global.edge, "%", changed)
	buttonGrid({
		{ "Rearrange", false, function()
			project.seed = math.random(0, 9999)
			changed()
			setStatus("Plant again to see the new arrangement.")
		end },
		{ "Remove from map", false, function()
			if not place then
				setStatus("Choose where the map is first.")
				return
			end
			local ok, message = record("Remove plants", function()
				Kit.clear(mapName())
			end)
			showGrass()
			setStatus(if ok then "The plants of this map were removed." else message)
		end },
	}, 2, body)
	label("Roblox has grass of its own. To see only this grass, select Terrain and turn off Decoration.", body, "dim")
end

local function drawTextures()
	label("Ground pictures", body, "title")
	if WILDBOUND then
		label("This is Wildbound, so its ground colours and pictures are never changed.", body, "dim")
		return
	end
	label("Upload a seamless picture to Roblox, then enter its image id. Leaf, bark, blade and rock pictures are in the Plants tab.", body, "dim")
	for i, name in MATERIAL_NAMES do
		local key = tostring(i)
		imageField(name, project.skins[key] and project.skins[key].id, function(id)
			project.skins[key] = if id then { id = id, size = if project.skins[key] then project.skins[key].size else 24 } else nil
			task.defer(redraw) -- shows or hides its size
		end)
		if project.skins[key] then
			slider(project.skins[key], "size", "Repeats every", TILE_SIZE, nil, changed)
		end
	end
	textButton("Use on the ground", body, true, function()
		local skins = {}
		for key, skin in project.skins do
			skins[tonumber(key)] = skin
		end
		local ok, message = record("Ground pictures", function()
			Kit.ground(skins, BIOME_MATERIALS[project.biome])
		end)
		setStatus(if ok then "Done. Empty boxes went back to Roblox's own pictures." else message)
	end)
	label("This changes these materials everywhere in the place, also on parts.", body, "dim")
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
		if WILDBOUND then
			for slot = 2, 63 do
				local ground = Slots[slot]
				if not ground.unused and not ground.cave then
					table.insert(names, { slot, `{ground.name} ({slot})` })
				end
			end
			choice("Ground", brush.slot, names, function(slot)
				brush.slot = slot
			end)
			return
		end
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

local drawnJob = nil -- the build the Cancel button belongs to

-- The ground under the middle of the view, in voxels
local function centreOnView()
	local camera = workspace.CurrentCamera.CFrame
	local reach = if camera.LookVector.Y < -0.05 then math.min(2000, math.max(0, camera.Position.Y) / -camera.LookVector.Y) else 0
	local spot = (camera.Position + camera.LookVector * reach) / CELL
	place = { x = math.round(spot.X), z = math.round(spot.Z) }
	changed()
end
local function drawHead()
	clear(head)
	local map = lastMap()
	if job then
		textButton("Cancel", head, false, function()
			if job then
				job.cancelled = true
			end
		end)
	elseif not place then
		textButton("Put the map where I'm looking", head, true, function()
			centreOnView()
			redraw()
			setStatus("The outline shows where the map goes. Nothing has changed yet.")
		end)
	elseif tab ~= "land" then
		local missing = Kit.missing(kindsOf(project), Data.types, uploads)
		buttonGrid({
			{ if missing > 0 then "Plant (preview)" else "Plant", true, function()
				confirming = false
				setTool(nil)
				plant(false)
			end },
			{ if confirming then `Upload {missing} files` else "Upload and keep", confirming, function()
				if missing > 0 and not confirming then
					confirming = true
					setStatus(`This uploads {missing} meshes and pictures to your Roblox account{if game.CreatorType == Enum.CreatorType.Group then "'s group" else ""}. Press again to go ahead.`)
					return
				end
				confirming = false
				setTool(nil)
				plant(true)
			end },
		}, 2, head)
	else
		textButton(if confirming then "Clear the square and build" else "Build terrain", head, true, function()
			local reach = project.size * CELL / 2
			local why = keepOff(place.x * CELL, place.z * CELL, reach * math.sqrt(2))
			if why then
				setStatus(`Can't build here: the square is on or too close to {why}. Choose another spot or a smaller map.`)
				return
			end
			local again = map and not map.sculpted and map.size == project.size and map.x == place.x - map.size / 2 and map.z == place.z - map.size / 2
			if not again and not confirming then -- rebuilding an untouched map of its own loses nothing
				confirming = true
				setStatus(`This removes ALL terrain in the outlined square, {reach * 2} studs wide around {place.x * CELL}, {place.z * CELL}{if map and map.sculpted then ", brush work included" else ""}. Look at the outline, then press again to go ahead.`)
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
	local tabs = {}
	for _, entry in { { "land", "Land" }, { "plants", "Plants" }, { "textures", "Textures" } } do
		table.insert(tabs, { entry[2], tab == entry[1], function()
			tab = entry[1]
			openChoice = nil
			if tab ~= "land" then
				setTool(nil)
			end
			redraw()
		end })
	end
	buttonGrid(tabs, 3, body)
	if tab == "land" then
		drawTools()
		drawLand()
	elseif tab == "plants" then
		drawPlants()
	else
		drawTextures()
	end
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
	head = make("Frame", { Size = UDim2.new(1, 0, 0, 104), BackgroundTransparency = 1 }, root)
	body = make("ScrollingFrame", {
		Position = UDim2.fromOffset(0, 108),
		Size = UDim2.new(1, 0, 1, -108),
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
	protect = nil
	if widget.Enabled then
		showGuides()
		open()
	else
		setTool(nil)
	end
	showGrass()
end

project = decode(plugin:GetSetting("project") or "") or conform(Data.presets[1][2])
do -- only a map that is already in this place says where it goes
	local map = lastMap()
	place = if map then { x = map.x + map.size / 2, z = map.z + map.size / 2 } else nil
end
uploads = plugin:GetSetting("uploads") or {}
status = if place then "Building fills the outlined square and replaces any terrain inside it." else "Fly to where the map should go, then press the button. The brushes work without a map."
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
	if stopGrass then
		stopGrass()
		grassParts:Destroy()
	end
	guides:Destroy()
end)
refresh()
