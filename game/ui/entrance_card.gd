class_name EntranceCard
extends Control
## Slanted two-line lower third. The text stays in the safe area even for a
## pair of created wrestlers, and the whole plate slides out before ring entry.

const INK := Color("100e24")
const GOLD := Color("ffcf52")
const MAX_TEXT := 625.0
var _font := FontVariation.new()
var _title: String
var _subtitle: String
var _accent: Color
var _ink: Color
var _champion: bool
var _width: float
var _title_size: int
var _sub_size: int
var _motion: Tween
var _shine := 0.0:
	set(value):
		_shine = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_font.base_font = get_theme_default_font()
	_font.variation_embolden = 0.75
	_font.variation_transform = Transform2D(Vector2.RIGHT, Vector2(-0.14, 1), Vector2.ZERO)


func present(title: String, subtitle: String, color: Color, champion: bool) -> void:
	_title = title
	_subtitle = subtitle
	_champion = champion
	_accent = GOLD if champion else color.lerp(Color.WHITE, 0.16)
	_ink = INK if _accent.get_luminance() > 0.3 else Color.WHITE
	_title_size = _fit(title, 64)
	_sub_size = _fit(subtitle, 27)
	_width = 176.0 + maxf(365.0, maxf(_measure(title, _title_size), _measure(subtitle, _sub_size)))
	position = Vector2(-_width - 90, get_parent_control().size.y - 224.0)
	_shine = 0.0
	show()
	if _motion:
		_motion.kill()
	_motion = create_tween()
	_motion.tween_property(self, "position:x", 64.0, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_motion.tween_property(self, "_shine", 1.0, 0.68)


func dismiss(immediate := false) -> void:
	if _motion:
		_motion.kill()
	if immediate:
		hide()
		return
	_motion = create_tween()
	_motion.tween_property(self, "position:x", -_width - 90, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_motion.tween_callback(hide)


func _measure(text: String, px: int) -> float:
	return _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


func _fit(text: String, px: int) -> int:
	while px > 12 and _measure(text, px) > MAX_TEXT:
		px -= 1
	return px


func _plate(x: float, y: float, w: float, h: float, color: Color) -> void:
	var skew := h * 0.24
	draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + w, y),
		Vector2(x + w - skew, y + h), Vector2(x - skew, y + h)]), color)


func _draw() -> void:
	var w := _width
	_plate(38, 9, w, 145, Color(0, 0, 0, 0.6))
	_plate(35, 0, w, 144, _accent)
	_plate(38, 5, w - 10, 134, INK)
	_plate(140, 7, w - 116, 41, _accent.darkened(0.77))
	_plate(118, 94, w - 121, 45, _accent)
	for i in 3:
		_plate(w + 44 + i * 15, 0, 10, 94, Color(_accent, 1.0 - i * 0.28))
	_plate(41, 6, 97, 132, _accent)
	if _champion:
		draw_colored_polygon(PackedVector2Array([Vector2(35, 53), Vector2(58, 68), Vector2(76, 36),
			Vector2(94, 68), Vector2(113, 53), Vector2(100, 93), Vector2(47, 93)]), INK)
		draw_line(Vector2(47, 101), Vector2(100, 101), INK, 6)
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(84, 22), Vector2(48, 79), Vector2(72, 79),
			Vector2(48, 125), Vector2(109, 61), Vector2(83, 61), Vector2(113, 22)]), _ink)
	if _shine > 0.0 and _shine < 1.0:
		_plate(62 + _shine * (w - 94), 5, 26, 132, Color(1, 1, 1, 0.15))
	var baseline := 49.0 + (_font.get_ascent(_title_size) - _font.get_descent(_title_size)) * 0.5
	draw_string(_font, Vector2(158, baseline), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, _title_size, Color.WHITE)
	draw_string(_font, Vector2(138, 126), _subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, _sub_size, _ink)
