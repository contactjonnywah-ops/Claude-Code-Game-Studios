--[[
	FXPlayer: plays effects exported from Roblox FX Studio. Client only (LocalScript).

	local FX = require(ReplicatedStorage.FXPlayer)
	FX.preload()                                  -- once, on join
	FX.play("Heavy Impact", CFrame.new(0, 5, 0))  -- fixed position
	local aura = FX.play("Aura Charge", character.HumanoidRootPart)  -- follows a part
	aura:stop()                                   -- looping effects run until stopped
	FX.play("UI Click")                           -- effects made only of 2D sounds need no position
]]
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local FXPlayer = {
	--- Particle density, 0 to 1. Use about 0.5 on phones.
	quality = 1,
	--- Set true to drop full-screen flashes, shake and FOV punch (photosensitivity).
	reduceFlashes = false,
	--- Loudness of every effect sound, 0 to 1. Tie this to your settings menu.
	volume = 1,
	--- Most sounds heard at once. The oldest one-shot stops to make room.
	maxSounds = 24,
}

local STEP_NAME = "FXPlayerStep"
local RESTORE_NAME = "FXPlayerRestore"
local SCREEN_NEAR, SCREEN_FAR = 40, 120 -- studs over which screen effects fade out
local POOL_LIMIT = 8 -- idle copies kept per effect
local LOOP_FADE = 0.2 -- seconds a looping sound takes to fade in or out
local MUFFLE_DB = -26 -- treble lost by a sound at its far distance

local effects = script:WaitForChild("Effects")
local pools = {}
local active = {}
local running = false
local correction = nil
local baseFov, shaken, unshaken = nil, nil, nil
local bus = nil
local voices = {} -- sounds now playing, oldest first
local lastTake = {} -- effect and layer name -> index of the take played last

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

-- All sounds share one group. Its compressor keeps stacked effects from distorting.
local function soundBus()
	if not bus then
		bus = Instance.new("SoundGroup")
		bus.Name = "FXPlayer"
		local compressor = Instance.new("CompressorSoundEffect")
		compressor.Threshold = -9
		compressor.Ratio = 5
		compressor.Attack = 0.004
		compressor.Release = 0.15
		compressor.GainMakeup = 0
		compressor.Parent = bus
		bus.Parent = SoundService
	end
	return bus
end

-- Prepares every take of a sound layer. 2D sounds move out of the part so they play at full volume anywhere.
local function buildSound(layer, folder, name)
	local a = layer.a
	layer.takes, layer.key = {}, name .. "/" .. layer.part.Name
	for _, sound in ipairs(layer.part:GetChildren()) do
		if sound:IsA("Sound") then
			sound.SoundGroup = soundBus()
			sound.Looped = a.Looped
			sound.RollOffMode = Enum.RollOffMode.InverseTapered
			sound.RollOffMinDistance = a.Near
			sound.RollOffMaxDistance = a.Far
			if a.Flat then
				sound.Parent = folder
			else
				local muffle = Instance.new("EqualizerSoundEffect")
				muffle.Name = "Muffle"
				muffle.LowGain, muffle.MidGain, muffle.HighGain = 0, 0, 0
				muffle.Parent = sound
			end
			table.insert(layer.takes, sound)
		end
	end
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
		if a.Kind == "sound" then
			buildSound(layer, folder, name)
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
			layer.voice = nil
			for _, sound in ipairs(layer.takes) do
				sound:Stop()
			end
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

local function listenerDistance(cf)
	return (workspace.CurrentCamera.CFrame.Position - cf.Position).Magnitude
end

-- Distant sounds lose treble, the way air absorbs it.
local function muffle(layer, cf)
	local effect = layer.voice:FindFirstChild("Muffle")
	if effect then
		local a = layer.a
		local far = math.clamp((listenerDistance(cf) - a.Near) / math.max(a.Far - a.Near, 1), 0, 1)
		effect.HighGain = MUFFLE_DB * math.sqrt(far)
		effect.MidGain = MUFFLE_DB * 0.35 * far
	end
end

-- Never repeats the previous take, and varies pitch and level a little each time.
local function startSound(layer, cf)
	local a, takes = layer.a, layer.takes
	if #takes == 0 or (not a.Flat and not a.Looped and listenerDistance(cf) > a.Far) then
		return
	end
	for i = #voices, 1, -1 do
		if not voices[i].IsPlaying then
			table.remove(voices, i)
		end
	end
	if #voices >= FXPlayer.maxSounds then
		for i, sound in ipairs(voices) do
			if not sound.Looped then
				sound:Stop()
				table.remove(voices, i)
				break
			end
		end
	end
	local index = math.random(#takes)
	if index == lastTake[layer.key] then
		index = index % #takes + 1
	end
	lastTake[layer.key] = index
	local sound = takes[index]
	layer.voice = sound
	layer.level = a.Volume * (1 - math.random() * a.Vary * 2)
	sound.PlaybackSpeed = a.Pitch * (1 + (math.random() * 2 - 1) * a.Vary)
	sound.Volume = if a.Looped then 0 else layer.level
	sound.TimePosition = 0
	muffle(layer, cf)
	sound:Play()
	table.insert(voices, sound)
end

local function stepSound(fx, layer, t, cf, starting)
	local a = layer.a
	if starting and not (a.Looped and layer.voice) then
		startSound(layer, cf)
		layer.began = os.clock()
	end
	if layer.voice and a.Looped then
		local gain = math.min((os.clock() - layer.began) / LOOP_FADE, 1)
		if not fx.loop then
			gain = math.min(gain, math.clamp((a.Start + a.Dur + LOOP_FADE - t) / LOOP_FADE, 0, 1))
		end
		layer.voice.Volume = layer.level * gain
		muffle(layer, cf)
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
		stepSound(fx, layer, t, cf, starting)
	elseif a.Kind == "screen" and inside and not FXPlayer.reduceFlashes then
		local distance = listenerDistance(cf)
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
		for _, layer in ipairs(fx.layers) do
			if layer.voice and layer.a.Looped then
				layer.voice.Volume = layer.level * math.clamp(fx.fading / fx.tail, 0, 1)
			end
		end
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
	if bus then
		bus.Volume = FXPlayer.volume
	end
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
function FXPlayer.play(name: string, target: any?)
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
