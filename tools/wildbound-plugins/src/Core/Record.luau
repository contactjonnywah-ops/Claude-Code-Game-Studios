-- Runs `change` as one undo step, in edit mode only. Returns true, or false and why; a change that fails is taken back.
local ChangeHistoryService = game:GetService("ChangeHistoryService")
return function(label: string, change: () -> ()): (boolean, string?)
	if not game:GetService("RunService"):IsEdit() then
		return false, "Stop the game first. This only works while editing."
	end
	local id = ChangeHistoryService:TryBeginRecording(label)
	if not id then
		return false, "Studio is busy with another change. Nothing was changed; try again."
	end
	local ok, message = pcall(change)
	ChangeHistoryService:FinishRecording(id, if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel)
	return ok, if ok then nil else tostring(message)
end
