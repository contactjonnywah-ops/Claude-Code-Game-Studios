--[[
	Land that comes up through the floor of a home is dug out, and comes back when the foundation goes. Only on the server.
	Only how full each cube of land is changes, so the ground keeps its own pictures. Islands are grown anew each time, so nothing is saved.
]]
local Earth = {}
local CELL, CHANNELS = 4, { "SolidMaterialIndex", "SolidOccupancy", "LiquidOccupancy" }
local held = {} -- [id] = { { x, y, z, slot, full }, ... }: how the cubes were
local taken = {} -- [cube] = id of the foundation that holds it

local function region(list)
	local a, b = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, c in list do
		local v = Vector3.new(c[1], c[2], c[3])
		a, b = a:Min(v), b:Max(v)
	end
	return Region3.new(a * CELL, (b + Vector3.one) * CELL), a
end
local function change(list, set)
	local box, from = region(list)
	local was = workspace.Terrain:ReadVoxelChannels(box, CELL, CHANNELS)
	local slots, solid = was.SolidMaterialIndex, was.SolidOccupancy
	for _, c in list do
		local i, j, k = c[1] - from.X + 1, c[2] - from.Y + 1, c[3] - from.Z + 1
		slots[i][j][k], solid[i][j][k] = set(c, slots[i][j][k], solid[i][j][k])
	end
	workspace.Terrain:WriteVoxelChannels(box, CELL, { SolidMaterialIndex = slots, SolidOccupancy = solid, LiquidOccupancy = was.LiquidOccupancy })
end

-- v: the corners of the foundation in the world, y: the top of its floor, top: the highest land under it
function Earth.dig(id: string, v: { any }, y: number, top: number, within: (any, any) -> boolean)
	if top <= y - 0.4 or held[id] then
		return
	end
	local x0, z0, x1, z1 = math.huge, math.huge, -math.huge, -math.huge
	for _, c in v do
		x0, z0, x1, z1 = math.min(x0, c[1]), math.min(z0, c[2]), math.max(x1, c[1]), math.max(z1, c[2])
	end
	local list = {}
	for X = x0 // CELL, math.ceil(x1 / CELL) - 1 do
		for Z = z0 // CELL, math.ceil(z1 / CELL) - 1 do
			if within({ (X + 0.5) * CELL, (Z + 0.5) * CELL }, v) then
				for Y = (y - 6) // CELL, math.ceil((top + 4) / CELL) do
					if not taken[`{X} {Y} {Z}`] then
						table.insert(list, { X, Y, Z })
					end
				end
			end
		end
	end
	if #list == 0 then
		return
	end
	held[id] = list
	change(list, function(c, slot, full)
		c[4], c[5] = slot, full
		taken[`{c[1]} {c[2]} {c[3]}`] = id
		local want = math.min(full, math.clamp((y - 2.5) / CELL - c[2], 0, 1)) -- land shows about 2 studs above its cubes
		return if want == 0 then 0 else slot, want
	end)
end
function Earth.fill(id: string)
	local list = held[id]
	if list then
		held[id] = nil
		change(list, function(c)
			taken[`{c[1]} {c[2]} {c[3]}`] = nil
			return c[4], c[5]
		end)
	end
end
function Earth.forget() -- the island itself is gone
	table.clear(held)
	table.clear(taken)
end

return Earth
