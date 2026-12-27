--[[
	Turns meshes and boxes into Roblox parts, and puts them in the place.
	Studio shows a mesh made by code straight away, but does not save it with the place. So a town is a preview first, which is never saved;
	`keep` uploads each mesh and the picture once and uses the uploaded ones.
]]
local AssetService = game:GetService("AssetService")
local Surface, Upload = require(script.Parent.Surface), require(script.Parent.Upload)
local asset, toMesh, meshPart = Upload.asset, Upload.toMesh, Upload.meshPart
local Build = {}
Build.TOOL = "Town Studio"
local VERSION = 1 -- raise this when pictures change, so that the old upload is not used again

-- textures: { [surface] = image id }
function Build.pictureKey(textures: any, roof: string): string
	local ids = {}
	for name, id in textures do
		table.insert(ids, `{name} {id}`)
	end
	table.sort(ids)
	return `{VERSION} town {roof} {table.concat(ids, ",")}`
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

local function plain(class, name, parent)
	local item = Instance.new(class)
	item.Name = name
	item.Parent = parent
	return item
end
local function hidden(name, size, frame, parent, class)
	local part = Instance.new(class or "Part")
	part.Name, part.Size, part.CFrame = name, size, frame
	part.Anchored, part.Transparency, part.CanTouch, part.CastShadow = true, 1, false, false
	part.Parent = parent
	return part
end

--[[
	Makes one building, or everything between the buildings, as a Model that is not in the place yet. Shared with Build Studio, which adds the leaves.
	piece = { name, id, key, chunks, boxes, lamps, smoke, spots = { { name, x, y, z, turn } }, leaves = { { x, z, turn, chunks, class, open, y } } }; at = where the middle of the town is.
	look = { textures, roof, freeze = what turns a finished mesh into content, if not as it is }; uploads = { [key] = asset id }, filled in as files are uploaded, and remember() saves it.
]]
function Build.make(piece: any, at: Vector3, look: any, keep: boolean, uploads: any, remember: () -> (), pause: () -> ()): Model
	local function stored(key, assetType, name, make)
		return Upload.stored(uploads, remember, key, assetType, name, `Made with Roblox {Build.TOOL}`, make)
	end
	local model = Instance.new("Model")
	model.Name = piece.name
	model:SetAttribute("Building", piece.id)
	model:SetAttribute("Key", piece.key)
	model:SetAttribute("Kept", keep)
	model.Archivable = keep
	local function show(chunk, into)
		pause()
		local content
		if keep then
			content = Content.fromUri(stored(chunk.key, Enum.AssetType.Mesh, `{Build.TOOL} {piece.name}`, function()
				local mesh = toMesh(chunk, pause)
				return mesh, function()
					mesh:Destroy()
				end
			end))
		else
			local mesh = toMesh(chunk, pause)
			content = if look.freeze then look.freeze(mesh) else Content.fromObject(mesh)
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
		if chunk.glass then
			part.Name, part.Material, part.Transparency, part.CastShadow = "Glass", Enum.Material.Glass, 0.65, false
		elseif chunk.glow then
			part.Material, part.CastShadow = Enum.Material.Neon, false
		else
			part.Material = Enum.Material.SmoothPlastic
			if keep then
				part.TextureID = stored(Build.pictureKey(look.textures, look.roof), Enum.AssetType.Image, `{Build.TOOL} picture`, function()
					return Build.picture(look.textures, look.roof)
				end)
			else
				part.TextureContent = Content.fromObject(Build.picture(look.textures, look.roof))
			end
		end
		part.Parent = into
		return part
	end
	for _, chunk in piece.chunks do
		show(chunk, model)
	end
	for _, leaf in piece.leaves or {} do -- turns about its hinge
		local holder = plain("Model", leaf.class, model)
		holder:SetAttribute("Turn", leaf.turn)
		holder:SetAttribute("Open", leaf.open or nil)
		local hinge = hidden("Hinge", Vector3.new(0.2, 0.2, 0.2), CFrame.new(at.X + leaf.x, at.Y + leaf.y, at.Z + leaf.z), holder)
		hinge.CanCollide, hinge.CanQuery = false, false
		holder.PrimaryPart = hinge
		for _, chunk in leaf.chunks do
			show(chunk, holder)
		end
		if leaf.open then
			holder:PivotTo(hinge.CFrame * CFrame.Angles(0, leaf.turn, 0))
		end
	end
	local walls = plain("Folder", "Walls", model)
	for i, b in piece.boxes do
		if i % 100 == 0 then
			pause()
		end
		local frame = CFrame.fromMatrix(at + Vector3.new(b.x, b.y, b.z), Vector3.new(b.r[1], b.r[2], b.r[3]), Vector3.new(b.u[1], b.u[2], b.u[3]))
		local part = hidden("Wall", Vector3.new(b.w, b.h, b.d), frame, walls, if b.wedge then "WedgePart" else nil)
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
