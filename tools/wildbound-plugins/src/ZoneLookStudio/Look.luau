-- What the game shows at a spot and an hour: the maths of StarterPlayerScripts/ZoneSky, settled (no gliding).
local Look = {}
local REACH, STEPS = 340, 8 -- as in ZoneSky

-- Everything a look changes, by class
Look.KEYS = {
	Lighting = { "ClockTime", "ColorShift_Top", "OutdoorAmbient", "Brightness", "ExposureCompensation" },
	Atmosphere = { "Density", "StartDistance", "Haze", "Offset", "Glare", "Color", "Decay" },
	ColorCorrectionEffect = { "TintColor", "Contrast", "Saturation", "Brightness" },
	BloomEffect = { "Intensity", "Size", "Threshold" },
	Sky = { "SkyboxFt", "SkyboxBk", "SkyboxLf", "SkyboxRt", "SkyboxUp", "SkyboxDn", "StarCount", "MoonAngularSize", "SunAngularSize" },
	Terrain = { "WaterColor" },
}

-- zone -> how much of it is around x, z; nil far from every zone
function Look.near(map: any, x: number, z: number): { [string]: number }?
	local found, total = {}, 0
	for dx = -REACH, REACH, REACH / 5 do
		for dz = -REACH, REACH, REACH / 5 do
			local w = 1 - (dx * dx + dz * dz) / (REACH * REACH)
			local id = w > 0 and map.zoneAt(x + dx, z + dz)
			if id then
				found[id] = (found[id] or 0) + w * w
				total += w * w
			end
		end
	end
	if total == 0 then
		return nil
	end
	for id, w in found do
		found[id] = w / total
	end
	return found
end

-- The zone there is most of, and the second
function Look.main(shares: { [string]: number }): (string, string?)
	local first, second
	for id, w in shares do
		if not first or w > shares[first] then
			first, second = id, first
		elseif not second or w > shares[second] then
			second = id
		end
	end
	return first, second
end

local function pictures(looks: any, shares: { [string]: number }): { number }
	local first, second = Look.main(shares)
	if second then
		local there, back = looks.between[`{first}-{second}`], looks.between[`{second}-{first}`]
		local at = math.floor(shares[second] / (shares[first] + shares[second]) * STEPS + 0.5)
		if at > 0 and (there or back) then
			return if there then there[at] else back[STEPS - at]
		end
	end
	return looks.zones[first].sky
end

-- { [class]: { [property]: value } }. looks, day: the game's data; sunHeight: Lighting:GetSunDirection().Y at that hour.
function Look.at(looks: any, day: any, shares: { [string]: number }, hour: number, sunHeight: number): any
	local mix = day.mix(hour)
	local function blend(read)
		local out, total = nil, 0
		for id, w in shares do
			local v = read(looks.zones[id])
			total += w
			out = if out == nil then v elseif typeof(v) == "Color3" then out:Lerp(v, w / total) else out + (v - out) * (w / total)
		end
		return out
	end
	local set = { Lighting = { ClockTime = hour, ExposureCompensation = day.shade("ExposureCompensation", 0, mix) }, Atmosphere = {}, ColorCorrectionEffect = {}, BloomEffect = {} } :: any
	for name in looks.zones.meadow.light do
		local v = blend(function(zone)
			return zone.light[name]
		end)
		if name == "Brightness" then -- sun and moon change places at the horizon: hardly any light just then
			v *= 0.2 + 0.8 * math.min(1, math.abs(sunHeight) / 0.1)
		end
		set.Lighting[name] = day.shade(name, v, mix)
	end
	for name in looks.zones.meadow.air do
		set.Atmosphere[name] = day.shade(name, blend(function(zone)
			return zone.air[name]
		end), mix)
	end
	for name in looks.plain do
		local v = blend(function(zone)
			return zone.grade[name]
		end)
		set.ColorCorrectionEffect[name] = if name == "TintColor" then day.shade(name, v, mix) else v
	end
	for name in looks.bloom do
		set.BloomEffect[name] = blend(function(zone)
			return (zone.bloom or looks.bloom)[name]
		end)
	end
	set.Terrain = { WaterColor = blend(function(zone)
		return zone.water
	end) }
	local p = pictures(looks, shares)
	local front, side = `rbxassetid://{p[1]}`, `rbxassetid://{p[2]}`
	set.Sky = { SkyboxFt = front, SkyboxBk = front, SkyboxLf = side, SkyboxRt = side, SkyboxUp = `rbxassetid://{p[3]}`, SkyboxDn = `rbxassetid://{looks.sea}`,
		StarCount = 3000, MoonAngularSize = 14, SunAngularSize = blend(function(zone)
			return zone.sun
		end) }
	return set
end

-- How dark it is for the motes, 0 to 1 (as in StarterPlayerScripts/ZoneAir)
function Look.dark(day: any, hour: number): number
	local mix = day.mix(hour)
	return math.min(1, (mix.night or 0) + 0.5 * (mix.dusk or 0))
end

return Look
