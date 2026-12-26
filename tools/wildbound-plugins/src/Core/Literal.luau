-- Finds and changes single values inside a table written in a script's text, leaving the rest of the text as it was.
-- For the game's plain data files: names, strings, numbers, calls, nested tables and comments.
local Literal = {}

-- Past spaces and comments
local function past(text: string, i: number): number
	while true do
		i = string.match(text, "^%s*()", i) :: any
		if string.sub(text, i, i + 1) ~= "--" then
			return i
		end
		local equals = string.match(text, "^%-%-%[(=*)%[", i)
		local _, to = string.find(text, if equals then `]{equals}]` else "\n", i, true)
		i = (to or #text) + 1
	end
end

-- Where the value that starts at i ends
local function ending(text: string, i: number): number
	local depth, last = 0, i
	while true do
		if depth > 0 then
			i = string.match(text, "^[%w%s_=%.,;]*()", i) :: any -- nothing in these matters inside brackets
		end
		i = past(text, i)
		local char = string.sub(text, i, i)
		local long = string.match(text, "^%[(=*)%[", i)
		if char == "" or depth == 0 and (char == "," or char == ";" or char == "}") then
			assert(char ~= "", "the table never closes")
			return last
		elseif char == '"' or char == "'" then
			i += 1
			while string.sub(text, i, i) ~= char do
				assert(i <= #text, "a string never closes")
				i += if string.sub(text, i, i) == "\\" then 2 else 1
			end
		elseif long then
			i = assert(select(2, string.find(text, `]{long}]`, i, true)), "a string never closes")
		elseif string.find(char, "[%(%[{]") then
			depth += 1
		elseif string.find(char, "[%)%]}]") then
			depth -= 1
		end
		last = i
		i += 1
	end
end

-- The value of `key` (a name, a place in the list, or { id = "..." } for the one in the list with that id) in the table that opens at `open`: from, to. If it isn't there: nil, the end of the last value.
local function inside(text: string, open: number, key: any): (number?, number)
	local i, last, count = open + 1, open, 0
	while true do
		i = past(text, i)
		if string.sub(text, i, i) == "}" then
			return nil, last
		end
		local name, start = string.match(text, "^([%a_][%w_]*)%s*=%s*()", i)
		if not name then
			name, start = string.match(text, '^%[%s*"([^"]*)"%s*%]%s*=%s*()', i)
		end
		if not name then
			count += 1
			name, start = count :: any, i :: any
		end
		local to = ending(text, start :: any)
		if name == key or type(key) == "table" and key.id and string.match(string.sub(text, start :: any, to), '[^%w_]id%s*=%s*"([^"]*)"') == key.id then
			return start :: any, to
		end
		last, i = to, past(text, to + 1)
		if string.find(string.sub(text, i, i), "[,;]") then
			i += 1
		end
	end
end

-- head: the text up to the table's first bracket, such as "local Day = {". Returns the value at the path as written, or nil; and where it is.
function Literal.find(text: string, head: string, path: { any }): (string?, number, number)
	local _, open = string.find(text, head, 1, true)
	assert(open, `"{head}" isn't in the file any more`)
	for i, key in path do
		open = string.match(text, "^[%a_][%w_]*%(%s*(){", open) or open -- a table inside a call: R({ ... })
		assert(string.sub(text, open, open) == "{", `{tostring(path[i - 1])} isn't a plain table in the file`)
		local from, to = inside(text, open :: number, key)
		if not from then
			assert(i == #path, `{tostring(key)} isn't in the file`)
			return nil, to + 1, to
		elseif i == #path then
			return string.sub(text, from, to), from, to
		end
		open = from
	end
	error("no path")
end

-- The text with that value changed, or added at the end of its table
function Literal.put(text: string, head: string, path: { any }, value: string): string
	local old, from, to = Literal.find(text, head, path)
	local new = if old then value elseif string.sub(text, to, to) == "{" then ` {path[#path]} = {value} ` else `, {path[#path]} = {value}`
	return string.sub(text, 1, from - 1) .. new .. string.sub(text, to + 1)
end

-- The text with a value added at the end of the list at the path
function Literal.add(text: string, head: string, path: { any }, value: string): string
	local list, open = Literal.find(text, head, path)
	assert(list, `{tostring(path[#path])} isn't in the file`)
	local _, last = inside(text, open, {}) -- (a key that is never there)
	return string.sub(text, 1, last) .. (if last == open then ` {value} ` else `, {value}`) .. string.sub(text, last + 1)
end

-- The text with a new entry (as written, with its name if it has one) after the one at the path, laid out the same way
function Literal.after(text: string, head: string, path: { any }, entry: string): string
	local old, from, to = Literal.find(text, head, path)
	assert(old, `{tostring(path[#path])} isn't in the file`)
	local before, rest = string.sub(text, 1, to), string.sub(text, to + 1)
	local indent = string.match(string.match(string.sub(text, 1, from - 1), "[^\n]*$") :: string, "^%s*")
	local comma, line = string.match(rest, "^(,?)([^\n]*)")
	if string.find(line :: string, "^%s*$") or string.find(line :: string, "^%s*%-%-") then
		return `{before},{line}\n{indent}{entry}{comma}{string.sub(rest, #(comma :: string) + #(line :: string) + 1)}`
	end
	return `{before}, {entry}{rest}`
end

-- The text without the value at the path, and without its comma
function Literal.remove(text: string, head: string, path: { any }): string
	local old, from, to = Literal.find(text, head, path)
	assert(old, `{tostring(path[#path])} isn't in the file`)
	local before, after = string.sub(text, 1, from - 1), string.sub(text, to + 1)
	local rest = string.match(after, "^%s*,%s*()") :: any
	if rest then
		return before .. string.sub(after, rest)
	end
	local comma = string.match(before, "^.*(),%s*$") :: any -- the last of its list
	return (if comma then string.sub(before, 1, comma - 1) else before) .. after
end

return Literal
