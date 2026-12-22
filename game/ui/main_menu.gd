extends Node
## Front end over the live arena: a title screen ("PRESS START"), the match setup panel
## with the chosen wrestlers standing in the ring beside it, and an options screen.
## Fully usable with keyboard or gamepad (up/down to move, left/right to change).

const MODES := ["1P vs CPU", "2P Versus", "Practice (vs Dummy)", "CPU vs CPU", "Tag Team (2v2)"]
const TAG := 4
const ARENA_ROW := 7
const ROWS := 9
const TAG_ORDER := [0, 2, 1, 3]   # Match order alternates teams.
## What the player has chosen for the next match.
const CHOICES := ["_mode", "_p1", "_p2", "_difficulty", "_rules", "_picks", "_humans"]

var _mode := 0
var _p1 := 0
var _p2 := 2
var _difficulty := 2
var _rules := 0
# tag team: team A slots 0-1, team B slots 2-3
var _picks := [0, 1, 2, 0]
var _humans := [true, false, false, false]
var _rows: Array[Button] = []
var _stage: MenuStage
var _title_screen: Control
var _setup: Control
var _options: Control
var _opt_rows: Array[Button] = []
var _start_button: Button
var _caw: CawEditor
var _roster_before_edit: Array
var _pick_info: Label
var _board: MatchBoard
var _credits: CreditsScreen
var _credits_button: Button
static var _left := {}         # the choices and the row of the options that reload() returns to
var in_steps := false          ## the loading screen builds the menu part by part, with build()
var reloads := ShaderWarmup.works()      ## a change of the graphics goes through the loading screen
var _parts: Array[Callable] = []
var _total := 1
var _layer: CanvasLayer


func _ready() -> void:
	Signs.learn()
	_stage = MenuStage.new()
	_stage.in_steps = true
	add_child(_stage)
	_layer = CanvasLayer.new()
	add_child(_layer)
	# the title has a filter over it, which has to be compiled before the arena keeps the graphics driver busy
	_parts = [_stage.light.bind("tv"), _build_title_screen, _stage.open.bind("tv"), _stage.put_up_ring, _build_setup,
		_build_editor, _stage.hire, _stage.hire, _finish]
	_total = _parts.size()
	if not in_steps:
		while build():
			pass
		show_stage()


## Build the next part of the menu. False when that was the last one.
func build() -> bool:
	(_parts.pop_front() as Callable).call()
	return not _parts.is_empty()


## How much of the menu is there, from 0 to 1.
func built() -> float:
	return 1.0 - float(_parts.size()) / _total


## What the first match shows for the first time, out of sight in the 3D scene behind the menu.
func warm_up(everything: bool) -> WarmUp:
	var out := WarmUp.new(everything)
	_stage.add_child(out)
	return out


## Everything is ready to be seen.
func show_stage() -> void:
	_stage.reveal()


func _build_title_screen() -> void:
	add_child(CrtOverlay.new())
	AudioDirector.play_music("theme_menu", 1.0, true, AudioDirector.MENU_DB)
	AudioDirector.crowd_ambience(true)
	AudioDirector.set_crowd(0.35)
	_title_screen = _build_title()
	_layer.add_child(_title_screen)
	_credits = CreditsScreen.new()
	_credits.closed.connect(func() -> void:
		_options.visible = true
		_credits_button.grab_focus())
	_layer.add_child(_credits)


