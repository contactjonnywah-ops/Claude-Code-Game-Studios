--[[
	Sound Desk: listen to every sound in Wildbound, try others and choose.
	Built into SoundDesk.rbxmx by build.mjs; edit the files in src, not that one.
]]
local RunService = game:GetService("RunService")
if RunService:IsRunning() then
	return
end
local ContentProvider = game:GetService("ContentProvider")
local Selection = game:GetService("Selection")
local SoundService = game:GetService("SoundService")
local Core = script:WaitForChild("Core")
local ChangeLog, Place, Ui = require(Core.ChangeLog), require(Core.Place), require(Core.Ui)
local Sounds = require(script.Sounds)

local NAME = "Sound Desk"
local ui = Ui.new(plugin, "SoundDesk", NAME, "It plays every sound in the game, and lets you try others and choose.")
local ok, why = Place()
if not ok then
	ui:text(`{why} {NAME} only works in your game's place.`)
	plugin.Unloading:Connect(function()
		ui.changed:Disconnect()
	end)
	return
end

local group, loud = "farm", 1
local playing, about, turn = nil :: Sound?, nil :: any, 0 -- about: the entry it belongs to; turn: counts up with each play and stop, so an old one can tell it is over
local trying = nil :: any -- { key, version, id, heard }
local last = nil :: any -- the last change: { entry, version, was, new }
local notes, labels = {} :: { [string]: string }, {} :: { [string]: any } -- the line under each sound
local holder, result
local draw

---------------------------------------------------------------- Playing

local function tell(key: string, words: string)
	notes[key] = words
	local label = labels[key]
	if label then
		label.Text, label.Visible = words, words ~= ""
	end
end

local function stop()
	turn += 1
	if playing then
		playing:Destroy()
		playing = nil
		if notes[about.key] == "Loading..." then
			tell(about.key, "")
		end
	end
end

-- Did it load? Returns nil, or what is wrong.
local function fetch(sound: Sound): string?
	local status
	ContentProvider:PreloadAsync({ sound }, function(_, how)
		status = how
	end)
	if status == Enum.AssetFetchStatus.Success or not status and sound.IsLoaded then
		return nil
	elseif status == Enum.AssetFetchStatus.TimedOut then
		return "It took too long to load. Try again."
	end
	return "IT DOESN'T LOAD. It may be gone, or its owner may not allow it in your game."
end

-- Plays an id the way the game plays this entry. heard: called once it has loaded.
local function play(entry: any, id: string, words: string, heard: (() -> ())?)
	stop()
	local this = turn
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.PlaybackSpeed = entry.low + (entry.high - entry.low) * math.random()
	sound.Volume = math.clamp(entry.volume * loud, 0, 10)
	sound.Parent = ui.widget -- Studio only plays a Sound while editing if it is inside a plugin's window
	playing, about = sound, entry
	tell(entry.key, "Loading...")
	task.spawn(function()
		local problem = fetch(sound)
		if this ~= turn then
			return
		elseif problem then
			stop()
			tell(entry.key, `{words}: {problem}`)
			return
		end
		if heard then
			heard()
		end
		sound:Play()
		if entry.from then
			sound.TimePosition = entry.from
		end
		local copy = not sound.IsPlaying
		if copy then
			SoundService:PlayLocalSound(sound)
		end
		tell(entry.key, `{words}, {string.format("%.1f", sound.TimeLength)} seconds long.{if copy then " Studio is playing a copy that Stop can't end. If you hear nothing, tell Claude." else ""}`)
		if entry.lasts and not copy then
			task.delay(entry.lasts, function()
				if this == turn then
					stop()
				end
			end)
		end
	end)
end

---------------------------------------------------------------- Changing

local function save(entry: any, version: number, was: string, new: string, words: string)
	stop()
	local done, problem = Sounds.save(entry, version, was, new, NAME)
	if done then
		last = { entry = entry, version = version, was = was, new = new }
		trying = nil
	end
	tell(entry.key, if done then `{words} Now press Copy summary for Claude at the bottom.` else `Nothing was changed. {problem}`)
	draw()
end

