-- A player's way through the game, played with the game's own rules: fights, farming, digging and chopping. Everything happens on made-up saves.
local Battles = require(script.Parent.Battles)
local Journey = {}
local FIGHTS = 24 -- for each kind of group in a zone, at each level

-- A made-up player past the tutorial, with nothing learned
local function player(kit: any): any
	local profile = kit.Profile.new(0)
	profile.tutorial.done = true
	return profile
end

-- Five creatures such as a player could have met by this level, without gear
local function gather(kit: any, profile: any, level: number, rng: any)
	local kinds = {}
	for _, zone in kit.Zones do
		if zone.levels[1] <= level then
			for id in zone.species do
				kinds[id] = true
			end
		end
	end
	local ids = {}
	for id in kinds do
		table.insert(ids, id)
	end
	table.sort(ids)
	profile.creatures = {}
	for _ = 1, 5 do
		local uid = assert(kit.Creatures.add(profile, kit.Wild.rollGenome(ids[math.floor(rng:next() * #ids) + 1], false, rng), 0))
		profile.creatures[uid].level, profile.creatures[uid].xp = level, kit.Creatures.xpToReach(level)
	end
end

-- Many fights of one sort. foes(rng) gives the other side; paid(battle, ...) gives coins and the XP of each creature that fought.
-- pace: { move = seconds a move takes, between = seconds from one fight to the next, tick = called after each fight, or nothing }
local function series(kit: any, level: number, format: string, times: number, pace: any, foes: (any) -> any, paid: (any, any, any, any) -> (number, { any })): any
	local profile, rng = player(kit), kit.Rng.new(level * 1000 + times)
	local out = { won = 0, seconds = 0, coins = 0, xp = 0, turns = 0 }
	local size = kit.Arena.FORMATS[format].active + kit.Arena.FORMATS[format].bench
	for _ = 1, times do
		gather(kit, profile, level, rng)
		local team = assert(kit.Wild.team(profile, 0, size))
		local enemy = foes(rng)
		local battle, turns = Battles.fight(kit, format, team, enemy.specs or enemy, math.floor(rng:next() * 1e9), "heroes")
		local coins, creatures = paid(profile, battle, enemy, rng)
		local xp = 0
		for _, creature in creatures do
			xp += creature.xp
		end
		local won = battle.outcome == "victory"
		out.won += if won then 1 else 0
		out.turns += turns
		out.coins += coins
		out.xp += xp / #team
		if pace.tick then
			pace.tick()
		end
		out.seconds += turns * pace.move + pace.between + (if won then 0 else kit.Wild.restSeconds(profile, level)) -- after a loss everyone has to come round
	end
	return { won = out.won / times, turns = out.turns / times, coins = out.coins / out.seconds * 3600, xp = out.xp / out.seconds * 3600 }
end

-- Fights with one kind of wild group ("wanderer", "lurker", "pack", "guardian", "alpha")
function Journey.wild(kit: any, zone: any, group: string, level: number, times: number, pace: any): any
	return series(kit, level, "trio", times, pace, function(rng)
		return kit.Wild.roll(zone, group, rng)
	end, function(profile, battle, enemy, rng)
		local result = kit.Wild.finish(profile, battle, enemy, nil, 0, rng)
		return result.coins, result.creatures
	end)
end

function Journey.arena(kit: any, tier: number, format: string, level: number, times: number, pace: any): any
	return series(kit, level, format, times, pace, function(rng)
		return kit.ArenaLadder.opponents(format, tier, rng)
	end, function(_, battle)
		local pay = kit.Arena.rewards(battle, format, tier)
		return pay.coins, pay.creatures
	end)
end

-- Where a team of this level earns most in the Wilds. by: "xp" or "coins". Returns { zone, group, won, xp, coins }.
function Journey.best(kit: any, level: number, by: string, pace: any, step: () -> ()): any
	local best
	for _, zone in kit.Zones do
		if zone.levels[1] <= level + 6 and zone.levels[2] > level - kit.Config.FLEE_LEVEL_GAP then -- weaker ones run away
			for _, group in { "wanderer", "lurker", "pack" } do
				local found = Journey.wild(kit, zone, group, level, FIGHTS, pace)
				found.zone, found.group = zone, group
				if not best or found[by] > best[by] then
					best = found
				end
				step()
			end
		end
	end
	return best
end

-- One field with one crop for a week. pace: { hours = played in one go each day, visit = minutes between looks, water = watered or not }
-- Returns coins a day (nil if the Shipping Bin doesn't buy it), harvests a day and how many things a day.
function Journey.farm(kit: any, id: string, pace: any): (number?, number, number)
	local crop, days, profile, rng = kit.Crops[id], 7, player(kit), kit.Rng.new(11)
	local bin = kit.Items[crop.crop].category == "crop"
	profile.base.buildings = { f1 = { id = if crop.tree then "grove" else "field", x = 0, z = 0, r = 0 } }
	local coins, harvests, things = 0, 0, 0
	for day = 0, days - 1 do
		for at = 0, pace.hours * 3600, pace.visit * 60 do
			local now = day * 86400 + at
			if kit.Farm.state(profile, "f1", now).status == "ready" then
				local got = assert(kit.Farm.harvest(profile, "f1", now, rng))
				harvests += 1
				for item, n in got do
					things += if item ~= crop.seed then n else 0
				end
				local seeds = got[crop.seed] or 0
				coins += (seeds - 1) * (if seeds > 1 then 0 else crop.seedPrice or 0) -- a seed that doesn't come back is bought again
				profile.inventory = {} -- sold at once, so that nothing fills up; seeds left over aren't counted
				profile.skills = kit.Skills.new()
				if bin then
					for item, n in got do
						profile.inventory[item] = if item == crop.seed then nil else n
					end
					coins += (kit.Farm.sellCrops(profile))
				end
			end
			if kit.Farm.state(profile, "f1", now).status == "empty" then
				profile.inventory[crop.seed], profile.inventory.water = 1, 1
				for item, n in crop.needs or {} do
					profile.inventory[item] = n
				end
				assert(kit.Farm.plant(profile, "f1", id, now))
				if pace.water then
					kit.Farm.water(profile, "f1", now)
				end
			end
		end
	end
	return if bin then coins / days else nil, harvests / days, things / days
end

---------------------------------------------------------------- Tools

-- Digs in one mine for half an hour, going for the rocks that hold `item`. Returns how many of everything a second.
local function dig(kit: any, profile: any, index: number, item: string, places: any, walk: number): { [string]: number }
	local zone, session, now, got = kit.Mine.newZone(index, kit.Rng.new(index), places), { rng = kit.Rng.new(7) }, 0, {}
	local pick = kit.Mine.pickaxe(profile)
	while now < 1800 do
		kit.Mine.update(zone, now)
		local target, wanted, soonest
		for i, node in zone.nodes do
			local def = kit.Nodes[node.kind]
			if node.respawnAt then
				soonest = math.min(soonest or math.huge, node.respawnAt)
			elseif def.tier <= pick.tier and not wanted then
				for _, drop in def.drops do
					wanted = wanted or drop[1] == item
				end
				if wanted or not target or def.hp < kit.Nodes[zone.nodes[target].kind].hp then
					target = i -- one that has it, or else the quickest: another kind may grow there
				end
			end
		end
		if target then
			now += walk
			local result
			repeat
				now += pick.cooldown
				result = kit.Mine.hit(profile, session, zone, target, now)
			until result.status ~= "hit"
			for id, n in result.drops or {} do
				got[id] = (got[id] or 0) + n
			end
		else
			now = math.max(now + 1, soonest or math.huge)
		end
	end
	for id, n in got do
		got[id] = n / math.min(now, 1e6)
	end
	return got
end

-- Logs a second from one kind of tree, felled and chopped up
local function chop(kit: any, profile: any, tree: any, walk: number): { [string]: number }
	local now, got, rng, swings = 0, {}, kit.Rng.new(5), {}
	for n = 1, 40 do
		now += walk
		local result
		repeat
			now += kit.Woodcut.swingSeconds(profile)
			result = assert(kit.Woodcut.swing(profile, {}, swings, "t" .. n, tree.id, now, rng))
		until result.drops
		local all = { result.drops }
		repeat
			now += kit.Woodcut.swingSeconds(profile)
			local part = assert(kit.Woodcut.chopLog(profile, result.log, false, rng, now))
			table.insert(all, part.drops)
		until part.drops
		for _, drops in all do
			for id, count in drops do
				got[id] = (got[id] or 0) + count
			end
		end
	end
	for id, n in got do
		got[id] = n / now
	end
	return got
end

-- Every pickaxe and axe the Workbench makes, in the order they come. places: { [mine id] = its rocks } from the place, walk: seconds between rocks or trees.
-- Returns { { name, seconds = getting everything, making = crafting it, learn = { [station] = points }, from = { words }, raw = { [item] = n }, stuck = { [item] = n } } }.
function Journey.tools(kit: any, places: any, walk: number, step: (number) -> ()): { any }
	local profile, makes, goals = player(kit), {}, {}
	for _, r in kit.Crafting.recipes do
		if (r.output.pickaxe or r.output.axe) and not r.blueprint then
			local list = if r.output.pickaxe then kit.Pickaxes else kit.Axes
			for i, tool in ipairs(list) do
				if tool.id == (r.output.pickaxe or r.output.axe) then
					table.insert(goals, { r = r, name = tool.name, order = i * 2 + (if r.output.axe then 1 else 0) })
				end
			end
		elseif not r.upgrade then
			for item in r.output do
				makes[item] = makes[item] or r
			end
		end
	end
	table.sort(goals, function(a, b)
		return a.order < b.order
	end)
	local mined, logs, known, station, have, out = {}, {}, {}, { bench = 1, forge = 1 }, {}, {}
	for _, node in kit.Nodes do
		for _, drop in node.drops do
			mined[drop[1]] = true
		end
	end
	for _, tree in ipairs(kit.Trees) do -- (it also holds lists by name)
		logs[tree.log] = tree
	end
	for n, goal in goals do
		local one = { name = goal.name, seconds = 0, making = 0, learn = {}, gain = {}, from = {}, raw = {}, stuck = {} }
		local add
		local function make(r: any, times: number)
			local after = r
			while after and (after.kp or 0) > 0 and not known[after.id] do -- what has to be researched, back to something known
				known[after.id] = true
				one.learn[after.station] = (one.learn[after.station] or 0) + after.kp
				after = after.after and kit.Crafting.byId[after.after]
			end
			while (station[r.station] or r.tier) < r.tier do -- a better Workbench or Forge first
				station[r.station] += 1
				add((if r.station == "bench" then "workbench" else r.station) .. `_{station[r.station]}_kit`, 1)
			end
			one.making += r.time * times
			one.gain[r.station] = (one.gain[r.station] or 0) + r.gain * times
			for item, count in r.input do
				add(item, count * times)
			end
		end
		function add(item: string, count: number)
			if not mined[item] and not logs[item] and makes[item] then
				make(makes[item], math.ceil(count / makes[item].output[item]))
			else
				one.raw[item] = (one.raw[item] or 0) + count
			end
		end
		make(goal.r, 1)
		for from, points in one.learn do -- points come from crafting anything, one for every ten seconds of it
			one.making += math.max(0, points - (one.gain[from] or 0)) * 10
		end
		local items = {}
		for item in one.raw do
			table.insert(items, item)
		end
		table.sort(items, function(a, b) -- stone last: it comes along with the rest
			return if (a == "stone") ~= (b == "stone") then b == "stone" else a < b
		end)
		for _, item in items do
			local short = one.raw[item] - (have[item] or 0)
			local best, rates, where = 0, nil, nil
			if short > 0 and logs[item] and kit.Woodcut.hitsNeeded(profile, logs[item]) then
				rates = chop(kit, profile, logs[item], walk)
				best, where = rates[item], logs[item].name
			elseif short > 0 and mined[item] then
				for i, zone in kit.Mines do
					if kit.Mine.canEnter(profile, i) then
						local found = dig(kit, profile, i, item, places[zone.id], walk)
						if (found[item] or 0) > best then
							best, rates, where = found[item], found, zone.name
						end
					end
				end
			end
			if rates then
				local seconds = short / best
				one.seconds += seconds
				for id, rate in rates do
					have[id] = (have[id] or 0) + rate * seconds
				end
				if not table.find(one.from, where) then
					table.insert(one.from, where)
				end
			elseif short > 0 then
				one.stuck[item] = math.ceil(short)
				have[item] = one.raw[item]
			end
			have[item] = math.max(0, (have[item] or 0) - one.raw[item])
		end
		if goal.r.output.pickaxe then
			profile.tools.pickaxe = goal.r.output.pickaxe
		else
			profile.tools.axe = goal.r.output.axe
		end
		table.insert(out, one)
		step(n / #goals)
	end
	return out
end

return Journey
