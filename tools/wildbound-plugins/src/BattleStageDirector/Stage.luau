-- A battle spot as the game's battle screen shows it (BattleScreen.client): where everyone stands, where the camera is, what the panels cover.
local Core = script.Parent.Core
local BattleSpot, Ground = require(Core.BattleSpot), require(Core.Ground)
local Stage = {}

-- Screens to judge it on, in the points the game's panels are counted in
Stage.SCREENS = { computer = { "Computer", 1920, 1080 }, tablet = { "Tablet", 1024, 768 }, phone = { "Phone", 844, 390 } }
Stage.ALPHA = 1.6 -- how much bigger an alpha is

local params = RaycastParams.new()
params.FilterType, params.IgnoreWater = Enum.RaycastFilterType.Include, true
params.FilterDescendantsInstances = { workspace.Terrain }
local function groundAt(p: Vector3, default: number): number
	local hit = workspace:Raycast(p + Vector3.new(0, 60, 0), Vector3.new(0, -140, 0), params)
	return if hit then hit.Position.Y else default
end

-- The spot's middle, facing level
function Stage.scene(spot: CFrame): CFrame
	local look = spot.LookVector
	return CFrame.lookAt(spot.Position, spot.Position + Vector3.new(look.X, 0, look.Z))
end

-- Where a creature stands: its feet on the land, facing the other side
function Stage.home(data: any, scene: CFrame, side: string, i: number, n: number): CFrame
	local x, z = data.slot(side, i, n)
	local cf = scene * CFrame.new(x, 0, z)
	local p = cf.Position
	cf += Vector3.new(0, groundAt(p, p.Y) - p.Y, 0)
	return if side == "enemy" then cf * CFrame.Angles(0, math.pi, 0) else cf
end

-- Where player i watches from
function Stage.trainer(data: any, scene: CFrame, i: number): CFrame
	local x, z = data.trainer(i)
	local cf = scene * CFrame.new(x, 0, z)
	return cf + Vector3.new(0, (Ground(cf.Position.X, cf.Position.Z) or cf.Position.Y) - cf.Position.Y, 0)
end

-- The camera, kept above the land. Also: how many studs the land pushed it up.
function Stage.camera(data: any, scene: CFrame): (CFrame, number)
	local from, to = data.CAMERA.from, data.CAMERA.to
	local p = (scene * CFrame.new(from[1], from[2], from[3])).Position
	local y = math.max(p.Y, groundAt(p, p.Y - 2) + 1.5)
	return CFrame.lookAt(Vector3.new(p.X, y, p.Z), (scene * CFrame.new(to[1], to[2], to[3])).Position), y - p.Y
end

-- The game's field of view on a screen, up and down, in degrees
function Stage.fov(data: any, wide: number, high: number): number
	return math.deg(2 * math.atan(math.tan(math.rad(data.FOV / 2)) * math.max(1, 1.6 / (wide / high))))
end

-- The panels over the picture, as { name, x, y, wide, high } from 0 to 1 across the screen.
-- shortcut: the sizes are copied from BattleScreen.client, which has them in its code; test_battle.luau checks that they still agree
function Stage.panels(wide: number, high: number, heroes: number): { any }
	local s = math.clamp(math.min(high / 1080, wide / 1750), 0.45, 1.5)
	local w, h = wide / s, high / s -- the screen in the panels' own points
	local function box(name, x, y, across, down)
		return { name = name, x = x / w, y = y / h, w = across / w, h = down / h }
	end
	local strip, menu, party = 112, 5 * 52, heroes * 60 - 4
	return {
		box("Turn order", 0, h - strip, w, strip),
		box("Menu", 70, h - strip - 56 - menu - 38, 450, menu + 38 + 36), -- its title above and its foot below
		box("Health list", w - 70 - 640, h - strip - 24 - party, 640, party),
	}
end

-- A box in the world as the screen shows it: x0, y0, x1, y1, from 0 to 1 when on the screen. nil if part of it is behind the camera.
function Stage.onScreen(camera: CFrame, fov: number, shape: number, middle: CFrame, size: Vector3): (number?, number, number, number)
	local tall = math.tan(math.rad(fov / 2))
	local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
	local back = camera:Inverse() * middle
	for _, x in { -0.5, 0.5 } do
		for _, y in { -0.5, 0.5 } do
			for _, z in { -0.5, 0.5 } do
				local p = back * Vector3.new(size.X * x, size.Y * y, size.Z * z)
				if p.Z > -0.5 then
					return nil, 0, 0, 0
				end
				local sx, sy = 0.5 + p.X / (-p.Z * tall * shape) / 2, 0.5 - p.Y / (-p.Z * tall) / 2
				x0, y0, x1, y1 = math.min(x0, sx), math.min(y0, sy), math.max(x1, sx), math.max(y1, sy)
			end
		end
	end
	return x0, y0, x1, y1
