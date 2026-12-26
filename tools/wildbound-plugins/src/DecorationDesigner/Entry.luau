-- A decoration as the game's data: its entry in Data/Buildings, which is written, and its lines for Data/Crafting, which are shown.
-- The game's own code reads them on a trial copy first, and its own Visuals.build makes the preview.
local Editor = game:GetService("ScriptEditorService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Core = script.Parent.Core
local Data, Literal, Names, Record, Source = require(Core.Data), require(Core.Literal), require(Core.Names), require(Core.Record), require(Core.Source)
local Pad = require(script.Parent.Pad)
local Entry = {}

local BUILDINGS, CRAFTING = "GameCore.Data.Buildings", "GameCore.Data.Crafting"
local LIST, ITEMS, RECIPES, SETS = "local list = {", "Crafting.items = {", "Crafting.recipes = {", "Crafting.sets = {"

local function file(name: string): any
	return (ReplicatedStorage :: any).GameCore.Data[name]
end

local function models(): Instance?
	local assets = ReplicatedStorage:FindFirstChild("GameAssets")
	return assets and assets:FindFirstChild("Buildings")
end

-- The game's data as it is: { Buildings, Crafting, Items, Visuals, texts }
function Entry.read(texts: any?): any
	local world: any = { texts = texts or { [BUILDINGS] = Editor:GetEditorSource(file("Buildings")), [CRAFTING] = Editor:GetEditorSource(file("Crafting")) } }
	world.Buildings, world.Crafting, world.Items, world.Visuals = Data(world.texts, BUILDINGS, CRAFTING, "GameCore.Data.Items", "GameCore.Visuals")
	return world
end

-- The decorations made of simple shapes, to start a new one from
function Entry.examples(world: any): { any }
	local out, place = {}, models()
	for _, def in world.Buildings.list do
		if not def.kind and def.cost[def.id .. "_kit"] and not (place and place:FindFirstChild(def.id)) then
			table.insert(out, def)
		end
	end
	table.sort(out, function(a, b)
		return a.name < b.name
	end)
	return out
end

local function whole(words: string, least: number): number?
	local n = tonumber(words)
	return if n and n % 1 == 0 and n >= least and n < 1e6 then n else nil
end

-- "Softwood Log 4, Stone 2" -> { softwood_log = 4, stone = 2 } as the file writes it
local function materials(items: any, typed: string): (string?, string?)
	local out, seen = {}, {}
	for part in string.gmatch(typed, "[^,]+") do
		local name, amount = string.match(part, "^%s*(.-)%s+(%d+)%s*$")
		local n = amount and whole(amount :: string, 1)
		if not n then
			return nil, "Type the materials like this: Softwood Log 4, Stone 2"
		end
		local id, why = Names.item(items, name :: string)
		if not id then
			return nil, why
		elseif seen[id] then
			return nil, `{name} is in the materials twice.`
		end
		seen[id] = true
		table.insert(out, `{id} = {n}`)
	end
	return if #out > 0 then `\{ {table.concat(out, ", ")} \}` else nil, "Type the materials it costs, for example: Softwood Log 4, Stone 2"
end

-- form: { name, materials, set (an id, or "none"), makes, time, points, level }, as typed. found: Pad.read's answer.
-- Returns { id, kit, name, entry, lines, texts, world = the game with it in, def, sells, costs }, or nil and why
function Entry.plan(world: any, form: any, found: any): (any, string?)
	local name = string.gsub(string.match(form.name, "^%s*(.-)%s*$") :: string, "%s+", " ")
	local id = Names.id(name)
	local kit = id .. "_kit"
	local place = models()
	if not string.find(id, "^%l") or not utf8.len(name) then
		return nil, "Type its name first. It must start with a letter."
	elseif string.find(id, "_%d$") then
		return nil, "Its name can't end in a number: the game takes that for a better version of another building."
	elseif world.Buildings.byId[id] or world.Items[kit] or world.Crafting.byId[kit] or place and place:FindFirstChild(id) then
		return nil, `The game has "{id}" already. Choose another name.`
	end
	local input, why = materials(world.Items, form.materials)
	if not input then
		return nil, why
	end
	local makes, time = whole(form.makes, 1), whole(form.time, 1)
	if not makes or not time then
		return nil, `Type {if makes then "how many seconds it takes to make" else "how many one crafting makes"}: a whole number, 1 or more.`
	end
	local set, at = nil :: any, 0
	for i, each in world.Crafting.sets do
		if each.id == form.set then
			set, at = each, i
		end
	end
	-- a set is a chain in the research tree: the new one comes after its last piece
	local after = if set then set.pieces[#set.pieces] else nil
	local points = if after then whole(form.points, 0) else 0
	local level = if after then world.Crafting.byId[after].tier else whole(form.level, 1)
	if not points then
		return nil, "Type how many knowledge points it costs to research: a whole number, 0 or more."
	elseif not level or level > 3 then
		return nil, "Type the Workbench level it needs: 1, 2 or 3."
	end

	local quoted = string.format("%q", name)
	local entry = `\{\n\t\tid = "{id}", name = {quoted}, w = {found.w}, d = {found.d}, cost = \{ {kit} = 1 \},\n\t\tparts = \{\n\t\t\t{table.concat(found.lines, ",\n\t\t\t")},\n\t\t\},\n\t\}`
	local item = `{kit} = \{ name = {quoted}, category = K, stack = 999, sell = 1 \}` -- (its price is worked out in Data/Items)
	local recipe = `R(\{ id = "{kit}", station = "bench", branch = "decor", tier = {level}, kp = {points}, {if after then `after = "{after}", ` else ""}time = {time}, input = {input}, output = \{ {kit} = {makes} \} \})`
	local lines = { `In Crafting.items: {item},`, `In Crafting.recipes: {recipe},` }
	if set then
		table.insert(lines, `In Crafting.sets, at the end of the pieces of {set.name}: "{kit}"`)
	end

	-- after the last piece of its set, or at the end
	local list = world.Buildings.list
	local last = list[#list].id
	local pieces = world.Crafting.sets[#world.Crafting.sets].pieces
	local beside = after or pieces[#pieces]
	for _, def in list do
		if after and def.cost[after] then
			last = def.id
		end
	end
	local fine, plan = pcall(function()
		local crafting = Literal.after(world.texts[CRAFTING], ITEMS, { beside }, item)
		crafting = Literal.after(crafting, RECIPES, { { id = beside } }, recipe)
		if set then
			crafting = Literal.after(crafting, SETS, { at, "pieces", #set.pieces }, `"{kit}"`)
		end
		local buildings = Literal.after(world.texts[BUILDINGS], LIST, { { id = last } }, entry)
		local new = Entry.read({ [BUILDINGS] = buildings, [CRAFTING] = crafting })
		local def = new.Buildings.byId[id]
		assert(#new.Buildings.list == #list + 1 and def.name == name and #def.parts == #found.lines, "The entry didn't read back right")
		assert(new.Crafting.byId[kit].output[kit] == makes and (not set or new.Crafting.setOf[kit].set.id == set.id), "The recipe didn't read back right")
		local costs = 0
		for each, n in new.Crafting.byId[kit].input do
			costs += (new.Items[each].sell or new.Items[each].value or 0) * n
		end
		return { id = id, kit = kit, name = name, entry = entry, lines = lines, text = buildings, world = new, def = def, sells = new.Items[kit].sell, costs = costs, makes = makes, set = set and set.name, level = level, points = points }
	end)
	if not fine then
		return nil, `The game wouldn't load with it: {plan}`
	end
	return plan
end

-- Takes a save back: the entry, and the model if there is one
function Entry.back(saved: any, plugin: string): string?
	local target = file("Buildings")
	if Editor:GetEditorSource(target) ~= saved.after then
		return "Data/Buildings has been changed since."
	end
	local old, new = Source.lines(saved.after, saved.before)
	local done, why = Source.replace(target, old, new, { plugin = plugin, what = `Took the decoration {saved.name} ({saved.id}) out again. Leave its lines out of Data/Crafting too` })
	if done and saved.model and saved.model.Parent then
		done, why = Record(`Take back {saved.name}`, function()
			saved.model.Parent = nil
		end)
	end
	return if done then nil else why
end

-- Writes the entry, puts a model where the game looks for it, and then has the game build it and compares. Returns what Entry.back needs, or nil and why.
function Entry.save(world: any, plan: any, pad: any, found: any, plugin: string): (any, string?)
	local target = file("Buildings")
	local before = Editor:GetEditorSource(target)
	if before ~= world.texts[BUILDINGS] or Editor:GetEditorSource(file("Crafting")) ~= world.texts[CRAFTING] then
		return nil, "The game's files have changed since you pressed Check it. Check it again."
	elseif found.model and not models() then
		return nil, "ReplicatedStorage.GameAssets.Buildings is missing, and the model belongs there."
	end
	local old, new = Source.lines(before, plan.text)
	local what = `New decoration: {plan.name} ({plan.id}).{if found.model then ` Its model is ReplicatedStorage.GameAssets.Buildings.{plan.id}.` else ""} It has no picture in Data/ItemIcons yet. STILL TO ADD to Data/Crafting, or players can't craft it:\n{table.concat(plan.lines, "\n")}`
	local done, why = Source.replace(target, old, new, { plugin = plugin, what = what }, function()
		return if Data(BUILDINGS).byId[plan.id] then nil else "The file didn't read back right"
	end)
	if not done then
		return nil, why
	end
	local saved: any = { id = plan.id, name = plan.name, before = before, after = plan.text }
	if found.model then
		done, why = Record(`Add {plan.name}`, function()
			local model = Instance.new("Model")
			model.Name = plan.id
			local back = Pad.origin(pad):Inverse()
			for _, thing in found.things do
				local part = thing:Clone()
				part.CFrame, part.Anchored = back * part.CFrame, true
				part.Parent = model
			end
			local parts = model:GetChildren() :: any
			parts[1].PivotOffset = parts[1].CFrame:Inverse()
			model.PrimaryPart = parts[1]
			model:SetAttribute("Height", found.height)
			model.Parent = models()
			saved.model = model
		end)
	end
	if done then
		local fine, wrong = pcall(function()
			local buildings, visuals = Data(BUILDINGS, "GameCore.Visuals")
			local built = visuals.build(buildings.byId[plan.id])
			local differences = Pad.compare(built, pad, found.things)
			built:Destroy()
			return differences[1]
		end)
		why = if fine then wrong else tostring(wrong)
	end
	if why then
		local stuck = Entry.back(saved, plugin)
		return nil, `{why} {if stuck then `IT COULD NOT BE TAKEN BACK. {stuck}` else "Nothing was changed."}`
	end
	return saved
end

return Entry
