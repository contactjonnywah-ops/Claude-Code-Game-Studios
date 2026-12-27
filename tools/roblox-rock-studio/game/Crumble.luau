--[[
	Rocks made with Rock Studio come apart in pieces of their own when players mine them. The game's own scripts decide who strikes and when a rock breaks, and they shake, drop and clear away the pieces;
	this only makes the pieces, on each player's device. A rock whose pieces aren't ready breaks the way the game does it without this.
	Meshes made by code need "Allow Mesh / Image APIs" in Experience Settings, Security.
]]
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shapes, Upload = require(script.Parent.Shapes), require(script.Parent.Upload)
local L, S = Shapes.L, Shapes.S
local Crumble = {}
local SLICE = 0.004 -- seconds of making pieces in one frame
local AHEAD = 70 -- studs: rocks this near are made ready
local ready, tried = {}, {} -- by kind: { { part, home }, ... }, the ones that stay longest first

-- The parts of all pieces, made once. g, list: a grown rock and what it breaks into. rock: the model, whose picture they wear; size: how much larger than its design it is.
function Crumble.make(g: any, list: { any }, rock: any, size: number, rest: () -> ()): any
	local out = { color = Color3.fromHex(g.d.dark):Lerp(Color3.fromHex(g.d.light), 0.6) }
	local skin = rock.Mesh:FindFirstChildOfClass("SurfaceAppearance")
	for i, p in Shapes.pieces(g, list) do
		local mesh, middle = Upload.toMesh(p.sheet, rest)
		local part = Upload.meshPart(Upload.freeze(mesh), Enum.CollisionFidelity.Hull)
		local like = if p.clear then rock:FindFirstChild("Glass") or rock.Mesh else rock.Mesh
		part.Name, part.Size, part.Material, part.Color, part.Transparency = "Piece", part.Size * size, like.Material, like.Color, like.Transparency
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		if skin and not p.clear then
			skin:Clone().Parent = part
		end
		out[i] = { part = part, home = CFrame.new(middle * size), middle = middle, piece = p.piece }
		rest()
	end
	return out
end

function Crumble.start()
	local home = ReplicatedStorage:FindFirstChild("GameAssets")
	home = home and home:FindFirstChild("Nodes")
	local worker, slept
	local function rest() -- called from inside the long loops; only the coroutine that makes the pieces takes a rest
		if coroutine.running() == worker and os.clock() - slept > SLICE then
			task.wait()
			slept = os.clock()
		end
	end
	L.rest, L.gap = rest, SLICE / 2
	worker = task.spawn(function()
		worker, slept = coroutine.running(), os.clock()
		while home do
			task.wait(1)
			slept = os.clock()
			local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
			local mine = workspace:FindFirstChild("Mine")
			for _, model in if root and mine then mine:GetChildren() else {} do
				local kind = model:GetAttribute("Kind")
				if not kind or tried[kind] or (model:GetPivot().Position - root.Position).Magnitude > AHEAD then
					continue
				end
				tried[kind] = true
				local rock = home:FindFirstChild(kind)
				local design = rock and rock:GetAttribute("Design")
				if not design or rock:GetAttribute("Charts") ~= Shapes.VERSION then -- the game's own, or painted for an older version of this kit
					continue
				end
				local ok, why = pcall(function()
					local g = Shapes.grow(Shapes.clean(HttpService:JSONDecode(design)))
					ready[kind] = Crumble.make(g, S.shatter(g), rock, rock:GetAttribute("Size") or 1, rest)
				end)
				if not ok then
					warn(`[RockKit] Rocks break the old way. Is "Allow Mesh / Image APIs" on in Experience Settings, Security? {why}`)
					return
				end
			end
		end
	end)
end

-- What the game needs to take a rock apart (the same as its own crack() makes), or nil. d: what the server says about the strike; def: from Data/MineNodes
function Crumble.crack(d: any, def: any, folder: Instance): any
	local list = ready[d.kind]
	if not list then
		return nil
	end
	local mine = workspace:FindFirstChild("Mine")
	local model = mine and mine:FindFirstChild(`Rock_{d.zone}_{d.node}`)
	local r = { at = d.at, pieces = {}, home = {}, total = #list, model = model, color = list.color, ore = Color3.fromRGB(def.color[1], def.color[2], def.color[3]) }
	for i, p in ipairs(list) do
		local part = p.part:Clone()
		part.CFrame = d.at * p.home
		part.Parent = folder
		r.pieces[i], r.home[part] = part, part.CFrame
	end
	for _, part in if model then model:GetChildren() else {} do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = 1
		end
	end
	return r
end

return Crumble
