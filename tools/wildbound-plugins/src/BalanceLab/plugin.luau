--[[
	Balance Lab: plays thousands of battles, farming days and hours of digging with Wildbound's own rules, and shows the numbers.
	It decides nothing and changes nothing. Built into BalanceLab.rbxmx by build.mjs; edit the files in src, not that one.
]]
local RunService = game:GetService("RunService")
if RunService:IsRunning() then
	return
end
local Core = script:WaitForChild("Core")
local Place, Ui = require(Core.Place), require(Core.Ui)
local Kit, Battles, Journey = require(script.Kit), require(script.Battles), require(script.Journey)
local NAME = "Balance Lab"
local EACH = { duel = 600, trio = 400, squad = 400 } -- battles for every kind of creature
local BIG = 100 -- fights against each guardian, alpha and arena team
local OFF = `From {BIG} fights each, so off by up to {math.ceil(196 * math.sqrt(0.25 / BIG))} points through luck.`
local GROUPS = { wanderer = "wanderers", lurker = "lurkers", pack = "packs" }
local STATS = { { "maxHp", "health" }, { "atk", "attack" }, { "def", "defence" }, { "mag", "magic" }, { "res", "resistance" }, { "spd", "speed" } }

local ui = Ui.new(plugin, "BalanceLab", NAME, "It plays your game thousands of times by its own rules and shows the numbers. It never changes anything: what to do about them is up to you.")
local set = { level = 20, format = "duel", well = "both", fields = 8, hours = 2, visit = 30, water = "yes", move = 4, between = 20, walk = 4 }
local kept = plugin:GetSetting("balanceKept") -- named after this plugin: plugins saved on this computer may share one file of settings
kept = if type(kept) == "table" then kept else {}

local function thousands(n: number): string
	local text = string.gsub(string.reverse(tostring(math.round(math.abs(n)))), "(%d%d%d)", "%1,")
	return (if n <= -0.5 then "-" else "") .. string.gsub(string.reverse(text), "^,", "")
end
local function share(n: number): string
	return `{math.round(n * 100)}%`
end
local function time(seconds: number): string
	local minutes = math.round(seconds / 60)
	if minutes < 1 then
		return "under a minute"
	elseif minutes < 60 then
		return `{minutes} min`
	end
	return if minutes % 60 == 0 or minutes >= 600 then `{math.round(minutes / 60)} h` else `{minutes // 60} h {minutes % 60} min`
end
local function list(words: { string }): string
	return if #words < 2 then words[1] or "" else `{table.concat(words, ", ", 1, #words - 1)} and {words[#words]}`
end

---------------------------------------------------------------- What each page works out: { { section? , text?, id?, value?, more? } }

