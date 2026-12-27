--[[
	Roblox Room Furnisher plugin: fills a room with furniture that suits it, and keeps the doors and the spot of whoever runs it free.
	The furniture is drawn by code (Pieces) with what Town Studio draws its buildings with. Built into RoomFurnisher.rbxmx by build.mjs; edit this file, not that one.
]]
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local RunService = game:GetService("RunService")
local Selection = game:GetService("Selection")

if RunService:IsRunning() then
	return -- rooms are furnished in Edit mode only
end

local Core = script:WaitForChild("Core") -- shared with the Wildbound plugins
local Ui, Record = require(Core.Ui), require(Core.Record)
local Pieces, Room, Layout = require(script:WaitForChild("Pieces")), require(script.Room), require(script.Layout)
local Shape, Build, Upload = require(script.Shape), require(script.Build), require(script.Upload)
local L = require(script.Lists)
local S = L.town
Build.TOOL = "Room Furnisher"
local NAME, HOME = "Room Furnisher", "Furnishings" -- HOME: the folder in Workspace with a model for every room
local LOOK = { textures = {}, roof = "thatch" }

local uploads = plugin:GetSetting("furnitureUploads")
uploads = if type(uploads) == "table" then uploads else {}
local ui = Ui.new(plugin, "RoomFurnisher", NAME, "Fills a room with furniture that suits it and keeps the way in free.")
local page, status, bar, redraw = nil, nil, nil, nil
local picked, job, asking = nil, nil, nil -- the chosen room's furniture; the work going on; the question that waits for a yes
local full = 0.6
local place, chosen, goods = "wall", "shelf", "book" -- the piece to add by hand
local PLACES = { { "wall", "Against a wall" }, { "corner", "In a corner" }, { "middle", "Free-standing" }, { "hang", "On a wall" }, { "rug", "Rugs" } }
local PREVIEW = "This is a preview, and it isn't saved with the place until you press Upload and keep."

---------------------------------------------------------------- Small things

local function say(text: string)
	status.Text = text
end
local function remember()
	pcall(plugin.SetSetting, plugin, "furnitureUploads", uploads)
end
local function busy(): boolean
	if job then
		say("Wait until this is done, or press Cancel.")
	end
	return job ~= nil
end

-- Runs a long job without freezing Studio. run(stage, rest) returns what to say afterwards.
local function work(run)
	if busy() then
		return
	end
	local mine = { cancelled = false }
	job = mine
	local words, done, slept = "Starting", 0, os.clock()
	local function rest()
		if mine.cancelled then
			error("cancelled", 0)
		end
		if os.clock() - slept > 0.03 then
			bar.set(words, done)
			task.wait()
			slept = os.clock()
			if mine.cancelled then
				error("cancelled", 0)
			end
		end
	end
	local function stage(new, share)
		words, done = new, share
		rest()
	end
	task.spawn(function()
		local ok, result = pcall(run, stage, rest)
		job = nil
		bar.hide()
		redraw()
		say(if ok then result elseif result == "cancelled" then "Cancelled. The place was not changed." else `The place was not changed. {result}`)
	end)
end
local function record(label, change)
	local ok, why = Record(`{NAME}: {label}`, change)
	if not ok then
		error(why, 0)
	end
end
local function count(n: number, one: string, many: string): string
	return `{n} {if n == 1 then one else many}`
end

---------------------------------------------------------------- Pieces as models

local drawn, made = {}, {} -- [id]: its meshes and lamps; the model that copies are taken from
local function shapes(id: string): any
	if not drawn[id] then
		local kit = Pieces.draw(id)
		drawn[id] = { chunks = Shape.meshes(kit, LOOK.textures), lamps = kit.lamps }
	end
	return drawn[id]
end
local function copy(id: string, frame: CFrame, keep: boolean, own: boolean, rest: () -> ()): Model
	local key = `{id} {keep}`
	if not made[key] then
		local d, p = shapes(id), Pieces.get(id)
		local model = Build.make({ name = Pieces.title(id), chunks = d.chunks, boxes = {}, lamps = d.lamps, smoke = {}, spots = {} }, Vector3.zero, LOOK, keep, uploads, remember, rest)
		local triangles = 0
		for _, chunk in d.chunks do
			triangles += #chunk.tris // 3
		end
		model.Walls:Destroy()
		model.Look.CanCollide, model.Look.CanQuery = not p.walk, true
		model.WorldPivot = CFrame.new()
		model:SetAttribute("Key", nil)
		model:SetAttribute("Piece", id)
		model:SetAttribute("Triangles", triangles)
		model.Archivable = true -- or it could not be copied
		made[key] = model
	end
	local model = made[key]:Clone()
	model:PivotTo(frame)
	model:SetAttribute("Own", own or nil)
	model.Archivable = keep -- a preview is not saved with the place
	return model
