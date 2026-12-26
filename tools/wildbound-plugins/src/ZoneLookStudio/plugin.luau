--[[
	Zone Look Studio: shows each zone's real sky, light, fog and colours while you edit, and tunes them.
	Built into ZoneLookStudio.rbxmx by build.mjs; edit the files in src, not that one.
]]
local RunService = game:GetService("RunService")
if RunService:IsRunning() then
	return
end
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local Core = script:WaitForChild("Core")
local ChangeLog, Data, Literal, Place, Source, Ui = require(Core.ChangeLog), require(Core.Data), require(Core.Literal), require(Core.Place), require(Core.Source), require(Core.Ui)
local Fields, Look, Preview = require(script.Fields), require(script.Look), require(script.Preview)

local NAME = "Zone Look Studio"
local TIMES = { { 6.1, "Dawn" }, { 14, "Day" }, { 17.6, "Dusk" }, { 0, "Night" } }
local NEON = { meadow = true, fern = true, ruins = true } -- these turn neon with more colour
local PAUSE = 0.1 -- seconds between looks at the camera

local ui = Ui.new(plugin, "ZoneLookStudio", NAME, "It shows each zone's own sky, light, fog and colours while you edit, and lets you tune them.")
local ok, why = Place()
if not ok then
	ui:text(`{why} {NAME} only works in your game's place.`)
	plugin.Unloading:Connect(function()
		ui.changed:Disconnect()
	end)
	return
end

local map, names, ids = nil, {}, {}
local saved, mine = {} :: any, {} :: any -- { ZoneLooks, DayCycle }: as in the files, and with your changes
local pinned, zone, other = nil, "meadow", nil -- nil: follow the camera. zone: the one being tuned. other: the one before it
local hour, part, showSaved = 14, "light", false
local touched = true -- the motes must be made again
local moted = nil
local run = 0

---------------------------------------------------------------- The preview

local result, main, body, tuning, saving, careful, showPlace, showPart, swap
local drawTuning, drawSaving

local function short(id: string): string -- "the Meadowlands" -> "Meadowlands"
	return (string.gsub(names[id], "^the ", ""))
end

local function step()
	local using = if showSaved then saved else mine
	local camera = workspace.CurrentCamera.CFrame
	local shares = if pinned then { [pinned] = 1 } else Look.near(map, camera.Position.X, camera.Position.Z) or { [zone] = 1 }
	local now = Look.main(shares)
	if now ~= zone then
		zone = now
		drawTuning()
	end
	Preview.show({ Lighting = { ClockTime = hour % 24 } }) -- first: the sun's height counts
	Preview.show(Look.at(using.ZoneLooks, using.DayCycle, shares, hour % 24, game:GetService("Lighting"):GetSunDirection().Y))
	local here = pinned or map.zoneAt(camera.Position.X, camera.Position.Z)
	if touched or here ~= moted then
		touched, moted = false, here
		local drift = here and using.ZoneLooks.zones[here].drift
		Preview.motes(drift and drift.motes)
	end
	Preview.drift(camera, Look.dark(using.DayCycle, hour % 24))
end

local function stop(words: string?)
	if Preview.on then
		Preview.stop()
		result.Text = words or "The preview is off. Everything is back as it was."
	end
	main.Text, body.Visible = "Start the preview", false
end

local function start()
	if not RunService:IsEdit() then
		result.Text = "Stop the game first. This only works while editing."
		return
	end
	Preview.start()
	touched = true
	main.Text, body.Visible = "Put everything back", true
	result.Text = "The preview is on. Press Put everything back before you save or publish."
	run += 1
	local this = run
	task.spawn(function()
		while Preview.on and this == run do -- (a new start ends an older loop)
			local fine, problem = pcall(step)
			if not fine then
				stop(`The preview stopped and everything is back as it was. {problem}`)
				return
			end
			task.wait(PAUSE)
		end
	end)
end

---------------------------------------------------------------- Changes

