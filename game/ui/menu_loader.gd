class_name MenuLoader
extends RefCounted
## Loads the main menu on the engine's threads while the loading screen keeps moving.
##
## The menu's scripts preload nearly everything the game shows, one file after the other. So the
## files go first, side by side, and the scene with its scripts goes last and finds them all in
## memory. That order is a must, too: whatever is loaded from within a load on a thread, and isn't
## in memory yet, leaks a load token at exit in Godot 4.7 (test_smoke.gd checks this). It is also
## why the shaders, which include each other, are read on the main thread. That takes no time: they
## are only text until something is drawn with them.

const MENU := "res://ui/main_menu.tscn"
const GENERATED := "res://assets/generated/"
## All textures and shaders in here are wanted, so a new one needs no entry anywhere.
const FOLDERS := ["res://assets/generated/textures/", "res://arena/", "res://fx/", "res://ring/"]

var menu: PackedScene           ## the scene, once poll() says that everything is there
var files: Array[Resource] = []    ## everything else: hold on to them until the menu is built
var _waiting: Array[String] = []     # asked for and not collected yet
var _shaders: Array[String] = []
var _menu_asked := false
var _total := 1                      # the menu is one


func _init() -> void:
	var big: Array[String] = []
	for folder: String in FOLDERS:
		for file in ResourceLoader.list_directory(folder):
			match file.get_extension():
				"png", "exr": big.append(folder + file)
				"gdshader": _shaders.append(folder + file)
	# one arena and one body are enough for the menu, the other models are for everybody
	for file in ResourceLoader.list_directory(GENERATED):
		if file.get_extension() == "glb" and not file.begins_with("arena") and not file.begins_with("wrestler_body"):
			big.append(GENERATED + file)
	big.append(GENERATED + "arena.glb")
	big.append(GENERATED + ("wrestler_body.glb" if Settings.high_quality else "wrestler_body_low.glb"))
	_total += big.size() + _shaders.size()
	for path in big:
		if DisplayServer.get_name() == "headless":
			files.append(load(path))      # the renderer that draws nothing breaks when several threads hand it meshes
		else:
			_ask(path)


## Call this once a frame until it says that everything is there. The threads hand what they load
## to the renderer and wait for its answer, which would come only once a frame: so it looks after
## them for up to `budget` ms, again and again. Everything is there in a tenth of the time.
func poll(budget := 8.0) -> bool:
	var end := Time.get_ticks_usec() + int(budget * 1000.0)
	while not _step():
		if Time.get_ticks_usec() > end:
			return false
	return true


## How far it is, from 0 to 1.
func progress() -> float:
	return 1.0 - float(_waiting.size() + _shaders.size() + (0 if _menu_asked else 1)) / _total


## Wait for everything that was asked for, so that no load token is left at exit.
func finish() -> void:
	while not _waiting.is_empty():
		_take(_waiting.pop_back())


## True when nothing is left to do.
func _step() -> bool:
	if not _shaders.is_empty():
		files.append(load(_shaders.pop_back()))
	elif not _waiting.is_empty():
		if ResourceLoader.load_threaded_get_status(_waiting.back()) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			OS.delay_usec(200)
			RenderingServer.force_sync()
		else:
			_take(_waiting.pop_back())
	elif not _menu_asked:
		_menu_asked = true
		_ask(MENU)
	else:
		return true
	return false


func _ask(path: String) -> void:
	if ResourceLoader.load_threaded_request(path) == OK:
		_waiting.append(path)


func _take(path: String) -> void:
	var res := ResourceLoader.load_threaded_get(path)
	if path == MENU:
		menu = res
	elif res:
		files.append(res)
