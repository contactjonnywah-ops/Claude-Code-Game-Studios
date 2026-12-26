--[[
	World Data Editor: moves the places the game reads from Data/Mainland, by dragging them.
	Built into WorldDataEditor.rbxmx by build.mjs; edit the files in src, not that one.
]]
local RunService = game:GetService("RunService")
if RunService:IsRunning() then
	return
end
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local CoreGui = game:GetService("CoreGui")
local Core = script:WaitForChild("Core")
local ChangeLog, Data, Ground, Place, Protect, Record, Ui = require(Core.ChangeLog), require(Core.Data), require(Core.Ground), require(Core.Place), require(Core.Protect), require(Core.Record), require(Core.Ui)
local Spots = require(script.Spots)

local NAME = "World Data Editor"
local PLAIN, PICKED, WRONG = Color3.fromRGB(255, 205, 70), Color3.fromRGB(90, 230, 255), Color3.fromRGB(255, 50, 50)
local NUDGE = 4 -- pixels the mouse must move before a click becomes a drag
local terrain = workspace.Terrain

local ui = Ui.new(plugin, "WorldDataEditor", NAME, "It shows the places the game reads from its data, such as creature grounds and trees to chop, and lets you drag them.")
local ok, why = Place()
if not ok then
	ui:text(`{why} {NAME} only works in your game's place.`)
	plugin.Unloading:Connect(function()
		ui.changed:Disconnect()
	end)
	return
end

local game_, names = nil :: any, {} -- game_: { map, names, scene, protect }, read again after each save
local kind, zone, items = "off", "meadow", {}
local picked, draft = nil :: any, nil :: any -- draft: { entry, hard, notes, other } a change not saved yet
local asking, swapping, busy = nil, false, false
local last = nil :: any -- { saved, moves } the last save, to take back
local result, panel, showKind, showZone, zoned
local drawPanel

local function read()
	game_ = { map = Data("GameCore.Data.Mainland"), names = names, scene = Data("GameCore.Data.BattleScene"), protect = Protect.new() }
end

---------------------------------------------------------------- In the 3D view (never part of the place)

local marks = Instance.new("Folder")
marks.Name, marks.Archivable, marks.Parent = "WildboundWorldDataMarks", false, CoreGui
local function wires(thickness: number): any
	local w = Instance.new("WireframeHandleAdornment")
	w.Adornee, w.AlwaysOnTop, w.Thickness, w.Parent = terrain, true, thickness, marks
	return w
end
local all, one = wires(2), wires(4)

