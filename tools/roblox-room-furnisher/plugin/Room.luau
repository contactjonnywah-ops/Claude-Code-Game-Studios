--!native
--!optimize 2
--[[
	Measures a room by feeling its floor and walls with rays, so it works in any building: how far you can walk from one spot, where the doorways and windows are.
	The floor is cut into squares half a stud wide. x and z are measured in room.frame, whose origin is the spot it began at. Nothing here changes the place.
]]
local AssetService = game:GetService("AssetService")
local Room = {}
local Q, N, W = 0.5, 100, 201 -- a square's width; squares to each side of the middle; squares across
local MOST = 24000 -- squares felt before giving up: 6,000 square studs
Room.Q, Room.W = Q, W
local SIDES = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
local floor, max, min, abs = math.floor, math.max, math.min, math.abs

function Room.at(x: number, z: number): number -- the square at x, z
	return (floor(x / Q + 0.5) + N) * W + floor(z / Q + 0.5) + N + 1
end
function Room.spot(c: number): (number, number)
	return ((c - 1) // W - N) * Q, ((c - 1) % W - N) * Q
end

-- The meshes of a building whose walls are invisible blocks (Town Studio's): only its looks know where the windows are
local function looks(building: Instance?): { any }
	local out = {}
	for _, part in if building then building:GetChildren() else {} do
		if part:IsA("MeshPart") and part.Transparency < 0.5 and not part.CanQuery and #out < 6 then
			local ok, mesh = pcall(AssetService.CreateEditableMeshAsync, AssetService, part.MeshContent)
			if ok and mesh then
				local size, real = part.MeshSize, part.Size
				table.insert(out, { mesh = mesh, frame = part.CFrame, k = Vector3.new(size.X / real.X, size.Y / real.Y, size.Z / real.Z) })
			end
		end
	end
	return out
end

--[[
	at: a spot on the floor. look: the way whoever runs the room looks (to the door), if that is known. skip: what to look through.
	Returns the room, or nil and why:
	{ frame, y, inside = { [square] }, walk = { [square] } (the doorways and what lies beyond too), list, area, high,
	  walls = { { x, z, nx, nz } } (n: into the room), glass = { [square] } (at a window or a low wall), doors = { { x, z, nx, nz, w, beyond } }, blind }
]]
function Room.scan(at: Vector3, look: Vector3?, skip: { Instance }, building: Instance?, pause: () -> ()): (any, string?)
	local rays = RaycastParams.new()
	rays.FilterType, rays.FilterDescendantsInstances, rays.RespectCanCollide = Enum.RaycastFilterType.Exclude, skip, true
	local down = workspace:Raycast(at + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0), rays)
	if not down then
		return nil, "There is no floor there."
	end
	local base = down.Position
	if not look then -- along the nearest wall
		local best = 1e9
		for i = 0, 15 do
			local way = Vector3.new(math.cos(i * math.pi / 8), 0, math.sin(i * math.pi / 8))
			local hit = workspace:Raycast(base + Vector3.new(0, 3, 0), way * 45, rays)
			if hit and hit.Distance < best and abs(hit.Normal.Y) < 0.3 then
				best, look = hit.Distance, hit.Normal
			end
		end
		if not look then
			return nil, "There are no walls round that spot."
		end
	end
	local flat = Vector3.new((look :: Vector3).X, 0, (look :: Vector3).Z).Unit
	local frame = CFrame.lookAt(base, base + flat)
	local function world(x, y, z): Vector3
		return frame * Vector3.new(x, y, z)
	end
	local function way(x, z): Vector3
		return frame * Vector3.new(x, 0, z) - base
	end

	-- everywhere you can walk to
	local walk, list, n = {}, { Room.at(0, 0) }, 1
	walk[list[1]] = true
	local gone = {} -- [square * 4 + side]: a wall between two squares
	while n <= #list do
		local c = list[n]
		n += 1
		if n % 200 == 0 then
			pause()
		end
		local x, z = Room.spot(c)
		if abs(x) >= (N - 1) * Q or abs(z) >= (N - 1) * Q or #list > MOST then
			break
		end
		for s, d in SIDES do
			local X, Z = x + d[1] * Q, z + d[2] * Q
			local to = Room.at(X, Z)
			if walk[to] then
				continue
			end
			local step, bx, bz = way(d[1] * 0.6, d[2] * 0.6), x - d[1] * 0.06, z - d[2] * 0.06 -- from a little behind and a little too far: a ray that starts in a wall goes through it
			if workspace:Raycast(world(bx, 1, bz), step, rays) or workspace:Raycast(world(bx, 4, bz), step, rays) then
				gone[c * 4 + s - 1] = true
				continue
			end
			local hit = workspace:Raycast(world(X, 3.6, Z), Vector3.new(0, -4.4, 0), rays)
			if hit and abs(hit.Position.Y - base.Y) < 0.7 and hit.Normal.Y > 0.7 then
				walk[to] = true
				table.insert(list, to)
			end
		end
	end

	-- the room: wherever a square wider than a door fits, joined to where it began
	local sum = table.create((W + 1) * (W + 1), 0)
	local function total(i0, i1, j0, j1): number -- walkable squares from i0 to i1 and j0 to j1
		i0, j0, i1, j1 = max(i0, 0), max(j0, 0), min(i1, W - 1) + 1, min(j1, W - 1) + 1
		return sum[i1 * (W + 1) + j1 + 1] - sum[i0 * (W + 1) + j1 + 1] - sum[i1 * (W + 1) + j0 + 1] + sum[i0 * (W + 1) + j0 + 1]
	end
	local function add(of) -- sums over all squares above and to the left
		for i = 1, W do
			for j = 1, W do
				local k = i * (W + 1) + j + 1
				sum[k] = sum[k - 1] + sum[k - W - 1] - sum[k - W - 2] + (if of[(i - 1) * W + j] then 1 else 0)
			end
		end
	end
	local inside, e
	for _, half in if #list > 3600 then { 11, 7, 5 } else { 7, 5 } do -- 7.5 studs, 5.5 for little rooms, 11.5 where everything is big, doors too
		add(walk)
		local function wide(c)
			local i, j = (c - 1) // W, (c - 1) % W
			return total(i - half, i + half, j - half, j + half) == (2 * half + 1) ^ 2
		end
		local first
		for _, c in list do
			local x, z = Room.spot(c)
			if x * x + z * z < 100 and wide(c) then
				first = c
				break
			end
		end
		if first then
			local core, todo = { [first] = true }, { first }
			while #todo > 0 do
				local c = table.remove(todo) :: number
				for _, d in SIDES do
					local to = c + d[1] * W + d[2]
					if walk[to] and not core[to] and wide(to) then
						core[to] = true
						table.insert(todo, to)
					end
				end
			end
			local n2 = 0
			for _ in core do
				n2 += 1
			end
			if half == 11 and n2 < 1200 then
				continue -- not a hall
			end
			add(core)
			inside, e = {}, half
			break
		end
	end
	if not inside then
		return nil, "That spot is too narrow to furnish. Choose the middle of a room."
	end
	pause()
	for _, c in list do
		local i, j = (c - 1) // W, (c - 1) % W
		if total(i - e, i + e, j - e, j + e) > 0 then
			inside[c] = true
		end
	end
	-- what is left over: a doorway if it leads somewhere, otherwise a nook of the room
	local seen, doors = {}, {}
	for _, c in list do
		if inside[c] or seen[c] then
			continue
		end
		local part, k = { c }, 1
		seen[c] = true
		while k <= #part do
			for _, d in SIDES do
				local to = part[k] + d[1] * W + d[2]
				if walk[to] and not inside[to] and not seen[to] then
					seen[to] = true
					table.insert(part, to)
				end
			end
			k += 1
		end
		local touch = 0
		for _, p in part do
			for _, d in SIDES do
				touch += if inside[p + d[1] * W + d[2]] then 1 else 0
			end
		end
		if #part < 40 or #part < 80 and #part < touch * 4 then
			for _, p in part do
				inside[p] = true
			end
			continue
		end
		-- its edge with the room, in pieces that hang together
		local edge = {}
		for _, p in part do
			for _, d in SIDES do
				local to = p + d[1] * W + d[2]
				if inside[to] then
					edge[to] = d
				end
			end
		end
		for start in edge do
			local run, r = { start }, 1
			local x, z = 0, 0
			local first = edge[start]
			edge[start] = nil
			while r <= #run do
				local p = run[r]
				local px, pz = Room.spot(p)
				x, z = x + px, z + pz
				for i = -2, 2 do
					for j = -2, 2 do
						local to = p + i * W + j
						if edge[to] and edge[to][1] == first[1] and edge[to][2] == first[2] then
							edge[to] = nil
							table.insert(run, to)
						end
					end
				end
				r += 1
			end
			if #run >= 4 then
				table.insert(doors, { x = x / #run, z = z / #run, nx = first[1], nz = first[2], w = #run * Q, beyond = #part })
			end
		end
	end

	local room: any = { frame = frame, y = base.Y, inside = inside, walk = walk, list = {}, doors = doors, walls = {}, glass = {}, building = building }
	local x0, x1, z0, z1 = 1e9, -1e9, 1e9, -1e9
	for _, c in list do
		if inside[c] then
			table.insert(room.list, c)
			local x, z = Room.spot(c)
			x0, x1, z0, z1 = min(x0, x), max(x1, x), min(z0, z), max(z1, z)
		end
	end
	room.area = #room.list * Q * Q
	room.box = { x0 - Q / 2, x1 + Q / 2, z0 - Q / 2, z1 + Q / 2 }
	local shut, drop = 0, 0 -- how much of its edge is a wall, and how much just ends
	for _, c in room.list do
		for s, d in SIDES do
			if gone[c * 4 + s - 1] then
				shut += 1
			elseif not walk[c + d[1] * W + d[2]] then
				drop += 1
			end
		end
	end
	if #list > MOST and room.area > 1500 or room.area > 3600 or drop > shut then
		return nil, "That isn't a closed room: it goes on for too long. Stand it between walls, with openings up to 7 studs wide."
	elseif room.area < 50 then
		return nil, "That room is too small to furnish."
	end
	local mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
	local up = workspace:Raycast(world(mx, 3, mz), Vector3.new(0, 40, 0), rays)
	room.high = if up then up.Position.Y - base.Y else 40

	-- the walls: a point every half stud, and the way into the room
	local wide, deep = x1 - x0 + Q, z1 - z0 + Q
	room.round = abs(wide - deep) < 2.6 and room.area > 0.7 * wide * deep
	for _, x in { x0 + Q, x1 - Q } do
		for _, z in { z0 + Q, z1 - Q } do
			room.round = room.round and not inside[Room.at(x, z)] -- it has no corners
		end
	end
	if room.round then
		local n2 = floor(math.pi * wide / Q)
		for i = 0, n2 - 1 do
			local nx, nz = -math.cos(i / n2 * 2 * math.pi), -math.sin(i / n2 * 2 * math.pi)
			local hit = workspace:Raycast(world(mx, 3, mz), way(-nx, -nz) * wide, rays)
			if hit and hit.Distance < wide * 0.75 then
				table.insert(room.walls, { x = mx - nx * hit.Distance, z = mz - nz * hit.Distance, nx = nx, nz = nz })
			end
		end
	else
		for _, c in room.list do
			for s, d in SIDES do
				if gone[c * 4 + s - 1] then
					local x, z = Room.spot(c)
					local hit = workspace:Raycast(world(x - d[1] * 0.06, 3, z - d[2] * 0.06), way(d[1], d[2]) * 1.5, rays)
					if hit and abs(hit.Normal.Y) < 0.3 then
						local p, q = frame:PointToObjectSpace(hit.Position), frame:VectorToObjectSpace(hit.Normal)
						local long = math.sqrt(q.X * q.X + q.Z * q.Z)
						table.insert(room.walls, { x = p.X, z = p.Z, nx = q.X / long, nz = q.Z / long })
					end
				end
			end
		end
	end

	-- windows, and walls that end below head height
	local skins = looks(building)
	room.blind = #skins == 0
	for i, w in room.walls do
		if i % 20 == 0 then
			pause()
		end
		local open = false
		for _, y in { 4.4, 6.4 } do
			local from, to = world(w.x + w.nx, y, w.z + w.nz), way(-w.nx, -w.nz) * 3
			if #skins > 0 then
				local hit = false
				for _, s in skins do
					local o, d = s.frame:PointToObjectSpace(from), s.frame:VectorToObjectSpace(to)
					hit = hit or s.mesh:RaycastLocal(Vector3.new(o.X * s.k.X, o.Y * s.k.Y, o.Z * s.k.Z), Vector3.new(d.X * s.k.X, d.Y * s.k.Y, d.Z * s.k.Z)) ~= nil
				end
				open = open or not hit
			else
				local hit = workspace:Raycast(from, to, rays)
				open = open or not hit or hit.Instance.Transparency > 0.1 and hit.Instance.Transparency < 0.99
			end
		end
		if open then
			for a = -1, 1 do
				for b = 0, 2 do
					room.glass[Room.at(w.x + w.nx * (b * Q + 0.25) - w.nz * a * Q, w.z + w.nz * (b * Q + 0.25) + w.nx * a * Q)] = true
				end
			end
		end
	end
	for _, s in skins do
		s.mesh:Destroy()
	end
	return room, nil
end

return Room
