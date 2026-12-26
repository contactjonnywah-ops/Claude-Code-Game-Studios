-- The list of script changes the main account copies into src/: ServerStorage.WildboundTools.ChangeLog, a ModuleScript returning entries.
local Editor = game:GetService("ScriptEditorService")
local ServerStorage = game:GetService("ServerStorage")
local ChangeLog = {}
local EMPTY = "return {\n}\n"

local function find(): ModuleScript?
	local folder = ServerStorage:FindFirstChild("WildboundTools")
	return folder and folder:FindFirstChild("ChangeLog") :: ModuleScript?
end

-- Adds one entry. Returns nil, or why it couldn't.
function ChangeLog.add(plugin: string, target: Instance, what: string, old: string, new: string): string?
	local log = find()
	if not log then
		local folder = ServerStorage:FindFirstChild("WildboundTools") or Instance.new("Folder")
		folder.Name = "WildboundTools"
		folder.Parent = ServerStorage
		log = Instance.new("ModuleScript")
		log.Name = "ChangeLog"
		log.Source = EMPTY
		log.Parent = folder
	end
	local text = Editor:GetEditorSource(log)
	local head = string.match(text, "^(.*)}%s*$")
	if not head then
		return "The change log isn't in its usual form"
	end
	local after = `{head}\t\{ when = {string.format("%q", os.date("%Y-%m-%d %H:%M"))}, plugin = {string.format("%q", plugin)}, script = {string.format("%q", target:GetFullName())},\n`
		.. `\t\twhat = {string.format("%q", what)}, old = {string.format("%q", old)}, new = {string.format("%q", new)} \},\n\}\n`
	Editor:UpdateSourceAsync(log, function()
		return after
	end)
	return if Editor:GetEditorSource(log) == after then nil else "The change log couldn't be written"
end

function ChangeLog.entries(): { any }
	local log = find()
	if not log then
		return {}
	end
	local copy = log:Clone() -- `require` would remember the first answer
	local list = require(copy) :: any
	copy:Destroy()
	return list
end

-- Plain text for Jonny to paste into the main account's chat
function ChangeLog.summary(): string
	local lines = { "Script changes made in Studio with the Wildbound plugins. Please copy them into src/, run the tests, then empty ServerStorage.WildboundTools.ChangeLog." }
	for i, e in ChangeLog.entries() do
		table.insert(lines, `\n{i}. {e.what} ({e.plugin}, {e.when})\nScript: {e.script}\nOld: {e.old}\nNew: {e.new}`)
	end
	return table.concat(lines, "\n")
end

return ChangeLog
