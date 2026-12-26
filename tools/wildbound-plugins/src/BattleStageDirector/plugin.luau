--[[
	Battle Stage Director: shows a battle spot as a battle there looks, checks it, and moves and turns it.
	Built into BattleStageDirector.rbxmx by build.mjs; edit the files in src, not that one.
]]
local RunService = game:GetService("RunService")
if RunService:IsRunning() then
	return
end
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local CoreGui = game:GetService("CoreGui")
local Editor = game:GetService("ScriptEditorService")
local Core = script:WaitForChild("Core")
local ChangeLog, Data, Ground, Literal, Place, Protect, Record, Source, Ui = require(Core.ChangeLog), require(Core.Data), require(Core.Ground), require(Core.Literal), require(Core.Place), require(Core.Protect), require(Core.Record), require(Core.Source), require(Core.Ui)
local Creatures, Stage = require(script.Creatures), require(script.Stage)

local NAME = "Battle Stage Director"
local CAMERA = "GameCore.Data.BattleScene"
local SIZES = { { "small", "Small" }, { "middle", "Wolf-sized" }, { "huge", "Huge" }, { "mixed", "Mixed" } }
-- The camera every spot shares: list, place in it, words, least, most
local DIALS = { { "from", 3, "Camera: how far back", 15, 60 }, { "from", 2, "Camera: how high", 3, 35 }, { "from", 1, "Camera: how far to the right", -25, 25 },
	{ "to", 3, "Looks at: how far back (under 0: ahead)", -25, 15 }, { "to", 2, "Looks at: how high", -5, 12 }, { "to", 1, "Looks at: how far to the right", -15, 15 } }

local ui = Ui.new(plugin, "BattleStageDirector", NAME, "It shows a battle spot the way a battle there looks, and checks it. You can move and turn the spot.")
local ok, why = Place()
local arenas = workspace:FindFirstChild("BattleArenas") :: any
if ok and not arenas then
	ok, why = false, "Workspace.BattleArenas is missing."
end
if not ok then
	ui:text(`{why} {NAME} only works in your game's place.`)
	plugin.Unloading:Connect(function()
		ui.changed:Disconnect()
	end)
	return
end

local kit, map, protect, names = nil :: any, nil :: any, nil :: any, {} :: { [string]: string }
local saved, data = nil :: any, nil :: any -- Data/BattleScene as the file has it, and with the camera as it is tried here
local spot = nil :: any -- the marker part chosen
local view, screen = "off", "computer"
local line = { hero = 3, enemy = 3, heroSize = "middle", enemySize = "middle", alpha = false, players = 1 }
local cast, people = {} :: { any }, {} :: { any }
local folder = nil :: Folder?
local before = nil :: any -- { cframe, fov }: the view to give back
local fixed = nil :: CFrame? -- where the battle camera is now
local dragging, held = false, nil :: any -- is the drag tool on; what is being dragged: { from, cframe, now }
local asking, last = false, nil :: any -- last: the camera's save, to take back: { target, old, new }
local watching = nil :: RBXScriptConnection?
local result, showSpot, showView, list, all, moving, lens, spotHolder
local stage, look, check, drawLens, drawMoving

local function tell(words: string)
	result.Text = words
end

local function title(part: any): string
	return names[part.Name] or if part.Name == "arena" then "The town's arena" else part.Name
end

local function spots(): { any }
	local out = {}
	for _, part in arenas:GetChildren() do
		if part:IsA("BasePart") then
			table.insert(out, part)
		end
	end
	table.sort(out, function(a, b)
		return title(a) < title(b)
	end)
	return out
end

local function read()
	saved, map = Data(CAMERA, "GameCore.Data.Mainland")
	data = table.clone(saved)
	data.CAMERA = { from = table.clone(saved.CAMERA.from), to = table.clone(saved.CAMERA.to) }
	for _, zone in Data("GameCore.Data.WildZones") do
		names[zone.id] = zone.name
	end
	protect = Protect.new()
	kit = Creatures.new()
end

local function changed(): boolean
	local same = data.FOV == saved.FOV
	for _, dial in DIALS do
		same = same and data.CAMERA[dial[1]][dial[2]] == saved.CAMERA[dial[1]][dial[2]]
	end
	return not same
end

---------------------------------------------------------------- Over the view (never saved with the place)

