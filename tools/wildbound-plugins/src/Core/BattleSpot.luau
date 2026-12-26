-- Is there room for a battle on this spot, where five creatures a side and four players stand? Returns what is wrong, in plain words.
-- frame: the spot's. scene: the game's Data/BattleScene. ignore: what may be in the way.
local Ground, Land = require(script.Parent.Ground), require(script.Parent.Land)
return function(frame: CFrame, scene: any, ignore: { Instance }): { string }
	local low, high, wet, problems = math.huge, -math.huge, false, {}
	local function stand(x: number, z: number)
		local p = frame * Vector3.new(x, 0, z)
		local y, water = Ground(p.X, p.Z), Land.toWater(p.X, p.Z)
		if y then
			low, high = math.min(low, y), math.max(high, y)
		end
		wet = wet or water ~= nil and water.Material == Enum.Material.Water
	end
	for i = 1, 5 do
		stand(scene.slot("hero", i, 5))
		stand(scene.slot("enemy", i, 5))
	end
	for i = 1, 4 do
		stand(scene.trainer(i))
	end
	if high - low > 3 then
		table.insert(problems, `uneven by {string.format("%.1f", high - low)} studs`)
	end
	if wet then
		table.insert(problems, "some of them stand in water")
	end
	if high >= low then
		local touching = OverlapParams.new()
		touching.FilterType = Enum.RaycastFilterType.Exclude
		touching.FilterDescendantsInstances = ignore
		local floor = CFrame.new(0, low - frame.Position.Y, 0) * frame
		local inWay = {}
		for _, part in workspace:GetPartBoundsInBox(floor * CFrame.new(0, 6.5, -3), Vector3.new(34, 9, 26), touching) do
			if part.Transparency < 1 then
				table.insert(inWay, if part.Parent and part.Parent:IsA("Model") then part.Parent.Name else part.Name)
			end
		end
		if #inWay > 0 then
			table.sort(inWay)
			table.insert(problems, `{inWay[1]} is in the way{if #inWay > 1 then `, and {#inWay - 1} more` else ""}`)
		end
	end
	return problems
end