func _build_setup() -> void:
	_setup = Control.new()
	_setup.set_anchors_preset(Control.PRESET_FULL_RECT)
	_setup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_setup.visible = false
	_layer.add_child(_setup)
	_board = MatchBoard.new()
	_setup.add_child(_board)
	MenuPlate.mount(_setup, Rect2(40, 40, 760, 1000), MatchBoard.PINK)
	var box := VBoxContainer.new()
	box.position = Vector2(80, 60)
	box.custom_minimum_size = Vector2(680, 0)
	box.add_theme_constant_override("separation", 5)
	_setup.add_child(box)

	box.add_child(_logo(84, 31))
	box.add_child(Control.new())

	for i in ROWS:
		var b := Button.new()
		b.add_theme_font_size_override("font_size", 30)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		ArrowClick.track(b)
		b.gui_input.connect(_on_row_input.bind(i))
		b.pressed.connect(_on_row_pressed.bind(i))
		box.add_child(b)
		_rows.append(b)
	var start := Button.new()
	start.text = "★  START MATCH  ★"
	start.add_theme_font_size_override("font_size", 38)
	start.add_theme_color_override("font_color", Color("ffd400"))
	start.pressed.connect(_start)
	box.add_child(start)
	_start_button = start
	MatchBoard.style_button(start, MatchBoard.GOLD)
	var career := Button.new()
	career.text = "★  CAREER  ★"
	career.add_theme_font_size_override("font_size", 30)
	career.add_theme_color_override("font_color", Color("00e5ff"))
	career.pressed.connect(_show_career)
	MatchBoard.style_button(career, MatchBoard.BLUE)
	box.add_child(career)
	var caw := Button.new()
	caw.text = "Create-a-Wrestler"
	caw.add_theme_font_size_override("font_size", 24)
	caw.pressed.connect(_show_caw)
	MatchBoard.style_button(caw, Color("554d78"))
	box.add_child(caw)
	var opts := Button.new()
	opts.text = "Options"
	opts.add_theme_font_size_override("font_size", 24)
	opts.pressed.connect(_show_options)
	MatchBoard.style_button(opts, Color("554d78"))
	box.add_child(opts)
	var quit := Button.new()
	quit.text = "Quit"
	quit.add_theme_font_size_override("font_size", 24)
	quit.pressed.connect(get_tree().quit)
	MatchBoard.style_button(quit, Color("554d78"))
	box.add_child(quit)

	_pick_info = Label.new()
	_pick_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pick_info.add_theme_font_size_override("font_size", 20)
	_pick_info.add_theme_color_override("font_color", Color("ffd400"))
	_pick_info.clip_text = true
	_pick_info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_pick_info.custom_minimum_size = Vector2(680, 30)
	box.add_child(_pick_info)
	var hint := Label.new()
	hint.text = "↑↓ select   ←→ change   Enter / A: start"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 18)
	box.add_child(hint)
	for button in [start, career, caw, opts, quit]:
		button.focus_entered.connect(_show_pick_info.bind(-1))
	for i in ROWS:
		_rows[i].focus_entered.connect(_show_pick_info.bind(i))


func _build_editor() -> void:
	_options = _build_options()
	_layer.add_child(_options)
	_caw = CawEditor.new()
	_caw.stage = _stage
	_layer.add_child(_caw)
	_caw.closed.connect(_on_caw_closed)


func _finish() -> void:
	_mode = clampi(int(DevTools.get_arg("menu_mode", "0")), 0, MODES.size() - 1)   # dev: screenshot a mode
	for key: String in CHOICES:
		if _left.has(key):
			set(key, _left[key])
	_refresh()
	if _left.has("row"):
		_show_setup()                    # the options open from there, with the chosen arena behind them
		_show_options()
		_opt_rows[_left["row"]].grab_focus()
		_left.clear()
	elif DevTools.has_arg("menu_mode"):
		_show_setup()
	elif DevTools.get_arg("menu", "") == "options":
		_show_options()
	elif DevTools.get_arg("menu", "") == "credits":
		_show_options()
		_show_credits()
	elif DevTools.get_arg("menu", "") == "caw":          # dev: --menu=caw [--caw_tab=N --caw_row=N --caw_name]
		_show_caw()
		if DevTools.has_arg("caw_tab"):
			_caw._copy_roster()
			_caw._set_tab(int(DevTools.get_arg("caw_tab")))
			if DevTools.has_arg("caw_row"):               # dev: --caw_row=N  focus row N
				_caw._focus_row(int(DevTools.get_arg("caw_row")))
			if DevTools.has_arg("caw_name"):              # dev: --caw_name  open the name entry
				_caw._on_row_pressed(0)


func _enter_setup() -> void:
	AudioDirector.play("bell", Vector3.ZERO, -10.0)
	_show_setup()