-- Every value that differs from the files: { file, path, words, old, new }
local function changes(): { any }
	local out = {}
	local function compare(list, title)
		for _, f in list do
			local old, new = Fields.get(saved[f.file], f.path), Fields.get(mine[f.file], f.path)
			if not Fields.same(old, new) then
				table.insert(out, { file = f.file, path = f.path, old = old, new = new, words = `{title}: {if f.heading then f.heading .. ", " else ""}{f.words}` })
			end
		end
	end
	for _, id in ids do
		for _, each in Fields.PARTS do
			if each[1] == "bloom" and saved.ZoneLooks.zones[id].bloom == nil then
				local new = mine.ZoneLooks.zones[id].bloom
				if new then -- a whole new line, not three values
					table.insert(out, { file = "ZoneLooks", path = { "zones", id, "bloom" }, new = new, words = `{short(id)}: its own glow` })
				end
			elseif each[1] ~= "time" then
				compare(Fields.list(each[1], saved.ZoneLooks, saved.DayCycle, id), short(id))
			end
		end
	end
	for _, time in { "dawn", "dusk", "night" } do
		local list, heading = Fields.list("time", saved.ZoneLooks, saved.DayCycle, "meadow", time), nil
		for _, f in list do
			heading = f.heading or heading
			f.heading = heading
		end
		compare(list, `Every zone at {time}`)
	end
	return out
end

local function read() -- both files, fresh
	saved, mine = {}, {}
	for _, file in { "ZoneLooks", "DayCycle" } do
		saved[file], mine[file] = Data(`GameCore.Data.{file}`), Data(`GameCore.Data.{file}`)
	end
	touched = true
end

local last = {} -- what the last save wrote: { target, old, new }
local function save()
	local groups, order = {}, {} -- one entry in the change log for each zone or time of day
	for _, change in changes() do
		local key = `{change.file} {change.path[2]}`
		if not groups[key] then
			groups[key] = {}
			table.insert(order, key)
		end
		table.insert(groups[key], change)
	end
	local Editor, done, count = game:GetService("ScriptEditorService"), {}, 0
	for _, key in order do
		local group = groups[key]
		local file = group[1].file
		local target = game:GetService("ReplicatedStorage").GameCore.Data[file]
		local fine, problem = pcall(function()
			local text = Editor:GetEditorSource(target)
			local new, what = text, {}
			for _, change in group do
				if not Fields.says((Literal.find(text, Fields.HEAD[file], change.path)), change.old) then
					error(`{file} has been changed since this panel read it. Press Forget my changes to read it again.`, 0)
				end
				new = Literal.put(new, Fields.HEAD[file], change.path, Fields.text(change.new))
				table.insert(what, `{change.words} = {Fields.text(change.new)}`)
			end
			-- the lines that differ, as one piece that is in the file only once
			local a, b = string.split(text, "\n"), string.split(new, "\n")
			local from, to = 1, #a
			while a[from] == b[from] do
				from += 1
			end
			while a[to] == b[to] do
				to -= 1
			end
			local old = table.concat(a, "\n", from, to)
			while from > 1 and string.find(text, old, (string.find(text, old, 1, true) :: number) + 1, true) do
				from -= 1
				old = table.concat(a, "\n", from, to)
			end
			local put = table.concat(b, "\n", from, to)
			local good, reason = Source.replace(target, old, put, { plugin = NAME, what = table.concat(what, "; ") })
			if not good then
				error(reason, 0)
			end
			table.insert(done, { target = target, old = put, new = old })
			for _, change in group do
				Fields.set(saved[file], change.path, if type(change.new) == "table" then table.clone(change.new) else change.new)
			end
			count += #group
		end)
		if not fine then
			result.Text = `{if count > 0 then `Saved {count} changes, then stopped.` else "Nothing was saved."} {problem}`
			last = if #done > 0 then done else last
			drawSaving()
			return
		end
	end
	last = done
	result.Text = `Saved {count} change{if count == 1 then "" else "s"} into the game's data. Now press Copy summary for Claude.`
	drawSaving()
end

