-- Rays against turned boxes and meshes, on top of ../../wildbound-plugins/test_studio.luau. blocks: { x, y, z, w, h, d, r, u, part? }, like Town Studio's Solid.
local blocks, grid = {}, {} local BIN = 8
local function addBlock(b)
	local r, u = b.r, b.u b.n = { r[2] * u[3] - r[3] * u[2], r[3] * u[1] - r[1] * u[3], r[1] * u[2] - r[2] * u[1] }
	local ex, ez = (math.abs(r[1]) * b.w + math.abs(u[1]) * b.h + math.abs(b.n[1]) * b.d) / 2, (math.abs(r[3]) * b.w + math.abs(u[3]) * b.h + math.abs(b.n[3]) * b.d) / 2
	for i = (b.x - ex) // BIN, (b.x + ex) // BIN do for j = (b.z - ez) // BIN, (b.z + ez) // BIN do local k = i * 4096 + j grid[k] = grid[k] or {} table.insert(grid[k], b) end end table.insert(blocks, b)
end
local function clearBlocks() blocks, grid = {}, {} end
local function rayBox(b, o, d, best) -- slabs
	local px, py, pz = o.X - b.x, o.Y - b.y, o.Z - b.z local t0, t1, face, sign = 0, best, nil, 1
	for k = 1, 3 do local a, half = if k == 1 then b.r elseif k == 2 then b.u else b.n, (if k == 1 then b.w elseif k == 2 then b.h else b.d) / 2
		if b.round and k > 1 then half = half * 0.97 end -- a pillar: near enough
		local p, v = px * a[1] + py * a[2] + pz * a[3], d.X * a[1] + d.Y * a[2] + d.Z * a[3]
		if math.abs(v) < 1e-9 then if math.abs(p) > half then return nil end
		else local e0, e1 = (-half - p) / v, (half - p) / v local s = -1 if e0 > e1 then e0, e1, s = e1, e0, 1 end if e0 > t0 then t0, face, sign = e0, a, s end if e1 < t1 then t1 = e1 end if t0 > t1 then return nil end end end
	if not face then return nil end return t0, face, sign -- from inside: no hit, as in Roblox
end
local casts = 0
local function inside(part, list) while part do if table.find(list, part) then return true end part = part.Parent end return false end
function methods:Raycast(from, d, params) casts += 1 local best, hit, face, sign = 1, nil, nil, nil local seen = {}
	local skip = params and params.FilterDescendantsInstances or {}
	for i = math.min(from.X, from.X + d.X) // BIN, math.max(from.X, from.X + d.X) // BIN do for j = math.min(from.Z, from.Z + d.Z) // BIN, math.max(from.Z, from.Z + d.Z) // BIN do for _, b in grid[i * 4096 + j] or {} do if not seen[b] then seen[b] = true
		if not (b.part and (inside(b.part, skip) or not b.part:IsDescendantOf(workspace))) then local t, a, s = rayBox(b, from, d, best) if t and t < best then best, hit, face, sign = t, b, a, s end end end end end end
	if not hit then return nil end return { Position = from + d * best, Distance = d.Magnitude * best, Normal = vec(face[1] * sign, face[2] * sign, face[3] * sign), Instance = hit.part or { Transparency = 1 } }
end
-- A mesh to cast rays at: corners and tris as in Shape
local function meshOf(chunk) local m = {} function m:Destroy() end
	function m:RaycastLocal(o, d) local V, T = chunk.corners, chunk.tris
		for i = 1, #T, 3 do local a, b, c = V[T[i]], V[T[i + 1]], V[T[i + 2]]
			local e1x, e1y, e1z, e2x, e2y, e2z = b[1] - a[1], b[2] - a[2], b[3] - a[3], c[1] - a[1], c[2] - a[2], c[3] - a[3]
			local px, py, pz = d.Y * e2z - d.Z * e2y, d.Z * e2x - d.X * e2z, d.X * e2y - d.Y * e2x local det = e1x * px + e1y * py + e1z * pz
			if math.abs(det) > 1e-9 then local tx, ty, tz = o.X - a[1], o.Y - a[2], o.Z - a[3] local u = (tx * px + ty * py + tz * pz) / det
				if u >= 0 and u <= 1 then local qx, qy, qz = ty * e1z - tz * e1y, tz * e1x - tx * e1z, tx * e1y - ty * e1x local v = (d.X * qx + d.Y * qy + d.Z * qz) / det
					if v >= 0 and u + v <= 1 then local t = (e2x * qx + e2y * qy + e2z * qz) / det if t >= 0 and t <= 1 then return i end end end end end
		return nil end return m end
V.__unm = function(a) return a * -1 end V.__div = function(a, b) return a * (1 / b) end Vector3.one, Vector3.zero = vec(1, 1, 1), vec(0, 0, 0)
do local index = V.__index V.__index = function(v, k) if k == "Unit" then return v * (1 / v.Magnitude) end return index(v, k) end end
CFrame.lookAt = function(a, b) local d = b - a assert(d.Magnitude > 0.5) return frame(a, math.atan2(-d.X, -d.Z)) end
do local old = C.__index C.__index = function(c, k)
	if k == "PointToObjectSpace" or k == "VectorToObjectSpace" then return function(_, p) local d, s, o = if k == "PointToObjectSpace" then p - c.Position else p, math.sin(c.a), math.cos(c.a) return vec(d.X * o - d.Z * s, d.Y, d.X * s + d.Z * o) end end
	return old(c, k) end end
Vector3.zAxis = vec(0, 0, 1) do local index = V.__index V.__index = function(v, k) if k == "Dot" then return function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end end return index(v, k) end end
services.AssetService = { CreateEditableMeshAsync = function(_, c) return meshOf(c) end }
function methods:IsDescendantOf(o) local p = self.Parent while p do if p == o then return true end p = p.Parent end return false end
local Content = { fromObject = function(o) return { object = assert(o) } end, fromUri = function(u) return { uri = u } end }
