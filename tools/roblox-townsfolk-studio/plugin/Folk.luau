--[[
	Turns a drawn person into a Model, and finds places where someone should stand.
	A person is five meshes (body, head, two arms, eyelids) and an invisible block that players bump into. Nothing here runs by itself.
]]
local CollectionService = game:GetService("CollectionService")
local L = require(script.Parent.Lists)
local Upload = require(script.Parent.Upload)
for _, name in { "lib", "kit", "skins", "folk", "paint" } do
	require(script.Parent[name])
end
local Folk = {}
local S = L.town -- the translated generator
local FLOATS = 15
local VERSION = 1 -- raise this when the generator draws the same code differently, so that old uploads are not used again
local TAG, ABOUT = "Townsfolk", "Made with Roblox Townsfolk Studio"
local PARTS = { { "Body", "body" }, { "Head", "head" }, { "Right", "right" }, { "Left", "left" }, { "Lids", "lids" } }
local PICTURE = `{VERSION} folk picture`
Folk.S, Folk.L = S, L

---------------------------------------------------------------- Codes and jobs

function Folk.code(who: any): string
	local out = {}
	for i, key in S.KEYS do
		out[i] = tostring(who[key])
	end
	return table.concat(out, ".")
end

-- A person from their code, or nil if it isn't one
function Folk.read(code: string): any
	local words = string.split(string.match(code, "^%s*(.-)%s*$") :: string, ".")
	if #words ~= #S.KEYS or not S.JOBS[words[1]] then
		return nil
	end
	local who = {}
	for i, key in S.KEYS do
		local list, word = S.LISTS[key], words[i]
		if key == "job" then
			who.job = word
		elseif list then
			if not list[word] then
				return nil
			end
			who[key] = word
		else
			local n = if string.match(word, "^%d+$") and #word < 10 then tonumber(word) :: number else nil
			if not n or key ~= "seed" and n >= S.MANY[key] then
				return nil
			end
			who[key] = n
		end
	end
	return who
end

-- The job that suits a building's or desk's name
function Folk.jobFor(name: string): string
	local words, best, most = string.lower(name), "grocer", 0
	for _, e in L.entries(S.JOBS) do
		for _, word in e[2].words do
			if #word > most and string.find(words, word, 1, true) then
				best, most = e[1], #word
			end
		end
	end
	return best
end

function Folk.someone(job: string): any
	return S.someone(job, math.random(1, 999999))
end

---------------------------------------------------------------- Making one

-- A drawn part as one mesh, wound so that the lit side is the outside
function Folk.chunk(kit: any): any
	local corners, tris = {}, {}
	for _, e in L.entries(kit.mats) do
		local v, t = e[2].v, e[2].i
		local from = #corners
		for q = 0, #v - 1, FLOATS do
			local ao = 0.5 + 0.5 * v[q + 9]
			local function tone(n)
				return math.clamp(v[q + n] * ao, 0, 1)
			end
			table.insert(corners, { v[q + 1], v[q + 2], v[q + 3], v[q + 4], v[q + 5], v[q + 6], v[q + 7], v[q + 8], tone(11), tone(12), tone(13) })
		end
		for i = 1, #t, 3 do
			L.pulse()
			local a, b, c = t[i] + from + 1, t[i + 1] + from + 1, t[i + 2] + from + 1
			local A, B, C = corners[a], corners[b], corners[c]
			local ux, uy, uz, wx, wy, wz = B[1] - A[1], B[2] - A[2], B[3] - A[3], C[1] - A[1], C[2] - A[2], C[3] - A[3]
			local nx, ny, nz = uy * wz - uz * wy, uz * wx - ux * wz, ux * wy - uy * wx
			if nx * nx + ny * ny + nz * nz < 1e-14 then
				continue -- no surface at all
			end
			if nx * (A[4] + B[4] + C[4]) + ny * (A[5] + B[5] + C[5]) + nz * (A[6] + B[6] + C[6]) < 0 then
				b, c = c, b
			end
			table.insert(tris, a)
			table.insert(tris, b)
			table.insert(tris, c)
		end
	end
	return { corners = corners, tris = tris }
end

-- The names under which a person's files are remembered. The eyelids are the same for everyone of a size.
function Folk.keys(who: any): { string }
	local out = { PICTURE }
	for _, p in PARTS do
		table.insert(out, if p[2] == "lids" then `{VERSION} folk lids` else `{VERSION} folk {p[2]} {Folk.code(who)}`)
	end
	return out
