extends GutHookScript
## Runs before any test: every save file points at a throwaway test file, so no test
## can ever read or write the player's real created wrestlers, unlocks or career.

const SAVES := {"wrestle/caw_save_path": "caw", "wrestle/unlocks_path": "unlocks", "wrestle/career_save_path": "career"}


## On a machine too busy to run its worker threads, Godot's Jolt module can run out of job slots
## within a step. It warns once, waits 0.1 ms, reclaims the finished jobs and carries on, so
## nothing is lost, but GUT would fail whichever test happened to be running.
class ErrorTracker:
	extends GutErrorTracker
	const HARMLESS := "Jolt Physics job system exceeded the maximum number of jobs"

	func add_error(function: String, file: String, line: int, code: String, rationale: String,
			editor_notify: bool, error_type: int, script_backtraces: Array) -> GutTrackedError:
		if code.begins_with(HARMLESS) or rationale.begins_with(HARMLESS):
			return null
		return super(function, file, line, code, rationale, editor_notify, error_type, script_backtraces)


func run() -> void:
	_ignore_harmless_warnings()
	# Exercise the standard effects regardless of the player’s saved preferences.
	Settings.reduce_shake = false
	Settings.reduce_flashes = false
	for key in SAVES:
		var p := "user://test_%s_%d.json" % [SAVES[key], OS.get_process_id()]
		ProjectSettings.set_setting(key, p)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	CawStore.reload()
	Unlocks.reload()


func _ignore_harmless_warnings() -> void:
	var old: GutErrorTracker = gut.error_tracker
	var tracker := ErrorTracker.new()
	tracker.treat_gut_errors_as = old.treat_gut_errors_as
	tracker.treat_engine_errors_as = old.treat_engine_errors_as
	tracker.treat_push_error_as = old.treat_push_error_as
	if GutErrorTracker.registered_loggers.has(old):
		GutErrorTracker.deregister_logger(old)
		GutErrorTracker.register_logger(tracker)
	gut.error_tracker = tracker