func _unhandled_input(event: InputEvent) -> void:
	if _title_screen.visible and (event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed():
		_enter_setup()
		get_viewport().set_input_as_handled()
	elif _options.visible and event.is_action_pressed("ui_cancel"):
		_close_options()
		get_viewport().set_input_as_handled()


func _show_caw() -> void:
	_roster_before_edit = Roster.all().map(func(e: Dictionary) -> String: return e["id"])
	_title_screen.visible = false
	_setup.visible = false
	_options.visible = false
	_caw.open()


func _on_caw_closed() -> void:
	# Deleting a wrestler shifts later picks. Only fall back to the old slot if
	# the selected wrestler was deleted.
	var last := Roster.all().size() - 1
	var restore := func(pick: int) -> int:
		var index := Roster.find(_roster_before_edit[pick])
		return index if index >= 0 else mini(pick, last)
	_p1 = restore.call(_p1)
	_p2 = restore.call(_p2)
	for i in _picks.size():
		_picks[i] = restore.call(_picks[i])
	_refresh()
	_show_setup()


## Keep the finisher visible even when a custom tagline needs to be shortened.
func _show_pick_info(row: int) -> void:
	_stage.preview_venue = row == ARENA_ROW
	var pick := -1
	if _mode == TAG and row >= 1 and row <= 4:
		pick = _picks[row - 1]
	elif _mode != TAG and (row == 1 or row == 2):
		pick = _p1 if row == 1 else _p2
	if pick < 0:
		_pick_info.text = ""
		return
	var e := Roster.get_entry(pick)
	var fin := Movesets.move_name(Movesets.resolve(e.get("moves", {}))["finisher"])
	var finisher := "Finisher: " + fin
	var tagline := String(e.get("tagline", ""))
	_pick_info.text = finisher + ("  ·  CREATED" if e.get("caw", false) else "")
	if not tagline.is_empty():
		_pick_info.text += "  ·  " + tagline


func _show_setup() -> void:
	_title_screen.visible = false
	_options.visible = false
	_caw.visible = false
	_setup.visible = true
	_update_lineup()
	_pick_info.text = ""
	_start_button.grab_focus()


## The game's logo: chrome SLAMQUAKE! over a hot yellow subtitle, as on the box art.
func _logo(size: int, sub_size: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", -int(size * 0.12))
	var title := Label.new()
	title.text = "SLAMQUAKE!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", size)
	title.add_theme_color_override("font_color", Color("eef2ff"))
	title.add_theme_color_override("font_outline_color", Color("ff2bd6"))
	title.add_theme_constant_override("outline_size", maxi(8, size / 9))
	title.add_theme_color_override("font_shadow_color", Color("3a0a6e"))
	title.add_theme_constant_override("shadow_offset_x", size / 30)
	title.add_theme_constant_override("shadow_offset_y", size / 14)
	box.add_child(title)
	var sub := Label.new()
	sub.text = "SUPLEX SPECTACULAR!"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", sub_size)
	sub.add_theme_color_override("font_color", Color("ffd400"))
	sub.add_theme_color_override("font_outline_color", Color("ff4a00"))
	sub.add_theme_constant_override("outline_size", maxi(6, sub_size / 6))
	sub.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	sub.add_theme_constant_override("shadow_offset_y", sub_size / 10)
	box.add_child(sub)
	return box


func _build_title() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dim := ColorRect.new()
	dim.color = Color("09051b82")
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var ribbon := MenuPlate.mount(root, Rect2(-665, 548, 1330, 96), MatchBoard.BLUE)
	ribbon.set_anchors_preset(Control.PRESET_CENTER_TOP)
	var logo := _logo(220, 84)
	logo.set_anchors_preset(Control.PRESET_CENTER_TOP)
	logo.position = Vector2(-800, 150)
	logo.size = Vector2(1600, 340)
	root.add_child(logo)
	var tag := Label.new()
	tag.text = "BIG MUSCLES.  BIGGER EGOS.  EARTH-SHATTERING SLAMS."
	tag.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tag.position = Vector2(-700, 570)
	tag.size = Vector2(1400, 60)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 40)
	tag.add_theme_color_override("font_color", Color("ffd400"))
	tag.add_theme_color_override("font_outline_color", Color.BLACK)
	tag.add_theme_constant_override("outline_size", 2)
	root.add_child(tag)
	var press := Button.new()
	press.text = "▶   PRESS START"
	press.focus_mode = Control.FOCUS_NONE
	press.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	press.position = Vector2(-272, -260)
	press.size = Vector2(544, 100)
	press.add_theme_font_size_override("font_size", 52)
	press.add_theme_color_override("font_color", MatchBoard.GOLD)
	MatchBoard.style_button(press, MatchBoard.GOLD)
	press.pressed.connect(_enter_setup)
	root.add_child(press)
	var tw := press.create_tween().set_loops()
	tw.tween_property(press, "modulate:a", 0.77, 0.85)
	tw.tween_property(press, "modulate:a", 1.0, 0.85)
	var foot := Label.new()
	foot.text = "build %s" % ProjectSettings.get_setting("application/config/version")
	foot.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	foot.position = Vector2(-500, -90)
	foot.size = Vector2(1000, 40)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_theme_font_size_override("font_size", 24)
	foot.add_theme_color_override("font_outline_color", Color.BLACK)
	foot.add_theme_constant_override("outline_size", 5)
	foot.add_theme_color_override("font_color", Color.WHITE)
	root.add_child(foot)
	return root


