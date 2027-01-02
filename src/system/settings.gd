class_name Settings
extends RefCounted
## What the player may set, kept between visits, and what it means for the machine.

const FILE := "user://settings.cfg"
## What each choice for the picture stands for. What they cost is measured by tests/speed.gd.
## shadow: size of the moon's shadow picture; splits: how many of them; far: metres they reach; soft: how well their edges are blurred;
## detail: how many times as far plants show as on a phone; smooth: how edges are smoothed
const PICKS := {
	"shadows": {
		"low": { shadow = 2048, splits = 2, far = 32.0, soft = RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW },
		"medium": { shadow = 4096, splits = 2, far = 45.0, soft = RenderingServer.SHADOW_QUALITY_SOFT_LOW },
		"high": { shadow = 4096, splits = 4, far = 90.0, soft = RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM } },
	"plants": { "low": { detail = 1.0 }, "medium": { detail = 1.6 }, "high": { detail = 2.4 } },
	"edges": { "off": { smooth = Viewport.SCREEN_SPACE_AA_DISABLED }, "fast": { smooth = Viewport.SCREEN_SPACE_AA_FXAA }, "fine": { smooth = Viewport.SCREEN_SPACE_AA_SMAA } },
}
## All of them at once. scale: share of the screen's dots across that are worked out, the rest is filled in;
## ao: shade in corners; light: light thrown back by things; mist: mist in the light; mirror: things mirrored in water
const LEVELS := {
	"low": { scale = 70, shadows = "low", plants = "low", edges = "fast", ao = false, light = false, mist = false, mirror = false },
	"medium": { scale = 80, shadows = "medium", plants = "medium", edges = "fine", ao = false, light = false, mist = true, mirror = false },
	"high": { scale = 100, shadows = "high", plants = "high", edges = "fine", ao = true, light = true, mist = true, mirror = true },
}
const OWN := "own"         ## the level once something in it was changed by hand
const CRISP := 75          ## from this scale on what is filled in is sharpened too, which costs a little
const PLAIN_VIEW := 52     ## degrees from top to bottom: how the scenes and the killing blows are filmed

static var values := { mode = "normal", quality = "medium", scale = 80, shadows = "medium", plants = "medium", edges = "fine", ao = false, light = false, mist = true, mirror = false,
	bright = 100, contrast = 100, grain = 100, rim = 100, bars = "fights", view = PLAIN_VIEW, blood = "full",
	fullscreen = true, vsync = true, limit = 0, look = 100, invert = false, rumble = true, sound = 100, music = 100, fps = false }


static func phone() -> bool:
	return OS.has_feature("mobile")


static func read() -> void:
	_load()
	if tested(): choose(OS.get_environment("QUALITY") if OS.has_environment("QUALITY") else "low")


## Whether a script from tests/ runs the game and nobody plays it. Then it is on Low, so that one can watch it run
static func tested() -> bool:
	return Engine.get_main_loop() != null and Engine.get_main_loop().get_script() != null


static func _load() -> void:
	if phone(): choose("low"); values.merge({ scale = 75, fps = true }, true)
	var f := ConfigFile.new()
	if f.load(FILE) != OK: return
	for k: String in values:
		var v: Variant = f.get_value("settings", k, values[k])
		# a file from another version, or one that was changed by hand
		if typeof(v) == typeof(values[k]): values[k] = v
	_mend()
	# a file from before the parts of a level could be chosen one by one
	if not f.has_section_key("settings", "shadows") and not phone(): choose(values.quality)


## Words nobody knows become the usual ones
static func _mend() -> void:
	if not LEVELS.has(values.quality) and values.quality != OWN: choose("medium")
	for k: String in PICKS:
		if not PICKS[k].has(values[k]): values[k] = LEVELS.medium[k]
	if not values.bars in ["off", "fights", "always"]: values.bars = "fights"
	if not values.blood in ["off", "less", "full"]: values.blood = "full"


## One of the levels, with all that belongs to it
static func choose(quality: String) -> void:
	values.quality = quality; values.merge(LEVELS.get(quality, {}), true)


## Sets one value. A part of a level that is changed by hand makes it his own
static func put(k: String, v: Variant) -> void:
	if k == "quality": choose(v); return
	values[k] = v
	if LEVELS.low.has(k):
		values.quality = OWN
		for q: String in LEVELS:
			if LEVELS[q].keys().all(func(n: String) -> bool: return LEVELS[q][n] == values[n]): values.quality = q


## A test leaves the player's own file alone
static func write() -> void:
	if tested(): return
	var f := ConfigFile.new()
	for k: String in values: f.set_value("settings", k, values[k])
	f.save(FILE)


static func level() -> Dictionary:
	var l := { ao = values.ao, light = values.light, mist = values.mist, mirror = values.mirror }
	for k: String in PICKS: l.merge(PICKS[k][values[k]])
	return l


## How the film is developed: what the film shader takes
static func film() -> Dictionary:
	return { iris = .78 + (values.bright - 100) / 100.0 * 1.6, gamma = 1.42 * values.contrast / 100.0, grain = .035 * values.grain / 100.0, edge = .26 * values.rim / 100.0 }


## Everything that is not the world's own business; the world asks level() itself
static func apply(view: Viewport) -> void:
	var l := level()
	# leaves and blades are cut out dot by dot: smoothing by several samples does nothing for them and costs the most of all
	view.msaa_3d = Viewport.MSAA_DISABLED
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if phone() else l.smooth
	var dots := clampf(values.scale / 100.0, .5, 1.0)
	view.scaling_3d_scale = dots
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if dots < 1.0 and values.scale >= CRISP and not phone() else Viewport.SCALING_3D_MODE_BILINEAR
	RenderingServer.directional_shadow_atlas_set_size(l.shadow, not phone())
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW if phone() else l.soft)
	RenderingServer.environment_set_ssr_half_size(true)
	Engine.max_fps = values.limit
	AudioServer.set_bus_volume_linear(0, values.sound / 100.0)
	var m := AudioServer.get_bus_index("Music")
	if m >= 0: AudioServer.set_bus_volume_linear(m, values.music / 100.0)
	if DisplayServer.get_name() == "headless": return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values.vsync else DisplayServer.VSYNC_DISABLED)
	if OS.has_feature("pc") and not OS.has_feature("editor"):
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if values.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want: DisplayServer.window_set_mode(want)


## A knock in the hand: the controller, or the phone
static func rumble(weak: float, strong: float, seconds: float) -> void:
	if not values.rumble: return
	if phone(): Input.vibrate_handheld(int(seconds * 500))
	for d in Input.get_connected_joypads(): Input.start_joy_vibration(d, weak, strong, seconds)
