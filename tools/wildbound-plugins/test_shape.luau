-- Caves as the game's own CaveGen makes them (KIT), in place of the stand-in's land: SHAPE(def) puts one in the way of every ray
local function SHAPE(def)
	local dx, dz = math.cos(math.rad(def.angle)), math.sin(math.rad(def.angle))
	local function land(x, z) return def.y + math.clamp((x - def.x) * dx + (z - def.z) * dz - 8, 0, 45) end -- a hill behind the mouth
	local gen = CAVEGEN() local plan = gen.plan(def, land) local f = gen.field(plan, land, function() end) gen.spots(plan, f)
	local open, nx, ny, nz, floor = f.open, f.nx, f.ny, f.nz, math.floor
	local function clear(x, y, z) -- studs into the open; under 0 is rock
		local a, b, c = (x - f.x0) / 4 + 0.5, (y - f.y0) / 4 + 0.5, (z - f.z0) / 4 + 0.5 local i, j, k = floor(a), floor(b), floor(c) a -= i b -= j c -= k
		local out = y - land(x, z) if i < 1 or j < 1 or k < 1 or i >= nx or j >= ny or k >= nz then return out end
		local n = ((i - 1) * ny + j - 1) * nz + k local m = n + nz local p, q = n + ny * nz, m + ny * nz
		local function row(at) return open[at] + (open[at + 1] - open[at]) * c end
		local low, high = row(n) + (row(p) - row(n)) * a, row(m) + (row(q) - row(m)) * a
		return math.max(out, low + (high - low) * b) end
	function methods:Raycast(from, d, params)
		assert(params.FilterDescendantsInstances[1] == workspace.Terrain) local far = d.Magnitude local ux, uy, uz = d.X / far, d.Y / far, d.Z / far local t, x, y, z = 0, from.X, from.Y, from.Z
		local now = clear(x, y, z) if now < -0.3 then return if STRICT then error("a ray starts inside rock", 2) else nil end
		local before = 0
		while t < far do before = t t = math.min(far, t + math.clamp(now * 0.5, 0.3, 2)) now = clear(x + ux * t, y + uy * t, z + uz * t)
			if now <= 0 then for _ = 1, 6 do local mid = (before + t) / 2 if clear(x + ux * mid, y + uy * mid, z + uz * mid) <= 0 then t = mid else before = mid end end
				local p = vec(x + ux * t, y + uy * t, z + uz * t) local n = vec(clear(p.X + 1, p.Y, p.Z) - clear(p.X - 1, p.Y, p.Z), clear(p.X, p.Y + 1, p.Z) - clear(p.X, p.Y - 1, p.Z), clear(p.X, p.Y, p.Z + 1) - clear(p.X, p.Y, p.Z - 1))
				return { Position = p, Normal = n * (1 / math.max(n.Magnitude, 1e-6)), Distance = t, Instance = workspace.Terrain, Material = Enum.Material.Rock } end end
		return nil end
	return plan, clear
end
