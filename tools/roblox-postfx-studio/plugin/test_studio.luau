-- A small stand-in for Roblox Studio, for test.mjs: instances, attributes, tags, JSON, Lighting and a plugin window.
local API = nil -- class list, to refuse properties Roblox does not have
local running, refuseLut, refuseImage, clock, waiting = false, false, false, 1000, {}
local os = { time = function() return clock end, clock = function() return clock end, date = function() return "12:00" end }
local task = { wait = function(n) table.insert(waiting, coroutine.running()) clock += n or 0 coroutine.yield() end }

local function signal() local s = { list = {} } function s:Connect(f) table.insert(self.list, f) end function s:Fire(...) for _, f in self.list do f(...) end end return s end
local Colour3 = {} Colour3.__index = Colour3
function Colour3:ToHex() return string.format("%02x%02x%02x", math.round(self.R * 255), math.round(self.G * 255), math.round(self.B * 255)) end
function Colour3:Lerp(b, t) return setmetatable({ R = self.R + (b.R - self.R) * t, G = self.G + (b.G - self.G) * t, B = self.B + (b.B - self.B) * t }, Colour3) end
local Color3 = { new = function(r, g, b) return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, Colour3) end }
Color3.fromHex = function(t) t = t:gsub("#", "") assert(#t == 6) return Color3.new(tonumber(t:sub(1, 2), 16) / 255, tonumber(t:sub(3, 4), 16) / 255, tonumber(t:sub(5, 6), 16) / 255) end
local Vec = {} Vec.__index = function(v, k) return if k == "Magnitude" then math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) else nil end
local function vec(x, y, z) return setmetatable({ X = x, Y = y, Z = z }, Vec) end Vec.__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
local Vector2 = { new = function(x, y) return { X = x, Y = y } end, zero = { X = 0, Y = 0 } }
local function pack(...) return { ... } end
local UDim2, UDim, DockWidgetPluginGuiInfo = { new = pack, fromScale = pack, fromOffset = pack }, { new = pack }, { new = pack }
local NumberSequence = { new = function(a, b) assert(a >= 0 and a <= 1 and b >= 0 and b <= 1) return { a, b } end }
local Random = { new = function() return { NextNumber = function() return math.random() end } end }
local Enum = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, n) return k .. "." .. n end }) end })
local Image = {} Image.__index = Image function Image:WritePixelsBuffer(_, size, b) assert(buffer.len(b) == size.X * size.Y * 4) self.pixels = b end function Image:Destroy() self.dead = true end
local images = {} local Content = { fromObject = function(o) return { Object = o } end, fromUri = function(u) return { Uri = u } end }

local I, D, methods = {}, setmetatable({}, { __mode = "k" }), {} -- D: the hidden data of each instance
local BASE = { BloomEffect = "PostEffect", SunRaysEffect = "PostEffect", ColorGradingEffect = "PostEffect", BlurEffect = "PostEffect", ColorCorrectionEffect = "PostEffect", DepthOfFieldEffect = "PostEffect", Model = "PVInstance", Part = "BasePart", PointLight = "Light" }
local EVENTS = { Activated = true, Click = true }
local START = { Enabled = true, Archivable = true, Value = "", ColorLutIntensity = 0, AbsoluteSize = { X = 0, Y = 0 } }
local function has(class, key) while class and API[class] do if table.find(API[class].p, key) then return true end class = API[class].s end return false end
local function make(class) assert(not API or API[class], "no class " .. class) local o = setmetatable({}, I) D[o] = { class = class, name = class, kids = {}, props = {}, attrs = {}, tags = {}, events = {} } return o end
I.__index = function(o, k)
	local d = D[o] if k == "Name" then return d.name elseif k == "ClassName" then return d.class elseif k == "Parent" then return d.parent elseif methods[k] then return methods[k] end
	if EVENTS[k] then d.events[k] = d.events[k] or signal() return d.events[k] end
	if d.props[k] ~= nil then return d.props[k] end for _, c in d.kids do if D[c].name == k then return c end end
	if START[k] ~= nil then return START[k] end error(`{k} is not a valid member of {d.class} "{d.name}"`, 0)
end
I.__newindex = function(o, k, v)
	local d = D[o] assert(not d.dead, "changed after Destroy")
	if k == "Name" then d.name = v elseif k == "Parent" then if d.parent then local list = D[d.parent].kids table.remove(list, table.find(list, o)) end d.parent = v if v then table.insert(D[v].kids, o) end
	else if refuseLut and k == "ColorLutContent" then error("not a valid member", 0) end assert(not API or has(d.class, k), `{d.class} has no {k}`) d.props[k] = v end
end
function methods:GetChildren() return table.clone(D[self].kids) end
function methods:GetDescendants() local out = {} local function walk(o) for _, c in D[o].kids do table.insert(out, c) walk(c) end end walk(self) return out end
function methods:IsA(n) local c = D[self].class return c == n or BASE[c] == n or n == "Instance" end
function methods:FindFirstChild(n) for _, c in D[self].kids do if D[c].name == n then return c end end return nil end
function methods:WaitForChild(n) return assert(self:FindFirstChild(n), n) end
function methods:FindFirstChildOfClass(n) for _, c in D[self].kids do if D[c].class == n then return c end end return nil end
function methods:GetAttribute(n) return D[self].attrs[n] end
function methods:SetAttribute(n, v) assert(v == nil or type(v) == "string" or type(v) == "number" or type(v) == "boolean") D[self].attrs[n] = v end
function methods:AddTag(t) D[self].tags[t] = true end function methods:HasTag(t) return D[self].tags[t] == true end
function methods:Destroy() for _, c in self:GetChildren() do c:Destroy() end self.Parent = nil D[self].dead = true end
function methods:IsDescendantOf(a) local p = self.Parent while p do if p == a then return true end p = p.Parent end return false end
function methods:GetPivot() return { Position = D[self].props.at or vec(0, 0, 0) } end
function methods:SetActive() end
function methods:Clone() local d = D[self] local o = make(d.class) local n = D[o] n.name, n.props, n.attrs, n.tags = d.name, table.clone(d.props), table.clone(d.attrs), table.clone(d.tags) for _, c in d.kids do c:Clone().Parent = o end return o end
local Instance = { new = function(class, parent) local o = make(class) if parent then o.Parent = parent end return o end }
local function typeof(v) local m = type(v) == "table" and getmetatable(v) return if m == I then "Instance" elseif m == Colour3 then "Color3" else type(v) end

