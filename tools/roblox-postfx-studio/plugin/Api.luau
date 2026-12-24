--!strict
--[[
	PostFX Studio, the commands for Claude. The plugin puts this module in ServerStorage while Studio is open:

		local FX = require(game.ServerStorage.PostFXStudio)
		return FX.help()

	Every command answers with JSON and never throws. Nothing is kept in variables: what counts is in the place, so it does
	not matter which script, plugin or tool calls a command.
]]
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local StarterGui = game:GetService("StarterGui")

local Colour = require(script:WaitForChild("Colour")) :: any
local Data = HttpService:JSONDecode(require(script:WaitForChild("Data")) :: any) -- settings, looks and moments of the browser app
local template = script:WaitForChild("PostFX") -- the game script, with its parts
local Rig = require(template:WaitForChild("Rig")) :: any

local PREVIEW = "PostFXPreview" -- tag on everything that is only there to look at
local HIDDEN = "PostFXHidden" -- attribute on the place's own effects that were on
local OWN = "PostFX own LUT" -- a made LUT, kept in ServerStorage so that it can be changed later
local PLACE = { "ClockTime", "Brightness", "ShadowSoftness", "Ambient", "OutdoorAmbient", "ExposureCompensation" }
local AIR = { "Density", "Haze", "Glare", "Color", "Decay" }
local COLOUR_KEYS = { "lut", "temp", "tint", "bright", "contrast", "saturation", "vibrance", "gamma", "fade", "shoulder", "split" }
local SAMPLES = { skin = "#c98f62", leaf = "#5f8c3f", sky = "#8fb6e0", stone = "#8b8482", red = "#c4452f", black = "#101014", white = "#f4f4f0" }
local MOST_OUTLINES = 60

local fields: { [string]: any } = {} -- key -> { tab, section, label, low, high, step, start }
local order: { string } = {}
local start: { [string]: any } = {}
for _, f in Data.fields do
	fields[f.key] = f
	start[f.key] = f.start
	table.insert(order, f.key)
end
for key, f in { useLut = { kind = "boolean", start = true }, flipLut = { kind = "boolean", start = false }, lutId = { kind = "id", start = 0 } } :: any do
	fields[key] = f
	start[key] = f.start
end

local FX = {}

---------------------------------------------------------------- Small helpers

local function answer(result: { [string]: any }): string
	if result.ok == nil then
		result.ok = true
	end
	return HttpService:JSONEncode(result)
end

local function names(list: { any }): { string }
	local out = {}
	for _, item in list do
		table.insert(out, item.name)
	end
	return out
end

