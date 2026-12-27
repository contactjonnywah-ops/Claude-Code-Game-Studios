-- Every open building of a town is measured and furnished. THEME, SEED, FROM, STEP: which town, and which of its buildings.
local Town, Room, Layout, Pieces = loaded.Town, loaded.Room, loaded.Layout, loaded.Pieces local S = Town.S local said, n = {}, 0
local function rect(o) local p = Pieces.get(o.id) return { x = o.x, z = o.z, nx = o.nx, nz = o.nz, w = p.w / 2 - 0.2, d = p.d / 2 - 0.2 } end
local function near(r, x, z) local dx, dz = x - r.x, z - r.z local u, v = dx * r.nz - dz * r.nx, dx * r.nx + dz * r.nz return math.max(math.abs(u) - r.w, math.abs(v) - r.d) end -- how far outside of it
local function meet(a, b) for i = -4, 4 do for j = -4, 4 do local u, v = i / 4 * a.w, j / 4 * a.d if near(b, a.x + a.nz * u + a.nx * v, a.z - a.nx * u + a.nz * v) < 0 then return true end end end return false end
local function check(name, room, keeper, list, roomy)
	local solid = {} for _, o in list do local p = Pieces.get(o.id) if not p.walk then local r = rect(o) for _, other in solid do assert(not meet(r, other[1]) and not meet(other[1], r), `{name}: {o.id} stands in {other[2]}`) end table.insert(solid, { r, o.id }) assert(near(r, keeper.x, keeper.z) > 1.2, `{name}: {o.id} stands on the keeper`)
		for _, s in { -1, 1 } do for _, t in { -1, 1 } do assert(roomy(r.x + r.nz * s * r.w + r.nx * t * r.d, r.z - r.nx * s * r.w + r.nz * t * r.d), `{name}: {o.id} stands in a wall`) end end end assert(p.h + (p.y or 0) <= room.high + 0.6) end
	-- someone two studs wide walks from every door to the keeper
	for _, d in room.doors do local seen, todo, found = {}, { { d.x + d.nx, d.z + d.nz } }, false while #todo > 0 and not found do local c = table.remove(todo) found = math.abs(c[1] - keeper.x) < 1.2 and math.abs(c[2] - keeper.z) < 1.2
		for _, s in { { 0.5, 0 }, { -0.5, 0 }, { 0, 0.5 }, { 0, -0.5 } } do local x, z = c[1] + s[1], c[2] + s[2] local k = math.round(x * 2) * 1000 + math.round(z * 2) if not seen[k] and roomy(x, z) then local fine = true for _, r in solid do fine = fine and near(r[1], x, z) > 0.8 end if fine then seen[k] = true table.insert(todo, { x, z }) end end end end
		assert(found, `{name}: the door at {d.x} {d.z} is blocked`) end
	return #solid