local JSON = {} -- like Roblox: null is nil
local ESCAPE = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\t"] = "\\t" } local PLAIN = { n = "\n", t = "\t" }
function JSON.JSONEncode(_, v)
	if type(v) == "table" then assert(getmetatable(v) == nil, "not plain data") local out = {} if #v > 0 or next(v) == nil then for _, x in v do table.insert(out, JSON:JSONEncode(x)) end return "[" .. table.concat(out, ",") .. "]" end
		for k, x in v do assert(type(k) == "string", "mixed table") table.insert(out, JSON:JSONEncode(k) .. ":" .. JSON:JSONEncode(x)) end return "{" .. table.concat(out, ",") .. "}" end
	if type(v) == "string" then return '"' .. v:gsub('["\\\n\t]', ESCAPE) .. '"' end assert(type(v) == "number" and v == v or type(v) == "boolean", type(v)) return tostring(v)
end
function JSON.JSONDecode(_, s)
	assert(type(s) == "string", "JSONDecode needs text") local i = 1 local function skip() i = s:find("%S", i) or #s + 1 end local value
	local function text() local out = {} i += 1 while true do local c = s:sub(i, i) assert(c ~= "", "bad JSON") i += 1 if c == '"' then return table.concat(out) elseif c == "\\" then local e = s:sub(i, i) table.insert(out, PLAIN[e] or e) i += 1 else table.insert(out, c) end end end
	function value() skip() local c = s:sub(i, i) if c == '"' then return text() end
		if c == "{" or c == "[" then local out = {} i += 1 skip() while not s:sub(i, i):find("[%]}]") do if c == "{" then skip() local k = text() skip() assert(s:sub(i, i) == ":") i += 1 out[k] = value() else table.insert(out, value()) end skip() if s:sub(i, i) == "," then i += 1 skip() end assert(i <= #s, "bad JSON") end i += 1 return out end
		local word = s:match("^[%w%.%-+]+", i) assert(word, "bad JSON") i += #word if word == "true" then return true elseif word == "false" then return false elseif word == "null" then return nil end return (assert(tonumber(word), "bad JSON")) end
	return value()
end

local game = make("DataModel") local services = {}
for _, n in { "Lighting", "ReplicatedStorage", "ServerStorage", "StarterGui", "Workspace" } do services[n] = make(n) services[n].Parent = game end
local Lighting, workspace = services.Lighting, services.Workspace
local function reset(o, props) for k, v in props do D[o].props[k] = v end end
reset(Lighting, { ClockTime = 9, Brightness = 2, ShadowSoftness = .3, Ambient = Color3.fromHex("#102030"), OutdoorAmbient = Color3.fromHex("#808080"), ExposureCompensation = .25 })
local camera = make("Camera") camera.Parent = workspace reset(camera, { CFrame = { Position = vec(0, 5, 0) } }) reset(workspace, { CurrentCamera = camera })
services.HttpService = JSON services.RunService = { IsRunning = function() return running end }
services.AssetService = { CreateEditableImage = function(_, o) if refuseImage then error("not allowed") end assert(o.Size.X <= 1024) local m = setmetatable({ Size = o.Size }, Image) table.insert(images, m) return m end }
local recordings = {} services.ChangeHistoryService = { TryBeginRecording = function(_, n) table.insert(recordings, n) return #recordings end, FinishRecording = function() end, OnUndo = signal(), OnRedo = signal() }
services.CollectionService = { GetTagged = function(_, t) local out = {} for _, o in game:GetDescendants() do if o:HasTag(t) then table.insert(out, o) end end return out end }
function methods:GetService(n) return assert(services[n], n) end

local widget, button = make("DockWidgetPluginGui"), make("PluginToolbarButton") D[widget].props.Enabled = true
local plugin = { Unloading = signal(), CreateToolbar = function() return { CreateButton = function() return button end } end, CreateDockWidgetPluginGuiAsync = function() return widget end }
local function settings() return { Studio = { Theme = { GetColor = function(_, c) assert(c) return Color3.new() end } } } end
local warnings = {} local function warn(t) table.insert(warnings, t) end

local loaders, cache = {}, {}
local function require(m) assert(m.ClassName == "ModuleScript") if cache[m] == nil then cache[m] = loaders[m.Name](m) end return cache[m] end
local pluginScript
local function loadPlugin(tree)
	local function build(t) local o = make(t.c) o.Name = t.n if t.off then o.Enabled = false end for _, k in t.k do build(k).Parent = o end return o end
	pluginScript = build(tree)
	local thread = coroutine.create(function() loaders.PostFXStudioPlugin(pluginScript) end) local ok, why = coroutine.resume(thread) assert(ok, why)
end
local function tick() local now = waiting waiting = {} for _, t in now do local ok, why = coroutine.resume(t) assert(ok, why) end end
