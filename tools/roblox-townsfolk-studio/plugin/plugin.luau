--[[
	Roblox Townsfolk Studio plugin: makes people for your town, stands them where they belong and gives them idle movements and lines.
	The generator is translated from ../index.html by build.mjs, so both draw the same person for the same code. Built into TownsfolkStudio.rbxmx; edit this file, not that one.
]]
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local RunService = game:GetService("RunService")
local Selection = game:GetService("Selection")

if RunService:IsRunning() then
	return -- people are made in Edit mode only
end

local Core = script:WaitForChild("Core") -- shared with the Wildbound plugins
local Ui, Record, Source, ChangeLog, Data = require(Core.Ui), require(Core.Record), require(Core.Source), require(Core.ChangeLog), require(Core.Data)
local WILDBOUND = require(Core.Place)()
local Folk = require(script:WaitForChild("Folk"))
local Upload = require(script.Upload)
local MOVES = require(script.Moves) :: string
local S, L = Folk.S, Folk.L
local NAME, HOME = "Townsfolk Studio", "Townsfolk" -- HOME: the folder in Workspace with all people and their script
local MOVER = 1 -- raise this when Moves.luau changes, so that places get the new one

local uploads = plugin:GetSetting("folkUploads")
uploads = if type(uploads) == "table" then uploads else {}
local ui = Ui.new(plugin, "TownsfolkStudio", NAME, "Makes people for your town, stands them in its buildings and gives them things to do and say.")
local page, status, bar, redraw = nil, nil, nil, nil
local picked, job, asking = nil, nil, nil -- the chosen person; the work going on; the question that waits for a yes
local part = "fit" -- what the panel shows the choices of
local shops -- { { vendor id, name } } in Wildbound

local PARTS = { { "job", "Job" }, { "build", "Build" }, { "fit", "Outfit" }, { "dye", "Clothes colour" }, { "over", "Over it" }, { "neck", "Neck" }, { "hat", "Hat" }, { "hold", "Holding" }, { "hair", "Hair" }, { "tint", "Hair colour" }, { "beard", "Beard" }, { "face", "Face" }, { "eyes", "Eyes" }, { "skin", "Skin" } }
local COLOURS = { dye = S.DYES, tint = S.HAIRS, eyes = S.EYES, skin = S.SKINS }

---------------------------------------------------------------- Small things

local function say(text: string)
	status.Text = text
end
local function remember()
	pcall(plugin.SetSetting, plugin, "folkUploads", uploads)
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
	L.rest = rest
	task.spawn(function()
		local ok, result = pcall(run, stage, rest)
		L.rest, job = nil, nil
		bar.hide()
		redraw()
		say(if ok then result elseif result == "cancelled" then "Cancelled. The place was not changed." else `The place was not changed. {result}`)
	end)
end
local function record(label, change)
	local ok, why = Record(`Townsfolk Studio: {label}`, change)
	if not ok then
		error(why, 0)
	end
end

---------------------------------------------------------------- People in the place

-- The folder with everybody, and the script that makes them move
local function home(): Folder
	local folder = workspace:FindFirstChild(HOME)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name, folder.Parent = HOME, workspace
	end
	local mover = folder:FindFirstChild("Moves")
	if not mover then
		mover = Instance.new("Script")
		mover.Name, mover.RunContext, mover.Source, mover.Parent = "Moves", Enum.RunContext.Client, MOVES, folder
	elseif mover:GetAttribute("Version") ~= MOVER then
		mover.Source = MOVES
	end
	mover:SetAttribute("Version", MOVER)
	return folder
end

