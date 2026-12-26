-- Sound Desk: hearing, trying and choosing, on the game's own scripts when the kit is there
local TEXT = TEXT or { Config = '-- settings\nreturn {\n\tA = 1,\n\tMINE_HIT_SOUND = "rbxassetid://5", -- a hit\n\tCHOP_SOUND = { "rbxassetid://6", "rbxassetid://7", "rbxassetid://8" },\n\tFARM_POUR_SOUND = "rbxassetid://9",\n\tFARM_POP_SOUND = "rbxassetid://10", -- each crop\n\tBUILD_THUD_VOLUME = 0.45,\n}\n',
	TutorialVoice = '--[[\nVoice\n]]\nreturn {\n\tlines = {\n\t\thello = "", plant = "",\n\t},\n\tblip = "", -- none\n\tvolume = 0.6,\n}\n', Music = 'local TRACKS = {\n\ttitle = "rbxassetid://1", -- t\n\tadventure = "rbxassetid://2",\n\tbattle = "rbxassetid://3",\n}\nlocal VOLUME = { title = 0.6, adventure = 0.4, battle = 0.55 }\n' }
local STEPS = STEPS or function() return { steps = { { id = "hello", say = "Oh! You must be the new keeper.", task = "Say hello" }, { id = "plant", say = "Soil.", task = "Plant" } } } end
START.TimeLength, START.IsLoaded, START.PlaceholderText = 2.5, false, ""
local later, blocked, playable, local_ = {}, {}, true, 0 task.delay = function(s, f) table.insert(later, { s, f }) end
services.ContentProvider = { PreloadAsync = function(_, l, f) task.wait() f(l[1].SoundId, if blocked[l[1].SoundId] then blocked[l[1].SoundId] else Enum.AssetFetchStatus.Success) end }
Enum = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, n) return k .. "." .. n end }) end })
services.SoundService = { PlayLocalSound = function() local_ += 1 end } local picked = {} services.Selection = { Get = function() return picked end }
function methods:Play() assert(self.ClassName == "Sound" and self.Parent == widget, "only heard inside the plugin's window") self.IsPlaying = playable end
services.ReplicatedFirst = make("ReplicatedFirst") services.ReplicatedFirst.Parent = game
local function sound() local found for _, o in widget:GetChildren() do if o.ClassName == "Sound" then assert(not found, "two at once") found = o end end return found end
start() assert(panel("only works in your game's place") and not panel("Farming")) plugin.Unloading:Fire()
for _, o in widget:GetChildren() do o:Destroy() end D[widget].events, cache, studio.ThemeChanged.list, button.Click.list, plugin.Unloading.list = {}, {}, {}, {}, {}

