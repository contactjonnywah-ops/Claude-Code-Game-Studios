--[[
	Cave Editor: places the rocks players mine in Wildbound's caves, and checks that each can be reached on foot.
	Built into CaveEditor.rbxmx by build.mjs; edit the files in src, not that one.
]]
local RunService = game:GetService("RunService")
if RunService:IsRunning() then
	return
end
local Selection = game:GetService("Selection")
local Core = script:WaitForChild("Core")
local Place, Record, Ui = require(Core.Place), require(Core.Record), require(Core.Ui)
local Cave, Walk = require(script.Cave), require(script.Walk)

local NAME = "Cave Editor"
local BAD, PICKED, WHITE = Color3.fromRGB(255, 255, 255), Color3.fromRGB(90, 230, 255), Color3.fromRGB(230, 235, 245)
local PEEK = 24 -- studs from which a rock is looked at
local ui = Ui.new(plugin, "CaveEditor", NAME, "It places the rocks players mine, and checks that each can be reached on foot. It never changes the cave itself.")
local ok, why = Place()
if not ok then
	ui:text(`{why} {NAME} only works in your game's place.`)
	plugin.Unloading:Connect(function()
		ui.changed:Disconnect()
	end)
	return
end

local world = nil :: any
local cave = nil :: any -- { id, zone, def, folder, walk, name }: the one being worked on
local spots, problems, gives = {} :: { any }, {} :: { any }, {} :: { any }
local mode, look = "off", "dots"
local add = { depth = 0, find = false, kind = nil :: string? } -- depth 0: by its height
local picked = nil :: any -- the part that the next click moves
local seen = {} -- which rock of each floor was looked at last
local run, dirty = 0, "" -- dirty: how the rocks were when they were last read
local result, showMode, tool, holder, chosenBox
local read, drawTool

local function tell(words: string)
	result.Text = words
end

---------------------------------------------------------------- Marks (never saved with the place)

local marks = Instance.new("Folder")
marks.Name, marks.Archivable, marks.Parent = "WildboundCaveMarks", false, game:GetService("CoreGui")
local function wire(thick: number, colour: Color3): any
	local item = Instance.new("WireframeHandleAdornment")
	item.Adornee, item.AlwaysOnTop, item.Thickness, item.Color3, item.Parent = workspace.Terrain, true, thick, colour, marks
	return item
end
local stems, bad, chosen, ghostLines = wire(2, WHITE), wire(4, BAD), wire(4, PICKED), wire(3, PICKED)
local dots = {} :: { any }
local folder = nil :: Folder? -- the rocks shown as players see them
local ghost = nil :: any -- { kind, model }: the one under the mouse

local function stage(): Folder
	local made = folder or Instance.new("Folder")
	made.Name, made.Archivable, made.Parent = "Cave Editor rocks", false, workspace
	folder = made
	return made
end

local function rock(kind: string, foot: Vector3, up: Vector3, turn: number): any
	local model = world.Visuals.buildNode(kind, world.nodes[kind])
	local side = up:Cross(if math.abs(up.Y) < 0.9 then Vector3.new(0, 1, 0) else Vector3.new(1, 0, 0)).Unit
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored, part.CanCollide, part.CanQuery = true, false, false
		end
	end
	model:PivotTo(CFrame.fromMatrix(foot, side, up, side:Cross(up)) * CFrame.Angles(0, turn, 0))
	model.Parent = stage()
	return model
end

-- A ring round a rock, a stud out of the ground
local function ring(lines: any, spot: any, wide: number)
	local side = spot.up:Cross(if math.abs(spot.up.Y) < 0.9 then Vector3.new(0, 1, 0) else Vector3.new(1, 0, 0)).Unit
	local other, points = spot.up:Cross(side), {}
	for i = 0, 16 do
		local a = i * math.pi / 8
		table.insert(points, spot.foot + spot.up + (side * math.cos(a) + other * math.sin(a)) * wide)
	end
	lines:AddPath(points, false)
end

local function forget()
	if ghost then
		ghost.model:Destroy()
		ghost = nil
	end
	ghostLines:Clear()
end

local function drawChosen()
	chosen:Clear()
	for _, spot in spots do
		if spot.part == picked or table.find(Selection:Get(), spot.part) then
			ring(chosen, spot, 3)
		end
	end
end

