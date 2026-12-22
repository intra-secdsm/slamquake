extends SceneTree
## Child process for test_smoke.gd: exercise one way of starting the game, then quit,
## so the parent can read the engine's ObjectDB report at exit.
##   menu: load the main menu on a loader thread, as the boot scene does
##   boot: start the boot scene and remove it before it hands over to the menu
##   busy: quit while the engine's threads have a lot to do, as after the first start
##   career: open the career and leave it with the key that a player presses for it. An
##           exported game crashes where this one prints an error.

const MENU := "res://ui/main_menu.tscn"


func _initialize() -> void:
	var busy := false
	match OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "":
		"menu":
			ResourceLoader.load_threaded_request(MENU)
			while ResourceLoader.load_threaded_get_status(MENU) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				await process_frame
			ResourceLoader.load_threaded_get(MENU)
		"boot":
			var boot: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
			root.add_child(boot)
			await process_frame
			boot.free()
		"busy":
			busy = true
		"career":
			for save: String in ["caw_save", "unlocks", "career_save"]:    # the player's own stay out of this
				ProjectSettings.set_setting("wrestle/%s_path" % save, "user://no_such_dir/%s.json" % save)
			change_scene_to_file("res://ui/career.tscn")
			await _arrive("_show_hub")
			var key := InputEventKey.new()
			key.keycode = KEY_ESCAPE
			key.pressed = true
			root.push_input(key)
			await _arrive("_show_career")
		_:
			push_error("exit_probe: expected 'menu', 'boot', 'busy' or 'career'")
	await process_frame
	root.get_node("AudioDirector").drain_for_headless_exit()
	if busy:
		for i in 200:
			WorkerThreadPool.add_task(OS.delay_msec.bind(5), false, "like a pipeline")
	quit()


## Wait for the scene that has this method.
func _arrive(method: String) -> void:
	for i in 600:
		await process_frame
		if current_scene and current_scene.has_method(method):
			return
	push_error("exit_probe: never got to the scene with %s()" % method)
