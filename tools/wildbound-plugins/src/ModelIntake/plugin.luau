--[[
	Model Intake: tidies a model from Import 3D and puts it where Wildbound looks for it.
	Built into ModelIntake.rbxmx by build.mjs; edit the files in src, not that one.
]]
local RunService = game:GetService("RunService")
if RunService:IsRunning() then
	return
end
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local Selection = game:GetService("Selection")
local Core = script:WaitForChild("Core")
local Place, Record, Ui = require(Core.Place), require(Core.Record), require(Core.Ui)
local Intake = require(script.Intake)

local MANY = 10000 -- shortcut: a round number for "heavy", set it from a phone test
local IN_VIEW = 1100000 -- triangles in view that still ran at 60 frames a second on Jonny's PC

local ui = Ui.new(plugin, "ModelIntake", "Model Intake", "It tidies a model you brought in with Import 3D and puts it where the game looks for it.")
local ok, why = Place()
if not ok then
	ui:text(`{why} Model Intake only works in your game's place.`)
	plugin.Unloading:Connect(function()
		ui.changed:Disconnect()
	end)
	return
end

local kinds, options = {}, nil
for _, kind in Intake.KINDS do
	kinds[kind.id] = kind
end
local kind, option, item = kinds.prop, nil, nil -- what it is, which one, and the selected import
local turn, fit, lift, everything = 0, true, 0, false
local refresh

local marks = Instance.new("Folder")
marks.Name, marks.Archivable, marks.Parent = "WildboundModelIntakeMarks", false, game:GetService("CoreGui")
local arrow = Instance.new("WireframeHandleAdornment")
arrow.Adornee, arrow.AlwaysOnTop, arrow.Thickness, arrow.Color3, arrow.Parent = workspace.Terrain, true, 4, Color3.fromRGB(255, 70, 160), marks

---------------------------------------------------------------- Panel

local result = ui:text("Import a model, select it, then choose what it is.")
local showKind
ui:text("What is it?", "section")
local kindList = {}
for _, each in Intake.KINDS do
	table.insert(kindList, { each.id, each.name })
end
local list, panel -- the names to choose from, and what is known about the model
local names, model

local function choose(new)
	option, turn = new, 0
	fit = kind.id ~= "creature" -- creatures of one body differ in height on purpose
	lift = 0
	if new and new.def and new.def.kind == "field" then
		local old = game:GetService("ReplicatedStorage").GameAssets:FindFirstChild("Buildings")
		old = old and old:FindFirstChild(new.id)
		lift = old and old:GetAttribute("CropLift") or 0
	end
	refresh()
end

