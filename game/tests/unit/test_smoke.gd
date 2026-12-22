extends GutTest

## Sanity checks that the project boots with the expected configuration.

func test_uses_jolt_physics() -> void:
	assert_eq(ProjectSettings.get_setting("physics/3d/physics_engine"), "Jolt Physics")

func test_main_scene_loads() -> void:
	var scene: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	assert_not_null(scene)
	var main: Node = scene.instantiate()
	add_child_autofree(main)
	assert_gt(main.get_child_count(), 0, "main scene builds its content in _ready")


## Godot 4.7 leaks a RefCounted load token at exit when a script compiled on a loader
## thread preloads something not yet cached, or when a threaded request is never
## collected. Both happen on the way to the main menu if boot code regresses. And it never
## comes to an end when many jobs of low priority are still waiting (see ShaderWarmup).
func test_starting_the_game_leaves_nothing_behind_at_exit(how = use_parameters(["menu", "boot", "busy", "whole"])) -> void:
	var out := []
	var command := [OS.get_executable_path(), "--headless", "--path", ProjectSettings.globalize_path("res://"),
		"-s", "res://tests/exit_probe.gd", "--", how]
	if OS.has_feature("linux"):
		command = ["timeout", "170"] + command      # it may be the end that it never gets to; that gives 124
	var code := OS.execute(command[0], command.slice(1), out, true)
	var log := "\n".join(out)
	assert_eq(code, 0, log)
	assert_false(log.contains("exit_probe:"), log)
	assert_false(log.contains("ERROR:"), log)
	assert_false(log.contains("leaked at exit"), log)


## See pre_run.gd: a busy machine can trigger this one engine warning in any test.
func test_only_the_harmless_jolt_warning_is_ignored() -> void:
	var tracker: GutErrorTracker = gut.error_tracker
	var add := func(text: String) -> GutTrackedError:
		return tracker.add_error("CreateJob", "jolt_job_system.cpp", 123, text, "", false, Logger.ERROR_TYPE_WARNING, [])
	assert_null(add.call("Jolt Physics job system exceeded the maximum number of jobs. This should not happen."))
	assert_false(tracker.should_test_fail_from_errors())
	var other: GutTrackedError = add.call("Jolt Physics says something else")
	assert_true(tracker.should_test_fail_from_errors(), "any other engine warning still fails a test")
	other.handled = true


func test_gamepad_can_drive_menus() -> void:
	for pair in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var ok := false
		for e in InputMap.action_get_events(pair[0]):
			ok = ok or (e is InputEventJoypadButton and e.button_index == pair[1])
		assert_true(ok, "%s mapped to a gamepad button" % pair[0])
