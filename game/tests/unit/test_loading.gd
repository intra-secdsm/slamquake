extends GutTest
## The loading screen: the box art with a strip under it that says what is going on.


## The engine's threads, as the loading screen sees them: jobs in front of the first `queue` questions, and something that
## never stops running.
class Threads:
	extends PoolIdle
	var queue := 0
	var _asked := 0

	func ask() -> bool:
		_asked = Time.get_ticks_msec()
		return true

	func poll() -> int:
		if queue > 0 and Time.get_ticks_msec() - _asked < 300:
			return ASKED
		queue -= 1
		return BUSY

	func finish() -> void:
		pass


func _strip() -> LoadingStrip:
	var strip := LoadingStrip.new()
	add_child_autofree(strip)
	strip.set_process(false)      # the test makes the time pass
	return strip


func test_the_strip_leaves_the_box_art_clear() -> void:
	var picture := (load(ProjectSettings.get_setting("application/boot_splash/image")) as Texture2D).get_image()
	assert_eq(LoadingCover.SPLASH.resource_path, ProjectSettings.get_setting("application/boot_splash/image"),
		"the same picture as before the game took over, or it jumps")
	var free := 0
	while _is_plain(picture, picture.get_height() - 1 - free):
		free += 1
	var lines: float = ProjectSettings.get_setting("display/window/size/viewport_height")
	assert_gte(free * lines / picture.get_height(), LoadingStrip.HEIGHT - 1.0)


func _is_plain(picture: Image, row: int) -> bool:
	for x in range(0, picture.get_width(), 7):
		var c := picture.get_pixel(x, row)
		if absf(c.r - LoadingCover.BG.r) + absf(c.g - LoadingCover.BG.g) + absf(c.b - LoadingCover.BG.b) > 0.02:
			return false
	return true


func test_real_steps_and_jokes_take_turns() -> void:
	var strip := _strip()
	strip.say("Setting up the ring")
	assert_eq(strip.line, "Setting up the ring", "the first line is there at once")
	strip.say("Letting the fans in")
	assert_eq(strip.line, "Setting up the ring", "nobody could have read it yet")
	strip._process(LoadingStrip.READ)
	assert_eq(strip.line, "Letting the fans in")
	strip._process(LoadingStrip.READ)
	assert_eq(strip.line, "Letting the fans in", "no other step is waiting")
	strip._process(LoadingStrip.HOLD)
	assert_eq(strip.line, "Reticulating splines")
	strip.say("Building shaders", true)
	assert_eq(strip.line, "Building shaders", "at once, before a step that stops the picture for a moment")
	var told := {}
	for i in LoadingStrip.JOKES.size():
		strip._process(LoadingStrip.HOLD)
		told[strip.line] = true
	assert_eq(told.size(), LoadingStrip.JOKES.size(), "none twice before all have been told")


func test_the_meter_only_goes_forward() -> void:
	var strip := _strip()
	strip.progress = 0.5
	strip.progress = 0.3
	assert_eq(strip.progress, 0.5)
	strip.progress = 7.0
	assert_eq(strip.progress, 1.0)
	var last := strip._meter
	for i in 120:
		strip._process(1.0 / 60.0)
		assert_true(strip._meter >= last and strip._meter <= 1.0)
		last = strip._meter
	assert_almost_eq(last, 1.0, 0.005)


func test_every_line_fits_next_to_the_percentage() -> void:
	var strip := _strip()
	for line: String in LoadingStrip.JOKES:
		var width := strip._font.get_string_size(line + "...", HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
		assert_lt(width, LoadingStrip.WIDTH - 150.0, line)


func test_a_thread_that_never_rests_does_not_keep_the_menu_waiting() -> void:
	var boot: Node = (load("res://ui/boot.tscn") as PackedScene).instantiate()
	DevTools._args["scene"] = "none"      # as for a dev run: it doesn't start by itself
	add_child_autofree(boot)
	DevTools._args.erase("scene")
	boot._cover = LoadingCover.new()
	boot.add_child(boot._cover)
	var threads := Threads.new()
	threads.queue = 4
	boot._pool = threads
	boot.last_jobs = 1.0
	var start := Time.get_ticks_msec()
	assert_true(await boot._settle())
	var seconds := (Time.get_ticks_msec() - start) / 1000.0
	await get_tree().process_frame        # until then boot is still emitting its signal, and can't be freed
	assert_lt(threads.queue, 1, "it waits for everything in the queue")
	assert_between(seconds, 1.2 + boot.last_jobs, 2.2 + boot.last_jobs, "and then for the last jobs, but not for ever")