end

local picture
local function paint()
	if not picture then
		local n, grey = S.PAINT, S.brushwork()
		local pixels = buffer.create(n * n * 4)
		for i = 1, n * n do
			local g = grey[i]
			buffer.writeu32(pixels, i * 4 - 4, bit32.bor(g, bit32.lshift(g, 8), bit32.lshift(g, 16), 0xFF000000))
		end
		local image = game:GetService("AssetService"):CreateEditableImage({ Size = Vector2.new(n, n) })
		assert(image, "Studio has no memory left for new pictures. Restart Studio and try again.")
		image:WritePixelsBuffer(Vector2.zero, image.Size, pixels)
		picture = image
	end
	return picture
end

local function plain(kit: any, F: any): any -- the eyelids in the head's own size and place, so that everybody shares one mesh
	local chunk = Folk.chunk(kit)
	for _, c in chunk.corners do
		for k = 1, 3 do
			c[k] = (c[k] - F.chin[k]) / F.head
		end
	end
	return chunk
end

function Folk.prompt(stand: Instance, name: string)
	local prompt = stand:FindFirstChild("Talk") or Instance.new("ProximityPrompt")
	prompt.Name, prompt.ActionText, prompt.ObjectText = "Talk", "Talk", name
	prompt.MaxActivationDistance, prompt.RequiresLineOfSight, prompt.Parent = 10, false, stand
end

-- more: { name, lines, shop, desk }. Previews live only in Studio's memory; keep uploads what isn't uploaded yet.
function Folk.make(who: any, frame: CFrame, more: any, keep: boolean, uploads: any, remember: () -> (), pause: () -> ()): Model
	local folk, F, keys = S.drawFolk(who), S.frameOf(who), Folk.keys(who)
	local model = Instance.new("Model")
	model.Name = `{more.name} the {S.JOBS[who.job].name}`
	local stand = Instance.new("Part") -- what players bump into, and where the prompt is
	stand.Name, stand.Size, stand.Transparency = "Stand", Vector3.new(folk.wide * 2 + 0.3, folk.tall, 1.5), 1
	stand.Anchored, stand.CanTouch, stand.CastShadow, stand.PivotOffset = true, false, false, CFrame.new(0, -folk.tall / 2, 0)
	stand.CFrame, stand.Parent = frame * CFrame.new(0, folk.tall / 2, 0), model
	model.PrimaryPart = stand
	local skin = folk.skin
	for i, p in PARTS do
		pause()
		local lids = p[2] == "lids"
		local kit = folk.kits[p[2]]
		local chunk = if lids then plain(kit, F) else Folk.chunk(kit)
		local low, high = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
		for _, c in chunk.corners do
			for k = 1, 3 do
				low[k], high[k] = math.min(low[k], c[k]), math.max(high[k], c[k])
			end
		end
		local content
		if keep then
			content = Content.fromUri(Upload.stored(uploads, remember, keys[i + 1], Enum.AssetType.Mesh, `Townsfolk {more.name} {p[2]}`, ABOUT, function()
				local mesh = Upload.toMesh(chunk, pause)
				return mesh, function()
					mesh:Destroy()
				end
			end))
		else
			content = Content.fromObject((Upload.toMesh(chunk, pause)))
		end
		local part = Upload.meshPart(content)
		local middle = Vector3.new((low[1] + high[1]) / 2, (low[2] + high[2]) / 2, (low[3] + high[3]) / 2)
		if lids then
			middle = Vector3.new(F.chin[1], F.chin[2], F.chin[3]) + middle * F.head
			part.Size, part.Color, part.Transparency = part.Size * F.head, Color3.new(skin[1], skin[2], skin[3]), 1
			part.CastShadow = false
		else
			part.Color = Color3.new(1, 1, 1)
			if keep then
				part.TextureID = Upload.stored(uploads, remember, PICTURE, Enum.AssetType.Image, "Townsfolk picture", ABOUT, paint)
			else
				part.TextureContent = Content.fromObject(paint())
			end
		end
		local joint = folk.joints[p[2]]
		part.Name, part.Material, part.CFrame = p[1], Enum.Material.SmoothPlastic, frame * CFrame.new(middle)
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.DoubleSided = true, false, false, false, true
		part:SetAttribute("Rest", CFrame.new(middle))
		part:SetAttribute("Joint", Vector3.new(joint[1], joint[2], joint[3]))
		part.Parent = model
		if p[2] == "right" and who.hold == "lantern" then
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness, light.Parent = Color3.fromRGB(255, 200, 115), 12, 0.8, part
		end
	end
	if not more.desk then
		Folk.prompt(stand, more.name)
	end
	for name, value in { Code = Folk.code(who), Lines = more.lines, Seed = who.seed % 97 + 1, Idle = folk.idle, Desk = more.desk or nil, Shop = more.shop, Kept = keep, FolkName = more.name } :: any do
		model:SetAttribute(name, value)
	end
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Archivable = keep
	CollectionService:AddTag(model, TAG)
	return model
