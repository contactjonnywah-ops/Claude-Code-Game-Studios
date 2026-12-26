-- Reads the game's data fresh: Data("GameCore.Data.Mainland"). `require` would remember the first answer after an edit.
-- A table first gives some scripts other text, to try a change before it is saved: Data({ ["GameCore.Data.Items"] = text }, "GameCore.Data.Items")
-- Several paths at once share what they require: change a table in one and the others see it.
return function(...: any): ...any
	local box = Instance.new("Folder")
	for _, name in { "GameCore", "CreatureKit", "TurnKit" } do -- together: they require each other
		game:GetService("ReplicatedStorage"):FindFirstChild(name):Clone().Parent = box
	end
	local function find(path: string): any
		local module: Instance? = box
		for step in string.gmatch(path, "[^%.]+") do
			module = module and module:FindFirstChild(step)
		end
		return module
	end
	local paths, results = { ... }, {}
	if type(paths[1]) == "table" then
		for path, text in table.remove(paths, 1) :: any do
			find(path).Source = text
		end
	end
	for i, path in paths do
		local module = find(path)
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
