-- What Claude does with the commands, step by step. Runs inside test.mjs after the plugin has loaded.
local FX = require(game.ServerStorage.PostFXStudio)
local function ask(text) return JSON:JSONDecode(text) end
local function good(text) local r = ask(text) assert(r.ok, r.error) return r end
local function bad(text, words) local r = ask(text) assert(not r.ok and r.error:find(words, 1, true), `wanted "{words}", got {text}`) end
local function effect(class, key) for _, c in Lighting:GetChildren() do if c.ClassName == class and c:HasTag("PostFXPreview") and (not key or D[c].props[key] ~= nil) then return c end end return nil end
local function panel(words) for _, o in widget:GetDescendants() do local t = D[o].props.Text if t and t:find(words, 1, true) then return o end end return nil end
local own = make("BloomEffect") own.Name = "Mine" own.Parent = Lighting own.Enabled = true
local off = make("BlurEffect") off.Name = "Unused" off.Parent = Lighting off.Enabled = false
local function untouched() -- the place's own light is exactly as it was
	assert(Lighting.ClockTime == 9 and Lighting.Brightness == 2 and Lighting.ExposureCompensation == .25 and Lighting.Ambient:ToHex() == "102030", "Lighting was not put back")
	assert(own.Enabled and not off.Enabled and not Lighting:FindFirstChildOfClass("Atmosphere") and #services.CollectionService:GetTagged("PostFXPreview") == 0, "effects were not put back")
end

assert(panel("No look yet")) assert(FX.help():find("FX.film", 1, true)) local s = good(FX.status()) assert(s.look == "none yet" and s.undo == 0 and #s.place.ownEffects == 2) untouched()
-- Mistakes change nothing and say what to do
bad(FX.look("Golden hor"), 'Did you mean "Golden hour"') bad(FX.look("xyzzyplugh"), "Options: Roblox default") bad(FX.look(), "has to be text") bad(FX.set({ blom = 1 }), 'Did you mean "bloom"') bad(FX.set({ bloom = "big" }), "number from 0 to 3") bad(FX.set({ low = "red" }), "#ffb46a") bad(FX.set({ outline = 1 }), "true or false") bad(FX.set(5), "table of settings") bad(FX.set({ moments = { Hot = 1 } }), 'Did you mean "Hit"') bad(FX.set({ bloom = 0 / 0 }), "number") bad(FX.undo(), "nothing to undo") bad(FX.compare(true), "no look yet") bad(FX.open("{}"), "not a PostFX") bad(FX.remove(), "no PostFX") bad(FX.film(3), "Give a function") bad(FX.film(function(r) return r end), "three numbers")
assert(not game.ReplicatedStorage:FindFirstChild("PostFX"), "a mistake must not change the place") untouched()

-- A look, seen in Edit mode and ready for the game
local r = good(FX.look("golden HOUR", { bloom = 1.2 }, "evening <b>")) assert(r.look == "Golden hour" and r.colours == "on" and r.changed.bloom == "1 -> 1.2")
local host = game.ReplicatedStorage.PostFX assert(host.Enabled and host:GetAttribute("UseLut") == true and host:GetAttribute("BaseExposure") == .25 and host:GetAttribute("LutId") == 0)
assert(effect("BloomEffect").Intensity == 1.2 and not own.Enabled and Lighting.ClockTime == 17.35 and math.abs(Lighting.ExposureCompensation - .55) < 1e-6) assert(effect("ColorCorrectionEffect", "ColorLutContent").ColorLutContent.Object.pixels)
for _, o in services.CollectionService:GetTagged("PostFXPreview") do assert(o.Archivable == false, "the preview must not be saved") end
local look = JSON:JSONDecode(host.Look.Settings.Value) assert(look.bloom == 1.2 and look.graded and #look.close == 6 and look.moments.Hit.strength == 1 and look.moments.Hit["in"] == .04)
-- Small steps
r = good(FX.set({ temp = .1, moments = { hit = .5 }, contrast = 9 })) assert(r.changed.temp == "0 -> 0.1" and r.changed.Hit == "1 -> 0.5" and r.notes[1]:find("contrast: 9 was changed to 1", 1, true)) good(FX.set({ contrast = 0 }))
local effects = 0 for _, c in Lighting:GetChildren() do if c:HasTag("PostFXPreview") then effects += 1 end end assert(effects == 6, `{effects} effects: old ones must go`)
local alive = 0 for _, m in images do if not m.dead then alive += 1 end end assert(alive <= 1, "old pictures must be freed")
-- Undo, redo
good(FX.undo()) assert(ask(FX.status()).settings.contrast == 1) good(FX.redo()) s = ask(FX.status()) assert(s.settings.contrast == nil and s.settings.temp == .1 and s.undo == 3 and s.redo == 0 and s.colours.skin:find("#c98f62 -> #", 1, true))
local lut, project = host.Lut.Value, FX.save()
-- Original beside look, moments, LUT test
good(FX.compare(true)) untouched() good(FX.compare(false)) assert(Lighting.ClockTime == 17.35)
good(FX.show("hit")) local flash = effect("ColorCorrectionEffect", "Contrast") assert(flash.Enabled and math.abs(flash.Contrast - .175) < 1e-6) good(FX.show()) assert(not effect("ColorCorrectionEffect", "Contrast")) bad(FX.show("Hot"), "Hit")
good(FX.lutTest()) local px = effect("ColorCorrectionEffect", "ColorLutContent").ColorLutContent.Object.pixels assert(buffer.readu32(px, 0) == 0xffff00ff and buffer.readu32(px, 31 * 1024 * 4) == 0xff00ff00) assert(host.Lut.Value == lut, "the test must not reach the game") good(FX.lutTest(false))
good(FX.set({ flipLut = true })) good(FX.lutTest()) px = effect("ColorCorrectionEffect", "ColorLutContent").ColorLutContent.Object.pixels assert(buffer.readu32(px, 0) == 0xff00ff00) good(FX.lutTest(false)) good(FX.set({ flipLut = false }))
-- Outlines only on tagged objects, nearest first, at most 60
for i = 1, 70 do local m = make("Model") m.Parent = workspace m:AddTag("Outline") D[m].props.at = vec(i, 0, 0) end good(FX.set({ outline = true })) assert(#workspace["PostFX outlines"]:GetChildren() == 60 and workspace["PostFX outlines"]:GetChildren()[1].Adornee == services.CollectionService:GetTagged("Outline")[1]) good(FX.undo()) assert(not workspace:FindFirstChild("PostFX outlines"))
-- Where LUTs or made pictures are missing
refuseLut = true assert(good(FX.set({ temp = .2 })).colours == "sliders") refuseLut = false refuseImage = true assert(good(FX.set({ temp = .3 })).colours == "sliders") refuseImage = false good(FX.set({ temp = .1, useLut = false })) assert(ask(FX.look("Noir")).colours == "sliders", "useLut has to outlast a new look")
good(FX.set({ useLut = true, lutId = "rbxassetid://123" })) assert(effect("ColorCorrectionEffect", "ColorLutContent").ColorLutContent.Uri == "rbxassetid://123") r = good(FX.set({ temp = .5 })) assert(host:GetAttribute("LutId") == 0 and r.notes[1]:find("lutId", 1, true))
-- A made LUT, and a project from the browser app
r = good(FX.film(function(a, b, c) return b, a, c end, "swap")) assert(r.changed.lut:find("Your own", 1, true)) good(FX.set({ lut = "None" })) good(FX.set({ lut = "your own" })) good(FX.open(project)) assert(host.Lut.Value == lut, "a saved look must come back the same")
-- Playtest, reload, older version
running = true bad(FX.set({ bloom = 2 }), "Stop the playtest") running = false
host:SetAttribute("Version", "old") good(FX.set({ rays = .3 })) local newer = game.ReplicatedStorage.PostFX assert(newer ~= host and #game.ReplicatedStorage:GetChildren() == 1) good(FX.undo())
for _, o in services.CollectionService:GetTagged("PostFXPreview") do o:Destroy() end services.ChangeHistoryService.OnUndo:Fire("PostFX: past") assert(effect("BloomEffect").Intensity == 1.2 and math.abs(Lighting.ExposureCompensation - .55) < 1e-6, "opening the place again must not add the exposure twice")
-- The panel shows it, escapes Claude's words, and can undo
tick() assert(panel("Look: Golden hour")) good(FX.set({ rays = .2 }, "x <font>")) tick() assert(panel("x &lt;font&gt;")) panel("Undo").Activated:Fire() assert(ask(FX.status()).settings.rays == .25) panel("Show original").Activated:Fire() untouched() panel("Show look").Activated:Fire() assert(panel("Show original"))
-- Out again, and back with undo
local text = game.ReplicatedStorage.PostFX.Lut.Value panel("Remove").Activated:Fire() untouched() assert(not game.ReplicatedStorage:FindFirstChild("PostFX")) good(FX.undo()) assert(game.ReplicatedStorage.PostFX.Lut.Value == text) good(FX.remove()) untouched()
assert(#recordings > 10 and #warnings == 0) plugin.Unloading:Fire() tick() assert(not game.ServerStorage:FindFirstChild("PostFXStudio"))
return table.concat({ text, project, FX.help() }, "\u{1}")
