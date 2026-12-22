class_name LoadingStrip
extends Control
## The strip under the box art while the game loads: a meter, and a line about what is going on. The real
## steps (say()) take turns with jokes, so there is always something new to read while one of them lasts.

const HEIGHT := 142.0          ## as much as splash.png leaves free under the box art, in a 1080 line picture
const WIDTH := 1090.0
const SEGMENTS := 40
const READ := 0.55             ## seconds a line stays at least
const HOLD := 1.3              ## seconds until a joke takes its place
const PINK := Color("ff47b5")      ## the menu's colours, which MatchBoard names too: but that leads to all the models
const GOLD := Color("ffda55")
const INK := Color("100d24")
const TRACK := Color("37334e")
## The first of them always comes first.
const JOKES := ["Reticulating splines", "Oiling the pecs", "Inflating the egos", "Hiding chairs under the ring",
	"Distracting the referee", "Counting to two and nine tenths", "Teaching the crowd when to boo",
	"Stretching the spandex", "Tightening the turnbuckles", "Rehearsing the trash talk", "Feathering the mullets",
	"Sawing halfway through the table", "Polishing the gold", "Measuring biceps, adding two inches",
	"Smuggling in a foreign object", "Booking the rematch just in case", "Rehearsing the slow motion",
	"Checking the spelling on the signs", "Blaming the tag partner", "Flexing for no reason",
	"Adding more lightning bolts", "Testing the ring for earthquakes", "Calibrating the body slams",
	"Untangling the tag ropes", "Selling the last of the cheap seats", "Waiting for a dramatic moment"]

var line := ""                 ## what it says now
var note := ""                 ## small print over the meter's far end
var progress := 0.0:           ## 0..1, never backwards; the meter follows smoothly
	set(v):
		progress = clampf(maxf(progress, v), 0.0, 1.0)
var _meter := 0.0
var _step := ""                # the real step that hasn't been on the screen yet
var _age := 0.0
var _t := 0.0
var _jokes: Array = []
var _font := FontVariation.new()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	offset_top = -HEIGHT
	_jokes = JOKES.slice(1)
	_jokes.shuffle()
	_jokes.push_front(JOKES[0])


func _ready() -> void:
	_font.base_font = get_theme_default_font()
	_font.variation_embolden = 0.75
	_font.variation_transform = Transform2D(Vector2.RIGHT, Vector2(-0.13, 1), Vector2.ZERO)


## A step of the loading begins. Its line comes on as soon as the last one could be read, at once if `now`.
func say(text: String, now := false) -> void:
	_step = text
	if now or line.is_empty():
		_next()


func _next() -> void:
	if not _step.is_empty():
		line = _step
		_step = ""
	else:
		line = _jokes.pop_front()
		_jokes.push_back(line)
	_age = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	_age += delta
	if _age >= (HOLD if _step.is_empty() else READ):
		_next()
	# after a frame that took long, the meter carries on from where it was instead of jumping
	delta = minf(delta, 0.05)
	_t += delta
	_meter = lerpf(_meter, progress, 1.0 - exp(-delta * 12.0))
	queue_redraw()


## A bar with slanted ends, like the ones on the scoreboard.
func _slab(x: float, y: float, w: float, h: float, color: Color) -> void:
	var slant := h * 0.2
	draw_colored_polygon(PackedVector2Array([Vector2(x + slant, y), Vector2(x + w + slant, y),
		Vector2(x + w, y + h), Vector2(x, y + h)]), color)


func _draw() -> void:
	var left := (size.x - WIDTH) / 2.0
	var top := HEIGHT - 112.0
	draw_rect(Rect2(0, top, size.x, HEIGHT - top), INK)
	draw_rect(Rect2(0, top, size.x, 4), PINK)
	_slab(left, 0, 172, top + 4, PINK)
	draw_string(_font, Vector2(left + 3, top - 6), "LOADING", HORIZONTAL_ALIGNMENT_CENTER, 172, 24, INK)
	draw_string(_font, Vector2(left + 4, top + 50), line + "...".left(1 + int(_t * 3.0) % 3), HORIZONTAL_ALIGNMENT_LEFT, -1,
		36, Color.WHITE)
	draw_string(_font, Vector2(left + WIDTH - 130, top + 50), "%d%%" % roundi(_meter * 100.0), HORIZONTAL_ALIGNMENT_RIGHT, 130,
		36, GOLD)
	if not note.is_empty():
		draw_string(_font, Vector2(left + WIDTH - 700, top - 8), note, HORIZONTAL_ALIGNMENT_RIGHT, 700, 22, Color.WHITE)
	var gap := 5.0
	var one := (WIDTH - 6.0 - gap * (SEGMENTS - 1)) / SEGMENTS
	var shine := fposmod(_t * 0.7, 1.35) * SEGMENTS
	for i in SEGMENTS:
		var x := left + i * (one + gap)
		_slab(x, top + 68, one, 26, TRACK)
		var lit := clampf(_meter * SEGMENTS - i, 0.0, 1.0)
		if lit > 0.02:
			var color := PINK.lerp(GOLD, float(i) / SEGMENTS)
			_slab(x, top + 68, one * lit, 26, color.lerp(Color.WHITE, 0.55 * maxf(0.0, 1.0 - absf(shine - i) / 4.0)))
			_slab(x + 4, top + 68, one * lit, 8, Color(1, 1, 1, 0.22))