local function drawNames()
	if list then
		ui:remove(list)
	end
	list = ui:group(names)
	local new, there, byId = {}, {}, {}
	for _, each in options[kind.id] do
		byId[each.id] = each
		table.insert(if each.there then there else new, { each.id, each.name })
	end
	local showNew, showThere
	local function pick(id)
		showNew(id)
		if showThere then
			showThere(id)
		end
		choose(byId[id])
	end
	ui:text(if #new == 0 then "All of these have a model already." else "Still without a model:", "dim", list)
	showNew = ui:choice(new, option and option.id, pick, list, 2)
	if #there > 0 then
		ui:button(if everything then "Hide those that have a model" else `Show the {#there} that have a model`, false, function()
			everything = not everything
			drawNames()
		end, list)
		if everything then
			showThere = ui:choice(there, option and option.id, pick, list, 2)
		end
	end
end

local function setKind(id: string)
	kind = kinds[id]
	showKind(id)
	drawNames()
end

local function prepare()
	local target, what, which, up = item, kind, option, if option.def and option.def.kind == "field" then lift else nil
	local made, kept
	local done, message = Record(`Prepare {which.name}`, function()
		local found = Intake.look(target, what, which, options[what.id], turn, fit) -- again: it may have been moved
		if #found.stop > 0 then
			error(found.stop[1], 0)
		end
		made, kept = Intake.prepare(target, what, which, found, up)
	end)
	if not done then
		result.Text = `Nothing was changed. {message}`
		return
	end
	options = Intake.options()
	option, item = nil, nil
	result.Text = `Done: {made:GetFullName()}.{if kept then ` The old one is kept as "{kept}" in ServerStorage.WildboundTools.Replaced.` else ""} Undo takes it back.`
	drawNames()
	refresh()
	Selection:Set({ made })
end

refresh = function()
	arrow:Clear()
	if panel then
		ui:remove(panel)
		panel = nil
	end
	if not item or not option then
		return
	end
	panel = ui:group(model)
	local here, now = panel, option
	ui:text(`{item.Name}, as {option.name}`, "section", here)
	local fine, found = pcall(Intake.look, item, kind, option, options[kind.id], turn, fit)
	if not fine then
		ui:text(`Couldn't look at it: {found}`, nil, here)
		return
	end
	for _, line in found.stop do
		ui:text(`Stops it: {line}`, nil, here)
	end
	for _, line in found.warn do
		ui:text(`Look at this: {line}`, nil, here)
	end
	for _, line in found.good do
		ui:text(`Good: {line}`, "dim", here)
	end
	local heavy = ui:text("Counting triangles...", "dim", here)
	if found.foot then
		local size, foot = found.size, found.foot
		local long, wide, y = size.Z / 2 + math.max(size.X, size.Z) * 0.6, size.X * 0.2, size.Y * 0.1
		local function at(x, z, up)
			return foot * Vector3.new(x, up or y, z)
		end
		arrow:AddPath({ at(0, 0), at(0, -long), at(-wide, -long + wide * 1.5), at(0, -long), at(wide, -long + wide * 1.5) }, false)
		ui:text("The pink arrow must point out of its front.", nil, here)
		if kind.id == "creature" then
			ui:text("If it doesn't, turn the creature in your modelling program and import it again.", "dim", here)
		else
			ui:button("Turn the arrow a quarter", false, function()
				turn = (turn + 1) % 4
				refresh()
			end, here)
		end
		ui:button(`Make it the expected size: {if fit then "On" else "Off"}`, false, function()
			fit = not fit
			refresh()
		end, here)
		if option.def and option.def.kind == "field" then
			ui:slider("Its soil, compared with a plain block field", -1, 3, 0.05, lift, function(value)
				return if value == 0 then "the same height" else `{math.abs(math.round(value * 100) / 100)} studs {if value > 0 then "higher" else "lower"}`
			end, function(value)
				lift = math.round(value * 100) / 100
			end, here)
		end
	end
	if #found.stop == 0 then
		ui:text(`It goes to {kind.path}.{if option.there == "pieces" then " Its old loose pieces stay, unused." elseif option.there then " The one there now is kept in ServerStorage.WildboundTools.Replaced." else ""}{if option.there and kind.id == "prop" then " Copies already standing in the world keep their old look." else ""}{if kind.id == "creature" then " The game uses it from that moment." else ""}`, "dim", here)
		ui:button(`Prepare {option.name}`, true, prepare, here)
	end
	task.spawn(function()
		local count = Intake.triangles(found.meshes)
		if panel == here and option == now then
			heavy.Text = if not count then "Studio wouldn't count its triangles. Your modelling program shows them."
				elseif count > MANY then `Look at this: {count} triangles is heavy. About {math.floor(IN_VIEW / count)} in view would fill what ran smoothly on your PC.`
				else `Good: {count} triangles.`
		end
	end)
end

-- An import named after something in the game is taken to be that
local function guess(name: string): (string?, any)
	local id = string.gsub(string.lower(name), "[^%w]+", "_")
	for _, each in Intake.KINDS do
		for _, one in options[each.id] do
			if one.id == id then
				return each.id, one
			end
		end
	end
	return nil
end

local function selected()
	if not ui.widget.Enabled or not options then
		return
	end
	local picked = Selection:Get()
	local first = picked[1]
	local reason = if #picked == 0 then nil elseif #picked > 1 then "Select one model at a time." else Intake.refuse(first)
	if #picked ~= 1 or reason then
		if item and reason then
			result.Text = reason
		end
		item = nil
		refresh()
		return
	end
	if first == item then
		return
	end
	item = first
	local id, one = guess(first.Name)
	if id then
		kind = kinds[id]
		option = one
		everything = everything or one.there
		setKind(id)
		choose(one)
		result.Text = `Its name says it is {one.name}. Choose another if that's wrong.`
	else
		choose(option)
		result.Text = if option then "Check that this is still the right name." else "Now choose what it is."
	end
end

local function fresh() -- read the game again: it may have changed since
	local good, answer = pcall(Intake.options)
	if not good then
		result.Text = `Couldn't read the game's lists. {answer}`
		return
	end
	options = answer
	option, item = nil, nil
	setKind(kind.id)
	refresh()
	selected()
end

showKind = ui:choice(kindList, kind.id, function(id)
	if options then
		option, everything = nil, false
		setKind(id)
		refresh()
	end
end, nil, 2)
names, model = ui:group(), ui:group()
Selection.SelectionChanged:Connect(selected)
local function undone()
	if ui.widget.Enabled then
		result.Text = "Something was undone or redone, so I looked again."
		fresh()
	end
end
ChangeHistoryService.OnUndo:Connect(undone)
ChangeHistoryService.OnRedo:Connect(undone)
ui.widget:GetPropertyChangedSignal("Enabled"):Connect(function()
	arrow:Clear()
	if ui.widget.Enabled then
		fresh()
	end
end)
if ui.widget.Enabled then
	fresh()
end
plugin.Unloading:Connect(function()
	ui.changed:Disconnect()
	marks:Destroy()
end)
