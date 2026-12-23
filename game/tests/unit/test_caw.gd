extends GutTest
## The create-a-wrestler editor: hub, tabs, rows, stats budget, name entry, saving,
## deleting, and playing a match as a created wrestler.

var TEST_PATH := "user://test_caw_%d.json" % OS.get_process_id()
var _saved_path := ""
var stage: MenuStage
var ed: CawEditor


func before_each() -> void:
	CawStore.path = TEST_PATH
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	CawStore.reload()
	stage = MenuStage.new()
	add_child_autofree(stage)
	ed = CawEditor.new()
	ed.stage = stage
	add_child_autofree(ed)
	ed.open()


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	CawStore.reload()


# the test file is used for the whole script, so nothing can ever touch the real saves
func before_all() -> void:
	_saved_path = CawStore.path
	CawStore.path = TEST_PATH


func after_all() -> void:
	CawStore.path = _saved_path
	CawStore.reload()


func _row(prefix: String) -> int:
	for i in ed._rows.size():
		if ed._rows[i].text.strip_edges().trim_prefix("◀").strip_edges().begins_with(prefix):
			return i
	return -1


func _press(prefix: String) -> void:
	var i := _row(prefix)
	assert_gt(i, -1, "row " + prefix)
	ed._on_row_pressed(i)


func _step(prefix: String, step: int) -> void:
	var i := _row(prefix)
	assert_gt(i, -1, "row " + prefix)
	ed._defs[i]["change"].call(step)
	ed._changed()
	ed._refresh()


func test_new_wrestler_is_edited_and_saved() -> void:
	_press("★  NEW WRESTLER")
	assert_eq(ed._page, "edit")
	var before: Color = ed._entry["color"]
	_step("Signature colour", 1)
	assert_ne(ed._entry["color"], before)
	ed._set_tab(1)
	_step("Body type", 1)
	assert_eq(ed._look.feminine, 1.0)
	_step("Height", 1)
	assert_gt(ed._look.height, 1.0)
	ed._set_tab(3)
	_step("Hair:", 1)
	assert_ne(ed._look.hair_style, "mullet")
	ed._set_tab(5)
	_step("Kick", 1)
	assert_eq(ed._entry["moves"]["kick"], Movesets.options("kick")[1])
	_press("★  SAVE")
	assert_false(ed._dirty)
	CawStore.reload()
	assert_eq(CawStore.entries().size(), 1)
	var e: Dictionary = CawStore.entries()[0]
	assert_eq((e["look"] as WrestlerLook).feminine, 1.0)
	assert_eq(e["moves"]["kick"], Movesets.options("kick")[1])


func test_face_tab_shapes_the_face() -> void:
	_press("★  NEW WRESTLER")
	ed._set_tab(CawEditor.TABS.find("FACE"))
	_step("Jaw", 1)
	assert_gt(ed._look.face_jaw, 0.0)
	_step("Nose", -1)
	assert_lt(ed._look.face_nose, 0.0)
	_step("Iris size", 1)
	assert_almost_eq(ed._look.iris_size, 0.36, 0.001)


func test_stats_never_exceed_the_budget() -> void:
	_press("★  NEW WRESTLER")
	ed._set_tab(6)
	assert_eq(Stats.total(ed._entry["stats"]), Stats.BUDGET)
	_step("Power", 1)
	assert_eq(ed._entry["stats"]["power"], 3, "no points left")
	_step("Speed", -1)
	_step("Power", 1)
	assert_eq(ed._entry["stats"]["power"], 4)
	for i in 5:
		_step("Charisma", -1)
	assert_eq(ed._entry["stats"]["charisma"], Stats.MIN)


func test_copy_a_roster_wrestler() -> void:
	ed._copy_pick = 2
	_press("Copy")
	assert_string_contains(ed._entry["name"], "Bruno")
	assert_eq(ed._entry["moves"]["finisher"], "iron_drop")
	assert_ne(ed._look, Roster.builtin()[2]["look"], "a copy, not the roster's own look")


