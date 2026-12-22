extends GutTest
## Front-end menus driven with the mouse.

var menu: Node
var _music := 0.0
var _falls := true


func before_each() -> void:
	_falls = Settings.ragdoll_falls
	_music = Settings.music_volume
	Settings.music_volume = 0.5
	# Keep clicks local even if a career test switched the main scene to another menu.
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	add_child_autofree(viewport)
	menu = load("res://ui/main_menu.tscn").instantiate()
	viewport.add_child(menu)
	await wait_process_frames(3)


func after_each() -> void:
	Settings.ragdoll_falls = _falls
	Settings.music_volume = _music      # never saved: the player's settings file isn't touched
	Settings.apply()


## A left click at `x` across the button, delivered through Godot's GUI.
func _click(b: Button, x: float) -> void:
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = b.get_global_transform_with_canvas() * Vector2(x, b.size.y / 2.0)
		ev.pressed = down
		b.get_viewport().push_input(ev, true)
	await wait_process_frames(1)


func test_clicking_an_option_arrow_steps_that_way() -> void:
	menu._show_options()
	await wait_process_frames(2)
	var row: Button = menu._opt_rows[0]
	assert_string_contains(row.text, "Music")
	var mid := ArrowClick.text_middle(row)
	await _click(row, mid - 120.0)
	assert_almost_eq(Settings.music_volume, 0.4, 0.001, "◀ turns it down")
	await _click(row, mid + 120.0)
	await _click(row, mid + 120.0)
	assert_almost_eq(Settings.music_volume, 0.6, 0.001, "▶ turns it up")
	row.grab_focus()
	row.pressed.emit()          # Enter / A on the row still steps forward
	assert_almost_eq(Settings.music_volume, 0.7, 0.001)


func test_tag_arrows_change_the_pick_and_the_middle_toggles_the_player() -> void:
	menu._show_setup()
	menu._change(0, -1)     # Tag Team
	await wait_process_frames(2)
	var row: Button = menu._rows[1]
	await _click(row, row.size.x - 10)
	assert_string_contains(row.text, "P1: Zip Volta")
	await _click(row, 10)
	assert_string_contains(row.text, "P1: Thunder Mack")
	await _click(row, row.size.x / 2)
	assert_string_contains(row.text, "CPU: Thunder Mack")
	row.pressed.emit()
	assert_string_contains(row.text, "P1: Thunder Mack")


func test_versus_board_follows_keyboard_and_pad_with_created_and_duplicate_picks() -> void:
	var custom := CawStore.blank()
	custom.id = "caw_lineup"
	custom.name = "W".repeat(CawStore.NAME_MAX)
	custom.tagline = "W".repeat(CawStore.TAGLINE_MAX)
	assert_true(CawStore.put(custom))
	menu._show_setup()
	menu._change(0, -1)
	var index := Roster.find(custom.id)
	menu._picks = [0, index, index, 2]
	menu._refresh()
	var row: Button = menu._rows[2]
	row.grab_focus()
	await wait_process_frames(2)
	var board: MatchBoard = menu._board
	assert_eq(board.names[1], custom.name)
	assert_true(menu._pick_info.text.contains("Finisher"))
	assert_lte(row.size.x, 680.0)
	# Team B's lead enters before A's partner and wears the original colours.
	var look: WrestlerLook = Roster.get_entry(index).look
	assert_same(menu._stage._models[2].look, look)
	assert_eq(menu._stage._models[1].look.trunks_color, Roster.alt_look(look).trunks_color)
	var key := InputEventKey.new()
	key.keycode = KEY_LEFT
	key.pressed = true
	row.get_viewport().push_input(key, true)
	assert_ne(board.names[1], custom.name)
	key.pressed = false
	row.get_viewport().push_input(key, true)
	for button in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_A]:
		for down in [true, false]:
			var pad := InputEventJoypadButton.new()
			pad.button_index = button
			pad.pressed = down
			row.get_viewport().push_input(pad, true)
			await wait_process_frames(1)
	assert_eq(board.names[1], custom.name)
	assert_eq(board.roles, ["P1", "P2", "CPU", "CPU"])
	assert_true(CawStore.remove(custom.id))


