--!optimize 2
--[[
	Cuts what the generator draws into blocks of 24 studs, so that one new wall means one new mesh, and hands each over the way Build.luau wants it.
	Doors and gates stay apart from the rest, because they turn. Nothing here touches the place.
]]
local L, Shape, Solid = require(script.Parent.Lists), require(script.Parent.Shape), require(script.Parent.Solid)
local S = L.town
local House = {}
House.BLOCK = 24 -- studs: smaller blocks are made again sooner, larger ones are fewer parts
local FLOATS, VERSION = 19, 1 -- raise VERSION when blocks look different, so that old ones are made again
Shape.FLOATS = FLOATS
Shape.CELLS = { wood = { 0, 0, 2 }, stone = { 2, 0, 2 }, plaster = { 0, 2, 2 } }

local function blockOf(x: number, y: number, z: number): string
	return `{x // House.BLOCK} {y // House.BLOCK} {z // House.BLOCK}`
end
local function checksum(a: number, text: string): number
	for i = 1, #text, 4 do
		local p, q, r, s = string.byte(text, i, i + 3)
		a = (a * 31 + p + (q or 0) * 256 + (r or 0) * 65536 + (s or 0) * 16777216) % 1125899906842597
	end
	return a
end

-- One leaf's corners turned about its hinge
local function swung(v: { number }, x: number, z: number, turn: number): { number }
	local out, c, s = table.clone(v), math.cos(turn), math.sin(turn)
	for i = 0, #v - 1, FLOATS do
		local a, b, n, m = v[i + 1] - x, v[i + 3] - z, v[i + 4], v[i + 6]
		out[i + 1], out[i + 3], out[i + 4], out[i + 6] = x + a * c - b * s, z + a * s + b * c, n * c - m * s, n * s + m * c
	end
	return out
end