end
if THEME == "parts" then -- a house of ordinary parts, turned, with a door, a window gap and a glass window: 24 by 18 inside, 10 high
	local at = frame(vec(50, 20, 80), 0.7) local function wall(x, y, z, w, h, d, more) local p = thing("Part", "Wall", workspace, vec(0, 0, 0), vec(w, h, d), more) p.CFrame = at * CFrame.new(x, y, z) local c = p.CFrame local r, u = c.RightVector, c.UpVector addBlock({ x = c.Position.X, y = c.Position.Y, z = c.Position.Z, w = w, h = h, d = d, r = { r.X, r.Y, r.Z }, u = { u.X, u.Y, u.Z }, part = p }) end
	wall(0, -0.5, 0, 60, 1, 60) wall(-12.5, 5, 0, 1, 10, 20) wall(0, 5, -9.5, 26, 10, 1) wall(-7.5, 5, 9.5, 11, 10, 1) wall(7.5, 5, 9.5, 11, 10, 1) wall(0, 8.5, 9.5, 4, 3, 1) wall(0, 10.5, 0, 26, 1, 20)
	wall(12.5, 1.5, 0, 1, 3, 20) wall(12.5, 9, 0, 1, 2, 20) wall(12.5, 5.5, -7, 1, 5, 6) wall(12.5, 5.5, 7, 1, 5, 6) wall(12.5, 5.5, 0, 0.2, 5, 8, { Transparency = 0.6 })
	for _, spot in { vec(2, 0, 1), vec(-8, 0, -5) } do for seed = 1, 6 do local room, why = Room.scan(at * spot, nil, {}, nil, function() end) assert(room, why)
		assert(math.abs(room.area - 24 * 18) < 30, `{room.area} square studs`) assert(#room.doors == 1 and math.abs(room.doors[1].w - 4) < 1.1, `{#room.doors} doors`) assert(math.abs(room.high - 10) < 0.1 and room.blind and not room.round)
		local keeper, back = Layout.keeper(room, false), nil local function out(x, z) return at:PointToObjectSpace(room.frame * vec(x, 0, z)) end local k = out(keeper.x, keeper.z) assert(k.Z < -4 and math.abs(k.X) < 1, `keeper at {k.X} {k.Z}`)
		local glass = 0 for c in room.glass do local p = out(Room.spot(c)) assert(p.X > 9 and math.abs(p.Z) < 6 or p.X > 9 and math.abs(p.Z) < 11, `glass at {p.X} {p.Z}`) glass += 1 end assert(glass > 20)
		local kind = L_KINDS[(seed * 5) % #L_KINDS + 1] local list = Layout.plan(room, kind, 0.7, keeper, S.rng(seed), function() end) assert(#list > 5, kind)
		n += check(kind, room, keeper, list, function(x, z) local p = out(x, z) return math.abs(p.X) < 12 and math.abs(p.Z) < 9 end)
		for _, o in list do local p, q = Pieces.get(o.id), out(o.x, o.z) assert(not (p.h > 3.8 and p.place ~= "hang" and q.X > 10 and math.abs(q.Z) < 3), `{o.id} stands before the window`) end end end
	local room, why = Room.scan(at * vec(0, 0, 20), nil, {}, nil, function() end) assert(room == nil and why, "outside is a room") assert(select(2, Room.scan(vec(500, 0, 500), nil, {}, nil, function() end)) == "There is no floor there.")
	return `rooms made of parts: {n} pieces stand clear`
end
local town = Town.new() town.q.theme, town.q.seed = THEME, SEED local plan, turn = Town.plan(town), -1
for _, b in plan.plots do if b.rooms and b.rooms.keeper and b.open then turn += 1 if turn % STEP == FROM then
	local piece = Town.draw(town, plan, b.id)[1] clearBlocks() for _, x in piece.boxes do addBlock(x) end local name = Town.nameOf(b)
	local model = make("Model") for _, c in piece.chunks do if not c.glow then local m = make("MeshPart") m.CFrame, m.Size, m.MeshSize, m.MeshContent, m.CanQuery = CFrame.new(0, 0, 0), vec(1, 1, 1), vec(1, 1, 1), c, false m.Parent = model end end
	local k = piece.spots[1] local f = frame(vec(k.x, k.y + 0.1, k.z), k.turn) local room, why = Room.scan(f.Position, f.LookVector, {}, model, function() end) assert(room, `{name}: {why}`) assert(not room.blind and next(room.glass), name)
	local o, ex, ez = S.world2(b, 0, 0), S.world2(b, 1, 0), S.world2(b, 0, 1) local function roomy(x, z, m) local p = room.frame * vec(x, 0, z) local dx, dz = p.X - o[1], p.Z - o[2] return S.roomy(b.rooms, dx * (ex[1] - o[1]) + dz * (ex[2] - o[2]), dx * (ez[1] - o[1]) + dz * (ez[2] - o[2]), m or -0.45) end
	for _, c in room.list do local x, z = Room.spot(c) if not roomy(x, z) then local p = room.frame * vec(x, 0, z) error(`{name}: the room goes through a wall at {x} {z}; box {table.concat(room.box, " ")} posts {#b.rooms.posts} s {b.rooms.s}`) end end assert(#room.doors > 0, `{name}: no door`)
	local keeper = Layout.keeper(room, true) for full = 0.3, 1, 0.7 do local list = Layout.plan(room, Layout.kindFor(name), full, keeper, S.rng(b.seed), function() end) local solid = check(name, room, keeper, list, roomy) n += solid
		if full == 1 then table.insert(said, `{name} {math.round(room.area)}: {#list}`) assert(solid >= (if room.area < 130 then 2 elseif room.area < 210 then 3 else 4), `{name}: {solid} pieces`) local twice = Layout.plan(room, Layout.kindFor(name), full, keeper, S.rng(b.seed), function() end) assert(#twice == #list) for i, x in list do assert(twice[i].id == x.id and twice[i].x == x.x) end end end
end end end
return `{THEME} {SEED}: {n} pieces stand clear ({table.concat(said, ", ")})`
