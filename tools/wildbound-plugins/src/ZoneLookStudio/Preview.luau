-- Shows a look in the 3D view, and puts back exactly what was there. The originals are also noted in the place while a
-- preview is on, because Studio doesn't tell a plugin that it is about to save.
local Lighting, ServerStorage = game:GetService("Lighting"), game:GetService("ServerStorage")
local Look = require(script.Parent.Look)
local Preview = { on = false }
local NOTE = "LookBefore"
local before: { [string]: any } = {} -- "Class_Property" -> the place's own value
local wrote: { [string]: { [string]: boolean } } = {} -- what previews have set, to know them again after an undo
local ours: { Instance } = {} -- made for the preview, never saved
local air: any, emitters: { any } = nil, {}

local function target(class: string): any
	return if class == "Lighting" then Lighting elseif class == "Terrain" then workspace.Terrain else Lighting:FindFirstChildOfClass(class)
end
local function same(a: any, b: any): boolean
	if typeof(a) == "Color3" and typeof(b) == "Color3" then
		return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 1e-4
	elseif type(a) == "number" and type(b) == "number" then
		return math.abs(a - b) < 1e-4
	end
	return a == b
end
local function each(change: (any, string, string) -> ()) -- everything of the place's own that a look changes
	for class, properties in Look.KEYS do
		local item = target(class)
		if item and not table.find(ours, item) then
			for _, property in properties do
				change(item, property, `{class}_{property}`)
			end
		end
	end
end
local function note(): Instance?
	local folder = ServerStorage:FindFirstChild("WildboundTools")
	return folder and folder:FindFirstChild(NOTE)
end

function Preview.start()
	before = {}
	each(function(item, property, key)
		before[key] = item[property]
	end)
	local folder = ServerStorage:FindFirstChild("WildboundTools") or Instance.new("Folder")
	folder.Name, folder.Parent = "WildboundTools", ServerStorage
	local kept = Instance.new("Configuration")
	kept.Name = NOTE
	for key, value in before do
		kept:SetAttribute(key, value)
	end
	kept.Parent = folder
	for class in Look.KEYS do
		if not target(class) then
			local item = Instance.new(class)
			item.Archivable, item.Parent = false, Lighting
			table.insert(ours, item)
		end
	end
	air = Instance.new("Part")
	air.Name, air.Archivable, air.Anchored, air.CanCollide, air.CanTouch, air.CanQuery, air.CastShadow = "WildboundLookMotes", false, true, false, false, false, false
	air.Transparency, air.Size, air.Locked, air.Parent = 1, Vector3.new(110, 16, 110), true, workspace
	Preview.on = true
end

function Preview.show(set: any)
	for class, values in set do
		local item = target(class)
		for property, value in values do
			if not same(item[property], value) then
				item[property] = value
				local key = `{class}_{property}`
				wrote[key] = wrote[key] or {}
				wrote[key][tostring(item[property])] = true
			end
		end
	end
end

-- Seeds and pollen round the camera (as in StarterPlayerScripts/ZoneAir). list: a zone's drift.motes, or nil for none
function Preview.motes(list: { any }?)
	for _, e in emitters do
		e:Destroy()
	end
	emitters = {}
	for _, m in list or {} do
		local e = Instance.new("ParticleEmitter") :: any
		e.Texture, e.Color = "rbxasset://textures/particles/sparkles_main.dds", ColorSequence.new(m.color)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, m.size), NumberSequenceKeypoint.new(0.8, m.size), NumberSequenceKeypoint.new(1, 0) })
		e.Transparency, e.Lifetime, e.Speed = NumberSequence.new(m.clear or 0.2), NumberRange.new(6, 10), NumberRange.new(0.2, 1)
		e.SpreadAngle, e.Rotation, e.RotSpeed = Vector2.new(180, 180), NumberRange.new(0, 360), NumberRange.new(-40, 40)
		e.Acceleration, e.Drag, e.WindAffectsDrag = Vector3.new(0, m.rise or 0, 0), m.drag or 0.25, true
		e.LightInfluence, e.LightEmission = if m.glow then 0 else 0.6, m.glow or 0.2
		e.Shape, e.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
		e:SetAttribute("Day", m.rate * (m.day or 1))
		e:SetAttribute("Night", m.rate * (m.night or 1))
		e.Rate, e.Parent = 0, air
		table.insert(emitters, e)
	end
end
function Preview.drift(camera: CFrame, dark: number)
	local look = camera.LookVector * Vector3.new(1, 0, 1)
	air.CFrame = CFrame.new(camera.Position + (if look.Magnitude > 0.1 then look / look.Magnitude * 30 else Vector3.new(0, 0, 0)) + Vector3.new(0, 1, 0))
	for _, e in emitters do
		local rate = e:GetAttribute("Day") + (e:GetAttribute("Night") - e:GetAttribute("Day")) * dark
		if e.Rate ~= rate then
			e.Rate = rate
		end
	end
end

local function forget()
	local kept = note()
	if kept then
		local folder = kept.Parent :: Instance
		kept:Destroy()
		if #folder:GetChildren() == 0 then
			folder:Destroy()
		end
	end
end

function Preview.stop()
	if not Preview.on then
		return
	end
	Preview.on, emitters = false, {}
	for _, item in ours do
		item:Destroy()
	end
	ours = {}
	air:Destroy()
	each(function(item, property, key)
		if before[key] ~= nil then
			item[property] = before[key]
		end
	end)
	forget()
end

-- After an undo or redo with no preview on: Studio may have brought back a value that only a preview had
function Preview.settle()
	if Preview.on then
		return
	end
	each(function(item, property, key)
		if before[key] ~= nil and not same(item[property], before[key]) and wrote[key] and wrote[key][tostring(item[property])] then
			item[property] = before[key]
		end
	end)
	if next(before) ~= nil then
		forget()
	end
end

-- Was the place saved with a preview on? Then its note is still there.
function Preview.left(): boolean
	return not Preview.on and note() ~= nil
end
function Preview.rescue()
	local kept = note() :: any
	each(function(item, property, key)
		local value = kept:GetAttribute(key)
		if value ~= nil then
			item[property] = value
		end
	end)
	forget()
end

return Preview