func test_copy_arrows_choose_a_wrestler_before_opening_the_editor() -> void:
	menu._show_caw()
	await wait_process_frames(2)
	var editor: CawEditor = menu._caw
	var row := editor._rows[1]
	await _click(row, row.size.x - 10)
	assert_eq(editor._page, "hub")
	if editor._page != "hub":
		return
	assert_string_contains(row.text, "Zip Volta")
	await _click(row, ArrowClick.text_middle(row))
	assert_eq(editor._page, "edit")
	assert_eq(editor._entry.get("name"), "Zip Volta II")


func test_deleting_an_earlier_wrestler_preserves_singles_and_tag_picks() -> void:
	for id in ["first", "second", "third"]:
		var entry := CawStore.blank()
		entry["id"] = "caw_" + id
		entry["name"] = id
		assert_true(CawStore.put(entry))
	menu._show_setup()
	menu._p1 = Roster.find("caw_second")
	menu._p2 = Roster.find("caw_third")
	menu._picks[2] = menu._p1
	menu._show_caw()
	assert_true(CawStore.remove("caw_first"))
	menu._caw._close()
	assert_string_contains(menu._rows[1].text, "second")
	assert_string_contains(menu._rows[2].text, "third")
	menu._change(0, -1)
	assert_string_contains(menu._rows[3].text, "second")
	CawStore.remove("caw_second")
	CawStore.remove("caw_third")


func test_loading_title_waits_then_fades_away() -> void:
	var cover := LoadingCover.new()
	add_child(cover)
	await wait_seconds(0.5)
	assert_true(is_instance_valid(cover), "stays up until the next scene has started")
	cover.start()
	await wait_process_frames(LoadingCover.SMOOTH_FRAMES - 2)
	assert_eq(cover._root.modulate.a, 1.0, "stays up until a few frames came smoothly")
	await wait_seconds(LoadingCover.FADE + 1.0)
	assert_false(is_instance_valid(cover), "then fades out and goes")


func test_keys_do_nothing_while_the_loading_title_is_up() -> void:
	var cover := LoadingCover.new()
	menu.get_viewport().add_child(cover)
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	key.pressed = true
	menu.get_viewport().push_input(key)
	assert_true(menu._title_screen.visible, "the player hasn't seen the menu yet")
	cover.free()
	menu.get_viewport().push_input(key)
	assert_false(menu._title_screen.visible, "now it is their turn")


## The way of a stick to one side, as a gamepad reports it, partly within one frame.
func _push_stick(axis: JoyAxis, side: float) -> void:
	for way: Array in [[0.2, 0.45], [0.6, 0.8], [0.95], [1.0], [0.0]]:
		for v: float in way:
			var event := InputEventJoypadMotion.new()
			event.axis = axis
			event.axis_value = v * side
			Input.parse_input_event(event)
			Input.flush_buffered_events()
		await wait_process_frames(1)


func test_one_push_of_a_stick_is_one_step() -> void:
	var steps := []
	var row := Button.new()               # like the rows of all menus, also those in the pause
	row.process_mode = Node.PROCESS_MODE_ALWAYS
	row.gui_input.connect(func(event: InputEvent) -> void:
		for action: String in ["ui_left", "ui_right"]:
			if event.is_action_pressed(action):
				steps.append(action))
	add_child_autofree(row)
	row.grab_focus()
	var cover := LoadingCover.new()
	add_child(cover)
	await _push_stick(JOY_AXIS_LEFT_X, 1.0)
	assert_eq(steps, [], "nothing moves while the loading title is up")
	cover.free()
	await _push_stick(JOY_AXIS_LEFT_X, 1.0)
	await _push_stick(JOY_AXIS_LEFT_X, 1.0)
	await _push_stick(JOY_AXIS_LEFT_X, -1.0)
	assert_eq(steps, ["ui_right", "ui_right", "ui_left"])
	steps.clear()
	get_tree().paused = true
	await _push_stick(JOY_AXIS_LEFT_X, 1.0)
	get_tree().paused = false
	assert_eq(steps, ["ui_right"], "while the game is paused")

	var names := NameEntry.new()
	add_child_autofree(names)
	names.open("NAME", "", 10)
	await _push_stick(JOY_AXIS_LEFT_Y, 1.0)
	assert_eq(names._text, "A", "one letter on")


