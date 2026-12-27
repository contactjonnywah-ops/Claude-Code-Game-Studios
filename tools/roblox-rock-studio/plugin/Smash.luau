--[[
	A rock that is struck, breaks and falls apart in Studio's 3D view, with the physics of ../index.html. Edit mode has none of its own. Only the plugin uses it.
		Smash.new(g, model, hits, rest) -> it      g: from Shapes.grow; model: the rock in the place, whose looks are used
		it:strike(eye) it:step(dt) it:fade(share) it:destroy()
]]
local Crumble, Shapes = require(script.Parent.Crumble), require(script.Parent.Shapes)
local S = Shapes.S
local Smash = {}
Smash.__index = Smash
local GRID = 1.5 -- studs between the places where the ground is measured

function Smash.new(g: any, model: any, hits: number, rest: () -> ()): any
	local fall, frame = S.Break.new(g, S.LANDS.flat, hits), model:GetPivot()
	local pieces = Crumble.make(g, fall:crack(), model, 1, rest)
	local home = Instance.new("Model")
	home.Name, home.Archivable = "BreakingRock", false
	local rays, known = RaycastParams.new(), {}
	rays.FilterType, rays.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { model, home }
	local function height(i, j)
		local key = i * 10000 + j
		if not known[key] then
			local from = frame * Vector3.new(i * GRID, 0, j * GRID)
			local hit = workspace:Raycast(from + Vector3.new(0, 10, 0), Vector3.new(0, -60, 0), rays)
			known[key] = (if hit then hit.Position.Y else from.Y - 50) - frame.Y
		end
		return known[key]
	end
	fall.ground = function(_, x, z)
		x, z = x / GRID, z / GRID
		local i, j = math.floor(x), math.floor(z)
		x, z = x - i, z - j
		return (height(i, j) * (1 - x) + height(i + 1, j) * x) * (1 - z) + (height(i, j + 1) * (1 - x) + height(i + 1, j + 1) * x) * z
	end
	local self = setmetatable({ fall = fall, frame = frame, pieces = pieces, model = home, parts = {}, at = {} }, Smash)
	for i, p in ipairs(pieces) do
		p.part.Parent, self.parts[i] = home, p.part
	end
	self:pose()
	home.Parent = workspace
	return self
end
function Smash.pose(self: any)
	for i, p in ipairs(self.pieces) do
		local b = self.fall.b[p.piece.id + 1]
		self.at[i] = self.frame * CFrame.new(b.x, b.y, b.z, b.qx, b.qy, b.qz, b.qw) * CFrame.new(p.middle - Vector3.new(b.c[1], b.c[2], b.c[3]))
	end
	workspace:BulkMoveTo(self.parts, self.at, Enum.BulkMoveMode.FireCFrameChanged)
end
-- A blow at the side that is seen from `eye`
function Smash.strike(self: any, eye: Vector3)
	local fall = self.fall
	local from = self.frame:PointToObjectSpace(eye)
	local to = Vector3.new(0, fall.g.top * 0.45, 0)
	local way = (to - from).Unit
	local hit = fall:aim({ from.X, from.Y, from.Z }, { way.X, way.Y, way.Z })
	fall:strike(if hit then hit.p else { 0, fall.g.top * 0.5, 0 })
	self:pose()
end
function Smash.step(self: any, dt: number)
	if self.fall:step(math.min(dt, 1 / 30)) then
		self:pose()
	end
	table.clear(self.fall.events)
end
function Smash.fade(self: any, share: number)
	for _, part in self.parts do
		part.Transparency = math.max(part.Transparency, share)
	end
end
function Smash.destroy(self: any)
	self.model:Destroy()
end

return Smash
