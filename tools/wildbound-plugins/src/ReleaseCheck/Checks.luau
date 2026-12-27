-- Everything that should be right before Wildbound is published. Nothing here changes the place.
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local Core = script.Parent.Core
local ChangeLog, Data = require(Core.ChangeLog), require(Core.Data)
local Sounds = require(script.Parent.Sounds) -- Sound Desk's list
local Checks = {}

Checks.LEVELS = { { "fix", "Fix before publishing" }, { "look", "Worth a look" }, { "unsure", "Couldn't be checked" } } -- and "fine"
local PLACES = { "Workspace", "ReplicatedFirst", "ReplicatedStorage", "ServerScriptService", "ServerStorage", "StarterGui", "StarterPack", "StarterPlayer", "Lighting", "MaterialService", "SoundService" }
local BELONGS = { Town = true, Wilds = true, Outposts = true, Mine = true, BattleArenas = true, Terrain = true }
local TESTS = { BuildTest = "sample cabins", ExpeditionPreview = "a preview of an expedition", SpeedTest = "a speed test" }
local PASSES = { BUILDER_PASS_ID = "Master Builder", SHOPKEEPER_PASS_ID = "Shopkeeper", OVERFLOW_PASS_ID = "bag overflow" }
local ATTRIBUTES = { Hour = "the time of day stands still for every player", ShowName = "it is left over from testing the place names", Island = "the game decides by itself which kind of server it is, and this gets in its way" }
local AT_ONCE = 8 -- files loading together

local function many(n: number, one: string, more: string): string
	return `{n} {if n == 1 then one else more}`
end

-- Did a Sound or an ImageLabel load? Returns nil, or what is wrong.
local function fetch(item: any): string?
	local status
	ContentProvider:PreloadAsync({ item }, function(_, how)
		status = how
	end)
	if status == Enum.AssetFetchStatus.Success or not status and item.IsLoaded then
		return nil
	end
	return if status == Enum.AssetFetchStatus.TimedOut then "slow" else "gone"
end

