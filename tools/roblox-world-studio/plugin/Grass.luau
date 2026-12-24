--!native
--!optimize 2
--[[
	Shows grass, flowers and low plants around the camera, reusing one pool of parts. Written by Roblox World Studio.
	Patches rise out of the ground at the edge of the view instead of popping in, and near ones sway.

	The WorldStudio folder's attributes can be changed at any time, also while the game runs:
	Reach = how far grass is shown, in studs. Wind = 0 to 1.
]]
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Grass = {}
local TILE = 32
local AWAY = CFrame.new(0, 20000, 0)
local SWAY = 50 -- studs from the camera within which plants move

local function unpackTile(item, kinds)
	local text = item.Value
	local count = item:GetAttribute("Count")
	local bytes = buffer.create(#text // 4 * 3)
	for i = 0, #text // 4 - 1 do
		local a, b, c, d = string.byte(text, i * 4 + 1, i * 4 + 4)
		local v = (a - 48) * 262144 + (b - 48) * 4096 + (c - 48) * 64 + d - 48
		buffer.writeu8(bytes, i * 3, v // 65536)
		buffer.writeu8(bytes, i * 3 + 1, v // 256 % 256)
		buffer.writeu8(bytes, i * 3 + 2, v % 256)
	end
	local at, list = item:GetAttribute("At"), table.create(count)
	for i = 0, count - 1 do
		local o = i * 8
		local kind = kinds[buffer.readu8(bytes, o)]
		if not kind then
			continue
		end
		local position = at + Vector3.new(buffer.readu8(bytes, o + 1) / 8, buffer.readu16(bytes, o + 3) / 64, buffer.readu8(bytes, o + 2) / 8)
		local turn = buffer.readu8(bytes, o + 5) / 256 * math.pi * 2
		local nx, nz = buffer.readi8(bytes, o + 6) / 127, buffer.readi8(bytes, o + 7) / 127
		local up = vector.normalize(Vector3.new(nx, math.sqrt(math.max(0.01, 1 - nx * nx - nz * nz)), nz))
		local right = vector.normalize(vector.cross(up, Vector3.new(math.sin(turn), 0, math.cos(turn))))
		table.insert(list, {
			kind = kind,
			position = position,
			sink = up * -kind.depth,
			turn = CFrame.fromMatrix(Vector3.zero, right, up, vector.cross(right, up)) * kind.offset,
		})
	end
	return list
end

-- Starts showing the plants stored in `folder`, putting the parts in `parent`. Returns a function that stops it.
function Grass.run(folder, parent)
	local tiles, live, pools, made = {}, {}, {}, {}
	for _, map in folder:GetChildren() do
		if map:IsA("Folder") then
			local kinds = {}
			for _, part in map:WaitForChild("Kinds"):GetChildren() do
				kinds[tonumber(part.Name)] = { part = part, offset = CFrame.new(part:GetAttribute("Center")), depth = part:GetAttribute("Depth") }
			end
			for _, item in map:WaitForChild("Tiles"):GetChildren() do
				table.insert(tiles, { item = item, kinds = kinds, at = item:GetAttribute("At"), high = item:GetAttribute("High") })
			end
		end
	end
	local phone = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	local clock, lastEye, lastReach, waiting = 0, nil, 0, false

	local function distance(tile, eye)
		local dx = math.max(tile.at.X - eye.X, 0, eye.X - tile.at.X - TILE)
		local dy = math.max(tile.at.Y - eye.Y, 0, eye.Y - tile.high)
		local dz = math.max(tile.at.Z - eye.Z, 0, eye.Z - tile.at.Z - TILE)
		return math.sqrt(dx * dx + dy * dy + dz * dz)
	end
	local function release(tile, parts, frames)
		for i, part in tile.parts do
			table.insert(pools[tile.list[i].kind], part)
			table.insert(parts, part)
			table.insert(frames, AWAY)
		end
		tile.parts = nil
		live[tile] = nil
	end
	local function take(tile)
		tile.list = tile.list or unpackTile(tile.item, tile.kinds)
		tile.parts = table.create(#tile.list)
		tile.shown = table.create(#tile.list, -1)
		for i, plant in tile.list do
			local pool = pools[plant.kind]
			if not pool then
				pool = {}
				pools[plant.kind] = pool
			end
			local part = table.remove(pool)
			if not part then
				part = plant.kind.part:Clone()
				part.CFrame = AWAY
				part.Parent = parent
				table.insert(made, part)
			end
			tile.parts[i] = part
		end
		live[tile] = true
	end

	local connection = RunService.Heartbeat:Connect(function(dt)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		clock += dt
		local eye = camera.CFrame.Position
		local reach = (folder:GetAttribute("Reach") or 110) * (if phone then 0.6 else 1)
		local wind = folder:GetAttribute("Wind") or 0.5
		local parts, frames = {}, {}
		if waiting or not lastEye or reach ~= lastReach or vector.magnitude(eye - lastEye) > 2 then
			lastEye, lastReach, waiting = eye, reach, false
			local wanted = {}
			for _, tile in tiles do
				tile.far = distance(tile, eye)
				if tile.parts and tile.far > reach + 12 then
					release(tile, parts, frames)
				elseif not tile.parts and tile.far < reach then
					table.insert(wanted, tile)
				end
			end
			table.sort(wanted, function(a, b)
				return a.far < b.far
			end)
			local started = os.clock()
			for _, tile in wanted do -- the nearest first, for at most 3 ms a frame
				if os.clock() - started > 0.003 then
					waiting = true
					break
				end
				take(tile)
			end
		end
		local fade = reach * 0.25
		for tile in live do
			local far = tile.far
			local sways = far < SWAY and wind > 0
			if tile.settled and not sways and far + TILE * 1.5 < reach - fade then
				continue -- nothing here is rising or moving
			end
			local settled, shown = true, tile.shown
			for i, plant in tile.list do
				local d = vector.magnitude(plant.position - eye)
				local up = math.clamp((reach - d) / fade, 0, 1)
				local move = sways and d < SWAY
				if up < 1 or move then
					settled = false
				end
				if move or math.abs(up - shown[i]) > 0.02 or (up ~= shown[i] and (up == 0 or up == 1)) then
					shown[i] = if move then -1 else up -- a plant that moved is put back upright once it leaves the wind
					local position = plant.position + plant.sink * (1 - up)
					table.insert(parts, tile.parts[i])
					if move then
						local s = math.sin(clock * 1.7 - position.X * 0.11 - position.Z * 0.07) + 0.4 * math.sin(clock * 3.9 + position.X * 0.31)
						s *= wind * math.min(1, (SWAY - d) / 12)
						table.insert(frames, CFrame.new(position + Vector3.new(0.1, 0, 0.06) * s) * CFrame.Angles(0.02 * s, 0, -0.035 * s) * plant.turn)
					else
						table.insert(frames, plant.turn + position)
					end
				end
			end
			tile.settled = settled
		end
		if #parts > 0 then
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
	return function()
		connection:Disconnect()
		for _, part in made do
			part:Destroy()
		end
	end
end

return Grass
