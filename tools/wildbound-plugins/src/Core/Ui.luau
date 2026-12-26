-- One look for every Wildbound plugin: a button on the Wildbound toolbar that opens a panel following Studio's light or dark theme.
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
function Ui.group(self: any, parent: Instance?): Frame
	local frame = self:add("Frame", parent or self.page, { Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 })
	self:add("UIListLayout", frame, { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	return frame
end

function Ui.button(self: any, words: string, main: boolean, onClick: () -> (), parent: Instance?, width: UDim2?): TextButton
	local item = self:add("TextButton", parent or self.page, { Text = words, Size = width or UDim2.new(1, 0, 0, 32), Font = PLAIN, TextSize = 16, TextWrapped = true },
		if main then { BackgroundColor3 = "DialogMainButton", TextColor3 = "DialogMainButtonText" } else { BackgroundColor3 = "Button", TextColor3 = "ButtonText" })
	item.Activated:Connect(onClick)
	return item
end

-- Buttons of which one is chosen, `columns` to a row. options: { { id, words, colour? }, ... }. Returns a function that shows another choice.
function Ui.choice(self: any, options: { any }, chosen: any, onPick: (any) -> (), parent: Instance?, columns: number?): (any) -> ()
	local across, items = columns or #options, {}
	local row = self:add("Frame", parent or self.page, { Size = UDim2.new(1, 0, 0, math.ceil(#options / across) * 38 - 6), BackgroundTransparency = 1 })
	self:add("UIGridLayout", row, { CellSize = UDim2.new(1 / across, -6, 0, 32), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	local function show(id)
		for key, item in items do
			local on = key == id
			self.painted[item] = if on then { BackgroundColor3 = "DialogMainButton", TextColor3 = "DialogMainButtonText" } else { BackgroundColor3 = "Button", TextColor3 = "ButtonText" }
			self:colour(item, self.painted[item])
		end
	end
	for _, option in options do
		local item = self:button(option[2], false, function()
			show(option[1])
			onPick(option[1])
		end, row)
		items[option[1]] = item
		if option[3] then
			item.TextXAlignment, item.TextSize = Enum.TextXAlignment.Left, 15
			self:add("UIPadding", item, { PaddingLeft = UDim.new(0, 28) })
			self:add("Frame", item, { Position = UDim2.fromOffset(-22, 8), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = option[3] })
		end
	end
	show(chosen)
	return show
end

-- A slider with its value beside it. show(value) gives the words. Returns a function that moves it without calling onChange.
function Ui.slider(self: any, name: string, low: number, high: number, step: number, value: number, show: (number) -> string, onChange: (number) -> (), parent: Instance?): (number) -> ()
	local box = self:group(parent)
	local words = self:text("", nil, box)
	local track = self:add("TextButton", box, { Text = "", AutoButtonColor = false, Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1 })
	self:add("Frame", track, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, 4) }, { BackgroundColor3 = "DimmedText" })
	local knob = self:add("Frame", track, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(12, 20) }, { BackgroundColor3 = "DialogMainButton" })
	local function move(new)
		value = math.clamp(low + math.round((new - low) / step) * step, low, high)
		words.Text, knob.Position = `{name}: {show(value)}`, UDim2.fromScale((value - low) / (high - low), 0.5)
	end
	local function set(new)
		move(new)
		onChange(value)
	end
	set(value)
	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			while input.UserInputState ~= Enum.UserInputState.End and track.Parent do
				set(low + (high - low) * math.clamp((self.widget:GetRelativeMousePosition().X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1))
				task.wait()
			end
		end
	end)
	return move
end

-- A box to type in, with its name above it. onDone gets the new words when they have changed. Returns a function that shows another name and value.
function Ui.field(self: any, name: string, value: string, onDone: (string) -> (), parent: Instance?): (string, string) -> ()
	local box = self:group(parent)
	local label = self:text(name, "dim", box)
	local field = self:add("TextBox", box, { Text = value, Size = UDim2.new(1, 0, 0, 28), AutomaticSize = Enum.AutomaticSize.Y, Font = PLAIN, TextSize = 16, TextWrapped = true, ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left }, { BackgroundColor3 = "InputFieldBackground", TextColor3 = "MainText" })
	field.FocusLost:Connect(function()
		if field.Text ~= value then
			onDone(field.Text)
		end
	end)
	return function(words, new)
		value = new
		label.Text, field.Text = words, new
	end
end

-- A colour with its swatch and code. Click it for sliders, or type the code.
function Ui.colourField(self: any, name: string, value: Color3, onChange: (Color3) -> (), parent: Instance?)
	local box, open = self:group(parent), nil
	local head, swatch, code
	local function show()
		head.Text, swatch.BackgroundColor3 = name, value
		if code then
			code.Text = "#" .. string.upper(value:ToHex())
		end
	end
	local function change(new: Color3)
		value = new
		show()
		onChange(new)
	end
	local function toggle()
		if open then
			self:remove(open)
			open, code = nil, nil
			return
		end
		open = self:group(box)
		code = self:add("TextBox", open, { Size = UDim2.new(1, 0, 0, 28), Font = PLAIN, TextSize = 16, ClearTextOnFocus = false }, { BackgroundColor3 = "InputFieldBackground", TextColor3 = "MainText" })
		show()
		code.FocusLost:Connect(function()
			local hex = string.match(code.Text, "^%s*#?(%x%x%x%x%x%x)%s*$")
			if hex and string.upper(hex) ~= string.upper(value:ToHex()) then
				change(Color3.fromHex(hex))
				toggle() -- drawn again, so the sliders follow
				toggle()
			else
				show()
			end
		end)
		local parts, ready = { value:ToHSV() }, false
		for i, words in { "Hue", "Strength", "Lightness" } do
			self:slider(words, 0, 1, if i == 1 then 1 / 360 else 0.01, parts[i], function(v)
				return tostring(math.round(v * (if i == 1 then 360 else 100)))
			end, function(v)
				if ready then
					parts[i] = v
					change(Color3.fromHSV(parts[1], parts[2], parts[3]))
				end
			end, open)
		end
		ready = true
	end
	head = self:button("", false, toggle, box)
	head.TextXAlignment = Enum.TextXAlignment.Left
	self:add("UIPadding", head, { PaddingLeft = UDim.new(0, 40) })
	swatch = self:add("Frame", head, { Position = UDim2.fromOffset(-32, 6), Size = UDim2.fromOffset(24, 20) })
	show()
end

-- The button every plugin that changes scripts has: shows the change log's summary, selected, to paste into the main account's chat
function Ui.summary(self: any, text: () -> string, parent: Instance?)
	local holder = self:group(parent)
	local field
	self:button("Copy summary for Claude", false, function()
		if field then
			self:remove(field)
		end
		local words = text()
		field = self:add("TextBox", holder, { Text = words, Size = UDim2.new(1, 0, 0, 120), Font = PLAIN, TextSize = 14, MultiLine = true, TextWrapped = true, ClearTextOnFocus = false, ClipsDescendants = true,
			TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, { BackgroundColor3 = "InputFieldBackground", TextColor3 = "MainText" })
		field:CaptureFocus()
		field.CursorPosition, field.SelectionStart = #words + 1, 1
	end, holder)
	self:text("Then press Ctrl+C and paste it into your main Claude chat, so the change isn't overwritten.", "dim", holder)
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
