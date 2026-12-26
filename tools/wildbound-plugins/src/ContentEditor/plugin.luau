--[[
	Content Editor: find, compare, change and add the game's items, recipes, crops, shops and finds.
	Built into ContentEditor.rbxmx by build.mjs; edit the files in src, not that one.
]]
local RunService = game:GetService("RunService")
if RunService:IsRunning() then
	return
end
local Core = script:WaitForChild("Core")
local ChangeLog, Names, Place, Ui = require(Core.ChangeLog), require(Core.Names), require(Core.Place), require(Core.Ui)
local Content = require(script.Content)

local NAME = "Content Editor"
local ui = Ui.new(plugin, "ContentEditor", NAME, "It finds every item in the game, shows what earns what, and changes prices, times, amounts and texts.")
local ok, why = Place()
if not ok then
	ui:text(`{why} {NAME} only works in your game's place.`)
	plugin.Unloading:Connect(function()
		ui.changed:Disconnect()
	end)
	return
end

local MOST = 40 -- rows shown at once
local base, world -- the game as it is in the files, and with the waiting changes in it
local changes, last = {} :: { any }, nil :: any -- last: what Content.back needs
local tab, item, search, money = "find", nil :: string?, "", "crops"
local open = {} :: { [any]: boolean } -- records whose fields are shown, by where they are written
local holder, page, result, showTab
local draw

local function tell(words: string)
	result.Text, result.Visible = words, words ~= ""
end

local function count(n: number, word: string): string
	return `{n} {word}{if n == 1 then "" else "s"}`
end

---------------------------------------------------------------- Changes

-- Reads the files again, with the waiting changes on top
local function read(): boolean
	local fine, problem = pcall(function()
		local new = Content.read(Content.texts())
		local with, kept = Content.try(new, changes, true)
		base, world, changes = new, with, kept
	end)
	if not fine then
		tell(`The game's data couldn't be read. {problem}`)
	end
	return fine
end

-- Adds changes (in place of earlier ones to the same thing). Returns why not, or nil.
local function change(new: { any }): string?
	local list = table.clone(changes)
	for _, each in new do
		local at
		for i, old in list do
			if old.key == each.key then
				at, each.was = i, old.was
			end
		end
		if at then
			list[at] = each
		else
			table.insert(list, each)
		end
	end
	local fine, with, kept = pcall(Content.try, base, list)
	if not fine then
		return `The game wouldn't load with that: {with}`
	end
	world, changes = with, kept
	return nil
end

local function waiting(): string
	if #changes == 0 then
		return "Nothing is waiting to be saved."
	end
	local _, broken = Content.effects(base, world)
	return `{count(#changes, "change")} waiting. {if #broken > 0 then `Not ready to save: {broken[1]}.` else "Nothing is in the game yet: look at them under Changes, then save."}`
end

---------------------------------------------------------------- Pieces of the panel

local function picture(id: string, parent: Instance, size: number, position: UDim2)
	local look = world.ItemIcons.get(id)
	if not look and world.ItemIcons.at[id] then
		look = { base = world.ItemIcons.at[id] }
	end
	local function image(pic: any, scale: number)
		if pic then
			ui:add("ImageLabel", parent, { BackgroundTransparency = 1, Size = UDim2.fromOffset(size * scale, size * scale), Position = position + UDim2.fromOffset(size * (1 - scale) / 2, size * (1 - scale) / 2), Image = pic.image,
				ImageRectOffset = Vector2.new(pic.x, pic.y), ImageRectSize = Vector2.new(world.ItemIcons.CELL, world.ItemIcons.CELL) })
		end
	end
	if look then
		image(look.base, 1)
		image(look.on, 0.5)
	end
end

