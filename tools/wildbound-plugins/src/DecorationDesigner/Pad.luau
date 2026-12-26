-- The pad a decoration is built on: its grid, putting things on it, and reading what stands there as the game's `parts`.
local ServerStorage = game:GetService("ServerStorage")
local Meshes = require(script.Parent.Core.Meshes)
local Pad = {}

local NAME, SLAB, THICK, CELL = "Decoration pad", "Pad", 0.4, 4 -- CELL: Config.GRID
local TURN = CFrame.Angles(0, 0, math.pi / 2) -- how Visuals stands a cylinder up
local INSIDE = { "SpecialMesh", "BlockMesh", "CylinderMesh", "Decal", "Texture", "SurfaceAppearance", "SurfaceGui" } -- these change a part's look, and the game's shapes can't have them
Pad.MANY = 25 -- shapes in one decoration
Pad.TOO_MANY = 200 -- parts taken from a selection

---------------------------------------------------------------- The pad

function Pad.find(): any
	local pad = workspace:FindFirstChild(NAME)
	return if pad and pad:FindFirstChild(SLAB) then pad else nil
end

-- The middle of its top, facing the front
function Pad.origin(pad: any): CFrame
	return pad[SLAB].CFrame * CFrame.new(0, THICK / 2, 0)
end

function Pad.cells(pad: any): (number, number)
	local size = pad[SLAB].Size
	return math.round(size.X / CELL), math.round(size.Z / CELL)
end

-- Everything on the pad that can be seen
function Pad.things(pad: any): { any }
	local list = {}
	for _, item in pad:GetDescendants() do
		if item:IsA("BasePart") and item ~= pad[SLAB] then
			table.insert(list, item)
		end
	end
	return list
end

-- (These change the place: call them inside Record.)
function Pad.size(pad: any, w: number, d: number)
	pad[SLAB].Size = Vector3.new(w * CELL, THICK, d * CELL)
end

function Pad.make(at: Vector3, w: number, d: number): any
	local pad = Instance.new("Model")
	pad.Name = NAME
	local slab = Instance.new("Part")
	slab.Name, slab.Anchored, slab.Locked, slab.CastShadow = SLAB, true, true, false
	slab.Color, slab.Material = Color3.fromRGB(70, 74, 82), Enum.Material.SmoothPlastic
	slab.CFrame = CFrame.new(math.round(at.X), math.round(at.Y) - THICK / 2, math.round(at.Z)) -- whole studs, so Studio's own steps fit the grid
	slab.Parent = pad
	Pad.size(pad, w, d)
	pad.Parent = workspace
	return pad
end

function Pad.add(pad: any, shape: string): any
	local part = Instance.new("Part")
	part.Name, part.Anchored = shape, true
	part.Size = Vector3.new(2, 2, 2)
	part.CFrame = Pad.origin(pad) * CFrame.new(0, 1, 0) * (if shape == "Cylinder" then TURN else CFrame.new())
	part.Shape = (Enum.PartType :: any)[shape]
	part.Color, part.Material = Color3.fromRGB(150, 105, 60), Enum.Material.SmoothPlastic
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Parent = pad
	return part
end

-- Moves everything on the pad together: `turns` quarters round, and then to stand in the middle
function Pad.settle(pad: any, things: { any }, turns: number)
	local origin = Pad.origin(pad)
	local _, foot = Meshes.box(things, (origin * CFrame.Angles(0, -turns * math.pi / 2, 0)).Rotation)
	local move = origin * foot:Inverse()
	for _, part in things do
		part.CFrame = move * part.CFrame
	end
end

-- Puts copies of the selected things on the pad. The originals stay as they are.
function Pad.copy(pad: any, picked: { Instance })
	local parts, examples = {}, {}
	for _, item in picked do
		if item == pad or item:IsDescendantOf(pad) then
			error("That is on the pad already.", 0)
		end
		for _, part in if item:IsA("BasePart") then { item, table.unpack(item:GetDescendants()) } else item:GetDescendants() do
			if part:IsA("BasePart") and part.Name ~= "Hitbox" then
				table.insert(parts, part)
			end
		end
	end
	if #parts == 0 then
		error("Select a part or a model in the Explorer first.", 0)
	elseif #parts > Pad.TOO_MANY then
		error(`That is {#parts} parts. Select only the decoration itself.`, 0)
	end
	local assets = game:GetService("ReplicatedStorage"):FindFirstChild("GameAssets")
	local buildings = assets and assets:FindFirstChild("Buildings")
	if buildings then
		examples = Meshes.list(buildings)
	end
	local made = {}
	for _, part in parts do
		local copy = part:Clone()
		if copy:IsA("MeshPart") then
			Meshes.tidy(copy, examples)
			copy.Color = Color3.new(1, 1, 1)
		end
		for _, inside in copy:GetDescendants() do
			if inside:IsA("BasePart") or inside:IsA("JointInstance") or inside:IsA("WeldConstraint") or inside:IsA("LuaSourceContainer") or inside:IsA("Bone") then
				inside:Destroy()
			end
		end
		copy.Anchored = true
		copy.Parent = pad
		table.insert(made, copy)
	end
	Pad.settle(pad, made, 0)