local function drawMarks()
	for _, dot in dots do
		dot:Destroy()
	end
	dots = {}
	stems:Clear()
	bad:Clear()
	forget()
	if folder then
		folder:Destroy()
		folder = nil
	end
	if not cave or not ui.widget.Enabled then
		chosen:Clear()
		return
	end
	local kinds = if look == "rocks" then Cave.pick(world, cave.zone, spots, cave.seed) else nil
	for i, spot in spots do
		if kinds then
			rock(kinds[i], spot.foot, spot.up, i * 2.4)
		else
			local dot = Instance.new("SphereHandleAdornment")
			dot.Adornee, dot.AlwaysOnTop, dot.ZIndex, dot.Radius, dot.Transparency = workspace.Terrain, true, 0, 1.4, 0.25
			dot.Color3, dot.CFrame, dot.Parent = if spot.find then Cave.FIND else Cave.COLOURS[spot.depth], CFrame.new(spot.foot + spot.up * 1.5), marks
			table.insert(dots, dot)
		end
		stems:AddLine(spot.foot, spot.foot + spot.up * 4)
		stems:AddText(spot.foot + spot.up * 5, tostring(spot.depth) .. if spot.find then "?" else "", 18)
	end
	for _, each in problems do
		ring(bad, each.spot, 4)
	end
	drawChosen()
end

-- Puts the camera where a player would stand to mine it, or in front of it if nobody can
local function visit(spot: any)
	local _, stand = Cave.problem(world, cave.def, cave.walk, spots, spot)
	local at = spot.foot + spot.up * 2
	local from = if stand then stand + Vector3.new(0, 5, 0) else at + spot.up * PEEK
	if stand then -- a few steps back, if there is room
		local back = Vector3.new(from.X - at.X, 0, from.Z - at.Z)
		from = Cave.back(from, if back.Magnitude > 0.5 then back.Unit else Vector3.new(1, 0, 0), 10)
	end
	local camera = workspace.CurrentCamera
	camera.CFrame = CFrame.lookAt(from, at)
	camera.Focus = CFrame.new(at)
	Selection:Set({ spot.part })
end

---------------------------------------------------------------- The rocks of the cave

local function state(): string
	local list = {}
	for _, part in cave.folder:GetDescendants() do
		if part.Name == "RockSpot" and part:IsA("BasePart") then
			local p, up = part.Position, part.CFrame.UpVector
			table.insert(list, string.format("%.2f %.2f %.2f %.2f %.2f %.2f %s %s", p.X, p.Y, p.Z, up.X, up.Y, up.Z, tostring(part:GetAttribute("Depth")), tostring(part:GetAttribute("Find"))))
		end
	end
	return table.concat(list, ";")
end

local function amount(n: number): string
	return if n >= 9.5 then tostring(math.round(n)) else (string.gsub(string.format("%.1f", n), "%.0$", ""))
end
local function words(list: { any }): string
	local out = {}
	for _, each in list do
		if each[2] >= 0.05 then
			table.insert(out, `{amount(each[2])} {each[1]}`)
		end
	end
	return if #out > 0 then table.concat(out, ", ") else "nothing"
end