# ---------------------------------------------------------------- options

const OPTIONS := ["music_volume", "sfx_volume", "crowd_volume", "fullscreen", "high_quality", "crt", "entrances", "replays",
	"ragdoll_falls", "reduce_shake", "reduce_flashes"]
const OPTION_NAMES := {"music_volume": "Music", "sfx_volume": "Sound effects", "crowd_volume": "Crowd",
	"fullscreen": "Fullscreen", "high_quality": "Graphics", "crt": "CRT filter (menus)", "entrances": "Entrances",
	"replays": "Instant replays", "ragdoll_falls": "Ragdoll falls",
	"reduce_shake": "Reduce camera shake", "reduce_flashes": "Reduce flashes"}


const OPTION_HELP := {
	"music_volume": "Adjust the menu, entrance and victory music.",
	"sfx_volume": "Adjust strikes, slams, rope sounds and the bell.",
	"crowd_volume": "Adjust arena ambience, chants and crowd reactions.",
	"fullscreen": "Switch between fullscreen and windowed play.",
	"high_quality": "Low suits most laptops. High needs a graphics card.",
	"crt": "Add a retro scanline effect to menus.",
	"entrances": "Show the walkouts before the opening bell.",
	"replays": "Show a slow-motion highlight after the match.",
	"ragdoll_falls": "Let arms and legs react to knockdowns and floor contact.",
	"reduce_shake": "Keep the camera steady during impacts.",
	"reduce_flashes": "Tone down bright impact and arena effects.",
}
var _option_title: Label
var _option_help: Label
var _meter: HBoxContainer