local function row(id: string, words: string, parent: Instance)
	local button = ui:button(words, false, function()
		tab, item, open = "find", id, {}
		showTab("find")
		draw()
	end, parent, UDim2.new(1, 0, 0, 44))
	button.TextXAlignment, button.TextSize = Enum.TextXAlignment.Left, 15
	ui:add("UIPadding", button, { PaddingLeft = UDim.new(0, 48) })
	picture(id, button, 40, UDim2.fromOffset(-46, 2))
end

local function place(record: any, key: any?): string
	local out = { record.kind }
	for _, step in record.path do
		table.insert(out, if type(step) == "table" then step.id else tostring(step))
	end
	table.insert(out, tostring(key))
	return table.concat(out, "/")
end

local function drawFields(record: any, box: Instance)
	local fields = Content.fields(world, record)
	for _, field in fields do
		local show
		local function title(): string
			local probe = Content.change(world, record, field, field.words)
			for _, each in changes do
				if probe and each.key == probe.key then
					return `{field.name}: changed, was {each.was}`
				end
			end
			return field.name
		end
		show = ui:field(title(), field.words, function(typed)
			local new, problem = Content.change(world, record, field, typed)
			problem = if new then change({ new }) else problem
			if problem then
				tell(`{field.name}: {problem}`)
				show(title(), field.words)
				return
			end
			-- (not drawn again: that would lose a click on a button that ended the typing)
			show(title(), new.words)
			tell(waiting())
		end, box)
	end
	if #fields == 0 then
		ui:text("There is nothing to change here.", "dim", box)
	end
end

local function drawRecords(name: string, records: { any }, box: Instance, id: string)
	ui:text(name, "section", box)
	if #records == 0 then
		ui:text("Nothing in the data files.", "dim", box)
	end
	for _, record in records do
		local key = place(record)
		local group = ui:group(box)
		local words = record.words
		if (record.kind == "recipe" or record.kind == "mill") and not record.gives[id] then
			words = `For {Content.name(world, next(record.gives) :: string)}. {words}`
		end
		local inside
		local function toggle()
			if inside then
				ui:remove(inside)
				inside, open[key] = nil, nil
			else
				inside, open[key] = ui:group(group), true
				drawFields(record, inside)
			end
		end
		ui:button(words, false, toggle, group).TextXAlignment = Enum.TextXAlignment.Left
		if open[key] then
			toggle()
		end
	end
end

---------------------------------------------------------------- Find

local function typing(name: string, hint: string, box: Instance): any
	ui:text(name, "dim", box)
	return ui:add("TextBox", box, { Text = "", PlaceholderText = hint, Size = UDim2.new(1, 0, 0, 30), TextSize = 16, ClearTextOnFocus = false }, { BackgroundColor3 = "InputFieldBackground", TextColor3 = "MainText" })
end

local function drawCopy(id: string, box: Instance)
	ui:text("Copy this one and change it", "section", box)
	local cannot = Content.copyable(world, id)
	if cannot then
		ui:text(`Not this one: {cannot}.`, "dim", box)
		return
	end
	local name = typing("The new one's name in the game. Its id is made from it and can never change later.", "for example Moon Berry", box)
	ui:button("Copy it", false, function()
		local new, problem = Content.copy(world, id, name.Text)
		problem = if new then change(new) else problem
		if problem then
			tell(problem)
			return
		end
		item, open = Names.id(name.Text), {}
		tell(`This is the copy. Change what should be different. {waiting()}`)
		draw()
	end, box)
end

local function drawShops(id: string, box: Instance)
	if not world.Items[id] then
		return
	end
	local shops, chosen = {}, nil
	for shop, v in world.Vendors do
		if type(v) == "table" and v.stock then
			local there = false
			for _, s in v.stock do
				there = there or s.id == id
			end
			if not there then
				table.insert(shops, { shop, v.name })
			end
		end
	end
	table.sort(shops, function(a, b)
		return a[2] < b[2]
	end)
	ui:text("Sell it in a shop", "section", box)
	ui:choice(shops, nil, function(shop)
		chosen = shop
	end, box, 2)
	local price = typing(`Price in coins. More than twice what it sells for ({world.Items[id].sell or 0}).`, "", box)
	local words = typing("A short text for players", "for example For crafting", box)
	ui:button("Put it in the shop", false, function()
		local new, problem
		if chosen then
			new, problem = Content.stock(world, chosen, id, price.Text, words.Text)
			problem = if new then change({ new }) else problem
		else
			problem = "Choose a shop first."
		end
		tell(problem or waiting())
		if not problem then
			draw()
		end
	end, box)