local function takeBack()
	for i = #last, 1, -1 do
		local good, reason = Source.replace(last[i].target, last[i].old, last[i].new, { plugin = NAME, what = "Took the last save back" })
		if not good then
			result.Text = `Couldn't take the last save back. {reason}`
			return
		end
		table.remove(last, i)
	end
	local fine, problem = pcall(read)
	result.Text = if fine then "The last save is taken back." else problem
	drawTuning()
end

---------------------------------------------------------------- Panel

local function warn()
	local now, was = mine.ZoneLooks.zones[zone], saved.ZoneLooks.zones[zone]
	local list = {}
	if now.air.Density < was.air.Density - 1e-6 or now.air.StartDistance > was.air.StartDistance then
		table.insert(list, "Thinner fog can show where scenery stops loading, 768 studs away.")
	end
	if NEON[zone] and now.grade.Saturation > was.grade.Saturation then
		table.insert(list, `{short(zone)} turns neon easily with more colour.`)
	end
	for n, mote in now.drift and now.drift.motes or {} do
		if (mote.glow or 0) > (was.drift.motes[n].glow or 0) then
			table.insert(list, "Glowing motes turn white on a pale sky.")
			break
		end
	end
	careful.Text, careful.Visible = table.concat(list, " "), #list > 0
end

local pending = false
local function changed()
	touched = true
	warn()
	if not pending then -- the list is drawn once, however fast a slider moves
		pending = true
		task.spawn(function()
			task.wait(0.3)
			pending = false
			drawSaving()
		end)
	end
end

local function control(f: any)
	if f.heading then
		ui:text(f.heading, nil, tuning)
	end
	local value = Fields.get(mine[f.file], f.path)
	if value == nil then
		value = if f.path[3] == "bloom" then mine.ZoneLooks.bloom[f.path[4]] else f.unset
	end
	local function set(new)
		if f.path[3] == "bloom" and not mine.ZoneLooks.zones[zone].bloom then
			mine.ZoneLooks.zones[zone].bloom = table.clone(mine.ZoneLooks.bloom)
		end
		Fields.set(mine[f.file], f.path, new)
		changed()
	end
	if f.colour then
		ui:colourField(f.words, value, set, tuning)
	else
		ui:slider(f.words, math.min(f.low, value), math.max(f.high, value), f.step, value, function(v)
			return Fields.text(v)
		end, function(v)
			if math.abs(v - value) > f.step * 0.49 then -- (a new slider reports its own value first)
				value = tonumber(Fields.text(v)) :: number
				set(value)
			end
		end, tuning)
	end
end

drawTuning = function()
	if tuning then
		ui:remove(tuning)
	end
	tuning = ui:group(ui.tuningHolder)
	swap.Visible = other ~= nil and other ~= zone
	swap.Text = if other then `Swap with {short(other)}` else ""
	if part == "time" then
		local mix = saved.DayCycle.mix(hour % 24)
		local time, most = nil, 0
		for id, share in mix do
			if share > most then
				time, most = id, share
			end
		end
		if time then
			ui:text(`What {time} does, in every zone`, "section", tuning)
			for _, f in Fields.list("time", mine.ZoneLooks, mine.DayCycle, zone, time) do
				control(f)
			end
		else
			ui:text("By day a zone shows its own numbers. Press Dawn, Dusk or Night to tune those.", "dim", tuning)
		end
	else
		ui:text(short(zone), "section", tuning)
		local list = Fields.list(part, mine.ZoneLooks, mine.DayCycle, zone)
		if part == "bloom" and not mine.ZoneLooks.zones[zone].bloom then
			ui:text("It has the usual glow. Moving a slider gives it its own.", "dim", tuning)
		elseif #list == 0 then
			ui:text("Its air is still.", "dim", tuning)
		end
		for _, f in list do
			control(f)
		end
	end
	warn()
	drawSaving()
end