end

local function named(part: Instance): string
	local model = part:FindFirstAncestorWhichIsA("Model")
	return if part:IsA("Terrain") then "the land" elseif model and model ~= workspace then model.Name else part.Name
end

-- What is wrong with a battle there, in plain words. cast: { { side, i, words, home, size, high } } the creatures in the line-up. ignore: what the plugin itself shows.
function Stage.check(data: any, spot: CFrame, cast: { any }, screen: { any }, ignore: { Instance }): { string }
	local scene, out, around = Stage.scene(spot), {}, table.clone(ignore)
	table.insert(around, workspace.Terrain)
	for _, problem in BattleSpot(scene, data, around) do
		table.insert(out, if string.find(problem, "^uneven") then `The ground is {problem}.` else `{string.upper(string.sub(problem, 1, 1))}{string.sub(problem, 2)}.`)
	end
	local land = Ground(spot.Position.X, spot.Position.Z)
	if not land then
		table.insert(out, "There is no land under it.")
	elseif math.abs(spot.Position.Y - land) > 3 then
		local off = spot.Position.Y - land
		table.insert(out, `The marker is {math.round(math.abs(off))} studs {if off > 0 then "above" else "below"} the ground, and the camera goes by the marker. Press Put it on the ground.`)
	end
	local camera, lifted = Stage.camera(data, scene)
	if lifted > 0 then
		table.insert(out, `The land behind you pushes the camera up by {string.format("%.1f", lifted)} studs.`)
	end

	-- does something stand in the way of the view?
	local seeing = RaycastParams.new()
	seeing.FilterType, seeing.IgnoreWater = Enum.RaycastFilterType.Exclude, true
	local through = table.clone(ignore) -- (and everything unseen that a ray has met)
	local ways, order = {}, {}
	for _, one in cast do
		local middle = one.home.Position + Vector3.new(0, one.high * 0.6, 0)
		for _ = 1, 20 do
			seeing.FilterDescendantsInstances = through
			local hit = workspace:Raycast(camera.Position, middle - camera.Position, seeing)
			if not hit then
				break
			elseif hit.Instance.Transparency >= 0.95 and not hit.Instance:IsA("Terrain") then
				table.insert(through, hit.Instance)
			else
				local name = named(hit.Instance)
				if not ways[name] then
					ways[name] = {}
					table.insert(order, name)
				end
				table.insert(ways[name], one.words)
				break
			end
		end
	end
	for _, name in order do
		table.insert(out, `{string.upper(string.sub(name, 1, 1))}{string.sub(name, 2)} hides {table.concat(ways[name], ", ")}.`)
	end

	-- does it fit on the screen, clear of the panels?
	local wide, high = screen[2], screen[3]
	local fov, heroes = Stage.fov(data, wide, high), 1
	for _, one in cast do
		heroes = if one.side == "hero" then math.max(heroes, one.i) else heroes
	end
	local panels = Stage.panels(wide, high, heroes)
	for _, one in cast do
		local x0, y0, x1, y1 = Stage.onScreen(camera, fov, wide / high, one.home * CFrame.new(0, one.high / 2, 0), one.size)
		if not x0 then
			table.insert(out, `{one.words} is too close to the camera.`)
			continue
		end
		local whole = (x1 - x0) * (y1 - y0)
		local function share(ax, ay, bx, by)
			return math.max(0, math.min(x1, bx) - math.max(x0, ax)) * math.max(0, math.min(y1, by) - math.max(y0, ay)) / whole
		end
		if share(0, 0, 1, 1) < 0.8 then
			table.insert(out, `{one.words} is partly off the screen.`)
		end
		for _, panel in panels do
			local hidden = share(panel.x, panel.y, panel.x + panel.w, panel.y + panel.h)
			if hidden > 0.4 then
				table.insert(out, `{panel.name} covers {math.round(hidden * 100)}% of {one.words}.`)
			end
		end
	end
	return out
end

return Stage
