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
	--- Degrees to turn every 3D mesh. Try 180 if slashes face backwards after importing FXMeshes.glb.
	meshTurn = 0,
}

local INSTANCE = tostring({}) -- unique, so two copies of this module (the Studio plugin) do not unbind each other
local STEP_NAME = "FXPlayerStep" .. INSTANCE
local RESTORE_NAME = "FXPlayerRestore" .. INSTANCE
local SCREEN_NEAR, SCREEN_FAR = 40, 120 -- studs over which screen effects fade out
local POOL_LIMIT = 8 -- idle copies kept per effect
local LOOP_FADE = 0.2 -- seconds a looping sound takes to fade in or out
local MUFFLE_DB = -26 -- treble lost by a sound at its far distance

local effects = script:WaitForChild("Effects")
local combos = script:FindFirstChild("Combos")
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
		bus.Archivable = false -- never saved with the place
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

-- "a,b,c;d,e,f" -> { {a, b, c}, {d, e, f} }
local function parseRows(text)
	local rows = {}
	for _, row in ipairs(string.split(text, ";")) do
		local values = {}
		for _, value in ipairs(string.split(row, ",")) do
			table.insert(values, tonumber(value))
		end
		table.insert(rows, values)
	end
	return rows
end

-- Colour at time u from rows of { time, r, g, b }. Values above 1 glow.
local function sampleColor(rows, u)
	local previous = rows[1]
	for _, row in ipairs(rows) do
		if u <= row[1] then
			local span = row[1] - previous[1]
			local k = if span > 0 then (u - previous[1]) / span else 1
			return Color3.new(
				previous[2] + (row[2] - previous[2]) * k,
				previous[3] + (row[3] - previous[3]) * k,
				previous[4] + (row[4] - previous[4]) * k
			)
		end
		previous = row
	end
	return Color3.new(previous[2], previous[3], previous[4])
end

-- Finds an imported mesh by name. FXMeshes can sit anywhere inside this module.
local meshes = nil
local function findMesh(shape)
	if not meshes then
		meshes = {}
		for _, item in ipairs(script:GetDescendants()) do
			if item:IsA("MeshPart") and not item:IsDescendantOf(effects) then
				meshes[string.gsub(string.lower(item.Name), "[^%a]", "")] = item
			end
		end
	end
	local key = string.gsub(string.lower(shape), "[^%a]", "")
	if meshes[key] == nil then
		meshes[key] = false
		warn(`FXPlayer: mesh "{shape}" is missing. Import FXMeshes.glb and put it inside FXPlayer.`)
	end
	return meshes[key]
end

local function buildMesh(layer, folder)
	local a = layer.a
	layer.copies = {}
	layer.size, layer.center = parseRows(a.Size)[1], parseRows(a.Center)[1]
	layer.scale, layer.tall, layer.colors = parseCurve(a.Scale), parseCurve(a.Tall), parseRows(a.Colors)
	local source = findMesh(a.Shape)
	if not source then
		return
	end
	for _ = 1, a.Copies do
		local part = source:Clone()
		part:ClearAllChildren()
		part.TextureID = ""
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		part.CastShadow = a.Solid
		part.Transparency = 1
		local decal = nil
		if a.Solid then
			part.Material = Enum.Material[a.Material]
		else
			decal = layer.object:Clone()
			decal.Transparency = 1
			decal.Parent = part
		end
		part.Parent = folder
		table.insert(layer.copies, { part = part, decal = decal })
	end
end

local function hideMesh(layer)
	for _, copy in ipairs(layer.copies) do
		if copy.decal then
			copy.decal.Transparency = 1
		else
			copy.part.Transparency = 1
		end
	end
end

-- Moves, stretches, tints and fades every copy. Matches eachCopy in the studio.
local function stepMesh(layer, t, cf, fade)
	local a = layer.a
	local lt = t - a.Start
	local u = lt / math.max(a.Dur, 0.001)
	if u < 0 or u >= 1 then
		hideMesh(layer)
		return
	end
	local scale, tall = sample(layer.scale, u), sample(layer.tall, u)
	local seen = (1 - sample(layer.curve, u)) * fade
	if scale <= 0 or tall <= 0 or seen <= 0 then
		hideMesh(layer)
		return
	end
	local color = sampleColor(layer.colors, u)
	local turn = a.Turn * (1 - (1 - u) ^ (1 + 2 * a.Ease))
	local size, center = layer.size, layer.center
	for i, copy in ipairs(layer.copies) do
		local angle = turn + a.Fan * ((i - 1) / a.Copies) + copy.angle
		local x, y, z = size[1] * scale * copy.big, size[2] * scale * tall * copy.big, size[3] * scale * copy.big
		local spin = a.Tumble * lt
		copy.part.Size = Vector3.new(math.max(x, 0.05), math.max(y, 0.05), math.max(z, 0.05))
		copy.part.CFrame = cf
			* layer.rest
			* CFrame.Angles(0, -math.rad(angle), 0)
			* CFrame.new(0, a.Rise * copy.go * lt - a.Gravity * lt * lt / 2, -(a.Radius + a.Out * copy.go * lt))
			* CFrame.Angles(-math.rad(a.Lean), 0, 0)
			* CFrame.Angles(math.rad(copy.ax * spin), math.rad(copy.ay * spin), 0)
			* CFrame.new(center[1] * x, center[2] * y, center[3] * z)
			* CFrame.Angles(0, math.rad(FXPlayer.meshTurn), 0)
		if copy.decal then
			copy.decal.Color3 = color
			copy.decal.Transparency = 1 - seen
		else
			copy.part.Color = color
			copy.part.Transparency = 1 - seen
		end
	end
