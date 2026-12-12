class_name ArrowClick
## "◀  value  ▶" menu rows: a mouse click left of the middle of the row's text steps back,
## right of it forward. Enter / gamepad A press the row too, and those step forward.

static var _dir := 1
static var _frame := -1
static var _arrow_row := 0


## Watch `b` for clicks so step() knows which arrow a click hit.
static func track(b: Button) -> void:
	b.gui_input.connect(func(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb and mb.button_index == MOUSE_BUTTON_LEFT:
			var offset := mb.position.x - text_middle(b)
			ArrowClick._dir = -1 if offset < 0 else 1
			ArrowClick._frame = Engine.get_process_frames()
			var label := b.text.trim_prefix("◀").trim_suffix("▶").strip_edges()
			ArrowClick._arrow_row = b.get_instance_id() if absf(offset) >= _width(b, label) / 2.0 else 0)


## The step for the row press happening now: the clicked arrow's direction, or 1.
static func step() -> int:
	return _dir if _frame == Engine.get_process_frames() else 1


## Rows with a separate confirm action reserve the label for that action, like Enter / A.
static func clicked_arrow(b: Button) -> bool:
	return _arrow_row == b.get_instance_id() and _frame == Engine.get_process_frames()


static func _width(b: Button, text: String) -> float:
	return b.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		b.get_theme_font_size("font_size")).x


## Where the middle of the button's text is, across the button (it may be left-aligned).
static func text_middle(b: Button) -> float:
	var width := _width(b, b.text)
	var pad := b.get_theme_stylebox("normal").get_margin(SIDE_LEFT)
	match b.alignment:
		HORIZONTAL_ALIGNMENT_LEFT:
			return pad + width / 2.0
		HORIZONTAL_ALIGNMENT_RIGHT:
			return b.size.x - b.get_theme_stylebox("normal").get_margin(SIDE_RIGHT) - width / 2.0
	return b.size.x / 2.0
