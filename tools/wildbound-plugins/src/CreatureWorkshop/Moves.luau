-- Attack movements and sizes as they are written in the game's data: changing them, and writing them into the scripts.
local Editor = game:GetService("ScriptEditorService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Core = script.Parent.Core
local Data, Literal, Same, Source = require(Core.Data), require(Core.Literal), require(Core.Same), require(Core.Source)
local Moves = {}
local MOVES, OF, SPECIES = "Attacks.moves = {", "Attacks.of = {", "return {"

function Moves.copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for key, each in value do
		out[key] = Moves.copy(each)
	end
	return out
end

function Moves.round(n: number): number
	return math.round(n * 100) / 100
end

-- Without the joints that don't turn, which the file leaves out
function Moves.prune(move: any)
	for _, key in { "wind", "hit" } do
		for name, r in move[key] do
			if if type(r) == "number" then r == 0 else r[1] == 0 and r[2] == 0 and r[3] == 0 then
				move[key][name] = nil
			end
		end
	end
end

local function written(n: number): string
	return (string.gsub(string.gsub(string.format("%.2f", n), "0+$", ""), "%.$", ""))
end

-- A key pose as the game's numbers. order: bone names, for the same order each time
local function pose(bones: any, order: { string }): string
	local names, place = {}, {}
	for i, name in order do
		place[name] = place[name] or i
	end
	for name in bones do
		table.insert(names, name)
	end
	local function rank(name)
		return if name == "turn" then 0 else place[name] or place[string.sub(name, 1, -2) .. "R"] or 1000
	end
	table.sort(names, function(a, b)
		local x, y = rank(a), rank(b)
		return x < y or x == y and a < b
	end)
	local out = {}
	for _, name in names do
		local r = bones[name]
		local key = if string.match(name, "^[%a_][%w_]*$") then name else `["{name}"]`
		table.insert(out, `{key} = ` .. (if type(r) == "number" then written(r) else `\{ {written(r[1])}, {written(r[2])}, {written(r[3])} \}`))
	end
	return if #out == 0 then "{}" else `\{ {table.concat(out, ", ")} \}`
end

-- The name of a joint in a key pose: "FrontUpper*" for both sides. Returns it, and -1 if this bone is the mirrored one.
function Moves.key(bones: any, bone: string, both: boolean): (string, number)
	local star = string.match(bone, "^(.*)[RL]$")
	if star and both and not bones[bone] then
		return star .. "*", if string.sub(bone, -1) == "L" then -1 else 1
	end
	return bone, 1
end

-- Who strikes with this movement
function Moves.users(kit: any, name: string): { string }
	local out = {}
	for _, id in kit.order do
		if kit.Attacks.of[id] == name then
			table.insert(out, id)
		end
	end
	return out
end

-- A free name for a species' own movement
function Moves.own(kit: any, species: string): string
	local name, n = species .. "Strike", 1
	while kit.Attacks.moves[name] do
		n += 1
		name = `{species}Strike{n}`
	end
	return name
end

local function change(target: any, new: string, entry: any, check: () -> string?): (any, string?)
	local text = Editor:GetEditorSource(target)
	if new == text then
		return nil, "Nothing is different."
	end
	local old, put = Source.lines(text, new)
	local done, why = Source.replace(target, old, put, entry, check)
	return if done then { target = target, old = old, new = put } else nil, why
end
local STALE = "The file has been changed since this panel read it. Close the panel and open it again."

-- Writes a movement under `name` (a new one if the file hasn't got it) and, with species, makes it that species' attack.
-- was: the movement as this panel read it, or nil for a new one. move = nil: only the species' attack changes.
-- Returns what `Moves.back` needs, or nil and why.
function Moves.save(kit: any, name: string, move: any, was: any, species: string?, order: { string }, plugin: string): (any, string?)
	local target = (ReplicatedStorage :: any).CreatureKit.Data.Attacks
	local what = {}
	local fine, saved, why = pcall(function()
		local now = Data("CreatureKit.Data.Attacks")
		if not Same(now.moves[name], if move then was else kit.Attacks.moves[name]) or not now.of then
			return nil, STALE
		end
		local text = Editor:GetEditorSource(target)
		if move and was then
			for _, key in { "wind", "hit" } do
				if not Same(move[key], was[key]) then
					text = Literal.put(text, MOVES, { name, key }, pose(move[key], order))
				end
			end
			table.insert(what, `the movement "{name}"`)
		elseif move then
			text = Literal.put(text, MOVES, { name }, `\{ wind = {pose(move.wind, order)}, hit = {pose(move.hit, order)} \}`)
			table.insert(what, `a new movement "{name}"`)
		end
		if species then
			text = Literal.put(text, OF, { species }, `"{name}"`)
			table.insert(what, `{species} strikes with "{name}"`)
		end
		return change(target, text, { plugin = plugin, what = table.concat(what, ", ") }, function()
			local after = Data("CreatureKit.Data.Attacks")
			local good = (not move or Same(after.moves[name].wind, move.wind) and Same(after.moves[name].hit, move.hit)) and (not species or after.of[species] == name)
			return if good then nil else "The file didn't read back right"
		end)
	end)
	if not fine then
		return nil, tostring(saved)
	end
	return saved, why
end

function Moves.size(species: string, was: number, size: number, plugin: string): (any, string?)
	local target = (ReplicatedStorage :: any).CreatureKit.Data.Species
	local fine, saved, why = pcall(function()
		if Data("CreatureKit.Data.Species")[species].size ~= was then
			return nil, STALE
		end
		return change(target, Literal.put(Editor:GetEditorSource(target), SPECIES, { species, "size" }, written(size)), { plugin = plugin, what = `the size of the {species}` }, function()
			return if Data("CreatureKit.Data.Species")[species].size == size then nil else "The file didn't read back right"
		end)
	end)
	if not fine then
		return nil, tostring(saved)
	end
	return saved, why
end

function Moves.back(saved: any, plugin: string): (boolean, string?)
	return Source.replace(saved.target, saved.new, saved.old, { plugin = plugin, what = "Took the last save back" })
end

return Moves
