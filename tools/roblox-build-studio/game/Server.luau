--[[
	Building at home, on the island's server: it checks and pays for every piece, keeps the save, and puts up the hidden boxes people walk on.
	BaseServer hands its own things over in start(). The players' devices draw the houses themselves (Client, Draw).
]]
local GameCore = game:GetService("ReplicatedStorage"):WaitForChild("GameCore")
local Base = require(GameCore.Engine.Base)
local Construct = require(GameCore.Engine.Construct)
local Inventory = require(GameCore.Engine.Inventory)
local Island = require(GameCore.Engine.Island)
local Land = require(GameCore.Engine.Land)
local Rules, Earth, Solid = require(script.Parent.Rules), require(script.Parent.Earth), require(script.Parent.Solid)
local S = Rules.S
local Server = {}

function Server.start(env: any)
	local origin: CFrame = env.origin
	local event = Instance.new("RemoteEvent")
	event.Name = "Homes" -- server -> client: ("all", pieces) or ("some", { [id] = piece or false }); client -> server: "hello"
	event.Parent = env.remotes
	local folder = Instance.new("Folder")
	folder.Name = "Home"
	folder.Parent = env.world
	local island, nextId = nil, 1 -- the profile whose island this is
	local shown = {} -- [key of a box] = its part
	local mown = {}

	local function ground(x, z)
		return Land.map(island.base):height(x, z)
	end

	-- Puts up the boxes that are new and takes down those that are gone
	local function solids()
		local gone, list = table.clone(shown), if island then Solid.boxes(Rules.list(), ground) else {}
		for _, b in list do
			local key = string.format("%.2f %.2f %.2f %.2f %.2f %.2f %.3f %.3f %.3f %s", b.x, b.y, b.z, b.w, b.h, b.d, b.r[1], b.r[3], b.u[1], tostring(b.level))
			if gone[key] then
				gone[key] = nil
			elseif not shown[key] then
				local part = Instance.new(if b.wedge then "WedgePart" else "Part")
				part.Name, part.Anchored, part.Transparency, part.CanTouch, part.CastShadow = "Wall", true, 1, false, false
				part.Size = Vector3.new(b.w, b.h, b.d)
				part.CFrame = origin * CFrame.fromMatrix(Vector3.new(b.x, b.y, b.z), Vector3.new(b.r[1], b.r[2], b.r[3]), Vector3.new(b.u[1], b.u[2], b.u[3]))
				if b.level then -- objects can be put on it: the game looks for these two
					part:SetAttribute("Piece", "floor")
					part:SetAttribute("Level", b.level)
				end
				part.Parent = folder
				shown[key] = part
			end
		end
		for key, part in gone do
			part:Destroy()
			shown[key] = nil
		end
	end
	-- Clears the grass and the land under a foundation, or lets it come back
	local function land(id, p)
		if mown[id] and not p then
			mown[id] = nil
			env.nature.unmow("home" .. id)
			Earth.fill(id)
		elseif p and S.isBase(p) and not mown[id] then
			mown[id] = true
			local at, v = origin.Position, {}
			for i, c in p.v do
				v[i] = { c[1] + at.X, c[2] + at.Z }
			end
			local x0, z0, x1, z1 = Rules.box(v)
			env.nature.mow("home" .. id, x0, z0, x1, z1)
			Earth.dig(id, v, p.y + at.Y, Rules.highest(p.v, ground) + at.Y, S.within)
		end
	end
	local function changed(ids)
		Rules.changed()
		local news = {}
		for id in ids do
			news[id] = Rules.pieces[id] or false
			land(id, Rules.pieces[id])
		end
		solids()
		event:FireAllClients("some", news)
	end

	-- For BaseServer: shows this island's homes, or clears them away when it closes (nil)
	local homes = { pieces = Rules.pieces, clash = Rules.clash }
	function homes.open(profile: any)
		for id in mown do
			land(id, nil)
		end
		island, nextId = profile, 1
		local pieces = {}
		if profile then
			S.setLand(ground, -1e9)
			for id, raw in profile.base.structure.pieces do
				local p, n = Rules.read(raw), tonumber(id)
				if p and n and n == math.floor(n) and n > 0 then
					pieces[id] = p
					nextId = math.max(nextId, n + 1)
				end
			end
			profile.base.structure = { v = 2, pieces = pieces }
		else
			Earth.forget()
		end
		Rules.pieces, homes.pieces = pieces, pieces
		Rules.changed()
		for id, p in pieces do
			land(id, p)
		end
		solids()
		event:FireAllClients("all", pieces)
	end
	Base.homes = homes
	event.OnServerEvent:Connect(function(player, what)
		if what == "hello" then
			event:FireClient(player, "all", Rules.pieces)
		end
	end)

	---------------------------------------------------------------- What players ask for. BaseServer has checked who may do it.

	local actions = env.actions
	function actions.constructPlace(ask)
		local profile, player = env.profile(), env.actor()
		local p = Rules.read(ask)
		if not p then
			return false, "Bad piece"
		elseif not Construct.unlocked(profile, p.style, env.pass(player)) then
			return false, "You haven't unlocked that style"
		elseif Construct.count(Rules.pieces) >= Construct.budget(profile.base) then
			return false, "You've used your island's piece budget. Land deeds raise it"
		end
		local why = Rules.why(p, island.base)
		if why then
			return false, why
		end
		local price = Rules.price(p.kind, p.style, profile, profile.inventory)
		if not Inventory.pay(profile, price) then
			return false, "You can't afford that"
		end
		local _, roof = Rules.roof(p, {})
		if roof then
			p.paint, p.turn = roof.paint, roof.turn
		end
		p.open, p.b = nil, nil
		if player.UserId ~= env.owner() then
			p.b = player.UserId -- permit holders may remove only their own
			Island.addContrib(env.profiles.get(player), price)
		end
		local id = tostring(nextId)
		nextId += 1
		Rules.pieces[id] = p
		changed({ [id] = true })
		return true
	end
	function actions.constructRemove(ask)
		local id = ask.key
		local p = type(id) == "string" and Rules.pieces[id]
		if not p then
			return false, "Nothing there"
		end
		local why = Rules.rests(id, island.base)
		if why then
			return false, why
		end
		local back = Rules.refund(p.kind, p.style, true)
		Inventory.give(env.profile(), back, true)
		Rules.pieces[id] = nil
		changed({ [id] = true })
		return true, if next(back) then "Refunded " .. env.describe(back) else "Removed"
	end
	-- Another style costs the new one and gives back part of the old; other colours and finishes in the same style are free
	function actions.constructRestyle(ask)
		local profile, id = env.profile(), ask.key
		local old = type(id) == "string" and Rules.pieces[id]
		if not old then
			return false, "Nothing there"
		end
		local function dressed(p)
			local q = table.clone(p)
			q.style, q.paint, q.lining = ask.style, ask.paint, ask.lining
			return Rules.read(q)
		end
		local new, set = dressed(old), Rules.together(id)
		if not new or not Construct.unlocked(profile, new.style, env.pass(env.actor())) then
			return false, "You haven't unlocked that style"
		elseif new.style == old.style and new.paint == old.paint and new.lining == old.lining then
			return false, "Already that style"
		end
		for _, p in set do
			local why = Rules.roof(dressed(p), set)
			if why then
				return false, why
			end
		end
		local price = Rules.total(set, new.style, profile)
		if next(price) and not Inventory.pay(profile, price) then
			return false, "You can't afford that"
		end
		for k, p in set do
			if p.style ~= new.style then
				Inventory.give(profile, Rules.refund(p.kind, p.style, false), true)
			end
			Rules.pieces[k] = dressed(p)
		end
		changed(set)
		return true, 1
	end
	-- Opens or closes the shutters of a window. Doors open by themselves for whoever comes near.
	Island.NEEDS.homeShutters = "help"
	function actions.homeShutters(ask)
		local p = type(ask.key) == "string" and Rules.pieces[ask.key]
		if not p or p.kind ~= "window" then
			return false, "This does not open"
		end
		p.open = if p.open then nil else true
		changed({ [ask.key] = true })
		return true
	end

	-- Homes from before this system were taken down when the save was loaded (Construct.retire): say so once
	env.profiles.onLoaded(function(player, profile)
		local old = profile.base.oldStructure
		if old and not old.told then
			old.told = true
			task.wait(8)
			env.profiles.toast(player, "Building works differently now. Your old house was taken down. Everything it cost is back in your bags, and what did not fit is in your island storage.")
		end
	end)
end

return Server
