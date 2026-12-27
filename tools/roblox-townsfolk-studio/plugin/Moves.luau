--[[
Townsfolk (made by Townsfolk Studio): breathing, looking round, waving, and turning to players who come near.
Runs on each player's own machine and only moves people near the camera, so the server and the network do nothing.
Every person is a model tagged "Townsfolk". Its parts carry Rest (where they are, from the model's pivot) and Joint (the point they turn on).
Lines is what they say, one to a line. Someone at a Desk has no prompt: they speak when the desk's own prompt is used.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local TAG = "Townsfolk"
local FAR, LOOK, DESK = 120, 16, 14 -- studs: how near the camera to move at all, a player to be looked at, a desk to be theirs
local MOST = 24 -- people moving at the same time: the nearest ones
local player = Players.LocalPlayer
local state = setmetatable({}, { __mode = "k" }) -- model -> { look, turn, talk (until when), line }
local near, checked = {}, 0

local function jump(n, s)
	local v = math.sin(n * 127.1 + s * 311.7) * 43758.5453
	return v - math.floor(v)
end
local function ease(a, b, v)
	local t = math.clamp((v - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
local function lerp(a, b, t)
	return a + (b - a) * t
end

-- The same as moves() in the browser version: { forward tilt, turn, sideways tilt } of each part, and are the eyes shut?
local function moves(idle, t, s, talk)
	local p = s * 7.31
	local breath, g = math.sin(t * 1.7 + p), (t + p) / 3.6
	local n = math.floor(g)
	local look = lerp(jump(n - 1, s), jump(n, s), ease(0, 0.16, g - n)) - 0.5
	local c = (t + p) % 11
	local on = ease(0, 0.5, c) * (1 - ease(2.6, 3.2, c))
	local body, head = { 0, 0, 0.012 * math.sin(t * 0.6 + p) }, { 0.02 * breath, look * 0.9, look * 0.12 }
	local right, left = { 0.025 * breath, 0, 0.02 + 0.015 * breath }, { 0.025 * breath, 0, -0.02 - 0.015 * breath }
	local shut = (t + p) % 4.1 < 0.13 or (jump(n, s) > 0.7 and (t + p + 0.3) % 4.1 < 0.11)
	if idle == "wave" then
		right = { lerp(right[1], 2.35, on), 0, lerp(right[3], 0.25 + 0.3 * math.sin(t * 9), on) }
		head[3] = head[3] + 0.1 * on
	elseif idle == "toast" then
		right[1] = right[1] + 0.4 * on
		head[1] = head[1] - 0.08 * on
	elseif idle == "work" then
		local w = (t * 0.95 + p) % 1
		right[1] = right[1] + (w < 0.6 and ease(0, 0.6, w) or 1 - ease(0.6, 0.75, w)) * 0.75 - 0.12
		head[1], head[2] = head[1] - 0.16, head[2] * 0.35
	elseif idle == "sweep" then
		local w = math.sin(t * 2.1 + p)
		right[2], left[2], body[2] = right[2] + 0.16 * w, left[2] + 0.16 * w, body[2] + 0.07 * w
		head[1], head[2] = head[1] - 0.15, head[2] * 0.5
	elseif idle == "play" then
		right[3], left[1] = right[3] + 0.07 * math.sin(t * 11), left[1] + 0.05 * math.sin(t * 2.3)
		body[3], head[3] = body[3] + 0.03 * math.sin(t * 2.75), head[3] + 0.08 * math.sin(t * 2.75)
	elseif idle == "read" then
		local w = (g / 3) % 1
		local up = ease(0.5, 0.6, w) * (1 - ease(0.85, 0.95, w))
		head = { lerp(-0.3, 0, up), lerp(look * 0.25, look * 0.9, up), 0 }
	end
	if talk then
		head[1], head[3] = head[1] + 0.07 * math.sin(t * 6.5), head[3] + 0.05 * math.sin(t * 3.1)
		if idle ~= "work" and idle ~= "sweep" then
			right[1] = right[1] + 0.12 + 0.12 * math.sin(t * 4.2)
		end
	end
	return { Body = body, Head = head, Right = right, Left = left, Lids = head }, shut
end

local function turned(a)
	return CFrame.fromOrientation(a[1], a[2], a[3])
end

local function choose(eye)
	near = {}
	for _, model in ipairs(CollectionService:GetTagged(TAG)) do
		if model:IsDescendantOf(workspace) and model.PrimaryPart then
			local far = (model:GetPivot().Position - eye).Magnitude
			if far < FAR then
				table.insert(near, { model = model, far = far })
			end
		end
	end
	table.sort(near, function(a, b)
		return a.far < b.far
	end)
	for i = #near, MOST + 1, -1 do
		near[i] = nil
	end
end

local function step(dt)
	local camera = workspace.CurrentCamera
	local now = os.clock()
	if now - checked > 0.5 then
		checked = now
		choose(camera.CFrame.Position)
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local parts, frames = {}, {}
	for _, one in ipairs(near) do
		local model = one.model
		local pivot, size, seed = model:GetPivot(), model:GetScale(), model:GetAttribute("Seed") or 1
		local s = state[model] or { look = 0, turn = 0, talk = 0, line = 0 }
		state[model] = s
		local want, share = 0, 0 -- where the player is, seen from the front
		if root then
			local to = pivot:PointToObjectSpace(root.Position)
			if Vector3.new(to.X, 0, to.Z).Magnitude < LOOK then
				want, share = math.atan2(-to.X, -to.Z), 1
				if math.abs(want) > 1.9 then -- behind them
					want, share = 0, 0
				end
			end
		end
		local k = 1 - math.exp(-dt * 6)
		s.look = s.look + (share - s.look) * k
		s.turn = s.turn + (want - s.turn) * k
		local pose, shut = moves(model:GetAttribute("Idle"), now, seed, now < s.talk)
		pose.Body[2] = pose.Body[2] + s.turn * 0.35 * s.look
		pose.Head[2] = lerp(pose.Head[2], math.clamp(s.turn * 0.65, -0.95, 0.95), s.look)
		local body = pivot * turned(pose.Body)
		for name, a in pairs(pose) do
			local part = model:FindFirstChild(name)
			local rest, joint = part and part:GetAttribute("Rest"), part and part:GetAttribute("Joint")
			if rest and joint then
				rest, joint = rest.Rotation + rest.Position * size, joint * size
				table.insert(parts, part)
				table.insert(frames, name == "Body" and body * rest or body * CFrame.new(joint) * turned(a) * CFrame.new(-joint) * rest)
				if name == "Lids" then
					part.Transparency = shut and 0 or 1
				end
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end
RunService.RenderStepped:Connect(step)

local function speak(model)
	local lines = {}
	for line in string.gmatch(model:GetAttribute("Lines") or "", "[^\n]+") do
		table.insert(lines, line)
	end
	local head = model:FindFirstChild("Head")
	if #lines == 0 or not head then
		return
	end
	local s = state[model] or { look = 0, turn = 0, talk = 0, line = 0 }
	state[model] = s
	if os.clock() < s.talk then
		return
	end
	s.line, s.talk = s.line % #lines + 1, os.clock() + 3.5
	TextChatService:DisplayBubble(head, lines[s.line])
end

ProximityPromptService.PromptTriggered:Connect(function(prompt, who)
	if who ~= player then
		return
	end
	local model = prompt:FindFirstAncestorOfClass("Model")
	if model and CollectionService:HasTag(model, TAG) then
		speak(model)
		return
	end
	local at = prompt.Parent -- a desk or counter: whoever stands at it speaks
	if at and at:IsA("Attachment") then
		at = at.Parent
	end
	if not (at and at:IsA("BasePart")) then
		return
	end
	local best, reach = nil, DESK
	for _, one in ipairs(CollectionService:GetTagged(TAG)) do
		if one:GetAttribute("Desk") and one:IsDescendantOf(workspace) then
			local far = (one:GetPivot().Position - at.Position).Magnitude
			if far < reach then
				best, reach = one, far
			end
		end
	end
	if best then
		speak(best)
	end
end)
