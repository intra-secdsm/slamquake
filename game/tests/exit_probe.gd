extends SceneTree
## Child process for test_smoke.gd: exercise one way of starting the game, then quit,
## so the parent can read the engine's ObjectDB report at exit.
##   menu: load the main menu on the loader's threads, as the boot scene does
##   boot: start the boot scene and remove it before it hands over to the menu
##   busy: quit while the engine's threads have a lot to do, as on a first start
##   whole: go through the loading screen to the menu, once more after a change of the graphics, and to the career and
##          back, with the keys that a player presses for it. An exported game crashes where this one prints an error.


func _initialize() -> void:
	# the loading screen comes up once the autoloads and the boot scene are in: they mustn't bring all the models along
	var boot_scene: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	if ResourceLoader.has_cached("res://assets/generated/hair.glb"):
		push_error("exit_probe: the models are loaded before the title is up, by way of a script that is named somewhere")
	var busy := false
	match OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "":
		"menu":
			# by its path: the autoloads that MenuLoader names aren't there yet when this script is compiled
			var loader: RefCounted = load("res://ui/menu_loader.gd").new()
			while not loader.poll():
				await process_frame
			if loader.menu == null or loader.progress() != 1.0:
				push_error("exit_probe: the menu didn't load")
		"boot":
			var boot := boot_scene.instantiate()
			root.add_child(boot)
			await process_frame
			boot.free()
		"busy":
			busy = true
		"whole":
			for save: String in ["caw_save", "unlocks", "career_save"]:         # the player's own stay out of this
				ProjectSettings.set_setting("wrestle/%s_path" % save, "user://no_such_dir/%s.json" % save)
			change_scene_to_packed(boot_scene)
			var menu := await _next_menu(null)
			if not menu._title_screen.visible or menu._stage._models.size() != 2:
				push_error("exit_probe: the menu isn't complete")
			menu._p1 = 5
			root.get_node("GameState").exhibition_venue = "gym"
			menu._show_setup()
			menu._show_options()
			var row: int = menu.OPTIONS.find("high_quality")
			menu._opt_rows[row].grab_focus()
			menu.reloads = true                  # as with a graphics card
			_press(KEY_RIGHT)
			menu = await _next_menu(menu)
			if menu._p1 != 5 or not menu._options.visible or not menu._opt_rows[row].has_focus():
				push_error("exit_probe: the loading screen didn't lead back to the options")
			if menu._stage.arena.venue != "gym":
				push_error("exit_probe: the options have another arena behind them than before")
			menu._show_career()
			await process_frame
			await process_frame
			if not current_scene or not "_page" in current_scene:
				push_error("exit_probe: no career")
			_press(KEY_ESCAPE)
			await _next_menu(null)
		_:
			push_error("exit_probe: expected 'menu', 'boot', 'busy' or 'whole'")
	await process_frame
	root.get_node("AudioDirector").drain_for_headless_exit()
	if busy:
		for i in 200:
			WorkerThreadPool.add_task(OS.delay_msec.bind(5), false, "like a pipeline")
	quit()


func _press(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	root.push_input(key)


## Wait until the loading screen has gone and there is another menu than before.
func _next_menu(before: Node) -> Node:
	var until := Time.get_ticks_msec() + 60000
	while true:
		await process_frame
		if current_scene != before and current_scene and current_scene.has_method("_reload") and root.find_child("*LoadingCover*",
				true, false) == null and not root.has_node("Boot"):
			break
		if Time.get_ticks_msec() > until:
			push_error("exit_probe: the loading screen never goes away")
			break
	return current_scene