end

---------------------------------------------------------------- Rooms in the place

local function rooms(): { Model }
	local folder = workspace:FindFirstChild(HOME)
	return if folder then folder:GetChildren() else {}
end
local function pieces(model: Model): { Model }
	local out = {}
	for _, piece in model:GetChildren() do
		if piece:GetAttribute("Piece") then
			table.insert(out, piece)
		end
	end
	return out
end
local function furnished(spot: Vector3): Model?
	for _, model in rooms() do
		local at = model:GetAttribute("Spot")
		if at and (at - spot).Magnitude < 3 then
			return model
		end
	end
	return nil
end
-- Every open building of Town Studio: { name, frame, building }
local function open(): { any }
	local out = {}
	for _, town in workspace:GetChildren() do
		if town:GetAttribute("TownStudio") then
			for _, building in town:GetChildren() do
				local spot = building:FindFirstChild("KeeperSpot")
				if spot then
					table.insert(out, { name = (string.gsub(building.Name, "^%d+ ", "")), frame = spot.CFrame, building = building })
				end
			end
		end
	end
	table.sort(out, function(a, b)
		return a.name < b.name
	end)
	return out
end

--[[
	Works out and makes one room's furniture. want = { name, kind, spot, look?, building?, seed, full, old? }; look: the way whoever runs it looks.
	Returns the model, not in the place yet, or nil and why. Pieces you put in yourself stay: the room is measured with them in it.
]]
local function furnish(want: any, rest: () -> ()): (Model?, string?)
	local skip = { workspace:FindFirstChild("Townsfolk") }
	for _, model in rooms() do
		for _, piece in pieces(model) do
			if model ~= want.old or not piece:GetAttribute("Own") then
				table.insert(skip, piece)
			end
		end
	end
	local room, why = Room.scan(want.spot, want.look, skip, want.building, rest)
	if not room then
		return nil, why
	end
	local list = Layout.plan(room, want.kind, want.full, Layout.keeper(room, want.look ~= nil), S.rng(want.seed), rest)
	if #list == 0 then
		return nil, "Nothing fits in there."
	end
	local model = Instance.new("Model")
	model.Name = want.name
	for name, value in { Kind = want.kind, Seed = want.seed, Full = want.full, Spot = want.spot, Look = want.look or false } :: any do
		model:SetAttribute(name, value)
	end
	for _, o in list do
		rest()
		local at = room.frame * Vector3.new(o.x, o.y, o.z)
		copy(o.id, CFrame.lookAt(at, room.frame * Vector3.new(o.x + o.nx, o.y, o.z + o.nz)), false, false, rest).Parent = model
	end
	return model
end

local function home(): Folder
	local folder = workspace:FindFirstChild(HOME)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name, folder.Parent = HOME, workspace
	end
	return folder