local function row(parent: Instance, buttons: { any })
	local across = math.min(#buttons, 3)
	local frame = ui:add("Frame", parent, { Size = UDim2.new(1, 0, 0, math.ceil(#buttons / across) * 38 - 6), BackgroundTransparency = 1 })
	ui:add("UIGridLayout", frame, { CellSize = UDim2.new(1 / across, -6, 0, 32), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	for _, b in buttons do
		ui:button(b[1], b[3] == true, b[2], frame)
	end
end

local function drawTrying(entry: any, box: Instance)
	local versions = #entry.ids > 1
	if versions then
		local options = {}
		for i in entry.ids do
			table.insert(options, { i, `Change {i}` })
		end
		ui:choice(options, trying.version, function(i)
			trying.version = i
			draw()
		end, box, 3)
	end
	ui:text("Paste an asset id or a Creator Store link:", nil, box)
	local field = ui:add("TextBox", box, { Text = if trying.id then trying.id else "", PlaceholderText = "for example 9119668978", Size = UDim2.new(1, 0, 0, 30), TextSize = 16, ClearTextOnFocus = false }, { BackgroundColor3 = "InputFieldBackground", TextColor3 = "MainText" })
	local function take(words: string)
		local id = Sounds.id(words)
		if id and id ~= trying.id then
			trying.id, trying.heard = id, false
			tell(entry.key, "")
			draw()
		elseif not id and string.find(words, "%S") then
			tell(entry.key, "There is no asset id in that. It is a long number.")
		end
	end
	field.FocusLost:Connect(function()
		take(field.Text)
	end)
	ui:text("Or add a sound from Studio's Toolbox, select it in the Explorer, and press this. Delete it from the Explorer afterwards.", "dim", box)
	ui:button("Take the selected sound", false, function()
		local item = Selection:Get()[1]
		if item and item:IsA("Sound") then
			take(item.SoundId)
		else
			tell(entry.key, "Select a Sound in the Explorer first.")
		end
	end, box)
	local was = entry.ids[trying.version]
	if trying.id == was then
		ui:text("That is the one the game uses already.", nil, box)
	elseif trying.id then
		local this = trying
		local buttons = { { "Play the new one", function()
			play(entry, this.id, "The new one", function()
				if trying == this and not this.heard then
					this.heard = true
					draw()
				end
			end)
		end } }
		if was ~= "" then
			table.insert(buttons, 1, { "Play the present one", function()
				play(entry, was, "The present one")
			end })
		end
		row(box, buttons)
		if trying.heard then
			ui:button("Use the new one", true, function()
				save(entry, this.version, was, this.id, "The new one is in the game's script.")
			end, box)
		else
			ui:text("Listen to the new one first. Then you can choose it.", "dim", box)
		end
	end
end

local function drawEntry(entry: any)
	local box = ui:group(holder)
	ui:text(entry.name, "section", box)
	ui:text(entry.when, "dim", box)
	local buttons = {}
	local count = #entry.ids
	local silent = count == 0 or count == 1 and entry.ids[1] == ""
	if silent then
		ui:text(if entry.voice then "No recording yet." else "Silent: the setting is empty.", nil, box)
	else
		table.insert(buttons, { if count > 1 then "Play any" else "Play", function()
			local n = math.random(count)
			play(entry, entry.ids[n], if count > 1 then `Version {n}` else "Playing")
		end })
		table.insert(buttons, { "Stop", function()
			stop()
			tell(entry.key, "")
		end })
	end
	if count > 0 then -- (an empty list of versions stays as it is)
		local open = trying and trying.key == entry.key
		table.insert(buttons, { if open then "Close" elseif silent and entry.voice then "Add a recording" else "Try another", function()
			trying = if open then nil else { key = entry.key, version = 1 }
			tell(entry.key, "")
			draw()
		end })
	end
	if count > 1 then
		for i, id in entry.ids do
			table.insert(buttons, { `Play {i}`, function()
				play(entry, id, `Version {i}`)
			end })
		end
	end
	if #buttons > 0 then
		row(box, buttons)
	end
	local note = notes[entry.key] or ""
	labels[entry.key] = ui:text(note, nil, box)
	labels[entry.key].Visible = note ~= ""
	if last and last.entry.key == entry.key then
		ui:button("Put the old one back", false, function()
			local l = last
			save(entry, l.version, l.new, l.was, "The old one is back.")
			if last ~= l then
				last = nil
				draw()
			end
		end, box)
	end
	if trying and trying.key == entry.key then
		drawTrying(entry, box)
	end
end

draw = function() -- (reads the scripts again each time, so it is never out of date)
	if holder then
		ui:remove(holder)
	end
	holder, labels = ui:group(ui.listHolder), {}
	local list, problems = Sounds.list()
	for _, problem in problems do
		ui:text(problem, nil, holder)
	end
	for _, entry in list do
		if entry.group == group then
			drawEntry(entry)
		end
	end
end

local checking = false
local function check()
	if checking then
		return
	end
	checking = true
	local wrong, left = {}, 1
	local function done()
		left -= 1
		if left == 0 then
			checking = false
			result.Text = if #wrong == 0 then "Every sound loads." else `{#wrong} didn't load:\n{table.concat(wrong, "\n")}`
		end
	end
	result.Text = "Loading every sound..."
	for _, entry in Sounds.list() do
		for i, id in entry.ids do
			if id ~= "" then
				left += 1
				task.spawn(function()
					local sound = Instance.new("Sound")
					sound.SoundId = id
					local problem = fetch(sound)
					sound:Destroy()
					if problem then
						table.insert(wrong, `{entry.name}{if #entry.ids > 1 then `, version {i}` else ""}: {problem}`)
					end
					done()
				end)
			end
		end
	end
	done()
end

---------------------------------------------------------------- Panel

ui:slider("Loudness here", 0, 3, 0.1, loud, function(value)
	return `{math.round(value * 100)}% of the game's`
end, function(value)
	loud = value
	if playing then
		playing.Volume = math.clamp(about.volume * loud, 0, 10)
	end
end)
ui:text("Only for listening. It doesn't change the game.", "dim")
ui:button("Check that every sound loads", false, check)
result = ui:text("")
local options, known = {}, {}
for _, entry in Sounds.list() do
	known[entry.group] = true
end
for _, g in Sounds.GROUPS do
	if known[g[1]] then
		table.insert(options, g)
	end
end
ui:choice(options, group, function(id)
	stop()
	group, trying, notes = id, nil, {}
	draw()
end, nil, 3)
ui.listHolder = ui:group()
ui:summary(ChangeLog.summary)

local function opened()
	if ui.widget.Enabled then
		draw()
	else
		stop()
	end
end
ui.widget:GetPropertyChangedSignal("Enabled"):Connect(opened)
opened()
plugin.Unloading:Connect(function()
	stop()
	ui.changed:Disconnect()
end)
