--!native
--!optimize 2
-- What the translated town generator needs from JavaScript: its lists, its sums on whole numbers and what counts as yes.
-- Callbacks get the place in the list counted from 0, as they do there.
local L = { town = {} }

--- Called inside long loops. Set L.rest to a function that lets Studio draw a frame, and L.gap to the seconds between them.
L.rest, L.gap = nil :: (() -> ())?, 0.03
local left, slept = 2000, 0
function L.pulse()
	left -= 1
	if left < 0 then
		left = 200
		if L.rest and os.clock() - slept > L.gap then
			L.rest()
			slept = os.clock()
		end
	end
end

function L.yes(v: any): boolean
	return v and v ~= 0 and v ~= "" and v == v or false
end
function L.key(k: any): any
	return if type(k) == "number" then k + 1 else k
end
function L.num(v: any): number
	return if v == true then 1 elseif v then v else 0
end
function L.plus(v: any): any -- +v; nothing instead of NaN
	return if type(v) == "boolean" then L.num(v) else tonumber(v)
end
function L.whole(v: number): number -- v | 0
	local n = if v < 0 then math.ceil(v) else math.floor(v)
	if n >= 2147483648 or n < -2147483648 then
		n = (n + 2147483648) % 4294967296 - 2147483648
	end
	return n
end
function L.imul(a: number, b: number): number
	a, b = a % 4294967296, b % 4294967296
	local high = a // 65536
	return ((high * b % 65536) * 65536 + (a - high * 65536) * b) % 4294967296
end
function L.round(v: number): number
	return math.floor(v + 0.5)
end

local NONE = {} -- stands for nothing inside a table that is about to be merged
function L.maybe(v: any): any
	return if v == nil then NONE else v
end
function L.merge(...: any): any
	local out = {}
	for i = 1, select("#", ...) do
		local from = select(i, ...)
		if type(from) == "table" then
			for k, v in from do
				out[k] = if v == NONE then nil else v
			end
		end
	end
	return out
end
function L.assign(to: any, ...: any): any
	for i = 1, select("#", ...) do
		for k, v in select(i, ...) or {} do
			to[k] = v
		end
	end
	return to
end

function L.without(of: any, names: { string }): any
	local out = table.clone(of)
	for _, name in names do
		out[name] = nil
	end
	return out
end

local orders = setmetatable({}, { __mode = "k" }) :: any
function L.ordered(keys: { string }, of: any): any
	orders[of] = keys
	return of
end
local function keysOf(of: any): { any }
	if orders[of] then
		return orders[of]
	end
	local keys = {}
	for k in of do
		table.insert(keys, k)
	end
	table.sort(keys, function(a, b)
		return tostring(a) < tostring(b)
	end)
	return keys
end
function L.keys(of: any): { any }
	return if of.map and of.keys then table.clone(of.keys) else keysOf(of)
end
function L.unshift(list: any, v: any): number
	table.insert(list, 1, v)
	return #list
end
function L.entries(of: any): { any }
	local out = {}
	if of[1] ~= nil and #of > 0 then -- a list: { number from 0, value }
		for i, v in of do
			out[i] = { i - 1, v }
		end
		return out
	elseif of.map and of.keys then
		for i, k in of.keys do
			out[i] = { k, of.map[k] }
		end
		return out
	end
	for i, k in keysOf(of) do
		out[i] = { k, of[k] }
	end
	return out
end
function L.values(of: any): { any }
	local out = {}
	if of.held then
		return table.clone(of.list)
	elseif of.map and of.keys then
		for i, k in of.keys do
			out[i] = of.map[k]
		end
		return out
	end
	for i, k in keysOf(of) do
		out[i] = of[k]
	end
	return out
end
function L.fromEntries(list: { any }): any
	local out = {}
	for _, e in list do
		out[L.key(e[1])] = e[2]
	end
	return out
end

