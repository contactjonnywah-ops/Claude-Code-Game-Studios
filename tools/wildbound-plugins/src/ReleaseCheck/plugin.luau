--[[
	Release Check: one page that says what still blocks publishing Wildbound. It changes nothing in the place.
	Built into ReleaseCheck.rbxmx by build.mjs; edit the files in src, not that one.
]]
local RunService = game:GetService("RunService")
if RunService:IsRunning() then
	return
end
local Selection = game:GetService("Selection")
local Core = script:WaitForChild("Core")
local ChangeLog, Place, Ui = require(Core.ChangeLog), require(Core.Place), require(Core.Ui)
local Checks = require(script.Checks)
local MOST = 40 -- lines shown of one level; more would make the panel slow

local ui = Ui.new(plugin, "ReleaseCheck", "Release Check", "It lists what still needs doing before you publish. It never changes anything.")
local findings, running, cancelled = {}, false, false
-- named after this plugin: plugins saved on this computer may share one file of settings
local fine, counts = plugin:GetSetting("releaseFine"), plugin:GetSetting("releaseCounts")
fine, counts = if type(fine) == "table" then fine else {}, if type(counts) == "table" then counts else {}

local check, result, progress, list
local function show()
	if list then
		ui:remove(list)
	end
	list = ui:group()
	local by, hidden, waiting = {}, 0, false
	for _, f in findings do
		waiting = waiting or f.key == "log" and f.level == "fix"
		if f.level == "look" and fine[f.key] then
			hidden += 1
		else
			by[f.level] = by[f.level] or {}
			table.insert(by[f.level], f)
		end
	end
	local todo = #(by.fix or {})
	result.Text = if todo == 0 then "Nothing here blocks publishing." else `{todo} thing{if todo == 1 then "" else "s"} to fix before you publish.`
	for _, level in Checks.LEVELS do
		local rows = by[level[1]] or {}
		if #rows > 0 then
			ui:text(`{level[2]} ({#rows})`, "section", list)
		end
		for n = 1, math.min(#rows, MOST) do
			local f = rows[n]
			ui:text(f.text, nil, list)
			if f.fix then
				ui:text(f.fix, "dim", list)
			end
			if f.items then
				ui:button("Show", false, function()
					local there = {}
					for _, item in f.items do
						if item == workspace or item:IsDescendantOf(game) then
							table.insert(there, item)
						end
					end
					Selection:Set(there)
				end, list)
			end
			if level[1] == "look" then
				ui:button("This is fine", false, function()
					fine[f.key] = true
					plugin:SetSetting("releaseFine", fine)
					show()
				end, list)
			end
		end
		if #rows > MOST then
			ui:text(`And {#rows - MOST} more.`, "dim", list)
		end
	end
	if waiting then
		ui:summary(ChangeLog.summary, list)
	end
	if by.fine then
		local lines = {}
		for _, f in by.fine do
			table.insert(lines, f.text)
		end
		ui:text(`Fine ({#lines})`, "section", list)
		ui:text(table.concat(lines, "\n"), "dim", list)
	end
	if hidden > 0 then
		ui:button(`Show the {hidden} marked "This is fine" again`, false, function()
			table.clear(fine)
			plugin:SetSetting("releaseFine", fine)
			show()
		end, list)
	end
	ui:text("Check this one yourself", "section", list)
	ui:text("The place file must stay under 100 MB, and a plugin can't see its size. In Studio's File menu, save a copy to a file, then look at the file's size. It was about 52 MB in December.", "dim", list)
end

local function thousands(n: number): string
	local text = string.gsub(string.reverse(tostring(n)), "(%d%d%d)", "%1,")
	return (string.gsub(string.reverse(text), "^,", ""))
end

local size
local function run()
	if running then
		return
	elseif not RunService:IsEdit() then
		result.Text = "Stop the game first. Release Check only works while you're editing."
		return
	end
	running, cancelled, check.Visible, result.Text = true, false, false, ""
	local ok, answer, count = pcall(Checks.run, function(words, done)
		if cancelled then
			error("cancelled", 0)
		end
		progress.set(words, done)
	end)
	running, check.Visible = false, true
	progress.hide()
	if ok then
		findings = answer
		local key = tostring(game.PlaceId)
		local before = counts[key]
		local change = if before then count.all - before.all else 0
		size.Text = `{thousands(count.all)} objects in the place, {thousands(count.meshes)} of them meshes. `
			.. (if not before then "Next time you'll see how that has changed." elseif change == 0 then `The same as on {before.when}.` else `{thousands(math.abs(change))} {if change > 0 then "more" else "fewer"} than on {before.when}.`)
		counts[key] = { all = count.all, when = os.date("%Y-%m-%d %H:%M") }
		plugin:SetSetting("releaseCounts", counts)
		show()
	elseif answer == "cancelled" then
		result.Text = if list then "Cancelled. The list below is from the check before." else "Cancelled."
	else
		result.Text = `The check stopped: {answer}`
	end
end

local ok, why = Place()
if ok then
	check = ui:button("Check", true, run)
	progress = ui:progress(function()
		cancelled = true
	end)
	result = ui:text("Press Check. It loads every picture and sound once, so it can take a minute.")
	size = ui:text("", "dim")
else
	ui:text(`{why} Release Check only works in your game's place.`)
end

plugin.Unloading:Connect(function()
	cancelled = true
	ui.changed:Disconnect()
end)
