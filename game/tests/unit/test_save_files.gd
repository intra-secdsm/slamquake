extends GutTest
## Save files on disk: finishing an interrupted write, and copying saves across from the
## folder the game used before it had its name. (Career paths are test files, set up by
## tests/pre_run.gd; the two folders here are throwaway folders under user://.)

var old_dir: String           # stands in for the old project's folder
var new_dir: String           # stands in for user://


func before_each() -> void:
	old_dir = "user://test_old_saves_%d" % OS.get_process_id()
	new_dir = "user://test_new_saves_%d" % OS.get_process_id()
	for d in [old_dir, new_dir]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(d))
		_clear(d)


func after_all() -> void:
	for d in [old_dir, new_dir]:
		_clear(d)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(d))
	Career.erase_save()


func _clear(dir: String) -> void:
	var abs := ProjectSettings.globalize_path(dir)
	for f in DirAccess.get_files_at(abs):
		DirAccess.remove_absolute(abs.path_join(f))


## The text of a real career save at this week.
func _career_text(week: int) -> String:
	var c := Career.start("thunder_mack", 2, 1234)
	c.week = week
	assert_true(c.save())
	return FileAccess.get_file_as_string(Career.path)


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _week_in(path: String) -> int:
	return int(JSON.parse_string(FileAccess.get_file_as_string(path))["week"])


func test_a_newer_interrupted_save_beats_the_old_folders_copy() -> void:
	_write(old_dir.path_join("career.json"), _career_text(1))
	_write(new_dir.path_join("career.json.tmp"), _career_text(12))
	Settings.copy_old_saves(old_dir, new_dir)
	assert_eq(_week_in(new_dir.path_join("career.json")), 12, "the interrupted week-12 save is the one kept")
	assert_false(FileAccess.file_exists(new_dir.path_join("career.json.tmp")))
	assert_eq(_week_in(old_dir.path_join("career.json")), 1, "the old folder is left as it was")


func test_an_installation_with_only_an_old_save_gets_a_copy() -> void:
	_write(old_dir.path_join("career.json"), _career_text(3))
	_write(old_dir.path_join("unlocks.json"), JSON.stringify({"unlocked": ["pyro_champion"]}))
	Settings.copy_old_saves(old_dir, new_dir)
	assert_eq(_week_in(new_dir.path_join("career.json")), 3)
	assert_true(FileAccess.file_exists(new_dir.path_join("unlocks.json")))
	assert_false(FileAccess.file_exists(new_dir.path_join("created_wrestlers.json")), "nothing made up")


func test_a_current_save_is_never_replaced_by_the_old_one() -> void:
	_write(old_dir.path_join("career.json"), _career_text(1))
	_write(new_dir.path_join("career.json"), _career_text(8))
	Settings.copy_old_saves(old_dir, new_dir)
	assert_eq(_week_in(new_dir.path_join("career.json")), 8)


func test_a_cut_short_temporary_file_does_not_beat_the_old_save() -> void:
	_write(old_dir.path_join("career.json"), _career_text(5))
	var whole := _career_text(12)
	_write(new_dir.path_join("career.json.tmp"), whole.left(whole.length() / 2))
	Settings.copy_old_saves(old_dir, new_dir)
	assert_eq(_week_in(new_dir.path_join("career.json")), 5, "the old save is better than half a file")


func test_recovery_only_finishes_a_complete_write() -> void:
	var whole := _career_text(6)
	Career.erase_save()
	# the very first save was cut short by a crash: there's nothing to finish
	_write(Career.path + ".tmp", whole.left(whole.length() - 10))
	assert_false(SaveFile.recover(Career.path))
	assert_false(Career.has_save(), "half a career isn't offered")
	assert_null(Career.load_saved())
	# an interrupted replacement that had finished writing is put in place
	_write(Career.path + ".tmp", whole)
	assert_true(Career.has_save())
	assert_eq(Career.load_saved().week, 6)
	assert_false(FileAccess.file_exists(Career.path + ".tmp"))


func _options(cfg: ConfigFile, chip: RenderingDevice.DeviceType) -> Node:
	var options: Node = autofree(Settings.get_script().new())
	options.read(cfg, chip)
	return options


func test_graphics_start_on_low_where_high_is_too_much() -> void:
	var fresh := ConfigFile.new()
	assert_true(_options(fresh, RenderingDevice.DEVICE_TYPE_DISCRETE_GPU).high_quality, "a graphics card")
	assert_true(_options(fresh, RenderingDevice.DEVICE_TYPE_OTHER).high_quality, "the driver doesn't say")
	for chip in [RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, RenderingDevice.DEVICE_TYPE_VIRTUAL_GPU,
			RenderingDevice.DEVICE_TYPE_CPU]:
		assert_false(_options(fresh, chip).high_quality, "kind of chip: %d" % chip)


## 1.09 and older saved High for everyone, so on a built-in chip it says nothing about the player's wishes.
func test_high_from_an_older_version_is_not_taken_for_a_choice() -> void:
	var laptop := RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU
	var old := ConfigFile.new()
	old.set_value("options", "high_quality", true)
	old.set_value("options", "music_volume", 0.3)
	assert_true(_options(old, RenderingDevice.DEVICE_TYPE_DISCRETE_GPU).high_quality)
	var options := _options(old, laptop)
	assert_false(options.high_quality)
	assert_eq(options.music_volume, 0.3, "the other options carry over")
	assert_false(_options(options.written(), laptop).high_quality, "still Low after changing something else")
	options.high_quality = true
	assert_true(_options(options.written(), laptop).high_quality, "High if that is what the player wants")
	old.set_value("options", "high_quality", false)
	assert_false(_options(old, RenderingDevice.DEVICE_TYPE_DISCRETE_GPU).high_quality, "Low stays Low on any chip")
