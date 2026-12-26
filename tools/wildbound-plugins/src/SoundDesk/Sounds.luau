-- Every sound the game uses, read from the scripts as they are written now, and changing one id.
local Editor = game:GetService("ScriptEditorService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Core = script.Parent.Core
local Data, Literal, Source = require(Core.Data), require(Core.Literal), require(Core.Source)
local Sounds = {}

Sounds.GROUPS = { { "farm", "Farming" }, { "mine", "Mining" }, { "wood", "Wood" }, { "build", "Building" }, { "music", "Music" }, { "voice", "Dr. Fenwick" }, { "other", "Other" } }
-- setting: group, name, when it plays, speed (lowest, highest), volume; then for a sound cut short: the second it starts at and how long it lasts.
-- shortcut: speeds and volumes are copied from the game's scripts (GameCore v0.34), read them again if those change
local KNOWN = {
	FARM_SOIL_SOUND = { "farm", "Seeds landing in the soil", "When you sow a field or put fertiliser on it.", 1.2, 1.3, 0.3 },
	FARM_POUR_SOUND = { "farm", "Pouring water", "When you water a field or draw water from the well. The game plays only a second of it.", 1.1, 1.2, 0.55, 1, 1 },
	FARM_LEAF_SOUND = { "farm", "Leaves rustling", "When you start to pick a field.", 1.15, 1.25, 0.5 },
	FARM_PLUCK_SOUND = { "farm", "Plucking a stem", "As each plant comes out of the ground.", 1.2, 1.3, 0.4 },
	FARM_POP_SOUND = { "farm", "A crop reaching you", "As each crop flies to you, a little higher each time.", 1.1, 1.3, 0.28 },
	MINE_HIT_SOUND = { "mine", "Pickaxe on rock", "On every hit on a rock.", 0.96, 1.04, 0.9 },
	MINE_THUD_SOUND = { "mine", "Rock thud", "Under every hit on a rock, for weight. Also hits in battle.", 0.96, 1.04, 0.5 },
	MINE_CRUNCH_SOUND = { "mine", "Perfect hit on rock", "On top of the hit when you strike the glowing spot, higher with each one in a row.", 0.98, 1.13, 0.65 },
	MINE_BREAK_SOUND = { "mine", "Rock breaking", "When a rock breaks. Also in battle.", 0.96, 1.04, 0.9 },
	SWING_SOUND = { "wood", "Tool swing", "On every swing of an axe or pickaxe. Also when sowing and in battle.", 1.15, 1.25, 0.25 },
	CHOP_SOUND = { "wood", "Axe on wood", "On every hit on a tree or a log.", 0.96, 1.04, 1 },
	CHOP_CRUNCH_SOUND = { "wood", "Perfect hit on wood", "In place of the usual hit when you strike the glowing spot.", 0.98, 1.13, 1 },
	TREE_CRACK_SOUND = { "wood", "Tree cracking", "As a tree starts to fall, and when a log splits.", 0.96, 1.04, 0.9 },
	TREE_LAND_SOUND = { "wood", "Tree landing", "When a falling tree hits the ground.", 0.96, 1.04, 1 },
	BUILD_THUD_SOUND = { "build", "Placing something", "When you place a building piece or an object.", 0.85, 0.95, 0.45 },
}
local MUSIC = { { "title", "Title music", "From the moment you join, under the loading screen.", 0.6 }, { "adventure", "Adventure music", "Once you're in the game, wherever you are.", 0.4 }, { "battle", "Battle music", "While you're in a battle.", 0.55 } }

local function quoted(value: string?): string?
	return value and (string.match(value, '^"(.*)"$') or string.match(value, "^'(.*)'$"))
end
local function number(text: string, head: string, path: { any }, usual: number): number
	local fine, value = pcall(Literal.find, text, head, path)
	return fine and tonumber(value) or usual
end

-- What is written at an entry's path: its ids, and whether it is a list of versions
local function ids(entry: any): ({ string }, boolean)
	local text = Editor:GetEditorSource(entry.script)
	local value = Literal.find(text, entry.head, entry.path)
	if string.sub(value or "", 1, 1) ~= "{" then
		return { quoted(value) or error(`{entry.key} isn't a plain id in the file`, 0) }, false
	end
	local out, path = {}, table.clone(entry.path)
	while true do
		path[#entry.path + 1] = #out + 1
		local fine, each = pcall(Literal.find, text, entry.head, path)
		if not fine or not each then
			return out, true
		end
		table.insert(out, quoted(each) or error(`{entry.key} isn't a plain list of ids in the file`, 0))
	end
end

-- { { key, group, name, when, ids, versions, low, high, volume, from, lasts, voice } }, and what couldn't be read
function Sounds.list(): ({ any }, { string })
	local out, problems = {}, {}
	local function add(entry)
		local fine, found, versions = pcall(ids, entry)
		if fine then
			entry.ids, entry.versions = found, versions
			table.insert(out, entry)
		else
			table.insert(problems, `{entry.key}: {found}`)
		end
	end
	local core = ReplicatedStorage:FindFirstChild("GameCore") :: any
	local config, data = core:FindFirstChild("Config"), core:FindFirstChild("Data")
	if config then
		local text = Editor:GetEditorSource(config)
		for key in string.gmatch(text, "\n[ \t]*([%u%d_]+_SOUND)%s*=") do
			local k = KNOWN[key] or { "other", string.gsub(string.lower(string.gsub(key, "_SOUND$", "")), "_", " "), "This one is new, so Sound Desk doesn't know when it plays.", 1, 1, 0.5 }
			add({ key = key, script = config, head = "return {", path = { key }, group = k[1], name = k[2], when = k[3], low = k[4], high = k[5], from = k[7], lasts = k[8],
				volume = if key == "BUILD_THUD_SOUND" then number(text, "return {", { "BUILD_THUD_VOLUME" }, k[6]) else k[6] })
		end
	else
		table.insert(problems, "GameCore.Config is missing")
	end
	local music = game:GetService("ReplicatedFirst"):FindFirstChild("Music")
	if music then
		local text = Editor:GetEditorSource(music)
		for _, m in MUSIC do
			add({ key = `{m[1]} music`, script = music, head = "local TRACKS = {", path = { m[1] }, group = "music", name = m[2], when = m[3], low = 1, high = 1, volume = number(text, "local VOLUME = {", { m[1] }, m[4]) })
		end
	else
		table.insert(problems, "ReplicatedFirst.Music is missing")
	end
	local voice = data and data:FindFirstChild("TutorialVoice")
	local fine, tutorial = pcall(Data, "GameCore.Data.TutorialSteps")
	if voice and fine then
		local volume = number(Editor:GetEditorSource(voice), "return {", { "volume" }, 0.6)
		for i, step in tutorial.steps do
			add({ key = `voice line "{step.id}"`, script = voice, head = "return {", path = { "lines", step.id }, group = "voice", name = `{i}. {step.task or step.id}`, when = `"{step.say}"`, low = 1, high = 1, volume = volume, voice = true })
		end
	else
		table.insert(problems, "Dr. Fenwick's lines couldn't be read")
	end
	return out, problems
end

-- An id from what was pasted: the number, "rbxassetid://123", or a link to the Creator Store. nil: there is none.
function Sounds.id(words: string): string?
	local n = string.match(words, "^%s*(%d+)%s*$") or string.match(words, "rbxassetid://(%d+)") or string.match(words, "/asset/(%d+)") or string.match(words, "/library/(%d+)") or string.match(words, "[?&]id=(%d+)")
	return if n and tonumber(n) ~= 0 then `rbxassetid://{n}` else nil
end

-- Writes one id. was: what it must be now. Returns true, or false and why.
function Sounds.save(entry: any, version: number, was: string, new: string, plugin: string): (boolean, string?)
	local fine, done, why = pcall(function()
		local now = ids(entry)
		if now[version] ~= was then
			return false, "It has changed in the script since you opened it."
		end
		local text = Editor:GetEditorSource(entry.script)
		local path = table.clone(entry.path)
		if entry.versions then
			table.insert(path, version)
		end
		local _, from, to = Literal.find(text, entry.head, path)
		-- The whole line, so the text is there only once and the main account can find it
		local start = string.match(string.sub(text, 1, from - 1), ".*\n()") or 1
		local stop = (string.find(text, "[\r\n]", to) or #text + 1) - 1
		local line = string.sub(text, start, from - 1) .. `"{new}"` .. string.sub(text, to + 1, stop)
		return Source.replace(entry.script, string.sub(text, start, stop), line, { plugin = plugin, what = entry.key .. (if entry.versions then `, version {version}` else "") }, function()
			return if ids(entry)[version] == new then nil else "The file didn't read back right"
		end)
	end)
	if not fine then
		return false, tostring(done)
	end
	return done, why
end

return Sounds
