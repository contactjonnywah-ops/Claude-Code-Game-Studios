-- The game's real data, on made-up flat land: does everything Map Doctor and Protect read have the shape they expect?
local gc = folder("GameCore", services.ReplicatedStorage) local data = folder("Data", gc) folder("CreatureKit", services.ReplicatedStorage) folder("TurnKit", services.ReplicatedStorage)
for name, f in REAL do module(name, data, f) end folder("Town", workspace) folder("Wilds", workspace)
local Slots, Checks, Protect = require(core.Slots), require(pluginScript.Checks), require(core.Protect)
local map = REAL.Mainland() local p, n = Protect.new(), 0
for _, id in map.ids do for _, a in map.areas[id] do assert(p:why(vec(a[1], 0, a[2]))) n += 1 end end assert(p:why(vec(0, 0, 0)) == "the town")
local MAIN = { meadow = 23, forest = 30, fern = 24, tarpits = 55, caves = 29, marsh = 25, volcano = 31, frost = 10, ruins = 32 }
LAND.slot = function(x, z) return MAIN[map.zoneAt(x, z)] or 6 end
local kinds, done = {}, 0
for id, post in map.posts do go(function() for _, f in Checks.run("view", vec(post[1], 20, post[2]), function() end) do kinds[f.kind] = (kinds[f.kind] or 0) + 1 if f.kind ~= "helper" and f.kind ~= "cave" then error(f.kind .. ": " .. f.text) end end done += 1 end) tick() end
assert(done == 9) return `{n} creature grounds protected, a view checked at each of {done} posts, {kinds.helper} missing helpers told`
