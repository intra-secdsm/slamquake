class_name ReplayOverlay
extends CanvasLayer
## Broadcast bug and tape position. Apply the tape shader before the graphics
## so the title and the skip prompt stay sharp.

const INK := Color("100e24")
const GOLD := Color("ffcf42")
const PINK := Color("ff3078")
const CYAN := Color("34e9f4")

var _canvas := Control.new()
var _font := FontVariation.new()
var _title: String
var _marker: float
var _progress: float
var _speed: float
var _wipe: float


func setup(title: String, marker: float) -> void:
	layer = 5
	_title = title
	_marker = marker
	var fx := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://fx/vhs.gdshader")
	mat.set_shader_parameter("strength", 0.25)
	fx.material = mat
	for control: Control in [fx, _canvas]:
		add_child(control)
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE
		control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font.base_font = _canvas.get_theme_default_font()
	_font.variation_embolden = 0.85
	_font.variation_transform = Transform2D(Vector2.RIGHT, Vector2(-0.14, 1), Vector2.ZERO)
	_canvas.draw.connect(_draw)


func update_tape(progress: float, speed: float, elapsed: float, remaining: float) -> void:
	_progress = progress
	_speed = speed
	_wipe = smoothstep(0.0, 0.24, elapsed) - smoothstep(0.0, 0.15, remaining)
	_canvas.queue_redraw()


func _plate(x: float, y: float, w: float, h: float, color: Color) -> void:
	var skew := h * 0.24
	_canvas.draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + w, y),
		Vector2(x + w - skew, y + h), Vector2(x - skew, y + h)]), color)


func _text(at: Vector2, label: String, px: int, color: Color) -> void:
	_canvas.draw_string(_font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _draw() -> void:
	var w := _canvas.size.x
	var h := _canvas.size.y
	var width := _font.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	_plate(79, 58, 294 + width, 74, PINK)
	_plate(82, 50, 294 + width, 74, INK)
	_plate(82, 50, 244, 74, GOLD)
	for x in [96, 116]:
		_plate(x, 71, 12, 32, INK)
	_text(Vector2(142, 102), "REPLAY", 42, INK)
	_text(Vector2(338, 99), _title, 34, Color.WHITE)
	_plate(w - 206, 50, 150, 63, INK)
	_plate(w - 218, 50, 9, 63, CYAN)
	_text(Vector2(w - 195, 94), "%.2f×" % _speed, 36, CYAN)

	var y := h - 75.0
	var track := w - 466.0
	_plate(74, y - 8, track + 16, 21, INK)
	_plate(80, y, track, 5, Color("635d7e"))
	_plate(80, y, track * _progress, 5, CYAN)
	if _marker >= 0.0 and _marker <= 1.0:
		_plate(80 + track * _marker, y - 13, 9, 31, PINK)
	_plate(80 + track * _progress, y - 11, 11, 27, GOLD)
	_plate(w - 350, y - 26, 292, 58, INK)
	_text(Vector2(w - 333, y + 14), "ENTER  /  A", 28, Color.WHITE)
	_text(Vector2(w - 156, y + 14), "SKIP", 28, GOLD)

	# Uncover from the left on entry, cover from the left at the cut back.
	if _wipe != 0.0:
		var edge := (w + h * 0.24 + 120) * (_wipe if _wipe > 0 else 1.0 + _wipe)
		_plate(edge if _wipe < 0 else edge - w - h, 0, w + h, h, INK)
		_plate(edge - 82, 0, 46, h, PINK)
		_plate(edge - 24, 0, 94, h, GOLD)
		_plate(edge + 82, 0, 12, h, CYAN)