local gc = folder("GameCore", services.ReplicatedStorage) folder("CreatureKit", services.ReplicatedStorage) folder("TurnKit", services.ReplicatedStorage) folder("Town", workspace) folder("Wilds", workspace) local data = folder("Data", gc)
local config, voice = module("Config", gc), module("TutorialVoice", data) config.Source, voice.Source = TEXT.Config, TEXT.TutorialVoice module("TutorialSteps", data, STEPS) local music = make("LocalScript") music.Name, music.Source, music.Parent = "Music", TEXT.Music, services.ReplicatedFirst
START.IsPlaying = false start() widget.Enabled = true assert(not sound() and config.Source == TEXT.Config, "opening plays and changes nothing")
local Sounds = require(pluginScript.Sounds) local list, problems = Sounds.list() assert(#problems == 0, problems[1]) local by, settings_ = {}, 0 for _, e in list do by[e.key] = e assert(e.group ~= "other", `{e.key} has no plain name`) end for _ in TEXT.Config:gmatch("\n%s*[%u_]+_SOUND%s*=") do settings_ += 1 end
-- Presses a button that belongs to one sound
local function on(name, words) for _, o in widget:GetDescendants() do if text(o) == name then for _, b in o.Parent:GetDescendants() do if b.ClassName == "TextButton" and text(b):sub(1, #words) == words then b.Activated:Fire() return end end end end error(`no {words} for {name}`) end
local function type_(words) for _, o in widget:GetDescendants() do if o.ClassName == "TextBox" and D[o].props.PlaceholderText then o.Text = words o.FocusLost:Fire() return end end error("no field") end

-- Every sound can be heard, at the game's speed and loudness; only one at a time
local heard = 0
for _, g in Sounds.GROUPS do if g[1] ~= "other" and panel(g[2]) then press(g[2]) for _, e in list do if e.group == g[1] and e.ids[1] ~= "" then for i, id in e.ids do on(e.name, if #e.ids > 1 then `Play {i}` else "Play") assert(panel("Loading")) tick() local s = sound() assert(s.IsPlaying and s.SoundId == id and s.PlaybackSpeed >= e.low and s.PlaybackSpeed <= e.high and s.Volume == e.volume, e.key) heard += 1 end if #e.ids > 1 then on(e.name, "Play any") tick() assert(table.find(e.ids, sound().SoundId)) end end end end end
press("Mining") on("Pickaxe on rock", "Play") on("Pickaxe on rock", "Stop") tick() assert(not sound() and not panel("Loading"), "stopped before it loaded") on("Pickaxe on rock", "Play") tick() slide("Loudness here", 2 / 3) assert(math.abs(sound().Volume - 1.8) < 0.01) slide("Loudness here", 1 / 3) press("Farming") assert(not sound())
later = {} on("Pouring water", "Play") tick() assert(sound().TimePosition == 1 and #later == 1) later[1][2]() assert(not sound(), "cut short as in the game") on("Pouring water", "Play") tick() on("A crop reaching you", "Play") tick() later[2][2]() assert(sound(), "an old cut doesn't stop the next sound")
playable = false on("A crop reaching you", "Play") tick() assert(local_ == 1 and panel("a copy that Stop can't end")) playable = true

-- Trying another: heard first, then chosen; in the file, the log and the summary
local pop = by.FARM_POP_SOUND.ids[1] on("A crop reaching you", "Try another") type_("a pop") assert(panel("no asset id in that")) type_("https://create.roblox.com/store/asset/123/Pop-5") assert(not panel("Use the new one") and panel("Listen to the new one first")) press("Play the present one") tick() assert(sound().SoundId == pop) blocked["rbxassetid://123"] = "AssetFetchStatus.Failure" press("Play the new one") tick() assert(panel("DOESN'T LOAD") and not sound() and not panel("Use the new one"))
blocked = {} press("Play the new one") tick() assert(sound().SoundId == "rbxassetid://123") editing = false press("Use the new one") assert(panel("Stop the game first") and config.Source == TEXT.Config) editing = true press("Use the new one") assert(panel("The new one is in the game's script")) assert(config.Source:find('FARM_POP_SOUND = "rbxassetid://123"', 1, true))
loaders.ChangeLog = function() local out = {} for what, old, new in services.ServerStorage.WildboundTools.ChangeLog.Source:gmatch("what = (%b\"\"), old = (.-), new = (.-) }") do table.insert(out, { what = what, old = old, new = new, plugin = "Sound Desk", when = "", script = "" }) end return out end
press("Copy summary") local summary for _, o in widget:GetDescendants() do if o.ClassName == "TextBox" then summary = text(o) end end assert(summary:find("FARM_POP_SOUND", 1, true) and summary:find("New: .*rbxassetid://123") and summary:find(pop, 1, true), summary)
press("Put the old one back") assert(config.Source == TEXT.Config and panel("The old one is back") and not panel("Put the old one back"))
on("A crop reaching you", "Try another") type_("123") press("Play the new one") tick() press("Use the new one")

-- One version of several, by a sound selected in the Explorer; a recording for Dr. Fenwick; a music track
press("Wood") on("Axe on wood", "Try another") press("Change 2") press("Take the selected sound") assert(panel("Select a Sound")) local s = make("Sound") s.SoundId = "rbxassetid://456" picked = { s } press("Take the selected sound") press("Play the new one") tick() press("Use the new one") local now = {} for _, e in Sounds.list() do now[e.key] = e end assert(now.CHOP_SOUND.ids[1] == by.CHOP_SOUND.ids[1] and now.CHOP_SOUND.ids[2] == "rbxassetid://456" and now.CHOP_SOUND.ids[3] == by.CHOP_SOUND.ids[3])
press("Dr. Fenwick") assert(panel("Oh! You must be the new keeper") and panel("No recording yet") and not panel("Play")) press("Add a recording") type_("rbxassetid://789") press("Play the new one") tick() press("Use the new one") assert(voice.Source:find('hello = "rbxassetid://789", plant = ""', 1, true), voice.Source)
press("Music") on("Battle music", "Try another") type_("321") press("Play the new one") tick() music.Source = music.Source:gsub('battle = "rbxassetid://%d+"', 'battle = "rbxassetid://77"') press("Use the new one") assert(panel("changed in the script since")) press("Use the new one") assert(music.Source:find('battle = "rbxassetid://321"', 1, true))
assert(select(2, services.ServerStorage.WildboundTools.ChangeLog.Source:gsub("plugin = \"Sound Desk\"", "")) == 6)

-- The check of them all names what doesn't load
blocked["rbxassetid://456"] = "AssetFetchStatus.Failure" press("Check that every sound") tick() assert(panel("1 didn't load") and panel("Axe on wood, version 2")) blocked = {} press("Check that every sound") tick() assert(panel("Every sound loads"))
on("Battle music", "Play") tick() widget.Enabled = false assert(not sound(), "closing the panel stops it") plugin.Unloading:Fire()
return table.concat({ `{settings_} settings, 3 tracks and {#STEPS().steps} lines listed, {heard} sounds heard, 4 changed`, TEXT.Config, config.Source, TEXT.TutorialVoice, voice.Source, TEXT.Music, music.Source }, "\1")
