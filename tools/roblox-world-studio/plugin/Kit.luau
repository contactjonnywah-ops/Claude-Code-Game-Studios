--[[
	Turns plant shapes and painted pictures into Roblox parts, and puts them in the place.

	Studio can show a mesh made by code straight away, but does not save it with the place. So plants are first shown as a
	preview that is never saved, and `keep` uploads each mesh and picture once and uses the uploaded ones.
]]
local AssetService = game:GetService("AssetService")
local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Flora = require(script.Parent:WaitForChild("Flora"))
local Paint = require(script.Parent:WaitForChild("Paint"))

local Kit = {}
local ROOT = "WorldStudio"
local VERSION = 1 -- raise this when shapes or pictures change, so old uploads are not reused
local drawn, drawnCount = {}, 0 -- pictures painted in this session

local function asset(id)
	return `rbxassetid://{id}`
end

local function numbers(plant)
	local out = {}
	for _, key in Flora.SLIDERS do
		table.insert(out, string.format("%g", plant[key]))
	end
	return table.concat(out, ",")
end

-- Two plants with the same key look the same, so they share one upload
local function meshKey(kind)
	local plant, change = kind.plant, {}
	for key, value in kind.change or {} do
		table.insert(change, string.format("%s%.3f", key, value))
	end
	table.sort(change)
	return `{VERSION} mesh {plant.type} {plant.vary} {numbers(plant)} {table.concat(change, ",")}`
end

local function sheetKey(plant, t)
	local own = if plant.type == "birch" or plant.type == "palm" or plant.type == "mushroom" then plant.type else ""
	return `{VERSION} sheet {t.group} {t.art} {own} {plant.vary} {plant.light} {plant.dark} {plant.accent} {plant.bark} {plant.tex.leaf or ""},{plant.tex.bark or ""},{plant.tex.blade or ""}`
end

local function rockKey(plant)
	return if plant.tex.rock then `{VERSION} rock {plant.tex.rock}` else `{VERSION} rock {plant.vary} {plant.accent} {plant.bark}`
end

local function owner()
	local group = game.CreatorType == Enum.CreatorType.Group and game.CreatorId > 0
	return if group then `group{game.CreatorId} ` else "", group
end

local function meshNames(t)
	return if t.group == "rock" then { "rock", "turf" } else { "plant" }
end

-- How many meshes and pictures still have to be uploaded
function Kit.missing(kinds, types, uploads)
	local who, seen, count = owner(), {}, 0
	local function need(key)
		if not uploads[who .. key] and not seen[key] then
			seen[key] = true
			count += 1
		end
	end
	for _, kind in kinds do
		local t = types[kind.plant.type]
		for _, name in meshNames(t) do
			need(`{meshKey(kind)} {name}`)
		end
		need(sheetKey(kind.plant, t))
		if t.group == "rock" then
			need(rockKey(kind.plant))
		end
	end
	return count
end

---------------------------------------------------------------- Making meshes and pictures

-- The mesh is centred on its own middle, because a MeshPart sits at the middle of its mesh
local function toMesh(shape, stone)
	local mesh = AssetService:CreateEditableMesh()
	assert(mesh, "Studio has no memory left for new meshes. Restart Studio and try again.")
	local low, high = shape.P[1], shape.P[1]
	for _, p in shape.P do
		low, high = vector.min(low, p), vector.max(high, p)
	end
	local centre = (low + high) / 2
	local V, N, U, C = {}, {}, {}, {}
	for i, p in shape.P do
		local shade = if stone then math.min(1, shape.A[i] * 1.3) else 0.42 + 0.58 * shape.A[i]
		V[i] = mesh:AddVertex(p - centre)
		N[i] = mesh:AddNormal(shape.N[i])
		U[i] = mesh:AddUV(Vector2.new(shape.U[i], shape.V[i]))
		C[i] = mesh:AddColor(Color3.new(shade, shade, shade), 1)
	end
	local T = shape.T
	for i = 1, #T, 3 do
		local a, b, c = T[i], T[i + 1], T[i + 2]
		local face = mesh:AddTriangle(V[a], V[b], V[c])
		mesh:SetFaceNormals(face, { N[a], N[b], N[c] })
		mesh:SetFaceUVs(face, { U[a], U[b], U[c] })
		mesh:SetFaceColors(face, { C[a], C[b], C[c] })
	end
	return mesh, centre
end

local loaded = {}
local function picture(id)
	if not id then
		return nil
	end
	if not loaded[id] then
		local ok, image = pcall(AssetService.CreateEditableImageAsync, AssetService, Content.fromUri(asset(id)))
		if not ok or not image then
			error(`Picture {id} could not be opened. Use the id of an image that you or this group uploaded.`, 0)
		end
		loaded[id] = { w = image.Size.X, h = image.Size.Y, data = image:ReadPixelsBuffer(Vector2.zero, image.Size) }
		image:Destroy()
	end
	return loaded[id]
end

