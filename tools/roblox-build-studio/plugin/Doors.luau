-- Doors made with Build Studio: they open for a player who comes near and close again afterwards.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local NEAR, FAR, TIME = 7, 10, 0.6
local doors = {}
for _, leaf in script.Parent:GetDescendants() do
	local turn = leaf:IsA("Model") and leaf:GetAttribute("Turn")
	if turn and leaf.PrimaryPart and not leaf:GetAttribute("Open") then
		local value = Instance.new("NumberValue")
		local shut = leaf:GetPivot()
		value.Changed:Connect(function(part)
			leaf:PivotTo(shut * CFrame.Angles(0, turn * part, 0))
		end)
		table.insert(doors, { at = shut.Position, value = value, open = false })
	end
end
while #doors > 0 do
	local people = {}
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			table.insert(people, root.Position)
		end
	end
	for _, door in doors do
		local near = false
		for _, p in people do
			near = near or (p - door.at).Magnitude < (if door.open then FAR else NEAR)
		end
		if near ~= door.open then
			door.open = near
			TweenService:Create(door.value, TweenInfo.new(TIME), { Value = if near then 1 else 0 }):Play()
		end
	end
	task.wait(0.2)
end
