-- Battles without a screen, fought by the game's own engine, and how the kinds of creature measure up in them.
local Battles = {}
local LONGEST = 600 -- moves by thinking fighters before a battle counts as won by nobody
local EVEN = { next = function() return 0.5 end, chance = function() return false end } -- the game's sums without the luck

-- What a sensible player does: the move worth most now. Damage counts as a share of the target's health.
local function think(kit: any, battle: any, actor: any): any
	for _, ally in battle.actors do -- someone fresh for whoever is down
		if ally.side == actor.side and ally.ko and not ally.benched then
			for _, spare in battle.bench[actor.side] do
				if not spare.ko then
					return { type = "swap", out = ally.id, target = spare.id }
				end
			end
		end
	end
	local function worth(ability: any, target: any): number
		if ability.kind == "physical" or ability.kind == "magic" then
			local amount = math.min(kit.Formulas.damage(EVEN, actor, target, ability), target.hp)
			local lands = if ability.kind == "physical" then math.clamp((ability.accuracy or 95) - (target.stats.eva or 0), 5, 100) / 100 else 1
			return (amount / target.stats.maxHp + (if amount >= target.hp then 0.5 else 0)) * lands
		elseif ability.kind == "heal" then
			local missing = target.stats.maxHp - target.hp
			return math.min(kit.Formulas.heal(EVEN, actor, ability), missing) / target.stats.maxHp * (if target.hp * 2 < target.stats.maxHp then 1.5 else 0.3)
		elseif ability.kind == "revive" then
			return 1
		end
		local best = 0
		for _, id in ability.cure or {} do
			best = if target.statuses[id] then 0.2 else best
		end
		return if ability.apply and not target.statuses[ability.apply.status] then 0.2 * (ability.apply.chance or 100) / 100 else best
	end
	local best, most = { type = "defend" } :: any, 0
	for _, id in { "attack", table.unpack(actor.skills) } do
		if battle:canUse(actor, id) then
			local ability, all = kit.Moves[id], 0
			for _, target in battle:validTargets(actor, ability) do
				local value = worth(ability, target) / (ability.delay or 1)
				all += value
				if value > most then
					best, most = { type = "skill", skill = id, target = target.id }, value
				end
			end
			if (ability.target == "enemies" or ability.target == "allies") and all > most then
				best, most = { type = "skill", skill = id }, all
			end
		end
	end
	return best
end

-- One battle, start to finish. well: who plays sensibly, "both", "heroes" or nobody; the rest pick moves by chance, as the computer does.
-- Returns the battle and how many turns it took. A battle nobody wins has no outcome.
function Battles.fight(kit: any, format: string, heroes: { any }, enemies: { any }, seed: number, well: string?): (any, number)
	local battle = kit.Arena.start(format, heroes, enemies, { seed = seed, playerController = "ai", autoReplaceHeroes = well ~= "heroes" })
	battle.previewOrder = function() -- only the screen reads it, and it is slow
		return {}
	end
	for _, actor in battle.actors do
		actor.controller = if well == "both" or well == "heroes" and actor.side == "hero" then "player" else "ai"
	end
	local ok, why = pcall(battle.advance, battle)
	for _ = 1, LONGEST do
		if not ok or not battle.awaiting then
			break
		end
		ok, why = pcall(battle.submit, battle, battle.awaiting.id, think(kit, battle, battle.awaiting))
	end
	if not ok and not string.find(tostring(why), "too many automatic turns", 1, true) then
		error(why, 0)
	end
	local turns = 0
	for _, actor in battle.actors do
		turns += actor.turnCount
	end
	return battle, turns
end

-- Every kind of creature against every other, all at one level with average genes. `each`: about how many battles every kind gets.
-- step(done) is called along the way. Returns the kinds, strongest first: { id, name, rarity, share, foes = { [id] = share } }, how many battles, and how many nobody won.
function Battles.rank(kit: any, level: number, format: string, each: number, well: string?, step: (number) -> ()): ({ any }, number, number)
	local size = kit.Arena.FORMATS[format].active + kit.Arena.FORMATS[format].bench
	local ids, specs, tally = {}, {}, {}
	for id in kit.Species do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local genome = kit.Genome.fromSpecies(id)
		specs[id] = kit.Stats.toBattleSpec(genome, { level = level })
		tally[id] = { id = id, name = genome.name, rarity = kit.Stats.tier(genome), stats = specs[id].stats, won = 0, fought = 0, foes = {} }
	end
	local fought, nobody, rng = 0, 0, kit.Rng.new(level)
	local function meet(a: { string }, b: { string })
		fought += 1
		if fought % 2 == 0 then -- each side as often: the game treats a tie for a turn differently
			a, b = b, a
		end
		local function team(list)
			local out = {}
			for _, id in list do
				table.insert(out, specs[id])
			end
			return out
		end
		local battle = Battles.fight(kit, format, team(a), team(b), fought * 7919, well)
		local score = if battle.outcome == "victory" then 1 elseif battle.outcome == "defeat" then 0 else 0.5
		nobody += if score == 0.5 then 1 else 0
		for side, list in { a, b } do
			local points = if side == 1 then score else 1 - score
			for _, id in list do
				tally[id].won += points
				tally[id].fought += 1
				if size == 1 then
					local foe = if side == 1 then b[1] else a[1]
					local with = tally[id].foes[foe] or { won = 0, fought = 0 }
					with.won, with.fought = with.won + points, with.fought + 1
					tally[id].foes[foe] = with
				end
			end
		end
	end
	if size == 1 then
		local rounds = math.max(2, math.round(each / (#ids - 1)))
		for round = 1, rounds do
			for i = 1, #ids do
				for j = i + 1, #ids do
					meet({ ids[i] }, { ids[j] })
				end
				step((round - 1 + i / #ids) / rounds)
			end
		end
	else
		local perRound = math.floor(#ids / size / 2)
		local rounds = math.ceil(each * #ids / (perRound * size * 2))
		for round = 1, rounds do
			for i = #ids, 2, -1 do
				local j = math.floor(rng:next() * i) + 1
				ids[i], ids[j] = ids[j], ids[i]
			end
			for n = 0, perRound - 1 do
				meet(table.move(ids, n * size * 2 + 1, n * size * 2 + size, 1, {}), table.move(ids, n * size * 2 + size + 1, (n + 1) * size * 2, 1, {}))
			end
			step(round / rounds)
		end
	end
	local list = {}
	for _, one in tally do
		one.share = one.won / one.fought
		for id, with in one.foes do
			one.foes[id] = with.won / with.fought
		end
		table.insert(list, one)
	end
	table.sort(list, function(a, b)
		return if a.share ~= b.share then a.share > b.share else a.id < b.id
	end)
	return list, fought, nobody
end

return Battles
