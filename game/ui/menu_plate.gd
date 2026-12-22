class_name MenuPlate
extends Control
## A cut-corner broadcast panel. Decorative layers never take mouse or pad focus.

var accent := MatchBoard.BLUE
var strap := ""


static func mount(parent: Node, rect: Rect2, color: Color, caption := "") -> MenuPlate:
	var plate := MenuPlate.new()
	plate.mouse_filter = MOUSE_FILTER_IGNORE
	plate.accent = color
	plate.strap = caption
	parent.add_child(plate)
	plate.position = rect.position
	plate.size = rect.size
	return plate


## Attach behind a container without changing its layout or focus order.
static func frame(box: Container, color: Color, caption: String) -> void:
	var title := box.get_child(0) as Control
	var plate := mount(title, Rect2(), color, caption)
	plate.show_behind_parent = true
	plate.position = Vector2(-36, -56)
	plate.size = box.size + Vector2(72, 88)
	box.resized.connect(func() -> void: plate.size = box.size + Vector2(72, 88))


static func heading(label: Label, width: float, px: int) -> void:
	var font := FontVariation.new()
	font.base_font = label.get_theme_default_font()
	font.variation_embolden = 0.85
	font.variation_transform = Transform2D(Vector2.RIGHT, Vector2(-0.13, 1), Vector2.ZERO)
	Signs.lean(font)
	label.add_theme_font_override("font", font)
	label.add_theme_constant_override("outline_size", 0)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_shadow_color", Color("4f3178"))
	label.add_theme_constant_override("shadow_offset_y", 4)
	fit(label, width, px)


static func fit(label: Label, width: float, px: int) -> void:
	var font := label.get_theme_font("font")
	while px > 20 and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width - 18:
		px -= 1
	label.add_theme_font_size_override("font_size", px)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var cut := minf(32.0, h * 0.22)
	var shape := PackedVector2Array([Vector2.ZERO, Vector2(w - cut, 0), Vector2(w, cut),
		Vector2(w, h), Vector2(cut, h), Vector2(0, h - cut)])
	draw_set_transform(Vector2(8, 12))
	draw_colored_polygon(shape, Color(0.01, 0.0, 0.05, 0.55))
	draw_set_transform(Vector2.ZERO)
	draw_polygon(shape, PackedColorArray([Color("241a44fa"), Color("110e28fa"), Color("110e28fa"),
		Color("0c0b1ef7"), Color("15112df7"), Color("15112df7")]))
	draw_polyline(PackedVector2Array([Vector2.ZERO, Vector2(w - cut, 0), Vector2(w, cut)]), accent, 5, true)
	draw_line(Vector2(cut, h), Vector2(w, h), accent.darkened(0.38), 3)
	for i in 3:
		var x := w - 90 + 16 * i
		draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + 10, 0),
			Vector2(x, 20), Vector2(x - 10, 20)]), accent)
	if not strap.is_empty():
		var font := get_theme_default_font()
		var length := font.get_string_size(strap, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 62
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(length, 0),
			Vector2(length - 16, 34), Vector2(0, 34)]), accent)
		draw_string(font, Vector2(24, 23), strap, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, MatchBoard.INK)