local function draw(w: any, item: any, e: { any }, colour: Color3)
	local x, z, dx, dz, half = Spots.pose(item.kind, e)
	local y = Ground(x, z) or 0
	w.Color3 = colour
	local function ring(radius: number, steps: number)
		local points = {}
		for i = 1, steps do
			local px, pz = x + math.cos(i / steps * 2 * math.pi) * radius, z + math.sin(i / steps * 2 * math.pi) * radius
			points[i] = Vector3.new(px, (Ground(px, pz) or y) + 1, pz)
		end
		w:AddPath(points, true)
	end
	local tall = if item.kind == "areas" then 30 else 14
	if item.kind == "bridges" then
		w:AddLine(Vector3.new(e[1], e[3] + 2, e[2]), Vector3.new(e[4], e[6] + 2, e[5]))
		y = (e[3] + e[6]) / 2
	elseif item.kind == "areas" then
		ring(game_.map.AREA, 28)
	elseif item.kind == "spots" then -- the room a battle takes, and the way your side looks
		local function at(right, ahead)
			return Vector3.new(x - dz * right + dx * ahead, y + 1, z + dx * right + dz * ahead)
		end
		w:AddPath({ at(-17, -10), at(17, -10), at(17, 16), at(-17, 16) }, true)
	else
		ring(4, 8)
	end
	w:AddLine(Vector3.new(x, y, z), Vector3.new(x, y + tall, z))
	if dx and not half then
		local tip = Vector3.new(x + dx * 14, y + 2, z + dz * 14)
		w:AddPath({ Vector3.new(x, y + 2, z), tip, Vector3.new(x + dx * 10 - dz * 3, y + 2, z + dz * 10 + dx * 3), tip, Vector3.new(x + dx * 10 + dz * 3, y + 2, z + dz * 10 - dx * 3) }, false)
	end
	local label = if item.new then "new" elseif item.kind == "areas" or item.kind == "bridges" then tostring(item.path[#item.path]) elseif item.kind == "spots" or not Spots.KINDS[item.kind].list then item.zone or item.part and item.part.Name else nil
	if item.kind == "areas" and item.path[3] == 1 then
		label = "1, nearest to town"
	elseif item.kind == "areas" and item.path[3] == #items then
		label ..= ", alpha"
	end
	if label then
		w:AddText(Vector3.new(x, y + tall + 2, z), label, 18)
	end
end

local function drawPicked()
	one:Clear()
	if picked then
		draw(one, picked, if draft then draft.entry else picked.entry, if draft and draft.hard then WRONG else PICKED)
		if draft and draft.other then
			draw(one, draft.other, picked.entry, PICKED)
		end
	end
end

local function drawAll()
	all:Clear()
	items = if kind == "off" then {} else Spots.items(game_.map, names, kind, zone)
	for _, item in items do
		draw(all, item, item.entry, PLAIN)
	end
	drawPicked()
end

local function show(new: string) -- another kind or zone, or the same again
	kind, picked, draft, asking, swapping = new, nil, nil, nil, false
	showKind(kind)
	zoned.Visible = kind ~= "off" and Spots.KINDS[kind].list == true
	drawAll()
	drawPanel()
end

local params = RaycastParams.new()
params.FilterType, params.IgnoreWater = Enum.RaycastFilterType.Include, true
params.FilterDescendantsInstances = { terrain }
local function under(origin: Vector3, direction: Vector3): Vector3?
	local hit = workspace:Raycast(origin, direction * 5000, params)
	return if hit then hit.Position else nil
end
local function fly(item: any)
	local x, z = Spots.pose(item.kind, item.entry)
	local at, far = Vector3.new(x, Ground(x, z) or 0, z), if item.kind == "areas" then 4 elseif item.kind == "bridges" then 3 else 2
	local camera = workspace.CurrentCamera
	camera.CFrame = CFrame.lookAt(at + Vector3.new(28, 34, 28) * far, at)
	camera.Focus = CFrame.new(at)
end

---------------------------------------------------------------- Changing

local degrees = 0 -- how far the draft is turned
local function put(x: number, z: number)
	draft = draft or {}
	draft.entry = Spots.moved(picked.kind, picked.entry, x, z, degrees)
	local at, id = game_.map.zoneAt(x, z), picked.zone
	draft.hard = if id and at ~= id and kind ~= "signs" and kind ~= "spots" then "that is outside its zone" else nil -- quick, while dragging
	drawPicked()
end

local function look() -- the whole check, once it is let go
	draft.hard, draft.notes = Spots.check(picked, draft.entry, game_)
	if not draft.hard and kind == "areas" then
		local list = table.clone(game_.map.areas[zone])
		list[picked.path[3]] = draft.entry
		for _, note in Spots.order(list) do
			table.insert(draft.notes, note)
		end
	end
	result.Text = if draft.hard then `It can't go there: {draft.hard}. Drag it somewhere else.` else "Nothing is saved yet. Read the lines below, then save it."
	drawPicked()
	drawPanel()
end

local function pick(item: any)
	picked, draft, asking, swapping, degrees = item, nil, nil, false, 0
	drawPicked()
	drawPanel()
end

local function forget()
	pick(if picked and picked.new then nil else picked)
	result.Text = "It is back where it was."
end

local function move(moves: { any }, label: string, where: string): (boolean, string?)
	if #moves == 0 then
		return true
	end
	return Record(label, function()
		for _, m in moves do
			m.thing:PivotTo(m[where])
		end
	end)
end

local function finish(words: string)
	read()
	picked, draft, asking = nil, nil, nil
	drawAll()
	drawPanel()
	result.Text = words
end

local function commit(steps: { any }, moves: { any }, what: string, words: string)
	if busy then
		return
	end
	busy = true
	local fine, problem = pcall(function()
		if not RunService:IsEdit() then
			error("Stop the game first. This only works while editing.", 0)
		end
		local saved
		if #steps > 0 then
			local reason
			saved, reason = Spots.save(game_.map, steps, { plugin = NAME, what = what })
			if not saved then
				error(reason, 0)
			end
		end
		local moved, reason = move(moves, what, "to")
		if not moved then
			local back, stuck = true, nil
			if saved then
				back, stuck = Spots.back(saved, { plugin = NAME, what = `Put back: {what}` })
			end
			error(if back then reason else `{reason} THE DATA IS CHANGED BUT THE MODEL IS NOT: {stuck}`, 0)
		end
		last = { saved = saved, moves = moves, what = what }
	end)
	busy = false
	if fine then
		finish(words .. (if #steps > 0 then " Now press Copy summary for Claude." else ""))
	else
		result.Text = `Nothing was saved. {problem}`
	end
end

local function save()
	local e = draft.entry
	if draft.other then
		commit({ { path = picked.path, entry = e }, { path = draft.other.path, entry = picked.entry } }, {}, `Swapped {picked.words} with {draft.other.words}`, "Swapped.")
	elseif picked.new then
		commit({ { path = picked.path, entry = e, add = true } }, {}, `Added a {Spots.KINDS[kind].one} in {names[zone]}`, "Added.")
	else
		local moves = Spots.moves(picked, e)
		commit(if picked.part then {} else { { path = picked.path, entry = e } }, moves, `Moved {picked.words}`,
			if picked.part then "Moved. Undo puts it back." elseif #moves > 0 then `Moved, with {#moves} part{if #moves == 1 then "" else "s"} standing there.` else "Moved.")
	end
end

local function takeBack()
	if busy then
		return
	end
	busy = true
	local was = last
	local fine, reason = true, nil
	if was.saved then
		fine, reason = Spots.back(was.saved, { plugin = NAME, what = `Taken back: {was.what}` })
	end
	if fine then
		last = nil
		fine, reason = move(was.moves, `Take back: {was.what}`, "from")
	end
	busy = false
	if fine then
		finish("The last save is taken back.")
	else
		result.Text = `{if last then "Couldn't take it back." else "The data is taken back, but the model isn't."} {reason}`
	end
end

---------------------------------------------------------------- The mouse

local mouse = plugin:GetMouse()
local held = nil :: any -- where the mouse went down: { x, y, dragging }

-- The handle nearest the line you point along, even behind a hill
local function pointed(): any
	local ray, best, least = mouse.UnitRay, nil, 0.025
	for _, item in if draft then { picked } else items do
		local x, z = Spots.pose(item.kind, if draft then draft.entry else item.entry)
		local to = Vector3.new(x, (Ground(x, z) or 0) + 4, z) - ray.Origin
		local along = to:Dot(ray.Direction)
		if along > 0 then
			local off = (to - ray.Direction * along).Magnitude / along
			if off < least then
				best, least = item, off
			end
		end
	end
	return best
end

mouse.Button1Down:Connect(function()
	if kind == "off" or busy then
		return
	end
	local item = pointed()
	if not item then
		if draft then
			result.Text = "Save this one first, or put it back."
		end
	elseif swapping then
		if item ~= picked then
			swapping = false
			draft = { entry = item.entry, other = item, notes = {} }
			local list = table.clone(game_.map.areas[zone])
			list[picked.path[3]], list[item.path[3]] = item.entry, picked.entry
			draft.notes = Spots.order(list)
			result.Text = "Nothing is saved yet. Read the lines below, then save it."
			drawPicked()
			drawPanel()
		end
	elseif not (draft and draft.other) then
		if item ~= picked then
			pick(item)
			result.Text = "Drag it over the land to move it."
		end
		held = { x = mouse.X, y = mouse.Y, dragging = false }
	end
end)
mouse.Move:Connect(function()
	if held and (held.dragging or math.abs(mouse.X - held.x) + math.abs(mouse.Y - held.y) > NUDGE) then
		held.dragging = true
		local position = under(mouse.UnitRay.Origin, mouse.UnitRay.Direction)
		if position then
			put(position.X, position.Z)
		end
	end
end)
mouse.Button1Up:Connect(function()
	local dragged = held and held.dragging and draft
	held = nil
	if dragged then
		look()
	end
end)
plugin.Deactivation:Connect(function() -- another tool was picked in Studio
	held = nil
	if kind ~= "off" and not busy then
		show("off")
	end
end)

local function setKind(new: string)
	if busy then
		showKind(kind)
	elseif new == "off" then
		show("off")
		plugin:Deactivate()
	else
		local fine, problem = pcall(read)
		if not fine then
			showKind(kind)
			result.Text = problem
			return
		end
		if kind == "off" then
			plugin:Activate(true)
		end
		show(new)
		result.Text = "Click one in the view, or press Next."
	end
end

---------------------------------------------------------------- Panel

local function count(): number
	return #game_.map[kind][zone]
end

local function add()
	local eye = workspace.CurrentCamera.CFrame
	local spot = under(eye.Position, eye.LookVector) or eye.Position
	pick({ kind = kind, zone = zone, path = { kind, zone, count() + 1 }, entry = { math.round(spot.X), math.round(spot.Z) }, words = `new {Spots.KINDS[kind].one} in {names[zone]}`, new = true })
	put(spot.X, spot.Z)
	look()
end

drawPanel = function()
	if panel then
		ui:remove(panel)
	end
	panel = ui:group(ui.panelHolder)
	if kind == "off" then
		return
	end
	local about = Spots.KINDS[kind]
	if not draft then
		ui:button("Next", false, function()
			local at = if picked then table.find(items, picked) or 0 else 0
			local item = items[at % math.max(#items, 1) + 1]
			if item then
				pick(item)
				fly(item)
				result.Text = "Drag it over the land to move it."
			else
				result.Text = "There are none."
			end
		end, panel)
	end
	if picked then
		ui:text(string.upper(string.sub(picked.words, 1, 1)) .. string.sub(picked.words, 2), "section", panel)
		if not draft and about.models then
			local n = #Spots.things(picked)
			ui:text(if n > 0 then `{n} part{if n == 1 then "" else "s"} standing there will move with it.` else "No model of it was found there. Only the data would change.", "dim", panel)
		end
	end
	if draft then
		if draft.other then
			ui:text(`It changes places with {draft.other.words}.`, nil, panel)
		end
		if draft.hard then
			ui:text(`It can't go there: {draft.hard}.`, nil, panel)
		elseif #draft.notes == 0 then
			ui:text("This is a good place.", nil, panel)
		end
		for _, note in draft.notes do
			ui:text(note, nil, panel)
		end
		if not draft.hard then
			ui:button("Save it here", true, save, panel)
		end
	end
	if picked and not (draft and draft.other) and (select(3, Spots.pose(kind, picked.entry))) then
		for _, turn in { { "Turn it left", -15 }, { "Turn it right", 15 } } do
			ui:button(turn[1], false, function()
				degrees += turn[2]
				local x, z = Spots.pose(kind, if draft then draft.entry else picked.entry)
				put(x, z)
				look()
			end, panel)
		end
	end
	if draft then
		ui:button("Put it back", false, forget, panel)
	elseif picked and kind == "areas" then
		ui:button(if swapping then "Don't swap" else "Swap it with another", false, function()
			swapping = not swapping
			result.Text = if swapping then "Now click the ground to swap with." else "Drag it over the land to move it."
			drawPanel()
		end, panel)
	elseif about.counted then
		if asking then
			local n = count()
			ui:text(`{names[zone]} has {n} now, and every zone is meant to have the same number. {if asking == "add" then `Make it {n + 1}?` else `Take this one out and make it {n - 1}?`}`, nil, panel)
			ui:button(if asking == "add" then "Yes, add one" else "Yes, take it out", true, function()
				if asking == "add" then
					add()
				else
					commit({ { path = picked.path, remove = true } }, {}, `Took out {picked.words}`, "Taken out.")
				end
			end, panel)
			ui:button("No", false, function()
				asking = nil
				drawPanel()
			end, panel)
		else
			for _, each in { { "add", `Add a {about.one}` }, { "remove", "Take this one out" } } do
				if each[1] == "add" or picked then
					ui:button(each[2], false, function()
						asking = each[1]
						drawPanel()
					end, panel)
				end
			end
		end
	end
	if last and not draft then
		ui:button("Take the last save back", false, takeBack, panel)
	end
end

local fine, problem = pcall(function()
	for _, each in Data("GameCore.Data.WildZones") do
		names[each.id] = each.name
	end
	read()
end)
if not fine then
	ui:text(`Couldn't read the game's data. {problem}`)
	plugin.Unloading:Connect(function()
		ui.changed:Disconnect()
		marks:Destroy()
	end)
	return
end

ui:text("Show", "section")
local kinds = {}
for _, id in Spots.ORDER do
	table.insert(kinds, { id, Spots.KINDS[id].words })
end
table.insert(kinds, { "off", "Put away" })
showKind = ui:choice(kinds, "off", setKind, nil, 2)
result = ui:text("Choose what to show. Nothing changes until you press Save it here.")
zoned = ui:group()
local zones = {}
for _, id in game_.map.ids do
	table.insert(zones, { id, names[id] })
end
showZone = ui:choice(zones, zone, function(id)
	if busy then
		showZone(zone)
		return
	end
	zone = id
	show(kind)
end, zoned, 2)
ui:button("The zone I'm looking at", false, function()
	local eye = workspace.CurrentCamera.CFrame
	local spot = under(eye.Position, eye.LookVector) or eye.Position
	local id = game_.map.zoneAt(spot.X, spot.Z)
	if id and not busy then
		zone = id
		showZone(id)
		show(kind)
	else
		result.Text = "You aren't looking at any zone."
	end
end, zoned)
zoned.Visible = false
ui.panelHolder = ui:group()
drawPanel()
ui:summary(ChangeLog.summary)

local function undone() -- a battle spot or a model may have moved
	if kind ~= "off" and not draft and not busy then
		show(kind)
	end
end
ChangeHistoryService.OnUndo:Connect(undone)
ChangeHistoryService.OnRedo:Connect(undone)
ui.widget:GetPropertyChangedSignal("Enabled"):Connect(function()
	if not ui.widget.Enabled and kind ~= "off" and not busy then
		show("off")
		plugin:Deactivate()
	end
end)
plugin.Unloading:Connect(function()
	ui.changed:Disconnect()
	marks:Destroy()
end)