local function into(mats: any, name: string, v: { number }, t: { number })
	mats[name] = mats[name] or { v = {}, i = {} }
	local to = mats[name]
	local from = #to.v // FLOATS
	table.move(v, 1, #v, #to.v + 1, to.v)
	for _, i in t do
		table.insert(to.i, i + from)
	end
end
local function meshes(mats: any): { any }
	local glass = mats.glass
	mats.glass = nil
	local chunks = Shape.meshes({ mats = mats }, {})
	if glass then
		for _, chunk in Shape.meshes({ mats = { plain = glass } }, {}) do
			chunk.glass, chunk.glow = true, false
			table.insert(chunks, chunk)
		end
	end
	return chunks
end

-- The leaves of one drawing: { { x, z, turn, mats } }
local function leavesOf(kit: any): { any }
	local list, known = {}, {}
	for _, e in L.entries(kit.mats) do
		local name, q = e[1], e[2]
		for k = 1, #q.i, 3 do
			local h = q.i[k] * 3
			local x, z, turn = q.h[h + 1], q.h[h + 2], q.h[h + 3]
			local key = `{math.round(x * 50)} {math.round(z * 50)} {math.sign(turn)}`
			local leaf = known[key]
			if not leaf then
				leaf = { x = x, z = z, turn = turn, tris = {} }
				known[key] = leaf
				table.insert(list, leaf)
			end
			leaf.tris[name] = leaf.tris[name] or {}
			table.move(q.i, k, k + 2, #leaf.tris[name] + 1, leaf.tris[name])
		end
	end
	return list
end

--[[
	list: the pieces. was: what House.blocks returned last time, to draw only what is new. Returns { drawn, blocks = { [id] = { id, key, make } } }.
	bare: leave the hidden boxes out.
	make() gives { name, id, key, chunks, boxes, lamps, smoke, spots, leaves }; blocks with an equal key are equal.
]]
function House.blocks(list: any, was: any, ground: (number, number) -> number, bare: boolean?): any
	local drawn = S.assemble(list, if was then was.drawn else L.map(), 0, ground).built
	local ix = S.indexed(list)
	local blocks = {}
	local thin = {} -- units whose drawing was thrown away, by block
	local function block(id)
		if not blocks[id] then
			blocks[id] = { id = id, sum = VERSION, units = {}, boxes = {} }
		end
		return blocks[id]
	end
	for _, e in L.entries(drawn) do
		local id, unit = e[1], e[2]
		if unit.block == nil then
			local _, first = next(unit.kit.mats)
			unit.block = if first and #first.v > 0 then blockOf(first.v[1], unit.y, first.v[3]) else false
		end
		if unit.block then
			local b = block(unit.block)
			if unit.thin then
				thin[b] = thin[b] or {}
				table.insert(thin[b], id)
			end
			local piece = if string.sub(id, 1, 1) == "d" then L.get(ix.at, string.sub(id, 2)) else nil
			unit.sum = unit.sum or checksum(7, unit.key)
			b.sum = (b.sum * 131 + unit.sum + (if piece and piece.open then 1 else 0)) % 1125899906842597
			table.insert(b.units, { unit = unit, piece = piece })
		end
	end
	for _, box in if bare then {} else Solid.boxes(list, ground) do
		local b = block(blockOf(box.x, box.y, box.z))
		for _, v in { box.x, box.y, box.z, box.w, box.h, box.d } do
			b.sum = (b.sum * 31 + math.round(v * 16) % 65536) % 1125899906842597
		end
		table.insert(b.boxes, box)
	end
	local again = false
	for _, b in blocks do
		b.key = `{string.format("%d", b.sum)} {#b.units} {#b.boxes}`
		if thin[b] and was.blocks[b.id].key ~= b.key then
			for _, id in thin[b] do
				L.delete(was.drawn, id)
			end
			again = true
		end
		function b.make()
			local mats, leaves, lamps, smoke = {}, {}, {}, {}
			for _, u in b.units do
				L.pulse()
				local kit = u.unit.kit
				for _, l in kit.lamps do
					table.insert(lamps, l)
				end
				for _, p in kit.smoke or {} do
					table.insert(smoke, p)
				end
				if not u.piece then
					for _, e in L.entries(kit.mats) do
						into(mats, e[1], e[2].v, e[2].i)
					end
					continue
				end
				for _, leaf in leavesOf(kit) do
					if u.piece.kind == "window" then -- shutters stay as they are set
						for name, tris in leaf.tris do
							local v = kit.mats[name].v
							into(mats, name, if u.piece.open then swung(v, leaf.x, leaf.z, leaf.turn) else v, tris)
						end
					else
						local own = {}
						for name, tris in leaf.tris do
							own[name] = { v = kit.mats[name].v, i = tris }
						end
						table.insert(leaves, { x = leaf.x, y = u.piece.y, z = leaf.z, turn = -leaf.turn, chunks = meshes(own), class = "Door", open = u.piece.open == true })
					end
				end
			end
			return { name = "House", id = b.id, key = b.key, chunks = meshes(mats), boxes = b.boxes, lamps = lamps, smoke = smoke, spots = {}, leaves = leaves }
		end
	end
	if again then
		for _, e in L.entries(drawn) do -- keep what this round drew
			if not e[2].thin then
				L.set(was.drawn, e[1], e[2])
			end
		end
		return House.blocks(list, was, ground, bare)
	end
	return { drawn = drawn, blocks = blocks }
end

-- Throws away the drawings behind blocks that are standing, which take a lot of memory. House.blocks draws them again when it needs them.
-- keep: { [id] = true } of blocks where somebody is building, which will be needed soon.
function House.forget(now: any, keep: any)
	for _, unit in L.values(now.drawn) do
		if keep[unit.block] then
			continue
		end
		unit.thin, unit.kit = true, { mats = {}, next = L.map(), lamps = {}, smoke = {} }
	end
end

-- The hard edges of a drawing as lines, for the blueprint: { x, y, z, x, y, z, ... } in pairs of places
function House.lines(list: any, all: any, ground: (number, number) -> number): { any }
	local out, seen = {}, {}
	for _, e in L.entries(S.assemble(list, L.map(), 0, ground, all).built) do
		for _, m in L.entries(e[2].kit.mats) do
			local v, t, count = m[2].v, m[2].i, {}
			for pass = 1, 2 do
				for i = 1, #t, 3 do
					for k = 0, 2 do
						local a, b = t[i + k], t[i + (k + 1) % 3]
						local key = if a < b then a * 1048576 + b else b * 1048576 + a
						if pass == 1 then
							count[key] = (count[key] or 0) + 1
						elseif count[key] == 1 then -- between two triangles that share a side there is no edge to see
							local p, q = { v[a * FLOATS + 1], v[a * FLOATS + 2], v[a * FLOATS + 3] }, { v[b * FLOATS + 1], v[b * FLOATS + 2], v[b * FLOATS + 3] }
							local n, o = `{math.round(p[1] * 8)} {math.round(p[2] * 8)} {math.round(p[3] * 8)}`, `{math.round(q[1] * 8)} {math.round(q[2] * 8)} {math.round(q[3] * 8)}`
							local both = if n < o then n .. o else o .. n
							local far = S.hypot(p[1] - q[1], p[2] - q[2], p[3] - q[3]) > 0.6 -- the smallest edges only blur the picture
							if far and not seen[both] then
								seen[both] = true
								table.insert(out, p)
								table.insert(out, q)
							end
						end
					end
				end
			end
		end
	end
	return out
end

return House