end

-- Where decorations that aren't being worked on are kept
function Pad.kept(): { any }
	local tools = ServerStorage:FindFirstChild("WildboundTools")
	local place = tools and tools:FindFirstChild("Decorations")
	return if place then place:GetChildren() else {}
end

function Pad.away(pad: any, name: string)
	local tools = ServerStorage:FindFirstChild("WildboundTools") or Instance.new("Folder")
	tools.Name, tools.Parent = "WildboundTools", ServerStorage
	local place = tools:FindFirstChild("Decorations") or Instance.new("Folder")
	place.Name, place.Parent = "Decorations", tools
	pad.Name, pad.Parent = name, place
end

function Pad.back(pad: any)
	pad.Name, pad.Parent = NAME, workspace
end

---------------------------------------------------------------- Reading it

local function round(n: number): number
	return math.round(n * 100) / 100 + 0 -- (+ 0: no "-0")
end

local function number(n: number): string
	return (string.gsub(string.gsub(string.format("%.2f", round(n)), "0+$", ""), "%.$", ""))
end

local function numbers(list: { number }): string
	local out = {}
	for _, n in list do
		table.insert(out, number(n))
	end
	return table.concat(out, ", ")
end

-- One part as the file writes it, or nil and why it can't be
local function written(part: any, origin: CFrame): (string?, string?)
	local shape = if part.ClassName == "Part" then part.Shape else nil
	local ball, cylinder = shape == Enum.PartType.Ball, shape == Enum.PartType.Cylinder
	if not ball and not cylinder and shape ~= Enum.PartType.Block then
		return nil, `"{part.Name}" isn't a block, a ball or a cylinder. The game's simple shapes are only those.`
	end
	for _, class in INSIDE do
		if part:FindFirstChildOfClass(class) then
			return nil, `"{part.Name}" has a {class} in it, and the game's simple shapes can't have one. Take it out, or use a model.`
		end
	end
	local c, size = origin:ToObjectSpace(part.CFrame), part.Size
	local way, extra = c.Rotation, {}
	local up = cylinder and math.abs(c.RightVector.Y) > 0.7
	if ball then
		table.insert(extra, 'shape = "Ball"')
	elseif cylinder then
		table.insert(extra, 'shape = "Cylinder"')
	end
	if up then
		table.insert(extra, "turn = true")
		size, way = Vector3.new(size.Y, size.X, size.Z), TURN:Inverse() * way
	end
	local x, y, z = way:ToEulerAnglesXYZ()
	x, y, z = round(math.deg(x)), round(math.deg(y)), round(math.deg(z))
	if not ball and (x ~= 0 or y ~= 0 or z ~= 0) then
		table.insert(extra, `tilt = \{ {numbers({ x, y, z })} \}`)
	end
	if part.Transparency > 0 then
		table.insert(extra, `transparency = {number(part.Transparency)}`)
	end
	if part:FindFirstChildOfClass("PointLight") then
		table.insert(extra, "light = true")
	end
	if part:GetAttribute("Spin") then
		table.insert(extra, "spin = true")
	end
	local p, colour, material = c.Position, part.Color, part.Material.Name
	return `P({numbers({ size.X, size.Y, size.Z, p.X, p.Y, p.Z })}, \{ {math.round(colour.R * 255)}, {math.round(colour.G * 255)}, {math.round(colour.B * 255)} \}`
		.. (if #extra > 0 then `, "{material}", \{ {table.concat(extra, ", ")} \}` elseif material ~= "SmoothPlastic" then `, "{material}"` else "") .. ")"
end

-- What stands on the pad: { things, model = is it a model, w, d, lines (the file's parts), height, stop, warn }
function Pad.read(pad: any): any
	local origin, things = Pad.origin(pad), Pad.things(pad)
	local w, d = Pad.cells(pad)
	local found = { things = things, w = w, d = d, lines = {}, height = 1, stop = {}, warn = {}, model = #Meshes.list(pad) > 0 }
	if #things == 0 then
		table.insert(found.stop, "There is nothing on the pad yet.")
		return found
	end
	local size, foot = Meshes.box(things, origin.Rotation)
	local at = origin:ToObjectSpace(foot).Position
	found.height = round(at.Y + size.Y)
	if math.abs(at.X) + size.X / 2 > w * CELL / 2 + 0.3 or math.abs(at.Z) + size.Z / 2 > d * CELL / 2 + 0.3 then
		table.insert(found.warn, "It sticks out over the edge of the pad. In the game it could run into its neighbours. Make the pad bigger if that's not meant.")
	end
	if at.Y > 0.3 then
		table.insert(found.warn, `It floats {number(at.Y)} studs above the ground.`)
	elseif at.Y < -0.3 then
		table.insert(found.warn, `It goes {number(-at.Y)} studs into the ground.`)
	end
	if found.model then
		local meshes, bare = Meshes.list(pad), 0
		for _, mesh in meshes do
			bare += if Meshes.picture(mesh) == "" then 1 else 0
		end
		if bare > 0 then
			table.insert(found.warn, `{if #meshes == 1 then "The model has" else `{bare} of its {#meshes} meshes have`} no picture.`)
		end
		if #things > 1 then
			table.insert(found.warn, `It is {#things} parts. One mesh is lightest.`)
		end
		-- a plain block of the same size, for where the model isn't there
		found.lines = { `P({numbers({ size.X, size.Y, size.Z, at.X, at.Y + size.Y / 2, at.Z })}, \{ 160, 160, 160 \})` }
		return found
	end
	if #things > Pad.MANY then
		table.insert(found.warn, `It has {#things} parts. About {Pad.MANY} is the most for a decoration of simple shapes. A model is lighter.`)
	end
	for _, part in things do
		local line, why = written(part, origin)
		table.insert(if line then found.lines else found.stop, line or why :: string)
		local light = part:FindFirstChildOfClass("PointLight")
		if light and (light.Range ~= 16 or light.Brightness ~= 1.5 or light.Color ~= part.Color) then
			table.insert(found.warn, `The light in "{part.Name}" will look like the game's other lamps: range 16, brightness 1.5, the part's colour.`)
		end
		if part.Reflectance > 0 or part.MaterialVariant ~= "" then
			table.insert(found.warn, `"{part.Name}" has a shine or a material of its own that the game leaves out.`)
		end
	end
	return found
end

-- Compares what the game builds with what stands on the pad. Returns the differences in words.
function Pad.compare(built: any, pad: any, things: { any }): { string }
	local origin, out, parts = Pad.origin(pad), {}, {}
	for _, item in built:GetDescendants() do
		if item:IsA("BasePart") and item.Name ~= "Hitbox" then
			table.insert(parts, item)
		end
	end
	if #parts ~= #things then
		return { `The game makes {#parts} parts of it, and there are {#things} on the pad.` }
	end
	for i, mine in things do
		local other = parts[i]
		local a, b = origin:ToObjectSpace(mine.CFrame), other.CFrame
		local turned = (a.UpVector - b.UpVector).Magnitude + (a.LookVector - b.LookVector).Magnitude
		local colour = math.abs(mine.Color.R - other.Color.R) + math.abs(mine.Color.G - other.Color.G) + math.abs(mine.Color.B - other.Color.B)
		local what = if (a.Position - b.Position).Magnitude > 0.02 then "place"
			elseif (mine.Size - other.Size).Magnitude > 0.02 then "size"
			elseif turned > 0.002 and not (mine.ClassName == "Part" and mine.Shape == Enum.PartType.Ball) then "tilt"
			elseif colour > 0.01 then "colour"
			elseif mine.Material ~= other.Material or math.abs(mine.Transparency - other.Transparency) > 0.01 then "material"
			elseif (mine:FindFirstChildOfClass("PointLight") == nil) ~= (other:FindFirstChildOfClass("PointLight") == nil) then "light"
			else nil
		if what then
			table.insert(out, `"{mine.Name}" gets another {what} in the game.`)
		end
	end
	return out
end

return Pad
