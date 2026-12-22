extends SceneTree
## Child process for test_smoke.gd: exercise one way of starting the game, then quit,
## so the parent can read the engine's ObjectDB report at exit.
##   menu: load the main menu on a loader thread, as the boot scene does
##   boot: start the boot scene and remove it before it hands over to the menu
##   busy: quit while the engine's threads have a lot to do, as after the first start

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
		_:
			push_error("exit_probe: expected 'menu', 'boot' or 'busy'")
	await process_frame
	root.get_node("AudioDirector").drain_for_headless_exit()
	if busy:
		for i in 200:
			WorkerThreadPool.add_task(OS.delay_msec.bind(5), false, "like a pipeline")
	quit()