end

local function shuffleMesh(layer)
	local a = layer.a
	for _, copy in ipairs(layer.copies) do
		copy.big = 1 - a.Mixup * 0.7 * math.random()
		copy.go = 1 - a.Mixup * 0.6 * math.random()
		copy.angle = if a.Copies > 1 then (math.random() * 2 - 1) * a.Mixup * a.Fan / a.Copies * 0.5 else 0
		copy.ax, copy.ay = math.random() * 2 - 1, math.random() * 2 - 1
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
		elseif a.Kind == "mesh" then
			buildMesh(layer, folder)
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

local frozen = {} -- [character] = { count, tracks = { [track] = normal speed } }

-- Slows an effect's particles, and those of the swing that caused it. 1 is normal.
local function setSpeed(fx, speed)
	fx.speed = speed
	for _, layer in ipairs(fx.layers) do
		if layer.a.Kind == "emitter" then
			layer.object.TimeScale = speed
		end
	end
	if fx.swing and not fx.swing.done then
		setSpeed(fx.swing, speed)
	end
end

local function endHold(fx)
	if not fx.hold then
		return
	end
	fx.hold = nil
	setSpeed(fx, 1)
	for _, character in ipairs(fx.characters) do
		local entry = frozen[character]
		entry.count -= 1
		if entry.count == 0 then
			frozen[character] = nil
			for track, speed in pairs(entry.tracks) do
				track:AdjustSpeed(speed)
			end
		end
	end
end

-- Hit-stop: holds the effect and the animations of the characters passed to play.
local function startHold(fx, seconds, speed)
	endHold(fx)
	fx.hold = seconds
	setSpeed(fx, speed)
	for _, character in ipairs(fx.characters) do
		local entry = frozen[character]
		if not entry then
			entry = { count = 0, tracks = {} }
			frozen[character] = entry
			local animator = character:FindFirstChildWhichIsA("Animator", true)
			for _, track in ipairs(if animator then animator:GetPlayingAnimationTracks() else {}) do
				entry.tracks[track] = track.Speed
				track:AdjustSpeed(track.Speed * speed)
			end
		end
		entry.count += 1
	end
end

