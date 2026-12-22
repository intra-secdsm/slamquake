extends Node
## First scene. Puts up the box-art title, which carries on from the engine's boot splash, and gets the game ready behind
## it bit by bit, so that the screen keeps moving: the files (MenuLoader), their shaders (ShaderWarmup), the main menu
## one part per frame, and what the first match shows for the first time (WarmUp). When the graphics driver has compiled
## all of it the title fades away, and from there on nothing makes the picture stand still. The menu comes back here when
## the player changes the graphics quality, because that takes other shaders.
##
## This script must not name a class that preloads models or textures: they would all be loaded before the title is up.
##   --load_times     print when each step was over, and how long its longest frame took

const PATIENCE := 60.0         ## seconds; then the menu comes up even if the driver is still busy
## The steps, and how far the meter is after each: on a first start, most of which goes into the last step, and later on.
const STEPS := {
	"Building shaders": [0.4, 0.8],
	"Loading the arena": [0.4, 0.8],
	"Hanging the lights": [0.42, 0.83],
	"Testing the pyro": [0.45, 0.9],
	"Setting up the ring": [0.5, 0.97],
	"Warming up the graphics card": [1.0, 1.0],
}

signal _drawn                  # ours, not the scene tree's: nothing comes back to this scene once it's gone

var again := false             ## the graphics quality has changed
var last_jobs := 15.0          ## seconds that the last jobs may take once none is waiting any more
var _cover: LoadingCover
var _loader: MenuLoader
var _pool := PoolIdle.new()
var _step := "Starting the engine"
var _from := 0.0               # where the meter stands at the beginning of this step, and at its end
var _to := 0.0
var _began := 0                # milliseconds
var _last := Time.get_ticks_usec()
var _longest := 0


func _ready() -> void:
	if DevTools.has_arg("scene") and not again:        # dev runs go straight to the scene they asked for
		return
	_cover = LoadingCover.new()
	add_child(_cover)
	AudioDirector.play_music("theme_menu", 0.0, true, AudioDirector.MENU_DB)
	_load()


func _load() -> void:
	if again:
		_began = Time.get_ticks_msec()
		_cover.strip.say("Building shaders")
		await _frame(0.0)                # the title has to be up, and the old menu gone
		await _frame(0.0)
		Settings.apply()
		ShaderWarmup.start()
	if ShaderWarmup.first_time:
		_cover.strip.note = "This takes a little longer the first time"
	_begin("Building shaders" if again or ShaderWarmup.first_time else "Loading the arena")
	_loader = MenuLoader.new()
	while not (_loader.poll() and ShaderWarmup.is_done()):
		await _frame(minf(_loader.progress(), ShaderWarmup.progress()))
	await _settle()

	var menu: Node = (_loader.menu if _loader.menu else load(MenuLoader.MENU) as PackedScene).instantiate()
	menu.in_steps = true
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	_begin("Hanging the lights")
	if not ShaderWarmup.works():         # this renderer makes all the shaders at once, for the next picture
		_cover.strip.say("Building shaders", true)
		await _frame(0.0)
	menu.build()                         # the lighting decides what every shader has to be compiled for: it comes first
	await _frame(0.0)
	await _frame(0.5)
	menu.build()                         # the title: the picture waits for its filter, so nothing may be in front of that
	await _frame(1.0)
	# These wait for the engine's threads. The arena is going to keep those busy for seconds, so it comes after them.
	_begin("Testing the pyro")
	var warm_up: Node3D = menu.warm_up(ShaderWarmup.first_time)
	while warm_up.work():
		await _frame(warm_up.progress())
	_begin("Setting up the ring")
	while menu.build():
		await _frame(menu.built())

	_begin("Warming up the graphics card")
	await _frame(0.0)                    # the engine asks for the last ones when it draws the next picture
	await _frame(0.0)
	var settled := await _settle()
	warm_up.queue_free()
	if ShaderWarmup.first_time and not ShaderWarmup.works():
		await _show_one_by_one(menu)
	else:
		menu.show_stage()
	if settled:
		ShaderWarmup.remember()
	_end_step()
	_step = "Fading in"
	# the cover waits for a few good pictures; it holds on to the files, for the menu to find them in memory
	_cover.tree_exited.connect(_leave)
	_cover.start(_loader.files)


func _leave() -> void:
	_report()
	queue_free()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	_longest = maxi(_longest, now - _last)
	_last = now
	_drawn.emit()


func _begin(step: String) -> void:
	_end_step()
	_step = step
	_to = STEPS[step][0 if ShaderWarmup.first_time else 1]
	_cover.strip.say(step)


func _end_step() -> void:
	_report()
	_from = _to
	_cover.strip.progress = _to


func _report() -> void:
	if DevTools.has_arg("load_times"):
		print("LOADED %5d ms  %-30s longest frame %4d ms" % [Time.get_ticks_msec(), _step, _longest / 1000.0])
	_longest = 0


## Let the engine draw a picture. `share` is how much of the step is done.
func _frame(share: float) -> void:
	_cover.strip.progress = lerpf(_from, _to, share)
	await _drawn


## Wait until the engine's threads have nothing left to compile. True if they got that far. How far they are isn't known,
## so the meter creeps, at the pace of this computer: from here on a first start takes about as long again as it took to
## get here.
func _settle() -> bool:
	var start := Time.get_ticks_msec()
	var pace := (start - _began) * 0.7 if ShaderWarmup.first_time else 100.0
	var time := 0
	var queued := 0              # when a question last had to wait, because there were jobs in front of it
	var idle := 0
	while idle < 2 and time - queued < last_jobs * 1000.0:
		if time > PATIENCE * 1000.0:
			return false
		var asked := time
		_pool.ask()
		var answer := PoolIdle.ASKED
		while answer == PoolIdle.ASKED:
			await _frame(1.0 - exp(-time / pace))
			time = Time.get_ticks_msec() - start
			answer = _pool.poll()
		idle = idle + 1 if answer == PoolIdle.IDLE else 0
		if time - asked > 250:
			queued = time
	return true


## The simpler renderer compiles a shader when it first draws something with it. On the first start that would be a quarter
## of a minute without a sign of life, for all that is in the menu's picture. So it gets one thing more per picture.
func _show_one_by_one(menu: Node) -> void:
	await _frame(0.0)                    # what was only there to warm up is gone after this
	var things := menu.find_children("*", "GeometryInstance3D", true, false)
	var layers := things.map(func(thing: GeometryInstance3D) -> int: return thing.layers)
	for thing: GeometryInstance3D in things:
		thing.layers = 0
	menu.show_stage()
	for i in things.size():
		things[i].layers = layers[i]
		await _frame(float(i) / things.size())


## Also when the player quits on the loading screen: nothing may be left running, or it leaks at exit.
func _exit_tree() -> void:
	_pool.finish()
	if _loader:
		_loader.finish()