local function creatures(kit: any, step: (string, number) -> ()): { any }
	local ranked, fought, nobody = Battles.rank(kit, set.level, set.format, EACH[set.format], if set.well == "both" then "both" else nil, function(done)
		step("Fighting", done)
	end)
	local rows, far, mean, rarities, names = {}, {}, {}, {}, {}
	for _, one in ranked do
		names[one.id] = one.name
		for _, stat in STATS do
			mean[stat[1]] = (mean[stat[1]] or 0) + one.stats[stat[1]] / #ranked
		end
		local group = rarities[one.rarity] or { sum = 0, n = 0 }
		group.sum, group.n = group.sum + one.share, group.n + 1
		rarities[one.rarity] = group
		if one.share >= 2 / 3 or one.share <= 1 / 3 then
			table.insert(far, `{one.name} ({share(one.share)})`)
		end
	end
	table.insert(rows, { text = `{thousands(fought)} battles at level {set.level}. Each number can be off by about {math.ceil(196 * math.sqrt(0.25 / ranked[1].fought))} points through luck.{if nobody > 0 then ` {nobody} battles went on for ever.` else ""}` })
	table.insert(rows, { text = if #far > 0 then `Wins or loses twice as often as not: {list(far)}.` else "Nobody wins or loses twice as often as not." })
	table.insert(rows, { section = "By rarity" })
	for _, tier in { "Common", "Uncommon", "Rare", "Epic", "Legendary" } do
		local group = rarities[tier]
		if group then
			table.insert(rows, { id = tier, text = `{tier} ({group.n}{if group.n == 1 then " kind" else " kinds"}): wins`, value = share(group.sum / group.n) })
		end
	end
	table.insert(rows, { section = "Strongest first" })
	for i, one in ranked do
		local differs, foes = {}, {}
		for _, stat in STATS do
			table.insert(differs, { stat[2], one.stats[stat[1]] / math.max(1, mean[stat[1]]) - 1 })
		end
		table.sort(differs, function(a, b)
			return math.abs(a[2]) > math.abs(b[2])
		end)
		local more = {}
		for n = 1, 3 do
			local by = math.round(differs[n][2] * 100)
			table.insert(more, `{differs[n][1]} {if by < 0 then "" else "+"}{by}%`)
		end
		for id, against in one.foes do
			table.insert(foes, { id = id, share = against })
		end
		table.sort(foes, function(a, b)
			return if a.share ~= b.share then a.share < b.share else a.id < b.id
		end)
		local worst = {}
		for n = 1, math.min(3, #foes) do
			if foes[n].share < 0.5 then
				table.insert(worst, names[foes[n].id])
			end
		end
		table.insert(rows, { id = one.id, text = `{i}. {one.name} wins`, value = share(one.share),
			more = `{one.rarity}. Next to the average: {list(more)}.{if #worst > 0 then ` Loses most to {list(worst)}.` else ""}` })
	end
	return rows
end

local function farming(kit: any, step: (string, number) -> ()): { any }
	local pace = { hours = set.hours, visit = set.visit, water = set.water == "yes" }
	local sold, other, ids, best = {}, {}, {}, nil
	for id in kit.Crops do
		table.insert(ids, id)
	end
	table.sort(ids)
	for i, id in ids do
		local crop = kit.Crops[id]
		local coins, harvests, things = Journey.farm(kit, id, pace)
		local row = { id = id, name = crop.name, thing = kit.Items[crop.crop].name, coins = coins, things = things,
			more = `{math.round(harvests * 10) / 10} harvests a day, {math.round(things)} {string.lower(kit.Items[crop.crop].name)} a field. Grows in {time(crop.growTime)}.{if crop.seedPrice then "" else " Its seed isn't in the seed list."}` }
		table.insert(if coins then sold else other, row)
		if coins and crop.seedPrice and (not best or coins > best.coins) then
			best = row
		end
		step("Farming", i / #ids)
	end
	table.sort(sold, function(a, b)
		return if a.coins ~= b.coins then a.coins > b.coins else a.id < b.id
	end)
	local rows: { any } = { { text = `A week of farming: {set.hours} h of play a day, looking in every {set.visit} min, {if pace.water then "always watered" else "never watered"}. No skills, no fertiliser and no crossbreeding. Seeds that come back are planted again.` }, { section = `Coins a day from {set.fields} field{if set.fields == 1 then "" else "s"}` } }
	for _, row in sold do
		table.insert(rows, { id = row.id, text = `{row.name}:`, value = thousands(row.coins * set.fields), more = row.more })
	end
	table.insert(rows, { section = "The Shipping Bin doesn't buy these. How many a day from one field" })
	for _, row in other do
		table.insert(rows, { id = row.id, text = `{row.thing}:`, value = tostring(math.round(row.things * 10) / 10) })
	end
	if best and best.coins > 0 then
		table.insert(rows, { section = "Saving up" })
		table.insert(rows, { text = `With {set.fields} fields of {best.name}, the best crop with a seed for sale, and nothing else:` })
		local function price(id: string, name: string, coins: number)
			local days = coins / best.coins / set.fields
			table.insert(rows, { id = id, text = `{name}, {thousands(coins)} coins:`, value = if days < 1 then "under a day" else `{thousands(math.ceil(days))} day{if math.ceil(days) == 1 then "" else "s"}` })
		end
		price("licence", "A day's stall licence", kit.Config.STALL_LICENCE_PRICE)
		for n, coins in kit.Config.BASE_EXPAND_COST do
			price("deed" .. n, `Land deed {n}`, coins)
		end
	end
	return rows
end

local function stages(kit: any, step: (string, number) -> ()): { any }
	local rows, words, so = {}, "", 0
	local pace = { move = set.move, between = set.between, tick = function()
		step(words, so)
	end }
	local function at(what: string, done: number)
		words, so = what, done
		step(what, done)
	end
	-- the tools
	local places = {}
	local mine = workspace:FindFirstChild("Mine")
	for _, zone in kit.Mines do
		local cave = mine and mine:FindFirstChild("Cave_" .. zone.id)
		local rocks = {}
		for _, spot in if cave then cave:GetDescendants() else {} do -- as the game's MineServer reads them
			if spot.Name == "RockSpot" then
				table.insert(rocks, { depth = math.clamp(spot:GetAttribute("Depth") or 1, 1, 3), find = spot:GetAttribute("Find") == true })
			end
		end
		places[zone.id] = if #rocks > 0 then rocks else nil
	end
	local digging, making = 0, 0
	table.insert(rows, { section = "Pickaxes and axes" })
	table.insert(rows, { text = "In the order they come. Whatever is left over from one tool counts for the next. Getting there, fights on the way and hits on the glowing spot aren't counted." })
	for _, tool in Journey.tools(kit, places, set.walk, function(done)
		at("Digging and chopping", done * 0.1)
	end) do
		digging, making = digging + tool.seconds, making + tool.making
		local raw, learn = {}, {}
		for item, n in tool.raw do
			table.insert(raw, `{math.ceil(n)} {kit.Items[item].name}`)
		end
		table.sort(raw)
		for station, points in tool.learn do
			table.insert(learn, `{points} {kit.Crafting.stations[station].points}`)
		end
		table.sort(learn)
		local more = `{list(raw)}{if #tool.from > 0 then `, from {list(tool.from)}` else ""}. Then {time(tool.making)} of making{if #learn > 0 then `, with {list(learn)} to earn` else ""}.`
		for item, n in tool.stuck do
			more ..= ` {n} {kit.Items[item].name} can't be had with the tools so far.`
			for _, crop in kit.Crops do
				if crop.crop == item then
					more ..= ` A {if crop.tree then "Grove" else "field"} grows {crop.yield} in {time(crop.growTime)} from each {kit.Items[crop.seed].name}`
					for _, vendor in kit.Vendors do
						for _, stock in if type(vendor) == "table" and vendor.stock then vendor.stock else {} do
							more ..= if stock.id == crop.seed then `, {stock.price} coins at {vendor.name}` else ""
						end
					end
					more ..= "."
				end
			end
		end
		table.insert(rows, { id = tool.name, text = `{tool.name}:`, value = time(tool.seconds), more = more })
	end
	table.insert(rows, { id = "tools", text = `All of them: {time(making)} of making, and digging and chopping`, value = time(digging) })
	-- levels in the Wilds
	table.insert(rows, { section = "Creature levels" })
	table.insert(rows, { text = "Five creatures without gear, played sensibly, always fighting where they learn fastest." })
	local total, last = 0, kit.Config.CREATURE_MAX_LEVEL
	local stops = { 1 }
	for level = 5, last - 1, 5 do
		table.insert(stops, level)
	end
	for i, level in stops do
		local done = 0
		local best = Journey.best(kit, level, "xp", pace, function()
			done += 1
			at(`Fighting in the Wilds at level {level}`, 0.1 + 0.55 * (i - 1 + math.min(0.95, done / 15)) / #stops)
		end)
		local upTo = stops[i + 1] or last
		local seconds = (kit.Creatures.xpToReach(upTo) - kit.Creatures.xpToReach(level)) / best.xp * 3600
		total += seconds
		table.insert(rows, { id = "level" .. level, text = `{level} to {upTo}:`, value = time(seconds), more = `{best.zone.name}, {GROUPS[best.group]}. Wins {share(best.won)}, about {math.round(best.turns)} moves a fight, {thousands(best.coins)} coins an hour.` })
	end
	table.insert(rows, { id = "levels", text = `Level 1 to {last}:`, value = time(total) })
	-- the hard fights
	table.insert(rows, { section = "Guardians and alphas" })
	table.insert(rows, { text = `The same five, at the middle of the zone's levels for its guardian and at the top for its alpha. Gear would help a lot here. {OFF}` })
	for i, zone in kit.Zones do
		local middle, top = math.floor((zone.levels[1] + zone.levels[2]) / 2), zone.levels[2]
		table.insert(rows, { id = "guardian" .. zone.id, text = `{zone.name}, guardian at level {middle}: wins`, value = share(Journey.wild(kit, zone, "guardian", middle, BIG, pace).won) })
		at("Fighting guardians and alphas", 0.65 + 0.15 * (i - 0.5) / #kit.Zones)
		table.insert(rows, { id = "alpha" .. zone.id, text = `{zone.name}, alpha at level {top}: wins`, value = share(Journey.wild(kit, zone, "alpha", top, BIG, pace).won) })
		at("Fighting guardians and alphas", 0.65 + 0.15 * i / #kit.Zones)
	end
	-- the arena
	table.insert(rows, { section = "Arena" })
	table.insert(rows, { text = "Against the game's own opponents: at their level, and with the highest level the tier allows. One win opens the next tier. " .. OFF })
	local n, formats = 0, { "duel", "trio", "squad" }
	for i, tier in kit.Arena.TIERS do
		for _, format in formats do
			local cap = tier.maxLevel or last
			local even = Journey.arena(kit, i, format, tier.opponentLevel, BIG, pace)
			local high = Journey.arena(kit, i, format, cap, BIG, pace)
			n += 1
			at("Fighting in the arena", 0.8 + 0.2 * n / (#kit.Arena.TIERS * #formats))
			table.insert(rows, { id = `arena{i}{format}`, text = `{tier.name} {kit.Arena.FORMATS[format].name}, level {tier.opponentLevel}: wins`, value = share(even.won),
				more = `{thousands(even.coins)} coins and {thousands(even.xp)} XP an hour. At level {cap} it wins {share(high.won)}.` })
		end
	end
	return rows
end

---------------------------------------------------------------- The panel

local PAGES = {
	creatures = { run = creatures, words = "Fight", about = "Every kind of creature fights the others at the same level, with average genes and no gear.", keys = { "level", "format", "well" } },
	farming = { run = farming, words = "Farm for a week", about = "What each crop brings in for someone who doesn't sit next to it all day.", keys = { "fields", "hours", "visit", "water" } },
	stages = { run = stages, words = "Play it through", about = "How long tools and levels take, and how hard the big fights are. The times lean on the three guesses below.", keys = { "move", "between", "walk" } },
}
local page, box, results, running, cancelled, progress, result = "creatures", nil, nil, false, false, nil, nil
local draw

local function report(rows: { any })
	if results then
		ui:remove(results)
	end
	results = ui:group(box)
	local key, now, before, lines, moved = page, {}, nil, {}, 0
	for _, name in PAGES[page].keys do
		key ..= ` {set[name]}`
	end
	before = kept[key]
	for _, row in rows do
		local words = row.section or row.text
		if row.value then
			words ..= ` {row.value}`
			now[row.id] = row.value
			local was = before and before[row.id]
			if was and was ~= row.value then
				words ..= ` (was {was})`
				moved += 1
			end
		end
		ui:text(words, if row.section then "section" elseif row.value then nil else "dim", results)
		if row.more then
			ui:text(row.more, "dim", results)
		end
		table.insert(lines, if row.section then `\n{words}` else words .. (if row.more then `  {row.more}` else ""))
	end
	result.Text = if not before then "Run it again with the same settings after a change to the game, and you'll see what moved."
		elseif moved == 0 then "Nothing moved since the last run with these settings." else `{moved} number{if moved == 1 then "" else "s"} moved since the last run with these settings.`
	kept[key] = now
	plugin:SetSetting("balanceKept", kept)
	ui:field("All of it as text, to copy", `{NAME}, {page}\n{table.concat(lines, "\n")}`, function() end, results)
end

local function run()
	if running then
		return
	elseif not RunService:IsEdit() then
		result.Text = `Stop the game first. {NAME} only works while you're editing.`
		return
	end
	running, cancelled, box.Visible, result.Text = true, false, false, ""
	local last = os.clock()
	local ok, answer = pcall(function()
		progress.set("Reading the game's rules", 0)
		task.wait()
		local kit = Kit()
		return PAGES[page].run(kit, function(words, done)
			if os.clock() - last > 1 / 30 then -- Studio stays usable meanwhile
				progress.set(words, done)
				task.wait()
				last = os.clock()
			end
			if cancelled then
				error("cancelled", 0)
			end
		end)
	end)
	running, box.Visible = false, true
	progress.hide()
	if ok and not cancelled then -- (another page may be open by now)
		report(answer)
	else
		result.Text = if cancelled or answer == "cancelled" then "Cancelled." else `It stopped: {answer}`
	end
end

function draw()
	if box then
		ui:remove(box)
	end
	results, box = nil, ui:group()
	local about = PAGES[page]
	ui:text(about.about, "dim", box)
	local function slider(name, key, low, high, step, show)
		ui:slider(name, low, high, step, set[key], show or tostring, function(value)
			set[key] = value
		end, box)
	end
	local function choice(key, options)
		ui:choice(options, set[key], function(id)
			set[key] = id
		end, box)
	end
	if page == "creatures" then
		slider("Level", "level", 1, 60, 1)
		choice("format", { { "duel", "1 on 1" }, { "trio", "3 on 3" }, { "squad", "5 on 5" } })
		choice("well", { { "both", "Played sensibly" }, { "chance", "Moves by chance" } })
	elseif page == "farming" then
		slider("Fields", "fields", 1, 40, 1)
		slider("Hours of play a day", "hours", 1, 8, 1)
		slider("Minutes between looks at the fields", "visit", 5, 120, 5)
		choice("water", { { "yes", "Watered" }, { "no", "Not watered" } })
	else
		slider("Seconds a move takes in a battle", "move", 1, 15, 0.5)
		slider("Seconds from one fight to the next", "between", 0, 120, 5)
		slider("Seconds from one rock or tree to the next", "walk", 1, 30, 1)
	end
	ui:button(about.words, true, run, box)
	result = ui:text("", nil, box)
end

local ok, why = Place()
if ok then
	ui:choice({ { "creatures", "Creatures" }, { "farming", "Farming" }, { "stages", "Time" } }, page, function(id)
		if running then
			cancelled = true
		end
		page = id
		draw()
	end)
	progress = ui:progress(function()
		cancelled = true
	end)
	draw()
else
	ui:text(`{why} {NAME} only works in your game's place.`)
end

plugin.Unloading:Connect(function()
	cancelled = true
	ui.changed:Disconnect()
end)
