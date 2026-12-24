-- Written by Roblox World Studio. Shows the grass and flowers on each player's own device.
local folder = script.Parent
if not game:IsLoaded() then
	game.Loaded:Wait()
end
local parts = Instance.new("Folder")
parts.Name = "WorldStudioGrass"
parts.Parent = workspace
require(folder:WaitForChild("Grass")).run(folder, parts)
