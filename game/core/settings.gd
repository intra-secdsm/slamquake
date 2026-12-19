extends Node
## Player options, saved to user://settings.cfg: volumes, display and presentation.

const PATH := "user://settings.cfg"
## Saves from before the game had its name lived in Godot's default folder for the old
## project name; they're copied across once (the old folder is left as it was).
const OLD_USER_DIR := "app_userdata/Wrestle (working title)"
const OLD_SAVES := ["settings.cfg", "created_wrestlers.json", "unlocks.json", "career.json"]

var music_volume := 0.8
var sfx_volume := 1.0
var crowd_volume := 0.8
var fullscreen := false
var crt := true             ## CRT filter on the menus
var entrances := true       ## wrestler entrances before matches
var replays := true         ## instant replay of the finish
var ragdoll_falls := true    ## sampled once when each match creates its wrestlers
var reduce_shake := false
var reduce_flashes := false
## graphics: haze, ambient occlusion and 4x MSAA at full resolution. Phones and TV boxes start on Low.
var high_quality := not OS.has_feature("mobile")

signal changed


func _ready() -> void:
	_copy_old_saves()
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for key in _keys():
			set(key, cfg.get_value("options", key, get(key)))
	# headless runs (tests, soak) never want entrances or replays slowing them down
	if DisplayServer.get_name() == "headless":
		entrances = false
		replays = false
	apply()


func _copy_old_saves() -> void:
	for godot_dir in ["godot", "Godot"]:
		copy_old_saves(OS.get_data_dir().path_join(godot_dir).path_join(OLD_USER_DIR), "user://")


## Copy each save in `old_dir` that `new_dir` doesn't have. A save in `new_dir` that was
## caught mid-replacement (only its complete temporary file is there) is newer than anything
## in the old folder: it is put in place first, and the old copy is left out.
static func copy_old_saves(old_dir: String, new_dir: String) -> void:
	if not DirAccess.dir_exists_absolute(old_dir):
		return
	for f: String in OLD_SAVES:
		var to := new_dir.path_join(f)
		SaveFile.recover(to)
		if FileAccess.file_exists(old_dir.path_join(f)) and not FileAccess.file_exists(to):
			DirAccess.copy_absolute(old_dir.path_join(f), ProjectSettings.globalize_path(to))


func save() -> void:
	var cfg := ConfigFile.new()
	for key in _keys():
		cfg.set_value("options", key, get(key))
	cfg.save(PATH)


func apply() -> void:
	_bus("Music", music_volume)
	_bus("SFX", sfx_volume)
	_bus("Crowd", crowd_volume)
	if DisplayServer.get_name() != "headless":
		# Android always runs fullscreen: the window can't be switched
		if not OS.has_feature("mobile"):
			var now := DisplayServer.window_get_mode()
			var mode := window_mode_for(now, fullscreen)
			if mode != now:
				DisplayServer.window_set_mode(mode)
		_apply_3d_scaling()
	changed.emit()


## Low quality: no MSAA, and the 3D picture drawn smaller and upscaled. On a phone the scale
## follows the screen height, so this runs again when the screen changes size (rotating, or
## a foldable switching screens).
func _apply_3d_scaling() -> void:
	var root := get_tree().root
	if not root.size_changed.is_connected(_apply_3d_scaling):
		root.size_changed.connect(_apply_3d_scaling)
	root.msaa_3d = Viewport.MSAA_4X if high_quality else Viewport.MSAA_DISABLED
	var low := low_quality_scaling(OS.has_feature("mobile"), RenderingServer.get_current_rendering_method(),
		DisplayServer.window_get_size().y)
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if high_quality else low["mode"]
	root.scaling_3d_scale = 1.0 if high_quality else low["scale"]


## Phones and TV boxes draw the 3D picture on Low at about this many lines, whatever the
## screen: the GPU's time goes with the pixel count, and a big phone screen has far more
## lines than a 1080p TV.
const MOBILE_LOW_LINES := 720.0

## How Low draws the 3D picture on a screen `screen_height` pixels tall. Desktop: 3/4 size,
## upscaled with FSR. Phones and TV boxes: MOBILE_LOW_LINES lines (2/3 size on a 1080p TV),
## never more than the screen has. The Compatibility renderer (used on Android) only upscales
## bilinearly.
static func low_quality_scaling(mobile: bool, rendering_method: String, screen_height: int) -> Dictionary:
	var fsr := rendering_method != "gl_compatibility"
	var scale := 0.75
	if mobile:
		scale = minf(MOBILE_LOW_LINES / screen_height, 1.0) if screen_height > 0 else 2.0 / 3.0
	return {"scale": scale,
		"mode": Viewport.SCALING_3D_MODE_FSR if fsr else Viewport.SCALING_3D_MODE_BILINEAR}


## The window mode the fullscreen option asks for, given the mode the window is in. Only
## going into or out of fullscreen changes it: a window the player maximized stays maximized
## when some other option is changed (apply() runs on every change).
static func window_mode_for(now: DisplayServer.WindowMode, want_fullscreen: bool) -> DisplayServer.WindowMode:
	var is_fullscreen := now in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	if want_fullscreen:
		return now if is_fullscreen else DisplayServer.WINDOW_MODE_FULLSCREEN
	return DisplayServer.WINDOW_MODE_WINDOWED if is_fullscreen else now


func _keys() -> Array[String]:
	return ["music_volume", "sfx_volume", "crowd_volume", "fullscreen", "crt", "entrances", "replays", "high_quality",
		"ragdoll_falls", "reduce_shake", "reduce_flashes"]


static func _bus(bus_name: String, linear: float) -> void:
	var i := AudioServer.get_bus_index(bus_name)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus_name)
		AudioServer.set_bus_send(i, "Master")
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(linear, 0.0001)))
	AudioServer.set_bus_mute(i, linear <= 0.001)
