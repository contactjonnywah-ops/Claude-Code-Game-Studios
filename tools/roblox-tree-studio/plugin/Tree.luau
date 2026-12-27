-- The tree in the place while it is designed: its code, its pictures and its two meshes, as a preview or uploaded.
local AssetService = game:GetService("AssetService")
local HttpService = game:GetService("HttpService")
local PLUGIN = script.Parent
local Shapes, Surface, Upload = require(PLUGIN.Shapes), require(PLUGIN.Surface), require(PLUGIN.Upload)
local S, L = Shapes.S, Shapes.L
local Tree = { S = S, L = L }
local VERSION = 1 -- raise this when the same design is drawn differently, so that old uploads are not used again
local ABOUT = "Made with Roblox Tree Studio"
local WORDS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

---------------------------------------------------------------- Codes: the same text as in the browser version

function Tree.code(d: any): string
	local text, out = HttpService:JSONEncode(d), {}
	for i = 1, #text, 3 do
		local a, b, c = string.byte(text, i, i + 2)
		local v = a * 65536 + (b or 0) * 256 + (c or 0)
		for k = 0, 3 do
			local at = v // 64 ^ (3 - k) % 64 + 1
			table.insert(out, if k == 2 and not b or k == 3 and not c then "=" else string.sub(WORDS, at, at))
		end
	end
	return "TREE1:" .. table.concat(out)
