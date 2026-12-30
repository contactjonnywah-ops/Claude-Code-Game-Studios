class_name Settings
extends RefCounted
## What the player may set, kept between visits, and what it means for the machine.

const FILE := "user://settings.cfg"
## shadow: size of the moon's shadow picture; splits: how many of them; far: metres they reach;
## detail: how many times as far plants show as on a phone; ssaa: edges smoothed that many times
const LEVELS := {
	"low": { shadow = 2048, splits = 2, far = 40.0, detail = 1.0, msaa = Viewport.MSAA_DISABLED, ao = false, light = false, mist = false, mirror = false },
	"medium": { shadow = 4096, splits = 4, far = 45.0, detail = 1.6, msaa = Viewport.MSAA_DISABLED, ao = true, light = false, mist = true, mirror = false },
	"high": { shadow = 8192, splits = 4, far = 110.0, detail = 2.4, msaa = Viewport.MSAA_4X, ao = true, light = true, mist = true, mirror = true },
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
	view.msaa_3d = l.msaa
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if phone() else Viewport.SCREEN_SPACE_AA_SMAA
	view.scaling_3d_scale = clampf(values.scale / 100.0, .5, 1.0)
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if values.scale < 100 and not phone() else Viewport.SCALING_3D_MODE_BILINEAR
	RenderingServer.directional_shadow_atlas_set_size(l.shadow, not phone())
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH if values.quality == "high" else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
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
