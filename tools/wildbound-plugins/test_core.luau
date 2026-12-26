-- The shared code: script edits with their change log, undo, fresh data and protected land
local Source, ChangeLog, Record, Data, Protect = require(core.Source), require(core.ChangeLog), require(core.Record), require(core.Data), require(core.Protect)
local config = make("ModuleScript") config.Name = "Config" config.Parent = services.ReplicatedStorage config.Source = "A = 1 -- 50% (sure)\nB = 1\nC = 2" local start = config.Source
local entry = { plugin = "Sound Desk", what = "the \"pop\" sound" }
local function refuses(words, ...) local ok, why = Source.replace(config, ...) assert(not ok and why:find(words, 1, true), why) assert(config.Source == start and not services.ServerStorage:FindFirstChild("WildboundTools"), "nothing may change") end
refuses("wasn't found", "Z = 1", "Z = 2", entry) refuses("more than once", " = 1", " = 3", entry) refuses("line 2 is wrong. The old text is back", "B = 1", "B = ", entry, function() return "line 2 is wrong" end) refuses("The old text is back", "B = 1", "B = ", entry, function() error("won't load", 0) end)
editing = false refuses("Stop the game", "C = 2", "C = 3", entry) editing = true
assert(Source.replace(config, "1 -- 50% (sure)", "7 -- 60%\n(%1)", entry)) assert(config.Source == "A = 7 -- 60%\n(%1)\nB = 1\nC = 2") assert(Source.replace(config, "C = 2", "C = 5", { plugin = "Zone Look Studio", what = "C" }))
local log = services.ServerStorage.WildboundTools.ChangeLog.Source

local yes = Record("Test", function() end) local no, why = Record("Test", function() error("broke", 0) end) assert(yes and not no and why == "broke" and undo.done[1]:find("Commit") and undo.done[2]:find("Cancel")) undo.open = "other" no, why = Record("Test", function() error("must not run") end) assert(not no and why:find("busy")) undo.open = nil

local gc = folder("GameCore", services.ReplicatedStorage) folder("CreatureKit", services.ReplicatedStorage) folder("TurnKit", services.ReplicatedStorage) local data = folder("Data", gc) local value = 1
module("Mainland", data, function() return { v = value, AREA = 75, ids = { "tarpits" }, areas = { tarpits = { { 1000, 1000 } } }, trees = { tarpits = { { 1500, 0 } } }, forage = {}, posts = { tarpits = { 2000, 0 } }, signs = { { "tarpits", 2500, 0, 1, 0 } }, bridges = { { 3000, 0, 5, 3000, 100, 5 } }, causeway = { 4000, 0, 5, 4100, 0, 5 } } end)
module("Caves", data, function() return { HALF = 236, list = { { id = "amber", x = 5000, z = 0, cx = 5295, cz = 0 } } } end) module("WildZones", data, function() return { { id = "tarpits", name = "the Tar Pits" } } end)
assert(Data("GameCore.Data.Mainland").v == 1) value = 2 assert(Data("GameCore.Data.Mainland").v == 2, "data must be read fresh") assert(not pcall(Data, "GameCore.Data.Nothing"))
local home = folder("tarpits", folder("Outposts", workspace)) thing("Part", "Slab", home, vec(0, 5, 3000), vec(20, 1, 20)) thing("Part", "tarpits", folder("BattleArenas", workspace), vec(0, 5, 4000)) thing("Part", "Pier", folder("Harbour", folder("Town", workspace)), vec(400, 0, 0), vec(100, 1, 10))
local p = Protect.new() local function is(x, z, words, r) local why = p:why(vec(x, 0, z), r) assert(if words then why and why:find(words, 1, true) else why == nil, `{x}, {z}: {why}, wanted {words}`) end
is(0, 0, "the town") is(259, 339, "the town") is(420, 0, "the harbour") is(1000, 1074, "a creature ground in the Tar Pits") is(1000, 1076) is(1000, 1085, "creature ground", 11) is(1505, 0, "a choppable tree") is(1507, 0) is(2019, 0, "travel post") is(2519, 0, "a sign") is(3019, 50, "a bridge") is(3021, 50) is(3000, 119, "a bridge") is(4050, 19, "causeway") is(5000, 79, "cave") is(5500, 200, "a cave") is(0, 3030, "the outpost") is(0, 4044, "a battle spot") is(0, 4046)
return log .. "\1" .. start
