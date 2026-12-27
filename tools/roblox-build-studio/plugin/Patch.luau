--[[
	Puts a folder of modules into ReplicatedStorage and changes a few exact pieces of text in the game's own scripts. Shared by Build Studio and Tree Studio.
	Each edit changes only the text named for it, is written in the change log, and is put back by Patch.remove.
]]
local Core = script.Parent:WaitForChild("Core")
local Record, Source = require(Core.Record), require(Core.Source)
local Editor = game:GetService("ScriptEditorService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- o: { plugin = its name, folder = the folder's name, what = "building for players", make = makes the folder,
--      edits = { { where, what for, the text there now, the text that takes its place }, ... } }
return function(o: any): any
	local Patch = {}
	local EDITS, NAME, FOLDER = o.edits, o.plugin, o.folder

	local function scriptAt(path: string): Instance?
		local at: any = game
		for name in string.gmatch(path, "[^%.]+") do
			at = at and at:FindFirstChild(name)
		end
		return at
	end
	local function times(text, piece)
		local n, from = 0, 1
		while true do
			local a, b = string.find(text, piece, from, true)
			if not a then
				return n
			end
			n, from = n + 1, (b :: number) + 1
		end
	end

	function Patch.installed(): boolean
		return ReplicatedStorage:FindFirstChild(FOLDER) ~= nil
	end
	-- The scripts this changes, with how many places in each
	function Patch.scripts(): { string }
		local list, seen = {}, {}
		for _, e in EDITS do
			if not seen[e[1]] then
				table.insert(list, e[1])
			end
			seen[e[1]] = (seen[e[1]] or 0) + 1
		end
		for i, path in list do
			list[i] = `{string.match(path, "[^%.]+$")} ({seen[path]})`
		end
		return list
	end

	-- What is wrong, or nil. back: before taking the edits out again.
	local function check(back: boolean): string?
		for _, e in EDITS do
			local target = scriptAt(e[1])
			if not target then
				return `{e[1]} is missing.`
			end
			local text = Editor:GetEditorSource(target)
			if times(text, if back then e[4] else e[3]) ~= 1 then
				return `{e[1]} has changed since this was written: the place for "{e[2]}" was not found. Ask the main Claude chat to compare it.`
			end
		end
		return nil
	end
	local function edit(back: boolean): string?
		local from, to, step = if back then #EDITS else 1, if back then 1 else #EDITS, if back then -1 else 1
		for i = from, to, step do
			local e = EDITS[i]
			local ok, why = Source.replace(scriptAt(e[1]) :: any, e[if back then 4 else 3], e[if back then 3 else 4], { plugin = NAME, what = if back then `Taken back: {e[2]}` else e[2] })
			if not ok then
				for j = i - step, from, -step do
					local d = EDITS[j]
					Source.replace(scriptAt(d[1]) :: any, d[if back then 3 else 4], d[if back then 4 else 3], { plugin = NAME, what = `Taken back: {d[2]}` })
				end
				return `{e[1]}: {why}`
			end
		end
		return nil
	end
	-- Both return nil, or why nothing was changed
	function Patch.install(): string?
		if Patch.installed() then
			return "It is in the game already."
		end
		local why = check(false) or edit(false)
		if why then
			return why
		end
		local ok, problem = Record(`{NAME}: {o.what}`, function()
			o.make().Parent = ReplicatedStorage
		end)
		if not ok then
			edit(true)
			return problem
		end
		return nil
	end
	function Patch.remove(): string?
		local why = check(true) or edit(true)
		if why then
			return why
		end
		local ok, problem = Record(`{NAME}: take {o.what} out`, function()
			(ReplicatedStorage:FindFirstChild(FOLDER) :: any).Parent = nil
		end)
		if not ok then
			edit(false)
			return problem
		end
		return nil
	end
	-- After an update of this plugin: only the modules are new
	function Patch.update(): string?
		local ok, problem = Record(`{NAME}: update {o.what}`, function()
			(ReplicatedStorage:FindFirstChild(FOLDER) :: any).Parent = nil
			o.make().Parent = ReplicatedStorage
		end)
		return if ok then nil else problem
	end

	return Patch
end
