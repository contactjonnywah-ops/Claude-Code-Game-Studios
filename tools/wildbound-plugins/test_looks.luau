-- Zone Look Studio on the game's real data (KIT): the preview against the game's own ZoneSky, the panel, saving, and putting back
start() assert(panel("only works in your game's place") and not panel("Start the preview")) plugin.Unloading:Fire()
for _, o in widget:GetChildren() do o:Destroy() end cache, studio.ThemeChanged.list, button.Click.list, plugin.Unloading.list = {}, {}, {}, {}
local READ = { ZoneLooks = READ_ZoneLooks, DayCycle = READ_DayCycle }
local gc = folder("GameCore", services.ReplicatedStorage) folder("CreatureKit", services.ReplicatedStorage) folder("TurnKit", services.ReplicatedStorage) folder("Town", workspace) folder("Wilds", workspace) local data = folder("Data", gc)
for _, n in { "Mainland", "WildZones", "ZoneLooks", "DayCycle" } do module(n, data, READ[n] or REAL[n]).Source = TEXT[n] or "" end
local before = snap() start() widget.Enabled = true assert(not apart(before, snap()) and #sun:GetChildren() == 3 and #services.ServerStorage:GetChildren() == 0, "opening changes nothing")

-- The game's own script, running in the same light
local beat, skyScript, realWait = signal(), SKY, task.wait services.RunService.Heartbeat = beat services.ContentProvider = { PreloadAsync = function() end } services.Players = { LocalPlayer = { GetAttribute = function() end, GetAttributeChangedSignal = function() return signal() end } } START.CameraType = "CameraType.Custom"
workspace:SetAttribute("Island", false) camera.CFrame = CFrame.new(300, 100, 900)
press("Start the preview") tick(1) assert(panel("The preview is on") and sun:FindFirstChildOfClass("Sky").Archivable == false) local note = services.ServerStorage.WildboundTools.LookBefore assert(note:GetAttribute("Lighting_Brightness") == 2.6 and note:GetAttribute("Sky_SkyboxFt") == nil)
local kept, theirs = waiting, {} waiting = {} go(skyScript) waiting = {} -- (its slow loops aren't needed)
local map, spots, borders, checked = REAL.Mainland(), {}, 0, 0
for i = 1, 60 do local a, r = i * 2.4, 600 + (i * 977) % 6400 table.insert(spots, vec(math.cos(a) * r, 90, math.sin(a) * r)) end
for i, at in spots do if map.zoneAt(at.X, at.Z) then local hour = (i * 3.7) % 24 workspace:SetAttribute("Hour", hour)
	camera.CFrame = CFrame.new(at) sun.ClockTime = hour for _ = 1, 160 do beat:Fire(0.5) end local game_ = snap()
	for k, v in { Brightness = 77, ClockTime = 1, ExposureCompensation = 9 } do sun[k] = v end terrain.WaterColor = Color3.new(0, 0, 0) sun:FindFirstChildOfClass("Atmosphere").Density = 0.9
	slide("Hour", hour / 24) waiting = {} for _, t in kept do table.insert(waiting, t) end tick(1) kept = waiting waiting = {}
	local mine = snap() local exact = sun.ClockTime workspace:SetAttribute("Hour", exact) for _ = 1, 3 do beat:Fire(0) end game_ = snap() -- the slider goes in tenths of an hour
	local why = apart(game_, mine, 0.01) assert(not why, `{math.floor(at.X)}, {math.floor(at.Z)} at {exact}: {why}`) checked += 1 if mine["Sky.SkyboxFt"] ~= "rbxassetid://" .. READ_ZoneLooks().zones[map.zoneAt(at.X, at.Z)].sky[1] then borders += 1 end end end
assert(checked > 30 and borders > 3, `{checked} spots, {borders} on borders`) beat.list = {} waiting = kept

-- The panel: a fixed zone, swapping, warnings, before and after
press("Whisperwood") tick(1) assert(panel("Swap with")) assert(terrain.WaterColor:ToHex() == "2f7f80") press("Mistmarsh") tick(1) press("Swap with Whisperwood") tick(1) assert(terrain.WaterColor:ToHex() == "2f7f80" and panel("Swap with Mistmarsh")) press("Day") tick(1) press("Air") assert(panel("Fog thickness: 0.48") and panel("No changes yet"))
slide("Fog thickness", 0.3) slide("Clear air before the fog, in studs", 0.5) tick(3) assert(panel("Thinner fog can show") and panel("Whisperwood: Fog thickness: 0.48 to 0.3") and panel("Save 2 changes")) local air = sun:FindFirstChildOfClass("Atmosphere") assert(math.abs(air.Density - 0.3) < 1e-6)
press("Showing: with my changes") tick(2) assert(math.abs(air.Density - 0.48) < 1e-6) press("Showing: as saved") tick(2) assert(math.abs(air.Density - 0.3) < 1e-6)
press("Light") press("Sunlight colour") local code for _, o in widget:GetDescendants() do if o.ClassName == "TextBox" and text(o) == "#F6EDC4" then code = o end end code.Text = " 80c0ff " code.FocusLost:Fire() tick(3) assert(sun.ColorShift_Top:ToHex() == "80c0ff" and panel("#80C0FF") and panel("Hue: 210")) slide("Lightness", 0.5) tick(2) assert(sun.ColorShift_Top:ToHex() == "406080", sun.ColorShift_Top:ToHex())
press("Glow") assert(panel("It has the usual glow")) slide("Glow strength", 0.5) tick(3) assert(panel("Whisperwood: its own glow: not set to { Intensity = 1, Size = 40, Threshold = 1.5 }"))
press("Floating motes") assert(panel("Kind 2")) local two = panel("Kind 2").Parent slide("Falling or rising", 0.75) tick(3) assert(panel("Kind 1, Falling or rising: not set to 0.5") or panel("Falling or rising: not set to 0.5")) local cloud = workspace.WildboundLookMotes assert(not cloud.Archivable and #cloud:GetChildren() == 2 and cloud:GetChildren()[1].Acceleration.Y == 0.5)
press("Time of day") assert(panel("By day a zone shows")) press("Dusk") tick(1) assert(panel("What dusk does, in every zone") and panel("Times: 0.85")) slide("Times", 0.5) tick(3) assert(panel("Every zone at dusk: Sun strength, Times: 0.85 to 1.5"))

-- Saving: only those values, once in the log for each zone or hour, and back again
press("Save ") local a, b = data.ZoneLooks.Source, data.DayCycle.Source assert(panel("Saved 6 changes") and panel("No changes yet"), text(panel("aved") or panel("Nothing"))) local log = services.ServerStorage.WildboundTools.ChangeLog.Source assert(select(2, log:gsub("when = ", "")) == 2)
loaders.ChangeLog = function() return { { what = "forest looks", plugin = "Zone Look Studio", when = "now", script = "s", old = "a", new = "b" } } end press("Copy summary for Claude") local box for _, o in widget:GetDescendants() do if o.ClassName == "TextBox" and D[o].props.focused then box = o end end assert(box.SelectionStart == 1 and box.Text:find("1. forest looks (Zone Look Studio", 1, true))
press("Take the last save back") assert(data.ZoneLooks.Source == TEXT.ZoneLooks and data.DayCycle.Source == TEXT.DayCycle and panel("taken back"))
press("Air") slide("Fog thickness", 0.9) tick(3) data.ZoneLooks.Source = TEXT.ZoneLooks:gsub("Density = 0.48", "Density = 0.47") press("Save 1 change") assert(panel("has been changed since") and not data.ZoneLooks.Source:find("Density = 0.9,", 1, true)) data.ZoneLooks.Source = TEXT.ZoneLooks press("Forget my changes") tick(1) assert(panel("Your changes are gone") and math.abs(air.Density - 0.48) < 0.3)

-- Putting back: by the button, on closing, after an undo, after a failure, and in a place saved with a preview on
press("Put everything back") tick() assert(not apart(before, snap()) and #sun:GetChildren() == 3 and not workspace:FindFirstChild("WildboundLookMotes") and not services.ServerStorage.WildboundTools:FindFirstChild("LookBefore") and not panel("Tune"))
air.Density = 0.3 services.ChangeHistoryService.OnUndo:Fire() tick() assert(air.Density == 0.36, "an undo brought back a preview's value") air.Density = 0.777 services.ChangeHistoryService.OnUndo:Fire() tick() assert(air.Density == 0.777, "not a preview's value: left alone") air.Density = 0.36
press("Start the preview") tick(2) widget.Enabled = false tick() assert(not apart(before, snap())) widget.Enabled = true press("Start the preview") tick(1) terrain.WaterColor = nil tick(1) assert(panel("The preview stopped") and not apart(before, snap())) editing = false press("Start the preview") assert(panel("Stop the game first")) editing = true
press("Start the preview") tick(2) widget.Enabled = true local left = services.ServerStorage.WildboundTools.LookBefore:Clone() plugin.Unloading:Fire() tick() assert(not apart(before, snap()))
for _, o in widget:GetChildren() do o:Destroy() end cache, studio.ThemeChanged.list, button.Click.list, plugin.Unloading.list = {}, {}, {}, {} D[widget].events = {} widget.Enabled = false left.Parent = services.ServerStorage.WildboundTools sun.Brightness, air.Haze = 1.1, 4 start() assert(widget.Enabled and panel("saved while a preview was on") and not panel("Start the preview")) press("Put the light back") assert(not apart(before, snap()) and panel("Start the preview")) plugin.Unloading:Fire()
return table.concat({ `{checked} spots like the game's own sky, {borders} of them between zones`, a, b, log }, "\1")