function L.set(list: any, at: any, value: any): any
	if at == nil then -- a new set
		local out = { held = {}, list = {} }
		for _, v in if list then L.each(list) else {} do
			L.add(out, v)
		end
		return out
	elseif list.map then
		if list.map[at] == nil then
			table.insert(list.keys, at)
		end
		list.map[at] = value
	else -- a list of numbers takes over another one
		table.move(at, 1, #at, (value or 0) + 1, list)
	end
	return list
end
function L.map(list: any, fn: any): any
	if fn == nil then -- a new map, which keeps the order in which its keys came
		local new = { map = {}, keys = {} }
		for _, e in if list then L.each(list) else {} do
			L.set(new, e[1], e[2])
		end
		return new
	end
	local out = table.create(#list)
	for i, v in list do
		out[i] = fn(v, i - 1, list)
	end
	return out
end
function L.has(of: any, v: any): boolean
	if v == nil then
		return false
	end
	return if of.held then of.held[v] == true else of.map[v] ~= nil
end
function L.get(of: any, k: any): any
	return of.map[k]
end
function L.each(list: any): any
	return if list.held then list.list elseif list.map and list.keys then L.entries(list) else list
end
function L.add(of: any, v: any): any -- to a set
	if not of.held[v] then
		of.held[v] = true
		table.insert(of.list, v)
	end
	return of
end
function L.delete(of: any, v: any): boolean
	if not L.has(of, v) then
		return false
	end
	local list = of.list or of.keys
	table.remove(list, table.find(list, v))
	if of.held then
		of.held[v] = nil
	else
		of.map[v] = nil
	end
	return true
end
function L.size(of: any): any
	return if of.held then #of.list elseif of.map and of.keys then #of.keys else of.size
end
function L.startsWith(text: string, with: string): boolean
	return string.sub(text, 1, #with) == with
end
function L.replace(text: string, old: string, new: string): string
	local from, to = string.find(text, old, 1, true)
	return if from then string.sub(text, 1, from - 1) .. new .. string.sub(text, to + 1) else text
end
function L.text(of: any): string -- the same text for the same contents
	if type(of) ~= "table" then
		return if type(of) == "function" then "" else tostring(of)
	end
	local out = {}
	if #of > 0 then
		for i = 1, #of do
			out[i] = L.text(of[i])
		end
	else
		for i, k in L.keys(of) do
			out[i] = `{tostring(k)}:{L.text(of[k])}`
		end
	end
	return `[{table.concat(out, ",")}]`
end
function L.flat(list: any): { any } -- one level
	local out = {}
	for _, v in list do
		if type(v) == "table" then
			table.move(v, 1, #v, #out + 1, out)
		else
			table.insert(out, v)
		end
	end
	return out
end
function L.split(text: string, by: string): { string }
	return string.split(text, by)
end

function L.make(n: number, fn: any): { any }
	local out = table.create(math.max(0, n // 1))
	for i = 1, n do
		out[i] = fn(nil, i - 1)
	end
	return out
end
function L.copy(list: any): { any }
	return table.clone(L.each(list))
end
function L.cat(...: any): { any }
	local out = {}
	for i = 1, select("#", ...) do
		local list = L.each((select(i, ...)))
		table.move(list, 1, #list, #out + 1, out)
	end
	return out
end
L.concat = function(a: any, b: any)
	return L.cat(a, b)
end
function L.isList(v: any): boolean
	return type(v) == "table"
end
function L.push(list: any, v: any): number
	table.insert(list, v)
	return #list
end
function L.pushAll(list: any, more: any): number
	table.move(more, 1, #more, #list + 1, list)
	return #list
end
function L.pop(list: any): any
	return table.remove(list)
end
function L.shift(list: any): any
	return table.remove(list, 1)
end
function L.filter(list: any, fn: any): { any }
	local out = {}
	for i, v in list do
		if L.yes(fn(v, i - 1, list)) then
			table.insert(out, v)
		end
	end
	return out
end
function L.some(list: any, fn: any): boolean
	for i, v in list do
		if L.yes(fn(v, i - 1, list)) then
			return true
		end
	end
	return false
end
function L.every(list: any, fn: any): boolean
	for i, v in list do
		if not L.yes(fn(v, i - 1, list)) then
			return false
		end
	end
	return true
end
function L.findIndex(list: any, fn: any): number
	for i, v in list do
		if L.yes(fn(v, i - 1, list)) then
			return i - 1
		end
	end
	return -1
end
function L.find(list: any, fn: any): any
	return list[L.findIndex(list, fn) + 1]
end
function L.forEach(list: any, fn: any)
	for i, v in list do
		fn(v, i - 1, list)
	end
end
function L.flatMap(list: any, fn: any): { any }
	local out = {}
	for i, v in list do
		local more = fn(v, i - 1, list)
		if type(more) == "table" then
			table.move(more, 1, #more, #out + 1, out)
		else
			table.insert(out, more)
		end
	end
	return out
end
function L.reduce(list: any, fn: any, sum: any): any
	for i, v in list do
		sum = if sum == nil then v else fn(sum, v, i - 1)
	end
	return sum
end
function L.slice(list: any, from: number?, to: number?): any
	local n = #list
	local a, b = from or 0, to or n
	a, b = if a < 0 then math.max(0, n + a) else a, if b < 0 then n + b else math.min(n, b)
	if type(list) == "string" then
		return string.sub(list, a + 1, b)
	end
	return if b > a then table.move(list, a + 1, b, 1, table.create(b - a)) else {}
end
function L.splice(list: any, at: number, n: number): { any }
	local out = {}
	for _ = 1, n do
		table.insert(out, table.remove(list, at + 1))
	end
	return out
end
function L.reverse(list: any): any
	local n = #list
	for i = 1, n // 2 do
		list[i], list[n + 1 - i] = list[n + 1 - i], list[i]
	end
	return list
end
-- Keeps equal things in their old order, like the browser does. table.sort doesn't, and that would give another town.
function L.sort(list: any, before: any): any
	before = before or function(a, b)
		return if tostring(a) < tostring(b) then -1 elseif a == b then 0 else 1
	end
	local n, from, to = #list, list, table.create(#list)
	local wide = 1
	while wide < n do
		for low = 1, n, wide * 2 do
			local mid, high = math.min(low + wide, n + 1), math.min(low + wide * 2, n + 1)
			local a, b = low, mid
			for i = low, high - 1 do
				if a < mid and (b >= high or before(from[a], from[b]) <= 0) then
					to[i] = from[a]
					a += 1
				else
					to[i] = from[b]
					b += 1
				end
			end
		end
		from, to = to, from
		wide *= 2
	end
	if from ~= list then
		table.move(from, 1, n, 1, list)
	end
	return list
end
function L.includes(list: any, v: any): boolean
	return table.find(list, v) ~= nil
end
function L.indexOf(list: any, v: any): number
	return (table.find(list, v) or 0) - 1
end
function L.fill(list: any, v: any): any
	for i in list do
		list[i] = v
	end
	return list
end
function L.at(list: any, i: number): any
	return list[if i < 0 then #list + i + 1 else i + 1]
end
function L.join(list: any, by: string?): string
	return table.concat(list, by or ",")
end
function L.min(list: any): number
	local best = math.huge
	for _, v in list do
		best = math.min(best, v)
	end
	return best
end
function L.max(list: any): number
	local best = -math.huge
	for _, v in list do
		best = math.max(best, v)
	end
	return best
end

return L
