-- The rock in the place while it is designed: its code, its pictures and its meshes, as a preview or uploaded.
local AssetService = game:GetService("AssetService")
local PLUGIN = script.Parent
local Shapes, Surface, Upload, Code, Paint = require(PLUGIN.Shapes), require(PLUGIN.Surface), require(PLUGIN.Upload), require(PLUGIN.Code), require(PLUGIN.Paint)
local S, L = Shapes.S, Shapes.L
local Rock = { S = S, L = L, DRAFT = 512 } -- DRAFT: how wide the picture of a preview is
local VERSION = 1 -- raise this when the same design is drawn differently, so that old uploads are not used again
local ABOUT = "Made with Roblox Rock Studio"
local START = "ROCK1:"

function Rock.code(d: any): string -- the same text as in the browser version
	return Code.write(START, d)
end
-- The design in a code, or nil if it isn't one
function Rock.read(code: string): any
	local o = Code.read(START, code)
	return if o and S.ROCKS[o.kind] then Shapes.clean(o) else nil
end

---------------------------------------------------------------- What is uploaded, under which name it is remembered

local function key(d, what: string): string
	local out = { d.kind, d.seed, d.body, d.ores }
	for _, e in L.entries(S.SLIDERS) do
		if e[2][6] ~= "break" then
			table.insert(out, `{e[1]}={math.round(d[e[1]] * 1000)}`)
		end
	end
	for _, e in L.entries(S.COLOURS) do
		if e[1] ~= "inside" then -- that only shows on broken pieces
			table.insert(out, d[e[1]])
		end
	end
	return `{VERSION}.{Shapes.VERSION} rock {what} {Code.mark(table.concat(out, " "))}`
end
local function clear(d): boolean -- has it anything that light goes through
	return d.body == "drop" or d.ores == "drops" and d.amount > 0
end
local function glows(d): boolean
	return d.glow > 0.02
end
-- How many files these rocks still need
function Rock.missing(designs: { any }, uploads: any): number
	local list = {}
	for _, d in designs do
		table.insert(list, key(d, "mesh"))
		table.insert(list, key(d, "colour"))
		table.insert(list, key(d, "rough"))
		if clear(d) then
			table.insert(list, key(d, "glass"))
		end
		if glows(d) then
			table.insert(list, key(d, "glow"))
		end
	end
	return Upload.missing(list, uploads)
end

---------------------------------------------------------------- Pictures

local open = {} -- the packed stone pictures that were needed so far
local function squares(kind: string): any
	if not open[kind] then
		local data = require(PLUGIN.Pictures[kind]) :: any
		open[kind] = Surface.unpack(data.text, data.list)
	end
	return open[kind]
end
local function image(pixels: buffer, size: number)
	local new = AssetService:CreateEditableImage({ Size = Vector2.new(size, size) })
	assert(new, "Studio has no memory left for new pictures. Restart Studio and try again.")
	new:WritePixelsBuffer(Vector2.zero, new.Size, pixels)
	return new
end
local function painted(g, size, pause)
	local colour, rough, glow = Paint.rock(g, squares(S.ROCKS[g.d.kind].skin), size, pause)
	return { colour = image(colour, size), rough = image(rough, size // 2), glow = if glow and glows(g.d) then image(glow, size // 2) else nil }
end
local function skinOf(g, store, pause): SurfaceAppearance
	local d, set, skin = g.d, nil, nil
	if store then
		local function stored(what)
			return Upload.stored(store.uploads, store.remember, key(store.design, what), Enum.AssetType.Image, `Rock Studio {S.ROCKS[d.kind].name} {what}`, ABOUT, function()
				set = set or painted(g, Shapes.SIZE, pause)
				return set[what]
			end)
		end
		skin = Instance.new("SurfaceAppearance")
		skin.ColorMap, skin.RoughnessMap = stored("colour"), stored("rough")
		if glows(d) then
			skin.EmissiveMaskContent = Content.fromUri(stored("glow"))
		end
	else
		set = painted(g, Rock.DRAFT, pause)
		skin = AssetService:CreateSurfaceAppearanceAsync({ ColorMap = Content.fromObject(set.colour), RoughnessMap = Content.fromObject(set.rough), EmissiveMask = if set.glow then Content.fromObject(set.glow) else nil })
	end
	skin.EmissiveStrength = 1
	return skin
end

---------------------------------------------------------------- The rock

-- Makes the rock with its foot at `frame`. store: nil for a preview, or { uploads, remember }. Returns the model, and what it was grown from.
function Rock.make(d: any, frame: CFrame, store: any, pause: () -> ()): (Model, any)
	local model, g = Instance.new("Model"), Shapes.grow(d)
	local kept, about = store ~= nil, S.ROCKS[d.kind]
	model.Name = about.name
	store = if store then { uploads = store.uploads, remember = store.remember, design = d } else nil
	local stone, glass = Shapes.whole(g)
	local function part(name, sheet, what)
		local content
		if store then
			content = Content.fromUri(Upload.stored(store.uploads, store.remember, key(d, what), Enum.AssetType.Mesh, `Rock Studio {about.name} {what}`, ABOUT, function()
				local mesh = Upload.toMesh(sheet, pause)
				return mesh, function()
					mesh:Destroy()
				end
			end))
		else
			content = Content.fromObject((Upload.toMesh(sheet, pause)))
		end
		local new, middle = Upload.meshPart(content, Enum.CollisionFidelity.Hull), Shapes.box(sheet)
		new.Name, new.CFrame, new.Anchored = name, frame * CFrame.new(middle), true
		new.CanCollide, new.CanQuery, new.CanTouch = kept, kept, false
		return new
	end
	local body = part("Mesh", stone, "mesh") -- the game looks for a part with this name
	body.Material, body.Color = Enum.Material.SmoothPlastic, Color3.fromHex(d.dark):Lerp(Color3.fromHex(d.light), 0.6)
	skinOf(g, store, pause).Parent = body
	body.Parent, model.PrimaryPart = model, body
	if about.find or d.glow >= 0.6 then
		local shine = Instance.new("PointLight")
		shine.Color, shine.Range, shine.Brightness, shine.Shadows, shine.Parent = Color3.fromHex(d.ore), math.clamp(d.width * 2.5, 8, 24), 0.3 + 0.7 * d.glow, false, body
	end
	if glass then
		local resin = part("Glass", glass, "glass")
		resin.Material, resin.Color, resin.Transparency, resin.CastShadow = Enum.Material.Glass, Color3.fromHex(d.ore), if d.body == "drop" then 0.35 else 0.2, false
		resin.CanCollide = kept and d.body == "drop"
		resin.Parent = model
	end
	model.WorldPivot = frame
	model:SetAttribute("Trunk", d.width * 0.35) -- how far from its middle its foot reaches, for the brush
	model:SetAttribute("Triangles", #stone.tris // 3 + if glass then #glass.tris // 3 else 0)
	model:SetAttribute("RockCode", Rock.code(d))
	model:SetAttribute("Kept", kept)
	model.Archivable = kept
	return model, g
end

-- The design of a rock in the place, or of what is inside one
function Rock.of(item: Instance?): (Model?, any)
	while item and item ~= workspace do
		local code = item:IsA("Model") and item:GetAttribute("RockCode")
		if type(code) == "string" then
			return item :: Model, Rock.read(code)
		end
		item = item.Parent
	end
	return nil, nil
end

return Rock
