-- Changes exactly one piece of text in a script, checks it, and writes it in the change log.
-- Not undone by Ctrl+Z for certain: Source.replace with old and new swapped puts it back.
local Editor = game:GetService("ScriptEditorService")
local ChangeLog = require(script.Parent.ChangeLog)
local Source = {}

local function write(target: LuaSourceContainer, before: string, after: string): boolean
	Editor:UpdateSourceAsync(target, function(current)
		return if current == before then after else nil -- somebody typed in it meanwhile
	end)
	return Editor:GetEditorSource(target) == after
end

-- entry: { plugin, what } for the log. check: optional, returns an error message if the changed file is wrong; the old text then comes back.
function Source.replace(target: LuaSourceContainer, old: string, new: string, entry: { plugin: string, what: string }, check: (() -> string?)?): (boolean, string?)
	if not game:GetService("RunService"):IsEdit() then
		return false, "Stop the game first. This only works while editing."
	end
	local text = Editor:GetEditorSource(target)
	local from, to = string.find(text, old, 1, true)
	if not from then
		return false, "The text wasn't found: the file has changed."
	elseif string.find(text, old, from + 1, true) then
		return false, "The text is there more than once."
	end
	local after = string.sub(text, 1, from - 1) .. new .. string.sub(text, to + 1)
	if not write(target, text, after) then
		return false, "Studio didn't take the change. Nothing was changed."
	end
	local ok, problem = pcall(function()
		return (if check then check() else nil) or ChangeLog.add(entry.plugin, target, entry.what, old, new)
	end)
	if not ok or problem then
		local back = write(target, after, text)
		return false, `{problem}. {if back then "The old text is back." else "THE OLD TEXT COULD NOT BE PUT BACK: undo it by hand."}`
	end
	return true
end

return Source
