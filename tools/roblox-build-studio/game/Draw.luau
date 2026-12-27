--[[
	Draws the homes on a player's own device. Only what changed is drawn again, a little each frame, so that the game keeps running smoothly.
	Doors open for whoever comes near. Meshes made by code need "Allow Mesh / Image APIs" in Experience Settings, Security;
	without it, or when a device runs out of memory, the plain boxes people walk on are shown instead.
]]
local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Rules, House, Build = require(script.Parent.Rules), require(script.Parent.House), require(script.Parent.Build)
local L, S = Rules.L, Rules.S
local SLICE = 0.008 -- seconds of drawing in one frame
local NEARBY = 24 -- so many blocks, the last ones built on, can be drawn again quickly
local NEAR, FAR, TIME = 7, 10, 0.6 -- studs at which a door opens and closes, seconds it takes
local Draw = {}
House.BLOCK = 12 -- a new wall shows up sooner than with the plugin's larger blocks

-- L.pulse calls this from inside the drawing code. Only the coroutines that draw take a rest, never the blueprint.
local slow = {}
local function rest()
	local me = coroutine.running()
	if slow[me] and os.clock() - slow[me] > SLICE then
		task.wait()
		slow[me] = os.clock()
	end
end
L.rest = rest
local function slowly(act)
	local me = coroutine.running()
	slow[me] = os.clock()
	local ok, why = pcall(act)
	slow[me] = nil
	return ok, why
end

local function freeze(mesh) -- a finished mesh takes less of a device's memory
	local content = Content.fromObject(mesh)
	local ok, result, solid = pcall(AssetService.CreateDataModelContentAsync, AssetService, content)
	if ok and result == Enum.CreateContentResult.Success then
		mesh:Destroy()
		return solid
	end
	return content
end
local LOOK = { textures = {}, roof = "house", freeze = freeze }
local function make(block, at): Model
	return Build.make(block.make(), at, LOOK, false, {}, function() end, rest)
end

-- One piece by itself, for the build bar. style: one of the game's
local CELL = { { 6, 6 }, { 18, 6 }, { 18, 18 }, { 6, 18 } }
local HOST = { steps = "foundation", porch = "foundation", balcony = "floor", dormer = "roof" }
function Draw.picture(kind: string, style: string): Model
	local model = Instance.new("Model")
	local v = if S.left(CELL[1], CELL[2])[2] > 0 then CELL else { CELL[2], CELL[1], CELL[4], CELL[3] }
	local list = {}
	for _, k in { HOST[kind] or false, kind } do
		if k then
			local n = S.KINDS[k].cell
			table.insert(list, Rules.look({ kind = k, style = style, y = 12, v = if n == 4 then v elseif n == 3 then S.cellOn(v[1], v[2], 3) else { v[1], v[2] } }, #list + 1))
		end
	end
	local ok, why = slowly(function()
		for _, block in House.blocks(list, nil, function()
			return 11.5
		end, true).blocks do
			make(block, Vector3.zero).Parent = model
		end
	end)
	if not ok then
		error(why, 0)
	end
	return model
end

-- world: where the server keeps its hidden boxes, in "Home". Returns a function to call after every change.
function Draw.start(origin: CFrame, parent: Instance, world: Instance, ground: (number, number) -> number): () -> ()
	local now, busy, again, plain = nil :: any, false, false, false
	local models, doors = {}, {} -- by block: its model; its doors
	local fresh = {} -- the blocks changed last, newest first
	local function boxes()
		local home = not plain and world:WaitForChild("Home", 10)
		if home then
			plain = true
			local function show(part)
				part.Transparency, part.Material, part.Color = 0, Enum.Material.WoodPlanks, Color3.fromRGB(176, 128, 84)
			end
			home.ChildAdded:Connect(show)
			for _, part in home:GetChildren() do
				show(part)
			end
		end
	end
	local function drop(id)
		if models[id] then
			models[id].model:Destroy()
			models[id], doors[id] = nil, nil
		end
	end
	local function put(block)
		local model = make(block, origin.Position)
		drop(block.id)
		doors[block.id] = {}
		for _, leaf in model:GetChildren() do
			local turn = leaf:IsA("Model") and leaf:GetAttribute("Turn")
			if turn and leaf.PrimaryPart then
				local value, shut = Instance.new("NumberValue"), leaf:GetPivot()
				value.Changed:Connect(function(part)
					leaf:PivotTo(shut * CFrame.Angles(0, turn * part, 0))
				end)
				table.insert(doors[block.id], { at = shut.Position, value = value, open = false })
			end
		end
		model.Parent = parent
		models[block.id] = { model = model, key = block.key }
	end
	local function round()
		local new = House.blocks(Rules.list(), now, ground, true)
		now = new
		for id in models do
			if not new.blocks[id] then
				drop(id)
			end
		end
		local todo, eye = {}, origin:PointToObjectSpace(workspace.CurrentCamera.CFrame.Position)
		for id, block in new.blocks do
			if not models[id] or models[id].key ~= block.key then
				local x, y, z = string.match(id, "^(%-?%d+) (%-?%d+) (%-?%d+)")
				table.insert(todo, { block = block, far = (Vector3.new(tonumber(x), tonumber(y), tonumber(z)) * House.BLOCK - eye).Magnitude })
			end
		end
		table.sort(todo, function(a, b)
			return a.far < b.far
		end)
		for _, e in todo do
			if again then
				return -- something changed meanwhile: start over with that
			end
			put(e.block)
		end
		if #todo <= NEARBY then -- not the first drawing of the whole home
			for _, e in todo do
				local at = table.find(fresh, e.block.id)
				if at then
					table.remove(fresh, at)
				end
				table.insert(fresh, 1, e.block.id)
			end
		end
		local keep = {}
		for i = 1, math.min(NEARBY, #fresh) do
			keep[fresh[i]] = true
		end
		House.forget(new, keep)
	end
	task.spawn(function()
		while true do
			task.wait(0.2)
			local people = {}
			for _, player in Players:GetPlayers() do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if root then
					table.insert(people, root.Position)
				end
			end
			for _, list in doors do
				for _, door in list do
					local near = false
					for _, p in people do
						near = near or (p - door.at).Magnitude < (if door.open then FAR else NEAR)
					end
					if near ~= door.open then
						door.open = near
						TweenService:Create(door.value, TweenInfo.new(TIME), { Value = if near then 1 else 0 }):Play()
					end
				end
			end
		end
	end)
	return function()
		again = true
		if busy or plain then
			return
		end
		busy = true
		task.spawn(function()
			while again do
				again = false
				local ok, why = slowly(round)
				if not ok then
					warn(`[HomeKit] A home could not be drawn, so its plain boxes are shown. Is "Allow Mesh / Image APIs" on in Experience Settings, Security? {why}`)
					boxes()
					break
				end
			end
			busy = false
		end)
	end
end

return Draw
