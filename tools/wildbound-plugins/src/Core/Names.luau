-- Names in the game and the ids made from them.
local Names = {}

-- The id a new thing with this name gets
function Names.id(name: string): string
	return (string.gsub(string.gsub(string.gsub(string.lower(name), "'", ""), "[^%l%d]+", "_"), "^_*(.-)_*$", "%1"))
end

-- An item by its name or id: its id, or nil and why. items: Data/Items
function Names.item(items: any, words: string): (string?, string?)
	words = string.lower(string.match(words, "^%s*(.-)%s*$") :: string)
	if items[words] then
		return words
	end
	local found = {}
	for id, def in items do
		if string.lower(def.name) == words then
			table.insert(found, id)
		end
	end
	table.sort(found)
	if #found > 1 then
		return nil, `There are two items called "{words}". Type its id instead: {found[1]} or {found[2]}.`
	end
	return found[1], if found[1] then nil else `There is no item called "{words}".`
end

return Names
