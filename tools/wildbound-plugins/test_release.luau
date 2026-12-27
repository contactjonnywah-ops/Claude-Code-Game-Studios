-- Release Check on a place with one of every fault, then on a clean one. FILES: the game's own files when the kit is there, or else small ones.
local FILES = FILES or { Config = 'return {\n\tDATASTORE_NAME = "Profiles_v1", MARKET_DATASTORE = "Market_v2", STUDIO_MODE = "base",\n\tBUILDER_PASS_ID = 0, SHOPKEEPER_PASS_ID = 0, OVERFLOW_PASS_ID = 0,\n\tGEM_PRODUCTS = {},\n\tCHOP_SOUND = { "rbxassetid://6", "rbxassetid://7" },\n}\n', TutorialVoice = 'return {\n\tlines = {\n\t\thello = "",\n\t},\n\tvolume = 0.6,\n}\n',
	Music = 'local TRACKS = {\n\ttitle = "rbxassetid://1",\n\tadventure = "rbxassetid://2",\n\tbattle = "rbxassetid://3",\n}\nlocal VOLUME = { title = 0.6, adventure = 0.4, battle = 0.55 }\n' }
local LOAD = LOAD or { TutorialSteps = function() return { steps = { { id = "hello", say = "Oh!" } } } end, Items = function() return { wheat = { name = "Wheat" } } end, ItemIcons = function() return { sheets = { { image = "rbxassetid://10" } }, get = function(id) return if id == "wheat" then {} else nil end } end, UiArt = function() return { slot = "rbxassetid://11" } end }
local function text(o) local t = D[o].props.Text return if type(t) == "string" then t else "" end
local function shown(o) while o do if D[o].props.Visible == false then return false end o = o.Parent end return true end
local function panel(words) for _, o in widget:GetDescendants() do if shown(o) and text(o):find(words, 1, true) then return o end end return nil end
local function has(words) for _, o in widget:GetDescendants() do if o.ClassName == "TextButton" and shown(o) and text(o) == words then return true end end return false end
local function press(words) for _, o in widget:GetDescendants() do if o.ClassName == "TextButton" and shown(o) and text(o) == words then o.Activated:Fire() return end end error("no button " .. words) end
local function says(words) if not panel(words) then local all = {} for _, o in widget:GetDescendants() do if text(o) ~= "" then table.insert(all, text(o)) end end error(`not said: {words}\n{table.concat(all, "\n")}`) end end
-- The button that follows a line
local function after(line, words) local on for _, o in widget:GetDescendants() do if text(o):find(line, 1, true) then on = true elseif on and o.ClassName == "TextButton" and text(o) == words then o.Activated:Fire() return end end error(`no {words} after {line}`) end
START.Archivable, START.IsLoaded, START.Text = true, false, "" EVENTS.FocusLost = true
local locked = false function methods:SetAttribute(k, v) D[self].props["@" .. k] = v end function methods:GetAttribute(k) return D[self].props["@" .. k] end function methods:CaptureFocus() end
function methods:IsDescendantOf(o) local p = self.Parent while p do if p == o then return true end p = p.Parent end return false end
for _, n in { "ReplicatedFirst", "ServerScriptService", "StarterGui", "StarterPack", "StarterPlayer", "Lighting", "SoundService" } do services[n] = make(n) services[n].Parent = game end
local blocked, asked = {}, 0 services.ContentProvider = { PreloadAsync = function(_, l, f) asked += 1 task.wait() local id = if l[1].ClassName == "Sound" then l[1].SoundId else l[1].Image f(id, blocked[id] or Enum.AssetFetchStatus.Success) end }
Enum = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, n) return k .. "." .. n end }) end })
task.spawn = go game.PlaceId = 7 local chosen services.Selection = { Set = function(_, l) chosen = l end }
local sun = services.Lighting sun.LightingStyle = Enum.LightingStyle.Realistic
local function good() workspace.StreamingEnabled, workspace.StreamingTargetRadius, workspace.StreamingMinRadius, workspace.StreamOutBehavior = true, 768, 384, Enum.StreamOutBehavior.Opportunistic end good()