local marks = Instance.new("Folder")
marks.Name, marks.Archivable, marks.Parent = "WildboundBattleMarks", false, CoreGui
local wire = Instance.new("WireframeHandleAdornment")
wire.Adornee, wire.AlwaysOnTop, wire.Thickness, wire.Color3, wire.Parent = workspace.Terrain, true, 3, Color3.fromRGB(90, 230, 255), marks
local hud = Instance.new("ScreenGui")
hud.Name, hud.IgnoreGuiInset, hud.Archivable, hud.Enabled, hud.Parent = "WildboundBattleScreen", true, false, false, CoreGui

local function outline(x: number, y: number, w: number, h: number, words: string?)
	local box = Instance.new("Frame")
	box.Position, box.Size = UDim2.fromScale(x, y), UDim2.fromScale(w, h)
	box.BackgroundColor3, box.BackgroundTransparency, box.BorderSizePixel = Color3.fromRGB(20, 20, 35), if words then 0.55 else 0.3, 0
	if words then
		local edge = Instance.new("UIStroke")
		edge.Color, edge.Thickness, edge.Parent = Color3.fromRGB(255, 205, 90), 2, box
		local label = Instance.new("TextLabel")
		label.Text, label.TextSize, label.Font, label.TextColor3 = words, 16, Enum.Font.GothamBold, Color3.fromRGB(255, 225, 165)
		label.Size, label.BackgroundTransparency, label.Parent = UDim2.fromScale(1, 1), 1, box
	end
	box.Parent = hud
end

-- The game's panels on the chosen screen, as large as fits in Studio's view. Returns how much higher the view is than that screen.
local function panels(): number
	hud:ClearAllChildren()
	local size = workspace.CurrentCamera.ViewportSize
	local shape = Stage.SCREENS[screen]
	local aspect, own = shape[2] / shape[3], size.X / math.max(size.Y, 1)
	local w, h = math.min(1, aspect / own), math.min(1, own / aspect)
	local x, y = (1 - w) / 2, (1 - h) / 2
	if x > 0.001 then
		outline(0, 0, x, 1)
		outline(1 - x, 0, x, 1)
	end
	if y > 0.001 then
		outline(0, 0, 1, y)
		outline(0, 1 - y, 1, y)
	end
	for _, p in Stage.panels(shape[2], shape[3], line.hero) do
		outline(x + p.x * w, y + p.y * h, p.w * w, p.h * h, p.name)
	end
	return 1 / h
end