func _build_options() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.visible = false
	MenuPlate.mount(root, Rect2(40, 40, 760, 1000), MatchBoard.BLUE, "SLAMQUAKE   /   SETTINGS")
	var card := MenuPlate.mount(root, Rect2(-440, 222, 880, 268), MatchBoard.GOLD, "AUDIO")
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.position += Vector2(MenuStage.BOARD_CENTER, 0)
	_option_title = Label.new()
	_option_title.position = Vector2(36, 42)
	MenuPlate.heading(_option_title, 810, 43)
	card.add_child(_option_title)
	_option_help = Label.new()
	_option_help.position = Vector2(36, 118)
	_option_help.size = Vector2(810, 82)
	_option_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_option_help.add_theme_font_size_override("font_size", 28)
	card.add_child(_option_help)
	_meter = HBoxContainer.new()
	_meter.position = Vector2(36, 215)
	_meter.add_theme_constant_override("separation", 7)
	for i in 10:
		var segment := ColorRect.new()
		segment.custom_minimum_size = Vector2(74, 18)
		_meter.add_child(segment)
	card.add_child(_meter)
	var box := VBoxContainer.new()
	box.position = Vector2(80, 91)
	box.custom_minimum_size = Vector2(680, 0)
	box.add_theme_constant_override("separation", 9)
	root.add_child(box)
	var title := Label.new()
	title.text = "OPTIONS"
	MenuPlate.heading(title, 680, 64)
	box.add_child(title)
	for i in OPTIONS.size():
		var b := Button.new()
		b.add_theme_font_size_override("font_size", 30)
		ArrowClick.track(b)
		MatchBoard.style_button(b, _option_color(i))
		b.focus_entered.connect(_describe_option.bind(i))
		b.gui_input.connect(_on_option_input.bind(i))
		b.pressed.connect(func() -> void: _change_option(i, ArrowClick.step()))
		box.add_child(b)
		_opt_rows.append(b)
	var credits := Button.new()
	credits.text = "Credits & licenses"
	credits.add_theme_font_size_override("font_size", 30)
	MatchBoard.style_button(credits, MatchBoard.GOLD)
	credits.focus_entered.connect(card.hide)
	credits.pressed.connect(_show_credits)
	box.add_child(credits)
	_credits_button = credits
	var back := Button.new()
	back.text = "Back"
	back.add_theme_font_size_override("font_size", 30)
	MatchBoard.style_button(back, MatchBoard.GOLD)
	back.focus_entered.connect(card.hide)
	back.pressed.connect(_close_options)
	box.add_child(back)
	var hint := Label.new()
	hint.text = "←→ change   Esc / B: back (settings are saved)"
	hint.add_theme_font_size_override("font_size", 18)
	box.add_child(hint)
	_refresh_options()
	return root


func _option_color(i: int) -> Color:
	return MatchBoard.GOLD if i < 3 else (MatchBoard.BLUE if i < 6 else MatchBoard.PINK)


func _describe_option(i: int) -> void:
	var card := _option_title.get_parent() as MenuPlate
	card.show()
	card.accent = _option_color(i)
	card.strap = "AUDIO" if i < 3 else ("DISPLAY" if i < 6 else "MATCH PRESENTATION")
	card.queue_redraw()
	var key: String = OPTIONS[i]
	_option_title.text = _opt_rows[i].text.trim_prefix("◀").trim_suffix("▶").strip_edges().to_upper()
	MenuPlate.fit(_option_title, 810, 43)
	_option_help.text = OPTION_HELP[key]
	_meter.visible = i < 3
	if _meter.visible:
		var level := roundi(float(Settings.get(key)) * 10)
		for j in 10:
			(_meter.get_child(j) as ColorRect).color = MatchBoard.GOLD if j < level else Color("403654")


func _refresh_options() -> void:
	for i in OPTIONS.size():
		var key: String = OPTIONS[i]
		var v: Variant = Settings.get(key)
		var shown := "%d" % roundi(float(v) * 10.0) if v is float else ("On" if v else "Off")
		if key == "high_quality":
			shown = "High" if v else "Low (faster)"
		_opt_rows[i].text = "◀  %s: %s  ▶" % [OPTION_NAMES[key], shown]


func _on_option_input(event: InputEvent, i: int) -> void:
	for action: String in ["ui_left", "ui_right"]:
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()      # first: the graphics option takes this menu out of the tree
			_change_option(i, -1 if action == "ui_left" else 1)
			return


func _change_option(i: int, step: int) -> void:
	var key: String = OPTIONS[i]
	var v: Variant = Settings.get(key)
	if v is float:
		Settings.set(key, clampf(snappedf(float(v) + step * 0.1, 0.1), 0.0, 1.0))
	else:
		Settings.set(key, not v)
	if key == "high_quality" and reloads:
		_reload(i)
		return
	Settings.apply()
	for c in get_children():
		if c is CrtOverlay:
			c.visible = Settings.crt
	AudioDirector.play("hit_light", Vector3.ZERO, -12.0)
	_refresh_options()
	_describe_option(i)


