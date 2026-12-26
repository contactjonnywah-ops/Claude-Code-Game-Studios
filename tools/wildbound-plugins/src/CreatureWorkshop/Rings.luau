-- Turning a joint with the mouse: three rings round it, one for each of its numbers. Only maths; the plugin draws them and reads the mouse.
local Rings = {}
local REACH = 0.016 -- how far off a click may be, as an angle seen from the camera (about 12 pixels)

local function basis(axis: Vector3): (Vector3, Vector3)
	local u = axis:Cross(if math.abs(axis.Y) > 0.9 then Vector3.new(1, 0, 0) else Vector3.new(0, 1, 0)).Unit
	return u, axis:Cross(u)
end

function Rings.points(centre: Vector3, axis: Vector3, radius: number): { Vector3 }
	local u, v = basis(axis)
	local out = {}
	for i = 1, 32 do
		local a = i / 32 * 2 * math.pi
		table.insert(out, centre + u * (math.cos(a) * radius) + v * (math.sin(a) * radius))
	end
	return out
end

-- How far a point is from the mouse's ray, as an angle; math.huge behind the camera
function Rings.off(origin: Vector3, direction: Vector3, point: Vector3): number
	local way = direction.Unit
	local to = point - origin
	local ahead = to:Dot(way)
	return if ahead > 0 then (to - way * ahead).Magnitude / ahead else math.huge
end

-- Which of the points is under the mouse: its key, or nil; and how far off it is. points: { [key]: { Vector3 } }
function Rings.under(origin: Vector3, direction: Vector3, points: { [any]: { Vector3 } }): (any, number)
	local best, least = nil, REACH
	for key, list in points do
		for _, point in list do
			local off = Rings.off(origin, direction, point)
			if off < least then
				best, least = key, off
			end
		end
	end
	return best, least
end

-- Where round the ring the mouse is, in radians, right-handed about the axis. nil when the ring is seen from its edge.
function Rings.angle(origin: Vector3, direction: Vector3, centre: Vector3, axis: Vector3): number?
	local way = direction.Unit
	local across = way:Dot(axis)
	if math.abs(across) < 0.08 then
		return nil
	end
	local far = (centre - origin):Dot(axis) / across
	if far <= 0 then
		return nil
	end
	local p = origin + way * far - centre
	local u, v = basis(axis)
	return math.atan2(p:Dot(v), p:Dot(u))
end

return Rings
