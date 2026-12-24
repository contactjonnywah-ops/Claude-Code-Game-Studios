--[[
	FXPlayer: plays effects exported from Roblox FX Studio. Client only (LocalScript).

	local FX = require(ReplicatedStorage.FXPlayer)
	FX.preload()                                  -- once, on join
	FX.play("Heavy Impact", CFrame.new(0, 5, 0))  -- fixed position
	local aura = FX.play("Aura Charge", character.HumanoidRootPart)  -- follows a part
	aura:stop()                                   -- looping effects run until stopped
]]
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local FXPlayer = {
	--- Particle density, 0 to 1. Use about 0.5 on phones.
	quality = 1,
	--- Set true to drop full-screen flashes, shake and FOV punch (photosensitivity).
	reduceFlashes = false,
}

local STEP_NAME = "FXPlayerStep"
local RESTORE_NAME = "FXPlayerRestore"
local SCREEN_NEAR, SCREEN_FAR = 40, 120 -- studs over which screen effects fade out
local POOL_LIMIT = 8 -- idle copies kept per effect

local effects = script:WaitForChild("Effects")
local pools = {}
local active = {}
local running = false
local correction = nil
local baseFov, shaken, unshaken = nil, nil, nil

local function parseCurve(text)
	local keys = {}
	for t, v in string.gmatch(text, "([^,;]+),([^,;]+)") do
		table.insert(keys, { tonumber(t), tonumber(v) })
	end
	return keys
end

local function sample(keys, u)
	local previous = keys[1]
	for _, key in ipairs(keys) do
		if u <= key[1] then
			local span = key[1] - previous[1]
			local alpha = if span > 0 then (u - previous[1]) / span else 1
			return previous[2] + (key[2] - previous[2]) * alpha
		end
		previous = key
	end
	return previous[2]
end

local function build(name)
	local template = effects:FindFirstChild(name)
	if not template then
		return nil
	end
	local folder = template:Clone()
	local layers = {}
	for _, part in ipairs(folder:GetChildren()) do
		local a = part:GetAttributes()
		local layer = {
			part = part,
			a = a,
			rest = part.CFrame,
			curve = parseCurve(a.Curve or "0,1;1,1"),
			object = part:FindFirstChild("FX"),
			fired = false,
		}
		if a.Kind == "beam" then
			layer.a0, layer.a1 = part.A0, part.A1
			layer.from, layer.to = part.A0.Position, part.A1.Position
		end
		table.insert(layers, layer)
	end
	return { name = name, folder = folder, layers = layers }
end

local function silence(fx)
	for _, layer in ipairs(fx.layers) do
		local kind = layer.a.Kind
		if kind == "emitter" or kind == "beam" or kind == "trail" or kind == "light" then
			layer.object.Enabled = false
		end
	end
end

local function release(fx)
	silence(fx)
	for _, layer in ipairs(fx.layers) do
		if layer.a.Kind == "sound" then
			layer.object:Stop()
		end
	end
	fx.done = true
	fx.folder.Parent = nil
	local pool = pools[fx.name]
	if #pool < POOL_LIMIT then
		table.insert(pool, { name = fx.name, folder = fx.folder, layers = fx.layers })
	else
		fx.folder:Destroy()
	end
end

local screen = {}

local function stepLayer(fx, layer, t, cf)
	local a, object = layer.a, layer.object
	local u = (t - a.Start) / math.max(a.Dur, 0.001)
	local inside = u >= 0 and u < 1
	local starting = u >= 0 and not layer.fired
	if starting then
		layer.fired = true
	end

	if a.Kind == "emitter" then
		if starting and a.Count > 0 then
			object:Emit(math.max(1, math.round(a.Count * FXPlayer.quality)))
		end
		object.Enabled = inside and a.Rate > 0
	elseif a.Kind == "beam" then
		object.Enabled = inside
		if inside then
			local width = sample(layer.curve, u)
			object.Width0, object.Width1 = a.Width0 * width, a.Width1 * width
			if a.Grow > 0 then
				layer.a1.Position = layer.from:Lerp(layer.to, math.min((t - a.Start) / a.Grow, 1))
			end
			if a.Jitter > 0 then
				object.CurveSize0 = a.Curve0 + (math.random() * 2 - 1) * a.Jitter
				object.CurveSize1 = a.Curve1 + (math.random() * 2 - 1) * a.Jitter
			end
		end
	elseif a.Kind == "trail" then
		local k = math.clamp(u, 0, 1)
		local eased = k * k * (3 - 2 * k)
		local angle = a.Arc0 + (a.Arc1 - a.Arc0) * eased
		layer.part.CFrame = cf * layer.rest * CFrame.Angles(0, -math.rad(angle), 0)
		if starting then
			object:Clear()
		end
		object.Enabled = inside
	elseif a.Kind == "light" then
		object.Enabled = inside
		if inside then
			object.Brightness = a.Peak * sample(layer.curve, u)
		end
	elseif a.Kind == "sound" then
		if starting then
			object:Play()
		end
	elseif a.Kind == "screen" and inside and not FXPlayer.reduceFlashes then
		local distance = (workspace.CurrentCamera.CFrame.Position - cf.Position).Magnitude
		local fade = 1 - math.clamp((distance - SCREEN_NEAR) / (SCREEN_FAR - SCREEN_NEAR), 0, 1)
		local k = sample(layer.curve, u) * fade
		screen.brightness += a.Brightness * k
		screen.contrast += a.Contrast * k
		screen.saturation += a.Saturation * k
		screen.tint = screen.tint:Lerp(Color3.fromHex(a.Tint), math.clamp(k, 0, 1))
		screen.shake += a.Shake * k
		screen.fov += a.Fov * k
	end