end

function Folk.of(item: Instance?): Model?
	while item and item ~= workspace do
		if item:IsA("Model") and CollectionService:HasTag(item, TAG) then
			return item
		end
		item = item.Parent
	end
	return nil
end

function Folk.all(): { Model }
	local out = {}
	for _, item in CollectionService:GetTagged(TAG) do
		if item:IsA("Model") and item:IsDescendantOf(workspace) then
			table.insert(out, item)
		end
	end
	return out
end

function Folk.about(model: Model): (any, any)
	local who = Folk.read(model:GetAttribute("Code") or "")
	return who, { name = model:GetAttribute("FolkName") or "Someone", lines = model:GetAttribute("Lines") or "", shop = model:GetAttribute("Shop"), desk = model:GetAttribute("Desk") == true }
end

---------------------------------------------------------------- Where people should stand

local DESKS = { GeneralStore = "grocer", League = "explorer", ArenaDesk = "master", Architect = "architect", MarketOffice = "scholar" } -- Wildbound's markers in Workspace.Town.Spots
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

-- The floor under a place, looking down from a little above it
function Folk.floor(at: Vector3): Vector3
	params.FilterDescendantsInstances = Folk.all()
	local hit = workspace:Raycast(at + Vector3.new(0, 3, 0), Vector3.new(0, -14, 0), params)
	return if hit then hit.Position else at
end

local function flat(frame: CFrame, back: number): CFrame -- on the floor, `back` studs behind a desk, looking over it
	local look = frame.LookVector
	local way = Vector3.new(look.X, 0, look.Z).Unit
	local at = Folk.floor(frame.Position - way * back)
	return CFrame.lookAt(at, at + way)
end

-- Every place that has nobody yet: { frame, name, job, desk }. KeeperSpot parts come from Town Studio.
function Folk.places(wildbound: boolean, pause: () -> ()): { any }
	local out, stand = {}, Folk.all()
	local function add(name: string, job: string, frame: CFrame, desk: boolean)
		for _, model in stand do
			if (model:GetPivot().Position - frame.Position).Magnitude < 3 then
				return
			end
		end
		table.insert(out, { name = name, job = job, frame = frame, desk = desk })
	end
	for _, town in workspace:GetChildren() do
		if town:GetAttribute("TownStudio") then
			for _, building in town:GetChildren() do
				local spot = building:FindFirstChild("KeeperSpot")
				if spot then
					pause()
					local name = string.gsub(building.Name, "^%d+ ", "")
					add(name, Folk.jobFor(name), flat(spot.CFrame, 0), false)
				end
			end
		end
	end
	if wildbound then
		local town, outposts = workspace:FindFirstChild("Town"), workspace:FindFirstChild("Outposts")
		local spots = town and town:FindFirstChild("Spots")
		for name, job in DESKS do
			local marker = spots and spots:FindFirstChild(name)
			if marker then
				add(name, job, flat(marker.CFrame, 2.8), true)
			end
		end
		for _, home in if outposts then outposts:GetChildren() else {} do
			for _, stall in { "Supplies", "Special" } do
				local counter = home:FindFirstChild(stall) and home[stall]:FindFirstChild("Counter")
				if counter then
					add(`{home.Name} {stall}`, if stall == "Supplies" then "grocer" else Folk.jobFor(({ forest = "sapling", fern = "seed", tarpits = "fossil", caves = "crystal", marsh = "herb", volcano = "ember", frost = "fur", ruins = "relic" } :: any)[home.Name] or ""), flat(counter.CFrame, 2.8), true)
				end
			end
		end
	end
	table.sort(out, function(a, b)
		return a.name < b.name
	end)
	return out
end

return Folk
