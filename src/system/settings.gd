class_name Settings
extends RefCounted
## What the player may set, kept between visits, and what it means for the machine.

const FILE := "user://settings.cfg"
## shadow: size of the moon's shadow picture; splits: how many of them; far: metres they reach; soft: how well their edges are blurred;
## detail: how many times as far plants show as on a phone; dots: share of the screen's dots across that are worked out, the rest is filled in; crisp: and sharpened, which costs a little;
## ao: shade in corners; light: light thrown back by things; mist: mist in the light; mirror: things mirrored in water
## What each of these costs is measured by tests/speed.gd.
const LEVELS := {
	"low": { shadow = 2048, splits = 2, far = 32.0, soft = RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, detail = 1.0, dots = .7, crisp = false, smooth = Viewport.SCREEN_SPACE_AA_FXAA, ao = false, light = false, mist = false, mirror = false },
	"medium": { shadow = 4096, splits = 2, far = 45.0, soft = RenderingServer.SHADOW_QUALITY_SOFT_LOW, detail = 1.6, dots = .8, crisp = true, smooth = Viewport.SCREEN_SPACE_AA_SMAA, ao = false, light = false, mist = true, mirror = false },
	"high": { shadow = 4096, splits = 4, far = 90.0, soft = RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, detail = 2.4, dots = 1.0, crisp = true, smooth = Viewport.SCREEN_SPACE_AA_SMAA, ao = true, light = true, mist = true, mirror = true },
}

static var values := { mode = "normal", quality = "medium", scale = 100, fullscreen = true, vsync = true, limit = 0, look = 100, invert = false, rumble = true, sound = 100, music = 100, fps = false }


static func phone() -> bool:
	return OS.has_feature("mobile")


static func read() -> void:
	if phone(): values.merge({ quality = "low", scale = 75, fps = true }, true)
	var f := ConfigFile.new()
	if f.load(FILE) != OK: return
	for k: String in values:
		var v: Variant = f.get_value("settings", k, values[k])
		# a file from another version, or one that was changed by hand
		if typeof(v) == typeof(values[k]): values[k] = v
	if not LEVELS.has(values.quality): values.quality = "medium"


static func write() -> void:
	var f := ConfigFile.new()
	for k: String in values: f.set_value("settings", k, values[k])
	f.save(FILE)


static func level() -> Dictionary:
	return LEVELS[values.quality]


## Everything that is not the world's own business; the world asks level() itself
static func apply(view: Viewport) -> void:
	var l := level()
	# leaves and blades are cut out dot by dot: smoothing by several samples does nothing for them and costs the most of all
	view.msaa_3d = Viewport.MSAA_DISABLED
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if phone() else l.smooth
	var dots := clampf(values.scale / 100.0 * (1.0 if phone() else l.dots), .5, 1.0)
	view.scaling_3d_scale = dots
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if dots < 1.0 and l.crisp and not phone() else Viewport.SCALING_3D_MODE_BILINEAR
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