## High and Low have different shaders. Making them takes seconds, in which the picture would stand still, so this goes
## through the loading screen. It sets the new quality once this menu is gone, and comes back to the same row. Nothing is
## saved before the player closes the options: whoever has to stop the game now gets the old quality back.
func _reload(row: int) -> void:
	for key: String in CHOICES:
		_left[key] = get(key)
	_left["row"] = row
	var boot: Node = (load("res://ui/boot.tscn") as PackedScene).instantiate()
	boot.again = true
	get_tree().change_scene_to_node(boot)


func _show_options() -> void:
	_title_screen.visible = false
	_setup.visible = false
	_options.visible = true
	_opt_rows[0].grab_focus()


func _show_credits() -> void:
	_options.visible = false
	_credits.open()


func _close_options() -> void:
	Settings.save()
	_show_setup()


func _refresh() -> void:
	_update_lineup()
	for r in _rows:
		r.visible = true
		r.disabled = false
		r.focus_mode = Control.FOCUS_ALL
		r.remove_theme_font_size_override("font_size")
		r.add_theme_font_size_override("font_size", 30)
	_rows[ARENA_ROW].text = "◀  Arena: %s  ▶" % Venues.NAMES[GameState.exhibition_venue]
	_rows[0].text = "◀  Mode: %s  ▶" % MODES[_mode]
	if _mode == TAG:
		_refresh_tag()
		_style_setup()
		return
	_rows[5].visible = false
	_rows[6].visible = false
	var names := Roster.all().map(func(e: Dictionary) -> String: return e["name"])
	_rows[1].text = "◀  %s: %s  ▶" % [_controller_label(0), names[_p1]]
	_rows[2].text = "◀  %s: %s  ▶" % [_controller_label(1), names[_p2]]
	_rows[3].text = "◀  CPU Difficulty: %s  ▶" % GameState.DIFFICULTIES[_difficulty]
	_rows[3].disabled = _mode == 1 or _mode == 2
	_rows[4].text = "◀  Rules: %s  ▶" % GameState.RULES.values()[_rules]
	_rows[8].text = "Controls: gamepads 1–4, or keyboard (P1 WASD+JIKL, P2 arrows+numpad)"
	_rows[8].add_theme_font_size_override("font_size", 18)
	_rows[8].focus_mode = Control.FOCUS_NONE
	_style_setup()


func _style_setup() -> void:
	for i in _rows.size():
		var b := _rows[i]
		var color := Color("554d78")
		if i > 0 and i <= (4 if _mode == TAG else 2):
			color = MatchBoard.PINK if i <= (2 if _mode == TAG else 1) else MatchBoard.BLUE
		MatchBoard.style_button(b, color)
		var px := b.get_theme_font_size("font_size")
		var font := b.get_theme_font("font")
		while px > 14 and font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 650:
			px -= 1
		b.add_theme_font_size_override("font_size", px)


func _refresh_tag() -> void:
	var names := Roster.all().map(func(e: Dictionary) -> String: return e["name"])
	for i in 4:
		var who := _controller_label(i)
		_rows[1 + i].text = "◀  Team %s · %s: %s  ▶" % ["A" if i < 2 else "B", who, names[_picks[i]]]
		_rows[1 + i].add_theme_font_size_override("font_size", 26)
	_rows[5].text = "◀  CPU Difficulty: %s  ▶" % GameState.DIFFICULTIES[_difficulty]
	_rows[5].disabled = not _humans.has(false)
	_rows[6].text = "◀  Rules: %s  ▶" % GameState.RULES.values()[_rules]
	_rows[8].text = "←→ wrestler · Enter / A on a slot: Human ⇄ CPU · players get pads/keys in order"
	_rows[8].add_theme_font_size_override("font_size", 18)
	_rows[8].focus_mode = Control.FOCUS_NONE


func _controller_label(i: int) -> String:
	if _mode == TAG:
		return "P%d" % _humans.slice(0, i + 1).count(true) if _humans[i] else "CPU"
	if _mode == 3:
		return "CPU %d" % (i + 1)
	if i == 0 or _mode == 1:
		return "P%d" % (i + 1)
	return "DUMMY" if _mode == 2 else "CPU"


