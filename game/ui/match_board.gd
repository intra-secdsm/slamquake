class_name MatchBoard
extends Control
## Lower third shared by exhibition, tonight's career match and its result.
## One entry per menu slot, in team order. All text is plain, including custom names.

const PINK := Color("ff47b5")
const BLUE := Color("36e4ff")
const GOLD := Color("ffda55")
const INK := Color("100d24")
const MINT := Color("66ffbf")
const WIDTH := 928.0

var names: Array = []
var roles: Array = []
var headline := ""
var awards: Array = []
var accent := GOLD
var _font := FontVariation.new()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	anchor_left = 0.5
	anchor_top = 0.5
	anchor_right = 0.5
	anchor_bottom = 0.5
	offset_left = MenuStage.BOARD_CENTER - WIDTH / 2
	offset_top = 358
	_font.base_font = get_theme_default_font()
	_font.variation_embolden = 0.65
	_font.variation_transform = Transform2D(Vector2.RIGHT, Vector2(-0.12, 1), Vector2.ZERO)
	hide()


func versus(entries: Array, labels: Array) -> void:
	names = entries.map(func(e: Dictionary) -> String: return e["name"].to_upper())
	roles = labels
	headline = ""
	show()
	queue_redraw()


func result(title: String, winners: String, color: Color, unlocked: Array) -> void:
	headline = title
	names = [winners.to_upper()]
	accent = color
	awards = unlocked
	show()
	queue_redraw()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.22)


func _bar(x: float, y: float, w: float, h: float, col: Color) -> void:
	var slant := h * 0.2
	draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + w, y),
		Vector2(x + w - slant, y + h), Vector2(x - slant, y + h)]), col)


func _text(value: String, x: float, y: float, width: float, px: int, color: Color) -> void:
	while px > 12 and _font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	var baseline := y + (_font.get_ascent(px) - _font.get_descent(px)) * 0.5
	draw_string(_font, Vector2(x, baseline), value, HORIZONTAL_ALIGNMENT_CENTER, width, px, color)


func _draw() -> void:
	if names.is_empty():
		return
	if not headline.is_empty():
		_draw_result()
		return
	var tag := names.size() == 4
	var count := 2 if tag else 1
	var mid := WIDTH / 2
	for team in 2:
		var color := PINK if team == 0 else BLUE
		var x := team * (mid + 38)
		_bar(x + 6, 8, 440, 124, Color(0, 0, 0, 0.65))
		_bar(x, 0, 440, 124, color)
		_bar(x - 1, 5, 440, 115, INK)
		if tag:
			_bar(x - 7, 60, 440, 2, color.darkened(0.63))
		var tab := x + (184 if team else 18)
		_bar(tab, -34, 205, 38, color)
		_text(("TEAM A" if team == 0 else "TEAM B") if tag else roles[team], tab + 3, -15, 190, 22, INK)
		for j in count:
			var slot := team * count + j
			var y := 34 + 54 * j if tag else 61
			var left := x + (36 if team else 12) - 10 * j
			if tag:
				_text(roles[slot], left, y, 88, 20, GOLD if roles[slot].ends_with("CH.") else color)
				_text(names[slot], left + 94, y, 280, 28, Color.WHITE)
			else:
				_text(names[slot], left, y, 376, 39, Color.WHITE)
	_bar(mid - 38, -7, 107, 139, GOLD)
	_bar(mid - 34, -1, 97, 127, INK)
	_text("VS", mid - 45, 60, 90, 54, GOLD)


func _draw_result() -> void:
	_bar(0, 0, WIDTH, 120, accent)
	_bar(0, 6, WIDTH, 108, INK)
	_bar(32, -43, WIDTH - 64, 52, accent)
	_text(headline, 42, -17, WIDTH - 90, 30, INK)
	_text(names[0], 15, 61, WIDTH - 56, 53, Color.WHITE)
	for i in awards.size():
		var y := -104 - i * 54
		_bar(45, y, WIDTH - 72, 49, INK)
		_bar(45, y, 205, 49, MINT)
		_text("UNLOCKED", 48, y + 24, 190, 23, INK)
		_text(awards[i], 262, y + 24, WIDTH - 310, 26, MINT)


static func style_button(button: Button, color: Color) -> void:
	var base := StyleBoxFlat.new()
	base.bg_color = Color("221b40")
	base.border_color = color
	base.border_width_left = 6
	base.content_margin_left = 12
	base.content_margin_right = 12
	base.content_margin_top = 5
	base.content_margin_bottom = 5
	button.add_theme_stylebox_override("normal", base)
	var hover := base.duplicate() as StyleBoxFlat
	hover.bg_color = color.darkened(0.7)
	button.add_theme_stylebox_override("hover", hover)
	var focus := StyleBoxFlat.new()
	focus.set_border_width_all(3)
	focus.border_color = GOLD
	focus.bg_color = Color(GOLD, 0.10)
	button.add_theme_stylebox_override("focus", focus)