end

-- The default camera script reads its own last CFrame, so shake must be undone before it runs.
local function restoreCamera()
	local camera = workspace.CurrentCamera
	if shaken and camera.CFrame == shaken then
		camera.CFrame = unshaken
	end
	shaken = nil
end

local function applyScreen()
	local camera = workspace.CurrentCamera
	local tinted = screen.tint ~= Color3.new(1, 1, 1)
	local lit = tinted or screen.brightness ~= 0 or screen.contrast ~= 0 or screen.saturation ~= 0
	if lit and not correction then
		correction = Instance.new("ColorCorrectionEffect")
		correction.Name = "FXPlayerScreen"
		correction.Parent = Lighting
	end
	if correction then
		correction.Enabled = lit
		correction.Brightness = screen.brightness
		correction.Contrast = screen.contrast
		correction.Saturation = screen.saturation
		correction.TintColor = screen.tint
	end
	if screen.shake > 0 then
		local s, now = math.rad(screen.shake), os.clock()
		unshaken = camera.CFrame
		camera.CFrame = unshaken
			* CFrame.Angles(
				s * math.sin(now * 71),
				s * math.sin(now * 83 + 1),
				s * math.sin(now * 59 + 2)
			)
		shaken = camera.CFrame
	end
	if screen.fov ~= 0 then
		baseFov = baseFov or camera.FieldOfView
		camera.FieldOfView = math.clamp(baseFov + screen.fov, 1, 120)
	elseif baseFov then
		camera.FieldOfView = baseFov
		baseFov = nil
	end
end

local function stepEffect(fx, dt)
	local target = fx.target
	if typeof(target) == "Instance" then
		if target:IsDescendantOf(workspace) then
			fx.cf = if target:IsA("Attachment") then target.WorldCFrame else target.CFrame
		else
			fx:stop()
		end
	end
	for _, layer in ipairs(fx.layers) do
		if layer.a.Kind ~= "trail" then
			layer.part.CFrame = fx.cf * layer.rest
		end
	end
	if fx.fading then
		fx.fading -= dt
		return fx.fading > 0
	end
	for _, layer in ipairs(fx.layers) do
		stepLayer(fx, layer, fx.t, fx.cf)
	end
	fx.t += dt
	if fx.loop and fx.t >= fx.duration then
		fx.t %= fx.duration
		for _, layer in ipairs(fx.layers) do
			layer.fired = false
		end
	end
	return fx.loop or fx.t <= fx.finish
end

local function clearScreen()
	screen = { brightness = 0, contrast = 0, saturation = 0, shake = 0, fov = 0, tint = Color3.new(1, 1, 1) }
end

local function step(dt)
	clearScreen()
	for i = #active, 1, -1 do
		local fx = active[i]
		if not stepEffect(fx, dt) then
			table.remove(active, i)
			release(fx)
		end
	end
	if #active == 0 then
		clearScreen()
	end
	applyScreen()
	if #active == 0 then
		running = false
		RunService:UnbindFromRenderStep(STEP_NAME)
		RunService:UnbindFromRenderStep(RESTORE_NAME)
	end
end

local function stop(fx)
	if not fx.fading and not fx.done then
		silence(fx)
		fx.fading = fx.tail
	end
end

--- Plays an effect at a CFrame, or attached to a BasePart or Attachment. Returns a handle with :stop().
function FXPlayer.play(name: string, target: any)
	pools[name] = pools[name] or {}
	local instance = table.remove(pools[name]) or build(name)
	if not instance then
		error(`FXPlayer: no effect named "{name}"`, 2)
	end
	local folder = instance.folder
	local fx = {
		name = name,
		folder = folder,
		layers = instance.layers,
		target = target,
		cf = if typeof(target) == "CFrame" then target else CFrame.new(),
		t = 0,
		duration = folder:GetAttribute("Duration"),
		finish = folder:GetAttribute("Finish"),
		tail = folder:GetAttribute("Tail"),
		loop = folder:GetAttribute("Loop"),
		stop = stop,
	}
	for _, layer in ipairs(fx.layers) do
		layer.fired = false
		if layer.a.Kind == "emitter" then
			layer.object:Clear()
			layer.object.Rate = layer.a.Rate * FXPlayer.quality
		end
	end
	folder.Parent = workspace
	table.insert(active, fx)
	if not running then
		running = true
		RunService:BindToRenderStep(RESTORE_NAME, Enum.RenderPriority.Camera.Value - 1, restoreCamera)
		RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 1, step)
	end
	return fx
end

--- Loads every texture and sound up front so the first play does not pop in. Yields.
function FXPlayer.preload()
	ContentProvider:PreloadAsync({ effects })
end

return FXPlayer
