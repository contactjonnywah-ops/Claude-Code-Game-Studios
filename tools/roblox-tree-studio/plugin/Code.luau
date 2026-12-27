-- Designs as the text that the browser versions copy and paste, and short names for long texts. Shared by Tree Studio and Rock Studio.
local HttpService = game:GetService("HttpService")
local Code = {}
local WORDS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

function Code.write(start: string, d: any): string
	local text, out = HttpService:JSONEncode(d), {}
	for i = 1, #text, 3 do
		local a, b, c = string.byte(text, i, i + 2)
		local v = a * 65536 + (b or 0) * 256 + (c or 0)
		for k = 0, 3 do
			local at = v // 64 ^ (3 - k) % 64 + 1
			table.insert(out, if k == 2 and not b or k == 3 and not c then "=" else string.sub(WORDS, at, at))
		end
	end
	return start .. table.concat(out)
end
-- The table in a code, or nil if it isn't one. What is in it still has to be checked.
function Code.read(start: string, code: string): any
	local text = string.match(code, `^%s*{start}([%w%+/]+)=*%s*$`)
	if not text or #text > 8000 then
		return nil
	end
	local out, v, n = {}, 0, 0
	for i = 1, #text do
		v, n = v * 64 + (string.find(WORDS, string.sub(text, i, i), 1, true) :: number) - 1, n + 1
		if n == 4 then
			table.insert(out, string.char(v // 65536, v // 256 % 256, v % 256))
			v, n = 0, 0
		end
	end
	if n > 1 then
		v *= 64 ^ (4 - n)
		table.insert(out, string.sub(string.char(v // 65536, v // 256 % 256, v % 256), 1, n - 1))
	end
	local ok, o = pcall(HttpService.JSONDecode, HttpService, table.concat(out))
	return if ok and type(o) == "table" then o else nil
end

function Code.mark(text: string): string -- a short name for a long text
	local a, b = 2166136261, 5381
	for i = 1, #text do
		local c = string.byte(text, i)
		a, b = bit32.bxor(a, c) * 403 % 4294967296, (b * 33 + c) % 4294967296
	end
	return string.format("%08x%08x", a, b)
end

return Code
