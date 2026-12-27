--[[
	Building at home, on the player's device: the blueprint, clicks and keys, and the colours. The game's own hammer bar chooses pieces and tools.
	GameCoreClient hands its helpers over in start() and gets back what buildData.construct was before.
]]
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GameCore = game:GetService("ReplicatedStorage"):WaitForChild("GameCore")
local Base = require(GameCore.Engine.Base)
local Land = require(GameCore.Engine.Land)
local BuildPieces = require(GameCore.Data.BuildPieces)
local BuildStyles = require(GameCore.Data.BuildStyles)
local Rules, House, Draw, Pieces = require(script.Parent.Rules), require(script.Parent.House), require(script.Parent.Draw), require(script.Parent.Pieces)
local Site, S = Rules.Site, Rules.S
local BLUE, WRONG, GOLD = Color3.fromRGB(70, 160, 255), Color3.fromRGB(255, 80, 60), Color3.fromRGB(255, 177, 74)
local DARK, PALE = Color3.fromRGB(30, 34, 44), Color3.fromRGB(240, 225, 170)
local UP = 320 -- the game's build bar ends this far above the bottom of the screen
local Client = {}

function Client.start(env: any): any
	local origin: CFrame, data = env.origin, env.buildData
	local function ground(x, z)
		return Land.map(data.land or {}):height(x, z)
	end
	local site = Site.new(ground)
	local mode, piece, style = nil :: string?, nil :: string?, "timber"
	local paints, touched = {}, nil :: Vector2? -- the colours chosen for each style; where a finger tapped
	local ghost, answer, stale, last = nil :: any, nil :: any, true, 0 -- stale: look again even if the mouse stays where it is
	local draw = Draw.start(origin, env.localFolder, env.world, ground)

	local label = Instance.new("TextLabel")
	label.Name = "HomeReason"
	label.AnchorPoint, label.Position, label.Size = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -UP - 56), UDim2.fromOffset(560, 24)
	label.BackgroundTransparency, label.TextStrokeTransparency = 1, 0.3
	label.Font, label.TextSize, label.TextColor3, label.Text = Enum.Font.GothamMedium, 15, Color3.new(1, 1, 1), ""
	label.Parent = env.gui
	local lines = Instance.new("WireframeHandleAdornment")
	lines.Name, lines.Adornee, lines.Thickness, lines.AlwaysOnTop, lines.Parent = "HomeBlueprint", workspace.Terrain, 2, true, env.localFolder

	---------------------------------------------------------------- What stands on this island

	local function use(pieces)
		Rules.pieces, data.structure = pieces, pieces
		Base.homes = { pieces = pieces, clash = Rules.clash }
		Rules.changed()
		stale = true
		draw()
	end
	use({})
	env.event.OnClientEvent:Connect(function(what, news)
		if what == "all" then
			use(news)
			return
		end
		for id, p in news do
			Rules.pieces[id] = p or nil
		end
		use(Rules.pieces)
	end)
	if env.event.Parent then -- in town there is nobody to answer
		env.event:FireServer("hello")
	end
	table.insert(env.onSync, function()
		stale = true
	end)

	---------------------------------------------------------------- The blueprint

	local buttons: any = nil
	local function clear()
		lines:Clear()
		ghost, answer = nil, nil
		label.Text = ""
	end
	local function set(new, id)
		site:stop()
		clear()
		mode, piece, touched, stale = new, id, nil, true
		site.turn = 0
	end

	local function afford(cost)
		local mine = env.inventory()
		for item, n in cost do
			if (mine[item] or 0) < n then
				return false
			end
		end
		return true
	end
	-- What the game itself says about the place under the mouse: may it be done, and the words for it
	local function judge(new): (boolean, string)
		if mode == "place" then
			local why, view = new.why, env.view()
			local p = table.clone(new.piece)
			p.style = style
			local cost = Rules.price(p.kind, style, env.skills, env.inventory())
			local n = 0
			for _ in Rules.pieces do
				n += 1
			end
			if why == "" then
				if not env.unlocked(style) then
					why = "Style locked"
				elseif n >= (data.budget or math.huge) then
					why = "Building limit reached"
				else
					why = Rules.why(p, view, true) or (if afford(cost) then "" else `Not enough materials: {env.costText(cost)}`)
				end
			end
			if why ~= "" then
				return false, why
			end
			local words = `{Rules.byId[p.kind].name}: {env.costText(cost)}`
			return true, if site.rise then `{words}. Move up or down for the height, click to build, Q to go back` elseif new.note ~= "" then `{words}. {new.note}` else words
		end
		local old = new.target and Rules.pieces[new.target]
		if not old then
			return false, if mode == "remove" then "Point at a piece to take it down (half the cost back)" else `Point at a piece to rebuild it in {BuildStyles.byId[style].name}`
		end
		local name = `{BuildStyles.byId[old.style].name} {string.lower(Rules.byId[old.kind].name)}`
		if mode == "remove" then
			return true, `Take down: {name}`
		end
		local cost = Rules.total(Rules.together(new.target), style, env.skills)
		return true, if next(cost) then `{name}, rebuild in {BuildStyles.byId[style].name}: {env.costText(cost)}` else `{name}: new colours are free`
	end
	local function aim()
		local at = touched or UserInputService:GetMouseLocation()
		local ray = workspace.CurrentCamera:ViewportPointToRay(at.X, at.Y)
		local o, d = origin:PointToObjectSpace(ray.Origin), origin:VectorToObjectSpace(ray.Direction)
		site.pieces = Rules.list()
		site.tool = if mode == "place" then "build" else "change"
		site.kind, site.style = piece or site.kind, Pieces.styles[style].look
		local new = site:aim({ o.X, o.Y, o.Z }, { d.X, d.Y, d.Z })
		if ghost and new.key == ghost.key and not stale then
			ghost = new
			return
		end
		stale = false
		lines:Clear()
		ghost = new
		local ok, words = judge(new)
		answer = { ok = ok, words = words }
		label.Text = words
		label.TextColor3 = if not ok and mode == "place" then Color3.fromRGB(255, 140, 140) elseif mode == "place" then Color3.fromRGB(150, 200, 255) else PALE
		if new.lines then
			local points = {}
			for i, c in House.lines(new.lines, new.around, ground) do
				points[i] = origin:PointToWorldSpace(Vector3.new(c[1], c[2], c[3]))
			end
			lines.Color3 = if mode ~= "place" then GOLD elseif ok then BLUE else WRONG
			if #points > 0 then
				lines:AddLines(points)
			end
		end
	end
	RunService.RenderStepped:Connect(function()
		if mode and os.clock() - last > 0.04 then
			aim()
			last = os.clock()
		end
		local touch = mode == "place" and UserInputService.PreferredInput == Enum.PreferredInput.Touch
		if buttons.Visible ~= touch then
			buttons.Visible = touch
		end
	end)

	local function lining(kind)
		local part = S.liningOf({ kind = kind, style = Pieces.styles[style].look })
		return part and site.lining[part]
	end
	local function act()
		if not mode then
			return
		end
		stale = true
		aim()
		local new = ghost
		if not answer.ok then
			if mode == "place" then
				env.toast(answer.words)
			end
		elseif mode == "place" then
			if new.free and not site.rise then -- the first click pins a foundation, the mouse then sets its height
				site:click(new)
				stale = true
				return
			end
			local p = new.piece
			local ok, why = env.send("constructPlace", { kind = p.kind, style = style, y = p.y, v = p.v, turn = p.turn, paint = paints[style], lining = lining(p.kind) })
			if ok then
				site:stop()
				local m = S.mid(p.v)
				data.thud(origin:PointToWorldSpace(Vector3.new(m[1], p.y, m[2])))
			else
				env.toast(why)
			end
		elseif mode == "remove" then
			local _, words = env.send("constructRemove", { key = new.target })
			env.toast(words)
		else
			local ok, why = env.send("constructRestyle", { key = new.target, style = style, paint = paints[style], lining = lining(Rules.pieces[new.target].kind) })
			if not ok then
				env.toast(why)
			end
		end
		stale = true
	end
	local function turn()
		site.turn = (site.turn + 1) % 24
	end
	local function cancel()
		if site:stop() then -- back to choosing where the foundation goes
			stale = true
			return
		end
		set(nil)
		data.putDown()
	end

	buttons = env.frame(env.gui)
	buttons.AnchorPoint, buttons.Position, buttons.Visible = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -UP), false
	env.row(buttons, true)
	for i, b in { { "Rotate", turn }, { "Lower", -1 }, { "Higher", 1 }, { "Place", act }, { "Cancel", cancel } } do
		local item = env.button(b[1], buttons)
		item.LayoutOrder = i
		item.Activated:Connect(function()
			if type(b[2]) == "function" then
				b[2]()
			elseif site.rise then
				site.rise.hold = math.round((site.rise.lift or 0) + b[2])
				stale = true
			end
		end)
	end

	-- With empty hands, a click on a window close by opens or closes its shutters
	local function shutters(at)
		local root = env.player.Character and env.player.Character:FindFirstChild("HumanoidRootPart")
		if not root or data.handsFull() or #Rules.list() == 0 then
			return
		end
		local ray = workspace.CurrentCamera:ViewportPointToRay(at.X, at.Y)
		local o, d = origin:PointToObjectSpace(ray.Origin), origin:VectorToObjectSpace(ray.Direction)
		local p = S.trace({ o.X, o.Y, o.Z }, { d.X, d.Y, d.Z }, 60, Rules.index(), false, true).piece
		if p and p.kind == "window" then
			local m = S.mid(p.v)
			if (origin:PointToWorldSpace(Vector3.new(m[1], p.y + 5, m[2])) - root.Position).Magnitude < 14 then
				env.send("homeShutters", { key = p.id })
			end
		end
	end
	UserInputService.TouchTapInWorld:Connect(function(at, used)
		if used then
			return
		elseif not mode then
			shutters(at)
			return
		end
		touched, stale = at, true
		if mode ~= "place" then
			act()
		end
	end)
	UserInputService.InputBegan:Connect(function(input, used)
		if used then
			return
		elseif not mode then
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				shutters(UserInputService:GetMouseLocation())
			end
		elseif input.KeyCode == Enum.KeyCode.R then
			turn()
		elseif input.KeyCode == Enum.KeyCode.Q then
			cancel()
		elseif input.KeyCode == Enum.KeyCode.X then
			set(if mode ~= "remove" then "remove" else nil)
		elseif input.KeyCode == Enum.KeyCode.Return or input.UserInputType == Enum.UserInputType.MouseButton1 then
			act()
		end
	end)

	---------------------------------------------------------------- Colours and inside finishes of the style in use. They are free.

	local panel = Instance.new("Frame")
	panel.Name = "HomeColours"
	panel.AnchorPoint, panel.Position = Vector2.new(1, 0.5), UDim2.new(1, -16, 0.42, 0)
	panel.AutomaticSize, panel.BackgroundColor3, panel.BackgroundTransparency, panel.Visible = Enum.AutomaticSize.XY, DARK, 0.1, false
	panel.Parent = env.gui
	local corner, pad = Instance.new("UICorner"), Instance.new("UIPadding")
	corner.CornerRadius, corner.Parent = UDim.new(0, 8), panel
	pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight, pad.Parent = UDim.new(0, 10), UDim.new(0, 10), UDim.new(0, 12), UDim.new(0, 12), panel
	env.row(panel, false, 4)
	local function hex(c)
		return Color3.fromHex(if type(c) == "table" then c[1] else c)
	end
	local fill
	-- options: { { value, words, colour } }
	local function choice(order, title, options, chosen, pick)
		local text = Instance.new("TextLabel")
		text.BackgroundTransparency, text.Size, text.Font, text.TextSize, text.TextColor3 = 1, UDim2.fromOffset(200, 18), Enum.Font.GothamMedium, 13, PALE
		text.TextXAlignment, text.Text, text.LayoutOrder, text.Parent = Enum.TextXAlignment.Left, title, order, panel
		local holder = env.frame(panel)
		holder.LayoutOrder = order + 1
		env.row(holder, true, 5)
		for i, o in options do
			local b = env.button(o[2], holder, if o[3] then 30 else 72, 30)
			b.LayoutOrder, b.TextSize = i, 11
			b.BackgroundColor3 = o[3] or b.BackgroundColor3
			local stroke = Instance.new("UIStroke")
			stroke.Color, stroke.Thickness, stroke.ApplyStrokeMode = GOLD, 2.5, Enum.ApplyStrokeMode.Border
			stroke.Transparency, stroke.Parent = if o[1] == chosen then 0 else 1, b
			b.Activated:Connect(function()
				pick(o[1])
				stale = true
				fill()
			end)
		end
	end
	function fill()
		for _, item in panel:GetChildren() do
			if item:IsA("GuiObject") then
				item:Destroy()
			end
		end
		local own = Pieces.styles[style]
		local now = paints[style] or string.rep("0", #own.paint)
		for i, part in S.PAINT[own.look] do
			local k = tonumber(string.sub(own.paint, i, i)) :: number
			local options = { { 0, "", hex(if k == 0 then part[3][1] else part[2][k]) } }
			for j = 1, 6 do
				options[j + 1] = part[2][j] and { j, "", hex(part[2][j]) }
			end
			choice(i * 2, part[1], options, tonumber(string.sub(now, i, i)), function(v)
				local new = string.sub(now, 1, i - 1) .. v .. string.sub(now, i + 1)
				paints[style] = if tonumber(new) ~= 0 then new else nil
			end)
		end
		for i, e in { { "wall", "Inside walls" }, { "floor", "Floors" } } do
			local options = { { 0, "As it comes" } }
			for j, name in S.LININGS[e[1]] do
				options[j + 1] = { j, name }
			end
			choice(100 + i * 2, e[2], options, site.lining[e[1]] or 0, function(v)
				site.lining[e[1]] = v
			end)
		end
	end

	---------------------------------------------------------------- What the game's hammer bar and toolbar use

	BuildPieces.byId.home_edge = { name = "Floor's edge" }
	local construct = { pieces = {}, kits = {}, styleUnlocked = env.unlocked, picture = Draw.picture }
	for i, def in Pieces.list do
		construct.pieces[i] = { id = def.id, name = def.name }
	end
	for i = #Pieces.list, 1, -1 do -- a crafted item places the first piece in the list that takes it
		local def = Pieces.list[i]
		if def.item then
			construct.kits[def.item] = { id = def.id, frame = "home_edge" }
			construct.kits[def.other] = construct.kits[def.item]
		end
	end
	local active = false
	function construct.open()
		env.open()
		active = true
	end
	function construct.close()
		active = false
		panel.Visible = false
		set(nil)
		env.close()
	end
	function construct.setMode(new, id)
		if not active then
			construct.open()
		end
		set(new, id)
	end
	function construct.mode()
		return mode, piece, style
	end
	function construct.setStyle(id)
		if not env.unlocked(id) then
			return false
		end
		style, stale = id, true
		if panel.Visible then
			fill()
		end
		return true
	end
	function construct.colours()
		panel.Visible = not panel.Visible
		if panel.Visible then
			fill()
		end
	end
	return construct
end

return Client
