--[[
	Roblox FX Studio plugin: browse the effect library, play effects in your scene, fill in asset IDs
	and add effects to your game. Built into FXStudio.rbxmx by build.mjs; edit this file, not that one.
]]
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Selection = game:GetService("Selection")

if RunService:IsRunning() and not RunService:IsClient() then
	return -- a Play test also loads plugins on its server, which has no camera
end

local PLACEHOLDER = "rbxasset://textures/particles/sparkles_main.dds" -- stands in for particles with no ID yet
local GAME_GROUP = "In your game"
local HIT_DISTANCE = 5.5 -- studs in front where combo hits land

local source = script:WaitForChild("FXPlayer")
local builtin = source:WaitForChild("Effects")
local builtinCombos = source:WaitForChild("Combos")
builtin.Parent, builtinCombos.Parent = nil, nil -- the player module is cloned with only what a preview needs

local ids = plugin:GetSetting("ids") or { tex = {}, snd = {} } -- tex: name -> "123", snd: name -> "123,456"
local selected = nil
local query = ""
local playing = {}
local playToken = nil
local redraw

local function newFolder(name, parent)
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function gamePlayer()
	local module = ReplicatedStorage:FindFirstChild("FXPlayer", true)
	return if module and module:IsA("ModuleScript") and module:FindFirstChild("Effects") then module else nil
end

-- The imported FXMeshes model, wherever the user left it.
local function findMeshes(root)
	local crescent = root and root:FindFirstChild("Crescent", true)
	local parent = crescent and crescent.Parent
	return if parent and parent ~= workspace and parent:FindFirstChild("Funnel") then parent else nil
end

local function comboEffects(combo)
	local names, seen = {}, {}
	for _, step in ipairs(combo:GetChildren()) do
		for _, key in ipairs({ "Swing", "Hit" }) do
			local name = step:GetAttribute(key)
			if name ~= "" and not seen[name] then
				seen[name] = true
				table.insert(names, name)
			end
		end
	end
	return names
end

-- Every effect and combo that can be played. `folders` are the effect folders the entry needs.
local function library()
	local entries = {}
	local function add(effects, combos, group)
		for _, folder in ipairs(effects:GetChildren()) do
			table.insert(entries, {
				name = folder.Name,
				group = group or folder:GetAttribute("Group") or "Effects",
				folders = { folder },
			})
		end
		for _, combo in ipairs(if combos then combos:GetChildren() else {}) do
			local folders, whole = {}, true
			for _, name in ipairs(comboEffects(combo)) do
				local folder = effects:FindFirstChild(name)
				whole = whole and folder ~= nil
				table.insert(folders, folder)
			end
			if whole then
				table.insert(entries, { name = combo.Name, group = group or "Combos", folders = folders, combo = combo })
			end
		end
	end
	local module = gamePlayer()
	if module then
		add(module.Effects, module:FindFirstChild("Combos"), GAME_GROUP)
	end
	add(builtin, builtinCombos)
	return entries
end

local function splitIds(text)
	local list = {}
	for id in string.gmatch(text or "", "%d+") do
		table.insert(list, id)
	end
	return list
end

-- Picks up IDs that were pasted into the browser app and arrived with an exported FXPlayer.
local function learnIds()
	local module = gamePlayer()
	if not module then
		return
	end
	for _, part in ipairs(module.Effects:GetDescendants()) do
		local asset = part:GetAttribute("Asset")
		if asset and part:GetAttribute("Kind") == "sound" then
			local found = {}
			for _, sound in ipairs(part:GetChildren()) do
				table.insert(found, splitIds(sound.SoundId)[1])
			end
			if #found > 0 and not ids.snd[asset] then
				ids.snd[asset] = table.concat(found, ",")
			end
		elseif asset then
			local object = part:FindFirstChild("FX")
			local id = object and splitIds(object.Texture)[1]
			if id and not ids.tex[asset] then
				ids.tex[asset] = id
			end
		end
	end
end

