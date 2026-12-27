--[[
	Turns meshes and boxes into Roblox parts, and puts them in the place.
	Studio shows a mesh made by code straight away, but does not save it with the place. So a town is a preview first, which is never saved;
	`keep` uploads each mesh and the picture once and uses the uploaded ones.
]]
local AssetService = game:GetService("AssetService")
local Surface = require(script.Parent.Surface)
local Build = {}
local VERSION = 1 -- raise this when pictures change, so that the old upload is not used again

local function asset(id)
	return `rbxassetid://{id}`
end
local function owner()
	local group = game.CreatorType == Enum.CreatorType.Group and game.CreatorId > 0
	return if group then `group{game.CreatorId} ` else "", group
end

-- textures: { [surface] = image id }
function Build.pictureKey(textures: any, roof: string): string
	local ids = {}
	for name, id in textures do
		table.insert(ids, `{name} {id}`)
	end
	table.sort(ids)
	return `{VERSION} town {roof} {table.concat(ids, ",")}`
end

-- How many files still have to be uploaded
function Build.missing(keys: { string }, uploads: any): number
	local who, seen, count = owner(), {}, 0
	for _, key in keys do
		if not uploads[who .. key] and not seen[key] then
			seen[key] = true
			count += 1
		end
	end
	return count
end

local function toMesh(chunk, pause)
	local mesh = AssetService:CreateEditableMesh()
	assert(mesh, "Studio has no memory left for new meshes. Restart Studio and try again.")
	local low, high = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	for _, c in chunk.corners do
		for k = 1, 3 do
			low[k], high[k] = math.min(low[k], c[k]), math.max(high[k], c[k])
		end
	end
	local x, y, z = (low[1] + high[1]) / 2, (low[2] + high[2]) / 2, (low[3] + high[3]) / 2 -- a MeshPart sits at the middle of its mesh
	local V, A, U, C = {}, {}, {}, {}
	for i, c in chunk.corners do
		if i % 500 == 0 then
			pause()
		end
		V[i] = mesh:AddVertex(Vector3.new(c[1] - x, c[2] - y, c[3] - z))
		A[i] = mesh:AddNormal(Vector3.new(c[4], c[5], c[6]))
		U[i] = mesh:AddUV(Vector2.new(c[7], c[8]))
		C[i] = mesh:AddColor(Color3.new(c[9], c[10], c[11]), 1)
	end
	local T = chunk.tris
	for i = 1, #T, 3 do
		if i % 1500 == 1 then
			pause()
		end
		local a, b, c = T[i], T[i + 1], T[i + 2]
		local face = mesh:AddTriangle(V[a], V[b], V[c])
		mesh:SetFaceNormals(face, { A[a], A[b], A[c] })
		mesh:SetFaceUVs(face, { U[a], U[b], U[c] })
		mesh:SetFaceColors(face, { C[a], C[b], C[c] })
	end
	return mesh, Vector3.new(x, y, z)
end

-- A picture of yours, by its Roblox id
local loaded = {}
local function own(id)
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

local pictures
local painted = {}
function Build.picture(textures: any, roof: string)
	local key = Build.pictureKey(textures, roof)
	if not painted[key] then
		if not pictures then
			local data = require(script.Parent.Pictures)
			pictures = Surface.unpack(table.concat(data.text), data.list)
		end
		local mine = {}
		for name, id in textures do
			mine[name] = own(id)
		end
		local pixels = Surface.paint(pictures, mine, roof)
		local image = AssetService:CreateEditableImage({ Size = Vector2.new(Surface.SIZE, Surface.SIZE) })
		assert(image, "Studio has no memory left for new pictures. Restart Studio and try again.")
		image:WritePixelsBuffer(Vector2.zero, image.Size, pixels)
		painted[key] = image
	end
	return painted[key]
end

local function upload(object, assetType, name)
	local options = { Name = name, Description = "Made with Roblox Town Studio" }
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
local function meshPart(content)
	local problem
	for try = 1, 6 do
		local ok, part = pcall(AssetService.CreateMeshPartAsync, AssetService, content, { CollisionFidelity = Enum.CollisionFidelity.Box })
		if ok then
			return part
		end
		problem = part
		task.wait(try)
	end
	error(`A mesh could not be loaded: {problem}`, 0)
end

local function plain(class, name, parent)
	local item = Instance.new(class)
	item.Name = name
	item.Parent = parent
	return item
end
local function hidden(name, size, frame, parent)
	local part = Instance.new("Part")
	part.Name, part.Size, part.CFrame = name, size, frame
	part.Anchored, part.Transparency, part.CanTouch, part.CastShadow = true, 1, false, false
	part.Parent = parent
	return part