local function distance(a: string, b: string): number -- letters to change to get from a to b
	local row = {}
	for j = 0, #b do
		row[j] = j
	end
	for i = 1, #a do
		local corner = row[0]
		row[0] = i
		for j = 1, #b do
			local best = math.min(row[j] + 1, row[j - 1] + 1, corner + (if a:byte(i) == b:byte(j) then 0 else 1))
			corner, row[j] = row[j], best
		end
	end
	return row[#b]
end

-- The exact name for a loosely typed one, or nil and a message that says what to use
local function match(kind: string, given: any, list: { string }): (string?, string?)
	if type(given) ~= "string" then
		return nil, `{kind} has to be text. Options: {table.concat(list, ", ")}`
	end
	local best, far = nil, math.huge
	for _, name in list do
		if name:lower() == given:lower() then
			return name, nil
		end
		local d = distance(given:lower(), name:lower())
		if d < far then
			best, far = name, d
		end
	end
	if best and far <= math.max(2, #given // 3) then
		return nil, `There is no {kind} "{given}". Did you mean "{best}"?`
	end
	return nil, `There is no {kind} "{given}". Options: {table.concat(list, ", ")}`
end

local function round(v: any): any
	return if type(v) == "number" then math.round(v * 1000) / 1000 else v
end

---------------------------------------------------------------- The project: only what differs from a new Roblox place

local function read(): any -- nil when the place has no look from this plugin
	local host = ReplicatedStorage:FindFirstChild("PostFX")
	local text = host and host:GetAttribute("Project")
	local ok, saved = pcall(function()
		return HttpService:JSONDecode(text)
	end)
	return if ok and type(saved) == "table" then saved else nil
end

local function full(saved: any): any
	local p = table.clone(start)
	for key, value in saved do
		p[key] = value
	end
	p.name = saved.name or "My look"
	p.moments = {}
	for name in Data.moments do
		p.moments[name] = saved.moments and saved.moments[name] or 1
	end
	return p
end

local function small(p: any): any
	local out: any = { name = p.name, moments = {} }
	for key, value in start do
		if p[key] ~= value then
			out[key] = round(p[key])
		end
	end
	for name, k in p.moments do
		if k ~= 1 then
			out.moments[name] = round(k)
		end
	end
	return out
end

-- Puts changes into p. Returns a message when something is wrong; notes collects values that were moved into range.
local function put(p: any, changes: any, notes: { string }): string?
	if type(changes) ~= "table" then
		return "Give a table of settings, such as { bloom = 0.8 }. FX.help() lists them."
	end
	local all = table.clone(order)
	for _, key in { "useLut", "flipLut", "lutId", "moments", "name" } do
		table.insert(all, key)
	end
	for given, value in changes do
		local key, wrong = match("setting", given, all)
		if not key then
			return wrong
		elseif key == "name" then
			if type(value) ~= "string" then
				return "name has to be text."
			end
			p.name = value:sub(1, 40)
		elseif key == "moments" then
			if type(value) ~= "table" then
				return "moments has to be a table, such as { moments = { Hit = 0.6 } }."
			end
			local known = {}
			for name in Data.moments do
				table.insert(known, name)
			end
			for name, k in value do
				local moment, bad = match("moment", name, known)
				if not moment then
					return bad
				elseif type(k) ~= "number" or k ~= k then
					return `The strength of "{moment}" has to be a number from 0 to 1.5.`
				end
				p.moments[moment] = math.clamp(k, 0, 1.5)
			end
		else
			local f = fields[key]
			if f.kind == "boolean" then
				if type(value) ~= "boolean" then
					return `{key} has to be true or false.`
				end
			elseif f.kind == "id" then
				value = tonumber(tostring(value):match("%d+"))
				if not value then
					return `{key} has to be the number of an uploaded picture, or 0.`
				end
			elseif f.kind == "choice" then
				local options = table.clone(f.options)
				if key == "lut" and ServerStorage:FindFirstChild(OWN) then
					table.insert(options, "Your own")
				end
				local exact, bad = match(key, value, options)
				if not exact then
					return bad
				end
				value = exact
			elseif f.kind == "colour" then
				if typeof(value) == "Color3" then
					value = "#" .. value:ToHex()
				end
				if type(value) ~= "string" or not value:match("^#%x%x%x%x%x%x$") then
					return `{key} has to be a colour such as "#ffb46a".`
				end
				value = value:lower()
			else
				if type(value) ~= "number" or value ~= value then
					return `{key} has to be a number from {f.low} to {f.high}.`
				end
				local fitted = math.clamp(value, f.low, f.high)
				if f.step >= 1 then
					fitted = math.round(fitted)
				end
				if fitted ~= value then
					table.insert(notes, `{key}: {round(value)} was changed to {fitted}. It goes from {f.low} to {f.high}.`)
				end
				value = fitted
			end
			p[key] = value
		end
	end
	return nil
end

---------------------------------------------------------------- The preview in Studio

local function capture(host: Instance) -- remembers the place's own light, to put back later
	local before: any = {}
	for _, key in PLACE do
		local value = (Lighting :: any)[key]
		before[key] = if typeof(value) == "Color3" then "#" .. value:ToHex() else value
	end
	local air = Lighting:FindFirstChildOfClass("Atmosphere") :: any
	if air then
		before.air = {}
		for _, key in AIR do
			before.air[key] = if typeof(air[key]) == "Color3" then "#" .. air[key]:ToHex() else air[key]
		end
	end
	host:SetAttribute("Before", HttpService:JSONEncode(before))
	host:SetAttribute("BaseExposure", Lighting.ExposureCompensation) -- the game script adds the look to this
end

local function restore(host: Instance) -- takes the look out of Lighting
	for _, item in CollectionService:GetTagged(PREVIEW) do
		pcall(function() -- a picture made by code keeps its memory until it is destroyed
			(item :: any).ColorLutContent.Object:Destroy()
		end)
		pcall(function()
			(item :: any).Texture.ImageContent.Object:Destroy()
		end)
		item:Destroy()
	end
	for _, parent in { Lighting, workspace.CurrentCamera } :: { Instance } do
		for _, child in parent:GetChildren() do
			if child:GetAttribute(HIDDEN) then
				(child :: any).Enabled = true
				child:SetAttribute(HIDDEN, nil)
			end
		end
	end
	local text = host:GetAttribute("Before")
	if type(text) ~= "string" then
		return
	end
	local before = HttpService:JSONDecode(text)
	local function put_back(item: any, keys: { string }, values: any)
		for _, key in keys do
			local value = values[key]
			item[key] = if type(value) == "string" then Color3.fromHex(value) else value
		end
	end
	put_back(Lighting, PLACE, before)
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air and before.air then
		put_back(air, AIR, before.air)
	elseif air then
		air:Destroy()
	end
	host:SetAttribute("Before", nil)
end

local function ownLut(): buffer?
	local item = ServerStorage:FindFirstChild(OWN)
	return if item and item:IsA("StringValue") then Colour.decode(item.Value) else nil
end

local function plain(p: any): boolean
	for _, key in COLOUR_KEYS do
		if p[key] ~= start[key] then
			return false
		end
	end
	return p.bands < 2
end

local function tagged(): { Instance } -- the nearest objects that get an outline
	local out, eye = {}, workspace.CurrentCamera.CFrame.Position
	for _, item in CollectionService:GetTagged("Outline") do
		if item:IsA("PVInstance") and item:IsDescendantOf(workspace) then
			table.insert(out, { item = item, far = (item:GetPivot().Position - eye).Magnitude })
		end
	end
	table.sort(out, function(a, b)
		return a.far < b.far
	end)
	local near = {}
	for i = 1, math.min(#out, MOST_OUTLINES) do
		near[i] = out[i].item
	end
	return near
end

local function install(): Instance -- the game script in ReplicatedStorage
	local old = ReplicatedStorage:FindFirstChild("PostFX")
	if old and old:GetAttribute("Version") == Data.version then
		return old
	end
	local host = template:Clone()
	host:SetAttribute("Version", Data.version)
	if old then
		for _, key in { "Project", "Before", "BaseExposure" } do
			host:SetAttribute(key, old:GetAttribute(key))
		end
		old:Destroy()
	end
	(host :: any).Enabled = true
	host.Parent = ReplicatedStorage
	return host
end

-- Writes the game script's settings and shows the look in the editor. Returns how the colours are made.
local function show(saved: any): string
	local host = install()
	restore(host)
	local p = full(saved)
	local grade = Colour.grader(p, ownLut())
	local look: any, graded = { moments = {} }, not plain(p)
	for key, value in p do
		look[key] = value
	end
	look.moments = {}
	for name, m in Data.moments do
		look.moments[name] = table.clone(m)
		look.moments[name].strength = p.moments[name]
	end
	look.graded = graded
	look.close = if graded then (Colour.fit(p, ownLut())) else { 0, 0, 0, 1, 1, 1 }
	local lut = if graded then Colour.encode(Colour.bake(grade)) else ""
	host:SetAttribute("Project", HttpService:JSONEncode(saved))
	host:SetAttribute("UseLut", p.useLut)
	host:SetAttribute("FlipLut", p.flipLut)
	host:SetAttribute("LutId", p.lutId);
	(host:FindFirstChild("Lut") :: StringValue).Value = lut;
	((host:FindFirstChild("Look") :: Instance):FindFirstChild("Settings") :: StringValue).Value = HttpService:JSONEncode(look)
	capture(host)
	if script:GetAttribute("Compare") then
		return "off"
	end

	for _, parent in { Lighting, workspace.CurrentCamera } :: { Instance } do
		for _, child in parent:GetChildren() do
			if child:IsA("PostEffect") and child.Enabled then
				child:SetAttribute(HIDDEN, true)
				child.Enabled = false
			end
		end
	end
	local testing = script:GetAttribute("LutTest")
	if testing then -- greens above half turn green, the rest turns magenta
		look.graded = true
		lut = Colour.encode(Colour.bake(function(c)
			return if c[2] > 0.5 then { 0, 1, 0 } else { 1, 0, 1 }
		end))
	end
	local made = Rig.build(look, { lighting = Lighting, screen = StarterGui, lut = lut, useLut = p.useLut or testing, flipLut = p.flipLut, lutId = if testing then 0 else p.lutId })
	local exposure = Lighting.ExposureCompensation + look.exposure
	local moment = script:GetAttribute("Show")
	if moment and look.moments[moment] then
		local m = look.moments[moment]
		made.pose(m, m.strength)
		exposure += m.exposure * m.strength
	end
	Lighting.ExposureCompensation = exposure
	if look.outline and look.inkProps then
		local holder = Instance.new("Folder")
		holder.Name = "PostFX outlines"
		for _, item in tagged() do
			Rig.outline(look, item, holder)
		end
		holder.Parent = workspace
		table.insert(made.items, holder)
	end
	for _, item in made.items do
		item.Archivable = false -- never saved, and not copied into a playtest: the game script makes its own
		item:AddTag(PREVIEW)
	end
	return made.lut
end

---------------------------------------------------------------- Changes, with undo

local function history(): StringValue
	local item = script:FindFirstChild("History")
	if not item then
		item = Instance.new("StringValue")
		item.Name = "History";
		(item :: StringValue).Value = '{"past":[],"next":[],"log":[]}'
		item.Parent = script
	end
	return item :: StringValue
end

local function recorded(title: string, work: () -> ...any): ...any -- one step for Ctrl+Z too, where Studio allows it
	local ok, id = pcall(function()
		return ChangeHistoryService:TryBeginRecording(title)
	end)
	local result = table.pack(pcall(work))
	if ok and id then
		pcall(function()
			ChangeHistoryService:FinishRecording(id, Enum.FinishRecordingOperation.Commit)
		end)
	end
	if not result[1] then
		error(result[2], 0)
	end
	return table.unpack(result, 2, result.n)
end

local function difference(a: any, b: any): any -- what changed, as { bloom = "0.4 -> 0.8" }
	local out, x, y = {}, full(a), full(b)
	for key in start do
		if x[key] ~= y[key] then
			out[key] = `{round(x[key])} -> {round(y[key])}`
		end
	end
	for name in Data.moments do
		if x.moments[name] ~= y.moments[name] then
			out[name] = `{round(x.moments[name])} -> {round(y.moments[name])}`
		end
	end
	return out
end

local function commit(title: string, new: any, why: string?, notes: { string }): string
	local old = read() or { name = "Roblox default", moments = {} }
	local browser = ReplicatedStorage:FindFirstChild("PostFX")
	if browser and not browser:GetAttribute("Project") then
		table.insert(notes, "The place had a PostFX script from the browser version. This one replaced it.")
	end
	local saved = small(new)
	script:SetAttribute("Compare", nil)
	script:SetAttribute("LutTest", nil)
	local lut = recorded("PostFX: " .. title, function()
		return show(saved)
	end)
	local book = HttpService:JSONDecode(history().Value)
	table.insert(book.past, old)
	if #book.past > 30 then
		table.remove(book.past, 1)
	end
	book.next = {}
	table.insert(book.log, 1, { what = title, why = why, at = os.time() })
	book.log[31] = nil
	history().Value = HttpService:JSONEncode(book)
	return answer({ look = saved.name, changed = difference(old, saved), colours = lut, notes = if #notes > 0 then notes else nil, showing = script:GetAttribute("Show") })
end

local function command(work: (...any) -> string): (...any) -> string
	return function(...)
		if RunService:IsRunning() then
			return answer({ ok = false, error = 'Looks are changed in Edit mode. Stop the playtest first. To set off a moment while playing, run this on the Client: game.ReplicatedStorage.PostFX.Play:Fire("Hit")' })
		end
		local result = table.pack(pcall(work, ...))
		return if result[1] then result[2] else answer({ ok = false, error = tostring(result[2]) })
	end
end

local function travel(from: string, to: string): string
	local book = HttpService:JSONDecode(history().Value)
	local saved = table.remove(book[from])
	if not saved then
		return answer({ ok = false, error = if from == "past" then "There is nothing to undo." else "There is nothing to redo." })
	end
	local old = read() or { name = "Roblox default", moments = {} }
	table.insert(book[to], old)
	local lut = recorded("PostFX: " .. from, function()
		return show(saved)
	end)
	table.insert(book.log, 1, { what = if from == "past" then "Undo" else "Redo", at = os.time() })
	book.log[31] = nil
	history().Value = HttpService:JSONEncode(book)
	return answer({ look = saved.name, changed = difference(old, saved), colours = lut })
end

---------------------------------------------------------------- Commands

-- Starts from a finished look. changes: settings on top of it. why: a few words for the person watching.
FX.look = command(function(name: any, changes: any, why: any)
	local exact, wrong = match("look", name, names(Data.looks))
	if not exact then
		return answer({ ok = false, error = wrong })
	end
	local p = full({ name = exact })
	for _, item in Data.looks do
		if item.name == exact then
			for key, value in item.set do
				p[key] = value
			end
		end
	end
	local before = read()
	for _, key in { "useLut", "flipLut", "lutId" } do -- these are about Studio and the game, not about the look
		if before and before[key] ~= nil and key ~= "lutId" then
			p[key] = before[key]
		end
	end
	local notes = {}
	wrong = if changes ~= nil then put(p, changes, notes) else nil
	return if wrong then answer({ ok = false, error = wrong }) else commit("Look: " .. exact, p, why, notes)
end)

-- Changes only the settings you name
FX.set = command(function(changes: any, why: any)
	local p, notes = full(read() or { name = "My look" }), {}
	local wrong = put(p, changes, notes)
	if wrong then
		return answer({ ok = false, error = wrong .. " Nothing was changed." })
	end
	local keys, recolour = {}, false
	for key in changes do
		table.insert(keys, tostring(key))
		recolour = recolour or fields[key] ~= nil and (fields[key].tab == "colour" or fields[key].section == "Colour bands")
	end
	if recolour and p.lutId ~= 0 and changes.lutId == nil then
		p.lutId = 0
		table.insert(notes, "The uploaded LUT no longer matches, so lutId is 0 again and the script makes the LUT itself.")
	end
	table.sort(keys)
	return commit("Changed " .. table.concat(keys, ", "), p, why, notes)
end)

-- Makes a LUT from your own rule: fn(r, g, b) returns r, g, b, all 0 to 1, in screen colours
FX.film = command(function(fn: any, why: any)
	if type(fn) ~= "function" then
		return answer({ ok = false, error = "Give a function, such as function(r, g, b) return r, g * 0.9, b end" })
	end
	local data = Colour.bake(function(c)
		local r, g, b = fn(c[1], c[2], c[3])
		if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" or r ~= r or g ~= g or b ~= b then
			error(`The function has to return three numbers. For {round(c[1])}, {round(c[2])}, {round(c[3])} it returned {r}, {g}, {b}.`, 0)
		end
		return { r, g, b }
	end)
	local item = ServerStorage:FindFirstChild(OWN) or Instance.new("StringValue")
	item.Name = OWN;
	(item :: StringValue).Value = Colour.encode(data) -- shortcut: one made LUT at a time, and undo does not bring back an older one; keep a list if that is missed
	item.Parent = ServerStorage
	local p = full(read() or { name = "My look" })
	p.lut = "Your own"
	return commit("Made a LUT", p, why, {})
end)

-- Holds a moment at full strength in the editor, so that a screenshot can catch it. FX.show() ends it.
FX.show = command(function(name: any)
	local exact, wrong = nil, nil
	if name ~= nil then
		local known = {}
		for moment in Data.moments do
			table.insert(known, moment)
		end
		exact, wrong = match("moment", name, known)
		if not exact then
			return answer({ ok = false, error = wrong })
		end
	end
	script:SetAttribute("Show", exact)
	script:SetAttribute("Compare", nil)
	show(read() or { name = "My look" })
	return answer({ showing = exact or "nothing" })
end)

-- FX.compare(true) shows the place without the look, FX.compare(false) puts it back
FX.compare = command(function(on: any)
	script:SetAttribute("Compare", if on then true else nil)
	local saved = read()
	if not saved then
		return answer({ ok = false, error = "There is no look yet. Start with FX.look or FX.set." })
	end
	show(saved)
	return answer({ showing = if on then "the place without the look" else saved.name })
end)

-- A LUT that cannot be missed, to find out whether this Studio draws LUTs and which way up
FX.lutTest = command(function(on: any)
	script:SetAttribute("LutTest", if on == false then nil else true)
	script:SetAttribute("Compare", nil)
	local lut = show(read() or { name = "My look" })
	if on == false then
		return answer({ colours = lut })
	end
	return answer({
		colours = lut,
		next = "Take a screenshot, then call FX.lutTest(false). Bright and green things pure green, dark things magenta: LUTs work. The other way round: FX.set{ flipLut = true }. Normal colours: this Studio does not draw LUTs yet, so FX.set{ useLut = false }.",
	})
end)

FX.undo = command(function()
	return travel("past", "next")
end)

FX.redo = command(function()
	return travel("next", "past")
end)

-- The whole look as JSON. "Open project" in the browser app reads it, and FX.open reads one saved there.
FX.save = command(function()
	local p = full(read() or { name = "My look" })
	p.useLut, p.flipLut, p.lutId = nil, nil, nil
	return answer({ project = p })
end)

FX.open = command(function(project: any)
	if type(project) == "string" then
		local ok, value = pcall(function()
			return HttpService:JSONDecode(project)
		end)
		project = if ok then value else nil
	end
	if type(project) == "table" and type(project.project) == "table" then
		project = project.project
	end
	if type(project) ~= "table" or project.exposure == nil then
		return answer({ ok = false, error = "That is not a PostFX Studio project." })
	end
	project = table.clone(project)
	local own, notes = project.own, {}
	project.own, project.ownName = nil, nil
	if own and Colour.decode(own) then
		local item = ServerStorage:FindFirstChild(OWN) or Instance.new("StringValue")
		item.Name = OWN;
		(item :: StringValue).Value = own
		item.Parent = ServerStorage
	end
	local p = full({})
	local wrong = put(p, project, notes)
	return if wrong then answer({ ok = false, error = wrong }) else commit("Opened " .. p.name, p, nil, notes)
end)

-- Takes everything out and puts the place's own light back
FX.remove = command(function()
	local host = ReplicatedStorage:FindFirstChild("PostFX")
	if not host then
		return answer({ ok = false, error = "There is no PostFX in this place." })
	end
	local saved = read()
	recorded("PostFX: remove", function()
		if saved then
			restore(host)
		end
		host:Destroy()
		local own = ServerStorage:FindFirstChild(OWN)
		if own then
			own:Destroy()
		end
	end)
	for _, key in { "Compare", "Show", "LutTest" } do
		script:SetAttribute(key, nil)
	end
	local book = HttpService:JSONDecode(history().Value)
	if saved then
		table.insert(book.past, saved)
	end
	table.insert(book.log, 1, { what = "Removed the look", at = os.time() })
	history().Value = HttpService:JSONEncode(book)
	return answer({ removed = true, settings = if saved then saved else nil })
end)

-- What is set, what the place has that matters for a look, and what the look does to a few common colours
FX.status = command(function()
	local saved = read()
	local p = full(saved or {})
	local count = { lights = 0, neon = 0, characters = 0 }
	for _, item in workspace:GetDescendants() do
		if item:IsA("Light") then
			count.lights += 1
		elseif item:IsA("BasePart") and item.Material == Enum.Material.Neon then
			count.neon += 1
		elseif item:IsA("Humanoid") then
			count.characters += 1
		end
	end
	local effects = {}
	for _, parent in { Lighting, workspace.CurrentCamera } :: { Instance } do
		for _, child in parent:GetChildren() do
			if child:IsA("PostEffect") and not child:HasTag(PREVIEW) then
				table.insert(effects, child.Name)
			end
		end
	end
	local colours, grade = {}, Colour.grader(p, ownLut())
	for name, hex in SAMPLES do
		colours[name] = `{hex} -> {Colour.through(grade, hex)}`
	end
	local book = HttpService:JSONDecode(history().Value)
	local graded = not plain(p)
	local _, off = {}, 0
	if graded then
		_, off = Colour.fit(p, ownLut())
	end
	return answer({
		look = if saved then saved.name else "none yet",
		settings = saved,
		showing = if script:GetAttribute("Compare") then "the place without the look" elseif script:GetAttribute("LutTest") then "the LUT test" else script:GetAttribute("Show"),
		place = {
			clock = round(Lighting.ClockTime),
			lights = count.lights,
			neonParts = count.neon,
			charactersInWorkspace = count.characters,
			taggedOutline = #CollectionService:GetTagged("Outline"),
			atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") ~= nil,
			sky = Lighting:FindFirstChildOfClass("Sky") ~= nil,
			ownEffects = effects,
			camera = tostring(workspace.CurrentCamera.CFrame.Position),
		},
		colours = colours,
		withoutLutError = round(off), -- 0 is the same; above 0.08 the look changes a lot where LUTs are off
		undo = #book.past,
		redo = #book.next,
	})
end)

function FX.help(): string
	local out = {
		"PostFX Studio: bloom, HDR, LUTs, cel shading and screen effects for this place. Every command returns JSON.",
		"",
		"local FX = require(game.ServerStorage.PostFXStudio)",
		"FX.status()                      what is set, and what the place has. Start here.",
		"FX.look(name, changes?, why?)    start from a finished look",
		"FX.set({ bloom = 0.8 }, why?)    change only the settings you name; colours are \"#rrggbb\"",
		"FX.film(function(r, g, b) return r, g, b end, why?)    your own LUT rule, 0 to 1",
		"FX.show(\"Hit\")                   hold a moment in the editor for a screenshot; FX.show() ends it",
		"FX.compare(true)                 show the place without the look; FX.compare(false) puts it back",
		"FX.lutTest()                     check once per Studio that LUTs are drawn, and which way up",
		"FX.undo()  FX.redo()  FX.save()  FX.open(json)  FX.remove()",
		"",
		"How to work: FX.status, FX.lutTest once, FX.look, take a screenshot, then small FX.set steps with a screenshot after each. Change the light before the colours. \"why\" is shown to the person watching.",
		"The preview is in Edit mode and the game script is already in place: press Play to test. Eye adaptation, focus on the player and moving grain only run while playing.",
		"Outlines: characters get one while playing. Give other objects one with item:AddTag(\"Outline\"); the nearest 60 are drawn.",
		"In a playtest, on the Client: game.ReplicatedStorage.PostFX.Play:Fire(\"Hit\", seconds?). 0 seconds ends a held one.",
		"Roblox has no custom screen shaders: bands follow screen brightness, and outlines are silhouettes.",
		"",
		"Looks: " .. table.concat(names(Data.looks), ", "),
	}
	local moments = {}
	for name in Data.moments do
		table.insert(moments, name)
	end
	table.sort(moments)
	table.insert(out, "Moments, strength 0 to 1.5 with FX.set{ moments = { Hit = 0.6 } }: " .. table.concat(moments, ", "))
	table.insert(out, "")
	table.insert(out, "Settings: range, value in a new place, meaning")
	local section = nil
	for _, key in order do
		local f = fields[key]
		if f.section ~= section then
			section = f.section
			table.insert(out, "[" .. section .. "]")
		end
		local range = if f.kind == "choice" then table.concat(f.options, " | ") elseif f.kind == "boolean" then "true/false" elseif f.kind == "colour" then "colour" else `{f.low} to {f.high}`
		table.insert(out, `{key}: {range} ({f.start}) {f.label}`)
	end
	table.insert(out, "[LUT support]")
	table.insert(out, "useLut: true/false (true)  flipLut: true/false (false)  lutId: id of an uploaded LUT picture (0)")
	return table.concat(out, "\n")
end

FX.version = Data.version

-- For the plugin: shows the saved look again after a place is opened
function FX.refresh()
	local saved = read()
	if saved and not RunService:IsRunning() then
		show(saved)
	end
end

return FX