start() assert(panel("only works in your game's place") and not has("Check")) plugin.Unloading:Fire()
for _, o in widget:GetChildren() do o:Destroy() end D[widget].events, cache, studio.ThemeChanged.list, button.Click.list, plugin.Unloading.list = {}, {}, {}, {}, {}
local gc = folder("GameCore", services.ReplicatedStorage) folder("CreatureKit", services.ReplicatedStorage) folder("TurnKit", services.ReplicatedStorage) local data = folder("Data", gc) for _, n in { "Town", "Wilds", "Outposts", "Mine", "BattleArenas" } do folder(n, workspace) end
local config, voice, change = module("Config", gc), module("TutorialVoice", data), nil config.Source, voice.Source = FILES.Config, FILES.TutorialVoice for name, f in LOAD do module(name, data, f) end
local music = make("LocalScript") music.Name, music.Source, music.Parent = "Music", FILES.Music, services.ReplicatedFirst
loaders.Config = function() local c = CONFIG() if change then change(c) end return c end
local function objects() local n = 0 for _, s in game:GetChildren() do n += #s:GetDescendants() end return n end
local function check() press("Check") assert(has("Cancel")) tick() assert(not has("Cancel") and has("Check")) end
local before = objects() start() widget.Enabled = true assert(asked == 0 and #undo.done == 0, "opening does nothing") check()

-- As the game is now: nothing blocks, the passes are for the user to decide, and what is decided stays decided
says("Nothing here blocks publishing") assert(not panel("couldn't be checked") and panel("The Shopkeeper pass has no id") and panel("There are no gem packs") and panel(BARE or "Every item has a picture") and panel("pictures and sounds load") and panel("Next time you'll see") and panel("under 100 MB"))
local loads = asked after("The Shopkeeper pass has no id", "This is fine") assert(not panel("The Shopkeeper pass has no id") and settingsKept.releaseFine) check() assert(asked == loads * 2 and panel("The same as on 2026-12-27") and not panel("The Shopkeeper pass has no id")) press('Show the 1 marked "This is fine" again') assert(panel("The Shopkeeper pass has no id"))
assert(objects() == before and config.Source == FILES.Config and #undo.done == 0, "it changes nothing")

-- One of every fault
change = function(c) c.STUDIO_MODE, c.DATASTORE_NAME, c.MARKET_DATASTORE, c.BUILDER_PASS_ID, c.OVERFLOW_PASS_ID, c.GEM_PRODUCTS = "hub", "PLAYTEST_7", nil, 5, 5, { [12] = 0 } end
loaders.Items = function() return { wheat = { name = "Wheat" }, odd_thing = { name = "Odd Thing" } } end
workspace:SetAttribute("Hour", 14) folder("BuildTest", workspace) local crate = thing("Model", "Crate", workspace, vec(0, 0, 0)) thing("Model", "Crate", workspace, vec(9, 0, 0)) thing("MeshPart", "Look", crate, vec(0, 0, 0)) local ghost = folder("0 Inn", workspace.Town) ghost.Archivable = false folder("inside", ghost)
workspace.StreamingEnabled, workspace.StreamingTargetRadius, sun.LightingStyle = false, 1024, "LightingStyle.Soft" workspace.StreamOutBehavior = nil
local tools = folder("WildboundTools", services.ServerStorage) local log = module("ChangeLog", tools, function() return { { what = "the pop sound", plugin = "Sound Desk", when = "now", script = "Config", old = "1", new = "2" } } end)
blocked["rbxassetid://" .. FILES.Music:match('title = "rbxassetid://(%d+)"')] = "AssetFetchStatus.Failure" blocked[LOAD.UiArt().slot] = "AssetFetchStatus.TimedOut" check()
for _, words in { "11 things to fix", 'starts in "hub"', 'DATASTORE_NAME is "PLAYTEST_7"', "The market has no name", "same id as the Master Builder pass", "A gem pack isn't written", "attribute Hour (14)", "BuildTest is still in Workspace", '2 objects called "Crate" lie loose', "1 object in Workspace is only a preview", "Streaming is off, and should be on", "distance is 1024, and should be 768", "lighting style is LightingStyle.Soft", "Unloading of far scenery can't be read", "Odd Thing", 'The sound "Title music" doesn\'t load', 'The window picture "slot" took too long', "1 script change was made", "Copy summary for Claude", "6 more than on" } do says(words) end
after('2 objects called "Crate"', "Show") assert(#chosen == 2 and chosen[1].Name == "Crate") crate:Destroy() after('2 objects called "Crate"', "Show") assert(#chosen == 1, "what is gone can't be selected") after("attribute Hour", "Show") assert(chosen[1] == workspace)
press("Copy summary for Claude") local copied for _, o in widget:GetDescendants() do if o.ClassName == "TextBox" then copied = text(o) end end assert(copied:find("the pop sound", 1, true))

-- One check failing hides nothing else; cancelling keeps the list; nothing runs while the game is played
loaders.ItemIcons = function() error("a typing mistake") end change = nil check() assert(panel("Item pictures couldn't be checked") and panel("a typing mistake") and panel("Streaming is off"))
press("Check") press("Cancel") tick() assert(panel("Cancelled. The list below is from the check before") and panel("Streaming is off")) editing = false press("Check") assert(panel("Stop the game first")) editing = true
plugin.Unloading:Fire() return `{loads} pictures and sounds asked for, 20 faults told, nothing changed`
