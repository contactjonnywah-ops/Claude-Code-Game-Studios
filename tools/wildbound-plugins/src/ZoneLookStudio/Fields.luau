-- What can be tuned: plain names, limits, and how a change is written in the game's data files.
local Fields = {}
local COLOUR = "colour"

-- { key, words, COLOUR } or { key, words, low, high, step, unset? }
local AIR = { { "Color", "Fog colour", COLOUR }, { "Decay", "Fog colour facing away from the sun", COLOUR }, { "Density", "Fog thickness", 0, 1, 0.01 },
	{ "StartDistance", "Clear air before the fog, in studs", 0, 760, 10 }, { "Haze", "Haze", 0, 5, 0.1 }, { "Offset", "Far mountains stay visible", 0, 1, 0.01 }, { "Glare", "Glow round the sun", 0, 2, 0.05 } }
local LIGHT = { { "ColorShift_Top", "Sunlight colour", COLOUR }, { "OutdoorAmbient", "Shade colour", COLOUR }, { "Brightness", "Sun strength", 0, 5, 0.05 } }
local GRADE = { { "TintColor", "Tint over everything", COLOUR }, { "Contrast", "Contrast", -0.5, 0.5, 0.01 }, { "Saturation", "Colour strength", -1, 0.5, 0.01 }, { "Brightness", "Lighter or darker", -0.2, 0.2, 0.01 } }
local BLOOM = { { "Intensity", "Glow strength", 0, 2, 0.05 }, { "Size", "Glow size", 0, 56, 1 }, { "Threshold", "How bright before it glows", 0.5, 4, 0.05 } }
local MOTE = { { "color", "Colour", COLOUR }, { "size", "Size", 0.02, 2, 0.02 }, { "rate", "How many", 0, 80, 1 }, { "glow", "Glow", 0, 1, 0.05, 0 }, { "rise", "Falling or rising", -1, 1, 0.05, 0 }, { "clear", "See-through", 0, 0.95, 0.05, 0.2 } }
local SHADED = { "ColorShift_Top", "OutdoorAmbient", "Brightness", "ExposureCompensation", "Color", "Decay", "Haze", "Glare", "TintColor" }

Fields.PARTS = { { "light", "Light" }, { "air", "Air" }, { "water", "Water and sun" }, { "grade", "Colours" }, { "bloom", "Glow" }, { "motes", "Floating motes" }, { "time", "Time of day" } }
Fields.HEAD = { ZoneLooks = "local ZoneLooks = {", DayCycle = "local Day = {" }

local function words(name: string): string
	if name == "ExposureCompensation" then
		return "Exposure"
	end
	for _, list in { LIGHT, AIR, GRADE } do
		for _, field in list do
			if field[1] == name then
				return field[2] :: any
			end
		end
	end
	return name
end

-- The controls of one part. time: "dawn", "dusk" or "night" for the part "time".
-- { { file, path, words, colour, low, high, step, unset, heading? } }
function Fields.list(part: string, looks: any, day: any, zone: string, time: string?): { any }
	local out = {}
	local function add(file, path, list, heading)
		for i, f in list do
			local full = table.clone(path)
			table.insert(full, f[1])
			table.insert(out, { file = file, path = full, words = f[2], colour = f[3] == COLOUR, low = f[3], high = f[4], step = f[5], unset = f[6], heading = if i == 1 then heading else nil })
		end
	end
	local at = { "zones", zone }
	if part == "light" then
		add("ZoneLooks", { "zones", zone, "light" }, LIGHT)
	elseif part == "air" then
		add("ZoneLooks", { "zones", zone, "air" }, AIR)
	elseif part == "water" then
		add("ZoneLooks", at, { { "water", "Water colour", COLOUR }, { "sun", "Sun size", 0, 40, 1 } })
	elseif part == "grade" then
		add("ZoneLooks", { "zones", zone, "grade" }, GRADE)
	elseif part == "bloom" then
		add("ZoneLooks", { "zones", zone, "bloom" }, BLOOM)
	elseif part == "motes" then
		local drift = looks.zones[zone].drift
		for n in drift and drift.motes or {} do
			add("ZoneLooks", { "zones", zone, "drift", "motes", n }, MOTE, `Kind {n}`)
		end
	elseif time then
		for _, name in SHADED do
			local look = day.looks[time][name]
			if look then
				add("DayCycle", { "looks", time, name }, if type(look[1]) == "number" then { { 1, "Times", 0, 3, 0.05 }, { 2, "Plus", -1, 2, 0.05 } } else { { 1, "Towards this colour", COLOUR }, { 2, "How far", 0, 1, 0.05 } }, words(name))
			end
		end
	end
	return out
end

function Fields.get(data: any, path: { any }): any
	for _, key in path do
		if data == nil then
			return nil
		end
		data = data[key]
	end
	return data
end
-- Makes the zone's own bloom if it only had the usual one
function Fields.set(data: any, path: { any }, value: any)
	for i = 1, #path - 1 do
		if data[path[i]] == nil and path[i] == "bloom" then
			data[path[i]] = {}
		end
		data = data[path[i]]
	end
	data[path[#path]] = value
end

function Fields.same(a: any, b: any): boolean
	if typeof(a) == "Color3" and typeof(b) == "Color3" then
		return a:ToHex() == b:ToHex()
	elseif type(a) == "number" and type(b) == "number" then
		return math.abs(a - b) < 1e-6
	end
	return a == b
end

-- As the data files write it
function Fields.text(value: any): string
	if typeof(value) == "Color3" then
		return `c("{string.upper(value:ToHex())}")`
	elseif type(value) == "number" then
		local plain = string.gsub(string.gsub(string.format("%.3f", value), "0+$", ""), "%.$", "")
		return if plain == "-0" then "0" else plain
	end
	local list = {}
	for _, f in BLOOM do -- the only table that is ever added
		table.insert(list, `{f[1]} = {Fields.text(value[f[1]])}`)
	end
	return `\{ {table.concat(list, ", ")} \}`
end

-- Does the file still say this value?
function Fields.says(text: string?, value: any): boolean
	if value == nil or text == nil then
		return value == nil and text == nil
	elseif typeof(value) == "Color3" then
		return string.upper(text) == string.upper(Fields.text(value))
	end
	return tonumber(text) ~= nil and math.abs(tonumber(text) :: number - value) < 1e-6
end

return Fields
