-- The land's height at x, z the way the game finds it (World.groundY), or nil where there is none.
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { workspace.Terrain }
params.IgnoreWater = true
return function(x: number, z: number): number?
	local hit = workspace:Raycast(Vector3.new(x, 1300, z), Vector3.new(0, -1400, 0), params)
	return if hit then hit.Position.Y else nil
end