local function drawChosenBox()
	if chosenBox then
		ui:remove(chosenBox)
		chosenBox = nil
	end
	if not cave then
		return
	end
	local mine = {}
	for _, spot in spots do
		if table.find(Selection:Get(), spot.part) then
			table.insert(mine, spot)
		end
	end
	if #mine == 0 then
		return
	end
	local box = ui:group(ui.chosenHolder)
	chosenBox = box
	local first = mine[1]
	local same, finds = true, first.find
	for _, spot in mine do
		same, finds = same and spot.depth == first.depth, finds and spot.find
	end
	local many = if #mine == 1 then "this rock" else `these {#mine} rocks`
	ui:text(if #mine == 1 then "The selected rock" else `The {#mine} selected rocks`, "section", box)
	if #mine == 1 then
		local wrong = Cave.problem(world, cave.def, cave.walk, spots, first)
		ui:text(if wrong then `It {wrong}.` else "It can be reached on foot.", nil, box)
	end
	local function change(label: string, act: (any) -> (), said: string)
		local done, problem = Record(label, function()
			for _, spot in mine do
				act(spot)
			end
		end)
		read()
		tell(if done then said else `Nothing was changed. {problem}`)
	end
	ui:text("It gives what this floor gives", "dim", box)
	ui:choice({ { 1, "Floor 1", Cave.COLOURS[1] }, { 2, "Floor 2", Cave.COLOURS[2] }, { 3, "Floor 3", Cave.COLOURS[3] } }, if same then first.depth else nil, function(depth)
		change("Change a rock's floor", function(spot)
			Cave.set(spot.part, depth, spot.find)
		end, `Changed. It gives what floor {depth} gives.`)
	end, box)
	ui:button(if finds then "Make it an ordinary rock" else `Make it a hidden find ({world.nodes[world.zones[cave.zone].find].name})`, false, function()
		change("Change a rock", function(spot)
			Cave.set(spot.part, spot.depth, not finds)
		end, if finds then "It is an ordinary rock now." else "It is a hidden find now.")
	end, box)
	if #mine == 1 then
		ui:button("Add more like it", false, function()
			add.depth, add.find = first.depth, first.find
			ui.setMode("add")
		end, box)
	end
	ui:button("Turn it to face out of the ground again", false, function()
		local missed = 0
		change("Turn a rock", function(spot)
			local at = Cave.aim(spot.foot + spot.up * 2.4, spot.up * -1)
			if at then
				spot.part.CFrame = at
			else
				missed += 1
			end
		end, if missed == 0 then "It grows straight out of the ground." else "")
		if missed > 0 then
			tell(`{missed} of them have no ground behind them, and stayed as they were.`)
		end
	end, box)
	ui:button(`Take {many} out`, false, function()
		change("Take out rocks", function(spot)
			spot.part.Parent = nil
		end, "Gone. Undo brings it back.")
	end, box)
	ui:text("You can also use Studio's own Move and Rotate. The checks follow.", "dim", box)
end

local function drawList()
	if holder then
		ui:remove(holder)
		holder = nil
	end
	if not cave then
		return
	end
	holder = ui:group(ui.listHolder)
	ui:text(if #problems == 0 then `All {#spots} rocks are good` else `Look at these ({#problems})`, "section", holder)
	if #problems == 0 then
		ui:text("Each can be reached on foot from the mouth of the cave, with a place to stand within 10 studs.", "dim", holder)
	else
		ui:text("They have a white ring. Click one to go there.", "dim", holder)
	end
	for n, each in problems do
		if n > 40 then
			ui:text(`And {#problems - 40} more.`, "dim", holder)
			break
		end
		ui:button(`Floor {each.spot.depth}{if each.spot.find then " find" else ""}: {each.why}`, false, function()
			visit(each.spot)
			tell(`This one {each.why}.`)
		end, holder)
	end
	local zone = world.zones[cave.zone]
	for depth, floor in gives do
		ui:text(`Floor {depth}, {cave.def.names[depth]}: {floor.rocks} rocks{if floor.finds > 0 then ` and {floor.finds} hidden {if floor.finds == 1 then "find" else "finds"}` else ""}`, "section", holder)
		if floor.rocks > 0 then
			ui:text(`Usually {words(floor.kinds)}.`, nil, holder)
			ui:text(`All mined once: {words(floor.gives)}. Worth {math.round(floor.worth)} coins.`, nil, holder)
			if floor.hard >= 0.05 then
				ui:text(`About {amount(floor.hard)} of them need a better pickaxe than the one that opens this cave.`, "dim", holder)
			end
		end
	end
	ui:text(`Hidden finds here: {world.nodes[zone.find].name}. The amounts are without skills, luck or glowing spots.`, "dim", holder)
end

function read()
	if not cave then
		return
	end
	dirty = state()
	spots = Cave.spots(cave.folder)
	problems = {}
	for _, spot in spots do
		local wrong = Cave.problem(world, cave.def, cave.walk, spots, spot)
		if wrong then
			table.insert(problems, { spot = spot, why = wrong })
		end
	end
	gives = Cave.gives(world, cave.zone, spots)
	drawMarks()
	drawList()
	drawChosenBox()
end

local function open(id: string)
	run += 1
	local this = run
	ui.setMode("off")
	cave = nil
	drawMarks()
	drawList()
	drawChosenBox()
	drawTool()
	tell("Reading the game...")
	local fine, problem = pcall(function()
		world = Cave.game()
	end)
	if not fine then
		tell(problem)
		return
	end
	local found
	for i, def in world.caves.list do
		if def.id == id then
			found = { id = id, zone = i, def = def, folder = Cave.folder(id), seed = os.time() % 100000, name = world.zones[i].name }
		end
	end
	if not found.folder then
		tell(`Workspace.Mine.Cave_{id}.Rocks is missing, so there is nothing to edit.`)
		return
	end
	local last = os.clock()
	found.walk = Walk.new(found.def, found.folder, function(count)
		if os.clock() - last > 0.05 then
			tell(`Walking through {found.name}... {count} places so far.`)
			task.wait()
			last = os.clock()
		end
		return this ~= run
	end)
	if this ~= run then
		return
	end
	cave, seen = found, {}
	read()
	drawTool()
	tell(if found.walk.count < 200 then "There is no way in from the mouth of this cave, so nothing in it can be reached. Is something in front of it?"
		elseif #problems == 0 then `{#spots} rocks, all good.` else `{#spots} rocks. {#problems} to look at.`)
end

---------------------------------------------------------------- Placing and moving

local mouse = plugin:GetMouse()

-- What would stand under the mouse
local function weigh(): any
	local at = Cave.aim(mouse.UnitRay.Origin, mouse.UnitRay.Direction)
	if not at then
		return nil
	end
	local up = at.UpVector
	local spot: any = { part = picked, foot = at.Position - up * 0.4, up = up, at = at, find = add.find, depth = add.depth }
	local stand = Walk.reach(cave.walk, spot.foot, up)
	if picked then
		spot.depth, spot.find = picked:GetAttribute("Depth") or 1, picked:GetAttribute("Find") == true
	elseif add.depth == 0 then
		spot.depth = Cave.floor(world, cave.def, if stand then stand.Y else spot.foot.Y)
	end
	spot.why = Cave.problem(world, cave.def, cave.walk, spots, spot)
	return spot
end

local function show(spot: any)
	ghostLines:Clear()
	if not spot then
		forget()
		tell("Point at a floor, a wall or a ceiling.")
		return
	end
	local zone = world.zones[cave.zone]
	local kind = if spot.find then zone.find else add.kind
	if not kind then -- the commonest there
		local mix, most = if spot.depth > 1 then zone.deep[spot.depth - 1] else zone.mix, 0
		for id, weight in mix do
			if weight > most or weight == most and kind and id < kind then
				kind, most = id, weight
			end
		end
	end
	if ghost then
		ghost.model:Destroy()
	end
	ghost = { kind = kind, model = rock(kind :: string, spot.foot, spot.up, 0) }
	ghostLines.Color3 = if spot.why then BAD else PICKED
	ring(ghostLines, spot, 3)
	tell(if spot.why then `Here it {spot.why}.` else `Good here, on floor {spot.depth}. Click to {if picked then "put it down" else "add it"}.`)
end

-- The rock pointed at, if no ground is in the way
local function pointed(): any
	local ray, best, least = mouse.UnitRay, nil, 3
	for _, spot in spots do
		local middle = spot.foot + spot.up * 1.5
		local along = (middle - ray.Origin):Dot(ray.Direction)
		local off = (ray.Origin + ray.Direction * along - middle).Magnitude
		if along > 0 and off < least and not Cave.hidden(ray.Origin, middle) then
			best, least = spot, off
		end
	end
	return best
end

local function click()
	if mode == "move" and not picked then
		local spot = pointed()
		if spot then
			picked = spot.part
			Selection:Set({ picked })
			drawChosen()
			tell("Now click where it goes.")
		else
			tell("Click a rock first.")
		end
		return
	end
	local spot = weigh()
	if not spot then
		tell("There is no ground there.")
		return
	elseif spot.why and not string.find(spot.why, "^gives") then -- (giving another floor's things can be meant)
		tell(`Not here: it {spot.why}.`)
		return
	end
	local moving, made = picked, picked
	local done, problem = Record(if moving then "Move a rock" else "Add a rock", function()
		if moving then
			moving.CFrame = spot.at
		else
			made = Cave.add(cave.folder, spot.at, spot.depth, spot.find)
		end
	end)
	if not done then
		tell(`Nothing was changed. {problem}`)
		return
	end
	picked = nil
	read()
	Selection:Set({ made })
	tell(`{if moving then "Moved." else `Added. Floor {spot.depth} has {gives[spot.depth].rocks} rocks now.`}{if spot.why then ` It {spot.why}.` else ""} Undo takes it back.`)
end

function drawTool()
	if tool then
		ui:remove(tool)
		tool = nil
	end
	if not cave or mode ~= "add" then
		return
	end
	tool = ui:group(ui.toolHolder)
	ui:text("What the new rock gives", "dim", tool)
	ui:choice({ { 0, "By where it is" }, { 1, "Floor 1", Cave.COLOURS[1] }, { 2, "Floor 2", Cave.COLOURS[2] }, { 3, "Floor 3", Cave.COLOURS[3] } }, add.depth, function(depth)
		add.depth = depth
	end, tool, 2)
	local zone = world.zones[cave.zone]
	ui:choice({ { false, "Ordinary rock" }, { true, `Hidden find ({world.nodes[zone.find].name})` } }, add.find, function(find)
		add.find = find
	end, tool, 2)
	ui:text("Rock shown under the mouse. The game picks the real one itself, and another each time it grows back.", "dim", tool)
	local kinds, listed = { { "", "The usual one" } }, {}
	for _, mix in { zone.mix, zone.deep[1], zone.deep[2] } do
		for id in mix do
			if not listed[id] then
				listed[id] = true
				table.insert(kinds, { id, world.nodes[id].name })
			end
		end
	end
	table.sort(kinds, function(a, b)
		return a[1] == "" and b[1] ~= "" or a[1] ~= "" and b[1] ~= "" and a[2] < b[2]
	end)
	if add.kind and not listed[add.kind] then
		add.kind = nil
	end
	ui:choice(kinds, add.kind or "", function(id)
		add.kind = if id == "" then nil else id
	end, tool, 2)
end

function ui.setMode(new: string)
	if new ~= "off" and not cave then
		showMode(mode)
		tell("Choose a cave first.")
		return
	end
	local was = mode
	mode, picked = new, nil
	forget()
	showMode(mode)
	drawTool()
	drawChosen()
	if new ~= "off" then
		if was == "off" then
			plugin:Activate(true)
		end
		tell(if new == "add" then "Point at a floor, a wall or a ceiling and click." else "Click a rock, then click where it goes.")
	elseif was ~= "off" then
		plugin:Deactivate()
		tell("Pick a tool, or click a rock's button below.")
	end
end

mouse.Move:Connect(function()
	if cave and (mode == "add" or mode == "move" and picked) then
		show(weigh())
	end
end)
mouse.Button1Down:Connect(function()
	if cave and mode ~= "off" then
		click()
	end
end)
plugin.Deactivation:Connect(function() -- another tool was picked in Studio
	if mode ~= "off" then
		ui.setMode("off")
	end
end)

---------------------------------------------------------------- The panel

ui:text("Cave", "section")
ui:choice({ { "quarry", "The Quarry" }, { "cliffs", "Fossil Cliffs" }, { "amber", "Amber Caves" }, { "crystal", "Crystal Depths" }, { "ruins", "Ancient Ruins" } }, nil, function(id)
	task.spawn(open, id)
end, nil, 2)
result = ui:text("Choose a cave.")
ui:text("Go to the next rock on", "section")
local go
go = ui:choice({ { 1, "Floor 1", Cave.COLOURS[1] }, { 2, "Floor 2", Cave.COLOURS[2] }, { 3, "Floor 3", Cave.COLOURS[3] }, { 4, "Hidden finds", Cave.FIND } }, nil, function(floor)
	go(nil)
	if not cave then
		tell("Choose a cave first.")
		return
	end
	local list = {}
	for _, spot in spots do
		if if floor == 4 then spot.find else spot.depth == floor and not spot.find then
			table.insert(list, spot)
		end
	end
	if #list == 0 then
		tell("There is none.")
		return
	end
	seen[floor] = (seen[floor] or 0) % #list + 1
	visit(list[seen[floor]])
	tell(`{if floor == 4 then "Hidden find" else `Floor {floor}, rock`} {seen[floor]} of {#list}, from where a player stands.`)
end, nil, 2)
ui:text("Show the rocks as", "section")
ui:choice({ { "dots", "Dots, seen through rock" }, { "rocks", "Players see them" } }, look, function(new)
	look = new
	if cave then
		cave.seed += 1
		drawMarks()
	end
end)
ui:text("Tool", "section")
showMode = ui:choice({ { "add", "Add" }, { "move", "Move" }, { "off", "Put away" } }, "off", function(new)
	ui.setMode(new)
end, nil, 3)
ui.toolHolder = ui:group()
ui.chosenHolder = ui:group()
ui.listHolder = ui:group()

local selected = Selection.SelectionChanged:Connect(function()
	if cave and ui.widget.Enabled then
		drawChosen()
		drawChosenBox()
	end
end)

-- While the panel is open: follows what Studio's own tools and Undo do
local watch = 0
local function opened()
	watch += 1
	local this = watch
	if not ui.widget.Enabled then
		ui.setMode("off")
		run += 1
		drawMarks()
		return
	end
	if cave then
		read()
	end
	task.spawn(function()
		while this == watch do
			task.wait(0.5)
			if this == watch and cave then
				if not cave.folder:IsDescendantOf(workspace) then
					cave = nil
					ui.setMode("off")
					drawMarks()
					drawList()
					drawChosenBox()
					tell("That cave's folder is gone from the place. Choose a cave.")
				elseif state() ~= dirty then
					if picked and not picked.Parent then
						picked = nil
					end
					read()
				end
			end
		end
	end)
end
ui.widget:GetPropertyChangedSignal("Enabled"):Connect(opened)
opened()
plugin.Unloading:Connect(function()
	watch += 1
	run += 1
	selected:Disconnect()
	ui.changed:Disconnect()
	marks:Destroy()
	if folder then
		folder:Destroy()
	end
end)