func test_title_footer_shows_the_build_version() -> void:
	var version: String = ProjectSettings.get_setting("application/config/version")
	assert_ne(version, "")
	var labels: Array = menu._title_screen.find_children("*", "Label", true, false)
	var footers := labels.filter(func(l: Label) -> bool: return l.text == "build " + version)
	assert_eq(footers.size(), 1)
	assert_false(labels.any(func(l: Label) -> bool: return "playtest" in l.text.to_lower()))


func test_menu_music_plays_at_the_menu_level() -> void:
	await wait_seconds(1.0)
	assert_eq(AudioDirector.music_playing(), "theme_menu")
	var player: AudioStreamPlayer = AudioDirector._music[AudioDirector._music_on]
	assert_almost_eq(player.volume_db, AudioDirector.MENU_DB, 0.5, "same level as on the loading screen")
	AudioDirector.play_music("theme_menu", 0.0, true, AudioDirector.MENU_DB)
	assert_almost_eq(player.volume_db, AudioDirector.MENU_DB, 0.01, "asking again changes nothing")


func test_credits_show_the_engine_license_and_its_components() -> void:
	var text := CreditsScreen.engine_notices()
	assert_string_contains(text, "Permission is hereby granted")     # Godot's MIT text
	for component in ["The FreeType Project", "Jolt Physics", "Mbed TLS"]:
		assert_string_contains(text, component)
	menu._show_options()
	menu._credits_button.pressed.emit()
	assert_true(menu._credits.visible)
	assert_false(menu._options.visible)
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	menu._credits._unhandled_input(esc)
	assert_false(menu._credits.visible, "Esc / B goes back")
	assert_true(menu._options.visible)


