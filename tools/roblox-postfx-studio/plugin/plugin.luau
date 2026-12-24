--[[
	PostFX Studio for Claude: puts the commands (Api.luau) into the open place for Claude to call over Studio's MCP server,
	and shows the person watching what Claude did. Built into PostFXStudio.rbxmx by build.mjs; edit this file, not that one.
]]
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")

if RunService:IsRunning() then
	return -- looks are made in Edit mode
end

-- shortcut: in Team Create the last person to open Studio owns the commands; give each person their own if two use this at once
local old = ServerStorage:FindFirstChild("PostFXStudio")
if old then
	old:Destroy()
end
local api = script:WaitForChild("PostFXStudio"):Clone()
api.Archivable = false -- never saved with the place
api.Parent = ServerStorage
local FX = require(api)

local PROMPT = 'Style my open Roblox place with PostFX Studio. Run this in Studio with execute_luau, in Edit mode, and follow what it says:\nreturn require(game.ServerStorage.PostFXStudio).help()\nTake a screenshot after each step. The look I want: '

---------------------------------------------------------------- Panel

local theme = settings().Studio.Theme
local function colour(name)
	return theme:GetColor(Enum.StudioStyleGuideColor[name])
end

local button = plugin:CreateToolbar("PostFX Studio"):CreateButton("PostFX Studio", "See and undo what Claude does to the look of this place", "")
button.ClickableWhenViewportHidden = true
local widget = plugin:CreateDockWidgetPluginGuiAsync("PostFXStudio", DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Right, false, false, 320, 460, 260, 300))
widget.Title = "PostFX Studio"
widget.Name = "PostFXStudio"

local page = Instance.new("ScrollingFrame")
page.Size = UDim2.fromScale(1, 1)
page.CanvasSize = UDim2.new()
page.AutomaticCanvasSize = Enum.AutomaticSize.Y
page.ScrollBarThickness = 8
page.BorderSizePixel = 0
page.BackgroundColor3 = colour("MainBackground")
page.Parent = widget
local padding = Instance.new("UIPadding")
padding.PaddingTop, padding.PaddingBottom, padding.PaddingLeft, padding.PaddingRight = UDim.new(0, 12), UDim.new(0, 12), UDim.new(0, 12), UDim.new(0, 14)
padding.Parent = page
local list = Instance.new("UIListLayout")
list.Padding = UDim.new(0, 8)
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Parent = page

local count = 0
local function add(class, parent, values)
	count += 1
	local item = Instance.new(class)
	item.LayoutOrder = count
	item.BorderSizePixel = 0
	if item:IsA("TextLabel") or item:IsA("TextBox") or item:IsA("TextButton") then
		item.Font = Enum.Font.BuilderSans
		item.TextSize = 16
		item.TextColor3 = colour("MainText")
		item.TextWrapped = true
	end
	for key, value in values do
		item[key] = value
	end
	item.Parent = parent
	return item
end
local function text(size, weight)
	return add("TextLabel", page, { BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.fromScale(1, 0), TextXAlignment = Enum.TextXAlignment.Left, TextSize = size, Font = weight })
end

local title = text(20, Enum.Font.BuilderSansBold)
local problem = text(16, Enum.Font.BuilderSans)
problem.TextColor3 = colour("ErrorText")
problem.Visible = false

local row = add("Frame", page, { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34) })
local across = Instance.new("UIListLayout")
across.FillDirection = Enum.FillDirection.Horizontal
across.Padding = UDim.new(0, 6)
across.Parent = row

local update
local function press(label, work)
	local item = add("TextButton", row, { Text = label, Size = UDim2.new(1 / 3, -4, 1, 0), BackgroundColor3 = colour("Button"), TextColor3 = colour("ButtonText") })
	Instance.new("UICorner", item).CornerRadius = UDim.new(0, 4)
	item.Activated:Connect(function()
		local result = HttpService:JSONDecode(work())
		problem.Text = result.error or ""
		problem.Visible = not result.ok
		update()
	end)
	return item
end
press("Undo", FX.undo)
local compare = press("Show original", function()
	return FX.compare(not api:GetAttribute("Compare"))
end)
press("Remove", FX.remove)

local log = text(16, Enum.Font.BuilderSans)
log.RichText = true
local start = text(16, Enum.Font.BuilderSansBold)
start.Text = "Message for Claude"
local how = text(15, Enum.Font.BuilderSans)
how.TextColor3 = colour("DimmedText")
how.Text = "Turn on Studio's MCP server first: Assistant, Settings, MCP Servers. Then copy this and add the look you want."
add("TextBox", page, {
	Text = PROMPT, TextEditable = false, ClearTextOnFocus = false, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.fromScale(1, 0), TextSize = 15,
	TextXAlignment = Enum.TextXAlignment.Left, BackgroundColor3 = colour("InputFieldBackground"),
})

local function safe(value) -- Claude's words are shown as plain text
	return (tostring(value):gsub("[&<>]", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;" }))
end

local seen = nil
function update()
	local host = game:GetService("ReplicatedStorage"):FindFirstChild("PostFX")
	local project = host and host:GetAttribute("Project")
	local history = api:FindFirstChild("History")
	local original = api:GetAttribute("Compare")
	local key = `{project}|{original}|{api:GetAttribute("Show")}|{history and history.Value}`
	if key == seen then
		return
	end
	seen = key
	title.Text = if project then "Look: " .. HttpService:JSONDecode(project).name else "No look yet"
	compare.Text = if original then "Show look" else "Show original"
	local lines = {}
	for i, step in if history then HttpService:JSONDecode(history.Value).log else {} do
		if i > 12 then
			break
		end
		table.insert(lines, `<b>{os.date("%H:%M", step.at)}</b>  {safe(step.what)}` .. if step.why then `\n{safe(step.why)}` else "")
	end
	log.Text = if #lines > 0 then table.concat(lines, "\n") else "Changes that Claude makes are listed here."
end

button.Click:Connect(function()
	widget.Enabled = not widget.Enabled
end)
local running = true
plugin.Unloading:Connect(function()
	running = false
	api:Destroy()
end)

for _, event in { ChangeHistoryService.OnUndo, ChangeHistoryService.OnRedo } do -- Ctrl+Z brings back a preview whose LUT picture is gone
	event:Connect(function(name)
		if running and tostring(name):find("PostFX: ", 1, true) == 1 then
			FX.refresh()
		end
	end)
end

local ok, why = pcall(FX.refresh) -- the preview is not saved with a place, so make it again
if not ok then
	warn("PostFX Studio could not show the saved look: " .. tostring(why))
end
update()
while running do
	task.wait(0.5)
	if widget.Enabled then
		button:SetActive(true)
		update()
	else
		button:SetActive(false)
	end
end
