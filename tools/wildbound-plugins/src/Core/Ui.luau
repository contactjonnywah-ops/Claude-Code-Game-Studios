-- One look for every Wildbound plugin: a button on the Wildbound toolbar that opens a panel following Studio's light or dark theme.
-- (Sliders and colour fields come with the first plugin that needs them.)
local Ui = {}
Ui.__index = Ui
local BOLD, PLAIN = Enum.Font.BuilderSansBold, Enum.Font.BuilderSans

-- about: one line answering "What does this do?"
function Ui.new(plugin: Plugin, id: string, name: string, about: string)
	local self = setmetatable({ painted = {}, count = 0 }, Ui)
	local studio = settings().Studio
	local button = plugin:CreateToolbar("Wildbound"):CreateButton(id, about, "", name)
	button.ClickableWhenViewportHidden = true
	local widget = plugin:CreateDockWidgetPluginGuiAsync("Wildbound" .. id, DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Right, false, false, 360, 620, 280, 300))
	widget.Name, widget.Title = "Wildbound" .. id, name
	self.widget = widget
	button.Click:Connect(function()
		widget.Enabled = not widget.Enabled
	end)
	local function shown()
		button:SetActive(widget.Enabled)
	end
	widget:GetPropertyChangedSignal("Enabled"):Connect(shown)
	shown()
	self.changed = studio.ThemeChanged:Connect(function()
		for item, colours in self.painted do
			self:colour(item, colours)
		end
	end)
	self.page = self:add("ScrollingFrame", widget, { Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 8 }, { BackgroundColor3 = "MainBackground" })
	self:add("UIPadding", self.page, { PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 12), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 16) })
	self:add("UIListLayout", self.page, { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder })
	self:text(name, "title")
	self:text("What does this do? " .. about, "dim")
	return self
end

function Ui.colour(self: any, item: any, colours: { [string]: string })
	for property, name in colours do
		item[property] = settings().Studio.Theme:GetColor((Enum.StudioStyleGuideColor :: any)[name])
	end
end

-- colours: { property = a StudioStyleGuideColor name }, kept right when the theme changes
function Ui.add(self: any, class: string, parent: Instance, values: { [string]: any }, colours: { [string]: string }?): any
	local item = Instance.new(class) :: any
	if item:IsA("GuiObject") then
		self.count += 1
		item.LayoutOrder, item.BorderSizePixel = self.count, 0
	end
	for key, value in values do
		item[key] = value
	end
	if colours then
		self:colour(item, colours)
		self.painted[item] = colours
	end
	item.Parent = parent
	return item
end

-- Takes something off the panel for good
function Ui.remove(self: any, item: Instance)
	self.painted[item] = nil
	for _, inside in item:GetDescendants() do
		self.painted[inside] = nil
	end
	item:Destroy()
end

-- style: "title", "section", "dim" or nothing
function Ui.text(self: any, words: string, style: string?, parent: Instance?): TextLabel
	return self:add("TextLabel", parent or self.page, {
		Text = words, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, Font = if style == "title" or style == "section" then BOLD else PLAIN, TextSize = if style == "title" then 20 else 16,
	}, { TextColor3 = if style == "dim" then "DimmedText" else "MainText" })
end

-- A column to put things in, so they can be taken away together with Ui:remove
function Ui.group(self: any): Frame
	local frame = self:add("Frame", self.page, { Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 })
	self:add("UIListLayout", frame, { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	return frame
end

function Ui.button(self: any, words: string, main: boolean, onClick: () -> (), parent: Instance?, width: UDim2?): TextButton
	local item = self:add("TextButton", parent or self.page, { Text = words, Size = width or UDim2.new(1, 0, 0, 32), Font = PLAIN, TextSize = 16, TextWrapped = true },
		if main then { BackgroundColor3 = "DialogMainButton", TextColor3 = "DialogMainButtonText" } else { BackgroundColor3 = "Button", TextColor3 = "ButtonText" })
	item.Activated:Connect(onClick)
	return item
end

-- A row of buttons of which one is chosen. options: { { id, words }, ... }
function Ui.choice(self: any, options: { { string } }, chosen: string, onPick: (string) -> ())
	local row, items = self:add("Frame", self.page, { Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1 }), {}
	self:add("UIListLayout", row, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	local function show(id)
		for key, item in items do
			local on = key == id
			self.painted[item] = if on then { BackgroundColor3 = "DialogMainButton", TextColor3 = "DialogMainButtonText" } else { BackgroundColor3 = "Button", TextColor3 = "ButtonText" }
			self:colour(item, self.painted[item])
		end
	end
	for _, option in options do
		items[option[1]] = self:button(option[2], false, function()
			show(option[1])
			onPick(option[1])
		end, row, UDim2.new(1 / #options, -6, 1, 0))
	end
	show(chosen)
end

-- A bar with a Cancel button. Returns { set(words, 0 to 1), hide() }.
function Ui.progress(self: any, onCancel: () -> ())
	local box = self:group()
	local words = self:text("", nil, box)
	local track = self:add("Frame", box, { Size = UDim2.new(1, 0, 0, 8) }, { BackgroundColor3 = "InputFieldBackground" })
	local bar = self:add("Frame", track, { Size = UDim2.fromScale(0, 1) }, { BackgroundColor3 = "DialogMainButton" })
	self:button("Cancel", false, onCancel, box)
	box.Visible = false
	return {
		set = function(text: string, done: number)
			box.Visible = true
			words.Text, bar.Size = `{text} ({math.floor(done * 100)}%)`, UDim2.fromScale(done, 1)
		end,
		hide = function()
			box.Visible = false
		end,
	}
end

return Ui