-- Writes the known IDs into a copy of an effect. Previews get a stand-in for missing particle textures.
local function applyIds(folder, preview)
	for _, part in ipairs(folder:GetChildren()) do
		local asset, object = part:GetAttribute("Asset"), part:FindFirstChild("FX")
		if asset and part:GetAttribute("Kind") == "sound" then
			local list = splitIds(ids.snd[asset])
			if #list > 0 then
				for _, sound in ipairs(part:GetChildren()) do
					if sound ~= object then
						sound:Destroy()
					end
				end
				object.SoundId = "rbxassetid://" .. list[1]
				for i = 2, #list do
					local take = object:Clone()
					take.Name = "FX" .. i
					take.SoundId = "rbxassetid://" .. list[i]
					take.Parent = part
				end
			end
		elseif asset and object then
			local id = ids.tex[asset]
			if id then
				object.Texture = "rbxassetid://" .. id
			elseif preview and object.Texture == "" and object:IsA("ParticleEmitter") then
				object.Texture = PLACEHOLDER
				object.FlipbookLayout = Enum.ParticleFlipbookLayout.None
			end
		end
	end
end

-- Textures and sounds an entry uses, in order, plus whether it has 3D meshes.
local function assetsOf(entry)
	local list, seen, usesMesh = {}, {}, false
	for _, folder in ipairs(entry.folders) do
		for _, part in ipairs(folder:GetChildren()) do
			local asset, kind = part:GetAttribute("Asset"), part:GetAttribute("Kind")
			usesMesh = usesMesh or kind == "mesh"
			local store = if kind == "sound" then "snd" else "tex"
			if asset and not seen[store .. asset] then
				seen[store .. asset] = true
				table.insert(list, { name = asset, store = store, takes = part:GetAttribute("Takes") or 1 })
			end
		end
	end
	return list, usesMesh
end

-- Plays on the selected character or part, else on whatever the camera looks at.
local function findTarget()
	local item = Selection:Get()[1]
	if item and item:IsDescendantOf(workspace) then
		if item:IsA("Model") and item:FindFirstChild("HumanoidRootPart") then
			return item.HumanoidRootPart, { item }
		elseif item:IsA("BasePart") or item:IsA("Attachment") then
			return item, {}
		end
	end
	local camera = workspace.CurrentCamera.CFrame
	local hit = workspace:Raycast(camera.Position, camera.LookVector * 200)
	local spot = if hit then hit.Position + Vector3.new(0, 3, 0) else camera.Position + camera.LookVector * 25
	local flat = Vector3.new(camera.LookVector.X, 0, camera.LookVector.Z)
	return if flat.Magnitude > 0.01 then CFrame.lookAt(spot, spot + flat) else CFrame.new(spot), {}
end

local function stopAll()
	playToken = nil
	for _, fx in ipairs(playing) do
		fx:stop()
	end
	table.clear(playing)
end

-- Kept under the camera, so previews are never saved with the place or shared in Team Create.
local function keepPrivate(fx)
	if fx then
		fx.folder.Archivable = false
		fx.folder.Parent = workspace.CurrentCamera
		table.insert(playing, fx)
	end
end

local function play(entry)
	stopAll()
	local token = {}
	playToken = token
	local module = source:Clone()
	local effects = newFolder("Effects", module)
	for _, folder in ipairs(entry.folders) do
		local copy = folder:Clone()
		applyIds(copy, true)
		copy.Parent = effects
	end
	if entry.combo then
		entry.combo:Clone().Parent = newFolder("Combos", module)
	end
	local meshes = findMeshes(gamePlayer()) or findMeshes(ReplicatedStorage) or findMeshes(workspace)
	if meshes then
		meshes:Clone().Parent = module
	end
	local FX = require(module)
	local target, characters = findTarget()

	if not entry.combo then
		local fx = FX.play(entry.name, target, characters)
		keepPrivate(fx)
		task.delay(1, function()
			if playToken == token and fx.t == 0 and not fx.done then
				redraw("Studio is not running animation in Edit mode. Press Play, then use this window again.")
			end
		end)
		return
	end
	task.spawn(function()
		local combo = FX.combo(entry.name)
		local root = if typeof(target) == "CFrame" then target else (if target:IsA("Attachment") then target.WorldCFrame else target.CFrame)
		for _ = 1, #entry.combo:GetChildren() do
			combo:attack(target)
			keepPrivate(combo.swing)
			task.wait(combo.steps[combo.step].at)
			if playToken ~= token then
				return
			end
			keepPrivate(combo:hit(root * CFrame.new(0, 0, -HIT_DISTANCE), characters))
			while os.clock() < combo.ready do
				task.wait()
			end
			if playToken ~= token then
				return
			end
		end
	end)
