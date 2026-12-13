class_name MatchMeters
extends Control
## Mirrored scoreboards. Distances run from the outer edge toward centre
## screen on both sides. Only geometry is mirrored, never the lettering.

const INK := Color("100e24")
const TRACK := Color("37334e")
const GOLD := Color("ffcf42")
const PINK := Color("ff397a")
const COLORS := [Color("ff549e"), Color("34e9f4"), Color("ffcf42"), Color("9bed5c")]
const WIDTH := 628.0
const MARGIN := 48.0

class Fighter:
	var wrestler: Wrestler
	var right: bool
	var accent: Color
	var player: String
	var title: String
	var title_size: int
	var reserve_size: int
	var health: float
	var lag: float
	var power: float
	var seconds: int
	var status := ""
	var warning := false
	var reserve := false

var fighters: Dictionary[Wrestler, Fighter] = {}
var pinned: Wrestler
var progress := 0.0
var count := 0
var _pulse := 0.0
var _font := FontVariation.new()


func setup(roster: Array[Wrestler]) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_font.base_font = get_theme_default_font()
	_font.variation_embolden = 0.85
	_font.variation_transform = Transform2D(Vector2.RIGHT, Vector2(-0.14, 1), Vector2.ZERO)
	for i in roster.size():
		var w := roster[i]
		var f := Fighter.new()
		f.wrestler = w
		f.right = w.team == 1
		f.accent = COLORS[i]
		f.player = "P%d" % (w.controller.slot + 1) if w.controller is PlayerController else "CPU"
		f.title = w.display_name.to_upper()
		f.title_size = _fit(f.title, 32, 352)
		f.reserve_size = _fit(f.title, 26, 312)
		f.lag = w.health / Wrestler.MAX_HEALTH
		fighters[w] = f
		_update(f, 0.0)


func cover(w: Wrestler, amount: float) -> void:
	if w != pinned:
		pinned = w
		count = 0
		_pulse = 0.0
	progress = clampf(amount, 0.0, 1.0)
	queue_redraw()


func slap(n: int) -> void:
	count = n
	_pulse = 1.0
	queue_redraw()


func _process(delta: float) -> void:
	for w in fighters:
		_update(fighters[w], delta)
	if _pulse > 0.0:
		_pulse = maxf(0.0, _pulse - delta * 4.0)
		queue_redraw()


func _update(f: Fighter, delta: float) -> void:
	var w := f.wrestler
	var hp := clampf(w.health / Wrestler.MAX_HEALTH, 0.0, 1.0)
	var lag := maxf(hp, f.lag - delta * 0.36)
	var seconds := maxi(0, ceili(w.special_left))
	var power := w.special_left / Wrestler.SPECIAL_TIME if w.has_special() else w.momentum / Wrestler.MOMENTUM_MAX
	var reserve := w.teammate != null and not w.legal
	var warning := reserve and not w.on_apron() and not w.match_over
	var status := ""
	if w.teammate and not w.match_over:
		status = "APRON" if reserve else "LEGAL"
		if warning:
			status = "RETURN!" if w.forced_return else "ILLEGAL %d" % ceili(Wrestler.ILLEGAL_TIME - w.illegal_time)
	if f.health == hp and f.lag == lag and f.power == power and f.seconds == seconds \
			and f.status == status and f.reserve == reserve:
		return
	f.health = hp
	f.lag = lag
	f.power = power
	f.seconds = seconds
	f.reserve = reserve
	f.status = status
	f.warning = warning
	queue_redraw()


func _fit(text: String, px: int, width: float) -> int:
	while px > 10 and _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	return px


func _plate(x: float, y: float, width: float, h: float, color: Color, right := false) -> void:
	if width <= 0.0:
		return
	var skew := h * 0.22
	if right:
		x = size.x - x - width
		skew = -skew
	draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + width, y),
		Vector2(x + width - skew, y + h), Vector2(x - skew, y + h)]), color)


func _text(x: float, baseline: float, width: float, text: String, px: int, color: Color,
		right := false, centre := false) -> void:
	var align := HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	if right:
		x = size.x - x - width
	draw_string(_font, Vector2(x, baseline), text, HORIZONTAL_ALIGNMENT_CENTER if centre else align, width, px, color)


func _draw() -> void:
	for w in fighters:
		_draw_fighter(fighters[w])
	if pinned:
		_draw_cover()


func _draw_fighter(f: Fighter) -> void:
	var r := f.right
	var y := 151.0 if f.reserve else 32.0
	var x := MARGIN
	var width := 409.0 if f.reserve else WIDTH
	var accent := f.accent
	var h := 14.0 if f.reserve else 28.0
	var hp := width - 24.0
	_plate(x, y + 5, width, 72 + h, accent, r)
	_plate(x, y, width, 72 + h, INK, r)
	var badge := 72.0 if f.reserve else 86.0
	_plate(x, y, badge, 42, accent, r)
	_text(x - 4, y + 30, badge, f.player, 24, INK, r, true)
	if f.reserve:
		_text(x + 82, y + 30, 312, f.title, f.reserve_size, Color.WHITE, r)
	else:
		_text(x + 96, y + 32, 352, f.title, f.title_size, Color.WHITE, r)
		var stat := f.status if f.status != "" else "%d HP" % ceili(f.wrestler.health)
		_text(x + width - 120, y + 29, 108, stat, 21, GOLD if f.status != "" else accent, r, true)

	var trail := x + 4
	_plate(trail, y + 46, hp, h, TRACK, r)
	_plate(trail, y + 46, hp * f.lag, h, Color.WHITE, r)
	_plate(trail, y + 46, hp * f.health, h, accent, r)
	_plate(trail, y + 46, hp * f.health, 5, Color(Color.WHITE, 0.35), r)
	for i in range(1, 10):
		_plate(trail + hp * i / 10.0, y + 46, 3, h, Color(INK, 0.52), r)

	var special := f.seconds > 0
	var label := "SPECIAL  %ds" % f.seconds if special else "MOMENTUM"
	var color := GOLD if special else accent.lightened(0.28)
	if f.reserve:
		label = f.status
		if special:
			label += "  %ds" % f.seconds
		if f.warning:
			color = PINK
	_text(x - 2, y + h + 67, 158, label, _fit(label, 19, 158), color, r)
	_plate(x + 162, y + h + 54, width - 194, 11, TRACK, r)
	_plate(x + 162, y + h + 54, (width - 194) * f.power, 11, color, r)


func _draw_cover() -> void:
	var mid := size.x / 2
	var y := size.y - 166
	var f := fighters[pinned]
	_plate(mid - 382, y + 6, 798, 122, f.accent)
	_plate(mid - 382, y, 798, 122, INK)
	_plate(mid - 382, y, 140, 122, GOLD)
	_text(mid - 400, y + 30, 140, "PIN", 24, INK, false, true)
	_text(mid - 400, y + 104, 140, str(count), 82 + roundi(_pulse * 10), INK, false, true)
	_text(mid - 220, y + 38, 360, f.title, mini(f.title_size, 26), Color.WHITE)
	for i in 3:
		_plate(mid + 205 + 56 * i, y + 18, 48, 20, GOLD if i < count else TRACK)
	if count == 3:
		_text(mid - 228, y + 96, 590, "PINFALL!", 46, GOLD, false, true)
		return
	_plate(mid - 224, y + 52, 590, 23, TRACK)
	_plate(mid - 224, y + 52, 590 * progress, 23, f.accent)
	_text(mid - 230, y + 107, 592, "MASH TO KICK OUT!", 24, GOLD, false, true)
