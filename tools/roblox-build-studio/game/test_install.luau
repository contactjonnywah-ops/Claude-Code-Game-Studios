-- The install button's work: the edits fit the game's scripts, happen once, and are put back to the letter
local Game = require(plug.Game)
local function texts() local out = {} for _, s in { "ReplicatedStorage", "ServerScriptService", "StarterPlayer" } do for _, o in services[s]:GetDescendants() do if o.ClassName == "ModuleScript" and D[o].props.Source then out[o] = o.Source end end end return out end
local was = texts()
local why = Game.install() assert(why == nil, why) assert(Game.installed() and Game.install() == "It is in the game already.")
local home = services.ReplicatedStorage.HomeKit local names = {} for _, o in home:GetChildren() do table.insert(names, o.Name) assert(o.Name ~= "examples", "ready-made houses") end
local log = services.ServerStorage.WildboundTools.ChangeLog.Source local _, entries = string.gsub(log, "when = ", "") assert(entries > 20)
local now = texts()
assert(Game.update() == nil and services.ReplicatedStorage:FindFirstChild("HomeKit") ~= home)
why = Game.remove() assert(why == nil, why) for o, text in was do assert(o.Source == text, o.Name .. " was not put back") end assert(not Game.installed())
-- a script that changed meanwhile: nothing happens at all
local base = services.ReplicatedStorage.GameCore.Engine.Base local keep = base.Source base.Source = string.gsub(keep, "function Base.structureClash", "function Base.clash_") why = Game.install() assert(why and string.find(why, "has changed since")) for o, text in was do assert(o == base or o.Source == text) end base.Source = keep
local out = {} for _, path in ORDER do local at = game for n in string.gmatch(path, "[^%.]+") do at = at:FindFirstChild(n) end table.insert(out, now[at]) end
table.insert(out, table.concat(names, " ")) return table.concat(out, "\u{1}")