local function release(fx)
	endHold(fx)
	silence(fx)
	for _, layer in ipairs(fx.layers) do
		if layer.a.Kind == "sound" then
			layer.voice = nil
			for _, sound in ipairs(layer.takes) do
				sound:Stop()
			end
		elseif layer.a.Kind == "mesh" then
			hideMesh(layer)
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
	elseif a.Kind == "mesh" then
		if starting and not layer.shuffled then
			layer.shuffled = true
			shuffleMesh(layer)
		end
		if layer.shuffled then
			stepMesh(layer, t, cf, 1)
		end
	elseif a.Kind == "sound" then
		stepSound(fx, layer, t, cf, starting)
	elseif a.Kind == "hitstop" then
		if starting then
			startHold(fx, a.Dur, a.Speed)
		end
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
		screen.up += a.Up * k
		screen.side += a.Side * k
		screen.roll += a.Roll * k
		screen.push += a.Push * k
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
		correction.Archivable = false
		correction.Parent = Lighting
	end
	if correction then
		correction.Enabled = lit
		correction.Brightness = screen.brightness
		correction.Contrast = screen.contrast
		correction.Saturation = screen.saturation
		correction.TintColor = screen.tint
	end
	if screen.shake ~= 0 or screen.up ~= 0 or screen.side ~= 0 or screen.roll ~= 0 or screen.push ~= 0 then
		local s, now = math.rad(screen.shake), os.clock()
		unshaken = camera.CFrame
		camera.CFrame = unshaken
			* CFrame.new(0, 0, -screen.push)
			* CFrame.Angles(
				math.rad(screen.up) + s * math.sin(now * 71),
				-math.rad(screen.side) + s * math.sin(now * 83 + 1),
				-math.rad(screen.roll) + s * math.sin(now * 59 + 2)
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
			elseif layer.a.Kind == "mesh" and layer.shuffled then
				stepMesh(layer, fx.t, fx.cf, math.clamp(fx.fading / fx.tail, 0, 1))
			end
		end
		return fx.fading > 0
	end
	if fx.hold then
		fx.hold -= dt
		if fx.hold <= 0 then
			endHold(fx)
		end
	end
	for _, layer in ipairs(fx.layers) do
		stepLayer(fx, layer, fx.t, fx.cf)
	end
	fx.t += dt * fx.speed
	if fx.loop and fx.t >= fx.duration then
		fx.t %= fx.duration
		for _, layer in ipairs(fx.layers) do
			layer.fired = false
		end
	end
	return fx.loop or fx.t <= fx.finish
end

local function clearScreen()
	screen = { brightness = 0, contrast = 0, saturation = 0, shake = 0, fov = 0, up = 0, side = 0, roll = 0, push = 0, tint = Color3.new(1, 1, 1) }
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
		endHold(fx)
		silence(fx)
		fx.fading = fx.tail
	end
end

--- Plays an effect at a CFrame, or attached to a BasePart or Attachment. Returns a handle with :stop().
--- Hit-stop layers also freeze the animations of `characters`, usually { attacker, victim }.
function FXPlayer.play(name: string, target: any?, characters: { Instance }?)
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
		speed = 1,
		characters = characters or {},
		stop = stop,
	}
	for _, layer in ipairs(fx.layers) do
		layer.fired, layer.shuffled = false, false
		if layer.a.Kind == "emitter" then
			layer.object:Clear()
			layer.object.Rate = layer.a.Rate * FXPlayer.quality
			layer.object.TimeScale = 1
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

local Combo = {}
Combo.__index = Combo

--- Call on every attack press. Plays the next swing at `target` and returns its step number, or nil if it is too early.
--- A press just before the next step opens is remembered and plays on time.
function Combo:attack(target: any)
	local now = os.clock()
	if self.step > 0 and now < self.ready then
		if self.ready - now <= self.buffer and not self.queued then
			local token = {}
			self.queued = token
			task.spawn(function()
				while self.queued == token and os.clock() < self.ready do
					task.wait()
				end
				if self.queued == token then
					self.queued = nil
					self:attack(target)
				end
			end)
		end
		return nil
	end
	self.queued = nil
	self.step = if self.step > 0 and now <= self.expires then self.step % #self.steps + 1 else 1
	local step = self.steps[self.step]
	self.ready = now + step.next
	self.expires = self.ready + step.window
	self.landed = false
	self.swing = if step.swing ~= "" then FXPlayer.play(step.swing, target) else nil
	if self.onStep then
		task.spawn(self.onStep, self.step, step)
	end
	return self.step
end

--- Call when the current swing connects. Plays the step's hit effect and holds the swing during its hit-stop.
function Combo:hit(target: any, characters: { Instance }?)
	local step = self.steps[self.step]
	if not step or step.hit == "" then
		return nil
	end
	local fx = FXPlayer.play(step.hit, target, characters)
	if not self.landed then
		self.landed = true
		fx.swing = self.swing
		for _, layer in ipairs(fx.layers) do
			if layer.a.Kind == "hitstop" then
				local held = layer.a.Dur * (1 - layer.a.Speed)
				self.ready += held
				self.expires += held
			end
		end
	end
	return fx
end

--- Starts over from step 1. Call when the player is stunned or dies.
function Combo:reset()
	self.step, self.queued = 0, nil
end

--- Creates one player's combo tracker. Set `onStep = function(index, step)` to play animations and time hitboxes (`step.at`).
function FXPlayer.combo(name: string)
	local folder = combos and combos:FindFirstChild(name)
	if not folder then
		error(`FXPlayer: no combo named "{name}"`, 2)
	end
	local steps = {}
	for i = 1, #folder:GetChildren() do
		local a = folder:FindFirstChild(tostring(i)):GetAttributes()
		steps[i] = { swing = a.Swing, hit = a.Hit, at = a.At, next = a.Next, window = a.Window }
	end
	return setmetatable({ steps = steps, buffer = folder:GetAttribute("Buffer"), step = 0, ready = 0, expires = 0 }, Combo)
end

--- Loads every texture and sound up front so the first play does not pop in. Yields.
function FXPlayer.preload()
	ContentProvider:PreloadAsync({ effects })
end

return FXPlayer