end
-- The design in a code, or nil if it isn't one
function Tree.read(code: string): any
	local text = string.match(code, "^%s*TREE1:([%w%+/]+)=*%s*$")
	if not text or #text > 8000 then
		return nil
	end
	local out, v, n = {}, 0, 0
	for i = 1, #text do
		v, n = v * 64 + (string.find(WORDS, string.sub(text, i, i), 1, true) :: number) - 1, n + 1
		if n == 4 then
			table.insert(out, string.char(v // 65536, v // 256 % 256, v % 256))
			v, n = 0, 0
		end
	end
	if n > 1 then
		v *= 64 ^ (4 - n)
		table.insert(out, string.sub(string.char(v // 65536, v // 256 % 256, v % 256), 1, n - 1))
	end
	local ok, o = pcall(HttpService.JSONDecode, HttpService, table.concat(out))
	return if ok and type(o) == "table" and S.WOODS[o.wood] then Shapes.clean(o) else nil
end

---------------------------------------------------------------- Variations

-- From where to where a slider goes when it may vary by `much`: 1 is half its whole length to each side
function Tree.range(d: any, key: string, much: number): (number, number)
	local s = S.SLIDERS[key]
	local reach = much * (s[3] - s[2]) / 2
	return math.clamp(d[key] - reach, s[2], s[3]), math.clamp(d[key] + reach, s[2], s[3])
end
-- Another tree of the same kind. much: how much each slider and colour may vary, 0 to 1
function Tree.vary(d: any, much: any): any
	local out = table.clone(d)
	out.seed = math.random(1, 99999)
	for key, s in S.SLIDERS do
		if (much[key] or 0) > 0 then
			local low, high = Tree.range(d, key, much[key])
			out[key] = math.clamp(s[2] + math.round((low + math.random() * (high - low) - s[2]) / s[4]) * s[4], s[2], s[3])
		end
	end
	for key in S.COLOURS do
		local m = much[key] or 0
		if m > 0 then
			local h, s, v = Color3.fromHex(d[key]):ToHSV()
			local function by(reach)
				return (math.random() * 2 - 1) * reach * m
			end
			out[key] = "#" .. string.lower(Color3.fromHSV((h + by(0.12)) % 1, math.clamp(s + by(0.3), 0, 1), math.clamp(v + by(0.3), 0.05, 1)):ToHex())
		end
	end
	return out
end

---------------------------------------------------------------- Pictures

local function light(hex: string): Vector3 -- mixed as light, like the browser does
	local c = Color3.fromHex(hex)
	return Vector3.new(c.R * c.R, c.G * c.G, c.B * c.B)
end
local BLACK, WHITE = Vector3.zero, Vector3.one
-- The leaves: "own" colours, "pale" for a zone that colours them, or "snow"
local function leafPaint(d, look)
	local bright, dark, glow = light(d.light), light(d.dark), S.WOODS[d.wood].glow
	local accent = if d.leaves == "blossom" then Vector3.new(0.95, 0.6, 0.12) else bright
	local shine = if glow then light(glow) else BLACK
	return function(r, g)
		if look == "pale" then
			return Vector3.one * (0.42 + 0.58 * r) ^ 2
		elseif look == "snow" then
			return dark:Lerp(bright, 0.25):Lerp(Vector3.new(0.88, 0.94, 1), math.clamp((r - 0.32) / 0.3, 0, 1))
		end
		return dark:Lerp(bright, math.clamp(r * 0.75 + 0.33, 0, 1)):Lerp(accent, g) + shine * (0.1 + 0.45 * r * r)
	end
end
local function barkPaint(d)
	local bark, groove, glow = light(d.bark), light(d.groove), S.WOODS[d.wood].glow
	local shine = if glow then light(glow) else BLACK
	return function(r, g, b)
		local c = groove:Lerp(bark, r)
		return c:Lerp(c * 1.35 + WHITE * 0.03, g * 0.6) + shine * (b * b * 1.5)
	end
end

local open = {} -- the packed pictures that were needed so far
local function squares(kind: string): any
	if not open[kind] then
		local data = require(PLUGIN.Pictures[kind]) :: any
		open[kind] = Surface.unpack(data.text, data.list)
	end
	return open[kind]
end
-- How much of red (0), green (1), blue (2) or alpha (3) is at a place of a square, 0 to 1
local function reader(kind, channel, side)
	local p = squares(kind)[`{channel}{side}`]
	if not p then
		return function()
			return if channel == 3 then 1 else 0
		end
	end
	local n, grey, by = p.size, p.grey, 512 // p.size
	if by == 1 then
		return function(x, y)
			return buffer.readu8(grey, y * n + x) / 63
		end
	end
	return function(x, y) -- smooth between the points of a smaller one
		x, y = math.clamp((x + 0.5) / by - 0.5, 0, n - 1), math.clamp((y + 0.5) / by - 0.5, 0, n - 1)
		local i, j = x // 1, y // 1
		local u, v, ii, jj = x - i, y - j, math.min(n - 1, i + 1), math.min(n - 1, j + 1)
		local a = buffer.readu8(grey, j * n + i) * (1 - u) + buffer.readu8(grey, j * n + ii) * u
		local b = buffer.readu8(grey, jj * n + i) * (1 - u) + buffer.readu8(grey, jj * n + ii) * u
		return (a * (1 - v) + b * v) / 63
	end
end
local function paint(kind, wide, colour, pause)
	local W = 512 * wide
	local pixels = buffer.create(W * 512 * 4)
	for side = 0, wide - 1 do
		local R, G, B, A = reader(kind, 0, side), reader(kind, 1, side), reader(kind, 2, side), reader(kind, 3, side)
		for y = 0, 511 do
			if y % 16 == 0 then
				pause()
			end
			for x = 0, 511 do
				local c = colour(R(x, y), G(x, y), B(x, y))
				local at = (y * W + side * 512 + x) * 4
				buffer.writeu8(pixels, at, math.clamp(math.sqrt(c.X), 0, 1) * 255)
				buffer.writeu8(pixels, at + 1, math.clamp(math.sqrt(c.Y), 0, 1) * 255)
				buffer.writeu8(pixels, at + 2, math.clamp(math.sqrt(c.Z), 0, 1) * 255)
				buffer.writeu8(pixels, at + 3, A(x, y) * 255)
			end
		end
	end
	local image = AssetService:CreateEditableImage({ Size = Vector2.new(W, 512) })
	assert(image, "Studio has no memory left for new pictures. Restart Studio and try again.")
	image:WritePixelsBuffer(Vector2.zero, image.Size, pixels)
	return image
end

---------------------------------------------------------------- What is uploaded, under which name it is remembered

local function mark(text: string): string -- a short name for a long text
	local a, b = 2166136261, 5381
	for i = 1, #text do
		local c = string.byte(text, i)
		a, b = bit32.bxor(a, c) * 403 % 4294967296, (b * 33 + c) % 4294967296
	end
	return string.format("%08x%08x", a, b)
end
local function shape(d): string -- what changes the meshes
	local out = { d.wood, d.seed, d.crown, d.leaves }
	for _, e in L.entries(S.SLIDERS) do
		if e[2][6] ~= "chop" then
			table.insert(out, `{e[1]}={math.round(d[e[1]] * 1000)}`)
		end
	end
	return mark(table.concat(out, " "))
end
local function keys(d): any
	return {
		Wood = `{VERSION} tree wood {shape(d)}`, Leaves = `{VERSION} tree leaves {shape(d)}`,
		bark = `{VERSION} tree bark {S.WOODS[d.wood].skin} {d.bark} {d.groove} {S.WOODS[d.wood].glow or ""}`,
		own = `{VERSION} tree leaf {d.leaves} {d.light} {d.dark} {S.WOODS[d.wood].glow or ""}`,
		pale = `{VERSION} tree leaf {d.leaves} pale`, snow = `{VERSION} tree leaf {d.leaves} {d.light} {d.dark} snow`,
	}
end
-- How many files these trees still need. looks: the leaf pictures wanted besides the tree's own: "pale", "snow"
function Tree.missing(designs: { any }, looks: { string }, uploads: any): number
	local list = {}
	for _, d in designs do
		local k = keys(d)
		for _, key in { "Wood", "Leaves", "bark", "own", table.unpack(looks) } do
			table.insert(list, k[key])
		end
	end
	return Upload.missing(list, uploads)
end

local shown, order = {}, {} -- preview pictures, so that moving a slider doesn't paint them again; the last few only
local function picture(key, make)
	if not shown[key] then
		shown[key] = make()
		table.insert(order, key)
		if #order > 6 then
			shown[table.remove(order, 1) :: string] = nil
		end
	end
	return shown[key]
end
local function drawBark(d, pause)
	return paint(S.WOODS[d.wood].skin, 1, barkPaint(d), pause)
end
local function drawLeaves(d, look, pause)
	return paint(d.leaves, 2, leafPaint(d, look), pause)
end

-- A leaf picture as a SurfaceAppearance. store: nil for a preview, or { uploads, remember }
function Tree.skin(d: any, look: string, store: any, pause: () -> ()): SurfaceAppearance
	local key = keys(d)[look]
	local skin
	if store then
		skin = Instance.new("SurfaceAppearance")
		skin.ColorMap = Upload.stored(store.uploads, store.remember, key, Enum.AssetType.Image, `Tree Studio leaves {d.leaves} {look}`, ABOUT, function()
			return drawLeaves(d, look, pause)
		end)
	else
		skin = AssetService:CreateSurfaceAppearanceAsync({ ColorMap = Content.fromObject(picture(key, function()
			return drawLeaves(d, look, pause)
		end)) })
	end
	skin.AlphaMode = Enum.AlphaMode.Transparency
	return skin
end

-- Makes the tree with its foot at `frame`, in real studs.
function Tree.make(d: any, frame: CFrame, store: any, pause: () -> ()): Model
	local model, k = Instance.new("Model"), keys(d)
	model.Name = S.WOODS[d.wood].name
	local g = S.grow(d)
	local wood, leaves = Shapes.whole(g)
	for name, sheet in { Wood = wood, Leaves = leaves } do
		pause()
		if #sheet.tris == 0 then
			sheet = { corners = { { 0, 1, 0, 0, 1, 0, 0, 0, 1, 1, 1 }, { 0.01, 1, 0, 0, 1, 0, 0, 0, 1, 1, 1 }, { 0, 1.01, 0, 0, 1, 0, 0, 0, 1, 1, 1 } }, tris = { 1, 2, 3 } } -- a bare tree: the game counts on both parts
		end
		local content
		if store then
			content = Content.fromUri(Upload.stored(store.uploads, store.remember, k[name], Enum.AssetType.Mesh, `Tree Studio {model.Name} {string.lower(name)}`, ABOUT, function()
				local mesh = Upload.toMesh(sheet, pause)
				return mesh, function()
					mesh:Destroy()
				end
			end))
		else
			content = Content.fromObject((Upload.toMesh(sheet, pause)))
		end
		local part, middle, size = Upload.meshPart(content), Shapes.box(sheet)
		part.Name, part.Material, part.Color, part.CFrame = name, Enum.Material.SmoothPlastic, Color3.new(1, 1, 1), frame * CFrame.new(middle)
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
		part:SetAttribute("Middle", middle) -- the falling tree starts from these
		part:SetAttribute("Tall", size.Y)
		if name == "Leaves" then
			part.DoubleSided = true
			Tree.skin(d, "own", store, pause).Parent = part
		elseif store then
			part.TextureID = Upload.stored(store.uploads, store.remember, k.bark, Enum.AssetType.Image, `Tree Studio bark {S.WOODS[d.wood].skin}`, ABOUT, function()
				return drawBark(d, pause)
			end)
		else
			part.TextureContent = Content.fromObject(picture(k.bark, function()
				return drawBark(d, pause)
			end))
		end
		part.Parent = model
	end
	if store then
		local solid, r = Instance.new("Part"), g.radius(2) -- something to bump into
		solid.Name, solid.Size, solid.CFrame = "Trunk", Vector3.new(r * 1.7, math.min(12, g.top), r * 1.7), frame * CFrame.new(0, math.min(12, g.top) / 2, 0)
		solid.Anchored, solid.CanTouch, solid.CastShadow, solid.Transparency, solid.Parent = true, false, false, 1, model
	end
	model.WorldPivot = frame
	model:SetAttribute("Trunk", g.radius(0))
	model:SetAttribute("Triangles", (#wood.tris + #leaves.tris) // 3)
	model:SetAttribute("TreeCode", Tree.code(d))
	model:SetAttribute("Kept", store ~= nil)
	model.Archivable = store ~= nil
	return model
end

-- The design of a tree in the place, or of what is inside one
function Tree.of(item: Instance?): (Model?, any)
	while item and item ~= workspace do
		local code = item:IsA("Model") and item:GetAttribute("TreeCode")
		if type(code) == "string" then
			return item :: Model, Tree.read(code)
		end
		item = item.Parent
	end
	return nil, nil
end

return Tree
