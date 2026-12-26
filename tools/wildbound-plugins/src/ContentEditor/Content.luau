-- The game's items, recipes, crops, shops and finds as one list of records, each knowing where it is written.
-- Changes are tried on a copy of the files first: the game's own code works out the prices and the checks run on the outcome.
local Editor = game:GetService("ScriptEditorService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Core = script.Parent.Core
local Data, Literal, Same, Source = require(Core.Data), require(Core.Literal), require(Core.Same), require(Core.Source)
local Content = {}

---------------------------------------------------------------- The files

local FILES = { "Items", "Crafting", "Vendors", "MillRecipes", "Crops", "CropHybrids", "Berries", "Buildings", "Trees", "ForageSpots", "MineNodes", "MineZones", "WildZones", "Expeditions",
	"Jobs", "Research", "TutorialSteps", "Manure", "ItemIcons", "Axes", "Pickaxes" }
local BATTLE = "TurnKit.Data.Items"
-- where each kind is written: the file, and the text up to its table's bracket
local PLACES: { [string]: { string } } = {
	item = { "Items", "local items = {" }, craftItem = { "Crafting", "Crafting.items = {" }, shopItem = { "Vendors", "Vendors.items = {" }, tripItem = { "Expeditions", "Expeditions.items = {" },
	recipe = { "Crafting", "Crafting.recipes = {" }, potion = { "Crafting", "Crafting.potions = {" }, meal = { "Crafting", "Crafting.meals = {" }, gear = { "Crafting", "Crafting.gear = {" }, carried = { "Crafting", "Crafting.carried = {" },
	stock = { "Vendors", "local Vendors = {" }, mill = { "MillRecipes", "local Recipes = {" }, crop = { "Crops", "return {" }, hybrid = { "CropHybrids", "return {" }, berry = { "Berries", "local Berries = {" },
	building = { "Buildings", "local list = {" }, tree = { "Trees", "local Trees = {" }, bush = { "ForageSpots", "return {" }, rock = { "MineNodes", "return {" }, wild = { "WildZones", "return {" },
	trip = { "Expeditions", "Expeditions.list = {" }, job = { "Jobs", "return {" }, study = { "Research", "return {" }, lesson = { "TutorialSteps", "Tutorial.steps = {" }, battle = { BATTLE, "local items = {" },
}
-- what can be changed in each kind: { key, name, how }. how: nothing for a number or text, "amounts" for { item = n }, "pattern" for { { item, n } }, "stats" and "reward" for numbers whose names stay
local ITEM = { { "name", "Name" }, { "sell", "Sells for (coins)" }, { "value", "Worth, for working out prices" }, { "stack", "Most a player can hold" }, { "bagSlots", "Slots it adds" } }
local DROP, FIND = { { 2, "Fewest" }, { 3, "Most" }, { 4, "Chance (%)" } }, { { 2, "Chance (%)" } }
local FIELDS: { [string]: { any } } = {
	item = ITEM, craftItem = ITEM, shopItem = ITEM, tripItem = ITEM,
	recipe = { { "input", "Needs", "amounts" }, { "pattern", "Goes into the slots, in order", "pattern" }, { "output", "Makes", "amounts" }, { "time", "Seconds to make" }, { "tier", "Station level" }, { "kp", "Knowledge points to research" }, { "after", "Researched after (id)" } },
	mill = { { "name", "Name" }, { "input", "Needs", "amounts" }, { "output", "Makes", "amounts" }, { "time", "Seconds to make" } },
	crop = { { "name", "Name" }, { "growTime", "Seconds to grow" }, { "yield", "Harvest" }, { "seedsBack", "Seeds back" }, { "seedPrice", "Price of a seed (coins)" }, { "needs", "Needs to plant", "amounts" } },
	hybrid = { { "chance", "Chance (%)" } }, stock = { { "price", "Price (coins)" }, { "text", "Text" } },
	potion = { { "text", "Text" }, { "minutes", "Minutes it lasts" }, { "amount", "Amount" } }, meal = { { "text", "Text" }, { "stats", "Boosts (0.1 is 10%)", "stats" } },
	gear = { { "level", "Creature level needed" }, { "stats", "Boosts (0.1 is 10%)", "stats" }, { "text", "Text" } }, carried = { { "value", "Strength (0.1 is 10%)" }, { "text", "Text" } },
	berry = { { "text", "Text" }, { "feedXp", "XP" }, { "amount", "Points" } }, battle = { { "name", "Name in battle" }, { "flat", "HP or damage" }, { "flatMp", "MP" }, { "power", "HP after reviving (%)" } },
	building = { { "cost", "Costs", "amounts" }, { "limit", "Most a player can own" } }, study = { { "input", "Needs", "amounts" }, { "time", "Seconds" } }, lesson = { { "reward", "Reward", "reward" } },
	tree = FIND, bush = DROP, rock = DROP, wild = DROP, trip = DROP, job = DROP,
}
local FRACTIONS = { stats = true, value = true } -- the rest are whole numbers

local function full(file: string): string
	return if file == BATTLE then file else "GameCore.Data." .. file
end

local function script_(file: string): any
	local at: any = ReplicatedStorage
	for step in string.gmatch(full(file), "[^%.]+") do
		at = at:FindFirstChild(step)
	end
	return at
end

function Content.texts(): { [string]: string }
	local texts = {}
	for _, place in PLACES do
		texts[place[1]] = texts[place[1]] or Editor:GetEditorSource(script_(place[1]))
	end
	return texts
end

---------------------------------------------------------------- Reading

-- texts: what the files say, or would say. Errors if the game's files don't load with them.
function Content.read(texts: { [string]: string }): any
	local given, paths = {}, { "GameCore.Config", BATTLE }
	for file, text in texts do
		given[full(file)] = text
	end
	for _, file in FILES do
		table.insert(paths, full(file))
	end
	local results = { Data(given, table.unpack(paths)) }
	local world: any = { texts = texts, Config = results[1], Battle = results[2], names = {}, ids = {}, records = {}, made = {} }
	for i, file in FILES do
		world[file] = results[i + 2]
	end
	for id, def in world.Items do
		world.names[id] = def.name
	end
	for kind, list in { pick = world.Pickaxes, axe = world.Axes } do
		for _, tool in ipairs(list) do
			world.names[`{kind}_{tool.id}`] = tool.name
		end
	end
	for id in world.names do
		table.insert(world.ids, id)
	end
	table.sort(world.ids, function(a, b)
		local x, y = world.names[a], world.names[b]
		return x < y or x == y and a < b
	end)
	Content.list(world)
	return world
end

local function keys(list: any): { string }
	local out = {}
	for key in list do
		table.insert(out, key)
	end
	table.sort(out)
	return out
end

function Content.name(world: any, id: string): string
	return world.names[id] or id
end

-- Fills world.records. A record: { kind, path, value, words, gives = { [id] = true }, takes, about }
function Content.list(world: any)
	local function set(list: any?): any
		local out = {}
		for key, each in list or {} do
			out[if type(key) == "number" then (if type(each) == "table" then each[1] else each) else key] = true
		end
		return out
	end
	local function add(kind, path, value, words, gives, takes, about)
		local record = { kind = kind, path = path, value = value, words = words, gives = set(gives), takes = set(takes), about = set(about) }
		table.insert(world.records, record)
		return record
	end
	local function made(record)
		for id in record.gives do
			world.made[id] = true
		end
	end
	local function drops(kind, path, list, words)
		for i, row in list do
			local at = table.clone(path)
			table.insert(at, i)
			add(kind, at, row, words, { row[1] })
		end
	end
	for _, r in ipairs(world.Crafting.recipes) do
		if not r.upgrade then -- (the game makes the upgrades' recipes itself)
			local tool = r.output.pickaxe or r.output.axe
			local record = add("recipe", { { id = r.id } }, r, `Made at the {world.Crafting.stations[r.station].name}`, if tool then { world.ItemIcons.made(r) } else r.output, r.input)
			record.id = r.id
			if not tool then
				made(record)
			end
		end
	end
	for _, id in keys(world.MillRecipes) do
		local r = world.MillRecipes[id]
		local record = add("mill", { id }, r, `{r.name}, at the {if r.station == "seeds" then "Seed Maker" elseif r.station == "mill" then "Feed Mill" else "Composter"}`, r.output, r.input)
		made(record)
	end
	for _, id in keys(world.Crops) do
		local c = world.Crops[id]
		add("crop", { id }, c, `Grown: {c.name}`, { c.crop, c.seed }, c.needs, { c.seed })
	end
	for i, h in ipairs(world.CropHybrids) do
		add("hybrid", { i }, h, `Crossing {world.Crops[h.parents[1]].name} with {world.Crops[h.parents[2]].name}`, { world.Crops[h.child].seed }, { h.manure })
	end
	for _, shop in keys(world.Vendors) do
		for i, s in world.Vendors[shop].stock or {} do
			add("stock", { shop, "stock", i }, s, `Sold in {world.Vendors[shop].name} ({shop})`, { s.id })
		end
	end
	for i, t in ipairs(world.Trees) do
		drops("tree", { i, "finds" }, t.finds, `Found chopping: {t.name}`)
		add("log", { i }, t, `Chopped from: {t.name}`, { t.log }) -- (no fields: how many logs is a matter of the axes)
	end
	for _, zone in keys(world.ForageSpots.zones) do
		drops("bush", { "zones", zone }, world.ForageSpots.zones[zone], `Foraged in the wilds ({zone})`)
	end
	for _, id in keys(world.MineNodes) do
		local mines = {}
		for _, mine in ipairs(world.MineZones) do
			local here = mine.find == id or mine.mix[id]
			for _, floor in mine.deep do
				here = here or floor[id]
			end
			if here then
				table.insert(mines, mine.name)
			end
		end
		drops("rock", { id, "drops" }, world.MineNodes[id].drops, `Mined: {world.MineNodes[id].name} ({if #mines > 0 then table.concat(mines, ", ") else "in no mine"})`)
	end
	for i, zone in ipairs(world.WildZones) do
		drops("wild", { i, "drops" }, zone.drops, `Dropped by creatures in {zone.name}`)
	end
	for i, trip in ipairs(world.Expeditions.list) do
		drops("trip", { i, "rewards" }, trip.rewards, `Won on the expedition {trip.name}`)
	end
	for _, id in keys(world.Jobs) do
		drops("job", { id, "rewards" }, world.Jobs[id].rewards, `Brought back by a creature's job: {world.Jobs[id].name}`)
	end
	for i, step in ipairs(world.TutorialSteps.steps) do
		if step.reward then
			add("lesson", { i }, step, `Given in the tutorial: {step.task}`, step.reward)
		end
	end
	add("manure", {}, {}, "Made by creatures in a Manure Pit", world.Manure.order)
	for _, id in keys(world.Research) do
		local r = world.Research[id]
		add("study", { id }, r, `Studied in the Research Lab: {r.name}`, nil, r.input)
	end
	for _, b in ipairs(world.Buildings.list) do
		if b.cost then
			add("building", { { id = b.id } }, b, `Places: {b.name}`, nil, b.cost)
		end
	end
	for kind, list in { potion = world.Crafting.potions, meal = world.Crafting.meals, gear = world.Crafting.gear, carried = world.Crafting.carried, berry = world.Berries, battle = world.Battle } do
		local words = { potion = "What it does", meal = "What eating it does", gear = "What wearing it does", carried = "What carrying it does", berry = "What it does", battle = "In battle" }
		for _, id in keys(list) do
			if world.Items[id] and not (list[id].grade and list[id].grade > 1) and not list[id].plus then
				add(kind, { id }, list[id], words[kind], nil, nil, { id })
			end
		end
	end
end

-- The records about an item: about it, where it comes from, what it is used for
function Content.of(world: any, id: string): ({ any }, { any }, { any })
	local about, from, uses = {}, {}, {}
	for _, kind in { "item", "craftItem", "shopItem", "tripItem" } do
		local place = PLACES[kind]
		if world.Items[id] and Literal.find(world.texts[place[1]], place[2], { id }) then
			table.insert(about, { kind = kind, path = { id }, value = world.Items[id], words = "The item", gives = {}, takes = {}, about = { [id] = true } })
			break
		end
	end
	for _, record in world.records do
		if record.gives[id] then
			table.insert(from, record)
		elseif record.about[id] then
			table.insert(about, record)
		end
		if record.takes[id] or record.kind == "crop" and record.value.seed == id then
			table.insert(uses, record)
		end
	end
	return about, from, uses
end

-- Game scripts that name the item, other than the data files
local mentions: { [string]: string }? = nil
local known: { [string]: { string } } = {}
function Content.mentioned(id: string): { string }
	if known[id] then
		return known[id]
	end
	if not mentions then
		mentions = {}
		local gameCore = (ReplicatedStorage :: any).GameCore
		local list = gameCore.Engine:GetChildren()
		table.insert(list, gameCore.Config)
		for _, module in list do
			(mentions :: any)[module.Name] = Editor:GetEditorSource(module)
		end
	end
	local out = {}
	for _, name in keys(mentions) do
		if string.find((mentions :: any)[name], `%f[%w_]{id}%f[^%w_]`) then
			table.insert(out, name)
		end
	end
	known[id] = out
	return out
end

function Content.useful(world: any, id: string): boolean
	local def = world.Items[id]
	if def.bagSlots or #Content.mentioned(id) > 0 then
		return true
	end
	for _, record in world.records do
		if record.takes[id] or record.about[id] and record.kind ~= "stock" then
			return true
		end
	end
	return false
end

---------------------------------------------------------------- Money

-- What one is worth at the Shipping Bin (or for working out prices)
local function worth(world: any, id: string): number
	local def = world.Items[id]
	return if id == "coins" then 1 else def and (def.sell or def.value) or 0
end

local function sum(world: any, list: any?): number
	local total = 0
	for id, n in list or {} do
		total += worth(world, id) * n
	end
	return total
end

-- { { id, name, a, words } } best first. a: coins a minute for crops and recipes, how many times the sell price for buying, coins for selling
function Content.economy(world: any, which: string): { any }
	local out = {}
	local function add(id: string, name: string, a: number, words: string)
		table.insert(out, { id = id, name = name, a = a, words = words })
	end
	local function short(n: number): string
		return (string.gsub(string.gsub(string.format("%.2f", n), "0+$", ""), "%.$", ""))
	end
	if which == "crops" then
		for _, id in keys(world.Crops) do
			local c = world.Crops[id]
			local got, cost, minutes = c.yield * worth(world, c.crop), sum(world, c.needs), c.growTime / 60
			local rate = (got - cost) / minutes
			add(c.crop, c.name, rate, `{short(rate)} coins a minute: {c.yield} for {worth(world, c.crop)} each in {short(minutes)} minutes{if cost > 0 then `, less manure worth {cost}` else ""}`)
		end
	elseif which == "recipes" then
		for _, record in world.records do
			if record.kind == "recipe" or record.kind == "mill" then
				local r, id = record.value, next(record.gives)
				if world.Items[id] and world.Items[id].sell then
					local cost, got = sum(world, r.input), sum(world, r.output)
					local rate = (got - cost) / r.time * 60
					add(id, if record.kind == "mill" then r.name else Content.name(world, id), rate, `{if got >= cost then "+" else ""}{short(got - cost)} coins: from things worth {short(cost)} to {short(got)}, in {r.time} seconds ({short(rate)} a minute)`)
				end
			end
		end
	elseif which == "buying" then
		for _, record in world.records do
			local price = if record.kind == "stock" then record.value.price elseif record.kind == "crop" then record.value.seedPrice else nil
			if price then
				local id = if record.kind == "stock" then record.value.id else record.value.seed
				local back = world.Items[id].sell
				local where = if record.kind == "stock" then world.Vendors[record.path[1]].name else "Seeds"
				add(id, `{Content.name(world, id)} ({where})`, if back then -price / back else -1e9, `{price} coins. {if back then `Sells back for {back}: {short(price / back)} times` else "Can't be sold back"}`)
			end
		end
	else
		for _, id in world.ids do
			local def = world.Items[id]
			if def and def.sell and not def.base and def.category ~= "blueprint" and def.category ~= "permit" and not string.find(id, "_p[1-3]$") then
				add(id, def.name, def.sell, `{def.sell} coins{if world.made[id] then ", worked out from its ingredients" else ""}`)
			end
		end
	end
	table.sort(out, function(a, b)
		return a.a > b.a or a.a == b.a and a.name < b.name
	end)
	return out
end

---------------------------------------------------------------- Checking

-- What is wrong with the game's content: { [words] = true }, and things worth knowing that don't stop a save
function Content.problems(world: any): (any, any)
	if world.wrong then
		return world.wrong, world.notes
	end
	local wrong, notes = {}, {}
	world.wrong, world.notes = wrong, notes
	local items = world.Items
	local function named(id: string): string
		return `{Content.name(world, id)} ({id})`
	end
	local function exist(list: any?, where: string)
		for id, n in list or {} do
			if not items[id] then
				wrong[`{where}: there is no item "{id}"`] = true
			elseif n < 1 then
				wrong[`{where}: it needs at least 1 {items[id].name}`] = true
			end
		end
	end
	for id, def in items do
		if not string.find(id, "^%l[%l%d_]*$") then
			wrong[`The id "{id}" must be lower case letters, numbers and underscores`] = true
		end
		if not world.ItemIcons.get(id) then
			notes[`{named(id)} has no picture in Data/ItemIcons. The game shows its name instead`] = true
		end
		if def.stack and def.stack < 1 then
			wrong[`{named(id)}: a player must be able to hold at least 1`] = true
		end
	end
	local patterns = {}
	for _, r in ipairs(world.Crafting.recipes) do
		local where = `The recipe "{r.id}"`
		exist(r.input, where)
		if not (r.output.pickaxe or r.output.axe) then
			exist(r.output, where)
		end
		if r.time <= 0 then
			wrong[`{where} must take some time`] = true
		end
		local before = r.after and world.Crafting.byId[r.after]
		if r.after and (not before or before.station ~= r.station) then
			wrong[`{where} comes after "{r.after}", which isn't a recipe of the same station`] = true
		elseif not r.after and r.kp > 0 and not r.blueprint and not r.secret then
			wrong[`{where} is the first of its branch, so it must be free to research`] = true
		end
		if r.pattern then
			local all = {}
			for _, slot in r.pattern do
				table.insert(all, `{slot[1]} {slot[2]}`)
			end
			local pattern = table.concat(all, ", ")
			if patterns[pattern] then
				wrong[`The recipes "{patterns[pattern]}" and "{r.id}" are mixed in the same way`] = true
			elseif #all > 5 then
				wrong[`{where} fills more than the table's 5 slots`] = true
			end
			patterns[pattern] = r.id
		end
		if r.station == "alchemy" then
			for id in r.output do
				if world.Crafting.items[id] and world.Crafting.items[id].category == "potion" and not (world.Crafting.potions[id] and world.Crafting.potions[id].text) then
					wrong[`{named(id)} is a potion without a text`] = true
				end
			end
		end
	end
	for id, r in world.MillRecipes do
		exist(r.input, `The recipe "{id}"`)
		exist(r.output, `The recipe "{id}"`)
		if r.time <= 0 then
			wrong[`The recipe "{id}" must take some time`] = true
		end
	end
	for id, c in world.Crops do
		exist(c.needs, c.name)
		exist({ [c.seed] = 1, [c.crop] = 1 }, c.name)
		if c.growTime <= 0 or c.yield < 1 then
			wrong[`{c.name} must take some time and give at least 1`] = true
		end
		if c.seedPrice and items[c.seed] and c.seedPrice <= (items[c.seed].sell or 0) then
			wrong[`{named(c.seed)} costs {c.seedPrice} and sells for {items[c.seed].sell}: players could buy it to resell`] = true
		end
	end
	for id, potion in world.Crafting.potions do
		if potion.battle and not world.Battle[id] then
			wrong[`{named(id)} is a battle potion, and isn't in TurnKit/Data/Items`] = true
		end
	end
	for _, record in world.records do
		local v = record.value
		if record.kind == "stock" then
			local where = `{named(v.id)} in {world.Vendors[record.path[1]].name}`
			if not items[v.id] then
				wrong[`{where}: there is no such item`] = true
			else
				if v.price <= 2 * (items[v.id].sell or 0) or v.price < 1 then
					wrong[`{where} costs {v.price}. It must cost more than twice its sell price ({items[v.id].sell})`] = true
				end
				if not Content.useful(world, v.id) then
					wrong[`{where} has no use, so it can't be sold in a shop`] = true
				end
				if v.battle and not world.Battle[v.id] then
					wrong[`{where} is a battle item, and isn't in TurnKit/Data/Items`] = true
				end
			end
		elseif FIELDS[record.kind] == DROP or FIELDS[record.kind] == FIND then
			exist({ [v[1]] = 1 }, record.words)
			local chance = if FIELDS[record.kind] == DROP then v[4] else v[2]
			if FIELDS[record.kind] == DROP and (v[2] > v[3] or v[3] < 1) then
				wrong[`{record.words}: {Content.name(world, v[1])}: the fewest ({v[2]}) is more than the most ({v[3]})`] = true
			end
			if chance > 100 then
				wrong[`{record.words}: {Content.name(world, v[1])}: a chance can't be over 100`] = true
			end
		elseif record.kind == "hybrid" and v.chance > 100 then
			wrong[`{record.words}: a chance can't be over 100`] = true
		elseif record.kind == "building" or record.kind == "study" then
			exist(v.cost or v.input, record.words)
		end
	end
	return wrong, notes
end

---------------------------------------------------------------- Changing

local function written(value: any): string
	if type(value) == "string" then
		return string.format("%q", (string.gsub(value, "%s+", " ")))
	end
	return if value % 1 == 0 then string.format("%d", value) else (string.gsub(string.format("%.4f", value), "0+$", ""))
end

local function under(path: { any }, ...: any): { any }
	local out = table.clone(path)
	for _, key in { ... } do
		table.insert(out, key)
	end
	return out
end

-- An amounts field in words, "Iron Ingot 4, Hardwood Log 2"
local function amounts(world: any, how: string, value: any): string
	local out = {}
	if how == "pattern" then
		for _, slot in value do
			table.insert(out, `{Content.name(world, slot[1])} {slot[2]}`)
		end
	else
		for _, id in keys(value) do
			if type(value[id]) == "number" then
				table.insert(out, `{if how == "stats" or how == "reward" then id else Content.name(world, id)} {value[id]}`)
			end
		end
	end
	return table.concat(out, ", ")
end

-- The fields of a record that can be changed: { { key, name, how, value, words } }. Worked-out prices aren't among them.
function Content.fields(world: any, record: any): { any }
	local place, out = PLACES[record.kind], {}
	local text = place and Literal.find(world.texts[place[1]], place[2], record.path)
	if not text then
		return out
	end
	for _, f in FIELDS[record.kind] do
		local value = record.value[f[1]]
		if value ~= nil and not (f[1] == "sell" and world.made[record.path[1]]) then
			local raw = Literal.find(text, "{", { f[1] })
			local plain = raw and if type(value) == "table" then string.sub(raw, 1, 1) == "{" elseif type(value) == "string" then string.sub(raw, 1, 1) == '"' else tonumber(raw) == value
			local words = if type(value) == "table" then amounts(world, f[3], value) else tostring(value)
			if plain and words ~= "" then -- (a tool's recipe makes no item, and a list can be empty)
				table.insert(out, { key = f[1], name = f[2], how = f[3], value = value, words = words })
			end
		end
	end
	return out
end

-- An item by its name or id
function Content.item(world: any, words: string): (string?, string?)
	words = string.lower(string.match(words, "^%s*(.-)%s*$") :: string)
	if world.Items[words] then
		return words
	end
	local found
	for _, id in world.ids do
		if world.Items[id] and string.lower(world.names[id]) == words then
			if found then
				return nil, `There are two items called "{words}". Type its id instead: {found} or {id}.`
			end
			found = id
		end
	end
	return found, if found then nil else `There is no item called "{words}".`
end

-- Typed words -> a change, { key, file, what, apply }, or nil and why. A change to what it was already: nil, nil.
function Content.change(world: any, record: any, field: any, typed: string): (any, string?)
	local place = PLACES[record.kind]
	local at = under(record.path, field.key)
	local puts: { any } = {} -- { path, text }
	local whole, fixed = nil :: string?, field.how == "stats" or field.how == "reward" -- whole: the list written again, for when other things are in it
	local function number(words: string): number?
		local n = tonumber(words)
		if not n or n ~= n or n < 0 or n > 1e9 or n % 1 ~= 0 and not FRACTIONS[field.how or field.key] then
			return nil
		end
		return n
	end
	if type(field.value) == "string" then
		typed = string.match(typed, "^%s*(.-)%s*$") :: string
		if typed == "" then
			return nil, "It can't be empty."
		elseif not utf8.len(typed) then
			return nil, "There is a character in it that can't be written."
		end
		table.insert(puts, { at, written(typed) })
	elseif type(field.value) == "number" then
		local n = number(typed)
		if not n then
			return nil, `Type a {if FRACTIONS[field.key] then "" else "whole "}number, 0 or more.`
		end
		table.insert(puts, { at, written(n) })
	else
		local list, new, seen = {}, {}, {}
		for part in string.gmatch(typed, "[^,]+") do
			local name, amount = string.match(part, "^%s*(.-)%s+([%d%.]+)%s*$")
			local n = amount and number(amount :: string)
			if not n then
				return nil, `Type it like this: {field.words}`
			end
			local id, why = name :: string?, nil
			if fixed then
				if type(field.value[id]) ~= "number" then
					return nil, `"{name}" isn't one of them. Only the numbers can change here.`
				end
			else
				id, why = Content.item(world, name :: string)
				if not id then
					return nil, why
				end
			end
			if seen[id] and field.how ~= "pattern" then
				return nil, `{name} is in it twice.`
			end
			seen[id] = true
			table.insert(list, { id, n })
		end
		if #list == 0 then
			return nil, "It can't be empty."
		end
		if field.how == "pattern" then
			for i, slot in list do
				table.insert(new, `\{ "{slot[1]}", {written(slot[2])} \}`)
				table.insert(puts, { under(at, i, 2), written(slot[2]), `"{slot[1]}"` })
			end
		else
			for id, n in field.value do
				if fixed and type(n) == "number" and not seen[id] then
					return nil, `{id} is missing. Only the numbers can change here.`
				end
			end
			for _, each in list do
				table.insert(new, `{each[1]} = {written(each[2])}`)
				table.insert(puts, { under(at, each[1]), written(each[2]) })
			end
		end
		whole = if fixed then nil else `\{ {table.concat(new, ", ")} \}`
	end
	local function apply(text: string): string
		if whole then
			local raw = Literal.find(text, place[2], at) :: string
			local pattern = field.how == "pattern"
			local _, count = string.gsub(raw, if pattern then "{" else "=", "")
			local alike = count - (if pattern then 1 else 0) == #puts
			for i, put in puts do
				if alike then
					local there = Literal.find(raw, "{", if pattern then { i, 1 } else { put[1][#put[1]] })
					alike = if pattern then there == put[3] else there ~= nil
				end
			end
			if not alike then
				return Literal.put(text, place[2], at, whole :: string)
			end
		end
		for _, put in puts do
			if Literal.find(text, place[2], put[1]) ~= put[2] then
				text = Literal.put(text, place[2], put[1], put[2])
			end
		end
		return text
	end
	local name = {}
	for _, step in at do
		table.insert(name, if type(step) == "table" then step.id else tostring(step))
	end
	local id = next(record.gives) or next(record.about)
	local whose = if record.kind == "study" or record.kind == "building" or record.kind == "lesson" then "" else `{Content.name(world, if record.kind == "crop" then record.value.crop else id :: string)}, `
	return { key = `{place[1]}/{place[2]}/{table.concat(name, "/")}`, file = place[1], what = `{whose}{record.words}: {field.name}`, was = field.words, words = typed, apply = apply }
end

---------------------------------------------------------------- Adding

-- The id a new thing with this name gets
function Content.id(name: string): string
	return (string.gsub(string.gsub(string.gsub(string.lower(name), "'", ""), "[^%l%d]+", "_"), "^_*(.-)_*$", "%1"))
end

local NOT_COPIED = { currency = "money is part of the game's code", premium = "premium things are part of the game's code", blueprint = "the game makes blueprints itself", permit = "the game makes permits itself",
	kit = "a placeable thing also needs a building to place, which is Decoration Designer's job", manure = "each manure belongs to its creatures", seed = "copy its crop instead: the seed comes with it", dna = "it is part of the game's code" }

-- Why this item can't be copied, or nil
function Content.copyable(world: any, id: string): string?
	local def = world.Items[id]
	local berry = world.Berries[id]
	if not def then
		return "tools are part of the game's code"
	elseif berry and berry.kind == "battle" then
		return "a battle berry's better grades are part of the battle code"
	elseif def.base or world.Crafting.gear[id] and world.Crafting.gear[id].plus then
		return "the game makes this one itself, from the plain one"
	elseif string.find(id, "_log$") then
		return "logs belong to their trees"
	end
	return NOT_COPIED[def.category]
end

-- "Copy this one and change it": the item and what belongs to it, under a new name. Returns a list of changes, or nil and why.
function Content.copy(world: any, old: string, name: string): (any, string?)
	name = string.gsub(string.match(name, "^%s*(.-)%s*$") :: string, "%s+", " ")
	local id = Content.id(name)
	if not string.find(id, "^%l") then
		return nil, "Type a name that starts with a letter."
	end
	local crop
	for key, c in world.Crops do
		crop = crop or if c.crop == old then key else nil
	end
	local swap = { [old] = id }
	if crop then
		swap[crop], swap[world.Crops[crop].seed] = id, id .. "_seed"
	end
	for _, new in swap do
		if world.Items[new] or world.Crops[new] or world.MillRecipes[new] or world.Crafting.byId[new] or world.Battle[new] then
			return nil, `"{new}" is taken already. Choose another name.`
		end
	end
	local gear = world.Crafting.gear[old]
	if gear and gear.slot ~= "charm" and not world.Crafting.UPGRADE_METAL[string.match(id, "^(%a+)_")] then
		return nil, `The first word of a weapon's or armour's name decides the metal of its upgrades. Start with one of: {table.concat(keys(world.Crafting.UPGRADE_METAL), ", ")}.`
	end
	local changes = {}
	local function copy(record: any, called: string?, more: ((string, string, { any }) -> string)?)
		local place, path = PLACES[record.kind], record.path
		local key = if type(path[1]) == "table" then nil else swap[path[1]] or id
		local to = if key then { key } else { { id = id } }
		table.insert(changes, { key = `copy/{id}/{record.kind}/{key or id}`, file = place[1], copy = id, what = `New: {called or name} ({key or id}), copied from {Content.name(world, old)}. {record.words}`, apply = function(text)
			local entry = Literal.find(text, place[2], path) :: string
			for from, new in swap do
				entry = string.gsub(string.gsub(entry, `"{from}"`, `"{new}"`), `%f[%w_]{from}(%s*=)`, `{new}%1`)
			end
			if type(path[1]) == "table" then
				entry = string.gsub(entry, '([^%w_]id%s*=%s*)"[^"]*"', `%1"{id}"`, 1)
			end
			text = Literal.after(text, place[2], path, if key then `{key} = {entry}` else entry)
			if called then
				text = Literal.put(text, place[2], under(to, "name"), written(called))
			end
			return if more then more(text, place[2], to) else text
		end })
	end
	local about, from = Content.of(world, old)
	if crop then
		copy(Content.of(world, world.Crops[crop].seed)[1], name .. " Seed")
	end
	local function last(list: any): string
		local most = 0
		for _, each in list do
			most = math.max(most, each.order or 0)
		end
		return written(most + 1)
	end
	for _, record in about do
		copy(record, if record.value.name and record.kind ~= "berry" then name else nil)
	end
	for _, record in from do
		if record.kind == "crop" and crop == record.path[1] then
			copy(record, name, function(text, head, to)
				return Literal.put(text, head, under(to, "order"), last(world.Crops))
			end)
		elseif (record.kind == "recipe" or record.kind == "mill") and not (record.kind == "mill" and record.value.station == "seeds") then
			copy(record, if record.kind == "mill" then name else nil, if record.kind == "mill" then function(text, head, to)
				return Literal.put(text, head, under(to, "order"), last(world.MillRecipes))
			end else nil)
			break -- one way to make it is enough
		end
	end
	return changes, nil
end

-- Puts an item in a shop, at the end of its list
function Content.stock(world: any, shop: string, id: string, price: string, words: string): (any, string?)
	local n = tonumber(price)
	words = string.match(words, "^%s*(.-)%s*$") :: string
	if not n or n ~= n or n < 1 or n > 1e9 or n % 1 ~= 0 then
		return nil, "Type its price first: a whole number of coins."
	elseif words == "" or not utf8.len(words) then
		return nil, "Type a short text first, to tell players what it's for."
	end
	local entry = `\{ id = "{id}", price = {written(n)}, {if world.Battle[id] then "battle = true, " else ""}text = {written(words)} \}`
	local place, count = PLACES.stock, #world.Vendors[shop].stock
	return { key = `stock/{shop}/{id}`, file = place[1], what = `{Content.name(world, id)}, now sold in {world.Vendors[shop].name}`, words = `{n} coins`, apply = function(text)
		return Literal.after(text, place[2], { shop, "stock", count }, entry)
	end }, nil
end

---------------------------------------------------------------- Trying and saving

-- The game with all the changes in it, and the changes that do something. Errors if it wouldn't load.
-- loose: leave out changes that no longer fit, such as one to a new item that was dropped
function Content.try(base: any, changes: { any }, loose: boolean?): (any, { any })
	local texts, kept = table.clone(base.texts), {}
	for _, change in changes do
		local fits, text = pcall(change.apply, texts[change.file])
		if fits and text ~= texts[change.file] then
			texts[change.file] = text
			table.insert(kept, change)
		elseif not fits and not loose then
			error(text, 0)
		end
	end
	return Content.read(texts), kept
end

-- What a set of changes does: the prices it moves, and what it would break. Lists of words.
function Content.effects(before: any, after: any): ({ string }, { string }, { string })
	local prices, broken, notes = {}, {}, {}
	for _, id in after.ids do
		local a, b = before.Items[id], after.Items[id]
		if a and b and a.sell ~= b.sell and not a.base and after.made[id] then
			table.insert(prices, `{b.name}: {a.sell or "no price"} -> {b.sell or "no price"} coins`)
		end
	end
	local wrong, extra = Content.problems(before)
	local wrongNow, extraNow = Content.problems(after)
	for _, words in keys(wrongNow) do
		if not wrong[words] then
			table.insert(broken, words)
		end
	end
	for _, words in keys(extraNow) do
		if not extra[words] then
			table.insert(notes, words)
		end
	end
	return prices, broken, notes
end

local function back(saved: { any }, plugin: string, what: string): string?
	for i = #saved, 1, -1 do
		local s = saved[i]
		local old, new = Source.lines(s.after, s.before)
		local done, why = Source.replace(s.target, old, new, { plugin = plugin, what = what }, function()
			return if Editor:GetEditorSource(s.target) == s.before then nil else "It didn't come back as it was"
		end)
		if not done then
			return `{s.target.Name}: {why}`
		end
		table.remove(saved, i)
	end
	return nil
end

-- Writes the changes, each on its own in the change log. All of them, or none. Returns what Content.back needs, or nil and why.
function Content.save(before: any, after: any, changes: { any }, plugin: string): (any, string?)
	for file, text in Content.texts() do
		if text ~= before.texts[file] then
			return nil, `{file} has been changed since this panel read it. Press Read the files again.`
		end
	end
	local saved, problem = {}, nil
	for _, change in changes do
		local target = script_(change.file)
		local text = Editor:GetEditorSource(target)
		local new = change.apply(text)
		if new ~= text then
			local old, put = Source.lines(text, new)
			local done, why = Source.replace(target, old, put, { plugin = plugin, what = if change.copy or not change.words then change.what else `{change.what}: {change.words}` }, function()
				return if Editor:GetEditorSource(target) == new then nil else "The file didn't read back right"
			end)
			if not done then
				problem = why
				break
			end
			table.insert(saved, { target = target, before = text, after = new })
		end
	end
	if not problem then
		local fine, now = pcall(Content.read, Content.texts())
		if not fine then
			problem = tostring(now)
		elseif not Same(now.Items, after.Items) or not Same(now.texts, after.texts) then
			problem = "The files didn't read back right."
		end
	end
	if problem then
		local stuck = back(saved, plugin, "Taken back: the save didn't finish")
		return nil, `{problem} {if stuck then `SOME OF IT COULD NOT BE TAKEN BACK. {stuck}` else "Nothing was changed."}`
	end
	return saved, nil
end

-- Takes a save back, if the files are still as it left them
function Content.back(saved: { any }, plugin: string): string?
	local newest = {}
	for _, s in saved do
		newest[s.target] = s.after
	end
	for target, text in newest do
		if Editor:GetEditorSource(target) ~= text then
			return `{target.Name} has been changed since.`
		end
	end
	return back(saved, plugin, "Took the last save back")
end

return Content
