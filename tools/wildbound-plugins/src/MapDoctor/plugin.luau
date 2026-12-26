--[[
	Map Doctor: finds what's wrong with Wildbound's land and the things standing on it. It changes nothing in the place.
	Built into MapDoctor.rbxmx by build.mjs; edit the files in src, not that one.
]]
local RunService = game:GetService("RunService")
if RunService:IsRunning() then
	return
end
local CoreGui = game:GetService("CoreGui")
local Core = script:WaitForChild("Core")
local Ui, Place = require(Core.Ui), require(Core.Place)
local Checks = require(script.Checks)
local MOST = 40 -- lines shown of one kind; more would make the panel slow

local ui = Ui.new(plugin, "MapDoctor", "Map Doctor", "It looks over the land and lists what's wrong. It never changes anything.")
local scope, findings, running, cancelled = "view", {}, false, false
local fine = plugin:GetSetting("fine")
if type(fine) ~= "table" then
	fine = {}
end

local mark = Instance.new("SphereHandleAdornment") -- shows the spot; not part of the place
mark.Name, mark.Archivable, mark.Adornee = "WildboundMapDoctorMark", false, workspace.Terrain
mark.Radius, mark.Transparency, mark.AlwaysOnTop, mark.ZIndex, mark.Color3, mark.Visible = 5, 0.5, true, 1, Color3.fromRGB(255, 70, 160), false
mark.Parent = CoreGui

local check, result, progress, list
local function show()
	if list then
		ui:remove(list)
	end
	list = ui:group()
	local hidden = 0
	for _, kind in Checks.KINDS do
		local rows = {}
		for _, f in findings do
			if f.kind == kind[1] then
				if fine[f.key] then
					hidden += 1
				else
					table.insert(rows, f)
				end
			end
		end
		if #rows > 0 then
			ui:text(`{kind[2]} ({#rows})`, "section", list)
			ui:text(kind[3], "dim", list)
			for n = 1, math.min(#rows, MOST) do
				local f = rows[n]
				local row = ui:add("Frame", list, { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1 })
				local go = ui:button(f.text, false, function()
					mark.CFrame, mark.Visible = CFrame.new(f.at), true
					local camera = workspace.CurrentCamera
					camera.CFrame = CFrame.lookAt(f.at + Vector3.new(28, 34, 28), f.at)
					camera.Focus = CFrame.new(f.at)
				end, row, UDim2.new(1, -92, 1, 0))
				go.TextXAlignment, go.TextTruncate = Enum.TextXAlignment.Left, Enum.TextTruncate.AtEnd
				local ok = ui:button("This is fine", false, function()
					fine[f.key] = true
					plugin:SetSetting("fine", fine)
					show()
				end, row, UDim2.new(0, 86, 1, 0))
				ok.Position = UDim2.new(1, -86, 0, 0)
			end
			if #rows > MOST then
				ui:text(`And {#rows - MOST} more. Check a smaller area to see them.`, "dim", list)
			end
		end
	end
	if hidden > 0 then
		ui:button(`Show the {hidden} marked "This is fine" again`, false, function()
			for _, f in findings do
				fine[f.key] = nil
			end
			plugin:SetSetting("fine", fine)
			show()
		end, list)
	end
end

-- The ground in the middle of the view
local function lookingAt(): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local eye = workspace.CurrentCamera.CFrame
	local hit = workspace:Raycast(eye.Position, eye.LookVector * 1500, params)
	return if hit then hit.Position else eye.Position
end

local WHERE = { view = "in this view", zone = "in this zone", map = "on the whole map" }
local function run()
	if running then
		return
	elseif not RunService:IsEdit() then
		result.Text = "Stop the game first. Map Doctor only works while you're editing."
		return
	end
	running, cancelled, check.Visible, mark.Visible, result.Text = true, false, false, false, ""
	local area = WHERE[scope]
	local ok, answer = pcall(Checks.run, scope, lookingAt(), function(words, done)
		if cancelled then
			error("cancelled", 0)
		end
		progress.set(words, done)
	end)
	running, check.Visible = false, true
	progress.hide()
	if ok then
		findings = answer
		result.Text = if #findings == 0 then `Checked. Nothing wrong found {area}.` else `Checked: {#findings} thing{if #findings == 1 then "" else "s"} to look at {area}. Click a line to go there.`
		show()
	elseif answer == "cancelled" then
		result.Text = "Cancelled. The list below is from the check before."
	else
		result.Text = `The check stopped: {answer}`
	end
end

local ok, why = Place()
if ok then
	ui:choice({ { "view", "This view" }, { "zone", "This zone" }, { "map", "The whole map" } }, scope, function(id)
		scope = id
	end)
	check = ui:button("Check", true, run)
	progress = ui:progress(function()
		cancelled = true
	end)
	result = ui:text("Choose how much to look at, then press Check. The whole map can take several minutes; you can cancel.")
else
	ui:text(`{why} Map Doctor only works in your game's place.`)
end

plugin.Unloading:Connect(function()
	cancelled = true
	ui.changed:Disconnect()
	mark:Destroy()
end)