func test_name_entry() -> void:
	_press("★  NEW WRESTLER")
	var n: NameEntry = ed._names
	n.open("NAME", "", 18)
	for c in "rex":
		n._type(c)
	n._finish()
	assert_false(n.visible)
	n.open("NAME", "", 18)
	n._cycle(1)        # A
	n._cursor = 1
	n._cycle(2)        # B
	watch_signals(n)
	n._finish()
	assert_signal_emitted_with_parameters(n, "done", ["Ab"])


func test_unsaved_exit_asks_first_and_delete_confirms() -> void:
	_press("★  NEW WRESTLER")
	_press("Exit")
	assert_eq(ed._page, "edit", "first press only warns")
	_press("Exit without saving")
	assert_eq(ed._page, "hub")
	_press("★  NEW WRESTLER")
	_press("★  SAVE")
	ed._set_tab(0)
	_press("Delete this wrestler")
	assert_eq(CawStore.entries().size(), 1)
	_press("Really delete")
	assert_eq(CawStore.entries().size(), 0)
	assert_eq(ed._page, "hub")


## A delete that can't be written must not drop the wrestler: the editor stays put with a
## message, the roster and file keep the entry, and a retried delete still works (issue #15).
func test_failed_delete_keeps_the_wrestler() -> void:
	_press("★  NEW WRESTLER")
	_press("★  SAVE")
	ed._set_tab(0)
	CawStore.path = "user://no_such_caw_dir_%d/x.json" % OS.get_process_id()
	_press("Delete this wrestler")
	_press("Really delete")
	assert_eq(ed._page, "edit", "stays in the editor on a failed delete")
	assert_string_contains(ed._info.text, "Couldn't delete")
	assert_eq(CawStore.entries().size(), 1, "the live roster keeps the wrestler")
	CawStore.path = TEST_PATH
	CawStore.reload()
	assert_eq(CawStore.entries().size(), 1, "the saved file keeps the wrestler")
	_press("Delete this wrestler")
	_press("Really delete")
	assert_eq(CawStore.entries().size(), 0)
	assert_eq(ed._page, "hub")


func test_match_with_a_created_wrestler() -> void:
	var e := CawStore.blank()
	e["name"] = "Test Grappler"
	e["moves"]["finisher"] = "supernova"
	e["stats"] = {"power": 5, "speed": 3, "toughness": 3, "charisma": 1}
	CawStore.put(e)
	GameState.rules = "nodq"
	GameState.match_entrants = [
		{"roster": Roster.find(e["id"]), "control": "cpu", "slot": 0, "difficulty": 2},
		{"roster": 0, "control": "cpu", "slot": 1, "difficulty": 2},
	]
	var m: Match = load("res://match/match.tscn").instantiate()
	add_child_autofree(m)
	await wait_physics_frames(2)
	var w := m.wrestlers[0]
	assert_eq(w.display_name, "Test Grappler")
	assert_eq(w.finisher, "supernova")
	assert_eq(w.stats["power"], 5)
	assert_eq((w.controller as CpuController).style, "powerhouse")


func test_name_entry_fills_the_screen() -> void:
	_press("★  NEW WRESTLER")
	_press("Name")
	assert_true(ed._names.visible)
	assert_gt(ed._names.size.x, 0.0, "a zero-sized entry draws off the top of the screen")


func test_feminine_body_always_covers_the_chest() -> void:
	_press("★  NEW WRESTLER")
	ed._set_tab(1)
	_step("Body type", 1)
	assert_true(ed._look.top, "switching to feminine puts a top on")
	ed._set_tab(4)
	_step("Top:", 1)
	assert_true(ed._look.top, "no top-less feminine body")
	_step("Singlet", 1)
	_step("Top:", 1)
	assert_false(ed._look.top, "a singlet covers the chest instead")


func test_colour_rows_put_their_item_on() -> void:
	_press("★  NEW WRESTLER")
	ed._set_tab(4)
	assert_false(ed._look.tights)
	_step("Tights:", 1)
	assert_true(ed._look.tights)
	_step("Pattern colour", 1)
	assert_ne(ed._look.pattern, "none")
	ed._set_tab(3)
	_step("Mask colour", 1)
	assert_ne(ed._look.mask, "none")