end

local function drawItem(id: string, box: Instance)
	ui:button("Back to the list", false, function()
		item = nil
		draw()
	end, box)
	local head = ui:add("Frame", box, { Size = UDim2.new(1, 0, 0, 84), BackgroundTransparency = 1 })
	picture(id, head, 80, UDim2.fromOffset(0, 2))
	local def = world.Items[id]
	local words = ui:text(`{Content.name(world, id)}\n{id}{if def then `, {def.category}` else ", tool"}\n{if def and def.sell then `Sells for {def.sell} coins` else "Can't be sold at the Shipping Bin"}`, nil, head)
	words.Position, words.Size = UDim2.fromOffset(92, 8), UDim2.new(1, -92, 0, 0)
	if def and def.sell and world.made[id] then
		ui:text("Its price is worked out from its ingredients by the game, so it can't be typed in.", "dim", box)
	elseif def and def.base then
		ui:text(`The game makes this better grade from {Content.name(world, def.base)}.`, "dim", box)
	end
	local about, from, uses = Content.of(world, id)
	if next(open) == nil then
		for _, record in about do
			open[place(record)] = true
		end
	end
	if #about > 0 then
		drawRecords("About it", about, box, id)
	end
	drawRecords("Where it comes from", from, box, id)
	drawRecords("What it's used for", uses, box, id)
	local code = Content.mentioned(id)
	if #code > 0 then
		ui:text(`Also in the game's code: {table.concat(code, ", ")}.`, "dim", box)
	end
	drawCopy(id, box)
	drawShops(id, box)
end

local function drawFind(box: Instance)
	if item and world.names[item] then
		drawItem(item, box)
		return
	end
	item = nil
	local field = typing("Search by name, id or kind", "for example iron, seed or potion", box)
	field.Text = search
	local list
	local function show()
		if list then
			ui:remove(list)
		end
		list = ui:group(box)
		local found, wanted = 0, string.lower(string.match(search, "^%s*(.-)%s*$") :: string)
		for _, id in world.ids do
			local def = world.Items[id]
			if string.find(string.lower(world.names[id]), wanted, 1, true) or string.find(id, wanted, 1, true) or def and def.category == wanted then
				found += 1
				if found <= MOST then
					row(id, `{world.names[id]}\n{if def and def.sell then `sells for {def.sell}` elseif def then "can't be sold" else "tool"}`, list)
				end
			end
		end
		if found == 0 then
			ui:text("Nothing has that name.", nil, list)
		elseif found > MOST then
			ui:text(`And {found - MOST} more. Type more letters to find them.`, "dim", list)
		end
	end
	field:GetPropertyChangedSignal("Text"):Connect(function()
		if search ~= field.Text then
			search = field.Text
			show()
		end
	end)
	show()
end

---------------------------------------------------------------- Economy

local MONEY = {
	crops = "Coins a minute for one field, sold at the Shipping Bin, without skills, fertiliser or better grades. The seeds that come back plant it again.",
	recipes = "What a recipe adds: the price of what it makes, less the price of what goes in.",
	buying = "What shops and the seed list ask, and what the item sells back for. The closest to a resale first.",
	selling = "What one sells for at the Shipping Bin.",
}