func test_changing_an_option_leaves_a_maximized_window_alone() -> void:
	var D := DisplayServer
	assert_eq(Settings.window_mode_for(D.WINDOW_MODE_MAXIMIZED, false), D.WINDOW_MODE_MAXIMIZED)
	assert_eq(Settings.window_mode_for(D.WINDOW_MODE_WINDOWED, false), D.WINDOW_MODE_WINDOWED)
	assert_eq(Settings.window_mode_for(D.WINDOW_MODE_MAXIMIZED, true), D.WINDOW_MODE_FULLSCREEN)
	assert_eq(Settings.window_mode_for(D.WINDOW_MODE_FULLSCREEN, true), D.WINDOW_MODE_FULLSCREEN)
	assert_eq(Settings.window_mode_for(D.WINDOW_MODE_EXCLUSIVE_FULLSCREEN, true), D.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	assert_eq(Settings.window_mode_for(D.WINDOW_MODE_FULLSCREEN, false), D.WINDOW_MODE_WINDOWED)


func test_camera_options_are_independent_and_fit_the_panel() -> void:
	menu._show_options()
	await wait_process_frames(2)
	for key in ["reduce_shake", "reduce_flashes"]:
		var row: Button = menu._opt_rows[menu.OPTIONS.find(key)]
		assert_true(Settings._keys().has(key))
		row.pressed.emit()
		assert_true(Settings.get(key))
		assert_string_contains(row.text, "On")
		row.pressed.emit()
		assert_false(Settings.get(key))
	var box := menu._credits_button.get_parent() as VBoxContainer
	assert_lte(box.get_global_rect().end.y, 1040.0)


func test_ragdoll_option_works_with_mouse_keyboard_and_pad() -> void:
	menu._show_options()
	await wait_process_frames(2)
	assert_true(Settings._keys().has("ragdoll_falls"))
	var row: Button = menu._opt_rows[menu.OPTIONS.find("ragdoll_falls")]
	var quality := Settings.high_quality
	var replays := Settings.replays
	await _click(row, row.size.x - 10)
	assert_eq(Settings.ragdoll_falls, not _falls)
	assert_string_contains(row.text, "Ragdoll falls: " + ("Off" if _falls else "On"))
	row.grab_focus()
	var key := InputEventKey.new()
	key.keycode = KEY_LEFT
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_DPAD_RIGHT
	for event in [key, pad]:
		for down in [true, false]:
			event.pressed = down
			row.get_viewport().push_input(event, true)
			await wait_process_frames(1)
		assert_eq(Settings.ragdoll_falls, _falls if event == key else not _falls)
	assert_eq(Settings.high_quality, quality)
	assert_eq(Settings.replays, replays)


func test_arena_wraps_and_previews_in_singles_and_tag() -> void:
	var previous := GameState.exhibition_venue
	GameState.exhibition_venue = "tv"
	menu._show_setup()
	var row: Button = menu._rows[menu.ARENA_ROW]
	row.grab_focus()
	await wait_process_frames(2)
	await _click(row, 10)
	assert_eq(GameState.exhibition_venue, "spectacular")
	assert_eq(menu._stage.arena.venue, "spectacular")
	assert_true(menu._stage.preview_venue)
	menu._change(0, -1)
	await wait_process_frames(2)
	assert_true(row.visible)
	assert_string_contains(row.text, "Championship Spectacular")
	assert_lte(row.get_parent().get_global_rect().end.y, 1040.0)
	await _click(row, row.size.x - 10)
	assert_eq(GameState.exhibition_venue, "tv")
	assert_eq(menu._stage.arena.venue, "tv")
	menu._start_button.grab_focus()
	assert_false(menu._stage.preview_venue)
	GameState.exhibition_venue = previous


func test_title_accepts_a_click_and_audio_meter_tracks_changes() -> void:
	var start := menu._title_screen.find_children("*", "Button", true, false)[0] as Button
	await _click(start, start.size.x * 0.5)
	assert_true(menu._setup.visible)
	menu._show_options()
	await wait_process_frames(2)
	assert_true(menu._meter.is_visible_in_tree())
	assert_eq(menu._meter.get_child(4).color, MatchBoard.GOLD)
	assert_ne(menu._meter.get_child(5).color, MatchBoard.GOLD)
	await _click(menu._opt_rows[0], 650)
	assert_eq(menu._meter.get_child(5).color, MatchBoard.GOLD)
	for i in menu.OPTIONS.size():
		menu._opt_rows[i].grab_focus()
		assert_ne(menu._option_help.text, "")
		assert_eq(menu._meter.visible, i < 3)
	menu._credits_button.grab_focus()
	assert_false(menu._option_help.is_visible_in_tree())


func test_creator_tabs_are_clickable_and_preserve_a_long_name() -> void:
	menu._show_caw()
	var editor: CawEditor = menu._caw
	var entry := CawStore.blank()
	entry.name = "W".repeat(CawStore.NAME_MAX)
	editor._edit(entry, false)
	await wait_process_frames(3)
	var tab := editor._strip.get_child(4) as Button
	assert_lte(editor._title.size.x, 680.0)
	assert_lte(editor._strip.size.x, 680.0)
	await _click(tab, tab.size.x / 2)
	await wait_process_frames(2)
	assert_eq(editor._tab, 4)
	assert_eq(editor._title.text, entry.name)
	assert_true(editor._rows[0].has_focus())


func test_copy_preview_follows_the_pick_and_returns_to_the_lineup() -> void:
	menu._show_caw()
	await wait_process_frames(3)
	var editor: CawEditor = menu._caw
	editor._rows[1].grab_focus()
	assert_eq(editor.stage._hero.look, Roster.builtin()[0].look)
	editor._step_copy(1)
	assert_eq(editor.stage._hero.look, Roster.builtin()[1].look)
	assert_string_contains(editor._info.text, "Volt Shock")
	editor._close()
	assert_eq(editor.stage.focus(), "card")
