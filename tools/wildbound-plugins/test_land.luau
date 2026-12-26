-- Land that can be written, on top of test_studio.luau: LAND says how it starts, `store` holds what was written since.
local store = {} -- "x,y,z" in voxels -> { slot, solid, water }
local BASE = {} -- the slot a plain material lands in, for plugins that write materials
local function voxel(x, y, z)
	local own = store[`{x},{y},{z}`] if own then return own end
	local h, w = LAND.height(x * 4 + 2, z * 4 + 2), LAND.water(x * 4 + 2, z * 4 + 2)
	local solid = math.clamp((h - 2 - y * 4) / 4, 0, 1)
	return { if solid > 0 then LAND.slot(x * 4 + 2, z * 4 + 2) else 0, solid, if solid < 1 and w and y * 4 < w then 1 else 0 }
end
local function each(r, f) for a = 1, (r.b.X - r.a.X) / 4 do for y = 1, (r.b.Y - r.a.Y) / 4 do for c = 1, (r.b.Z - r.a.Z) / 4 do f(a, y, c, r.a.X / 4 + a - 1, r.a.Y / 4 + y - 1, r.a.Z / 4 + c - 1) end end end end
local COLUMN = { SolidMaterialIndex = 1, SolidOccupancy = 2, LiquidOccupancy = 3 }
function methods:ReadVoxelChannels(r, size, names) assert(size == 4 and (r.b.X - r.a.X) <= 256 and (r.b.Z - r.a.Z) <= 256, "read in strips") for _, e in { r.a, r.b } do assert(e.X % 4 == 0 and e.Y % 4 == 0 and e.Z % 4 == 0, "not on the grid") end
	local out = { Size = r } for _, name in names do out[name] = {} end
	each(r, function(a, y, c, i, j, k) local v = voxel(i, j, k) for _, name in names do local t = out[name] t[a] = t[a] or {} t[a][y] = t[a][y] or {} t[a][y][c] = v[COLUMN[name]] end end) return out end
function methods:WriteVoxelChannels(r, size, ch) assert(size == 4 and undo.open and not ch.Size, "written outside an undo step") assert(not (ch.SolidMaterial and ch.SolidMaterialIndex)) local s = ch.SolidMaterialIndex or ch.SolidMaterial
	each(r, function(a, y, c, i, j, k) local v = s[a][y][c] if type(v) == "string" then v = if v == "Material.Air" then 0 else assert(BASE[v:sub(10)], v) end assert(v == 0 or v >= 2 and v <= 63) local f, w = ch.SolidOccupancy[a][y][c], ch.LiquidOccupancy[a][y][c] assert(f >= 0 and f <= 1 and (f > 0) == (v > 0), `slot {v} with {f}`)
		local was = voxel(i, j, k) if was[1] ~= v or was[2] ~= f or was[3] ~= w then store[`{i},{j},{k}`] = { v, f, w } end end) end
local function count() local n = {} for _, v in store do n[v[1]] = (n[v[1]] or 0) + 1 end return n end
