-- Models and their meshes: what is in them, how big they are, and setting them up like the finished ones.
local Meshes = {}

-- Set the way most finished models of the same kind have them
local SHARED = { "Material", "MaterialVariant", "CanCollide", "CanTouch", "CanQuery", "CastShadow", "CollisionFidelity", "RenderFidelity", "DoubleSided", "Massless", "Reflectance" }

function Meshes.list(root: Instance): { MeshPart }
	local list = if root:IsA("MeshPart") then { root } else {}
	for _, item in root:GetDescendants() do
		if item:IsA("MeshPart") then
			table.insert(list, item)
		end
	end
	return list :: any
end

-- The box around parts, along the axes of `turn`: its size, and the middle of its underside facing the way `turn` looks
function Meshes.box(parts: { any }, turn: CFrame): (Vector3, CFrame)
	local low, high = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	local back = turn:Inverse()
	for _, part in parts do
		local c, s = back * part.CFrame, part.Size / 2
		local r, u, l = c.RightVector, c.UpVector, c.LookVector
		local half = Vector3.new(math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z, math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z, math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z)
		local a, b = c.Position - half, c.Position + half
		low = Vector3.new(math.min(low.X, a.X), math.min(low.Y, a.Y), math.min(low.Z, a.Z))
		high = Vector3.new(math.max(high.X, b.X), math.max(high.Y, b.Y), math.max(high.Z, b.Z))
	end
	return high - low, turn * CFrame.new((low.X + high.X) / 2, low.Y, (low.Z + high.Z) / 2)
end

-- A mesh's picture, wherever the importer put it
function Meshes.picture(mesh: any): string
	local coat = mesh:FindFirstChildOfClass("SurfaceAppearance")
	return if coat and coat.ColorMap ~= "" then coat.ColorMap else mesh.TextureID
end

-- What most finished models of this kind have for a property, or nil if there are none
local function usual(examples: { any }, property: string): any
	local votes, best = {}, nil
	for _, mesh in examples do
		local value = mesh[property]
		votes[value] = (votes[value] or 0) + 1
		if best == nil or votes[value] > votes[best] then
			best = value
		end
	end
	return best
end

-- Its picture in TextureID, nothing inside it but bones, and set up like the examples
function Meshes.tidy(part: any, examples: { any })
	local paint = Meshes.picture(part)
	for _, inside in part:GetChildren() do
		if not inside:IsA("Bone") then
			inside:Destroy()
		end
	end
	part.TextureID = paint
	for _, property in SHARED do
		local value = usual(examples, property)
		if value ~= nil then
			part[property] = value
		end
	end
end

return Meshes