func test_pyro_and_titantron_rows_show_the_stage() -> void:
	_press("★  NEW WRESTLER")
	ed._rows[_row("Pyro")].grab_focus()
	assert_eq(stage.focus(), "stage")
	_step("Pyro", 1)
	assert_eq(stage.focus(), "stage")
	assert_eq(stage._pyro, ed._entry["pyro"])
	ed._rows[_row("Theme")].grab_focus()
	assert_eq(stage.focus(), "full")
	assert_eq(stage._pyro, "")


func test_backspace_on_a_full_name_takes_off_the_last_letter() -> void:
	var n: NameEntry = ed._names
	n.open("NAME", "", 6)
	for c in "ABCDEF":
		n._type(c)
	assert_eq(n._text, "ABCDEF")
	var back := InputEventKey.new()
	back.pressed = true
	back.keycode = KEY_BACKSPACE
	n._input(back)
	assert_eq(n._text, "ABCDE", "the last letter, not the one before it")
	n._input(back)
	assert_eq(n._text, "ABCD")
	n._type("X")
	assert_eq(n._text, "ABCDX", "typing carries on at the end")
	# in the middle of a name it still deletes the letter before the cursor
	n.open("NAME", "ABCDEF", 6)
	n._cursor = 3
	n._input(back)
	assert_eq(n._text, "ABDEF")
	n.visible = false


func test_leaving_a_preview_keeps_a_smaller_lineup_small() -> void:
	var l := WrestlerLook.new()
	stage.show_lineup([l, l, l, l])
	stage.show_lineup([l, l])
	stage.preview(l)
	stage.end_preview()
	var shown := stage._models.filter(func(m: WrestlerModel) -> bool: return m.visible).size()
	assert_eq(shown, 2, "the two extra models from the tag lineup stay hidden")


func test_facial_hair_colour_tracks_hair_until_an_override_is_saved() -> void:
	_press("★  NEW WRESTLER")
	ed._set_tab(CawEditor.TABS.find("HEAD"))
	_step("Hair colour", 1)
	var beard := stage._hero._beard_mat
	assert_eq(beard.get_shader_parameter("hair_color"), ed._look.hair_color)
	assert_string_contains(ed._rows[_row("Facial hair colour")].text, "Match hair")
	_step("Facial hair colour", -1)
	var dye := Color(CawEditor.HAIR.back())
	assert_ne(ed._look.facial_hair, "none")
	assert_eq(beard.get_shader_parameter("hair_color"), dye)
	_step("Hair colour", 1)
	_step("Facial hair:", 1)
	assert_eq(beard.get_shader_parameter("hair_color"), dye)
	assert_eq(ed._defs[_row("Facial hair colour")]["swatch"].call(), dye)
	_press("★  SAVE")
	CawStore.reload()
	var saved: WrestlerLook = CawStore.entries()[0]["look"]
	assert_eq(saved.facial_hair_dye(), dye)
	assert_ne(saved.hair_color, dye)
	_step("Facial hair colour", 1)
	_step("Hair colour", 1)
	assert_eq(beard.get_shader_parameter("hair_color"), ed._look.hair_color)
	_press("★  SAVE")
	CawStore.reload()
	assert_true(CawStore.entries()[0]["look"].match_hair_color)


func test_older_looks_match_the_current_hair_colour() -> void:
	var look := WrestlerLook.from_dict({"facial_hair": "beard", "hair_color": "#00e5ff"})
	assert_eq(look.facial_hair_dye(), Color("00e5ff"))
	look.hair_color = Color("ff2bd6")
	assert_eq(look.facial_hair_dye(), look.hair_color)


## A window of any shape shows at least the 1080 lines that the menus are laid out for.
func test_the_title_on_the_big_screen_stays_in_the_picture() -> void:
	var screen := stage.arena.find_child("titantron_screen", true, false) as MeshInstance3D
	var box := screen.global_transform * screen.get_aabb()
	var letters := box.get_center() + Vector3(0, box.size.y * 0.15, 0)      # their upper edge, see Titantron
	var cam := stage.get_viewport().get_camera_3d()
	for n: int in [1, 2, 4]:
		stage.match_card(Roster.all().slice(0, n))
		stage._process(0.0)
		var y := cam.unproject_position(letters).y - cam.get_viewport().get_visible_rect().size.y * 0.5 + 540.0
		assert_between(y, 12.0, 200.0, "the first line of the title with %d wrestlers on the card" % n)