end

-- Runs a change as one undo step.
local function record(label, change)
	local id = ChangeHistoryService:TryBeginRecording(label)
	if not id then
		return "Studio is busy with another change. Try again."
	end
	local ok, message = pcall(change)
	ChangeHistoryService:FinishRecording(
		id,
		if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel
	)
	return if ok then message else `Nothing was changed: {message}`
end

local function addToGame(entry)
	return record(`Add {entry.name}`, function()
		local module = gamePlayer()
		if not module then
			module = source:Clone()
			newFolder("Effects", module)
			module.Parent = ReplicatedStorage
		end
		local combos = module:FindFirstChild("Combos") or newFolder("Combos", module)
		local function put(item, parent)
			local old = parent:FindFirstChild(item.Name)
			if old then
				old.Parent = nil -- not destroyed, so undo can bring it back
			end
			local copy = item:Clone()
			copy.Parent = parent
			return copy
		end
		for _, folder in ipairs(entry.folders) do
			applyIds(put(folder, module.Effects), false)
		end
		if entry.combo then
			put(entry.combo, combos)
		end
		local _, usesMesh = assetsOf(entry)
		if usesMesh and not findMeshes(module) then
			local meshes = findMeshes(ReplicatedStorage) or findMeshes(workspace)
			if meshes then
				meshes.Parent = module
			else
				return `Added {entry.name}. Its 3D shapes are missing: import FXMeshes.glb, then add it again.`
			end
		end
		return `Added {entry.name} to ReplicatedStorage.FXPlayer.`
	end)
end

local function updateCode()
	return record("Update FXPlayer", function()
		gamePlayer().Source = source.Source
		return "Updated the FXPlayer code. Your effects were kept."
	end)
end

---------------------------------------------------------------- Window

local toolbar = plugin:CreateToolbar("FX Studio")
local button = toolbar:CreateButton("FXStudioWindow", "Browse and play effects", "", "FX Studio")
local widget = plugin:CreateDockWidgetPluginGui(
	"FXStudio",
	DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Right, false, false, 320, 620, 260, 360)
)
widget.Name, widget.Title = "FXStudio", "FX Studio"

local list, detail

local function color(name)
	return settings().Studio.Theme:GetColor(Enum.StudioStyleGuideColor[name])
end

local function make(class, properties, parent)
	local item = Instance.new(class)
	for key, value in pairs(properties) do
		item[key] = value
	end
	item.Parent = parent
	return item
end

local function label(text, order, parent, dim)
	return make("TextLabel", {
		Text = text,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Font = Enum.Font.SourceSans,
		TextSize = 16,
		TextColor3 = color(if dim then "DimmedText" else "MainText"),
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, parent)
end

local function textButton(text, order, parent, style, onClick)
	local item = make("TextButton", {
		Text = text,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundColor3 = color(style),
		BorderSizePixel = 0,
		Font = Enum.Font.SourceSans,
		TextSize = 16,
		TextColor3 = color(if style == "DialogMainButton" then "DialogMainButtonText" else "MainText"),
	}, parent)
	item.Activated:Connect(onClick)
	return item
end

local function input(text, placeholder, properties, parent)
	local item = make("TextBox", {
		Text = text,
		PlaceholderText = placeholder,
		ClearTextOnFocus = false,
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundColor3 = color("InputFieldBackground"),
		BorderColor3 = color("InputFieldBorder"),
		TextColor3 = color("MainText"),
		PlaceholderColor3 = color("DimmedText"),
		Font = Enum.Font.SourceSans,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClipsDescendants = true,
	}, parent)
	for key, value in pairs(properties) do
		item[key] = value
	end
	make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, item)
	return item
end

local function scroller(properties, parent)
	local item = make("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = color("DimmedText"),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, parent)
	for key, value in pairs(properties) do
		item[key] = value
	end
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, item)
	make("UIPadding", { PaddingRight = UDim.new(0, 12), PaddingBottom = UDim.new(0, 8) }, item)
	return item
end