-- Makes people and puts them in the place in one undo step. list: { { who, frame, more, old?, scale? } }
local function put(list, keep, label, words)
	work(function(stage, rest)
		local new = {}
		for i, p in list do
			stage(if keep then `Uploading {p.more.name}` else `Making {p.more.name}`, (i - 1) / #list)
			local model = Folk.make(p.who, p.frame, p.more, keep, uploads, remember, rest)
			if p.scale and math.abs(p.scale - 1) > 0.001 then
				model:ScaleTo(p.scale)
			end
			new[i] = model
		end
		record(label, function()
			local folder = home()
			for i, p in list do
				if p.old then
					p.old.Parent = nil -- not Destroy, so that Undo can bring them back
				end
				new[i].Parent = folder
			end
		end)
		if #new == 1 then
			picked = new[1]
			Selection:Set({ picked })
		end
		return words
	end)
end

local function person(who, frame, desk)
	return { who = who, frame = frame, more = { name = S.nameFor(who.seed), lines = table.concat(S.JOBS[who.job].lines, "\n"), desk = desk } }
end
local function again(model, who): any -- the same person to be made anew, perhaps looking different
	local old, more = Folk.about(model)
	return { who = who or old, frame = model:GetPivot(), more = more, old = model, scale = model:GetScale() }
end
local PREVIEW = "This is a preview, and it isn't saved with the place until you press Upload and keep."

local function change(key, value)
	local who = Folk.about(picked)
	if key == "job" then
		local p = person(if value == who.job then Folk.someone(value) else S.someone(value, who.seed), picked:GetPivot(), picked:GetAttribute("Desk"))
		p.old, p.scale, p.more.shop = picked, picked:GetScale(), picked:GetAttribute("Shop")
		if value ~= who.job then
			p.more.name = picked:GetAttribute("FolkName")
		end
		put({ p }, false, "another job", PREVIEW)
		return
	end
	who[key] = value
	put({ again(picked, who) }, false, "change a person", PREVIEW)
end

-- On the ground in the middle of the view, looking at you
local function ahead(): CFrame?
	local camera = workspace.CurrentCamera.CFrame
	local hit = workspace:Raycast(camera.Position, camera.LookVector * 2000)
	if not hit then
		return nil
	end
	local at, back = Folk.floor(hit.Position), camera.Position - hit.Position
	local way = Vector3.new(back.X, 0, back.Z)
	return CFrame.lookAt(at, at + if way.Magnitude > 0.1 then way.Unit else Vector3.new(0, 0, 1))
end

local function previews(): { Model }
	local out = {}
	for _, model in Folk.all() do
		if not model:GetAttribute("Kept") and Folk.about(model) then
			table.insert(out, model)
		end
	end
	return out
end
local function missing(list): number
	local keys = {}
	for _, model in list do
		for _, key in Folk.keys((Folk.about(model))) do
			table.insert(keys, key)
		end
	end
	return Upload.missing(keys, uploads)
end

---------------------------------------------------------------- Shops in Wildbound

local OLD = 'local AT = require(script.Parent.World).spot("GeneralStore"'
local LINK = [[-- townsfolk who keep a shop (made with Townsfolk Studio): their Shop attribute is the vendor's id
for _, folk in ipairs(game:GetService("CollectionService"):GetTagged("Townsfolk")) do
	local vendor = Vendors[folk:GetAttribute("Shop") or ""]
	local stand = folk:FindFirstChild("Stand")
	if vendor and stand then
		if stand:FindFirstChild("Talk") then
			stand.Talk:Destroy()
		end
		open(folk:GetAttribute("Shop"), vendor.name, stand)
	end
end

]]
local function vendorScript()
	return game:GetService("ServerScriptService"):FindFirstChild("VendorServer")
end
local function linked(): boolean
	local target = vendorScript()
	return target ~= nil and string.find(target.Source, "Shop attribute is the vendor's id", 1, true) ~= nil
end
local function link()
	local target = vendorScript()
	if not target then
		say("ServerScriptService.VendorServer isn't there. Nothing was changed.")
		return
	end
	local ok, why = Source.replace(target, OLD, LINK .. OLD, { plugin = NAME, what = "Townsfolk with a Shop open that vendor's shop" })
	redraw()
	say(if ok then "Linked. Press Copy summary for Claude below, so your main account has it too." else `Nothing was changed. {why}`)
end
local function readShops(): { any }
	local ok, vendors = pcall(Data, "GameCore.Data.Vendors")
	local out = {}
	for id, v in if ok and type(vendors) == "table" then vendors else {} do
		if type(v) == "table" and v.stock then
			table.insert(out, { id, v.name or id })
		end
	end
	table.sort(out, function(a, b)
		return a[2] < b[2]
	end)
	table.insert(out, 1, { "", "No shop" })
	return out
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

local function card(group)
	local who, more = Folk.about(picked)
	if not who then
		ui:text("This person's code is damaged, so they can't be changed.", "dim", group)
		return
	end
	ui:text(`{more.name} the {S.JOBS[who.job].name}`, "section", group)
	button("Someone else for this job", false, function()
		change("job", who.job)
	end, group)
	ui:choice(PARTS, part, function(key)
		part = key
		redraw()
	end, group, 3)
	local options, colours = {}, COLOURS[part]
	if colours then
		for i, c in colours do
			options[i] = { i - 1, tostring(i), Color3.fromHex(if type(c) == "table" then c[1] else c) }
		end
	elseif part == "face" then
		for i = 1, S.MANY.face do
			options[i] = { i - 1, tostring(i) }
		end
	else
		for i, e in L.entries(if part == "job" then S.JOBS else S.LISTS[part]) do
			local v = e[2]
			options[i] = { e[1], if type(v) == "table" then v.name or v[1] else v }
		end
	end
	ui:text("Choices", "dim", group)
	ui:choice(options, who[part], function(value)
		if not busy() and value ~= who[part] then
			change(part, value)
		end
	end, group, if colours or part == "face" then 4 else 2)
	local model = picked
	local function set(label, values) -- small changes that need no new meshes
		if busy() then
			return
		end
		local ok, why = Record(`Townsfolk Studio: {label}`, function()
			for name, value in values do
				model:SetAttribute(name, value)
			end
			local now = select(2, Folk.about(model))
			model.Name = `{now.name} the {S.JOBS[who.job].name}`
			local prompt = model.Stand:FindFirstChild("Talk")
			if now.desk and prompt then
				prompt.Parent = nil
			elseif not now.desk then
				Folk.prompt(model.Stand, now.name)
			end
		end)
		redraw()
		say(if ok then "Changed." else why)
	end
	ui:field("Name", more.name, function(text)
		if string.match(text, "%S") then
			set("name", { FolkName = string.sub(text, 1, 40) })
		end
	end, group)
	ui:field("What they say, one after the other. Put | between lines.", string.gsub(more.lines, "\n", " | "), function(text)
		set("lines", { Lines = (string.gsub(string.gsub(text, "%s*|%s*", "\n"), "^%s+", "")) })
	end, group)
	ui:choice({ { false, "Players talk to them" }, { true, "Stands at a desk" } }, more.desk, function(desk)
		set("desk", { Desk = desk })
	end, group, 1)
	ui:text(if more.desk then "No prompt of their own: they speak when the desk near them is used." else "They have a Talk prompt.", "dim", group)
	if WILDBOUND then
		shops = shops or readShops()
		ui:text("Shop they keep", "dim", group)
		ui:choice(shops, more.shop or "", function(id)
			set("shop", { Shop = id }) -- "" is no shop
		end, group, 2)
		if more.shop and more.shop ~= "" and not linked() then
			ui:text("Their shop opens once you press Link shops, further down.", "dim", group)
		end
	end
	ui:field("Code (copy it to make the same person again)", Folk.code(who), function(text)
		local new = Folk.read(text)
		if not new then
			redraw()
			say("That code isn't complete. Copy it again.")
		elseif not busy() then
			put({ again(model, new) }, false, "use a code", PREVIEW)
		end
	end, group)
	button("Remove this person", false, function()
		local ok, why = Record("Townsfolk Studio: remove a person", function()
			model.Parent = nil
		end)
		picked = if ok then nil else picked
		redraw()
		say(if ok then "Gone. Undo brings them back." else why)
	end, group)
end

function redraw()
	if page then
		ui:remove(page)
	end
	page = ui:group()
	ui:text("1. Put people in", "section", page)
	button("Add someone where I'm looking", true, function()
		local frame = ahead()
		if not frame then
			say("Look at the ground where they should stand, then press this again.")
			return
		end
		local jobs = L.entries(S.JOBS)
		put({ person(Folk.someone(jobs[math.random(#jobs)][1]), frame, false) }, false, "add a person", `{PREVIEW} Move them with Studio's own tools.`)
	end, page)
	if type(asking) == "table" then
		local places, names = asking, {}
		for i, p in places do
			names[i] = `{p.name}: {S.JOBS[p.job].name}`
		end
		ui:text(`{#places} {if #places == 1 then "person" else "people"} would come:\n{table.concat(names, "\n")}`, "dim", page)
		button("Yes, put them there", true, function()
			asking = nil
			local list = {}
			for i, p in places do
				list[i] = person(Folk.someone(p.job), p.frame, p.desk)
			end
			put(list, false, "fill the empty places", `{#list} {if #list == 1 then "person" else "people"} came. {PREVIEW}`)
		end, page)
		button("No", false, function()
			asking = nil
			redraw()
		end, page)
	else
		button("Someone for every empty place", false, function()
			work(function(_, rest)
				local places = Folk.places(WILDBOUND, rest)
				if #places == 0 then
					return if WILDBOUND then "Every open building, desk and stall has somebody already." else "No empty places. They come from the open buildings of Town Studio."
				end
				asking = places
				return "Look at the list, then press Yes."
			end)
		end, page)
		ui:text(if WILDBOUND then "Open buildings made with Town Studio, the desks in town and the outposts' stalls." else "In the open buildings made with Town Studio.", "dim", page)
	end
	ui:text("2. Change someone", "section", page)
	if picked then
		card(page)
	else
		ui:text("Click a person in the place to change them.", "dim", page)
	end
	ui:text("3. Keep", "section", page)
	local list = previews()
	if #list == 0 then
		ui:text(if #Folk.all() > 0 then "Everybody is kept, and saved when you save the place." else "Nobody is here yet.", "dim", page)
	else
		local n = missing(list)
		if not ask("keep", if n == 0 then "Everything is uploaded already. Keep them as they stand?" else `This uploads {n} {if n == 1 then "file" else "files"} (four shapes for each person, and one picture for all) to {if game.CreatorType == Enum.CreatorType.Group and game.CreatorId > 0 then "the group that owns this place" else "your Roblox account"}. Uploads can't be undone. Do it?`, if n == 0 then "Yes, keep them" else "Yes, upload and keep", function()
			local all = {}
			for i, model in list do
				all[i] = again(model)
			end
			put(all, true, "keep", "Kept: they are saved when you save the place.")
		end, page) then
			button(`Upload and keep {if #list == 1 then "1 person" else `{#list} people`}`, false, function()
				asking = "keep"
				redraw()
			end, page)
		end
	end
	if WILDBOUND then
		ui:text("4. Shops", "section", page)
		if linked() then
			ui:text("Linked: people who keep a shop open it when you play.", "dim", page)
		elseif not ask("link", "This adds 12 lines to ServerScriptService.VendorServer, so that people who keep a shop open it. Nothing else in the script changes. Do it?", "Yes, add them", link, page) then
			button("Link shops", false, function()
				asking = "link"
				redraw()
			end, page)
		end
		ui:summary(ChangeLog.summary, page)
	end
end

bar = ui:progress(function()
	if job then
		job.cancelled = true
	end
end)
status = ui:text("Add someone, or fill the empty places.")

Selection.SelectionChanged:Connect(function()
	if job then
		return
	end
	local model = Folk.of(Selection:Get()[1])
	if model and model ~= picked then
		picked = model
		redraw()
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