local function toImage(key, paint)
	if not drawn[key] then
		if drawnCount > 60 then -- an evening of trying colours must not fill the memory
			drawn, drawnCount = {}, 0
		end
		local image = AssetService:CreateEditableImage({ Size = Vector2.new(Paint.SIZE, Paint.SIZE) })
		assert(image, "Studio has no memory left for new pictures. Restart Studio and try again.")
		image:WritePixelsBuffer(Vector2.zero, image.Size, paint())
		drawn[key] = image
		drawnCount += 1
	end
	return drawn[key]
end

local function upload(object, assetType, name)
	local options = { Name = name, Description = "Made with Roblox World Studio" }
	local _, group = owner()
	if group then
		options.CreatorId, options.CreatorType = game.CreatorId, Enum.AssetCreatorType.Group
	end
	local problem
	for try = 1, 3 do
		local ok, result, id = pcall(AssetService.CreateAssetAsync, AssetService, object, assetType, options)
		if ok and result == Enum.CreateAssetResult.Success then
			return id
		end
		problem = if ok then result.Name else result
		if ok and result == Enum.CreateAssetResult.PermissionDenied then
			break
		end
		task.wait(try * 2)
	end
	error(`{name} could not be uploaded ({problem}). What did upload is remembered, so trying again carries on from there.`, 0)
end

-- A mesh that was uploaded a moment ago may not be ready yet
local function meshPart(content, fidelity)
	local problem
	for try = 1, 6 do
		local ok, part = pcall(AssetService.CreateMeshPartAsync, AssetService, content, { CollisionFidelity = fidelity })
		if ok then
			return part
		end
		problem = part
		task.wait(try)
	end
	error(`A mesh could not be loaded: {problem}`, 0)
end