end

--[[
	Makes one building, or everything between the buildings, as a Model that is not in the place yet.
	piece = { name, id, key, chunks, boxes, lamps, smoke, spots = { { name, x, y, z, turn } } }; at = where the middle of the town is.
	look = { textures, roof }; uploads = { [key] = asset id }, filled in as files are uploaded, and remember() saves it.
]]
function Build.make(piece: any, at: Vector3, look: any, keep: boolean, uploads: any, remember: () -> (), pause: () -> ()): Model
	local who = owner()
	local function stored(key, assetType, name, make)
		local id = uploads[who .. key]
		if not id then
			local object, used = make()
			id = upload(object, assetType, name)
			uploads[who .. key] = id
			remember()
			if used then
				used()
			end
		end
		return asset(id)
	end
	local model = Instance.new("Model")
	model.Name = piece.name
	model:SetAttribute("Building", piece.id)
	model:SetAttribute("Key", piece.key)
	model:SetAttribute("Kept", keep)
	model.Archivable = keep
	for _, chunk in piece.chunks do
		pause()
		local content
		if keep then
			content = Content.fromUri(stored(chunk.key, Enum.AssetType.Mesh, `Town Studio {piece.name}`, function()
				local mesh = toMesh(chunk, pause)
				return mesh, function()
					mesh:Destroy()
				end
			end))
		else
			content = Content.fromObject((toMesh(chunk, pause)))
		end
		local low, high = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
		for _, c in chunk.corners do
			for k = 1, 3 do
				low[k], high[k] = math.min(low[k], c[k]), math.max(high[k], c[k])
			end
		end
		local part = meshPart(content)
		part.Name = if chunk.glow then "Glow" else "Look"
		part.CFrame = CFrame.new(at.X + (low[1] + high[1]) / 2, at.Y + (low[2] + high[2]) / 2, at.Z + (low[3] + high[3]) / 2)
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.DoubleSided = true, false, false, false, true -- rays and cameras meet the hidden walls instead
		part.Color = Color3.new(1, 1, 1)
		if chunk.glow then
			part.Material, part.CastShadow = Enum.Material.Neon, false
		else
			part.Material = Enum.Material.SmoothPlastic
			if keep then
				part.TextureID = stored(Build.pictureKey(look.textures, look.roof), Enum.AssetType.Image, "Town Studio picture", function()
					return Build.picture(look.textures, look.roof)
				end)
			else
				part.TextureContent = Content.fromObject(Build.picture(look.textures, look.roof))
			end
		end
		part.Parent = model
	end
	local walls = plain("Folder", "Walls", model)
	for i, b in piece.boxes do
		if i % 100 == 0 then
			pause()
		end
		local frame = CFrame.fromMatrix(at + Vector3.new(b.x, b.y, b.z), Vector3.new(b.r[1], b.r[2], b.r[3]), Vector3.new(b.u[1], b.u[2], b.u[3]))
		local part = hidden("Wall", Vector3.new(b.w, b.h, b.d), frame, walls)
		if b.round then
			part.Shape = Enum.PartType.Cylinder
		end
	end
	if #piece.lamps + #piece.smoke > 0 then
		local holder = hidden("Lamps", Vector3.one, CFrame.new(at), model)
		holder.CanCollide, holder.CanQuery = false, false
		for _, l in piece.lamps do
			local spot = plain("Attachment", "Lamp", holder)
			spot.Position = Vector3.new(l.p[1], l.p[2], l.p[3])
			local light = Instance.new("PointLight")
			light.Color = Color3.new(math.min(1, l.col[1]), math.min(1, l.col[2]), math.min(1, l.col[3]))
			light.Range, light.Brightness = math.min(40, 17 * math.sqrt(l.power)), math.min(3, l.power)
			light.Parent = spot
		end
		for _, p in piece.smoke do
			local spot = plain("Attachment", "Chimney", holder)
			spot.Position = Vector3.new(p[1], p[2], p[3])
			local smoke = Instance.new("Smoke")
			smoke.Opacity, smoke.RiseVelocity, smoke.Size = 0.08, 3, 1
			smoke.Parent = spot
		end
	end
	for _, s in piece.spots do
		local part = hidden(s.name, Vector3.new(4, 0.2, 4), CFrame.new(at + Vector3.new(s.x, s.y + 0.1, s.z)) * CFrame.Angles(0, s.turn, 0), model)
		part.CanCollide, part.CanQuery = false, false
		part:SetAttribute("Spot", true)
	end
	return model
end

return Build