end
-- Furnishes rooms in one undo step
local function fill(list: { any }, label: string)
	work(function(stage, rest)
		local new, failed = {}, {}
		for i, want in list do
			stage(`Furnishing {want.name}`, (i - 1) / #list)
			local model, why = furnish(want, rest)
			if model then
				table.insert(new, { model = model, old = want.old })
			else
				table.insert(failed, `{want.name}: {why}`)
			end
		end
		if #new == 0 then
			error(table.concat(failed, " "), 0)
		end
		record(label, function()
			local folder = home()
			for _, n in new do
				if n.old then
					for _, piece in pieces(n.old) do
						if piece:GetAttribute("Own") then
							piece.Parent = n.model
						end
					end
					n.old.Parent = nil -- not Destroy, so that Undo can bring it back
				end
				n.model.Parent = folder
			end
		end)
		if #list == 1 then
			picked = new[1].model
			Selection:Set({ picked })
		end
		return `{if #list == 1 then `{count(#pieces(new[1].model), "piece", "pieces")} came.` else `{count(#new, "room is", "rooms are")} furnished.`} {PREVIEW}{if #failed > 0 then `\nNot furnished:\n{table.concat(failed, "\n")}` else ""}`
	end)
end

-- What the middle of the view shows
local function ahead(): any
	local camera = workspace.CurrentCamera.CFrame
	return workspace:Raycast(camera.Position, camera.LookVector * 2000)
end
-- The room there: a building of Town Studio, or the floor of any other
local function there(): any
	local hit = ahead()
	if not hit then
		return nil, "Look at the floor of a room, or at a building of Town Studio, then press this again."
	end
	for _, o in open() do
		if hit.Instance:IsDescendantOf(o.building) then
			return { name = o.name, kind = Layout.kindFor(o.name), spot = o.frame.Position, look = o.frame.LookVector, building = o.building, old = furnished(o.frame.Position) }
		end
	end
	for _, model in rooms() do
		if hit.Instance:IsDescendantOf(model) and model:GetAttribute("Kind") then
			return { name = model.Name, kind = model:GetAttribute("Kind"), spot = model:GetAttribute("Spot"), look = model:GetAttribute("Look") or nil, old = model }
		end
	end
	if hit.Normal.Y < 0.7 then
		return nil, "That is a wall. Look at the floor in the middle of the room, then press this again."
	end
	local name, item = "Room", hit.Instance.Parent
	while item and item ~= workspace do
		if item:IsA("Model") then
			name = item.Name
		end
		item = item.Parent
	end
	return { name = name, kind = Layout.kindFor(name), spot = hit.Position, old = furnished(hit.Position) }
end
local function again(model: Model, change: any): any -- the same room, laid out anew
	local want = { name = model.Name, kind = model:GetAttribute("Kind"), spot = model:GetAttribute("Spot"), look = model:GetAttribute("Look") or nil, seed = model:GetAttribute("Seed"), full = full, old = model } :: any
	for _, o in open() do
		if (o.frame.Position - want.spot).Magnitude < 3 then
			want.building = o.building
		end
	end
	for key, value in change do
		want[key] = value
	end
	return want
end
local function dice(): number
	return math.random(1, 1e6)
end

-- Puts the chosen piece where you look: against the nearest wall if that is where it goes
local function add()
	local hit = ahead()
	local id = if #Pieces.goodsFor(chosen) > 0 then `{chosen}:{goods}` else chosen
	local p = Pieces.get(id)
	if not hit then
		say("Look at the spot where it should stand, then press this again.")
		return
	end
	local camera, wall = workspace.CurrentCamera.CFrame, hit.Normal.Y < 0.3
	if p.place == "hang" and not wall or p.place ~= "hang" and wall then
		say(if wall then "That is a wall. Look at the floor, then press this again." else "This hangs on a wall. Look at a wall, then press this again.")
		return
	end
	local at, way = hit.Position, camera.Position - hit.Position
	if p.place == "hang" then
		way = hit.Normal
		at += hit.Normal * (p.d / 2 + 0.04) - Vector3.new(0, p.h / 2, 0)
	elseif p.place == "wall" or p.place == "corner" then
		local best = 5
		for i = 0, 15 do
			local to = Vector3.new(math.cos(i * math.pi / 8), 0, math.sin(i * math.pi / 8))
			local side = workspace:Raycast(hit.Position + Vector3.new(0, 2, 0), to * 5)
			if side and side.Distance < best and math.abs(side.Normal.Y) < 0.3 then
				best, way = side.Distance, side.Normal
				local off = (hit.Position - side.Position):Dot(side.Normal)
				at = hit.Position + side.Normal * (p.d / 2 + 0.05 - off)
			end
		end
	end
	local flat = Vector3.new(way.X, 0, way.Z)
	local frame = CFrame.lookAt(at, at + if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis)
	local room, near = nil, 40
	for _, model in rooms() do
		local spot = model:GetAttribute("Spot")
		local far = if hit.Instance:IsDescendantOf(model) then 0 elseif spot then (spot - at).Magnitude else 1e9
		if far < near then
			room, near = model, far
		end
	end
	room = room or workspace:FindFirstChild(HOME) and workspace[HOME]:FindFirstChild("Loose pieces")
	work(function(stage, rest)
		stage(`Making {Pieces.title(id)}`, 0)
		local piece = copy(id, frame, false, true, rest)
		record("add a piece", function()
			if not room then
				room = Instance.new("Model")
				room.Name, room.Parent = "Loose pieces", home()
			end
			piece.Parent = room
		end)
		picked = room
		Selection:Set({ piece })
		return `{PREVIEW} Move it with Studio's own tools. It stays when you lay the room out again.`
	end)
end

---------------------------------------------------------------- Keeping

local function previews(): { Model }
	local out = {}
	for _, model in rooms() do
		for _, piece in pieces(model) do
			if not piece:GetAttribute("Kept") then
				table.insert(out, piece)
			end
		end
	end
	return out
end
local function missing(list: { Model }): number
	local keys, seen = { Build.pictureKey(LOOK.textures, LOOK.roof) }, {}
	for _, piece in list do
		local id = piece:GetAttribute("Piece")
		if not seen[id] then
			seen[id] = true
			for _, chunk in shapes(id).chunks do
				table.insert(keys, chunk.key)
			end
		end
	end
	return Upload.missing(keys, uploads)
end
local function keep(list: { Model })
	work(function(stage, rest)
		local new = {}
		for i, old in list do
			stage(`Uploading {old.Name}`, (i - 1) / #list)
			local piece = copy(old:GetAttribute("Piece"), old:GetPivot(), true, old:GetAttribute("Own") == true, rest)
			local scale = old:GetScale()
			if math.abs(scale - 1) > 0.001 then
				piece:ScaleTo(scale)
			end
			new[i] = piece
		end
		record("keep", function()
			for i, old in list do
				new[i].Parent = old.Parent
				old.Parent = nil
			end
		end)
		return "Kept: the furniture is saved when you save the place."
	end)
end

---------------------------------------------------------------- The window

local function button(words, main, run, parent)
	return ui:button(words, main, function()
		if not busy() then
			run()
		end
	end, parent)
end
local function ask(what, question, yes, run, parent) -- true while the question is open
	if asking ~= what then
		return false
	end
	ui:text(question, nil, parent)
	button(yes, true, function()
		asking = nil
		run()
	end, parent)
	button("No", false, function()
		asking = nil
		redraw()
	end, parent)
	return true
end
local function take(model: Instance, words: string)
	local ok, why = Record(`{NAME}: take furniture away`, function()
		model.Parent = nil
	end)
	picked = if picked and picked:IsDescendantOf(workspace) then picked else nil
	redraw()
	say(if ok then words else why)
end

local function card(group)
	local list, triangles, different, seen, own = pieces(picked), 0, 0, {}, 0
	for _, piece in list do
		triangles += piece:GetAttribute("Triangles") or 0
		own += if piece:GetAttribute("Own") then 1 else 0
		local id = piece:GetAttribute("Piece")
		if not seen[id] then
			seen[id] = true
			different += 1
		end
	end
	ui:text(picked.Name, "section", group)
	ui:text(`{count(#list, "piece", "pieces")} of {count(different, "kind", "kinds")}, {triangles} triangles`, "dim", group)
	local kind = picked:GetAttribute("Kind")
	if kind then
		button("Another layout", true, function()
			fill({ again(picked, { seed = dice() }) }, "another layout")
		end, group)
		ui:text(`A new layout replaces the furniture in this room, also what you moved.{if own > 0 then ` The {count(own, "piece", "pieces")} you added stay.` else ""}`, "dim", group)
	end
	local one = Selection:Get()[1]
	while one and one ~= workspace and not one:GetAttribute("Piece") do
		one = one.Parent
	end
	if one and one ~= workspace and one:IsDescendantOf(picked) then
		button(`Take away: {one.Name}`, false, function()
			take(one, "Gone. Undo brings it back.")
		end, group)
	end
	button("Empty this room", false, function()
		take(picked, "Empty. Undo brings the furniture back.")
	end, group)
	if kind then
		ui:text("What the room is", "dim", group)
		local kinds = {}
		for _, e in L.entries(Layout.ROOMS) do
			table.insert(kinds, { e[1], e[2].name })
		end
		table.sort(kinds, function(a, b)
			return a[2] < b[2]
		end)
		ui:choice(kinds, kind, function(new)
			if not busy() and new ~= kind then
				fill({ again(picked, { kind = new }) }, "another kind of room")
			end
		end, group, 2)
	end
end

function redraw()
	if page then
		ui:remove(page)
	end
	page = ui:group()
	ui:text("1. Furnish", "section", page)
	ui:slider("How full", 0, 1, 0.05, full, function(v)
		return `{math.round(v * 100)}%`
	end, function(v)
		full = v
	end, page)
	button("Furnish the room I'm looking at", true, function()
		local want, why = there()
		if not want then
			say(why)
			return
		end
		want.seed, want.full = dice(), full
		fill({ want }, "furnish a room")
	end, page)
	if type(asking) == "table" then
		local list, names = asking, {}
		for i, o in list do
			names[i] = `{o.name}: {Layout.ROOMS[o.kind].name}`
		end
		ui:text(`{count(#list, "room", "rooms")} would be furnished:\n{table.concat(names, "\n")}`, "dim", page)
		button("Yes, furnish them", true, function()
			asking = nil
			for _, want in list do
				want.seed, want.full = dice(), full
			end
			fill(list, "furnish the empty rooms")
		end, page)
		button("No", false, function()
			asking = nil
			redraw()
		end, page)
	else
		button("Every open building that is empty", false, function()
			local list = {}
			for _, o in open() do
				if not furnished(o.frame.Position) and o.name ~= "Battlemaster" then -- his pavilion has its own things and no walls
					table.insert(list, { name = o.name, kind = Layout.kindFor(o.name), spot = o.frame.Position, look = o.frame.LookVector, building = o.building })
				end
			end
			asking = if #list > 0 then list else nil
			redraw()
			say(if #list > 0 then "Look at the list, then press Yes." else "No empty rooms. They come from the open buildings of Town Studio.")
		end, page)
		ui:text("In the towns made with Town Studio.", "dim", page)
	end
	ui:text("2. Change a room", "section", page)
	if picked then
		card(page)
	else
		ui:text("Click a piece of furniture to change its room.", "dim", page)
	end
	ui:text("3. Add one piece", "section", page)
	ui:choice(PLACES, place, function(new)
		place = new
		chosen = Pieces.list({ new })[1][1]
		goods = Pieces.P[chosen].goods
		redraw()
	end, page, 2)
	ui:text("Piece", "dim", page)
	ui:choice(Pieces.list(if place == "middle" then { "middle", "counter", "rows" } else { place }), chosen, function(new)
		chosen, goods = new, Pieces.P[new].goods
		redraw()
	end, page, 2)
	local choices = Pieces.goodsFor(chosen)
	if #choices > 0 then
		ui:text("With", "dim", page)
		ui:choice(choices, goods, function(new)
			goods = new
		end, page, 2)
	end
	button("Put it where I'm looking", true, add, page)
	ui:text("4. Keep", "section", page)
	local list = previews()
	if #list == 0 then
		ui:text(if #rooms() > 0 then "Everything is kept, and saved when you save the place." else "Nothing is furnished yet.", "dim", page)
	elseif asking == "keep" then
		local n = missing(list)
		ask("keep", if n == 0 then "Everything is uploaded already. Keep the furniture as it stands?" else `This uploads {count(n, "file", "files")} (the shape of each kind of piece, and one picture for all) to {if game.CreatorType == Enum.CreatorType.Group and game.CreatorId > 0 then "the group that owns this place" else "your Roblox account"}. Uploads can't be undone. Do it?`, if n == 0 then "Yes, keep it" else "Yes, upload and keep", function()
			keep(list)
		end, page)
	else
		button(`Upload and keep {count(#list, "piece", "pieces")}`, false, function()
			asking = "keep"
			redraw()
		end, page)
	end
end

bar = ui:progress(function()
	if job then
		job.cancelled = true
	end
end)
status = ui:text("Look at a room, then press Furnish.")

Selection.SelectionChanged:Connect(function()
	if job then
		return
	end
	local item = Selection:Get()[1]
	for _, model in rooms() do
		if item and (item == model or item:IsDescendantOf(model)) then
			picked = model
			full = model:GetAttribute("Full") or full
			redraw()
			return
		end
	end
end)
local function undone()
	if not job then
		if picked and not picked:IsDescendantOf(workspace) then
			picked = nil
		end
		asking = nil
		redraw()
	end
end
ChangeHistoryService.OnUndo:Connect(undone)
ChangeHistoryService.OnRedo:Connect(undone)
plugin.Unloading:Connect(function()
	ui.changed:Disconnect()
	if job then
		job.cancelled = true
	end
end)
redraw()
