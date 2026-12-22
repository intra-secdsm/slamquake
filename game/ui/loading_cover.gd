class_name LoadingCover
extends CanvasLayer
## The box-art title, drawn over everything while the game loads: the same picture as the
## engine's boot splash, so it carries straight on from it. Once start() is called it stays
## up until frames come smoothly (the new scene has built and its shaders are ready), but
## at most MAX_SHOW seconds, then fades away and frees itself.

const SPLASH := preload("res://ui/splash.png")
const BG := Color(0.039, 0.0, 0.078)
const MAX_SHOW := 3.0          # a machine that is never that quick isn't kept waiting for it
const SMOOTH_FRAMES := 4       # this many quick frames in a row means loading is over; the menu looks right from its second one
const FADE := 0.3

var shown := 0.0
var strip: LoadingStrip
var _running := false
var _smooth := 0
var _fading := false
var _root: Control
var _files: Array[Resource] = []


func _init() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	var art := TextureRect.new()
	art.texture = SPLASH
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(art)
	strip = LoadingStrip.new()
	_root.add_child(strip)


## Start the clock: from here on, wait for smooth frames, then fade. `files` are kept in memory
## until the cover goes, for the new scene to find them there.
func start(files: Array[Resource] = []) -> void:
	_files = files
	_running = true


## Whoever presses a key or pushes a stick now can't see yet what it would do.
func _input(_event: InputEvent) -> void:
	if not _fading:
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not _running or _fading:
		return
	shown += delta
	_smooth = _smooth + 1 if delta < 0.05 else 0
	if _smooth >= SMOOTH_FRAMES or shown >= MAX_SHOW:
		_fading = true
		var tw := create_tween()
		tw.tween_property(_root, "modulate:a", 0.0, FADE)
		tw.tween_callback(queue_free)
