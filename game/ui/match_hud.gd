class_name MatchHud
extends CanvasLayer
## 90s arcade style HUD: slanted neon health bars with momentum meters and names,
## a banner for big moments, popups, a screen flash, and a controls overlay (F1).

var meters := MatchMeters.new()
const BANNER_SIZE := 96
const BANNER_WIDTH := 1600.0
var _banner: Label
var _banner_time := 0.0
var _help: Label
var _root: Control
var _count_label: Label
var _popups: Array[Dictionary] = []
var _flash: ColorRect
var _card: EntranceCard
var _help_wanted := true


func setup(wrestlers: Array[Wrestler], help_text: String) -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.add_child(meters)
	meters.setup(wrestlers)

	_banner = Label.new()
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.position = Vector2(-BANNER_WIDTH / 2.0, 150)
	_banner.size = Vector2(BANNER_WIDTH, 120)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_font_size_override("font_size", BANNER_SIZE)
	_banner.add_theme_color_override("font_color", Color("ffd400"))
	_banner.add_theme_color_override("font_outline_color", Color("ff2bd6"))
	_banner.add_theme_constant_override("outline_size", 18)
	_banner.modulate.a = 0.0
	_root.add_child(_banner)

	_count_label = Label.new()
	_count_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_count_label.position = Vector2(-200, 30)
	_count_label.size = Vector2(400, 60)
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_label.add_theme_font_size_override("font_size", 40)
	_count_label.add_theme_color_override("font_color", Color("ffd400"))
	_count_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_count_label.add_theme_constant_override("outline_size", 10)
	_root.add_child(_count_label)

	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_flash)

	_help = Label.new()
	_help.text = help_text + "\n\nF1: hide controls    Esc / Start: pause"
	_help.position = Vector2(24, 0)
	_help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_help.offset_top = -170
	_help.offset_left = 24
	_help.add_theme_font_size_override("font_size", 20)
	_help.add_theme_color_override("font_outline_color", Color.BLACK)
	_help.add_theme_constant_override("outline_size", 6)
	_root.add_child(_help)


## Ring-out count (0 hides it).
func show_count(n: int) -> void:
	_count_label.text = "OUTSIDE: %d" % n if n > 0 else ""


## Show the pinned wrestler's kick-out progress (null hides the meter).
func show_kickout(w: Wrestler, progress: float) -> void:
	meters.cover(w, progress)
	_update_help()


func _update_help() -> void:
	_help.visible = _help_wanted and meters.visible and meters.pinned == null


func banner(text: String, seconds: float = 1.6) -> void:
	_banner.text = text
	# long banners ("WORLD HEAVYWEIGHT TITLE MATCH") shrink to fit across the screen
	var widest := 0.0
	for line in text.split("\n"):
		widest = maxf(widest, _banner.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1,
			BANNER_SIZE).x)
	_banner.add_theme_font_size_override("font_size", BANNER_SIZE if widest <= BANNER_WIDTH - 60.0
		else maxi(int(BANNER_SIZE * (BANNER_WIDTH - 60.0) / widest), 36))
	_banner_time = seconds
	_banner.modulate.a = 1.0
	_banner.scale = Vector2(1.3, 1.3)
	_banner.pivot_offset = _banner.size / 2


## Short callout next to a wrestler's health bar ("PARRY!", "SPECIAL!").
func popup(text: String, w: Wrestler) -> void:
	if not meters.fighters.has(w):
		return
	var f := meters.fighters[w]
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 34)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", MatchMeters.INK)
	l.add_theme_constant_override("outline_size", 10)
	l.size = Vector2(600, 50)
	l.position = Vector2(56, 250 if w.teammate else 148)
	if f.right:
		l.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		l.position.x = -656
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	meters.add_child(l)
	_popups.append({"label": l, "t": 1.1})


func show_bars(on: bool) -> void:
	meters.visible = on
	_update_help()


func name_card(title: String, subtitle: String, color: Color, champion: bool) -> void:
	if _card == null:
		_card = EntranceCard.new()
		_root.add_child(_card)
	_card.present(title, subtitle, color, champion)


func hide_name_card(immediate := false) -> void:
	if _card:
		_card.dismiss(immediate)


func flash() -> void:
	_flash.color.a = 0.0 if Settings.reduce_flashes else 0.22    # leave the actual contact visible through the flash


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_F1:
		_help_wanted = not _help_wanted
		_update_help()


func _process(delta: float) -> void:
	_flash.color.a = move_toward(_flash.color.a, 0.0, delta * 2.5)
	for p in _popups.duplicate():
		p["t"] -= delta
		var l: Label = p["label"]
		l.position.y += delta * 24.0
		l.modulate.a = clampf(p["t"] / 0.3, 0.0, 1.0)
		if p["t"] <= 0.0:
			l.queue_free()
			_popups.erase(p)
	if _banner_time > 0.0:
		_banner_time -= delta
		_banner.scale = _banner.scale.lerp(Vector2.ONE, delta * 12.0)
		if _banner_time < 0.3:
			_banner.modulate.a = maxf(0.0, _banner_time / 0.3)
