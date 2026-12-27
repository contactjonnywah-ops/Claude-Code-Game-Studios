--[[
	Your own models in place of the drawn placeholders. They are kept in ServerStorage.FurnitureModels, so they are saved with the place.
	A model's name there is its key: "shelf" for every tall shelf, or "shelf:book" for the one with books, which wins.
	Each stands on its pivot and its front looks to the pivot's -z. Attributes: Fit (as big as the placeholder allows), Size, Triangles.
]]
local AssetService, ServerStorage = game:GetService("AssetService"), game:GetService("ServerStorage")
local Pieces, Meshes = require(script.Parent.Pieces), require(script.Parent.Core.Meshes)
local Models = {}
Models.HOME = "FurnitureModels"
local current: { [string]: Model } = {}

-- Models to use from now on, by key; Pieces then knows how big they are
function Models.use(models: { [string]: Model })
	current = models
	table.clear(Pieces.own)
	for key, model in models do
		local size = model:GetAttribute("Size")
		if size then
			Pieces.own[key] = { w = size.X, d = size.Z, h = size.Y }
		end
	end
end
function Models.read()
	local models, folder = {}, ServerStorage:FindFirstChild(Models.HOME)
	for _, model in if folder then folder:GetChildren() else {} do
		if model:IsA("Model") and Pieces.get(model.Name) then
			models[model.Name] = model
		end
	end
	Models.use(models)
	return table.clone(models)
end
function Models.of(id: string): Model?
	return current[id] or current[string.match(id, "^%a+") :: string]
end

local function solids(root: Instance): { any }
	local list = {}
	for _, item in root:GetDescendants() do
		if item:IsA("BasePart") then
			table.insert(list, item)
		end
	end
	return list
end
-- Sizes it and writes down how big it is
local function measure(model: Model, key: string)
	local p = Pieces.placeholder(key)
	model:ScaleTo(1)
	local size = Meshes.box(solids(model), model:GetPivot().Rotation)
	if model:GetAttribute("Fit") then
		local k = p.w / math.max(size.X, 0.01)
		if p.place ~= "rug" then -- it lies flat, however thick
			k = math.min(k, p.h / math.max(size.Y, 0.01))
		end
		if p.place ~= "hang" then -- it may stand out from the wall
			k = math.min(k, p.d / math.max(size.Z, 0.01))
		end
		model:ScaleTo(k)
		size *= k
	end
	model:SetAttribute("Size", size)
end

local function triangles(list: { any }): number? -- nil if Studio won't say
	local sum, known = 0, {}
	for _, part in list do
		if part:IsA("MeshPart") then
			local id = part.MeshId
			if not known[id] then
				local ok, mesh = pcall(AssetService.CreateEditableMeshAsync, AssetService, part.MeshContent)
				if not ok or not mesh then
					return nil
				end
				known[id] = #mesh:GetFaces()
				mesh:Destroy()
			end
			sum += known[id]
		else
			sum += 12
		end
	end
	return sum
end

-- Prepares a copy of item for a key. Returns it, not in the place yet, or nil and why; and how many scripts were left out.
function Models.prepare(item: Instance, key: string): (Model?, string?, number?)
	local copy = item:Clone()
	if not copy then
		return nil, `{item.Name} can't be copied. Is its Archivable switched off?`
	end
	local model, scripts = Instance.new("Model"), 0 -- a new Model, so that it counts as unscaled
	copy.Parent = model
	for _, inside in model:GetDescendants() do
		if inside:IsA("LuaSourceContainer") then
			scripts += 1
			inside.Parent = nil
		end
	end
	local list = solids(model)
	if #list == 0 then
		return nil, `There are no parts or meshes in {item.Name}.`
	end
	local walk = Pieces.placeholder(key).walk
	for _, part in list do
		part.Anchored, part.CanTouch, part.CanQuery = true, false, true
		part.CanCollide = part.CanCollide and not walk
	end
	-- Import 3D brings models in with their front to +z, so half a turn
	local _, foot = Meshes.box(list, if item:IsA("PVInstance") then CFrame.Angles(0, select(2, item:GetPivot():ToOrientation()) + math.pi, 0) else CFrame.Angles(0, math.pi, 0))
	model.Name, model.WorldPivot = key, foot
	model:SetAttribute("Fit", true)
	model:SetAttribute("Triangles", triangles(list))
	measure(model, key)
	return model, nil, scripts
end
function Models.turned(model: Model): Model
	local new = model:Clone()
	new.WorldPivot = model:GetPivot() * CFrame.Angles(0, math.pi / 2, 0)
	measure(new, new.Name)
	return new
end
function Models.sized(model: Model, fit: boolean): Model
	local new = model:Clone()
	new:SetAttribute("Fit", fit)
	measure(new, new.Name)
	return new
end

-- Which keys these items are named after: "Tall shelf", "shelf", "Tall shelf books", "shelf_book"... Returns { [key]: item } and the names that fit nothing
function Models.match(items: { Instance }): ({ [string]: Instance }, { string })
	local function plain(text)
		return (string.gsub(string.lower(text), "[^%a]", ""))
	end
	local names = {}
	for name, p in Pieces.P do
		names[plain(name)], names[plain(p.name)] = name, name
		for _, g in Pieces.goodsFor(name) do
			names[plain(name .. g[1])], names[plain(p.name .. g[2])] = `{name}:{g[1]}`, `{name}:{g[1]}`
		end
	end
	local found, lost = {}, {}
	for _, item in items do
		local key = names[plain(item.Name)]
		if key then
			found[key] = item
		else
			table.insert(lost, item.Name)
		end
	end
	return found, lost
end

return Models
