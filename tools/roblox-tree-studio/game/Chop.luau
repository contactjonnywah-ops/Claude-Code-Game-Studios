--[[
	Trees made with Tree Studio fall with real physics when players chop them. The game's own scripts decide who strikes, when a tree falls and which way;
	this only draws it, on each player's device. A tree that has no design, or that can't be made in time, falls the way the game did it before.
	Meshes made by code need "Allow Mesh / Image APIs" in Experience Settings, Security.
]]
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Fell, Shapes = require(script.Parent.Fell), require(script.Parent.Shapes)
local L = Shapes.L
local Chop = {}
local SLICE = 0.004 -- seconds of making parts in one frame
local AHEAD = 70 -- studs: trees this near are made ready
local STUMP = 1.5 -- studs: how high a tree is cut
local STANDS = 12 -- seconds after a blow until the standing tree is shown again instead of its moving copy
local MOST = 3 -- trees that move at the same time

-- game's: { folder, logs, removeLog, treeFolders, copyTree, sound, dust, shake, config }, all from GameCoreClient
function Chop.start(own: any): any
	local designs = script.Parent:WaitForChild("Designs")
	local standing, moving, busy, off = {}, {}, false, false -- standing: tree key -> its rig
	local slow = {}
	local function rest()
		local me = coroutine.running()
		if slow[me] and os.clock() - slow[me] > SLICE then
			task.wait()
			slow[me] = os.clock()
		end
	end
	L.rest, L.gap = rest, SLICE / 2 -- called from inside the long loops; only the coroutine that makes the parts takes a rest

	local function parts(model): (any, any, string?)
		local wood, leaves = model:FindFirstChild("Wood"), model:FindFirstChild("Leaves")
		local key = wood and leaves and wood:GetAttribute("Design")
		return wood, leaves, if key and designs:FindFirstChild(key) then key else nil
	end
	local function prepare(model)
		local wood, leaves, key = parts(model)
		if busy or off or not key or Fell.ready(key) then
			return
		end
		busy = true
		task.spawn(function()
			local me = coroutine.running()
			slow[me] = os.clock()
			local ok, why = pcall(function()
				local design = Shapes.clean(HttpService:JSONDecode(designs:FindFirstChild(key).Value))
				Fell.prepare(key, design, wood, leaves, STUMP * wood:GetAttribute("Tall") / wood.Size.Y, rest)
			end)
			slow[me], busy = nil, false
			if not ok then
				off = true
				warn(`[TreeKit] Trees fall the old way. Is "Allow Mesh / Image APIs" on in Experience Settings, Security? {why}`)
			end
		end)
	end
	-- Trees nearby are made ready before anyone strikes them
	task.spawn(function()
		while not off do
			task.wait(1)
			local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
			for _, place in if root and not busy then own.treeFolders() else {} do
				for _, model in place:GetChildren() do
					if model:IsA("Model") and (model:GetPivot().Position - root.Position).Magnitude < AHEAD then
						prepare(model)
					end
				end
			end
		end
	end)

	local function show(model, on)
		if model.Parent and not model:GetAttribute("Falling") then
			for _, name in { "Wood", "Leaves" } do
				if model:FindFirstChild(name) then
					model[name].LocalTransparencyModifier = if on then 0 else 1
				end
			end
		end
	end
	local quiet, thud = {}, false
	local function heard(kind, place, much, trunk)
		local now = os.clock()
		if kind == "thud" then
			if trunk and much > 0.3 and not (quiet.trunk and now - quiet.trunk < 1.5) then
				quiet.trunk = now
				own.sound(own.config.TREE_LAND_SOUND, place, 1, 0.5 + 0.5 * much)
				own.shake(place, 1.1 * much)
			end
			own.dust(place, Color3.fromRGB(186, 172, 140), if trunk then 5 else 2, if trunk then 4 else 2)
		elseif not (quiet[kind] and now - quiet[kind] < 0.15) then
			quiet[kind] = now
			own.sound(own.config.TREE_CRACK_SOUND, place, if kind == "crack" then 1 else 1.7, if kind == "crack" then 0.9 else 0.25 * much + 0.1)
		end
	end
	local function rig(model)
		local wood, leaves, key = parts(model)
		if not key or not Fell.ready(key) then
			prepare(model)
			return nil
		end
		local awake = 0
		for r in moving do
			awake += if r.awake then 1 else 0
		end
		if awake >= MOST then
			return nil
		end
		local ignore = own.treeFolders()
		table.insert(ignore, own.folder)
		for _, player in Players:GetPlayers() do
			table.insert(ignore, player.Character)
		end
		local new = Fell.new(key, wood, leaves, { parent = own.folder, ignore = ignore, on = heard })
		moving[new] = true
		return new
	end
	local function drop(r)
		moving[r] = nil
		r:destroy()
	end

	RunService.PreRender:Connect(function(dt)
		for r in moving do
			local tree = r.tree
			if tree and (not tree.Parent or tree:GetAttribute("Falling") or tree:GetAttribute("Down") or r.age > STANDS) then
				standing[r.key] = nil
				show(tree, true)
				drop(r)
			elseif not tree and not r.model.Parent then -- the game took the log away
				drop(r)
			elseif r.gone and os.clock() > r.gone then
				drop(r)
			else
				if r.gone then
					r:fade(math.clamp(1 - (r.gone - os.clock()) / 0.6, 0, 1))
				end
				r:step(dt)
			end
		end
	end)

	-- Each returns true when it is taken care of here
	local kit = {}
	function kit.strike(model, key, from: Vector3): boolean
		local r = standing[key]
		if not r then
			r = rig(model)
			if not r then
				return false
			end
			r.tree, r.key, standing[key] = model, key, r
			show(model, false)
		end
		r:strike(from)
		return true
	end
	function kit.fell(model, key, f): boolean
		local r = standing[key] or rig(model)
		if not r then
			return false
		end
		standing[key], r.tree = nil, nil
		own.removeLog(key)
		own.copyTree(model):Destroy() -- hides the real tree, and shows it again when it should be
		r:fell(f.dir, f.a, f.b)
		local log = { model = r.model, a = f.a, b = f.b, radius = f.radius, treeId = f.treeId, expires = os.clock() + f.seconds - 4, rig = r }
		task.spawn(function()
			local start = os.clock()
			while r.model.Parent and not r:landed() and os.clock() - start < 4 do
				task.wait()
			end
			if r.model.Parent then
				local solid = Instance.new("Part") -- something to bump into
				solid.Name, solid.Anchored, solid.CanQuery, solid.Transparency = "FallenTrunk", true, false, 1
				solid.Size, solid.CFrame = Vector3.new(f.radius * 1.5, f.radius * 1.5, (f.b - f.a).Magnitude), CFrame.lookAt((f.a + f.b) / 2, f.b)
				solid.Parent = r.model
				r.solid = solid
				own.logs[key] = log
			end
		end)
		return true
	end
	function kit.jolt(log)
		if log.rig then
			log.rig:jolt()
		end
	end
	function kit.split(log): boolean
		local r = log.rig
		if not r then
			return false
		end
		r.solid:Destroy()
		r:split()
		r.gone, log.model = os.clock() + 3.5, Instance.new("Folder") -- the game takes the log away now; its pieces lie a moment longer
		return true
	end
	return kit
end

return Chop
