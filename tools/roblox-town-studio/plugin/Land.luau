--!native
--!optimize 2
-- The ground a town stands on: reads the land that is there, and works out how high the land must be under the finished town.
-- Heights are kept per voxel column: N by N, 4 studs apart, the first one 2 studs in from the corner of the square.
local L = require(script.Parent.Lists)
local S = L.town
local Land = {}
Land.N, Land.CELL = 112, 4
local N, AREA, GN, CELL = Land.N, 224, 225, 4
local floor, min, max = math.floor, math.min, math.max

-- The height at any place, from column heights
local function between(H: { number }, x: number, z: number): number
	local u, v = math.clamp((x + AREA - 2) / CELL, 0, N - 1.001), math.clamp((z + AREA - 2) / CELL, 0, N - 1.001)
	local i, j = floor(u), floor(v)
	local p, q, k = u - i, v - j, j * N + i + 1
	return (H[k] * (1 - p) + H[k + 1] * p) * (1 - q) + (H[k + N] * (1 - p) + H[k + N + 1] * p) * q
end
function Land.wild(H: { number }): (number, number) -> number
	return function(x, z)
		return between(H, x, z)
	end
end

-- How high the land must be, so that it never comes through the paving or into a room, and meets everything else closely
function Land.under(p: any): { number }
	local H = table.create(N * N)
	for j = 0, N - 1 do
		for i = 0, N - 1 do
			H[j * N + i + 1] = p.G[(j * 2 + 1) * GN + i * 2 + 2]
		end
	end
	local top, PD, SH = table.create(GN * GN, math.huge), p.PD, p.SH
	for j = 1, GN - 2 do
		for i = 1, GN - 2 do
			local k = j * GN + i + 1
			local h = if PD[k] < 0.4 then SH[k] - 0.45 else p.G[k] + 0.7
			if PD[k] >= 0.4 then -- right beside paving: not higher than the paving
				for _, n in { k - 1, k + 1, k - GN, k + GN, k - GN - 1, k - GN + 1, k + GN - 1, k + GN + 1 } do
					h = if PD[n] < 0.4 then min(h, SH[n] - 0.45) else h
				end
			end
			top[k] = h
		end
	end
	for _ = 1, 12 do
		for j = 1, GN - 2 do
			L.pulse()
			for i = 1, GN - 2 do
				local k = j * GN + i + 1
				local u, v = (i - 1) / 2, (j - 1) / 2
				local a, b = min(N - 2, floor(u)), min(N - 2, floor(v))
				local x, z, n = u - a, v - b, b * N + a + 1
				local w1, w2, w3, w4 = (1 - x) * (1 - z), x * (1 - z), (1 - x) * z, x * z
				local over = H[n] * w1 + H[n + 1] * w2 + H[n + N] * w3 + H[n + N + 1] * w4 - top[k]
				if over > 0 then
					local c = over / (w1 * w1 + w2 * w2 + w3 * w3 + w4 * w4)
					H[n] -= c * w1
					H[n + 1] -= c * w2
					H[n + N] -= c * w3
					H[n + N + 1] -= c * w4
				end
			end
		end
	end
	return H
end

-- Column heights as text for the saved town, to a sixteenth of a stud, and back
function Land.write(H: { number }): string
	local out = table.create(#H)
	for i, h in H do
		local v = math.clamp(floor(h * 16 + 0.5) + 131072, 0, 262143)
		out[i] = string.char(48 + v // 4096, 48 + v // 64 % 64, 48 + v % 64)
	end
	return table.concat(out)
end
function Land.read(text: any): { number }?
	if type(text) ~= "string" or #text ~= N * N * 3 then
		return nil
	end
	local H = table.create(N * N)
	for i = 0, N * N - 1 do
		local a, b, c = string.byte(text, i * 3 + 1, i * 3 + 3)
		H[i + 1] = ((a - 48) * 4096 + (b - 48) * 64 + c - 48 - 131072) / 16
	end
	return H
end

return Land
