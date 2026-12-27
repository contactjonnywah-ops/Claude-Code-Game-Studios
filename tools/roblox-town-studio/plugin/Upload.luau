-- Meshes made by code, and uploading them once. Shared by Town Studio and Townsfolk Studio.
local AssetService = game:GetService("AssetService")
local Upload = {}

function Upload.asset(id)
	return `rbxassetid://{id}`
end
local function owner()
	local group = game.CreatorType == Enum.CreatorType.Group and game.CreatorId > 0
	return if group then `group{game.CreatorId} ` else "", group
end

-- How many files still have to be uploaded
function Upload.missing(keys: { string }, uploads: any): number
	local who, seen, count = owner(), {}, 0
	for _, key in keys do
		if not uploads[who .. key] and not seen[key] then
			seen[key] = true
			count += 1
		end
	end
	return count
end

function Upload.toMesh(chunk, pause)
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

local function upload(object, assetType, name, about)
	local options = { Name = name, Description = about }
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
function Upload.meshPart(content, shape: any)
	local problem
	for try = 1, 6 do
		local ok, part = pcall(AssetService.CreateMeshPartAsync, AssetService, content, { CollisionFidelity = shape or Enum.CollisionFidelity.Box })
		if ok then
			return part
		end
		problem = part
		task.wait(try)
	end
	error(`A mesh could not be loaded: {problem}`, 0)
end

-- A finished mesh that nobody changes any more takes less of a device's memory
function Upload.freeze(mesh)
	local content = Content.fromObject(mesh)
	local ok, result, solid = pcall(AssetService.CreateDataModelContentAsync, AssetService, content)
	if ok and result == Enum.CreateContentResult.Success then
		mesh:Destroy()
		return solid
	end
	return content
end

-- The id of an upload, made the first time it is asked for. make() returns the mesh or picture, and what to do with it afterwards.
function Upload.stored(uploads: any, remember: () -> (), key: string, assetType: any, name: string, about: string, make: () -> (any, (() -> ())?)): string
	key = owner() .. key
	if not uploads[key] then
		local object, used = make()
		uploads[key] = upload(object, assetType, name, about)
		remember()
		if used then
			used()
		end
	end
	return Upload.asset(uploads[key])
end

return Upload
