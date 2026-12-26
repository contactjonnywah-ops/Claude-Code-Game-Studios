-- Is the open place Wildbound? Returns true, or false and what is missing.
return function(): (boolean, string?)
	for _, path in { "ReplicatedStorage.GameCore", "ReplicatedStorage.CreatureKit", "ReplicatedStorage.TurnKit", "Workspace.Town", "Workspace.Wilds" } do
		local service, name = string.match(path, "(%w+)%.(%w+)")
		if not game:GetService(service):FindFirstChild(name) then
			return false, `This place isn't Wildbound: {path} is missing.`
		end
	end
	return true
end