--[[
	Makes one part per kind (two for rocks). uploads = { [key] = asset id }, filled in as files are uploaded; remember() saves it.
	Returns { { { part, centre, depth } } } in the order of `kinds`.
]]
function Kit.make(kinds, types, keep, uploads, remember, pause)
	local who, out = owner(), {}
	local function stored(key, assetType, name, make)
		local id = uploads[who .. key]
		if not id then
			id = upload(make(), assetType, name)
			uploads[who .. key] = id
			remember()
		end
		return id
	end
	for k, kind in kinds do
		local function step(part)
			pause((k - 1 + part) / #kinds, kind.name)
		end
		local plant, t = kind.plant, types[kind.plant.type]
		step(0)
		out[k] = {}
		for _, shape in Flora.build(plant, t.size, kind.change, function() step(0.1) end) do
			step(0.3)
			local mesh, centre = toMesh(shape.mesh, shape.stone)
			local fidelity = Enum.CollisionFidelity.Box
			if shape.stone then
				fidelity = if keep then Enum.CollisionFidelity.PreciseConvexDecomposition else Enum.CollisionFidelity.Hull
			end
			local content
			if keep then
				content = Content.fromUri(asset(stored(`{meshKey(kind)} {shape.name}`, Enum.AssetType.Mesh, `World Studio {kind.name}`, function()
					return mesh
				end)))
			else
				content = Content.fromObject(mesh)
			end
			local part = meshPart(content, fidelity)
			step(0.5)
			local key = if shape.stone then rockKey(plant) else sheetKey(plant, t)
			local function image()
				return toImage(key, function()
					local own = { leaf = picture(plant.tex.leaf), bark = picture(plant.tex.bark), blade = picture(plant.tex.blade), rock = picture(plant.tex.rock) }
					local function rest()
						step(0.6)
					end
					return if shape.stone then Paint.rock(plant, own, rest) else Paint.sheet(plant, t, own, rest)
				end)
			end
			local id = if keep then stored(key, Enum.AssetType.Image, `World Studio {kind.name} picture`, image) else nil
			if t.art == "none" then -- no see-through parts, so the cheapest kind of texture will do
				if keep then
					part.TextureID = asset(id)
				else
					part.TextureContent = Content.fromObject(image())
				end
			else
				local look
				if keep then
					look = Instance.new("SurfaceAppearance")
					look.ColorMap = asset(id)
				else
					look = AssetService:CreateSurfaceAppearanceAsync({ ColorMap = Content.fromObject(image()) })
				end
				look.AlphaMode = Enum.AlphaMode.Transparency
				look.Parent = part
			end
			if keep then
				mesh:Destroy()
			end
			part.Name = kind.name
			part.Anchored = true
			part.CanCollide = shape.stone == true
			part.CanTouch = false
			part.CanQuery = shape.stone == true
			part.CastShadow = kind.use == "single"
			part.DoubleSided = not shape.stone
			part.Color = Color3.new(1, 1, 1)
			part.Material = Enum.Material.SmoothPlastic
			table.insert(out[k], { part = part, centre = centre, depth = part.Size.Y + 0.3 })
		end
	end
	return out
end

---------------------------------------------------------------- Putting them in the place

local function folder(name, parent)
	local item = Instance.new("Folder")
	item.Name = name
	item.Parent = parent
	return item
end

-- Removes the plants of one map. Parent = nil instead of Destroy, so that Undo can bring them back.
function Kit.clear(map)
	for _, parent in { workspace, ReplicatedStorage } do
		local root = parent:FindFirstChild(ROOT)
		if root then
			local old = root:FindFirstChild(map)
			if old then
				old.Parent = nil
			end
			local left = false
			for _, child in root:GetChildren() do
				left = left or child:IsA("Folder")
			end
			if not left then
				root.Parent = nil
			end
		end
	end
end

-- The folder in ReplicatedStorage that Grass.luau reads, or nil
function Kit.root()
	return ReplicatedStorage:FindFirstChild(ROOT)
end

function Kit.has(map)
	for _, parent in { workspace, ReplicatedStorage } do
		local root = parent:FindFirstChild(ROOT)
		if root and root:FindFirstChild(map) then
			return true
		end
	end
	return false
end

--[[
	Replaces the plants of one map. Singles go into Workspace; patches go into ReplicatedStorage as text with one part of each
	kind, and a client script shows them. Without `keep`, everything is left out when the place is saved.
]]
function Kit.place(map, project, types, kinds, made, plan, keep, pause)
	Kit.clear(map)
	local roots = {}
	for i, parent in { workspace, ReplicatedStorage } do
		local root = parent:FindFirstChild(ROOT)
		if not root then
			root = folder(ROOT, parent)
			root.Archivable = keep
		elseif keep then
			root.Archivable = true
		end
		roots[i] = root
	end
	local world, store = folder(map, roots[1]), folder(map, roots[2])
	world.Archivable, store.Archivable = keep, keep

	local groups = {}
	for i, q in plan.singles do
		if i % 100 == 0 then
			pause(0.98)
		end
		local kind = kinds[q.kind]
		groups[q.kind] = groups[q.kind] or folder(kind.name, world)
		local t, spot, first = types[kind.plant.type], CFrame.new(q.x, q.y, q.z) * CFrame.Angles(0, q.turn, 0), nil
		for _, item in made[q.kind] do
			local part = item.part:Clone()
			part.Size *= q.scale
			part.CFrame = spot * CFrame.new(item.centre * q.scale)
			part.Parent = first or groups[q.kind]
			first = first or part
		end
		if t.group == "tree" then -- players bump into the trunk, not the leaves
			local tall = t.size.height * kind.plant.height * q.scale
			local trunk = Instance.new("Part")
			trunk.Name = "Trunk"
			trunk.Anchored, trunk.CanTouch, trunk.CastShadow = true, false, false
			trunk.Transparency = 1
			trunk.Size = Vector3.new(tall * 0.06, tall * 0.5, tall * 0.06)
			trunk.CFrame = spot * CFrame.new(0, tall * 0.25, 0)
			trunk.Parent = first
		end
	end

	local holder = folder("Kinds", store)
	for k, kind in kinds do
		if kind.use ~= "single" then
			local item = made[k][1]
			local part = item.part:Clone()
			part.Name = tostring(k)
			part:SetAttribute("Center", item.centre)
			part:SetAttribute("Depth", item.depth)
			part.Parent = holder
		end
	end
	local tiles = folder("Tiles", store)
	for i, tile in plan.tiles do
		local item = Instance.new("StringValue")
		item.Name = tostring(i)
		item.Value = tile.data
		item:SetAttribute("Count", tile.count)
		item:SetAttribute("At", Vector3.new(tile.x, tile.y, tile.z))
		item:SetAttribute("High", tile.high)
		item.Parent = tiles
	end
	for _, name in { "Grass", "Run" } do
		local old = roots[2]:FindFirstChild(name)
		if old then
			old.Parent = nil
		end
		local copy = script.Parent:FindFirstChild(name):Clone()
		if name == "Run" then
			copy.Enabled = true
		end
		copy.Parent = roots[2]
	end
	Kit.tune(project)
end

function Kit.tune(project)
	local root = Kit.root()
	if root then
		root:SetAttribute("Reach", project.reach)
		root:SetAttribute("Wind", project.wind)
	end
end

---------------------------------------------------------------- Ground pictures

-- Gives each ground material its picture, or takes it away again. materials = the seven materials of the biome.
function Kit.ground(skins, materials)
	local done = {}
	for i, material in materials do
		if done[material] then
			continue
		end
		local skin, name = nil, `World Studio {material.Name}`
		for j, other in materials do
			skin = skin or (other == material and skins[j] or nil)
		end
		done[material] = true
		local variant = MaterialService:FindFirstChild(name)
		if skin then
			variant = variant or Instance.new("MaterialVariant")
			variant.Name = name
			variant.BaseMaterial = material
			variant.ColorMap = asset(skin.id)
			variant.StudsPerTile = skin.size
			variant.Parent = MaterialService
			MaterialService:SetBaseMaterialOverride(material, name)
		elseif variant then
			MaterialService:SetBaseMaterialOverride(material, "")
			variant.Parent = nil
		end
	end
end

return Kit