local function near(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < 0.05 and a.LookVector:Dot(b.LookVector) > 0.99999
end

-- The spot now: where it is dragged to, or where the marker is
local function frame(): CFrame
	return if held and held.now then held.now else spot.CFrame
end

local function battleView()
	local camera = workspace.CurrentCamera
	local shape = Stage.SCREENS[screen]
	fixed = Stage.camera(data, Stage.scene(frame()))
	local more = panels()
	camera.FieldOfView = math.deg(2 * math.atan(math.tan(math.rad(Stage.fov(data, shape[2], shape[3]) / 2)) * more))
	camera.CFrame = fixed :: CFrame
	camera.Focus = Stage.scene(frame())
	hud.Enabled = true
end

function look()
	if not spot or view == "off" then
		return
	end
	local camera = workspace.CurrentCamera
	before = before or { cframe = camera.CFrame, fov = camera.FieldOfView }
	if view == "battle" then
		battleView()
	else
		hud.Enabled, fixed = false, nil
		camera.FieldOfView = before.fov
		local scene = Stage.scene(frame())
		camera.CFrame = CFrame.lookAt((scene * CFrame.new(0, 75, 45)).Position, scene.Position)
		camera.Focus = scene
	end
end

---------------------------------------------------------------- The line-up

local function clear()
	for _, one in cast do
		one.model:Destroy()
	end
	for _, one in people do
		one:Destroy()
	end
	cast, people = {}, {}
	if folder then
		folder:Destroy()
		folder = nil
	end
	wire:Clear()
end

-- Stands everyone where the spot is now, as the battle does
local function put()
	if not spot or view == "off" then
		return
	end
	local scene = Stage.scene(frame())
	for _, one in cast do
		one.home = Stage.home(data, scene, one.side, one.i, line[one.side])
		one.model:PivotTo(one.home * CFrame.new(0, one.lift, 0))
	end
	for i, one in people do
		one:PivotTo(Stage.trainer(data, scene, i))
	end
	wire:Clear()
	if view ~= "battle" then -- the room it takes, and which way your side looks
		local function at(x, z)
			local p = (scene * CFrame.new(x, 0, z)).Position
			return Vector3.new(p.X, (Ground(p.X, p.Z) or p.Y) + 0.5, p.Z)
		end
		wire:AddPath({ at(-17, -16), at(17, -16), at(17, 10), at(-17, 10) }, true)
		wire:AddPath({ at(0, 10), at(0, -14), at(-2, -11), at(0, -14), at(2, -11) }, false)
		wire:AddText(at(0, -18), "Enemies", 18)
		wire:AddText(at(0, 13), "Your side", 18)
	end
end

-- Species of a size, the best examples first; those with real models if there are any
local function kinds(size: string): { string }
	local out = {}
	for _, real in { true, false } do
		for _, id in kit.order do
			if (not real or kit:real(id)) and not table.find(out, id) then
				table.insert(out, id)
			end
		end
		if #out >= 3 then
			break
		end
	end
	local function off(id)
		local s = kit.Species[id].size or 1
		return if size == "small" then s elseif size == "huge" then -s else math.abs(s - 1)
	end
	table.sort(out, function(a, b)
		return off(a) < off(b) or off(a) == off(b) and a < b
	end)
	return out
end

function stage()
	clear()
	if not spot or view == "off" then
		return
	end
	local made = Instance.new("Folder")
	made.Name, made.Archivable, made.Parent = "Battle Stage Director", false, workspace
	folder = made
	for _, side in { "hero", "enemy" } do
		local size = line[side .. "Size"]
		for i = 1, line[side] do
			local from = if size == "mixed" then kinds(({ "huge", "small", "middle" })[(i - 1) % 3 + 1]) else kinds(size)
			local id = from[if size == "mixed" then (i - 1) // 3 + 1 else (i - 1) % math.min(3, #from) + 1]
			local genome = kit.Genome.fromSpecies(id)
			local alpha = side == "enemy" and i == 1 and line.alpha
			local one = kit:build(genome, kit.Assembly.snug(genome) * if alpha then Stage.ALPHA else 1)
			local box, whole = one.model:GetBoundingBox()
			one.side, one.i, one.size, one.high = side, i, whole, whole.Y
			one.lift = one.model:GetPivot().Position.Y - (box.Position.Y - whole.Y / 2)
			one.words = `{if side == "hero" then "your" else "enemy"} {kit.Species[id].name}{if line[side] > 1 then ` {i}` else ""}`
			kit:show(one, i * 0.7, 0, 0, nil) -- standing, as they wait for their turn
			one.model.Parent = made
			table.insert(cast, one)
		end
	end
	for i = 1, line.players do
		local person = Creatures.person()
		person.Parent = made
		people[i] = person
	end
	put()
end

---------------------------------------------------------------- What is wrong with it

local function ignored(): { Instance }
	local out = { arenas }
	if folder then
		table.insert(out, folder)
	end
	return out
end

local function problems(part: any): { string }
	local at = if part == spot then frame() else part.CFrame
	local here, scene = {}, Stage.scene(at)
	for _, one in cast do
		local other = table.clone(one)
		other.home = Stage.home(data, scene, one.side, one.i, line[one.side])
		table.insert(here, other)
	end
	local out = Stage.check(data, at, here, Stage.SCREENS[screen], ignored())
	local own = names[part.Name] ~= nil
	local zone = map.zoneAt(at.Position.X, at.Position.Z)
	if own and zone ~= part.Name then
		table.insert(out, `It is {if zone then `in {names[zone]}` else "not in any zone"}, and it belongs to {title(part)}.`)
	end
	local close = protect:why(at.Position, 25, function(q)
		return q.kind == "area" or q.kind == "tree" or q.kind == "bush" or q.kind == "battle" and (Vector3.new(q.x, 0, q.z) - Vector3.new(part.Position.X, 0, part.Position.Z)).Magnitude < 60 or q.kind == "town" and not own
	end)
	if close then
		table.insert(out, `It is close to {close}.`)
	end
	return out
end

function check()
	if list then
		ui:remove(list)
		list = nil
	end
	if not spot or view == "off" then
		return
	end
	local found = problems(spot)
	list = ui:group(ui.checkHolder)
	ui:text(if #found == 0 then "This spot is good" else `Look at this ({#found})`, "section", list)
	if #found == 0 then
		ui:text("The ground is level, dry and clear, and everyone can be seen beside the panels.", "dim", list)
	end
	for _, words in found do
		ui:text(string.upper(string.sub(words, 1, 1)) .. string.sub(words, 2), nil, list)
	end
end

local function again() -- the same spot, after a change to it or the line-up; the view only follows if you haven't flown off
	put()
	if fixed and near(workspace.CurrentCamera.CFrame, fixed) then
		battleView()
	end
	check()
end

local function choose(part: any)
	if watching then
		watching:Disconnect()
	end
	spot, held = part, nil
	showSpot(part)
	if view == "off" then
		view = "battle"
		showView(view)
	end
	watching = part:GetPropertyChangedSignal("CFrame"):Connect(function() -- Studio's own tools and Undo
		if not held then
			again()
		end
	end)
	stage()
	look()
	check()
	drawMoving()
	tell(`{title(part)}, as a battle there begins.`)
end

local function checkAll()
	if all then
		ui:remove(all)
	end
	all = ui:group(ui.allHolder)
	if #cast == 0 then
		tell("Choose a spot first, so there is a line-up to check with.")
		return
	end
	for _, part in spots() do
		local found = problems(part)
		ui:button(`{title(part)}: {if #found == 0 then "good" else `{#found} to look at`}`, false, function()
			choose(part)
		end, all)
	end
	tell("Checked every spot with this line-up and screen. Click one to go there.")
end

---------------------------------------------------------------- Moving and turning it

local function set(at: CFrame, label: string, said: string)
	local done, problem = Record(label, function()
		spot.CFrame = at
	end)
	held = nil
	again()
	tell(if done then `{said} Undo puts it back.` else `Nothing was changed. {problem}`)
end

-- The spot somewhere else, as high over the land as it was
local function moved(at: CFrame, x: number, z: number): CFrame
	x, z = math.round(x * 10) / 10, math.round(z * 10) / 10
	local over = at.Position.Y - (Ground(at.Position.X, at.Position.Z) or at.Position.Y)
	return at.Rotation + Vector3.new(x, (Ground(x, z) or at.Position.Y - over) + over, z)
end

local params = RaycastParams.new()
params.FilterType, params.IgnoreWater = Enum.RaycastFilterType.Include, true
params.FilterDescendantsInstances = { workspace.Terrain }
local mouse = plugin:GetMouse()
local function pointed(): Vector3?
	local hit = workspace:Raycast(mouse.UnitRay.Origin, mouse.UnitRay.Direction * 2000, params)
	return if hit then hit.Position else nil
end

local function setDragging(on: boolean)
	if on == dragging then
		return
	end
	dragging, held = on, nil
	if on then
		plugin:Activate(true)
		tell("Hold the mouse button on the ground and drag. The whole battle moves with it.")
	else
		plugin:Deactivate()
		if spot then
			put()
		end
	end
	drawMoving()
end

mouse.Button1Down:Connect(function()
	local from = dragging and spot and pointed()
	if from then
		held = { from = from, cframe = spot.CFrame }
	end
end)
mouse.Move:Connect(function()
	local to = held and pointed()
	if to then
		local p = held.cframe.Position + to - held.from
		held.now = moved(held.cframe, p.X, p.Z)
		put()
	end
end)
mouse.Button1Up:Connect(function()
	if held and held.now then
		set(held.now, `Move the battle spot {title(spot)}`, "Moved.")
	else
		held = nil
	end
end)
plugin.Deactivation:Connect(function() -- another tool was picked in Studio
	setDragging(false)
end)

function drawMoving()
	if moving then
		ui:remove(moving)
		moving = nil
	end
	if not spot or view == "off" then
		return
	end
	moving = ui:group(spotHolder)
	ui:text("Move and turn it", "section", moving)
	ui:button(if dragging then "Stop dragging" else "Drag it over the land", dragging, function()
		setDragging(not dragging)
	end, moving)
	local row = ui:add("Frame", moving, { Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1 })
	ui:add("UIGridLayout", row, { CellSize = UDim2.new(0.25, -6, 0, 32), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	for _, turn in { { 15, "Left 15°" }, { 5, "Left 5°" }, { -5, "Right 5°" }, { -15, "Right 15°" } } do
		ui:button(turn[2], false, function()
			set(Stage.scene(spot.CFrame) * CFrame.Angles(0, math.rad(turn[1]), 0), `Turn the battle spot {title(spot)}`, "Turned.")
		end, row)
	end
	ui:button("Put it on the ground", false, function()
		local p = spot.Position
		local land = Ground(p.X, p.Z)
		if land then
			set(spot.CFrame + Vector3.new(0, land + 1 - p.Y, 0), `Put the battle spot {title(spot)} on the ground`, "It is on the ground.")
		else
			tell("There is no land under it.")
		end
	end, moving)
	ui:text("The camera goes by the height of the marker. Studio's own Move and Rotate work on it too.", "dim", moving)
end

---------------------------------------------------------------- The camera that every spot shares

local function save()
	local target = (game:GetService("ReplicatedStorage") :: any).GameCore.Data.BattleScene
	local text = Editor:GetEditorSource(target)
	local fine, new = pcall(function()
		local out, count = string.gsub(text, "(\nBattleScene%.FOV = )[%d%.]+", `%1{data.FOV}`)
		assert(count == 1, "BattleScene.FOV isn't in the file as it was")
		for _, dial in DIALS do
			out = Literal.put(out, "BattleScene.CAMERA = {", { dial[1], dial[2] }, tostring(data.CAMERA[dial[1]][dial[2]]))
		end
		return out
	end)
	if not fine then
		tell(`Nothing was changed. {new}`)
		return
	end
	local old, put_ = Source.lines(text, new)
	local done, problem = Source.replace(target, old, put_, { plugin = NAME, what = "The battle camera, for every battle spot" }, function()
		local now = Data(CAMERA)
		for _, dial in DIALS do
			if now.CAMERA[dial[1]][dial[2]] ~= data.CAMERA[dial[1]][dial[2]] or now.FOV ~= data.FOV then
				return "The file didn't read back right"
			end
		end
		return nil
	end)
	if done then
		last = { target = target, old = old, new = put_ }
		read()
	end
	tell(if done then "Saved for every battle spot. Press Copy summary for Claude at the bottom." else `Nothing was changed. {problem}`)
end

local open = false
function drawLens()
	if lens then
		ui:remove(lens)
	end
	lens = ui:group(ui.lensHolder)
	ui:button(if open then "Close the shared camera" else "The camera (shared by every spot)", false, function()
		open, asking = not open, false
		drawLens()
	end, lens)
	if not open then
		return
	end
	ui:text("Moving these shows the change here only. Saving it changes the view of every battle in the game.", "dim", lens)
	local row
	local function buttons()
		if row then
			ui:remove(row)
		end
		row = ui:group(lens)
		if asking then
			ui:text(`This changes the camera of all {#spots()} battle spots, not only this one. Use Check every spot first. Save it?`, nil, row)
			ui:button("Yes, change all of them", true, function()
				asking = false
				save()
				again()
				drawLens()
			end, row)
			ui:button("No", false, function()
				asking = false
				buttons()
			end, row)
		elseif changed() then
			ui:button("Save this camera", true, function()
				asking = true
				buttons()
			end, row)
			ui:button("Put it back as it was", false, function()
				data.FOV = saved.FOV
				data.CAMERA = { from = table.clone(saved.CAMERA.from), to = table.clone(saved.CAMERA.to) }
				put()
				look()
				check()
				drawLens()
			end, row)
		elseif last then
			ui:button("Take the saved camera back", false, function()
				local done, problem = Source.replace(last.target, last.new, last.old, { plugin = NAME, what = "Put the battle camera back" })
				if done then
					last = nil
					read()
				end
				put()
				look()
				check()
				drawLens()
				tell(if done then "The camera is as it was before." else problem :: string)
			end, row)
		end
	end
	local shown = nil :: boolean?
	local function tried()
		asking = false
		put()
		look()
		check()
		if shown ~= changed() then
			shown = changed()
			buttons()
		end
	end
	for _, dial in DIALS do
		local part, n = data.CAMERA[dial[1]], dial[2]
		ui:slider(dial[3], math.min(dial[4], part[n]), math.max(dial[5], part[n]), 0.5, part[n], function(v)
			return `{v} studs`
		end, function(v)
			if v ~= part[n] then -- (a new slider says its value once)
				part[n] = v
				tried()
			end
		end, lens)
	end
	ui:slider("Lens: how much it sees", 30, 90, 1, data.FOV, function(v)
		return `{v}°`
	end, function(v)
		if v ~= data.FOV then
			data.FOV = v
			tried()
		end
	end, lens)
	shown = changed()
	buttons()
end

---------------------------------------------------------------- The panel

local function setView(new: string)
	if new ~= "off" and not spot then
		showView("off")
		tell("Choose a spot first.")
		return
	end
	local was = view
	view = new
	showView(new)
	if new == "off" then
		setDragging(false)
		clear()
		hud.Enabled, fixed = false, nil
		if before then
			local camera = workspace.CurrentCamera
			camera.FieldOfView, camera.CFrame = before.fov, before.cframe
			before = nil
		end
		check()
		drawMoving()
		tell("Put away. Your own view is back.")
		return
	end
	if was == "off" then
		stage()
	end
	put()
	look()
	check()
	drawMoving()
end

local function draw()
	local options = {}
	for _, part in spots() do
		table.insert(options, { part, title(part) })
	end
	ui:text("Battle spot", "section")
	showSpot = ui:choice(options, nil, choose, nil, 2)
	result = ui:text("Choose a spot.")
	ui:text("View", "section")
	showView = ui:choice({ { "battle", "Battle camera" }, { "above", "From above" }, { "off", "Put away" } }, "off", setView)
	ui.checkHolder = ui:group()

	ui:text("Line-up", "section")
	local function count(words: string, key: string, most: number)
		ui:text(words, "dim")
		local numbers = {}
		for n = 1, most do
			numbers[n] = { n, tostring(n) }
		end
		ui:choice(numbers, line[key], function(n)
			line[key] = n
			stage()
			again()
		end)
	end
	local function size(key: string)
		ui:choice(SIZES, line[key], function(id)
			line[key] = id
			stage()
			again()
		end)
	end
	count("Your creatures", "hero", 5)
	size("heroSize")
	count("Enemies", "enemy", 5)
	size("enemySize")
	ui:choice({ { false, "Ordinary enemies" }, { true, "The first is an alpha" } }, line.alpha, function(on)
		line.alpha = on
		stage()
		again()
	end)
	count("Players watching", "players", 4)
	ui:text("Screen", "section")
	local screens = {}
	for _, id in { "computer", "tablet", "phone" } do
		table.insert(screens, { id, Stage.SCREENS[id][1] })
	end
	ui:choice(screens, screen, function(id)
		screen = id
		if spot and view ~= "off" then
			again()
		end
	end)
	ui:text("The boxes in the battle camera show where the game's menu, health list and turn order sit.", "dim")
	spotHolder = ui:group()
	ui:text("Every spot", "section")
	ui:button("Check every spot", false, checkAll)
	ui.allHolder = ui:group()
	ui.lensHolder = ui:group()
	drawLens()
	ui:summary(ChangeLog.summary)
end

local drawn = false
local function opened()
	if not ui.widget.Enabled then
		if view ~= "off" then
			setView("off")
		end
		return
	end
	if drawn then
		return
	end
	local fine, problem = pcall(read)
	if fine then
		drawn = true
		draw()
	else
		ui:text(tostring(problem))
		drawn = true
	end
end

-- The boxes only fit while you look through the battle camera
local camera = workspace.CurrentCamera
local flown = camera:GetPropertyChangedSignal("CFrame"):Connect(function()
	if fixed and view == "battle" then
		hud.Enabled = near(camera.CFrame, fixed :: CFrame)
	end
end)
local sized = camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
	if fixed and view == "battle" and hud.Enabled then
		battleView()
	end
end)
ui.widget:GetPropertyChangedSignal("Enabled"):Connect(opened)
opened()
local function undone() -- the marker may be gone, or back
	if spot and not spot:IsDescendantOf(workspace) then
		setView("off")
		spot = nil
		showSpot(nil)
	end
end
local undo, redo = ChangeHistoryService.OnUndo:Connect(undone), ChangeHistoryService.OnRedo:Connect(undone)
plugin.Unloading:Connect(function()
	if view ~= "off" then
		setView("off")
	end
	for _, each in { flown, sized, undo, redo, ui.changed } do
		each:Disconnect()
	end
	if watching then
		watching:Disconnect()
	end
	marks:Destroy()
	hud:Destroy()
end)