## Resolve duplicate gear in match order, then draw the teams in menu order.
func _update_lineup() -> void:
	if _stage == null:
		return
	var picks: Array = _picks if _mode == TAG else [_p1, _p2]
	var entries := picks.map(func(p: int) -> Dictionary: return Roster.get_entry(p))
	var roles := []
	var used := {}
	for i in (TAG_ORDER if _mode == TAG else [0, 1]):
		if used.has(picks[i]):
			entries[i] = entries[i].duplicate()
			entries[i].look = Roster.alt_look(entries[i].look)
		used[picks[i]] = true
	for i in picks.size():
		roles.append(_controller_label(i))
	if _setup.visible:
		_stage.set_venue(GameState.exhibition_venue)
		_stage.match_card(entries)
		_board.versus(entries, roles)
	else:
		_stage.show_lineup(entries.map(func(e: Dictionary) -> WrestlerLook: return e.look))


func _on_row_input(event: InputEvent, row: int) -> void:
	var step := 0
	if event.is_action_pressed("ui_left"):
		step = -1
	elif event.is_action_pressed("ui_right"):
		step = 1
	if step == 0:
		return
	_change(row, step)
	_show_pick_info(row)
	get_viewport().set_input_as_handled()


func _on_row_pressed(row: int) -> void:
	if _mode == TAG and row >= 1 and row <= 4 and not ArrowClick.clicked_arrow(_rows[row]):
		_humans[row - 1] = not _humans[row - 1]
		_refresh()
		return
	_change(row, ArrowClick.step())
	_show_pick_info(row)


func _change(row: int, step: int) -> void:
	if row == ARENA_ROW:
		var ids := Venues.NAMES.keys()
		GameState.exhibition_venue = ids[wrapi(ids.find(GameState.exhibition_venue) + step, 0, ids.size())]
		_refresh()
		return
	var n := Roster.all().size()
	if _mode == TAG and row > 0:
		match row:
			1, 2, 3, 4: _picks[row - 1] = wrapi(_picks[row - 1] + step, 0, n)
			5: _difficulty = wrapi(_difficulty + step, 1, GameState.DIFFICULTIES.size())
			6: _rules = wrapi(_rules + step, 0, GameState.RULES.size())
		_refresh()
		return
	match row:
		0: _mode = wrapi(_mode + step, 0, MODES.size())
		1: _p1 = wrapi(_p1 + step, 0, n)
		2: _p2 = wrapi(_p2 + step, 0, n)
		3: _difficulty = wrapi(_difficulty + step, 1, GameState.DIFFICULTIES.size())
		4: _rules = wrapi(_rules + step, 0, GameState.RULES.size())
	_refresh()


func _start() -> void:
	GameState.rules = GameState.RULES.keys()[_rules]
	if _mode == TAG:
		# HUD order: A1, B1, A2, B2 (left/right bars per team); humans take input slots in menu order
		var slots := {}
		var next := 0
		for i in 4:
			if _humans[i]:
				slots[i] = next
				next += 1
		GameState.match_entrants.clear()
		for i in TAG_ORDER:
			GameState.match_entrants.append({"roster": _picks[i], "control": "human" if _humans[i] else "cpu",
				"slot": slots.get(i, 0), "difficulty": _difficulty, "team": 0 if i < 2 else 1})
		_go()
		return
	var human := "human"
	var cpu := "cpu"
	var p1 := {"roster": _p1, "control": human, "slot": 0, "difficulty": _difficulty}
	var p2 := {"roster": _p2, "control": cpu, "slot": 1, "difficulty": _difficulty}
	match _mode:
		1: p2["control"] = human
		2: p2["difficulty"] = 0
		3: p1["control"] = cpu
	GameState.match_entrants = [p1, p2]
	GameState.rules = GameState.RULES.keys()[_rules]
	_go()


func _show_career() -> void:
	GameState.career = null
	get_tree().change_scene_to_file("res://ui/career.tscn")


func _go() -> void:
	GameState.career = null            # exhibition match
	GameState.end_career_match()
	AudioDirector.play_music("", 0.6)
	AudioDirector.crowd_ambience(false)
	get_tree().change_scene_to_file("res://match/match.tscn")