local function clear(frame)
	for _, child in ipairs(frame:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function drawList()
	clear(list)
	local order, group = 0, nil
	for _, entry in ipairs(library()) do
		if query == "" or string.find(string.lower(entry.name), string.lower(query), 1, true) then
			if entry.group ~= group then
				group = entry.group
				order += 1
				label(group, order, list, true)
			end
			order += 1
			local current = selected and selected.name == entry.name and selected.group == entry.group
			local item = textButton("  " .. entry.name, order, list, if current then "DialogMainButton" else "MainBackground", function()
				selected = entry
				drawList()
				redraw()
				play(entry)
			end)
			item.TextXAlignment = Enum.TextXAlignment.Left
		end
	end
	if order == 0 then
		label("No effect has that name.", 1, list, true)
	end
end

-- Fills the lower half for the selected effect. `status` is the result of the last action.
function redraw(status)
	clear(detail)
	if not selected then
		label("Click an effect to play it where the camera is looking, or select a character or part first.", 1, detail, true)
		return
	end
	label(selected.name, 1, detail)
	if status then
		label(status, 2, detail)
	end
	textButton("Play again", 3, detail, "DialogMainButton", function()
		play(selected)
	end)
	textButton("Stop", 4, detail, "Button", stopAll)
	local module = gamePlayer()
	if RunService:IsRunning() then
		label("Stop the Play test to add effects to your game.", 5, detail, true)
	else
		if selected.group ~= GAME_GROUP then
			local there = module
				and (module.Effects:FindFirstChild(selected.name) or (selected.combo and module:FindFirstChild("Combos") and module.Combos:FindFirstChild(selected.name)))
			textButton(if there then "Replace in game" else "Add to game", 5, detail, "Button", function()
				local message = addToGame(selected)
				drawList()
				redraw(message)
			end)
		end
		if module and module.Source ~= source.Source then
			textButton("Update FXPlayer code", 6, detail, "Button", function()
				redraw(updateCode())
			end)
			label("Your game has a different FXPlayer version. Updating replaces any edits you made to its code.", 7, detail, true)
		end
		label("Sounds are silent in Edit mode. Press Play to hear them.", 8, detail, true)
	end

	local assets, usesMesh = assetsOf(selected)
	if usesMesh and not (findMeshes(module) or findMeshes(ReplicatedStorage) or findMeshes(workspace)) then
		label("This effect uses 3D shapes. Import FXMeshes.glb with File > Import 3D to see them.", 9, detail)
	end
	label("Asset IDs", 10, detail)
	label("Upload the PNG and WAV files from the browser app, then paste each ID here. Until then, particles use a stand-in.", 11, detail, true)
	for i, asset in ipairs(assets) do
		local kind = if asset.store == "tex" then "image" elseif asset.takes > 1 then `sound, up to {asset.takes} IDs` else "sound"
		label(`{asset.name} ({kind})`, 10 + i * 2, detail, true)
		local box = input(ids[asset.store][asset.name] or "", "ID", { LayoutOrder = 11 + i * 2 }, detail)
		box.FocusLost:Connect(function()
			local found = splitIds(box.Text)
			if asset.store == "tex" then
				found = { found[1] }
			end
			local text = table.concat(found, ",")
			ids[asset.store][asset.name] = if text ~= "" then text else nil
			box.Text = text
			plugin:SetSetting("ids", ids)
		end)
	end
end

local function build()
	widget:ClearAllChildren()
	local root = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color("MainBackground"), BorderSizePixel = 0 }, widget)
	make("UIPadding", {
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 8),
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
	}, root)
	local search = input(query, "Search effects", {}, root)
	search:GetPropertyChangedSignal("Text"):Connect(function()
		query = search.Text
		drawList()
	end)
	list = scroller({ Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0.5, -40) }, root)
	detail = scroller({ Position = UDim2.new(0, 0, 0.5, 8), Size = UDim2.new(1, 0, 0.5, -8) }, root)
	drawList()
	redraw()
end

local function refresh()
	button:SetActive(widget.Enabled)
	if widget.Enabled then
		learnIds()
		build()
	else
		stopAll()
	end
end

button.Click:Connect(function()
	widget.Enabled = not widget.Enabled
end)
widget:GetPropertyChangedSignal("Enabled"):Connect(refresh)
settings().Studio.ThemeChanged:Connect(function()
	if widget.Enabled then
		build()
	end
end)
plugin.Unloading:Connect(stopAll)
refresh()