drawSaving = function()
	if saving then
		ui:remove(saving)
	end
	saving = ui:group(ui.savingHolder)
	local list = changes()
	if #list > 0 then
		ui:button(if showSaved then "Showing: as saved" else "Showing: with my changes", false, function()
			showSaved, touched = not showSaved, true
			drawSaving()
		end, saving)
		for i = 1, math.min(#list, 12) do
			local c = list[i]
			ui:text(`{c.words}: {if c.old == nil then "not set" else Fields.text(c.old)} to {Fields.text(c.new)}`, "dim", saving)
		end
		if #list > 12 then
			ui:text(`And {#list - 12} more.`, "dim", saving)
		end
		ui:button(`Save {#list} change{if #list == 1 then "" else "s"}`, true, save, saving)
		ui:button("Forget my changes", false, function()
			local fine, problem = pcall(read)
			showSaved = false
			result.Text = if fine then "Your changes are gone. These are the game's own numbers." else problem
			drawTuning()
		end, saving)
	else
		showSaved = false
		ui:text("No changes yet.", "dim", saving)
	end
	if #last > 0 then
		ui:button("Take the last save back", false, takeBack, saving)
	end
end

local function setPlace(id: string?)
	if id and id ~= zone then
		other, zone = zone, id
	end
	pinned = id
	showPlace(id or "follow")
	drawTuning()
end
local function setHour(new: number)
	hour = new
	if part == "time" then
		drawTuning()
	end
end

local function build()
	map = Data("GameCore.Data.Mainland")
	for _, each in Data("GameCore.Data.WildZones") do
		names[each.id] = each.name
		table.insert(ids, each.id)
	end
	read()

	ui:text("Where", "section", body)
	local places = { { "follow", "Follow me" } }
	for _, id in ids do
		table.insert(places, { id, short(id) })
	end
	showPlace = ui:choice(places, "follow", function(id)
		setPlace(if id == "follow" then nil else id)
	end, body, 2)
	swap = ui:button("", false, function()
		setPlace(other)
	end, body)

	ui:text("Time", "section", body)
	local clock = ui:group(body)
	local slider
	local function drawClock()
		if slider then
			ui:remove(slider)
		end
		slider = ui:group(clock)
		local ready = false
		ui:slider("Hour", 0, 24, 0.1, hour, function(v)
			return string.format("%d:%02d", math.floor(v + 0.001) % 24, math.round(v * 60) % 60)
		end, function(v)
			if ready then
				setHour(v)
			end
		end, slider)
		ready = true
	end
	ui:choice(TIMES, nil, function(new)
		setHour(new)
		drawClock()
	end, clock, 4)
	drawClock()

	ui:text("Tune", "section", body)
	showPart = ui:choice(Fields.PARTS, part, function(id)
		part = id
		drawTuning()
	end, body, 2)
	careful = ui:text("", nil, body)
	ui.tuningHolder = ui:group(body)
	ui:text("Your changes", "section", body)
	ui.savingHolder = ui:group(body)
	drawTuning()
	ui:summary(ChangeLog.summary, body)
end

result = ui:text("Start the preview, then fly round. Nothing in your place is changed for good.")
main = ui:button("Start the preview", true, function()
	if Preview.on then
		stop()
		return
	end
	local fine, problem = pcall(function()
		if not map then
			build()
		elseif #changes() == 0 then
			read() -- the files may have changed
			drawTuning()
		end
	end)
	if not fine then
		result.Text = `Couldn't read the game's looks. {problem}`
		return
	end
	start()
end)
body = ui:group()
body.Visible = false

if Preview.left() then
	ui.widget.Enabled = true
	result.Text = "This place was saved while a preview was on. Press the button below to put the light back, then save again."
	local rescue
	rescue = ui:button("Put the light back", true, function()
		Preview.rescue()
		ui:remove(rescue)
		main.Visible = true
		result.Text = "The light is back as it was. Save your place again."
	end)
	main.Visible = false
end

ui.widget:GetPropertyChangedSignal("Enabled"):Connect(function()
	if not ui.widget.Enabled then
		stop()
	end
end)
local function undone()
	task.spawn(function()
		task.wait()
		Preview.settle()
	end)
end
ChangeHistoryService.OnUndo:Connect(undone)
ChangeHistoryService.OnRedo:Connect(undone)
plugin.Unloading:Connect(function()
	Preview.stop()
	ui.changed:Disconnect()
end)
