extends Node
## Makes the shaders of the 3D picture on another thread, from the first moment of the start on. Without it the first
## frame that has 3D in it makes all of them at once, and the window stands still for a second and a half, or for four
## if they have never been compiled on this computer.
##
## The loading screen (ui/boot.gd) waits for is_done(). The engine may then still be compiling what it didn't find in its
## cache; PoolIdle tells when that is over. Build the 3D scene after that, never before: a material whose shader is
## still being compiled stops the whole window until it is there.
##
## This has to be the next autoload after Settings: some options have to be settled before the first shader is made,
## and after that every moment counts. It must not name a class that preloads models or textures, for the same reason.

## Everything in the picture behind the menu, but for the wrestlers' skin and clothes. A shader that is missing here is
## made on the main thread when it is first needed, and the picture stops for that long.
const MENU: PackedStringArray = ["fx/wrestler_hair", "fx/wrestler_eyes", "fx/wrestler_mouth", "fx/wrestler_lashes",
	"arena/crowd", "ring/canvas", "ring/rope", "arena/surface", "arena/lamp_beam", "arena/lamp_flare", "arena/led_board",
	"arena/led_meter", "arena/sign", "arena/house_light", "arena/titantron", "fx/headliners", "fx/crt"]
const MATCH: PackedStringArray = ["fx/impact", "fx/shockwave", "fx/vhs"]
## What not every session shows. Taking these from the cache costs each start a moment, so they wait until they are
## seen. Only the first start makes them, to fill the caches.
const RARE: PackedStringArray = ["fx/quetzal_crest", "fx/overclock_optic", "fx/title_belt", "arena/water", "arena/flame",
	"arena/sunset"]
## Says what the caches have been filled for, a line for each. It is lost together with them.
const NOTE := "user://shader_cache/prepared"

var first_time := false                ## this version hasn't been on this graphics chip yet, so nothing is compiled
var total := 0
var made := 0                          ## how many of them the other thread has made so far
var _task := -1
var _shaders: Array[Shader] = []       # keeps them alive until the first material uses them


func _init() -> void:
	if DisplayServer.get_name() == "headless":
		return
	Settings.start()
	if works():
		start()
	else:
		first_time = not _here() in _prepared()      # nothing to do ahead here, but the loading screen can say so


## Not without a picture (tests, soaks), nor with the simpler renderer that old graphics chips get.
func works() -> bool:
	return DisplayServer.get_name() != "headless" and RenderingServer.get_current_rendering_method() == "forward_plus"


## Make the shaders for the graphics quality in the settings.
func start() -> void:
	_end()
	first_time = not _here() in _prepared()
	made = 0
	_shaders.clear()
	var paths := MENU + MATCH + (RARE if first_time else PackedStringArray())
	# Skin and clothes come last. The engine lets nobody draw while it reads a shader, and these take longest: the title
	# is up sooner when it has to wait for a small one.
	paths.append_array(["fx/wrestler_gear", "fx/wrestler_body"] if Settings.high_quality
		else ["fx/wrestler_gear_low", "fx/wrestler_body_low"])
	# reading them takes no time, they are only text so far (and on the engine's threads that would leak at exit)
	for path in paths:
		_shaders.append(load("res://%s.gdshader" % path))
	total = _shaders.size()
	if Settings.high_quality:
		# Skin that scatters light needs more variants of every shader there is. The engine switches them on in the first
		# frame that shows such skin, for all shaders at once. This call switches them on as well, and with an empty mesh
		# it does nothing else. It comes before the thread starts, so that the two never work on the same shader.
		var nothing := ArrayMesh.new()
		RenderingServer.bake_render_uv2(nothing.get_rid(), [], Vector2i(4, 4))
	_task = WorkerThreadPool.add_task(_make, true, "shaders")
	set_process(true)


func is_done() -> bool:
	return made == total


func progress() -> float:
	return 1.0 if total == 0 else float(made) / total


## Everything has been compiled: the next start will find it in the caches.
func remember() -> void:
	if not first_time:
		return
	first_time = false
	var lines := _prepared()
	lines.append(_here())
	var note := FileAccess.open(NOTE, FileAccess.WRITE)
	if note:
		note.store_string("\n".join(lines))


func _prepared() -> PackedStringArray:
	return FileAccess.get_file_as_string(NOTE).split("\n", false) if FileAccess.file_exists(NOTE) else PackedStringArray()


## What the compiled shaders depend on. An update of the graphics driver makes its caches worthless, and changes the id.
## (With Direct3D 12 it's another one after each restart of the computer, so that one is no use. OpenGL has none.)
func _here() -> String:
	var device := RenderingServer.get_rendering_device()
	var vulkan := device and RenderingServer.get_current_rendering_driver_name() == "vulkan"
	return ", ".join(PackedStringArray([ProjectSettings.get_setting("application/config/version"),
		RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version(),
		device.get_device_pipeline_cache_uuid() if vulkan else "",
		"High" if Settings.high_quality else "Low"]))


# One thread only: the driver takes shaders one at a time, and more threads would only keep the picture from moving.
func _make() -> void:
	for shader in _shaders:
		shader.get_rid()               # this makes the engine compile it, or read it from its cache
		made += 1


func _process(_delta: float) -> void:
	if _task < 0 or WorkerThreadPool.is_task_completed(_task):
		_end()


## The game ends, maybe while the engine is still compiling. Godot 4.7 would never get to the end if more jobs of low
## priority are queued than it does at a time: threads with nothing to do go to sleep without signing off. That queue is
## first in, first out, so it's empty as soon as it has got to an empty job of ours.
func _exit_tree() -> void:
	_end()
	WorkerThreadPool.wait_for_task_completion(WorkerThreadPool.add_task(func() -> void: pass, false, "last in the queue"))


func _end() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	set_process(false)
