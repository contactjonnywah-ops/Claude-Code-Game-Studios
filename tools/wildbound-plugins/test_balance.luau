-- Balance Lab on the game's own rules and data (KIT): fair fights, sums that agree with the game's, runs that repeat, and a place left as it was
start() assert(panel("only works in your game's place") and not panel("Creatures")) plugin.Unloading:Fire()
for _, o in widget:GetChildren() do o:Destroy() end D[widget].events, cache, studio.ThemeChanged.list, button.Click.list, plugin.Unloading.list = {}, {}, {}, {}, {}
folder("Town", workspace) folder("Wilds", workspace) local mine = folder("Mine", workspace) local cave = folder("Cave_quarry", mine) for n = 1, 30 do local spot = thing("Part", "RockSpot", cave, vec(n * 9, 0, 0)) spot:SetAttribute("Depth", n % 3 + 1) end
local mods = {} for path, code in FILES do local at, steps = services.ReplicatedStorage, path:split("/") for i, n in steps do if i < #steps then at = at:FindFirstChild(n) or folder(n, at) end end mods[path] = module(steps[#steps], at) mods[path].Source = code end
for _, m in mods do loaders[m.Parent.Name .. "/" .. m.Name] = function(s) return assert(compile("local script, require = ... " .. s.Source, s.Name))(s, require) end end
local function objects() local n = 0 for _, s in game:GetChildren() do n += #s:GetDescendants() end return n end local before = objects()
local function same() for path, m in mods do if m.Source ~= FILES[path] then return false end end return objects() == before and #undo.done == 0 end
local function has(words) for _, o in widget:GetDescendants() do if o.ClassName == "TextButton" and shown(o) and text(o) == words then return true end end return false end
local function value(words) local t = text(assert(panel(words), words)) return t:sub(#words + 2) end
local function finish(words) press(words) assert(panel("Reading the game's rules") and not panel("Seconds a move")) tick() end

local kit, Battles, Journey = require(pluginScript.Kit)(), require(pluginScript.Battles), require(pluginScript.Journey)
if ONLY == 1 then
-- Fights: the sides are equal, thinking beats chance, nobody's numbers carry over, and the game's own rewards are paid
local function team(seed, level) local r, out = kit.Rng.new(seed * 977), {} local ids = {} for id in kit.Species do table.insert(ids, id) end table.sort(ids) for n = 1, 5 do out[n] = kit.Stats.toBattleSpec(kit.Genome.fromSpecies(ids[math.floor(r:next() * #ids) + 1]), { level = level }) end return out end
for how, range in { both = { 0.42, 0.58 }, nobody = { 0.42, 0.58 }, heroes = { 0.68, 1 } } do local won = 0 for n = 1, 400 do local five = team(n, 20) local battle = Battles.fight(kit, "trio", five, five, n * 31, how) won += if battle.outcome == "victory" then 1 else 0 end assert(won / 400 > range[1] and won / 400 < range[2], `{how}: {won / 400}`) end
local ranked, fought = Battles.rank(kit, 20, "duel", 48, "both", function() end) local sum = 0 for i, one in ranked do sum += one.share assert(one.fought == 48 and (i == 1 or one.share <= ranked[i - 1].share)) for foe, share in one.foes do for _, other in ranked do if other.id == foe then assert(math.abs(share + other.foes[one.id] - 1) < 1e-9) end end end end assert(math.abs(sum / #ranked - 0.5) < 1e-9 and fought == #ranked * 24)
-- Farming, against the sum done by hand: watered pumpkins are ready at every look, so five looks a day less the very first
local pace = { hours = 2, visit = 30, water = true } local pumpkin = kit.Crops.pumpkin assert(pumpkin.growTime * (1 - kit.Config.WATER_SPEEDUP) <= 1800) local coins, harvests = Journey.farm(kit, "pumpkin", pace) assert(math.abs(coins - 34 * pumpkin.yield * kit.Items.pumpkin.sell / 7) < 1e-6 and math.abs(harvests - 34 / 7) < 1e-9, coins)
assert(Journey.farm(kit, "mendberry", pace) == nil) for id, crop in kit.Crops do local dry = select(2, Journey.farm(kit, id, { hours = 2, visit = 5, water = false })) local each = math.ceil(crop.growTime / 300) * 300 assert(math.abs(dry - (math.floor(7200 / each) * 7 + (if 7200 % each == 0 then 6 else 6)) / 7) < 0.9, `{id} {dry}`) end
-- Tools: what goes in is what the recipes ask, and each is had with the tools before it
local tools, by = Journey.tools(kit, {}, 4, function() end), {} for i, tool in tools do by[tool.name] = tool tool.at = i assert(tool.seconds > 0 and tool.seconds < 36000 and tool.making > 0) end
assert(by["Stone Pickaxe"].raw.stone == 20 and by["Stone Pickaxe"].at == 1 and by["Copper Pickaxe"].raw.copper_ore == 12 and by["Copper Pickaxe"].raw.softwood_log == 6 and by["Copper Pickaxe"].learn.bench == 8 and by["Mithril Pickaxe"].raw.mithril_ore == 12 and #tools == 8)
assert(next(by["Iron Pickaxe"].stuck) == nil and by["Steel Axe"].stuck.emberwood_log == 6 and table.find(by["Mithril Pickaxe"].from, "Ancient Ruins"))

return "fair fights, farming as by hand, tools" end

-- The panel
start() widget.Enabled = true assert(same(), "opening changes nothing")
if ONLY == 2 then press("Fight") press("Cancel") tick() assert(panel("Cancelled.") and has("Fight") and not has("Cancel"))
finish("Fight") assert(panel("battles at level 20") and panel("By rarity") and panel("1. ") and panel("25. ") and panel("Loses most to") and panel("Run it again")) finish("Fight") assert(panel("Nothing moved since"), "the same again")
press("3 on 3") press("Moves by chance") finish("Fight") assert(panel("battles at level 20") and not panel("Loses most to") and panel("Run it again"))
press("Farming") assert(has("Farm for a week") and not has("Fight")) finish("Farm for a week") assert(value("Pumpkin:") == "2,176" and panel("doesn't buy these") and value("Land deed 1, 500 coins:") == "under a day" and panel("With 8 fields of Pumpkin"))
mods["GameCore/Data/Crops"].Source = FILES["GameCore/Data/Crops"]:gsub("growTime = 1200, yield = 8", "growTime = 1200, yield = 16") finish("Farm for a week") assert(value("Pumpkin:") == "4,352 (was 2,176)" and value("Corn:") == "699" and panel("moved since"), value("Corn:")) mods["GameCore/Data/Crops"].Source = FILES["GameCore/Data/Crops"] end
if ONLY == 3 then press("Time") finish("Play it through") assert(panel("1 to 5:") and panel("55 to 60:") and panel("Level 1 to 60:") and panel("Sunken Ruins, alpha at level 50: wins") and panel("Champion 5v5, level 45: wins") and panel("6 Emberwood can't be had with the tools so far. A Grove grows 4 in 40 min from each Emberwood Tree Seed, 200 coins at Emberware.") and panel("Emberwood Tree Seed") and same()) return "the panel's page of times" end
press("Creatures") press("Fight") press("Farming") tick() assert(panel("Cancelled.") and has("Farm for a week") and not panel("Strongest first")) editing = false press("Farm for a week") assert(panel("Stop the game first")) editing = true
assert(same(), "nothing in the place changes")
return "the panel, the same again, what a change moves, cancel, nothing changed"