--[[
	Runs every check. step(words, 0 to 1) is called often, and may stop everything with an error.
	Returns the findings and how many objects the place holds: { all, meshes }.
	A finding: { level, key, text, fix = what to do, items = what to select }
]]
function Checks.run(step: (string, number) -> ()): ({ any }, any)
	local out = {}
	local function add(level: string, key: string, text: string, fix: string?, items: { any }?)
		table.insert(out, { level = level, key = key, text = text, fix = fix, items = items })
	end
	-- One check going wrong must not hide the others
	local function try(what: string, check: () -> ())
		local ok, why = pcall(check)
		if not ok then
			if why == "cancelled" then
				error(why, 0)
			end
			add("unsure", what, `{what} couldn't be checked: {why}`)
		end
	end

	step("Settings", 0)
	try("The game's settings", function()
		local config = Data("GameCore.Config")
		if config.STUDIO_MODE == "base" then
			add("fine", "mode", "Play in Studio starts on an island.")
		else
			add("look", "mode", `Play in Studio starts in "{config.STUDIO_MODE}", not on an island. Players won't notice: only Studio uses this.`, 'Ask Claude to set STUDIO_MODE back to "base" in GameCore.Config.')
		end
		for _, key in { "DATASTORE_NAME", "MARKET_DATASTORE" } do
			local name, what = config[key], if key == "DATASTORE_NAME" then "Players' progress" else "The market"
			if type(name) ~= "string" or name == "" then
				add("fix", key, `{what} has no name to save under ({key}).`, "Ask Claude to put the real name back in GameCore.Config.")
			elseif string.sub(string.upper(name), 1, 8) == "PLAYTEST" then
				add("fix", key, `{what} is saved with your test data: {key} is "{name}".`, "Ask Claude to put the real name back in GameCore.Config.")
			else
				add("fine", key, `{what} is saved under "{name}".`)
			end
		end
		local used = {}
		for _, key in { "BUILDER_PASS_ID", "SHOPKEEPER_PASS_ID", "OVERFLOW_PASS_ID" } do
			local id, name = config[key], PASSES[key]
			if type(id) ~= "number" or id <= 0 then
				add("look", key, `The {name} pass has no id ({key}). The game works, but nobody can buy it.`, "Make the pass on Roblox's Creator Dashboard, then ask Claude to put its id in GameCore.Config.")
			elseif used[id] then
				add("fix", key, `The {name} pass has the same id as the {used[id]} pass, so whoever buys one gets both.`, `Ask Claude to correct {key} in GameCore.Config.`)
			else
				used[id] = name
				add("fine", key, `The {name} pass has an id.`)
			end
		end
		local packs, wrong = 0, false
		for id, gems in config.GEM_PRODUCTS or {} do
			packs += 1
			wrong = wrong or type(id) ~= "number" or id < 1 or type(gems) ~= "number" or gems < 1
		end
		if wrong then
			add("fix", "gems", "A gem pack isn't written as a product id and a number of gems (GEM_PRODUCTS).", "Ask Claude to correct GEM_PRODUCTS in GameCore.Config: players could pay and get nothing.")
		elseif packs == 0 then
			add("look", "gems", "There are no gem packs to buy (GEM_PRODUCTS). The game works without them.", "Make the products on Roblox's Creator Dashboard, then ask Claude to put their ids in GameCore.Config.")
		else
			add("fine", "gems", `{many(packs, "gem pack is", "gem packs are")} set up.`)
		end
	end)

	try("Script changes", function()
		local n = #ChangeLog.entries()
		if n > 0 then
			add("fix", "log", `{many(n, "script change was", "script changes were")} made in Studio, and your main Claude account may not have {if n == 1 then "it" else "them"} yet. Its next update could undo {if n == 1 then "it" else "them"}.`, "Copy the summary below into your main Claude chat. That account empties the list when it's done.")
		else
			add("fine", "log", "No script changes are waiting for your main Claude account.")
		end
	end)

	try("Workspace", function()
		for _, name in { "Hour", "ShowName", "Island" } do
			local value = workspace:GetAttribute(name)
			if value ~= nil then
				add("fix", name, `Workspace has the attribute {name} ({value}): {ATTRIBUTES[name]}.`, "Press Show, find Attributes at the bottom of the Properties window, and delete it there.", { workspace })
			else
				add("fine", name, `Workspace has no attribute {name}.`)
			end
		end
		local extra, order = {}, {}
		for _, item in workspace:GetChildren() do
			if BELONGS[item.Name] or item.ClassName == "Camera" or not item.Archivable then
				continue
			end
			local key = `{item.ClassName} {item.Name}`
			if not extra[key] then
				extra[key] = {}
				table.insert(order, key)
			end
			table.insert(extra[key], item)
		end
		for _, key in order do
			local items = extra[key]
			local item, test = items[1], TESTS[items[1].Name]
			if test then
				add("fix", "test " .. key, `{item.Name} is still in Workspace: {test}.`, "Press Show, then delete it if you're done with it.", items)
			else
				add("look", "extra " .. key, `{if #items > 1 then `{#items} objects called "{item.Name}" lie` else `"{item.Name}" ({item.ClassName}) lies`} loose in Workspace. The game doesn't know {if #items > 1 then "them" else "it"}: perhaps an imported model.`, "Press Show. Delete it, or move it to where it belongs.", items)
			end
		end
		if #order == 0 then
			add("fine", "extra", "Nothing is left over in Workspace.")
		end
	end)

	-- Roblox may not let plugins read some of these, so each is tried on its own
	for _, s in {
		{ "The lighting style", Lighting, "LightingStyle", Enum.LightingStyle.Realistic, "Realistic", "The edges between two grounds turn blurry otherwise. Set it in the Properties of Lighting." },
		{ "Streaming", workspace, "StreamingEnabled", true, "on", "Without it every player's device loads the whole world at once. Set it in the Properties of Workspace." },
		{ "The streaming distance", workspace, "StreamingTargetRadius", 768, "768", "Set StreamingTargetRadius in the Properties of Workspace." },
		{ "The smallest streaming distance", workspace, "StreamingMinRadius", 384, "384", "Set StreamingMinRadius in the Properties of Workspace." },
		{ "Unloading of far scenery", workspace, "StreamOutBehavior", Enum.StreamOutBehavior.Opportunistic, "Opportunistic", "Set StreamOutBehavior in the Properties of Workspace." },
	} :: { any } do
		local ok, value = pcall(function()
			return s[2][s[3]]
		end)
		if not ok then
			add("unsure", s[3], `{s[1]} can't be read by a plugin. It should be {s[5]}.`, `Press Show and look for {s[3]} in the Properties window.`, { s[2] })
		elseif value == s[4] then
			add("fine", s[3], `{s[1]} is {s[5]}.`)
		else
			local is = if value == false then "off" elseif typeof(value) == "EnumItem" then value.Name else tostring(value)
			add("fix", s[3], `{s[1]} is {is}, and should be {s[5]}.`, s[6], { s[2] })
		end
	end

	local files = {} -- { name, id, class, property }: what must load
	try("Item pictures", function()
		local items, icons, art = Data("GameCore.Data.Items", "GameCore.Data.ItemIcons", "GameCore.Data.UiArt")
		local bare = {}
		for id, item in items do
			if type(item) == "table" and not icons.get(id) then
				table.insert(bare, item.name or id)
			end
		end
		table.sort(bare)
		if #bare > 0 then
			add("look", "bare " .. table.concat(bare, ","), `{many(#bare, "item has", "items have")} no picture: {table.concat(bare, ", ", 1, math.min(#bare, 20))}{if #bare > 20 then ` and {#bare - 20} more` else ""}.`, "The game shows the name instead. Ask Claude to add them to Data/ItemIcons.")
		else
			add("fine", "bare", "Every item has a picture.")
		end
		for n, sheet in icons.sheets do
			table.insert(files, { `Item pictures, sheet {n}`, sheet.image, "ImageLabel", "Image" })
		end
		for name, id in art do
			table.insert(files, { `The window picture "{name}"`, id, "ImageLabel", "Image" })
		end
	end)
	try("Sounds", function()
		local list, problems = Sounds.list()
		for _, entry in list do
			for i, id in entry.ids do
				if id ~= "" then -- empty: silent on purpose
					table.insert(files, { `The sound "{entry.name}"{if #entry.ids > 1 then `, version {i}` else ""}`, id, "Sound", "SoundId" })
				end
			end
		end
		if #problems > 0 then
			error(table.concat(problems, "; "), 0)
		end
	end)
	try("Pictures and sounds", function()
		local wrong = 0
		for from = 1, #files, AT_ONCE do
			step("Loading every picture and sound", 0.05 + 0.6 * (from - 1) / #files)
			local left = 0
			for n = from, math.min(from + AT_ONCE - 1, #files) do
				local file = files[n]
				left += 1
				task.spawn(function()
					local item = Instance.new(file[3]) :: any
					item[file[4]] = file[2]
					local ok, problem = pcall(fetch, item)
					item:Destroy()
					if not ok or problem == "slow" then
						wrong += 1
						add("unsure", "load " .. file[1], `{file[1]} took too long to load.`, "Check again in a minute.")
					elseif problem then
						wrong += 1
						add("fix", "load " .. file[1], `{file[1]} doesn't load ({file[2]}).`, "It may be gone, or its owner may not allow it in your game. " .. (if file[3] == "Sound" then "Choose another in Sound Desk." else "Ask Claude to upload it again."))
					end
					left -= 1
				end)
			end
			while left > 0 do
				step("Loading every picture and sound", 0.05 + 0.6 * (from - 1) / #files)
				task.wait()
			end
		end
		if wrong == 0 and #files > 0 then
			add("fine", "load", `All {#files} pictures and sounds load.`)
		end
	end)

	local count, unsaved = { all = 0, meshes = 0 }, {}
	try("The number of objects", function()
		for n, name in PLACES do
			local todo, rested = { game:GetService(name) :: any }, os.clock()
			while #todo > 0 do
				for _, item in table.remove(todo):GetChildren() do
					if not item.Archivable then
						if name == "Workspace" and item.ClassName ~= "Camera" and item.ClassName ~= "Terrain" then
							table.insert(unsaved, item)
						end
						continue
					end
					count.all += 1
					if item.ClassName == "MeshPart" then
						count.meshes += 1
					end
					table.insert(todo, item)
				end
				if os.clock() - rested > 0.02 then
					step("Counting objects", 0.65 + 0.35 * n / #PLACES)
					task.wait()
					rested = os.clock()
				end
			end
		end
		if #unsaved > 0 then
			add("look", "unsaved", `{many(#unsaved, "object in Workspace is only a preview and won't", "objects in Workspace are only previews and won't")} be in the published game, such as "{unsaved[1]:GetFullName()}".`, "A Town Studio town must be kept with Upload and keep. Other plugins clear theirs away when you close them.", unsaved)
		end
	end)
	step("Done", 1)
	return out, count
end

return Checks
