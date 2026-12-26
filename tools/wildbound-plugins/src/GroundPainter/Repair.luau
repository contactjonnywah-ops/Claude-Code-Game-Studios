-- Finds ground that lost its slot, or lies in the wrong zone, and works out what it should be: the ground most common round it.
local Core = script.Parent.Core
local Land, Zones = require(Core.Land), require(Core.Zones)
local Repair = {}
local AROUND = 4 -- squares of 64 studs looked at on each side of the middle one
local ROUND = 3 -- cells beside a patch that vote

-- Returns places = { { at, across, to, cells = { { x, z, span } }, wrong = { [slot] = true } } } and how many were left out as protected or puzzling.
-- why(position, radius): nil, or why land there must be left alone.
function Repair.find(map: any, spot: Vector3, why: (Vector3, number) -> string?, pause: (number, number) -> ()): ({ any }, number, number)
	local si, sk, blocks = (spot.X - map.X0) // map.CELL, (spot.Z - map.Z0) // map.CELL, {}
	for i = si - AROUND, si + AROUND do
		for k = sk - AROUND, sk + AROUND do
			table.insert(blocks, { i, k })
		end
	end
	local lost, zones = Zones.faults(), Zones.new(map)
	local land = Land.read(map, blocks, lost, pause)
	local marks, wrong = buffer.create(land.size), buffer.create(land.size)
	for i = 0, land.size - 1 do
		local slot, bad = buffer.readu8(land.slots, i), buffer.readu8(land.bad, i)
		if slot > 0 then
			local at = land:at(i)
			if bad == 0 and not zones:fits(slot, at.X, at.Z) then
				bad = slot
			end
			buffer.writeu8(wrong, i, bad)
			buffer.writeu8(marks, i, math.min(bad, 1))
		end
	end
	local places, kept, puzzling = {}, 0, 0
	land:groups(marks, function(_, count, middle, cells)
		local votes, seen, best, slots, out, guarded = {}, {}, nil, {}, {}, false
		for _, i in cells do
			local a, c = i % land.wide, i // land.wide
			slots[buffer.readu8(wrong, i)] = true
			local at = land:at(i)
			table.insert(out, { at.X, at.Z, land:span(i) })
			guarded = guarded or why(at, 0) ~= nil
			for p = math.max(a - ROUND, 0), math.min(a + ROUND, land.wide - 1) do
				for q = math.max(c - ROUND, 0), math.min(c + ROUND, land.deep - 1) do
					local n = q * land.wide + p
					local slot = buffer.readu8(land.slots, n)
					if not seen[n] and slot > 1 and buffer.readu8(wrong, n) == 0 then
						seen[n] = true
						votes[slot] = (votes[slot] or 0) + 1
					end
				end
			end
		end
		for slot = 2, 63 do
			if votes[slot] and (not best or votes[slot] > votes[best]) then
				best = slot
			end
		end
		if guarded then
			kept += 1
		elseif not best then
			puzzling += 1
		else
			table.insert(places, { at = land:at(middle), across = math.round(math.sqrt(count)) * 4, to = best, cells = out, wrong = slots })
		end
	end, function() end)
	return places, kept, puzzling
end

-- Changes only voxels of the wrong slots, in the columns that were found. Returns how many.
function Repair.apply(places: { any }): number
	local changed, blocks = 0, {}
	for _, place in places do -- block by block, so nothing big is read at once
		for _, cell in place.cells do
			blocks[cell[3]] = blocks[cell[3]] or {}
			table.insert(blocks[cell[3]], { cell, place })
		end
	end
	for span, items in blocks do
		local box = Region3.new(Vector3.new(span.x, span.bottom, span.z), Vector3.new(span.x + 64, span.top, span.z + 64))
		local v = workspace.Terrain:ReadVoxelChannels(box, 4, { "SolidMaterialIndex", "SolidOccupancy", "LiquidOccupancy" })
		for _, item in items do
			local cell, place = item[1], item[2]
			local column, k = v.SolidMaterialIndex[(cell[1] - span.x) // 4 + 1], (cell[2] - span.z) // 4 + 1
			for y = 1, #column do
				if place.wrong[column[y][k]] then
					column[y][k] = place.to
					changed += 1
				end
			end
		end
		workspace.Terrain:WriteVoxelChannels(box, 4, { SolidMaterialIndex = v.SolidMaterialIndex, SolidOccupancy = v.SolidOccupancy, LiquidOccupancy = v.LiquidOccupancy })
	end
	return changed
end

return Repair
