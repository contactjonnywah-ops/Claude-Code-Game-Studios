-- Reads the game's data fresh: Data("GameCore.Data.Mainland"). `require` would remember the first answer after an edit.
-- Several paths at once share what they require: change a table in one and the others see it.
return function(...: string): ...any
	local box = Instance.new("Folder")
	for _, name in { "GameCore", "CreatureKit", "TurnKit" } do -- together: they require each other
		game:GetService("ReplicatedStorage"):FindFirstChild(name):Clone().Parent = box
	end
	local results = {}
	for i, path in { ... } do
		local module: Instance? = box
		for step in string.gmatch(path, "[^%.]+") do
			module = module and module:FindFirstChild(step)
		end
		local ok, result = pcall(function()
			return require(assert(module, "it isn't there") :: ModuleScript)
		end)
		if not ok then
			box:Destroy()
			error(`Couldn't read {path}: {result}`, 0)
		end
		results[i] = result
	end
	box:Destroy()
	return table.unpack(results)
end
