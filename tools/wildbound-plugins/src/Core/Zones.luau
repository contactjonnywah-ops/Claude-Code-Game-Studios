-- Which ground belongs where. Zones.new(map):fits(slot, x, z) is false for one zone's ground far inside another.
local MaterialService = game:GetService("MaterialService")
local Slots = require(script.Parent.Slots)
local Zones = {}
Zones.__index = Zones
local EDGE = 250 -- studs that a zone's ground may wander over its border

-- lost: slots no ground should have, and why. missing: slots that are set, but whose picture has gone.
function Zones.faults(): ({ [number]: string }, { [number]: string })
	local lost, missing = {}, {}
	for slot = 2, 63 do
		local known, material, picture = Slots[slot], workspace.Terrain:GetMaterialSlot(slot)
		if not material then
			lost[slot] = `slot {slot} isn't set to anything`
		elseif known.unused then
			lost[slot] = `slot {slot}, {string.lower(known.name)}, isn't used by any zone`
		elseif picture and picture ~= "" and not MaterialService:FindFirstChild(picture, true) then
			missing[slot] = picture
		end
	end
	return lost, missing
end

-- The slot of a zone's cliffs
function Zones.cliff(zone: string?): number?
	for slot = 2, 63 do
		local ground = Slots[slot]
		if zone and ground.zones and table.find(ground.zones, zone) and string.find(ground.role, "cliff", 1, true) then
			return slot
		end
	end
	return nil
end

function Zones.new(map: any)
	local bit, belongs = {}, {}
	for n, id in map.ids do
		bit[id] = 2 ^ n
	end
	for slot, ground in Slots do -- paths, lawns and caves lie anywhere: 0
		local bits = 0
		for _, id in if ground.built or ground.unused or ground.cave then {} else ground.zones or {} do
			bits += bit[id]
		end
		belongs[slot] = bits
	end
	return setmetatable({ map = map, belongs = belongs, near = {}, ring = math.ceil(EDGE / map.CELL) }, Zones)
end

function Zones.fits(self: any, slot: number, x: number, z: number): boolean
	local map, own = self.map, self.belongs[slot] or 0
	if own == 0 then
		return true
	end
	local i, k = (x - map.X0) // map.CELL, (z - map.Z0) // map.CELL
	local key = k * 4096 + i
	local bits = self.near[key]
	if not bits then
		bits = 0
		for a = i - self.ring, i + self.ring do
			for b = k - self.ring, k + self.ring do
				local row = map.rows[b + 1]
				local digit = if row and a >= 0 and a < #row then string.byte(row, a + 1) - 48 else 0
				if digit > 0 then
					bits = bit32.bor(bits, 2 ^ digit)
				end
			end
		end
		self.near[key] = bits
	end
	return bit32.band(bits, own) > 0 or map.zoneAt(x, z) == nil -- (the sea bed and the town belong to no zone)
end

return Zones