local function drawMoney(box: Instance)
	local list
	local function show()
		if list then
			ui:remove(list)
		end
		list = ui:group(box)
		ui:text(`{MONEY[money]}{if #changes > 0 then " Your waiting changes are counted in." else ""}`, "dim", list)
		for _, each in Content.economy(world, money) do
			row(each.id, `{each.name}\n{each.words}`, list)
		end
	end
	ui:choice({ { "crops", "Crops" }, { "recipes", "Recipes" }, { "buying", "Buying" }, { "selling", "Selling" } }, money, function(id)
		money = id
		show()
	end, box, 2)
	show()
end

---------------------------------------------------------------- Changes and checks

local function lines(name: string, list: { string }, box: Instance)
	if #list > 0 then
		ui:text(name, "section", box)
		for i, words in list do
			if i > MOST then
				ui:text(`And {#list - MOST} more.`, "dim", box)
				break
			end
			ui:text(words, nil, box)
		end
	end
end

local function drawChanges(box: Instance)
	if #changes == 0 then
		ui:text("Nothing is waiting to be saved.", nil, box)
	else
		local prices, broken, notes = Content.effects(base, world)
		ui:text("Waiting to be saved", "section", box)
		for _, each in changes do
			ui:text(if each.was then `{each.what}: {each.was} -> {each.words}` else `{each.what}{if each.words then `, {each.words}` else ""}`, nil, box)
			ui:button("Drop this", false, function()
				local rest = {}
				for _, other in changes do
					if other ~= each and not (each.copy and other.copy == each.copy) then
						table.insert(rest, other)
					end
				end
				local fine, with, kept = pcall(Content.try, base, rest, true)
				if fine then
					world, changes = with, kept
				end
				tell(if fine then waiting() else `It couldn't be dropped: {with}`)
				draw()
			end, box)
		end
		lines("Prices this moves too", prices, box)
		lines("Must be put right first", broken, box)
		lines("Good to know", notes, box)
		if #broken == 0 then
			ui:button(`Save {if #changes == 1 then "this change" else `these {#changes} changes`} in the game's files`, true, function()
				local saved, problem = Content.save(base, world, changes, NAME)
				if saved then
					last, changes = saved, {}
					read()
					tell("Saved. Now press Copy summary for Claude at the bottom.")
				else
					tell(problem :: string)
				end
				draw()
			end, box)
		end
	end
	if last then
		ui:button("Take the last save back", false, function()
			local problem = Content.back(last, NAME)
			if not problem then
				last = nil
				read()
			end
			tell(problem or "The files are as they were before the last save. The change log says so too.")
			draw()
		end, box)
	end
	ui:button("Read the files again", false, function()
		if read() then
			tell(`Read. {waiting()}`)
		end
		draw()
	end, box)
	local wrong = Content.problems(base)
	local today = {}
	for words in wrong do
		table.insert(today, words)
	end
	table.sort(today)
	ui:text("Checks on the game as it is", "section", box)
	if #today == 0 then
		ui:text("All of them pass.", nil, box)
	else
		ui:text("These were there before you changed anything. They don't stop a save.", "dim", box)
		for _, words in today do
			ui:text(words, nil, box)
		end
	end
end

function draw()
	if page then
		ui:remove(page)
	end
	page = ui:group(holder)
	if world then
		if tab == "find" then
			drawFind(page)
		elseif tab == "money" then
			drawMoney(page)
		else
			drawChanges(page)
		end
	end
end

---------------------------------------------------------------- The panel

showTab = ui:choice({ { "find", "Find" }, { "money", "Economy" }, { "changes", "Changes" } }, tab, function(id)
	tab, item = id, nil
	draw()
end)
result = ui:text("")
result.Visible = false
holder = ui:group()
ui:summary(ChangeLog.summary)

local function opened()
	if ui.widget.Enabled and not world and read() then
		draw()
	end
end
ui.widget:GetPropertyChangedSignal("Enabled"):Connect(opened)
opened()
plugin.Unloading:Connect(function()
	ui.changed:Disconnect()
end)
