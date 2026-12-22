extends Node
## Player options, saved to user://settings.cfg: volumes, display and presentation.

const PATH := "user://settings.cfg"
## Saves from before the game had its name lived in Godot's default folder for the old
## project name; they're copied across once (the old folder is left as it was).
const OLD_USER_DIR := "app_userdata/Wrestle (working title)"
const OLD_SAVES := ["settings.cfg", "created_wrestlers.json", "unlocks.json", "career.json"]
## Marks a settings file whose graphics quality was picked to suit the graphics chip. Versions up to 1.09
## didn't do that: they wrote down High for everyone, whichever option was changed.
const QUALITY_PICKED := "quality_picked"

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
var high_quality := true    ## graphics: haze, ambient occlusion and 4x MSAA at full resolution (see read())

var _started := false
var _shadows: int = ProjectSettings.get_setting_with_override("rendering/lights_and_shadows/positional_shadow/soft_shadow_filter_quality")

signal changed


func _ready() -> void:
	start()
	apply()


## Reads the options, and settles those that the engine's shaders depend on. ShaderWarmup calls this long before
## _ready(), because no shader may be made before that.
func start() -> void:
	if _started:
		return
	_started = true
	_copy_old_saves()
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		cfg.clear()
	read(cfg, RenderingServer.get_video_adapter_type())
	if DevTools.has_arg("low"):
		high_quality = false      # for this run only
	# headless runs (tests, soak) never want entrances or replays slowing them down
	if DisplayServer.get_name() == "headless":
		entrances = false
		replays = false
	_apply_to_shaders()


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
	written().save(PATH)


## The options as a settings file.
func written() -> ConfigFile:
	var cfg := ConfigFile.new()
	for key in _keys():
		cfg.set_value("options", key, get(key))
	cfg.set_value("options", QUALITY_PICKED, true)
	return cfg


## Take over the options in a settings file; what isn't in there keeps its default. On a chip that is too
## slow for High, the graphics are Low until a file says that the player has seen that and wants High.
func read(cfg: ConfigFile, chip: RenderingDevice.DeviceType) -> void:
	for key in _keys():
		set(key, cfg.get_value("options", key, get(key)))
	if not cfg.get_value("options", QUALITY_PICKED, false) and not runs_high(chip):
		high_quality = false


## High needs a graphics card. A chip built into the processor shares its memory and its power, and a
## virtual or software one is slower still. OTHER means that the driver doesn't say (or no window).
static func runs_high(chip: RenderingDevice.DeviceType) -> bool:
	return chip in [RenderingDevice.DEVICE_TYPE_DISCRETE_GPU, RenderingDevice.DEVICE_TYPE_OTHER]


func apply() -> void:
	_bus("Music", music_volume)
	_bus("SFX", sfx_volume)
	_bus("Crowd", crowd_volume)
	if DisplayServer.get_name() != "headless":
		var now := DisplayServer.window_get_mode()
		var mode := window_mode_for(now, fullscreen)
		if mode != now:
			DisplayServer.window_set_mode(mode)
		# low quality: no MSAA, and the 3D picture drawn at 3/4 size and upscaled (FSR)
		var root := get_tree().root
		root.msaa_3d = Viewport.MSAA_4X if high_quality else Viewport.MSAA_DISABLED
		root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if high_quality else Viewport.SCALING_3D_MODE_FSR
		root.scaling_3d_scale = 1.0 if high_quality else 0.75
		_apply_to_shaders()
	changed.emit()


## The part of the graphics quality that shaders and pipelines are made for. Changing it later throws away what has been
## compiled, and the picture stops while that is made again.
func _apply_to_shaders() -> void:
	if DisplayServer.get_name() == "headless":
		return
	# the engine prepares its pipelines for the level in the project settings, whatever the window really uses: where
	# they differ, everything is compiled again at the moment it is first seen
	ProjectSettings.set_setting("rendering/anti_aliasing/quality/msaa_3d",
		Viewport.MSAA_4X if high_quality else Viewport.MSAA_DISABLED)
	var shadows := RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if high_quality else RenderingServer.SHADOW_QUALITY_SOFT_LOW
	if shadows != _shadows:      # setting it throws all finished pipelines away, even when nothing changes
		_shadows = shadows
		RenderingServer.positional_soft_shadow_filter_set_quality(shadows)
	# light that shines through the skin takes passes of its own over the whole picture
	RenderingServer.sub_surface_scattering_set_quality(RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_LOW if high_quality
		else RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_DISABLED)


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
