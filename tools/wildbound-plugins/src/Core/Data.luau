-- Reads the game's data fresh: Data("GameCore.Data.Mainland"). `require` would remember the first answer after an edit.
return function(path: string): any
	local box = Instance.new("Folder")
	for _, name in { "GameCore", "CreatureKit", "TurnKit" } do -- together: they require each other
		game:GetService("ReplicatedStorage"):FindFirstChild(name):Clone().Parent = box
	end
	local module: Instance? = box
	for step in string.gmatch(path, "[^%.]+") do
		module = module and module:FindFirstChild(step)
	end
	local ok, result = pcall(function()
		return require(assert(module, "it isn't there") :: ModuleScript)
	end)
	box:Destroy()
	if not ok then
		error(`Couldn't read {path}: {result}`, 0)
	end
	return result
end
