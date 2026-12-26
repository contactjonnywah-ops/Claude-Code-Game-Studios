-- Do two pieces of data say the same? (Functions always count as the same.)
local function same(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b or type(a) == "function" and type(b) == "function"
	end
	for key, each in a do
		if not same(each, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

return same
